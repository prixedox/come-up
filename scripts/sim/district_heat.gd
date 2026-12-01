class_name DistrictHeat
extends RefCounted
## Heat by part of town (HustlerState.heat_by: Districts.LIST id -> 0..100). A crime heats the
## district it was done in, scaled by how thick the police are there (Districts.LIST police). Each
## district cools on its own at midnight, faster where nothing happened that day. HustlerState.heat
## stays as the hottest district's heat, so the investigation, the bribe price and everything that
## reads it keep working; when something sets it directly (the Boss layer's captain), sync() moves
## every district by the difference. Static only: the state lives in HustlerState.


## Every district at `value`.
static func filled(value: int) -> Dictionary:
	var out := {}
	for id: String in Districts.LIST:
		out[id] = clampi(value, 0, 100)
	return out


## The district a crime lands in: `district` when it is a part of town, else where the request
## being applied was made (HustlerSim.op_district), else Old Town.
static func where(sim: HustlerSim, district := "") -> String:
	if district in Districts.LIST:
		return district
	return sim.op_district if sim.op_district in Districts.LIST else "old_town"


## `amount` of heat as the police in `district` see it: rounded, at least 1 for any crime.
static func scaled(amount: int, district: String) -> int:
	if amount <= 0:
		return 0
	return maxi(1, roundi(amount * float(Districts.LIST[district].police)))


## `district`'s heat now.
static func of(state: HustlerState, district: String) -> int:
	sync(state)
	return int(state.heat_by.get(district, state.heat))


## The hottest district's heat.
static func top(heat_by: Dictionary) -> int:
	var out := 0
	for id: String in heat_by:
		out = maxi(out, int(heat_by[id]))
	return out


## Brings heat_by in line with state.heat: missing districts take state.heat, and when state.heat
## was set directly every district moves by the difference. Then state.heat is the hottest again.
static func sync(state: HustlerState) -> void:
	for id: String in Districts.LIST:
		if not state.heat_by.has(id):
			state.heat_by[id] = state.heat
	var delta := state.heat - top(state.heat_by)
	if delta != 0:
		for id: String in state.heat_by:
			state.heat_by[id] = clampi(int(state.heat_by[id]) + delta, 0, 100)
	state.heat = top(state.heat_by)


## A crime of `amount` heat in `district` (see where()): that district gets it, scaled by its
## police. Returns the heat it brought.
static func add(sim: HustlerSim, amount: int, district := "") -> int:
	var state := sim.state
	sync(state)
	var id := where(sim, district)
	var heat := scaled(amount, id)
	state.heat_by[id] = mini(100, int(state.heat_by[id]) + heat)
	state.crime_in[id] = true
	state.heat = top(state.heat_by)
	return heat


## Midnight: each district loses heat_decay_percent of its heat, half as much again where no
## crime was done that day, or heat_lie_low_percent everywhere after a day without any crime.
static func decay(sim: HustlerSim) -> void:
	var state := sim.state
	sync(state)
	for id: String in state.heat_by:
		var heat: int = state.heat_by[id]
		if heat == 0:
			continue
		var percent := float(sim.config.heat_decay_percent)
		if not state.crime_today:
			percent = float(sim.config.heat_lie_low_percent)
		elif not state.crime_in.has(id):
			percent *= 1.5
		# A night slept in a safehouse here (Properties).
		percent *= Properties.lie_low_mult(sim, id)
		state.heat_by[id] = maxi(0, heat - maxi(1, floori(heat * percent / 100.0)))
	state.crime_in.clear()
	state.heat = top(state.heat_by)


## Takes `amount` off every district (a bribe).
static func lower_all(state: HustlerState, amount: int) -> void:
	sync(state)
	for id: String in state.heat_by:
		state.heat_by[id] = maxi(0, int(state.heat_by[id]) - amount)
	state.heat = top(state.heat_by)


## Every district at `value` (what a raid leaves).
static func set_all(state: HustlerState, value: int) -> void:
	state.heat_by = filled(value)
	state.heat = top(state.heat_by)


## Reads heat_by and crime_in from save `d` into `s` (after s.heat is read). A save from before
## districts had heat, or a malformed entry, gets the old single heat in every district.
static func read(d: Dictionary, s: HustlerState) -> void:
	s.heat_by = filled(s.heat)
	var saved: Variant = d.get("heat_by")
	if saved is Dictionary:
		for id: Variant in saved:
			var heat: Variant = saved[id]
			if id in Districts.LIST and (heat is float or heat is int):
				s.heat_by[String(id)] = clampi(int(heat), 0, 100)
			else:
				push_warning("DistrictHeat: save has heat %s for %s, ignored" % [str(heat), str(id)])
	s.crime_in = {}
	var crimes: Variant = d.get("crime_in")
	if crimes is Dictionary:
		for id: Variant in crimes:
			if id in Districts.LIST:
				s.crime_in[String(id)] = true
	s.heat = top(s.heat_by)


## One line on the other districts' heat for the HUD, hottest first: "" when they are all cold.
static func elsewhere(heat_by: Dictionary, here: String) -> String:
	var ids := heat_by.keys().filter(func(id: Variant) -> bool:
		return id != here and id in Districts.LIST and int(heat_by[id]) > 0)
	if ids.is_empty():
		return ""
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return int(heat_by[a]) > int(heat_by[b]))
	return "Heat elsewhere: %s" % ", ".join(ids.map(func(id: Variant) -> String:
		return "%s %d" % [Districts.name_of(id), int(heat_by[id])]))
