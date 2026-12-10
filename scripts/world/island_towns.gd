class_name IslandTowns
extends RefCounted
## The island's settlements (spec.md § The five cities, Towns, Villages), each grown by Settlement from its
## footprint and seeds and joined to the roads already laid: the City's organic quarters round District's grid
## (plan.md decision 1), the four other cities, the ten towns and the twenty-two villages. add() grows them in
## that fixed order, one RNG each (seeded from its spec), each footprint clipped clear of the ones before, so
## the same island always grows the same towns. It runs after the roads and before IslandPlaces (whose woods
## and fields keep off the zones) and grade().

## The City's quarters, grown in the concept's order (concept3.gd `_city`; the Docks lie under the grid):
## blobs and seeds in metres (spec.md), cut clear of the grid (CITY_CLEAR).
const QUARTERS: Array[Dictionary] = [
	# Downtown's north end: broad, barely bending streets of tall terraces over the ring.
	{name = "Downtown", seed = 1001, style = &"quarter",
		blobs = [[Vector2(4283, 4100), 220.0, 163.0, 0.3], [Vector2(4400, 4000), 134.0, 115.0, 0.0]],
		seeds = [[Vector2(4283, 4100), 0.15], [Vector2(4283, 4100), 1.72], [Vector2(4283, 4100), 3.29], [Vector2(4283, 4100), 4.86]]},
	# The Old Town west of the grid: crooked lanes packed with terraced houses, red roofs.
	{name = "Old Town", seed = 1018, style = &"harbour",
		blobs = [[Vector2(3983, 4067), 220.0, 163.0, -0.3], [Vector2(3883, 3917), 134.0, 115.0, 0.5]],
		seeds = [[Vector2(4000, 4067), 0.3], [Vector2(4000, 4067), 2.0], [Vector2(4000, 4067), 3.6], [Vector2(4000, 4067), 5.0]]},
	{name = "Eastside", seed = 1035, style = &"quarter",
		blobs = [[Vector2(4583, 3883), 192.0, 153.0, 0.4], [Vector2(4500, 3758), 125.0, 96.0, 0.0]],
		seeds = [[Vector2(4567, 3883), 0.6], [Vector2(4567, 3883), 2.2], [Vector2(4567, 3883), 3.8]]},
	# Big villas on lanes winding round the hill north of the City.
	{name = "Crown Hills", seed = 1069, style = &"villas",
		blobs = [[Vector2(4100, 3817), 230.0, 115.0, -0.15], [Vector2(4300, 3817), 134.0, 96.0, 0.3]],
		seeds = [[Vector2(4117, 3817), 0.0], [Vector2(4117, 3817), 3.1]]},
	# Southgate's suburbs west of the grid (the rest of the concept's lies under it), round a paved square. The
	# stadium stands on open ground west of them (IslandSites): its 130 x 100 m would cut the seeds off here.
	{name = "Southgate", seed = 1086, style = &"desert",
		blobs = [[Vector2(4083, 4433), 288.0, 153.0, 0.2], [Vector2(3950, 4600), 150.0, 110.0, 0.0]],
		seeds = [[Vector2(4050, 4433), 1.4], [Vector2(3990, 4470), 3.2]],
		reserved = [{at = Vector2(4000, 4400), radii = Vector2(46, 33), rot = 0.4, surface = &"concrete"}]},
]
## The four other cities (spec.md): their footprints, seeds and specials' ground (left free for stage 4's
## citadel and hotel).
const CITIES: Array[Dictionary] = [
	# Old harbour city of crooked lanes on the shelf between Gull Fjord and the Spire's flank (WorldMap.TERRACES),
	# the citadel above it.
	{name = "Gullhaven", seed = 2002, style = &"harbour",
		blobs = [[Vector2(1500, 550), 200.0, 125.0, 0.2], [Vector2(1633, 733), 133.0, 200.0, -0.4], [Vector2(1800, 550), 142.0, 92.0, -0.3],
			[Vector2(1500, 867), 100.0, 142.0, 0.5], [Vector2(1767, 867), 92.0, 75.0, 0.0]],
		seeds = [[Vector2(1400, 550), 0.15], [Vector2(1400, 550), 0.95], [Vector2(1400, 550), 1.6], [Vector2(1633, 750), -1.1],
			[Vector2(1633, 750), 2.3], [Vector2(1633, 750), 0.4]],
		reserved = [{at = Vector2(1825, 758), radii = Vector2(46, 46), rot = 0.0}]},
	# The neon desert city strung along the Strip (its first seed), looping suburbs off it.
	{name = "Mirage", seed = 3003, style = &"desert",
		blobs = [[Vector2(1367, 3133), 200.0, 133.0, 0.5], [Vector2(1617, 3267), 267.0, 167.0, 0.45], [Vector2(1883, 3417), 217.0, 158.0, 0.6],
			[Vector2(2100, 3550), 150.0, 100.0, 0.3], [Vector2(1683, 3067), 142.0, 108.0, -0.2], [Vector2(1767, 3550), 133.0, 92.0, 0.1]],
		seeds = [[Vector2(1267, 3100), 0.42], [Vector2(1667, 3308), 2.1], [Vector2(1917, 3450), -1.0], [Vector2(1467, 3200), -1.4]]},
	# The canal city on the delta: its streets stop at the canals (CANAL).
	{name = "Marshport", seed = 4004, style = &"delta",
		blobs = [[Vector2(3133, 4383), 158.0, 133.0, 0.3], [Vector2(3217, 4617), 233.0, 175.0, -0.2], [Vector2(3083, 4817), 200.0, 108.0, 0.15],
			[Vector2(3367, 4767), 142.0, 100.0, -0.5]],
		seeds = [[Vector2(3083, 4367), 0.2], [Vector2(3292, 4500), 2.9], [Vector2(3033, 4650), -0.3], [Vector2(3350, 4767), 3.3],
			[Vector2(3150, 4867), -1.4], [Vector2(3217, 4600), 1.2]], canals = true},
	# Villas below the hotel's crown on Cape Heights. Its ridges fall 25-35 % (too steep for a lane at 7 % or a
	# villa on 1.2 m), so the villas stand on the shelf at the crown's north-west foot (WorldMap.TERRACES) and on
	# the gentle ground south of it down to R15's south leg; their lanes leave R15 along the concept's ridge
	# headings (south, south-west, west, north-west), the crown kept for the hotel. Its lanes are straighter than
	# Crown Hills' (so side lanes find mid-leg junctions), closer and fuller (the concept's gap is 26 m).
	{name = "Highcliff", seed = 5005, style = &"villas",
		tune = {turn = 0.2, side_turn = 0.3, gap = 36.0, fill = 0.85, spacing = Vector2(5, 14)},
		blobs = [[Vector2(4483, 1666), 116.0, 83.0, 0.0], [Vector2(4330, 1620), 150.0, 175.0, 0.0], [Vector2(4270, 1990), 250.0, 90.0, 1.5],
			[Vector2(4355, 1809), 160.0, 70.0, 2.3]],
		seeds = [[Vector2(4300, 1655), 1.65], [Vector2(4300, 1655), -1.5], [Vector2(4290, 2250), -1.65], [Vector2(4400, 1600), -2.55],
			[Vector2(4300, 1655), 3.0]],
		reserved = [{at = Vector2(4483, 1667), radii = Vector2(40, 30), rot = 0.0}]},
]
## The towns (spec.md § Towns, concept3.gd `_town`): [name, centre, streets out of it, reach (m), seed]. Strand
## Resort is moved from under the City's beach front to the strand west of the grid, along R14.
const TOWNS: Array = [
	["Millbrook", Vector2(2167, 2333), 6, 158.0, 1], ["Baywater", Vector2(933, 2833), 5, 133.0, 2],
	["Harbourside", Vector2(3983, 2600), 5, 125.0, 4], ["Ridgeway", Vector2(3333, 1333), 4, 117.0, 5],
	["Pinecrest", Vector2(1750, 1500), 4, 92.0, 7], ["Strand Resort", Vector2(3900, 4810), 4, 92.0, 8],
	["Ashford", Vector2(800, 4933), 3, 75.0, 9], ["Riverbend", Vector2(3600, 3917), 4, 100.0, 10],
	["Seabreeze", Vector2(4800, 4000), 3, 83.0, 11], ["Northside", Vector2(4333, 3583), 2, 67.0, 12],
]
## The villages (spec.md § Villages): [name, centre, houses]. Cove End stands on Route 1 by Kettle Reservoir's
## north shore (the Kettle hills fall to the sea all along the north coast; IslandRoads drops R17).
const VILLAGES: Array = [
	["Westcliff", Vector2(300, 1667), 10], ["Lakeside", Vector2(1300, 1967), 9], ["Oakridge", Vector2(1083, 2167), 10],
	["Castleton", Vector2(2800, 1850), 7], ["Brookside", Vector2(2833, 2750), 10], ["Hay Hollow", Vector2(1750, 2750), 8],
	["Redrock", Vector2(1150, 3000), 9], ["Silverton", Vector2(567, 3417), 9], ["Mesa Springs", Vector2(1067, 4067), 8],
	["Saltby", Vector2(2533, 3067), 10], ["Westshore", Vector2(2083, 3833), 8], ["Beacon", Vector2(233, 4367), 6],
	["Cove End", Vector2(3470, 625), 10], ["Elm Ford", Vector2(3467, 2317), 8], ["Gorge Halt", Vector2(3583, 1767), 6],
	["Cape Marina", Vector2(4500, 567), 9], ["Lighthouse", Vector2(4933, 283), 7], ["Northbank", Vector2(2333, 383), 8],
	["Fernhill", Vector2(2500, 1600), 6], ["Pinegate", Vector2(633, 550), 8], ["Inlet Rest", Vector2(2867, 3800), 6],
	["Vineyard", Vector2(3833, 2867), 7],
]
## The most streets a city or a City quarter grows (Settlement's `streets`): fewer than its footprint holds, to
## keep the layout's build in plan.md's budget (each street costs its legs in grade() and its houses in growing).
const CITY_STREETS := 34
const QUARTER_STREETS := 22
## Towns grow over their concept reach times this: the game's streets lie twice the concept's apart.
const TOWN_SCALE := 1.3
## A village's lane runs this far either side of its middle, plus VILLAGE_HOUSE metres per house.
const VILLAGE_REACH := 50.0
const VILLAGE_HOUSE := 5.0
## A village whose middle lies within this of a road lies along it.
const VILLAGE_ROAD := 60.0
## A town or village whose middle lies further than SEED_REACH from a road starts its first street on the
## nearest road and heads in; one further than LINK_MOST is moved in to that distance.
const LINK_MOST := 160.0
## A town or village whose middle's ground falls more than SETTLE_STEEP (over SETTLE_LOOK round it) settles on
## the gentlest ground within SETTLE_REACH (rings SETTLE_STEP apart) and SETTLE_SHORE inland, each metre moved
## counting as SETTLE_FAVOUR of grade.
const SETTLE_REACH := 160.0
const SETTLE_STEP := 40.0
const SETTLE_LOOK := 50.0
const SETTLE_SHORE := 30.0
const SETTLE_FAVOUR := 0.0004
const SETTLE_STEEP := 0.08
## Settlements keep off District's grid (its RECT grown by this): the ring road round it lies in the quarters'
## footprints, so their streets can end on it.
const CITY_CLEAR := 3.0
## Settlements keep this far inside the coast (the sea's shore is no street).
const SHORE := 12.0
## Marshport's canals: from CANAL_FROM south in CANAL_STEP legs, drifting back to south, a few side
## channels; cut short CANAL_ROAD_CLEAR from any road (roads keep their planned levels; no new bridges).
const CANAL_FROM := Vector2(3175, 4230)
const CANAL_STEP := 14.0
const CANAL_STEPS := 60
const CANAL_BRANCHES := 3
const CANAL_WIDTH := 12.0
const CANAL_LEVEL := WorldMap.SEA_LEVEL + 1.2
const CANAL_ROAD_CLEAR := 25.0
## Woods keep this far off a settlement's footprint.
const WOOD_CLEAR := 12.0

## What add() grew, in order: Settlement.grow's results (each with its name).
static var grown: Array[Dictionary] = []
## Each grown footprint and its bounds (for contains()).
static var _zones: Array[PackedVector2Array] = []
static var _boxes: Array[Rect2] = []
## What add() changed from the concept: one line each.
static var notes := PackedStringArray()
## How long each settlement took to grow, in ms, by name.
static var timings := {}


## Grows every settlement into `l` on `t`, in names()' order. Roads must be laid already.
static func add(l: EstateLayout, t: IslandTerrain) -> void:
	grown.clear()
	_zones.clear()
	_boxes.clear()
	notes.clear()
	timings.clear()
	for name in names():
		var spec := spec_of(l, t, name)
		if spec.is_empty():
			continue
		if spec.get("canals", false):
			_canals(l, t, spec.seed)
		spec.avoid = avoid() + Array(_zones)
		var t0 := Time.get_ticks_usec()
		var town := Settlement.grow(l, spec, t)
		timings[name] = (Time.get_ticks_usec() - t0) / 1000.0
		if town.is_empty() or town.streets.is_empty() and town.outlines.x == town.outlines.y:
			notes.append("%s: nothing grew" % name)
			continue
		grown.append(town)
		_zones.append(town.zone)
		_boxes.append(Settlement._bounds(town.zone))


## Every settlement's name, in the order add() grows them: the City's quarters, the cities, the towns, the
## villages.
static func names() -> PackedStringArray:
	var out := PackedStringArray()
	for d: Dictionary in QUARTERS + CITIES:
		out.append(d.name)
	for d: Array in TOWNS + VILLAGES:
		out.append(d[0])
	return out


## The Settlement spec for the settlement `name` on `l` as it stands (joined to its roads), but for `avoid` (the
## footprints grown before it, see avoid()); {} (noted) for one off the main island.
static func spec_of(l: EstateLayout, t: IslandTerrain, name: String) -> Dictionary:
	var coast: PackedVector2Array = Geometry2D.offset_polygon(WorldMap.coasts()[0], -SHORE)[0]
	var spec := {}
	for d: Dictionary in QUARTERS + CITIES:
		if d.name == name:
			spec = _spec(l, d)
	for d: Array in TOWNS + VILLAGES:
		if d[0] != name:
			continue
		if not Geometry2D.is_point_in_polygon(d[1], coast):
			notes.append("%s: off the main island, waits for a causeway (plan.md decision 4)" % name)
			return {}
		spec = _town(t, d) if d in TOWNS else _village(l, t, d)
		_link(l, spec, spec.core, true)
	spec.coast = coast
	return spec


## What every settlement keeps out of: District's grid (CITY_CLEAR round it).
static func avoid() -> Array:
	var city := District.RECT.grow(CITY_CLEAR)
	return [PackedVector2Array([city.position, Vector2(city.end.x, city.position.y), city.end, Vector2(city.position.x, city.end.y)])]


## Whether `p` lies in a settlement's footprint grown by `margin` metres.
static func contains(p: Vector2, margin := 0.0) -> bool:
	for i in _zones.size():
		if not _boxes[i].grow(margin).has_point(p):
			continue
		if Geometry2D.is_point_in_polygon(p, _zones[i]):
			return true
		if margin > 0.0 and WorldMap.polygon_distance(p, _zones[i]) > -margin:
			return true
	return false


## The name of the settlement whose footprint holds `p`, or "".
static func name_at(p: Vector2) -> String:
	for i in _zones.size():
		if _boxes[i].has_point(p) and Geometry2D.is_point_in_polygon(p, _zones[i]):
			return grown[i].name
	return ""


## The footprints grown, in order.
static func zones() -> Array[PackedVector2Array]:
	return _zones


## A quarter's or city's spec for Settlement: its reserved ellipses as outlines, joined to the nearest road.
static func _spec(l: EstateLayout, data: Dictionary) -> Dictionary:
	var spec := data.duplicate(true)
	var reserved: Array = []
	for r: Dictionary in data.get("reserved", []):
		reserved.append({points = _ellipse(r.at, r.radii, r.rot)})
	spec.reserved = reserved
	spec.streets = QUARTER_STREETS if data in QUARTERS else CITY_STREETS
	_link(l, spec, spec.seeds[0][0], false)
	return spec


## A town's spec (concept3.gd `_town`): a main blob round its middle and two more beside it, its streets
## leaving the middle evenly round, the first from the nearest road when that lies out of reach.
static func _town(t: IslandTerrain, data: Array) -> Dictionary:
	var name: String = data[0]
	var at := _settle(t, name, data[1])
	var streets: int = data[2]
	var reach: float = data[3] * TOWN_SCALE
	var r := RandomNumberGenerator.new()
	r.seed = data[4] * 977
	var blobs: Array = [[at, reach * 0.8, reach * 0.6, r.randf() * PI]]
	for k in 2:
		blobs.append([at + Vector2(reach * 0.6, 0).rotated(r.randf() * TAU), reach * 0.55, reach * 0.4, r.randf() * PI])
	var seeds: Array = []
	var start := r.randf() * TAU
	for s in streets:
		seeds.append([at, start + TAU * s / streets + r.randf_range(-0.5, 0.5)])
	return {name = name, seed = data[4] * 31 + 7, style = &"town", core = at, blobs = blobs, seeds = seeds}


## A village's spec (concept3.gd `_village`): a lane through its middle at a turn of its own, cottages along
## it and along any road through, a chapel. A village within VILLAGE_ROAD of a road lies along it (its cottages
## line the road, IslandPlaces._hamlet's way), its lane crossing it.
static func _village(l: EstateLayout, t: IslandTerrain, data: Array) -> Dictionary:
	var name: String = data[0]
	var length := VILLAGE_REACH + VILLAGE_HOUSE * int(data[2])
	var at := _settle(t, name, data[1])
	var r := RandomNumberGenerator.new()
	r.seed = int(data[1].x * 31.0 + data[1].y)
	var angle := r.randf() * TAU
	var seeds: Array = [[at, angle], [at, angle + PI]]
	var leg := _nearest_leg(l, at)
	if not leg.is_empty() and Geometry2D.get_closest_point_to_segment(at, leg.from, leg.to).distance_to(at) < VILLAGE_ROAD:
		angle = (leg.to - leg.from).angle()
		seeds = [[at, angle + PI / 2.0], [at, angle - PI / 2.0]]
	return {name = name, seed = r.randi(), style = &"village", core = at, blobs = [[at, length, length * 0.5, angle]],
		seeds = seeds}


## The road leg nearest `p`, or {}.
static func _nearest_leg(l: EstateLayout, p: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for road: Dictionary in l.roads:
		var d := Geometry2D.get_closest_point_to_segment(p, road.from, road.to).distance_to(p)
		if d < best_d:
			best_d = d
			best = road
	return best


## The spot within SETTLE_REACH of `at` (a town's or village's middle) on the gentlest ground, a little in
## favour of `at` itself, inland and dry: the concept's hillside villages move down onto ground their streets
## can climb and their houses stand on.
static func _settle(t: IslandTerrain, name: String, at: Vector2) -> Vector2:
	if _fall(t, at) <= SETTLE_STEEP:
		return at
	var best := at
	var best_score := INF
	for ring in range(0, int(SETTLE_REACH) + 1, int(SETTLE_STEP)):
		for k in (1 if ring == 0 else 8):
			var p := at + Vector2.from_angle(TAU * k / 8.0) * ring
			if t.coast_distance(p) < SETTLE_SHORE or not t.water_at(p).is_empty():
				continue
			var score := _fall(t, p) + ring * SETTLE_FAVOUR
			if score < best_score:
				best_score = score
				best = p
	if best.distance_to(at) > 1.0:
		notes.append("%s: moved %.0f m onto gentler ground at %s" % [name, best.distance_to(at), best.round()])
	return best


## The steepest the ground falls from `p` over SETTLE_LOOK (a grade).
static func _fall(t: IslandTerrain, p: Vector2) -> float:
	var h := t._ground(p, false)
	var fall := 0.0
	for j in 8:
		fall = maxf(fall, absf(t._ground(p + Vector2.from_angle(TAU * j / 8.0) * SETTLE_LOOK, false) - h))
	return fall / SETTLE_LOOK


## Joins `spec` (round `at`) to the nearest road: when that lies out of the seeds' reach, its first street
## starts there and heads in, and a blob covers the way; with `move`, a middle further than LINK_MOST is
## moved in.
static func _link(l: EstateLayout, spec: Dictionary, at: Vector2, move: bool) -> void:
	var q := IslandPlaces._on_nearest_road(l, at)
	var d := q.distance_to(at)
	if d <= Settlement.SEED_REACH:
		return
	if move and d > LINK_MOST:
		var moved := q + (at - q).normalized() * LINK_MOST
		notes.append("%s: moved %.0f m towards the road at %s" % [spec.name, d - LINK_MOST, q.round()])
		for b: Array in spec.blobs:
			b[0] = b[0] + moved - at
		for s: Array in spec.seeds:
			s[0] = s[0] + moved - at
		spec.core = moved
		at = moved
		d = LINK_MOST
	var heading := (at - q).angle()
	spec.seeds.push_front([q, heading])
	spec.blobs.append([(q + at) / 2.0, d / 2.0 + 30.0, 40.0, heading])


## Marshport's canals (concept3.gd `_marshport`): a channel wandering south from CANAL_FROM, drifting back to
## south, with side channels off it, cut to the land and short of the roads, added as waters.
static func _canals(l: EstateLayout, t: IslandTerrain, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var lines: Array[PackedVector2Array] = []
	var starts: Array = [[CANAL_FROM, PI / 2.0, CANAL_STEPS]]
	while not starts.is_empty():
		var s: Array = starts.pop_back()
		var p: Vector2 = s[0]
		var h: float = s[1]
		var line := PackedVector2Array([p])
		for i in int(s[2]):
			h = lerpf(h + r.randf_range(-0.35, 0.35), PI / 2.0, 0.12)
			p += Vector2.from_angle(h) * CANAL_STEP
			line.append(p)
			if lines.size() + starts.size() < CANAL_BRANCHES and i > 6 and r.randf() < 0.06:
				starts.append([p, h + (0.9 if r.randf() < 0.5 else -0.9), r.randi_range(15, 35)])
		lines.append(line)
	for line in lines:
		var run := PackedVector2Array()
		for p in line:
			if t.coast_distance(p) > SHORE and _off_roads(l, p) and t.water_at(p).is_empty():
				run.append(p)
				continue
			_add_canal(t, run)
			run = PackedVector2Array()
		_add_canal(t, run)


static func _add_canal(t: IslandTerrain, run: PackedVector2Array) -> void:
	if run.size() >= 4:
		t.add_water(run, CANAL_WIDTH, CANAL_LEVEL)


static func _off_roads(l: EstateLayout, p: Vector2) -> bool:
	for i in l.near(&"roads", p, CANAL_ROAD_CLEAR + 6.0):
		if EstateLayout.segment_distance(l.roads[i], p) < CANAL_ROAD_CLEAR:
			return false
	return true


static func _ellipse(at: Vector2, radii: Vector2, rot: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		out.append(at + (Vector2(cos(a), sin(a)) * radii).rotated(rot))
	return out
