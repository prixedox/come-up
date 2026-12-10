class_name IslandPlaces
extends RefCounted
## What stands on the island outside the city (WorldMap): the woods, the fields and hedgerows of
## Millbrook Vale, the beach's furniture, the island's landmarks (Landmarks builds them), its places to visit
## (IslandSites), direction signs, stunt ramps, stashes and named spots. add() runs after the towns and
## before the terrain is graded.

## Village rows: two and three floors, as a small town's.
const VILLAGE_FLOORS := Vector2i(2, 3)
## Woods are built of squares this size (IslandLook reads them back on the same grid), and fray this deep.
const WOOD_CELL := 20.0
const WOOD_FRAY := 70.0
## Woods keep this far back from the sea.
const WOOD_SHORE := 15.0
## The pier off the promenade, at the end of the street between the city's halves.
const PIER_X := District.EAST_X
## Hamlets: cottages strung along a winding road through each rect, turned to the road. Each is a
## WorldMap.REGIONS name. None yet: the villages come with the roads that reach them (stage 3).
const HAMLETS := {}
## A hamlet house: its frontage along the road and its depth, each from x to y metres.
const COTTAGE_FRONT := Vector2(8, 13)
const COTTAGE_DEPTH := Vector2(7, 10)
const COTTAGE_GAP := Vector2(10, 30)
## A hamlet chapel's frontage and depth.
const CHAPEL := Vector2(9, 17)
## Cottage walls and roofs.
const COTTAGE_COLOURS: Array[Color] = [Color("efe9dc"), Color("d9b56a"), Color("a9bcc8"), Color("a8b48c"), Color("d79a80"), Color("b4ada3")]
const COTTAGE_ROOFS: Array[Color] = [Color("b5553a"), Color("7a4a32"), Color("5b6168")]
## Millbrook Vale's fields: their size before jitter, how far they keep off the road, and their crops.
const FIELD := Vector2(110, 85)
const CROPS: Array[StringName] = [&"wheat", &"wheat", &"rapeseed", &"ploughed", &"meadow", &"meadow"]
## Share of fields with a hedgerow along their north edge.
const HEDGED := 0.25
## Sea stacks off the cliffs: [where, height].
const SEA_STACKS := [[Vector2(760, 250), 26.0], [Vector2(610, 245), 30.0], [Vector2(5040, 210), 24.0], [Vector2(5020, 1700), 34.0],
	[Vector2(4995, 2020), 22.0], [Vector2(70, 3560), 20.0], [Vector2(80, 1700), 28.0], [Vector2(70, 1980), 18.0]]

## {kind, at: Vector2, yaw, ...}: Landmarks specs with their ground point; WorldMap.landmarks() adds y.
static var landmarks: Array[Dictionary] = []
## How long each step of add() took, in ms (plan.md's budget).
static var timings := {}


static func add(l: EstateLayout, t: IslandTerrain) -> void:
	landmarks.clear()
	timings.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldMap.SEED
	var steps: Array[Array] = [
		["beach", _beach.bind(l, rng)], ["marks", _land_marks.bind(l)], ["sites", IslandSites.add.bind(l, t, rng)],
		["woods", _woods.bind(l, t)], ["fields", _fields.bind(l, t, rng)], ["signs", _signs.bind(l)],
		["ramps", _ramps.bind(l, t)], ["stashes", _stashes.bind(l, t)], ["spots", _places.bind(l)],
	]
	for step in steps:
		var t0 := Time.get_ticks_usec()
		(step[1] as Callable).call()
		timings[step[0]] = (Time.get_ticks_usec() - t0) / 1000.0
	for name: String in HAMLETS:
		_hamlet(l, t, HAMLETS[name], rng)




## Cottages along every road through `area`, both sides, set back a little and turned square to the road
## whatever its angle, in gaps of COTTAGE_GAP. One goes only where it clears roads, buildings, pads, paved
## areas, woods, landmarks and the cottages already up.
static func _hamlet(l: EstateLayout, t: IslandTerrain, area: Rect2, rng: RandomNumberGenerator) -> void:
	var taken: Array[PackedVector2Array] = []
	var roads: Array[Dictionary] = []
	for road: Dictionary in l.roads:
		if area.has_point(road.from) or area.has_point(road.to):
			roads.append(road)
	# The chapel first, on the free lot nearest the hamlet's middle, its gable and spire to the road.
	var best := {}
	for road in roads:
		for side: float in [-1.0, 1.0]:
			var along := 0.0
			while along < (road.to - road.from).length():
				var lot := _lot(road, side, along, CHAPEL, 6.0)
				var d: float = (lot.near as Vector2).distance_to(area.get_center())
				if (best.is_empty() or d < best.d) and _cottage_fits(l, t, area, lot.points, taken):
					best = lot
					best.d = d
				along += 6.0
	if not best.is_empty():
		taken.append(best.points)
		l.outlines.append({points = best.points, height = 6.5, look = &"church", seed = rng.randi(), roof = &"gabled",
			ridge = (best.normal as Vector2).angle(), colour = Color("efe9dc"), roof_colour = COTTAGE_ROOFS[2],
			towers = [{at = best.near + best.normal * 2.5, size = 3.6, top = 17.0, cap = &"spire", cap_colour = Color("5b6168")}]})
	for road in roads:
		for side: float in [-1.0, 1.0]:
			var along := rng.randf_range(0.0, COTTAGE_GAP.y)
			while along < (road.to - road.from).length():
				var size := Vector2(rng.randf_range(COTTAGE_FRONT.x, COTTAGE_FRONT.y), rng.randf_range(COTTAGE_DEPTH.x, COTTAGE_DEPTH.y))
				var lot := _lot(road, side, along, size, rng.randf_range(4.0, 9.0))
				if rng.randf() < 0.8 and _cottage_fits(l, t, area, lot.points, taken):
					taken.append(lot.points)
					var floors := 2 if rng.randf() < 0.3 else 1
					l.outlines.append({points = lot.points, height = floors * 3.0 + rng.randf_range(0.6, 1.4), look = &"house",
						seed = rng.randi(), roof = &"gabled", floors = floors,
						colour = COTTAGE_COLOURS[rng.randi() % COTTAGE_COLOURS.size()],
						roof_colour = COTTAGE_ROOFS[rng.randi() % COTTAGE_ROOFS.size()]})
					# A garden tree or two behind it.
					for k in rng.randi_range(0, 2):
						var tree: Vector2 = lot.near + lot.normal * (size.y + rng.randf_range(4.0, 10.0)) + lot.dir * rng.randf_range(-size.x, size.x)
						if l.is_point_free(tree, 2.5) and area.has_point(tree):
							LayoutKit.place(l, &"tree", tree, rng.randf() * TAU, 2.0, rng.randi())
				along += size.x + rng.randf_range(COTTAGE_GAP.x, COTTAGE_GAP.y)


## A house lot on `side` (+1 left of travel, -1 right) of `road`, `along` metres from its start: `size`
## (frontage, depth) set `back` metres behind the road's edge, square to it. {points, near (the front's
## middle), normal (away from the road), dir (along it)}.
static func _lot(road: Dictionary, side: float, along: float, size: Vector2, back: float) -> Dictionary:
	var a: Vector2 = road.from
	var dir: Vector2 = (road.to - a).normalized()
	var normal := Vector2(-dir.y, dir.x) * side
	var near: Vector2 = a + dir * (along + size.x / 2.0) + normal * (road.width / 2.0 + back)
	var points := PackedVector2Array([near - dir * size.x / 2.0, near + dir * size.x / 2.0,
		near + dir * size.x / 2.0 + normal * size.y, near - dir * size.x / 2.0 + normal * size.y])
	return {points = points, near = near, normal = normal, dir = dir}


static func _cottage_fits(l: EstateLayout, t: IslandTerrain, area: Rect2, points: PackedVector2Array, taken: Array[PackedVector2Array]) -> bool:
	var centre := (points[0] + points[2]) / 2.0
	for p in points:
		if not area.has_point(p) or not l.is_point_free(p, 1.5):
			return false
	if not l.is_point_free(centre, 1.5):
		return false
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	box = box.grow(2.0)
	for list: Array in [l.forests, l.fields, l.areas, t.pads]:
		for f: Dictionary in list:
			if (f.rect as Rect2).intersects(box):
				return false
	for m: Dictionary in landmarks:
		if box.grow(10.0).has_point(m.at):
			return false
	for other in taken:
		if not Geometry2D.intersect_polygons(points, other).is_empty():
			return false
		if box.has_point((other[0] + other[2]) / 2.0):
			return false
	return true


## Adds a landmark (a Landmarks or IslandProps kind) standing at `at`, turned by `yaw`, with its kind's own keys.
static func mark(kind: StringName, at: Vector2, yaw := 0.0, extra := {}) -> void:
	var spec := {kind = kind, at = at, yaw = yaw}
	spec.merge(extra)
	landmarks.append(spec)


## The stretch of `line` whose `axis` coordinate (0 x, 1 z) lies within span.x..span.y, moved `off` metres to
## its left as it runs, seen from above (negative: right), square to the line at each point.
static func _beside(line: Array, span: Vector2, off: float, axis: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		var p: Vector2 = line[i]
		if p[axis] < span.x or p[axis] > span.y:
			continue
		var dir: Vector2 = ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
		out.append(p + Vector2(-dir.y, dir.x) * -off)
	return out


## The point on any road in `l` nearest `p`: where a new road can meet it.
static func _on_nearest_road(l: EstateLayout, p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for r: Dictionary in l.roads:
		var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
		if q.distance_to(p) < best_d:
			best_d = q.distance_to(p)
			best = q
	return best


## A row of village houses from `corner` (low X, low Z) along `length`, facing `front`.
static func _row(l: EstateLayout, corner: Vector2, length: float, front: Vector2, rng: RandomNumberGenerator, shop_chance := 0.3) -> void:
	var houses: Array[Dictionary] = []
	var bays_left := floori(length / TownBuilder.BAY)
	while bays_left >= 3:
		var bays := mini(rng.randi_range(3, 5), bays_left)
		if bays_left - bays < 3:
			bays = bays_left
		houses.append({
			bays = bays, floors = rng.randi_range(VILLAGE_FLOORS.x, VILLAGE_FLOORS.y), paint = rng.randi() % TownBuilder.PAINTS.size(),
			style = rng.randi() % TexGen.TOWN_STYLES, ground = &"shop" if rng.randf() < shop_chance else &"door",
			sign = 7 if rng.randf() < 0.1 else -1,
		})
		bays_left -= bays
	if houses.is_empty():
		return
	var actual := TownBuilder.row_length(houses)
	var slack := (length - actual) / 2.0
	var rect := Rect2(corner + Vector2(slack, 0), Vector2(actual, District.ROW_DEPTH)) if absf(front.y) > 0.5 \
		else Rect2(corner + Vector2(0, slack), Vector2(District.ROW_DEPTH, actual))
	l.buildings.append({kind = &"town_row", rect = rect, front = front, seed = rng.randi(), houses = houses, height = 14.0})


static func _trees(l: EstateLayout, r: Rect2, count: int, rng: RandomNumberGenerator) -> void:
	for i in count:
		var at := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		LayoutKit.place(l, &"tree", at, rng.randf() * TAU, 2.0, rng.randi())




## The beach: the pier with the wheel at its head, kiosks and benches on the promenade.
static func _beach(l: EstateLayout, rng: RandomNumberGenerator) -> void:
	var prom := District.RECT.end.y + WorldMap.RING
	var front := prom + District.SIDE_WIDTH / 2.0 + GroundBuilder.PAVEMENT_WIDTH + 0.5
	var pier := {length = 220.0, width = 8.0, deck = 3.2, head = 44.0}
	mark(&"pier", Vector2(PIER_X, front), PI, pier)
	mark(&"ferris_wheel", Vector2(PIER_X, front + pier.length), PI * 0.5, {on_pier = true, radius = 18.0})
	# Lifeguards along the sand facing the sea, umbrellas in loose clusters between them.
	for k in 4:
		var lx := District.RECT.position.x + 120.0 + k * 190.0
		if absf(lx - PIER_X) > 30.0:
			mark(&"lifeguard_tower", Vector2(lx, front + 34.0), PI)
	for k in 26:
		var ux := rng.randf_range(District.RECT.position.x + 40.0, District.RECT.end.x - 40.0)
		if absf(ux - PIER_X) > 14.0:
			mark(&"umbrella", Vector2(ux, front + rng.randf_range(14.0, 30.0)), rng.randf() * TAU, {seed = rng.randi()})
	var x := District.RECT.position.x + 30.0
	while x < District.RECT.end.x - 20.0:
		if absf(x - PIER_X) > 16.0:
			LayoutKit.place(l, &"bench", Vector2(x, front + 1.5), PI, 0.3)
			if rng.randf() < 0.3:
				LayoutKit.place(l, &"kiosk", Vector2(x + 8, front + 6), PI, 1.0, rng.randi())
		x += 40.0


## Direction signs before the island's main junctions: [a point by the road, a point further along it (the way a
## driver comes), [[arrow, WorldMap.REGIONS name], ...]]. Each stands on the right of the road leg nearest the
## first point (within SIGN_SNAP), where it is clear of the roads, buildings and landmarks.
const SIGNS := [
	[Vector2(4328, 4070), Vector2(4320, 3960), [["↑", "Northside"], ["↑", "Harbourside"], ["↑", "Kettle Reservoir"]]],
	[Vector2(3870, 4530), Vector2(3667, 4500), [["↑", "Marshport"], ["↑", "Salt Inlet"], ["↑", "Mirage"]]],
	[Vector2(3700, 4030), Vector2(3417, 3917), [["↑", "Riverbend"], ["↑", "Inlet Rest"], ["↑", "Red Flats"]]],
	[Vector2(2430, 3068), Vector2(2520, 3080), [["←", "Millbrook"], ["↑", "Inlet Rest"], ["↑", "Riverbend"]]],
	[Vector2(2270, 2620), Vector2(2167, 2333), [["↑", "Millbrook"], ["↑", "The Spire"], ["↑", "Gullhaven"]]],
	[Vector2(2390, 1520), Vector2(2333, 1367), [["←", "The Spire"], ["↑", "Smugglers' Bay"]]],
	[Vector2(3950, 1850), Vector2(4000, 1633), [["→", "Highcliff"], ["↑", "Kettle Reservoir"], ["↑", "The Cape"]]],
	[Vector2(4080, 1150), Vector2(4000, 833), [["↑", "Kettle Reservoir"], ["→", "The Cape"]]],
	[Vector2(1700, 410), Vector2(1467, 483), [["↑", "Gullhaven"], ["↑", "Gull Peninsula"]]],
	[Vector2(700, 2315), Vector2(933, 2367), [["↑", "Baywater"], ["↑", "Red Flats"]]],
	[Vector2(1200, 3527), Vector2(1333, 3500), [["↑", "Mirage"], ["↑", "Salt Pan"]]],
	[Vector2(3870, 2300), Vector2(3883, 2083), [["↑", "Vlna Gorge"], ["↑", "Highcliff"]]],
]
const SIGN_SNAP := 40.0


static func _signs(l: EstateLayout) -> void:
	for s: Array in SIGNS:
		var near := _nearest_leg(l, s[0], SIGN_SNAP)
		if near.is_empty():
			push_warning("IslandPlaces: no road by the sign at %s" % s[0])
			continue
		var road: Dictionary = l.roads[near.road]
		var heading: Vector2 = (road.to - road.from).normalized()
		if heading.dot((s[1] as Vector2) - (s[0] as Vector2)) < 0.0:
			heading = -heading
		var at: Vector2 = near.at + Vector2(-heading.y, heading.x) * (road.width / 2.0 + 3.0)
		if not l.is_point_free(at, 1.0):
			push_warning("IslandPlaces: no room for the sign at %s" % s[0])
			continue
		_sign(near.at, heading, road.width, s[2])


## {road, at}: the road leg nearest `p` within `most` metres and the point on its centre line nearest `p`, or {}.
static func _nearest_leg(l: EstateLayout, p: Vector2, most: float) -> Dictionary:
	var best := {}
	var best_d := most
	for i in l.near(&"roads", p, most):
		var q := Geometry2D.get_closest_point_to_segment(p, l.roads[i].from, l.roads[i].to)
		if q.distance_to(p) < best_d:
			best_d = q.distance_to(p)
			best = {road = i, at = q}
	return best


## A sign read by a driver coming the way `heading` points, on the right of the road `width` wide; each
## line an arrow, a place and how far it is as the crow flies.
static func _sign(on: Vector2, heading: Vector2, width: float, places: Array) -> void:
	var right := Vector2(-heading.y, heading.x)
	var at := on + right * (width / 2.0 + 3.0)
	var lines := PackedStringArray()
	for p: Array in places:
		var km: float = at.distance_to(WorldMap.REGIONS[p[1]]) / 1000.0
		lines.append("%s %s  %.1f km" % [p[0], p[1], km])
	# The sign's face (+Z) turned to look back down the road at the driver.
	mark(&"road_sign", at, atan2(-heading.x, -heading.y), {lines = lines})


## What the land itself holds: the radio mast on the Spire's summit, Kettle Dam across the gorge's head,
## the lava lake in the volcano's crater, sea stacks off the cliffs.
static func _land_marks(l: EstateLayout) -> void:
	mark(&"mast", WorldMap.SPIRE + Vector2(24, 10), 0.0, {height = 90.0})
	var floor_at := WorldMap.ground_at(WorldMap.VOLCANO)
	mark(&"lava_pool", WorldMap.VOLCANO, 0.3, {size = Vector2(62, 44), y = floor_at + 0.4})
	mark(&"dam", Vector2((WorldMap.DAM_SPAN.x + WorldMap.DAM_SPAN.y) / 2.0, WorldMap.DAM_Z), 0.0,
		{span = WorldMap.DAM_SPAN.y - WorldMap.DAM_SPAN.x, crest = WorldMap.DAM_LEVEL, foot = WorldMap.RIVER[0].level + 0.4,
		thickness_top = 10.0, thickness_base = 45.0})
	for i in SEA_STACKS.size():
		mark(&"sea_stack", SEA_STACKS[i][0], 0.0, {height = SEA_STACKS[i][1], seed = 300 + i})


## The forests (WorldMap.FORESTS), each with a ragged edge.
static func _woods(l: EstateLayout, t: IslandTerrain) -> void:
	for i in WorldMap.FORESTS.size():
		var f: Dictionary = WorldMap.FORESTS[i]
		_ragged_wood(l, t, PackedVector2Array(f.points), f.density, i + 1)


## A wood filling the polygon `outline` but for a ragged edge: cut into WOOD_CELL squares on a grid from
## the world's origin, the inner ones all kept, those within WOOD_FRAY of the edge kept where noise says,
## none in the sea, a water, a settlement (IslandTowns) or a place (IslandSites), and each row's runs of kept squares go in as one forest. Trees stand on a
## grid of their own from the origin, so the pieces meet without seams.
static func _ragged_wood(l: EstateLayout, t: IslandTerrain, outline: PackedVector2Array, density: float, seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.012
	var r := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		r = r.expand(p)
	var lo := Vector2i((r.position / WOOD_CELL).floor())
	var hi := Vector2i((r.end / WOOD_CELL).ceil())
	for y in range(lo.y, hi.y):
		var run_from := -1
		for x in range(lo.x, hi.x + 1):
			var keep := false
			if x < hi.x:
				var c := (Vector2(x, y) + Vector2(0.5, 0.5)) * WOOD_CELL
				var inside := WorldMap.polygon_distance(c, outline)
				keep = (inside > WOOD_FRAY or (inside > 0.0 and noise.get_noise_2dv(c) + inside / WOOD_FRAY > 0.55)) \
					and t.coast_distance(c) > WOOD_SHORE and t.water_at(c).is_empty() and not IslandTowns.contains(c, IslandTowns.WOOD_CLEAR) \
					and IslandSites.clear(c, WOOD_CELL)
			if keep and run_from < 0:
				run_from = x
			elif not keep and run_from >= 0:
				l.forests.append({rect = Rect2(Vector2(run_from, y) * WOOD_CELL, Vector2(x - run_from, 1) * WOOD_CELL), density = density, seed = seed})
				run_from = -1


## Millbrook Vale's patchwork of fields, clear of the settlements, the places, the woods, the waters and the roads,
## a hedgerow along the north edge of some.
static func _fields(l: EstateLayout, t: IslandTerrain, rng: RandomNumberGenerator) -> void:
	var vale := PackedVector2Array(WorldMap.VALE)
	var area := Rect2(vale[0], Vector2.ZERO)
	for p in vale:
		area = area.expand(p)
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var r := Rect2(Vector2(x, y), FIELD * Vector2(rng.randf_range(0.8, 1.3), rng.randf_range(0.8, 1.2))).grow(-3)
			var crop := CROPS[rng.randi() % CROPS.size()]
			var hedge := rng.randf() < HEDGED
			if _field_fits(l, t, vale, r):
				l.fields.append({rect = r, crop = crop})
				if hedge:
					l.hedges.append({points = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y)]), kind = &"hedge"})
			x += FIELD.x
		y += FIELD.y


static func _field_fits(l: EstateLayout, t: IslandTerrain, vale: PackedVector2Array, r: Rect2) -> bool:
	for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.get_center()]:
		if not Geometry2D.is_point_in_polygon(p, vale) or not t.water_at(p).is_empty() or t.coast_distance(p) < 30.0:
			return false
	if IslandTowns.contains(r.get_center(), r.size.length() / 2.0) or not IslandSites.clear(r.get_center(), r.size.length() / 2.0):
		return false
	for w: Dictionary in t.waters:
		if (w.box as Rect2).intersects(r) and t._distance_to_line(r.get_center(), w.points) < w.width / 2.0 + r.size.length() / 2.0 + 6.0:
			return false
	for f: Dictionary in l.forests:
		if (f.rect as Rect2).intersects(r):
			return false
	for road: Dictionary in l.roads:
		if Rect2(road.from, Vector2.ZERO).expand(road.to).grow(road.width / 2.0 + 6.0).intersects(r) \
				and EstateLayout.segment_distance(road, r.get_center()) < road.width / 2.0 + r.size.length() / 2.0 + 6.0:
			return false
	return true


## The concept's stunt jumps (spec.md § Stunt jumps): a ramp on open ground by each, rising away from the
## nearest road, so a driver turning off at speed flies on over what lies beyond (the Spire's hairpins, the
## motocross, the canyon's rim, the gorge, the dam's spillway, the Pit...).
const JUMPS: Array[Vector2] = [Vector2(2167, 1033), Vector2(2392, 2908), Vector2(1083, 3500), Vector2(3725, 1975), Vector2(1508, 3892),
	Vector2(3658, 1217), Vector2(3625, 4658), Vector2(2192, 3033), Vector2(4367, 1975), Vector2(642, 1975), Vector2(4933, 425),
	Vector2(1300, 4500)]
## A ramp's ground is found within RAMP_REACH of its jump, RAMP_ROOM round it kept clear (IslandSites.site).
const RAMP_REACH := 150.0
const RAMP_ROOM := 5.0

## Where the ramps went: [where, yaw] each (a ramp rises towards its local -Z).
static var ramps: Array[Array] = []


static func _ramps(l: EstateLayout, t: IslandTerrain) -> void:
	ramps.clear()
	for want in JUMPS:
		var at := IslandSites.site(l, t, want, RAMP_ROOM, false, RAMP_REACH)
		var road := _nearest_leg(l, at, 400.0) if at != Vector2.INF else {}
		if road.is_empty():
			push_warning("IslandPlaces: no room for the ramp by %s" % want)
			continue
		var yaw := LayoutKit.yaw_towards((at - (road.at as Vector2)).normalized())
		if LayoutKit.place(l, &"ramp", at, yaw, 2.0):
			ramps.append([at, yaw])


## Things left lying where only the curious go (spec.md § Stashes), on the main island: [kind, the place (an
## IslandSites id, or a point), metres off it]. Those on the isles (Monk Isle, Fort Rook, Gull Isle, Seal Rocks)
## and Ember Isle's Hot Springs wait for a causeway or a ferry (plan.md decision 4).
const STASHES := [
	[&"armour", WorldMap.SPIRE, Vector2(40, 24)], [&"bolt_rifle", &"castle", Vector2(0, 32)], [&"shotgun", Vector2(700, 1933), Vector2(-14, 12)],
	[&"molotov", Vector2(2750, 933), Vector2(10, 16)], [&"pistol", Vector2(1290, 1340), Vector2.ZERO],
	[&"grenade", Vector2(2600, 2600), Vector2(14, -12)], [&"ammo", Vector2(WorldMap.DAM_SPAN.y, WorldMap.DAM_Z), Vector2(30, 30)],
	[&"armour", &"lighthouse", Vector2(14, 10)], [&"ammo", WorldMap.STARFALL_CRATER, Vector2(14, 20)],
	[&"shotgun", Vector2(4700, 1850), Vector2(10, 12)], [&"pistol", Vector2(1560, 4700), Vector2(-12, 6)],
]
## A stash or a named spot keeps this far from LostCash's bags and from a landmark's middle.
const OPEN_BAG := 6.0
const OPEN_MARK := 9.0


static func _stashes(l: EstateLayout, t: IslandTerrain) -> void:
	var feet := l.solid_footprints()
	for s: Array in STASHES:
		var anchor: Vector2 = IslandSites.where(s[1]) if s[1] is StringName else s[1]
		var at := open_near(l, t, anchor + (s[2] as Vector2), 60.0, feet) if anchor != Vector2.INF else Vector2.INF
		if at == Vector2.INF:
			push_warning("IslandPlaces: no room for the %s at %s" % [s[0], s[1]])
			continue
		l.pickups.append({kind = s[0], pos = at})


## The open ground nearest `p` within `reach` (rings of 4 m): dry, ashore, clear of roads, buildings and lots
## by 1.5 m, of LostCash's bags by OPEN_BAG and of landmarks by OPEN_MARK; Vector2.INF when there is none.
## `feet`: the layout's solid_footprints(), when the caller already has them.
static func open_near(l: EstateLayout, t: IslandTerrain, p: Vector2, reach: float, feet: Array[Dictionary] = []) -> Vector2:
	if feet.is_empty():
		feet = l.solid_footprints()
	var r := 0.0
	while r <= reach:
		var n := maxi(1, ceili(TAU * r / 4.0))
		for k in n:
			var q := p + Vector2.RIGHT.rotated(TAU * k / n) * r
			if _open(l, t, q, feet):
				return q
		r += 4.0
	return Vector2.INF


## EstateLayout.is_point_free by 1.5 m (against `feet`, its solid footprints), out of the sea and the waters, off
## LostCash's bags and the landmarks.
static func _open(l: EstateLayout, t: IslandTerrain, q: Vector2, feet: Array[Dictionary]) -> bool:
	for b in LostCashJob.SPOTS:
		if b.distance_to(q) < OPEN_BAG:
			return false
	for m in landmarks:
		if (m.at as Vector2).distance_to(q) < OPEN_MARK:
			return false
	for i in l.near(&"roads", q, EstateLayout.ROAD_CLEARANCE + 1.5):
		if EstateLayout.on_segment(l.roads[i], q, EstateLayout.ROAD_CLEARANCE + 1.5):
			return false
	if l.outline_at(q, 1.5) >= 0 or l.parking.any(func(r: Rect2) -> bool: return r.grow(1.5).has_point(q)):
		return false
	for f in feet:
		if (f.rect as Rect2).grow(1.5).has_point(q):
			return false
	return t.coast_distance(q) > 3.0 and t.water_at(q).is_empty() and l.is_walkable(q)


## Street cars out on the island, for `p` (Places.slots): one to three on each yard, quay, lot and
## forecourt out of town with room for them (not a runway: an area with `lot = false`), along the yard's long
## side, clear of buildings, roads, landmarks and lost cash. The trailer park's are poor, the rest country cars.
static func add_slots(p: Places, l: EstateLayout) -> void:
	var lots: Array[Rect2] = []
	for a: Dictionary in l.areas:
		if a.get("lot", true):
			lots.append(a.rect)
	lots.append_array(l.parking)
	var marks := WorldMap.landmarks(l)
	var taken: Array[Vector2] = []
	for r: Rect2 in lots:
		if District.RECT.grow(District.CITY_FRINGE).intersects(r) or r.size.x < 10.0 or r.size.y < 10.0:
			continue
		var along_x := r.size.x >= r.size.y
		var length := r.size.x if along_x else r.size.y
		var count := clampi(int(length / 14.0), 1, 3)
		for k in count:
			var t := (k + 0.5) / count
			var at := Vector2(lerpf(r.position.x + 4, r.end.x - 4, t), r.get_center().y) if along_x \
				else Vector2(r.get_center().x, lerpf(r.position.y + 4, r.end.y - 4, t))
			if not _room_for_car(l, marks, taken, at):
				continue
			taken.append(at)
			var yaw := PI / 2.0 if along_x else 0.0
			p.slots.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, WorldMap.ground_at(at) + 0.6, at.y)))
			var poor := IslandSites.where(&"trailer_park").distance_to(at) < 80.0
			p.slot_mix.append(PackedFloat32Array(District.FLATS_MIX if poor else District.SUBURB_MIX))


static func _room_for_car(l: EstateLayout, marks: Array[Dictionary], taken: Array[Vector2], at: Vector2) -> bool:
	if not l.is_point_free(at, 3.0) or not l.terrain.water_at(at).is_empty():
		return false
	if taken.any(func(q: Vector2) -> bool: return q.distance_to(at) < EstateLayout.PARKED_MIN_GAP):
		return false
	if marks.any(func(m: Dictionary) -> bool: return Vector2(m.at.x, m.at.z).distance_to(at) < 7.0):
		return false
	if l.props.any(func(pr: Dictionary) -> bool: return (pr.pos as Vector2).distance_to(at) < 3.5):
		return false
	if l.pickups.any(func(pk: Dictionary) -> bool: return (pk.pos as Vector2).distance_to(at) < 3.0):
		return false
	return not LostCashJob.SPOTS.any(func(q: Vector2) -> bool: return q.distance_to(at) < 4.0)


## The towns whose middle (WorldMap.REGIONS) is a named spot besides the places (IslandSites).
const TOWN_SPOTS: Array[String] = ["Millbrook", "Gullhaven", "Mirage", "Marshport", "Highcliff", "Baywater", "Harbourside", "Pinecrest"]

## Named spots a job or the map can use, each on open ground: {id: where}. Every place IslandSites found (by its
## id), the Spire's summit (`summit`) and the bigger towns (by their names in snake case).
static var spots := {}


static func _places(l: EstateLayout) -> void:
	spots.clear()
	var t := l.terrain as IslandTerrain
	var want := {&"summit": WorldMap.SPIRE + Vector2(30, 20)}
	for s: Dictionary in IslandSites.found:
		if s.id != &"wind_turbine":
			want[s.id] = s.at
	for name in TOWN_SPOTS:
		want[StringName(name.to_snake_case())] = WorldMap.REGIONS[name]
	var feet := l.solid_footprints()
	for id: StringName in want:
		var at := open_near(l, t, want[id], 80.0, feet)
		if at == Vector2.INF:
			push_warning("IslandPlaces: no open ground for the spot %s by %s" % [id, want[id]])
			continue
		spots[id] = at
		LayoutKit.name_place(l, id, Vector3(at.x, 0, at.y), 0.0)
