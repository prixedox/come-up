class_name RivalMoves
extends SimModule
## The rivals' choices beyond a raid (plans/18-full-game-pass.md, rival-ai-moves): a beaten rival
## offers peace and pays for it, an angry one robs a corner dealer or beats a worker, and one with a
## grudge pushes into ground the crew holds with nobody of ours running it. Empire's _rival_turn and
## _hit call in here; the open offers live in block "rival_moves":
## {offers: {rival id: {tribute: int ($ clean they pay), until: int (last day it stands)}}}.
## A worker's benched_until (Crew) is the in-game minute they are fit to work again, -1 when fit.

## A rival under this much control in every district it contests sues for peace...
const TRUCE_BELOW := 30
## ...this often a day, in percent...
const OFFER_PERCENT := 25
## ...paying this much clean for it, the offer standing this many days.
const TRIBUTE := 1500
const OFFER_DAYS := 2
## How the rival's hit is picked, by weight; a move with nobody to take it out on drops out.
const HIT_WEIGHTS := {raid = 40, rob = 25, beat = 20, loot = 15}
## A robbed dealer also loses up to this much of the dirty cash they were holding for you.
const ROB_CASH := 400
## A beaten worker is laid up this many days, and trusts you this much less.
const BENCH_DAYS := 2
const BEATEN_LOYALTY := 0.05
## A rival this angry pushes into a held district with no lieutenant, this much harder than usual.
const PUSH_ANGER := 30
const PUSH_EXTRA := 2


func key() -> String:
	return "rival_moves"


func fresh() -> Dictionary:
	return {offers = {}}


func read(d: Dictionary) -> bool:
	var offers: Variant = d.get("offers", {})
	if not offers is Dictionary:
		return false
	var out := {}
	for rival: Variant in offers:
		var o: Variant = offers[rival]
		if not (rival is String and rival in Empire.RIVALS and o is Dictionary):
			return false
		if not ((o.get("tribute") is int or o.get("tribute") is float) and (o.get("until") is int or o.get("until") is float)):
			return false
		out[rival] = {tribute = maxi(0, int(o.tribute)), until = int(o.until)}
	d.offers = out
	return true


func ops() -> Array[String]:
	return ["truce_accept"]


func apply(sim: HustlerSim, _name: String, op: Dictionary) -> String:
	if not op.get("rival") is String:
		return "truce_accept needs a rival, got %s" % str(op.get("rival"))
	return truce_accept(sim, op.rival)


## A shakedown answers an offer with a gun, and a bought truce makes it moot: either way it's off.
func on_op(sim: HustlerSim, op: Dictionary) -> void:
	if op.get("op") in ["shakedown", "truce"] and op.get("rival") is String:
		_offers(sim).erase(op.rival)


## The offers still standing today.
func view(sim: HustlerSim) -> Dictionary:
	var live := {}
	var offers := _offers(sim)
	for rival: String in offers:
		if offers[rival].until >= sim.state.day():
			live[rival] = offers[rival].duplicate()
	return {offers = live}


static func _offers(sim: HustlerSim) -> Dictionary:
	var block := SimModule.data(sim, "rival_moves")
	if not block.get("offers") is Dictionary:
		block.offers = {}
	return block.offers


## Whether `rival` has an offer of peace standing today.
static func offering(sim: HustlerSim, rival: String) -> bool:
	var offer: Dictionary = _offers(sim).get(rival, {})
	return not offer.is_empty() and offer.until >= sim.state.day()


## Takes `rival`'s offer: their tribute in clean cash and a week of peace.
static func truce_accept(sim: HustlerSim, rival: String) -> String:
	if not rival in Empire.RIVALS:
		return "No such crew."
	if not offering(sim, rival):
		return "%s aren't offering anything." % Empire.RIVALS[rival].name.capitalize()
	var offer: Dictionary = _offers(sim)[rival]
	_offers(sim).erase(rival)
	sim.state.clean_cash += offer.tribute
	sim.state.earned["territory"] = sim.state.earned.get("territory", 0) + offer.tribute
	var r: Dictionary = sim.state.rivals[rival]
	r.anger = 0
	r.truce_until = sim.state.day() + Empire.TRUCE_DAYS
	sim.events.append({ev = "truce_accepted", rival = rival, tribute = offer.tribute, until = r.truce_until})
	return ""


## The rival's morning thoughts of peace: an old offer lapses, a standing one keeps them quiet (true),
## and a rival beaten back everywhere may make one (true). False: they go about their usual turn.
static func offer_truce(sim: HustlerSim, rival: String) -> bool:
	var offers := _offers(sim)
	if offers.has(rival):
		if offers[rival].until >= sim.state.day():
			return true
		offers.erase(rival)
		sim.events.append({ev = "truce_lapsed", rival = rival})
	for district: String in Empire.DISTRICTS:
		if Empire.DISTRICTS[district].rival == rival and sim.state.territory[district].rival >= TRUCE_BELOW:
			return false
	if sim._roll(1, 100) > OFFER_PERCENT:
		return false
	offers[rival] = {tribute = TRIBUTE, until = sim.state.day() + OFFER_DAYS - 1}
	sim.events.append({ev = "truce_offer", rival = rival, tribute = TRIBUTE, until = offers[rival].until})
	return true


## Which hit `rival` makes: "raid", "rob", "beat" or "loot", by HIT_WEIGHTS among those it can.
static func pick_hit(sim: HustlerSim, rival: String) -> String:
	var weights := {}
	for move: String in HIT_WEIGHTS:
		if (move == "rob" and _dealers(sim, rival).is_empty()) or (move == "beat" and _fit_workers(sim).is_empty()):
			continue
		weights[move] = HIT_WEIGHTS[move]
	var total := 0
	for move: String in weights:
		total += weights[move]
	var roll := sim._roll(1, total)
	for move: String in weights:
		roll -= weights[move]
		if roll <= 0:
			return move
	return "loot"


## The crew's dealers working a corner `rival` contests, free and fit.
static func _dealers(sim: HustlerSim, rival: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for person in sim.state.crew:
		if person.task == "deal" and Empire.DISTRICTS.get(person.corner, {}).get("rival", "") == rival \
				and person.jailed_until < 0 and not benched(sim, person):
			out.append(person)
	return out


## Workers out of a cell and not laid up.
static func _fit_workers(sim: HustlerSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for person in sim.state.crew:
		if person.jailed_until < 0 and not benched(sim, person):
			out.append(person)
	return out


## Whether `person` is laid up after a beating.
static func benched(sim: HustlerSim, person: Dictionary) -> bool:
	return person.get("benched_until", -1) > sim.state.minute


## `rival`'s boys jump one of the crew's dealers on a corner they contest.
static func rob_dealer(sim: HustlerSim, rival: String) -> void:
	var dealers := _dealers(sim, rival)
	if dealers.is_empty():
		Empire._loot(sim, rival)
		return
	var person: Dictionary = dealers[sim._roll(0, dealers.size() - 1)]
	rob(sim, person, sim._best_stock(), ROB_CASH, rival)


## A dealer robbed on the corner: the units they carry of `product` (the best in hand, "" for none)
## and, from a rival's crew, up to `cash_max` of the dirty cash. Emits dealer_robbed. The street's
## own robberies (HustlerSim._corner_sale) and the rivals' come through here.
static func rob(sim: HustlerSim, person: Dictionary, product: String, cash_max := 0, rival := "") -> void:
	var units := 0
	if product != "" and sim.state.stock.has(product):
		var lot: Dictionary = sim.state.stock[product]
		units = mini(sim.config.robbed_units, lot.units)
		lot.units -= units
		if lot.units == 0:
			sim.state.stock.erase(product)
	var cash := 0
	if cash_max > 0 and sim.state.dirty_cash > 0:
		cash = mini(sim.state.dirty_cash, sim._roll(cash_max / 2, cash_max))
		sim.state.dirty_cash -= cash
	sim.events.append({ev = "dealer_robbed", crew = person.id, name = person.name, product = product, units = units,
		cash = cash, rival = rival, district = person.corner})


## `rival`'s men catch a worker alone: laid up for BENCH_DAYS and a little less loyal.
static func beat_worker(sim: HustlerSim, rival: String) -> void:
	var fit := _fit_workers(sim)
	if fit.is_empty():
		Empire._loot(sim, rival)
		return
	var person: Dictionary = fit[sim._roll(0, fit.size() - 1)]
	person.benched_until = sim.state.minute + BENCH_DAYS * HustlerConfig.MINUTES_PER_DAY
	person.loyalty = maxf(0.0, person.loyalty - BEATEN_LOYALTY)
	sim.events.append({ev = "worker_beaten", rival = rival, crew = person.id, name = person.name, until = person.benched_until})


## The held district with no lieutenant `rival` pushes into when angry enough (the one held the
## thinnest), or "".
static func push_target(sim: HustlerSim, rival: String) -> String:
	if sim.state.rivals[rival].anger < PUSH_ANGER:
		return ""
	var target := ""
	for district: String in Empire.DISTRICTS:
		var t: Dictionary = sim.state.territory[district]
		if Empire.DISTRICTS[district].rival != rival or t.lieutenant >= 0 or not Empire.holds(sim, district):
			continue
		if target == "" or t.crew < sim.state.territory[target].crew:
			target = district
	return target


## `rival` moves RIVAL_EXPAND + PUSH_EXTRA of the crew's control in `district` over to itself.
static func push(sim: HustlerSim, rival: String, district: String) -> void:
	var t: Dictionary = sim.state.territory[district]
	var moved := mini(t.crew, Empire.RIVAL_EXPAND + PUSH_EXTRA)
	t.crew -= moved
	t.rival = mini(100 - t.crew, t.rival + moved)
	sim.events.append({ev = "rival_push", rival = rival, district = district, crew = t.crew,
		lost = not Empire.holds(sim, district)})
