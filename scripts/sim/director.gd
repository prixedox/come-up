class_name Director
extends SimModule
## The director: once a day it deals one card from a weighted deck. A card is a market shift, a
## police operation, a quiet day, a city event that changes prices or costs for a few days, or a timed
## opportunity: a job matched like a Story mission (an op whose fields match `when`, `count` times)
## that pays if done before it runs out. Up to MAX_LIVE opportunities are open at once.
## Before the Hustler layer is won it deals from its own new_day; after, Empire.new_day deals (the
## Boss layer's night ends with the card). Block "director":
## {cooldowns: {card: day it may come again}, live: [opportunity], seen: cards dealt,
##  mods: {flag: {mult, until (last day), scope ("price"|"ingredients"), products: [], district}}}
## An opportunity: {card, due (minute), progress, pay, brief, crew (worker id or -1), car (stolen car
## id or -1)}.

const KEY := "director"
## Open opportunities at most; past it only cards of other kinds are dealt.
const MAX_LIVE := 3
## Heat thresholds of the "heat_low" and "heat_high" needs, and the anger of "rival_angry".
const HEAT_LOW := 25
const HEAT_HIGH := 50
const RIVAL_ANGRY := 40

## Card id -> {name, weight, min_day (first day it can come, 0-based), cooldown_days (days before it can
## come again), needs (a key Director.eligible checks: "layer_won", "has_flat", "dealer", "rival_angry",
## "heat_low", "heat_high", "crew", "stolen_car", "biz_target" (Biz.torch_target), "turf" (Turf.can_contest), or
## anything Gigs' needs take: a HustlerState bool, "story:<contact>", "business:<id>", a HustlerSim method), kind}
## and per kind:
## - "market": a product's price up or down for 3 days (state.market).
## - "heat": police operation, `heat` added in the hottest district (Turf.hottest).
## - "quiet": nothing happens.
## - "event": emits {ev, card, name, days} and sets mods[flag] for `days` days: scope "price" multiplies
##   `products` sold in `district` by `mult` (Director.price_mult), scope "ingredients" multiplies
##   cook ingredients (Director.cost_mult). Scope "turf" sets no mod: a rival moves on a corner
##   (Turf.contest, which emits its own event).
## - "opportunity": `hours` to do it, `brief` (with {crew} filled in). Either `op` (+ `when`, `count`),
##   matched with Story.counts, paying `pay` (or `share` of the heist's take); `proof_ev` must be among
##   the op's events, `foil_ev` must not. Or `watch`: "no_crime" (no crime till due, then heat_off),
##   "pay" (op director_pay of `price` before due, else the card's worker loses `loyalty`), "car"
##   (the flagged stolen car gone before due, else it loses `loss` of its value).
## - "damage": an angry rival torches one of the businesses (Biz.torch).
## Later tasks append cards here.
const CARDS := {
	"market_shift": {name = "Market shift", weight = 20, min_day = 0, cooldown_days = 0, needs = "layer_won", kind = "market"},
	"police_operation": {name = "Police operation", weight = 12, min_day = 0, cooldown_days = 1, needs = "layer_won",
		kind = "heat", heat = 8},
	"quiet_day": {name = "Quiet day", weight = 20, min_day = 0, cooldown_days = 0, needs = "", kind = "quiet"},
	"festival": {name = "Festival downtown", weight = 6, min_day = 3, cooldown_days = 6, needs = "has_flat", kind = "event",
		ev = "festival", flag = "festival", scope = "price", products = ["neon", "halo"], district = "downtown",
		mult = 1.4, days = 2},
	"shortage": {name = "Ingredient shortage", weight = 6, min_day = 2, cooldown_days = 6, needs = "has_flat", kind = "event",
		ev = "shortage", flag = "shortage", scope = "ingredients", mult = 1.5, days = 3},
	"vip_order": {name = "VIP order", weight = 8, min_day = 1, cooldown_days = 4, needs = "has_flat", kind = "opportunity",
		op = "sell_drug", when = {product = "neon", district = "downtown"}, count = 20, pay = 2500, hours = 18,
		foil_ev = "undercover",
		brief = "A party downtown wants neon: sell 20 units of it downtown."},
	"rush_crate": {name = "Rush crate", weight = 6, min_day = 1, cooldown_days = 3, needs = "story:dorn", kind = "opportunity",
		op = "contraband_drop", count = 2, pay = 1200, hours = 12, proof_ev = "contraband_paid",
		brief = "Dorn has a rush on: hand over two of his loads at their drops."},
	"collector_car": {name = "Collector's car", weight = 6, min_day = 1, cooldown_days = 3, needs = "story:dorn",
		kind = "opportunity", op = "export_car", pay = 1500, hours = 24,
		brief = "A collector overseas pays extra on top: ship the buyer's car at the export quay."},
	"witness_job": {name = "Witness job", weight = 5, min_day = 1, cooldown_days = 4, needs = "layer_won", kind = "opportunity",
		op = "contract_done", pay = 2000, hours = 24,
		brief = "Someone wants a witness quiet before the trial: finish a payphone contract."},
	"race_purse": {name = "Street race purse", weight = 6, min_day = 1, cooldown_days = 3, needs = "", kind = "opportunity",
		op = "race_won", pay = 800, hours = 12,
		brief = "A backer has put a purse on tonight's street race: win one."},
	"hot_tip": {name = "Hot tip", weight = 4, min_day = 2, cooldown_days = 5, needs = "story:kovac", kind = "opportunity",
		op = "heist_finish", share = 0.2, hours = 72, proof_ev = "heist_done",
		brief = "A buyer pays a fifth on top of whatever you take: pull off any heist."},
	"pharmacy_tip": {name = "Pharmacy tip", weight = 4, min_day = 2, cooldown_days = 4, needs = "story:ruth", kind = "opportunity",
		op = "heist_finish", when = {heist = "pharmacy"}, pay = 500, hours = 48, proof_ev = "heist_done",
		brief = "Ruth knows a cook who's short of precursors: clear the pharmacy's back room by night and he adds $500."},
	"clean_up": {name = "Clean-up", weight = 5, min_day = 1, cooldown_days = 4, needs = "heat_high", kind = "opportunity",
		watch = "no_crime", heat_off = 15, hours = 24,
		brief = "The shark's cop can bury some files if you give him a quiet day: no crime for 24 hours."},
	"family_debt": {name = "Crew family debt", weight = 5, min_day = 1, cooldown_days = 5, needs = "crew", kind = "opportunity",
		watch = "pay", price = 800, loyalty = 0.15, hours = 48,
		brief = "{crew}'s family owes the wrong people. Wire $800 at the money wire, or {crew} won't forget it."},
	"flagged_car": {name = "Stolen car flagged", weight = 5, min_day = 1, cooldown_days = 3, needs = "stolen_car",
		kind = "opportunity", watch = "car", loss = 0.2, hours = 24,
		brief = "One of your stolen cars is on a police list: sell it, chop it, ship it or strip it, or it loses a fifth of its value."},
	"business_torched": {name = "Business torched", weight = 5, min_day = 1, cooldown_days = 4, needs = "biz_target", kind = "damage"},
	# The payphone rings for a driver (GetawayJob answers it with F at the payphone).
	"getaway_call": {name = "Payphone ring", weight = 6, min_day = 2, cooldown_days = 3, needs = "layer_won", kind = "opportunity",
		op = "gig_finish", when = {gig = "getaway"}, pay = 1000, hours = 12, proof_ev = "gig_done",
		brief = "The payphone's ringing off the hook: a crew needs a driver today. Answer it (F at the payphone) and get them clear."},
	"corner_contested": {name = "Corner contested", weight = 8, min_day = 1, cooldown_days = 2, needs = "turf", kind = "event",
		ev = "turf_contested", flag = "corner_contested", scope = "turf", mult = 1.0, days = 1},
	# Dealt, it also opens the hijack gig (Cargo.offered) and the truck takes to the road (HijackJob).
	"cargo_tip": {name = "Cargo tip", weight = 6, min_day = 2, cooldown_days = 4, needs = "story:kovac", kind = "opportunity",
		op = "gig_finish", when = {gig = "hijack"}, pay = 1000, hours = 24, proof_ev = "gig_done",
		brief = "A driver who talks too much: a loaded box truck is on the road today (the beacon). Stop it, take it, sell the load to a buyer."},
}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {cooldowns = {}, live = [], seen = 0, mods = {}}


func read(d: Dictionary) -> bool:
	for field: String in ["cooldowns", "mods"]:
		if not d.get(field, {}) is Dictionary:
			return false
	if not d.get("live", []) is Array or not _number(d.get("seen", 0)):
		return false
	var cooldowns := {}
	for id: Variant in d.get("cooldowns", {}):
		if id is String and _number(d.cooldowns[id]):
			cooldowns[id] = int(d.cooldowns[id])
	var live := []
	for o: Variant in d.get("live", []):
		if not (o is Dictionary and o.get("card") in CARDS and _number(o.get("due")) and _number(o.get("progress"))
				and _number(o.get("pay", 0)) and _number(o.get("crew", -1)) and _number(o.get("car", -1))):
			continue
		live.append({card = String(o.card), due = int(o.due), progress = int(o.progress), pay = int(o.get("pay", 0)),
			brief = str(o.get("brief", CARDS[o.card].get("brief", ""))), crew = int(o.get("crew", -1)), car = int(o.get("car", -1))})
	var mods := {}
	for flag: Variant in d.get("mods", {}):
		var m: Variant = d.mods[flag]
		if not (flag is String and m is Dictionary and _number(m.get("mult")) and _number(m.get("until"))):
			continue
		var products: Array = m.get("products", []) if m.get("products", []) is Array else []
		mods[flag] = {mult = float(m.mult), until = int(m.until), scope = str(m.get("scope", "price")),
			products = products.map(func(p: Variant) -> String: return str(p)), district = str(m.get("district", ""))}
	d.cooldowns = cooldowns
	d.live = live.slice(0, MAX_LIVE)
	d.seen = int(d.get("seen", 0))
	d.mods = mods
	return true


func ops() -> Array[String]:
	return ["director_pay"]


## director_pay {card}: pays an open "pay" opportunity (the crew family debt) off.
func apply(sim: HustlerSim, _name: String, op: Dictionary) -> String:
	var d := SimModule.data(sim, KEY)
	var wanted: Variant = op.get("card", "")
	if not wanted is String:
		return "director_pay needs a card id, got %s" % str(wanted)
	for o: Dictionary in d.live:
		var card: Dictionary = CARDS[o.card]
		if card.get("watch", "") != "pay" or (wanted != "" and o.card != wanted):
			continue
		var price: int = card.get("price", 0)
		if not sim._try_pay(price):
			return "That's $%d, cash." % price
		var person := sim.crew_member(o.crew)
		if not person.is_empty():
			person.loyalty = minf(1.0, person.loyalty + 0.05)
		_close(sim, d, o, "opportunity_done", {pay = 0, paid = price, crew = person.get("name", "")})
		return ""
	return "Nobody's waiting on money from you."


## An applied request: counts toward every open opportunity it matches; one done pays.
func on_op(sim: HustlerSim, op: Dictionary) -> void:
	var d := SimModule.data(sim, KEY)
	for o: Dictionary in d.live.duplicate():
		var card: Dictionary = CARDS[o.card]
		if card.get("op", "") == "":
			continue
		var amount := Story.counts({op = card.op, when = card.get("when", {})}, op)
		if amount == 0:
			continue
		if card.has("proof_ev") and _last_event(sim, card.proof_ev).is_empty():
			continue
		if card.has("foil_ev") and not _last_event(sim, card.foil_ev).is_empty():
			continue
		o.progress += amount
		if o.progress < int(card.get("count", 1)):
			continue
		var pay: int = o.pay
		if card.has("share"):
			pay = roundi(int(_last_event(sim, "heist_done").get("take", 0)) * float(card.share))
		if pay > 0:
			sim._earn("jobs", pay)
		_close(sim, d, o, "opportunity_done", {pay = pay})


## Each minute: the watched opportunities are checked, the late ones expire.
func minute(sim: HustlerSim) -> void:
	var d := SimModule.data(sim, KEY)
	for o: Dictionary in d.live.duplicate():
		var card: Dictionary = CARDS[o.card]
		match card.get("watch", ""):
			"no_crime":
				if sim.state.crime_today:
					_close(sim, d, o, "opportunity_expired", {why = "crime"})
				elif sim.state.minute >= o.due:
					sim.state.heat = maxi(0, sim.state.heat - int(card.heat_off))
					sim._ease_investigation()
					_close(sim, d, o, "opportunity_done", {pay = 0, heat_off = int(card.heat_off)})
				continue
			"car":
				var car := sim.stolen_car(o.car)
				if car.is_empty():
					_close(sim, d, o, "opportunity_done", {pay = 0})
				elif sim.state.minute >= o.due:
					var lost := roundi(car.value * float(card.loss))
					car.value -= lost
					_close(sim, d, o, "opportunity_expired", {lost = lost})
				continue
			"pay":
				if sim.crew_member(o.crew).is_empty():
					_close(sim, d, o, "opportunity_expired", {why = "gone"})
					continue
		if sim.state.minute < o.due:
			continue
		var extra := {}
		if card.get("watch", "") == "pay":
			var person := sim.crew_member(o.crew)
			person.loyalty = maxf(0.0, person.loyalty - float(card.loyalty))
			extra.crew = person.name
		_close(sim, d, o, "opportunity_expired", extra)


## Before the Hustler layer is won nobody else deals: the director's own night.
func new_day(sim: HustlerSim) -> void:
	if not sim.state.layer_won:
		deal(sim)


func view(sim: HustlerSim) -> Dictionary:
	var d := SimModule.data(sim, KEY)
	var mods := {}
	for flag: String in d.mods:
		if d.mods[flag].until >= sim.state.day():
			mods[flag] = d.mods[flag].duplicate(true)
	return {seen = d.seen, mods = mods}


## The day's card: old shifts and mods run out, then one eligible card is drawn by weight and played.
static func deal(sim: HustlerSim) -> void:
	var d := SimModule.data(sim, KEY)
	var day := sim.state.day()
	for product: String in sim.state.market.keys():
		if sim.state.market[product].until < day:
			sim.state.market.erase(product)
	for flag: String in d.mods.keys():
		if d.mods[flag].until < day:
			d.mods.erase(flag)
	var pool: Array[String] = []
	var total := 0
	for id: String in CARDS:
		if eligible(sim, id):
			pool.append(id)
			total += int(CARDS[id].weight)
	if total <= 0:
		return
	var roll := sim._roll(1, total)
	for id in pool:
		roll -= int(CARDS[id].weight)
		if roll <= 0:
			d.seen += 1
			d.cooldowns[id] = day + int(CARDS[id].get("cooldown_days", 0))
			_play(sim, d, id)
			return


## Whether card `id` may be dealt today.
static func eligible(sim: HustlerSim, id: String) -> bool:
	var card: Dictionary = CARDS.get(id, {})
	if card.is_empty() or int(card.get("weight", 0)) <= 0:
		return false
	var d := SimModule.data(sim, KEY)
	var day := sim.state.day()
	if day < int(card.get("min_day", 0)) or day < int(d.cooldowns.get(id, 0)):
		return false
	match card.kind:
		"opportunity":
			if d.live.size() >= MAX_LIVE or d.live.any(func(o: Dictionary) -> bool: return o.card == id):
				return false
		"event":
			if d.mods.has(card.flag) and d.mods[card.flag].until >= day:
				return false
	return _needs_met(sim, str(card.get("needs", "")))


## What `product` sells for in `district` against its usual price, by the director's live events and the
## businesses' pull (Biz.demand_mult: the nightclub's neon).
static func price_mult(sim: HustlerSim, product: String, district: String) -> float:
	var mult := 1.0
	for m: Dictionary in _active_mods(sim, "price"):
		if (m.products.is_empty() or product in m.products) and (m.district == "" or m.district == district):
			mult *= m.mult
	return mult * Biz.demand_mult(sim, product, district)


## What `scope` costs ("ingredients": a cook's) against its usual price, by the director's live events.
static func cost_mult(sim: HustlerSim, scope: String) -> float:
	var mult := 1.0
	for m: Dictionary in _active_mods(sim, scope):
		mult *= m.mult
	return mult


## The open opportunities as the HUD and the phone show them: {card, name, brief, reward (text),
## due (minute), progress, count, price (to wire, 0 if none)}.
static func opportunities(sim: HustlerSim) -> Array:
	var out := []
	for o: Dictionary in SimModule.data(sim, KEY).live:
		var card: Dictionary = CARDS[o.card]
		var reward := "$%d" % o.pay if o.pay > 0 else ""
		if card.has("share"):
			reward = "%d%% of the take on top" % roundi(float(card.share) * 100)
		elif card.get("watch", "") == "no_crime":
			reward = "heat -%d" % int(card.heat_off)
		out.append({card = o.card, name = card.name, brief = o.brief, reward = reward, due = o.due, progress = o.progress,
			count = int(card.get("count", 1)), price = int(card.get("price", 0)) if card.get("watch", "") == "pay" else 0})
	return out


static func _play(sim: HustlerSim, d: Dictionary, id: String) -> void:
	var card: Dictionary = CARDS[id]
	var day := sim.state.day()
	match card.kind:
		"market":
			var product: String = Drugs.PRODUCTS.keys()[sim._roll(0, Drugs.PRODUCTS.size() - 1)]
			var up := sim._roll(0, 1) == 1
			sim.state.market[product] = {mult = 1.5 if up else 0.6, until = day + 3}
			sim.events.append({ev = "market", product = product, up = up})
		"heat":
			var hottest := Turf.hottest(sim)
			sim._add_heat(int(card.get("heat", 8)), hottest)
			sim.events.append({ev = "police_operation", district = hottest})
		"damage":
			Biz.torch(sim)
		"event":
			if card.get("scope", "") == "turf":
				Turf.contest(sim)
				return
			d.mods[card.flag] = {mult = float(card.mult), until = day + int(card.days) - 1, scope = str(card.get("scope", "price")),
				products = (card.get("products", []) as Array).duplicate(), district = str(card.get("district", ""))}
			sim.events.append({ev = card.ev, card = id, name = card.name, days = int(card.days), mult = float(card.mult)})
		"opportunity":
			var o := {card = id, due = sim.state.minute + int(card.hours) * 60, progress = 0, pay = int(card.get("pay", 0)),
				brief = str(card.get("brief", "")), crew = -1, car = -1}
			match card.get("watch", ""):
				"pay":
					var free := sim.state.crew.filter(func(p: Dictionary) -> bool: return p.jailed_until < 0)
					if free.is_empty():
						return
					var person: Dictionary = free[sim._roll(0, free.size() - 1)]
					o.crew = person.id
					o.brief = o.brief.format({crew = person.name})
				"car":
					if sim.state.stolen_cars.is_empty():
						return
					o.car = sim.state.stolen_cars[sim._roll(0, sim.state.stolen_cars.size() - 1)].id
			d.live.append(o)
			sim.events.append({ev = "opportunity_new", card = id, name = card.name, brief = o.brief, due = o.due,
				reward = opportunities(sim).back().reward})


## Removes `o` from the open list with event `ev` ({card, name} plus `extra`).
static func _close(sim: HustlerSim, d: Dictionary, o: Dictionary, ev: String, extra: Dictionary) -> void:
	d.live.erase(o)
	var e := {ev = ev, card = o.card, name = CARDS[o.card].name}
	e.merge(extra)
	sim.events.append(e)


static func _active_mods(sim: HustlerSim, scope: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var block: Variant = sim.state.ext.get(KEY)
	if not block is Dictionary:
		return out
	for m: Dictionary in block.get("mods", {}).values():
		if m.scope == scope and m.until >= sim.state.day():
			out.append(m)
	return out


## The newest event `ev` among the sim's events since presentation last looked, or {}.
static func _last_event(sim: HustlerSim, ev: String) -> Dictionary:
	for i in range(sim.events.size() - 1, -1, -1):
		if sim.events[i].get("ev") == ev:
			return sim.events[i]
	return {}


static func _needs_met(sim: HustlerSim, needs: String) -> bool:
	match needs:
		"":
			return true
		"layer_won":
			return sim.state.layer_won
		"has_flat":
			return sim.state.has_flat
		"dealer":
			return sim.state.crew.any(func(p: Dictionary) -> bool: return p.task == "deal" and p.jailed_until < 0)
		"rival_angry":
			return sim.state.rivals.values().any(func(r: Dictionary) -> bool: return r.anger >= RIVAL_ANGRY)
		"heat_low":
			return sim.state.heat < HEAT_LOW
		"heat_high":
			return sim.state.heat >= HEAT_HIGH
		"crew":
			return sim.state.crew.any(func(p: Dictionary) -> bool: return p.jailed_until < 0)
		"stolen_car":
			return not sim.state.stolen_cars.is_empty()
		"biz_target":
			return Biz.torch_target(sim)
		"turf":
			return Turf.can_contest(sim)
	return Gigs._needs_met(sim, needs)


static func _number(v: Variant) -> bool:
	return v is float or v is int
