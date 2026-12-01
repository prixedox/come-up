class_name Properties
extends SimModule
## Safehouses the crew buys across the districts (plans/18-full-game-pass.md, safehouses): a bed to
## sleep in away from the motel (lying low there cools its district faster that night), a stash that
## holds product out of reach of the police's raid on the garage and the rivals' looting of what's in
## hand, and a place the rivals and the police come for instead. Block "props":
## {owned: {id: {stash: {product: {units, quality, mix?}}, locker: [weapon ids], cameras: bool,
##   hidden: bool}},
##  lie_low: {district: decay mult} (marked by a night slept in a safehouse, used at the next midnight),
##  police: {id: {due: minute, warned: bool}} (a police raid on that safehouse on its way),
##  cams_due: int (the rival raid whose warning the cameras already moved, by its due minute)}.

## Where each safehouse's door is: ExtraPlaces id PLACE_PREFIX + its id.
const PLACE_PREFIX := "safehouse_"
## id -> {name, district (Districts.LIST), price, clean: bool (paid in clean money, else dirty), stash
## (units the stash holds), lie_low (extra decay mult on top of LIE_LOW, optional), garage (car slots,
## optional), rep (street rep a day it brings, optional)}.
const LIST := {
	"bedsit": {name = "Bedsit", district = "old_town", price = 3000, clean = false, stash = 40},
	"container_loft": {name = "Container loft", district = "docks", price = 2500, clean = false, stash = 60, lie_low = 1.5},
	"house": {name = "House", district = "suburbs", price = 9000, clean = true, stash = 80, garage = 1},
	"apartment": {name = "Apartment", district = "downtown", price = 15000, clean = true, stash = 60, garage = 1, rep = 5},
}
## Upgrade id -> {name, price (dirty), brief}.
const UPGRADES := {
	"cameras": {name = "Cameras", price = 1200, brief = "word of a raid comes 2 hours earlier"},
	"hidden": {name = "Hidden compartment", price = 2000, brief = "a police raid finds only half the stash"},
}
## A night slept in a safehouse: its district's heat decays this much faster at the next midnight.
const LIE_LOW := 1.5
## How much earlier (minutes) cameras see a raid coming.
const CAMERA_MINUTES := 120
## A police raid on a stocked safehouse: from this heat in its district, the nightly chance in percent
## is the heat less POLICE_BASE; it comes between POLICE_DELAY minutes after midnight.
const POLICE_HEAT := 50
const POLICE_BASE := 40
const POLICE_DELAY := Vector2i(8 * 60, 20 * 60)
## The tip-off before a police raid without cameras, in minutes (cameras add CAMERA_MINUTES).
const POLICE_WARN := 30
## Rivals who get into a safehouse take this share of its stash, at most RIVAL_TAKE_MAX units.
const RIVAL_TAKE := 0.5
const RIVAL_TAKE_MAX := 24


func key() -> String:
	return "props"


func fresh() -> Dictionary:
	return {owned = {}, lie_low = {}, police = {}, cams_due = -1}


func read(d: Dictionary) -> bool:
	var owned: Variant = d.get("owned", {})
	var lie_low: Variant = d.get("lie_low", {})
	var police: Variant = d.get("police", {})
	if not (owned is Dictionary and lie_low is Dictionary and police is Dictionary):
		return false
	var out := {}
	for id: Variant in owned:
		var p: Variant = owned[id]
		if not (id is String and LIST.has(id) and p is Dictionary):
			return false
		var place := _blank()
		var stash: Variant = p.get("stash", {})
		if not stash is Dictionary:
			return false
		for product: Variant in stash:
			var lot: Variant = stash[product]
			if not (product is String and product in Drugs.PRODUCTS and lot is Dictionary and _number(lot.get("units"))
					and _number(lot.get("quality")) and int(lot.units) >= 0):
				return false
			if int(lot.units) == 0:
				continue
			place.stash[product] = {units = int(lot.units), quality = clampf(float(lot.quality), 0.0, 1.0)}
			if lot.get("mix", "") in Drugs.MIXES:
				place.stash[product].mix = String(lot.mix)
		if p.get("locker", []) is Array:
			for w: Variant in p.get("locker", []):
				if w is String:
					place.locker.append(w)
		place.cameras = p.get("cameras", false) == true
		place.hidden = p.get("hidden", false) == true
		out[id] = place
	var lows := {}
	for district: Variant in lie_low:
		if district is String and district in Districts.LIST and _number(lie_low[district]):
			lows[district] = maxf(1.0, float(lie_low[district]))
	var raids := {}
	for id: Variant in police:
		var r: Variant = police[id]
		if id is String and out.has(id) and r is Dictionary and _number(r.get("due")):
			raids[id] = {due = int(r.due), warned = r.get("warned", false) == true}
	d.owned = out
	d.lie_low = lows
	d.police = raids
	d.cams_due = int(d.cams_due) if _number(d.get("cams_due")) else -1
	return true


func ops() -> Array[String]:
	return ["buy_property", "property_upgrade", "stash_put", "stash_take", "property_sleep"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var id: Variant = op.get("id")
	if not (id is String and LIST.has(id)):
		return "no safehouse called %s" % str(id)
	var b: Dictionary = data(sim, key())
	var entry: Dictionary = LIST[id]
	if name == "buy_property":
		return _buy(sim, b, id)
	if not b.owned.has(id):
		return "The %s isn't yours: buy it first ($%d)." % [String(entry.name).to_lower(), entry.price]
	var place: Dictionary = b.owned[id]
	match name:
		"property_upgrade":
			return _upgrade(sim, b, id, op.get("what"))
		"stash_put", "stash_take":
			var product: Variant = op.get("product")
			var units: Variant = op.get("units", 0)
			if not (product is String and product in Drugs.PRODUCTS):
				return "no product called %s" % str(product)
			if not (_number(units) and int(units) > 0 and float(units) == float(int(units))):
				return "units must be a whole number above 0, got %s" % str(units)
			if name == "stash_put":
				return _put(sim, id, place, product, int(units))
			return _take(sim, id, place, product, int(units))
		_:
			return _sleep(sim, b, id, op.get("beds", []))


## Every 24 hours: the apartment's standing on the street, a police raid on a stocked safehouse in a
## hot district, and a rival raid on a safehouse with cameras seen coming earlier. Runs after the
## night's heat decay, so the lie-low marks are spent.
func new_day(sim: HustlerSim) -> void:
	var b: Dictionary = data(sim, key())
	b.lie_low = {}
	for id: String in b.owned:
		var entry: Dictionary = LIST[id]
		if int(entry.get("rep", 0)) > 0:
			Rep.add(sim, int(entry.rep))
		if units_in(b.owned[id]) == 0 or b.police.has(id):
			continue
		var heat := DistrictHeat.of(sim.state, entry.district)
		if heat >= POLICE_HEAT and sim._roll(1, 100) <= heat - POLICE_BASE:
			b.police[id] = {due = sim.state.minute + sim._roll(POLICE_DELAY.x, POLICE_DELAY.y), warned = false}
	_cameras_on_raid(sim, b)


func minute(sim: HustlerSim) -> void:
	var b: Dictionary = data(sim, key())
	for id: String in b.police.keys():
		var r: Dictionary = b.police[id]
		if not b.owned.has(id):
			b.police.erase(id)
			continue
		var warn := POLICE_WARN + (CAMERA_MINUTES if b.owned[id].cameras else 0)
		if not r.warned and sim.state.minute >= int(r.due) - warn:
			r.warned = true
			sim.events.append({ev = "safehouse_tipoff", id = id, name = LIST[id].name, due = r.due, cameras = b.owned[id].cameras})
		if sim.state.minute >= int(r.due):
			b.police.erase(id)
			_police_raid(sim, id, b.owned[id])
	# A rival raid on a safehouse lands here, a minute before Empire.raid_clock would loot what's in hand.
	var raid := sim.state.raid
	if not raid.is_empty() and is_target(String(raid.target)) and sim.state.minute >= int(raid.due):
		var id := id_of(String(raid.target))
		sim.state.raid = {}
		_rival_raid(sim, String(raid.rival), id, b.owned.get(id, {}))


func view(sim: HustlerSim) -> Dictionary:
	var b: Dictionary = data(sim, key())
	var owned := {}
	for id: String in b.owned:
		var place: Dictionary = b.owned[id]
		owned[id] = {stash = place.stash.duplicate(true), stash_units = units_in(place), cap = int(LIST[id].stash),
			locker = place.locker.duplicate(), cameras = place.cameras, hidden = place.hidden}
	var tips := {}
	for id: String in b.police:
		if b.police[id].warned:
			tips[id] = int(b.police[id].due)
	return {owned = owned, police = tips, lie_low = b.lie_low.duplicate()}


# --- read by HustlerSim, Empire and DistrictHeat ----------------------------------------------

## Whether the crew owns safehouse `id`.
static func owns(sim: HustlerSim, id: String) -> bool:
	return data(sim, "props").owned.has(id)


## Where the rivals send their men: a random owned safehouse holding stock (its ExtraPlaces id), else
## the flat, else the garage, else "" (nowhere to raid).
static func raid_target(sim: HustlerSim) -> String:
	var b := data(sim, "props")
	var stocked: Array[String] = []
	for id: String in b.owned:
		if units_in(b.owned[id]) > 0:
			stocked.append(id)
	stocked.sort()
	if not stocked.is_empty():
		return PLACE_PREFIX + stocked[sim._roll(0, stocked.size() - 1)]
	return "flat" if sim.state.has_flat else "garage" if sim.state.has_garage else ""


## The extra decay at midnight in `district` from a night slept in a safehouse there (1.0: none).
static func lie_low_mult(sim: HustlerSim, district: String) -> float:
	return float(data(sim, "props").lie_low.get(district, 1.0))


## Car slots the owned safehouses' garages give.
static func garage_slots(sim: HustlerSim) -> int:
	var out := 0
	for id: String in data(sim, "props").owned:
		out += int(LIST[id].get("garage", 0))
	return out


## Whether raid target `target` (HustlerState.raid.target) is a safehouse.
static func is_target(target: String) -> bool:
	return target.begins_with(PLACE_PREFIX) and LIST.has(id_of(target))


## The safehouse id of ExtraPlaces id `place`.
static func id_of(place: String) -> String:
	return place.trim_prefix(PLACE_PREFIX)


## How a raid target reads: "flat", "garage" or a safehouse's name in lower case.
static func target_name(target: String) -> String:
	return String(LIST[id_of(target)].name).to_lower() if is_target(target) else target


## Units held in an owned safehouse's stash (a block entry or its view).
static func units_in(place: Dictionary) -> int:
	var out := 0
	for product: String in place.get("stash", {}):
		out += int(place.stash[product].units)
	return out


# --- requests --------------------------------------------------------------------------------

func _buy(sim: HustlerSim, b: Dictionary, id: String) -> String:
	var entry: Dictionary = LIST[id]
	if b.owned.has(id):
		return "The %s is yours already." % String(entry.name).to_lower()
	if entry.clean:
		if sim.state.clean_cash < int(entry.price):
			return "The %s is $%d, in clean money: no agent takes a bag of cash for it." % [String(entry.name).to_lower(), entry.price]
		sim.state.clean_cash -= int(entry.price)
	elif not sim._try_pay(int(entry.price)):
		return "The %s is $%d cash." % [String(entry.name).to_lower(), entry.price]
	b.owned[id] = _blank()
	sim.events.append({ev = "property_bought", id = id, name = entry.name, district = entry.district, price = entry.price})
	return ""


func _upgrade(sim: HustlerSim, b: Dictionary, id: String, what: Variant) -> String:
	if not (what is String and UPGRADES.has(what)):
		return "no upgrade called %s, expected one of %s" % [str(what), UPGRADES.keys()]
	var place: Dictionary = b.owned[id]
	var upgrade: Dictionary = UPGRADES[what]
	if place[what]:
		return "The %s has %s already." % [String(LIST[id].name).to_lower(), String(upgrade.name).to_lower()]
	if not sim._try_pay(int(upgrade.price)):
		return "%s cost $%d cash." % [upgrade.name, upgrade.price]
	place[what] = true
	sim.events.append({ev = "property_upgraded", id = id, name = LIST[id].name, what = what, upgrade = upgrade.name, brief = upgrade.brief})
	return ""


func _put(sim: HustlerSim, id: String, place: Dictionary, product: String, units: int) -> String:
	var lot: Dictionary = sim.state.stock.get(product, {})
	if lot.is_empty() or int(lot.units) <= 0:
		return "No %s in hand to stash." % Drugs.name_of(product)
	var room := int(LIST[id].stash) - units_in(place)
	if room <= 0:
		return "The %s's stash is full (%d units)." % [String(LIST[id].name).to_lower(), LIST[id].stash]
	var moved := mini(units, mini(int(lot.units), room))
	_merge(place.stash, product, moved, lot)
	lot.units -= moved
	if lot.units <= 0:
		sim.state.stock.erase(product)
	sim.events.append({ev = "stash_moved", id = id, name = LIST[id].name, product = product, units = moved, put = true,
		stashed = units_in(place), cap = LIST[id].stash})
	return ""


func _take(sim: HustlerSim, id: String, place: Dictionary, product: String, units: int) -> String:
	var lot: Dictionary = place.stash.get(product, {})
	if lot.is_empty():
		return "No %s in the %s's stash." % [Drugs.name_of(product), String(LIST[id].name).to_lower()]
	var moved := mini(units, int(lot.units))
	_merge(sim.state.stock, product, moved, lot)
	lot.units -= moved
	if lot.units <= 0:
		place.stash.erase(product)
	sim.events.append({ev = "stash_moved", id = id, name = LIST[id].name, product = product, units = moved, put = false,
		stashed = units_in(place), cap = LIST[id].stash})
	return ""


## Sleeps the night in safehouse `id`: its district lies low, and so do those of `beds` (the other
## safehouses players sleep in, stamped by the host).
func _sleep(sim: HustlerSim, b: Dictionary, id: String, beds: Variant) -> String:
	var marked: Array[String] = [id]
	if beds is Array:
		for other: Variant in beds:
			if other is String and b.owned.has(other) and not other in marked:
				marked.append(other)
	var before: Dictionary = b.lie_low.duplicate()
	for bed in marked:
		var district: String = LIST[bed].district
		b.lie_low[district] = maxf(float(b.lie_low.get(district, 1.0)), LIE_LOW * float(LIST[bed].get("lie_low", 1.0)))
	# The morning comes inside sleep(): the event goes first so it reads before the night's news.
	var at := sim.events.size()
	sim.events.append({ev = "safehouse_slept", id = id, name = LIST[id].name})
	var err := sim.sleep(id)
	if err != "":
		b.lie_low = before
		sim.events.remove_at(at)
	return err


# --- raids -----------------------------------------------------------------------------------

## The police kick the door in: the whole stash seized, or half with a hidden compartment.
func _police_raid(sim: HustlerSim, id: String, place: Dictionary) -> void:
	var seized := 0
	for product: String in place.stash.keys():
		var lot: Dictionary = place.stash[product]
		var taken: int = lot.units if not place.hidden else ceili(lot.units / 2.0)
		lot.units -= taken
		seized += taken
		if lot.units <= 0:
			place.stash.erase(product)
	sim.events.append({ev = "safehouse_raided", id = id, name = LIST[id].name, units = seized, hidden = place.hidden,
		left = units_in(place)})


## A rival raid nobody met at safehouse `id`: they take a share of the stash.
func _rival_raid(sim: HustlerSim, rival: String, id: String, place: Dictionary) -> void:
	var name := String(LIST.get(id, {name = "safehouse"}).name).to_lower()
	var total := units_in(place)
	if total == 0:
		sim.events.append({ev = "rival_hit", rival = rival, what = "tossed your %s and found nothing" % name})
		return
	var to_take := mini(RIVAL_TAKE_MAX, ceili(total * RIVAL_TAKE))
	var taken := 0
	for product: String in place.stash.keys():
		if to_take <= 0:
			break
		var lot: Dictionary = place.stash[product]
		var n := mini(to_take, int(lot.units))
		lot.units -= n
		to_take -= n
		taken += n
		if lot.units <= 0:
			place.stash.erase(product)
	sim.events.append({ev = "rival_hit", rival = rival, what = "broke into your %s and took %d units from the stash" % [name, taken]})


## A rival raid just sent to a safehouse with cameras: seen 2 hours earlier, so it is due that much
## later than its warning says it would be.
func _cameras_on_raid(sim: HustlerSim, b: Dictionary) -> void:
	var raid := sim.state.raid
	if raid.is_empty() or not is_target(String(raid.target)) or int(raid.due) == int(b.cams_due):
		return
	var place: Dictionary = b.owned.get(id_of(String(raid.target)), {})
	if not place.get("cameras", false):
		return
	raid.due = int(raid.due) + CAMERA_MINUTES
	b.cams_due = raid.due
	for e in sim.events:
		if e.get("ev") == "raid_coming" and e.get("target") == raid.target:
			e.due = raid.due
			e.cameras = true


# --- helpers ---------------------------------------------------------------------------------

static func _blank() -> Dictionary:
	return {stash = {}, locker = [], cameras = false, hidden = false}


## Adds `units` of `from` (a lot: quality, maybe a mix) to `to[product]`, the quality averaged by units.
## Lots of different mixes make plain product, as a fresh batch does in hand.
static func _merge(to: Dictionary, product: String, units: int, from: Dictionary) -> void:
	if units <= 0:
		return
	if not to.has(product):
		to[product] = {units = units, quality = float(from.quality)}
		if from.has("mix"):
			to[product].mix = from.mix
		return
	var lot: Dictionary = to[product]
	if lot.get("mix", "") != from.get("mix", ""):
		lot.erase("mix")
	lot.quality = (float(lot.quality) * int(lot.units) + float(from.quality) * units) / (int(lot.units) + units)
	lot.units = int(lot.units) + units


static func _number(v: Variant) -> bool:
	return v is int or v is float
