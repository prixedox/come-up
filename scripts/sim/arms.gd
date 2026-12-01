class_name Arms
extends SimModule
## Gun running (plans/18-full-game-pass.md, arms-trafficking): the gun dealer sells a crate out of his
## back room to a crew with a stolen van or pickup at his door, and names a buyer waiting at a kerb in
## another part of town. Drive it there before the buyer gives up, put the van by him and he pays.
## Selling on a rival's ground pays more and makes them angry; the buyer's meet may be an ambush.
## One crate at a time. Block "arms":
## {crate: {} or {crate, buyer_district, due (minute), meet (a seed: which kerb), ambush: bool, bought (minute)},
##  sold: int, lost: int}.
## The host's world (ArmsJob) checks what the sim can't see and stamps it on the requests: vehicle_ok on
## arms_buy (a stolen van or pickup by the gun dealer), at_meet on arms_sell (the van by a living buyer).

const KEY := "arms"
## Crate id -> {name, buy ($ dirty), sell ($ dirty, before the district's and the rival's share), heat
## (added in the buyer's district on the sale), rank (Rep rank the dealer sells it at), guns (what the
## ambushers carry)}.
const CRATES := {
	"pistols": {name = "Crate of pistols", buy = 1800, sell = 3200, heat = 6, rank = 3, guns = "pistol"},
	"shotguns": {name = "Crate of shotguns", buy = 2600, sell = 4600, heat = 8, rank = 4, guns = "shotgun"},
	"rifles": {name = "Crate of rifles", buy = 5000, sell = 9500, heat = 12, rank = 5, guns = "samopal"},
}
## The buyer waits this long (game minutes) from the purchase.
const DUE_MINUTES := 240
## District -> its share of a crate's price; missing means 1.0.
const DISTRICT_MULT := {"downtown": 1.1, "docks": 0.9}
## Selling on the ground of a rival that isn't broken: their buyers pay this much more, the rival is
## this much angrier, and (with Rivals in play) this much stronger.
const RIVAL_GROUND := 1.2
const RIVAL_ANGER := 15
const RIVAL_STRENGTH := 10
## The meet is an ambush with this chance in percent, plus the district rival's anger divided by
## AMBUSH_PER_ANGER.
const AMBUSH_BASE := 25
const AMBUSH_PER_ANGER := 4
## Earnings book a sale counts to (one of Gigs.SAVED_RACKETS).
const RACKET := "smuggling"


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {crate = {}, sold = 0, lost = 0}


func read(d: Dictionary) -> bool:
	var crate: Variant = d.get("crate", {})
	var sold: Variant = d.get("sold", 0)
	var lost: Variant = d.get("lost", 0)
	if not (crate is Dictionary and _number(sold) and _number(lost)):
		return false
	if not crate.is_empty():
		if not (crate.get("crate") in CRATES and crate.get("buyer_district") in Districts.LIST):
			return false
		for field: String in ["due", "meet", "bought"]:
			if not _number(crate.get(field)):
				return false
		crate = {crate = String(crate.crate), buyer_district = String(crate.buyer_district), due = int(crate.due),
			meet = int(crate.meet), ambush = crate.get("ambush", false) == true, bought = int(crate.bought)}
	d.crate = crate
	d.sold = maxi(0, int(sold))
	d.lost = maxi(0, int(lost))
	return true


func ops() -> Array[String]:
	return ["arms_buy", "arms_sell", "arms_lost"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var a: Dictionary = data(sim, KEY)
	match name:
		"arms_buy":
			return _buy(sim, a, op)
		"arms_sell":
			return _sell(sim, a, op)
		_:
			# The world's word that the buyer is dead: the deal's off and the crate is the crew's loss.
			if a.crate.is_empty():
				return "You've no crate on the way."
			if op.get("buyer_down") != true:
				return "arms_lost needs the buyer down."
			_lose(sim, a, "buyer")
			return ""


func minute(sim: HustlerSim) -> void:
	var a: Dictionary = data(sim, KEY)
	if not a.crate.is_empty() and sim.state.minute >= int(a.crate.due):
		_lose(sim, a, "late")


func view(sim: HustlerSim) -> Dictionary:
	var a: Dictionary = data(sim, KEY)
	var crates := {}
	for id: String in CRATES:
		var c: Dictionary = CRATES[id]
		crates[id] = {name = c.name, buy = c.buy, sell = c.sell, rank = c.rank, open = Rep.rank(sim) >= int(c.rank)}
	var crate := {}
	if not a.crate.is_empty():
		var c: Dictionary = a.crate
		crate = {crate = c.crate, name = CRATES[c.crate].name, buyer_district = c.buyer_district,
			district_name = Districts.name_of(c.buyer_district), due = c.due, meet = c.meet, ambush = c.ambush,
			pay = price(sim, c.crate, c.buyer_district), guns = CRATES[c.crate].guns}
	return {crates = crates, crate = crate, sold = a.sold, lost = a.lost, rank = Rep.rank(sim)}


## What the buyer in `district` pays for crate `id`: its price, the district's share and the rival's.
static func price(sim: HustlerSim, id: String, district: String) -> int:
	var mult: float = DISTRICT_MULT.get(district, 1.0)
	if _rival_standing(sim, district):
		mult *= RIVAL_GROUND
	return roundi(int(CRATES[id].sell) * mult)


## The meet's ambush chance in percent for a buyer in `district`.
static func ambush_chance(sim: HustlerSim, district: String) -> int:
	var rival := _rival_of(district)
	var anger := int(sim.state.rivals.get(rival, {}).get("anger", 0)) if rival != "" else 0
	return AMBUSH_BASE + anger / AMBUSH_PER_ANGER


func _buy(sim: HustlerSim, a: Dictionary, op: Dictionary) -> String:
	var id: Variant = op.get("crate")
	if not (id is String and CRATES.has(id)):
		return "The dealer has no crate called %s." % str(id)
	var c: Dictionary = CRATES[id]
	if not a.crate.is_empty():
		return "One crate at a time: the %s buyer in %s is still waiting." % [CRATES[a.crate.crate].name.to_lower(),
			Districts.name_of(a.crate.buyer_district)]
	var why := Rep.needs(sim, int(c.rank))
	if why != "":
		return "The dealer doesn't sell crates to just anyone. %s" % why
	if op.get("vehicle_ok") != true:
		return "Bring a stolen van or pickup round to his door first: a crate doesn't go in a pocket."
	if sim.state.dirty_cash < int(c.buy):
		return "The %s is $%d. You have $%d." % [String(c.name).to_lower(), c.buy, sim.state.dirty_cash]
	var from: String = sim.op_district if sim.op_district != "" else "old_town"
	var others: Array[String] = []
	for d: String in Districts.LIST:
		if d != from:
			others.append(d)
	var buyer: String = others[sim._roll(0, others.size() - 1)]
	sim.state.dirty_cash -= int(c.buy)
	a.crate = {crate = id, buyer_district = buyer, due = sim.state.minute + DUE_MINUTES, meet = sim._roll(0, 999999),
		ambush = sim._roll(1, 100) <= ambush_chance(sim, buyer), bought = sim.state.minute}
	sim.events.append({ev = "arms_bought", crate = id, name = c.name, what = String(c.name).to_lower(), price = c.buy,
		district = buyer, district_name = Districts.name_of(buyer), due = a.crate.due, by = _clock(a.crate.due),
		pay = price(sim, id, buyer)})
	return ""


func _sell(sim: HustlerSim, a: Dictionary, op: Dictionary) -> String:
	if a.crate.is_empty():
		return "You've no crate to sell."
	if op.get("at_meet") != true:
		return "The buyer wants the van right by him, and nobody shooting."
	var c: Dictionary = a.crate
	var district: String = c.buyer_district
	var rival_ground := _rival_standing(sim, district)
	var pay := price(sim, c.crate, district)
	sim._earn(RACKET, pay)
	sim._add_heat(int(CRATES[c.crate].heat), district)
	var rival := _rival_of(district)
	if rival_ground:
		var r: Dictionary = sim.state.rivals[rival]
		r.anger = mini(100, int(r.anger) + RIVAL_ANGER)
		_strengthen(sim, rival)
	a.sold = int(a.sold) + 1
	a.crate = {}
	var rival_text := ""
	if rival_ground:
		rival_text = " %s won't like guns going round on their ground." % String(Empire.RIVALS[rival].name).capitalize()
	sim.events.append({ev = "arms_sold", crate = c.crate, name = CRATES[c.crate].name,
		what = String(CRATES[c.crate].name).to_lower(), pay = pay, district = district,
		district_name = Districts.name_of(district), rival = rival if rival_ground else "", rival_text = rival_text})
	return ""


func _lose(sim: HustlerSim, a: Dictionary, why: String) -> void:
	var c: Dictionary = a.crate
	a.crate = {}
	a.lost = int(a.lost) + 1
	sim.events.append({ev = "arms_expired" if why == "late" else "arms_lost", crate = c.crate, name = CRATES[c.crate].name,
		what = String(CRATES[c.crate].name).to_lower(), district = c.buyer_district,
		district_name = Districts.name_of(c.buyer_district), why = why})


## The rival who contests `district` (Empire.DISTRICTS), or "".
static func _rival_of(district: String) -> String:
	return String(Empire.DISTRICTS.get(district, {}).get("rival", ""))


## Whether `district`'s rival is still standing (not broken by Rivals, when that system is in play).
static func _rival_standing(sim: HustlerSim, district: String) -> bool:
	var rival := _rival_of(district)
	if rival == "" or not sim.state.rivals.has(rival):
		return false
	var rivals := SimModules.by_key("rivals")
	if rivals == null:
		return true
	if rivals.has_method("broken"):
		return not rivals.call("broken", sim, rival)
	var r: Variant = data(sim, "rivals").get(rival)
	if r is Dictionary and _number(r.get("strength")):
		return float(r.strength) > 0.0
	return true


## With Rivals in play, `rival` grows stronger on the guns.
static func _strengthen(sim: HustlerSim, rival: String) -> void:
	var rivals := SimModules.by_key("rivals")
	if rivals == null:
		return
	if rivals.has_method("add_strength"):
		rivals.call("add_strength", sim, rival, RIVAL_STRENGTH)
		return
	var r: Variant = data(sim, "rivals").get(rival)
	if r is Dictionary and _number(r.get("strength")):
		r.strength = mini(100, int(r.strength) + RIVAL_STRENGTH)


## "14:00" for game minute `minute` (as the HUD's clock reads).
static func _clock(minute: int) -> String:
	return "%02d:%02d" % [minute / 60 % 24, minute % 60]


static func _number(v: Variant) -> bool:
	return v is int or v is float
