class_name Garage
extends SimModule
## Cars the crew keeps instead of selling: a re-VINned stolen car parked in the garage can be kept
## (keep_car), tuned at the mod shop (buy_mod: engine stages, armour, tyres, paint) and given back
## to the books to sell (unkeep). Any car can be resprayed at the mod shop (respray): dirty cash,
## the wanted stars gone when no police car saw it go in, and a little heat off the district once a
## day. A kept car with a stage 2 engine stands in for a heist's getaway car prep, and a heist
## finished with it waiting nearby takes a tenth more.
##
## Block "garage": {cars: [{kind, seed, tier, value, mods: {engine 0-3, armour, tyres, colour}}],
## respray_day}. The world matches kept cars by kind and seed (ModShopJob), so it needs no ids.

const KEY := "garage"
## Kept-car slots the rented garage gives; each owned safehouse with a garage slot adds its own.
const BASE_SLOTS := 2
const MAX_SLOTS := 6
## The mods the shop fits, in the order the shop's G cycles them.
const MODS: Array[String] = ["engine", "armour", "tyres", "paint"]
## Clean cash for engine stage 1, 2 and 3 (index 0 is stock).
const ENGINE_PRICES: Array[int] = [0, 800, 1800, 3500]
const ARMOUR_PRICE := 2500
const TYRES_PRICE := 900
const PAINT_PRICE := 300
## Dirty cash for a respray, and the heat it takes off the district (once a day).
const RESPRAY_PRICE := 300
const RESPRAY_HEAT := 5
## The engine stage a kept car needs to count as a heist's getaway car.
const GETAWAY_ENGINE := 2
## The share of a heist's take a kept getaway car adds when it was used.
const GETAWAY_TAKE := 0.1
## What each mod reads as.
const MOD_NAMES := {engine = "Engine", armour = "Armour plating", tyres = "Sport tyres", paint = "New paint"}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {cars = [], respray_day = -1}


func read(d: Dictionary) -> bool:
	var cars: Variant = d.get("cars", [])
	var day: Variant = d.get("respray_day", -1)
	if not (cars is Array and (day is int or day is float)):
		return false
	var out := []
	for c: Variant in cars:
		var car := _read_car(c)
		if car.is_empty():
			push_warning("Garage: save has kept car %s, dropped" % str(c))
			continue
		out.append(car)
	d.cars = out.slice(0, MAX_SLOTS)
	d.respray_day = int(day)
	return true


func ops() -> Array[String]:
	return ["keep_car", "unkeep", "buy_mod", "respray"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var g: Dictionary = data(sim, KEY)
	match name:
		"keep_car":
			return _keep(sim, g, op)
		"unkeep":
			return _unkeep(sim, g, op)
		"buy_mod":
			return _buy_mod(sim, g, op)
		_:
			return _respray(sim, g, op)


## After a heist finished with a kept getaway car waiting (ModShopJob stamps op.kept_getaway): a
## tenth more on the take.
func on_op(sim: HustlerSim, op: Dictionary) -> void:
	if op.get("op") != "heist_finish" or op.get("kept_getaway") != true or not has_getaway(sim):
		return
	for i in range(sim.events.size() - 1, -1, -1):
		var e: Dictionary = sim.events[i]
		if e.ev != "heist_done" or e.get("heist") != op.get("heist"):
			continue
		var bonus := roundi(int(e.take) * GETAWAY_TAKE)
		if bonus > 0:
			sim._earn("heists", bonus)
			e.take = int(e.take) + bonus
			e.getaway = bonus
			sim.events.append({ev = "getaway_bonus", heist = e.heist, bonus = bonus})
		return


func view(sim: HustlerSim) -> Dictionary:
	var g: Dictionary = data(sim, KEY)
	var cars := []
	for c: Dictionary in g.cars:
		cars.append({kind = c.kind, seed = c.seed, value = c.value, mods = c.mods.duplicate(),
			name = name_of(c.kind)})
	return {cars = cars, slots = slots(sim), getaway = has_getaway(sim)}


## How many cars the crew may keep now: BASE_SLOTS with the garage rented, plus a slot for each
## owned safehouse that has one (Properties, block "props", when that system is in the game).
static func slots(sim: HustlerSim) -> int:
	var out := BASE_SLOTS if sim.state.has_garage else 0
	var props := SimModules.by_key("props")
	var owned: Variant = sim.state.ext.get("props", {}).get("owned", {}) if sim.state.ext.get("props") is Dictionary else {}
	if props != null and owned is Dictionary:
		var list: Variant = props.get_script().get_script_constant_map().get("LIST", {})
		if list is Dictionary:
			for id: Variant in owned:
				var entry: Variant = list.get(id, {})
				if entry is Dictionary:
					out += int(entry.get("garage", entry.get("garage_slot", entry.get("garage_slots", 0))))
	return mini(out, MAX_SLOTS)


## Whether a kept car is tuned enough to be a heist's getaway car.
static func has_getaway(sim: HustlerSim) -> bool:
	for c: Dictionary in data(sim, KEY).cars:
		if int(c.mods.engine) >= GETAWAY_ENGINE:
			return true
	return false


## Whether heist prep `prep` is done by a kept car (HustlerSim.heist_blocker and next_prep).
static func covers(sim: HustlerSim, prep: String) -> bool:
	return prep == "getaway_car" and has_getaway(sim)


## The shown name of car kind `kind`.
static func name_of(kind: String) -> String:
	var spec := CarSpecs.get_spec(StringName(kind)) if HustlerOps.CAR_TIERS.has(StringName(kind)) else {}
	return String(spec.get("name", kind)).to_lower()


## The clean-cash price of mod `mod` at `level`.
static func price_of(mod: String, level: int) -> int:
	match mod:
		"engine":
			return ENGINE_PRICES[clampi(level, 0, ENGINE_PRICES.size() - 1)]
		"armour":
			return ARMOUR_PRICE
		"tyres":
			return TYRES_PRICE
		_:
			return PAINT_PRICE


## The stock mods of a newly kept car.
static func stock_mods() -> Dictionary:
	return {engine = 0, armour = false, tyres = false, colour = 0}


func _keep(sim: HustlerSim, g: Dictionary, op: Dictionary) -> String:
	var room := slots(sim)
	if room == 0:
		return "Kept cars live in the garage: rent it first."
	if g.cars.size() >= room:
		return "The garage has room for %d kept cars. Let one go first (G by it)." % room
	# Stamped by ModShopJob.host_op from the world car the request names: never the guest's word.
	var keep: Variant = op.get("keep", {})
	if not (keep is Dictionary and keep.get("id") is int and keep.get("kind") is String and keep.get("seed") is int):
		return "Park the re-VINned car on the garage floor, get out, then keep it."
	var car := sim.stolen_car(keep.id)
	if car.is_empty():
		return "That car isn't on your books."
	if not car.revinned:
		return "Its old VIN would get you pulled over: give it a new one first."
	if car.working_until >= 0:
		return "Someone is working on that car."
	if car.parts_off > 0:
		return "Not with parts off it."
	if not HustlerOps.CAR_TIERS.has(StringName(keep.kind)):
		return "That's no car to keep."
	sim.state.stolen_cars.erase(car)
	g.cars.append({kind = keep.kind, seed = keep.seed, tier = int(car.tier), value = int(car.value), mods = stock_mods()})
	sim.events.append({ev = "car_kept", car = str(op.get("car", "")), i = g.cars.size() - 1, kind = keep.kind,
		name = name_of(keep.kind), kept = g.cars.size(), slots = room})
	return ""


func _unkeep(sim: HustlerSim, g: Dictionary, op: Dictionary) -> String:
	var i := _index(g, op)
	if i < 0:
		return "No kept car by that number."
	if op.get("at_garage") != true:
		return "Bring it to the garage first."
	var c: Dictionary = g.cars[i]
	var id := sim._add_stolen_car(HustlerOps.CAR_TIERS[StringName(c.kind)])
	var car := sim.stolen_car(id)
	car.value = int(c.value)
	car.revinned = true
	car.kind = c.kind
	car.seed = int(c.seed)
	g.cars.remove_at(i)
	sim.events.append({ev = "car_unkept", car = str(op.get("car", "")), id = id, name = name_of(c.kind)})
	return ""


func _buy_mod(sim: HustlerSim, g: Dictionary, op: Dictionary) -> String:
	var i := _index(g, op)
	if i < 0:
		return "No kept car by that number."
	if op.get("at_shop") != true:
		return "Drive it into the mod shop's bay first."
	var mod: Variant = op.get("mod")
	if not mod in MODS:
		return "The shop fits %s, not %s." % [", ".join(MODS), str(mod)]
	var mods: Dictionary = g.cars[i].mods
	var level := int(op.get("level", 1)) if (op.get("level") is int or op.get("level") is float) else 1
	match mod:
		"engine":
			if int(mods.engine) >= ENGINE_PRICES.size() - 1:
				return "The engine is as hot as it gets."
			if level <= int(mods.engine) or level >= ENGINE_PRICES.size():
				return "Stage %d is the next one for this engine." % (int(mods.engine) + 1)
		"armour", "tyres":
			if mods[mod]:
				return "It has %s already." % MOD_NAMES[mod].to_lower()
			level = 1
		_:
			level = 1
	var price := price_of(mod, level)
	if sim.state.clean_cash < price:
		return "That's $%d clean. The shop doesn't take bags of notes." % price
	sim.state.clean_cash -= price
	match mod:
		"engine":
			mods.engine = level
		"armour", "tyres":
			mods[mod] = true
		_:
			mods.colour = sim._roll(1, 99999)
	sim.events.append({ev = "mod_fitted", i = i, mod = mod, level = level, price = price, name = name_of(g.cars[i].kind),
		mod_name = MOD_NAMES[mod] + (" stage %d" % level if mod == "engine" else "")})
	return ""


func _respray(sim: HustlerSim, g: Dictionary, op: Dictionary) -> String:
	if op.get("at_shop") != true or not op.get("car") is String or op.car == "":
		return "Drive the car into the mod shop's bay first."
	if not sim._try_pay(RESPRAY_PRICE):
		return "A respray is $%d, cash." % RESPRAY_PRICE
	var colour := sim._roll(1, 99999)
	var i := int(op.get("kept_i", -1)) if (op.get("kept_i") is int or op.get("kept_i") is float) else -1
	if i >= 0 and i < g.cars.size():
		g.cars[i].mods.colour = colour
	var heat_off := 0
	if g.respray_day != sim.state.day():
		g.respray_day = sim.state.day()
		var state := sim.state
		DistrictHeat.sync(state)
		var district := DistrictHeat.where(sim)
		heat_off = mini(RESPRAY_HEAT, int(state.heat_by.get(district, 0)))
		state.heat_by[district] = int(state.heat_by.get(district, 0)) - heat_off
		state.heat = DistrictHeat.top(state.heat_by)
	sim.events.append({ev = "resprayed", car = op.car, colour = colour, cleared = op.get("unseen") == true, heat_off = heat_off})
	return ""


## The kept car op.i names, or -1.
static func _index(g: Dictionary, op: Dictionary) -> int:
	var i: Variant = op.get("i")
	if not (i is int or i is float) or int(i) < 0 or int(i) >= g.cars.size():
		return -1
	return int(i)


## A kept car from a save, checked and normalised, or {}.
static func _read_car(c: Variant) -> Dictionary:
	if not c is Dictionary:
		return {}
	var kind: Variant = c.get("kind")
	var mods: Variant = c.get("mods", {})
	if not (kind is String and HustlerOps.CAR_TIERS.has(StringName(kind)) and mods is Dictionary):
		return {}
	for field: String in ["seed", "tier", "value"]:
		if not (c.get(field) is int or c.get(field) is float):
			return {}
	var engine: Variant = mods.get("engine", 0)
	var colour: Variant = mods.get("colour", 0)
	if not ((engine is int or engine is float) and (colour is int or colour is float)):
		return {}
	return {kind = kind, seed = int(c.seed), tier = int(c.tier), value = maxi(0, int(c.value)),
		mods = {engine = clampi(int(engine), 0, ENGINE_PRICES.size() - 1), armour = mods.get("armour", false) == true,
			tyres = mods.get("tyres", false) == true, colour = maxi(0, int(colour))}}
