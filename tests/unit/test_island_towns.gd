extends GutTest
## The island's settlements (IslandTowns): each grown and joined to the roads, its houses off the roads, the
## waters and the sea and on ground they can stand on, its streets within the engine's grade, the fields, woods
## and telegraph poles kept out, and the same again when grown again.

## Settlements that do not grow, each with a note saying why: Ashford is on Ember Isle (no causeway yet),
## Westcliff's cliff top between Route 1 and R21 is too narrow and steep for a lane.
const UNGROWN: Array[String] = ["Ashford", "Westcliff"]
## Grown again to check they come out the same: a city on its terrace, a town, the City's first quarter.
const REGROWN: Array[String] = ["Gullhaven", "Millbrook", "Downtown"]
## Villages with fewer than VILLAGE_HOUSES cottages, each squeezed by its ground: Cove End's green between the
## Kettle hills and the reservoir is 40 m deep, Northbank's road runs along a cliff top over the sea, Beacon's
## along Lantern Spit between two shores.
const CRAMPED: Array[String] = ["Cove End", "Northbank", "Beacon"]
const VILLAGE_HOUSES := 4
## The fewest houses a city grows (Highcliff's villas stand on its shelf and the ground below it).
const CITY_HOUSES := {"Gullhaven": 100, "Mirage": 100, "Marshport": 100, "Old Town": 100, "Highcliff": 40}


func _town(name: String) -> Dictionary:
	for town: Dictionary in IslandTowns.grown:
		if town.name == name:
			return town
	return {}


func test_every_settlement_grows_streets_and_houses() -> void:
	var l := District.layout()
	for name in IslandTowns.names():
		var town := _town(name)
		if name in UNGROWN:
			assert_true(Array(IslandTowns.notes).any(func(n: String) -> bool: return n.begins_with(name + ":")), "%s's note" % name)
			continue
		assert_false(town.is_empty(), "%s grows" % name)
		if town.is_empty():
			continue
		assert_gt(town.outlines.y - town.outlines.x, 0, "%s has houses" % name)
		for i in range(town.roads.x, town.roads.y):
			assert_eq(l.roads[i].get("town"), name, "%s's streets are tagged" % name)
	for name: String in CITY_HOUSES:
		assert_gte(_town(name).outlines.y - _town(name).outlines.x, CITY_HOUSES[name], "%s is a city" % name)
	for d: Array in IslandTowns.TOWNS:
		if not d[0] in UNGROWN:
			assert_gte(_town(d[0]).outlines.y - _town(d[0]).outlines.x, 5, "%s is a town" % d[0])
	for d: Array in IslandTowns.VILLAGES:
		if not d[0] in UNGROWN + CRAMPED:
			assert_gte(_town(d[0]).outlines.y - _town(d[0]).outlines.x, VILLAGE_HOUSES, "%s is a village" % d[0])


func test_every_settlement_joins_the_island_roads_and_traffic_reaches_every_lane() -> void:
	var l := District.layout()
	assert_true(LaneGraph.from_layout(l).is_strongly_connected())
	for town: Dictionary in IslandTowns.grown:
		var range_: Vector2i = town.roads
		var joined := false
		for i in range(range_.x, range_.y):
			for p: Vector2 in [l.roads[i].from, l.roads[i].to]:
				for j in l.near(&"roads", p, Settlement.MEET):
					if (j < range_.x or j >= range_.y) and EstateLayout.segment_distance(l.roads[j], p) < Settlement.MEET:
						joined = true
		# A village may be its houses along the road through it, with no street of its own.
		assert_true(joined or range_.x == range_.y, "%s joins a road" % town.name)


func test_houses_keep_off_the_roads_the_trails_the_waters_the_sea_and_each_other() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	for town: Dictionary in IslandTowns.grown:
		var bad := 0
		for i in range(town.outlines.x, town.outlines.y):
			var pts: PackedVector2Array = l.outlines[i].points
			var box := OutlineBuilder.bounds(pts)
			for r in l.grid(&"roads").near_rect(box.grow(20.0)):
				var road: Dictionary = l.roads[r]
				if Settlement._distance(pts, road.from, road.to) < road.width / 2.0 + GroundBuilder.verge_width(road):
					bad += 1
					gut.p("%s: house %d on road %d" % [town.name, i, r])
			for r in l.grid(&"paths").near_rect(box):
				if not Geometry2D.intersect_polygons(pts, EstateLayout.segment_corners(l.paths[r])).is_empty():
					bad += 1
					gut.p("%s: house %d on trail %d" % [town.name, i, r])
			for w: Dictionary in t.waters:
				if (w.box as Rect2).intersects(box):
					for k in w.points.size() - 1:
						if Settlement._distance(pts, w.points[k], w.points[k + 1]) < w.width / 2.0:
							bad += 1
							gut.p("%s: house %d in a water" % [town.name, i])
			for p in pts:
				if t.coast_distance(p) < Settlement.COAST_CLEAR:
					bad += 1
					gut.p("%s: house %d's corner %s by the sea" % [town.name, i, p])
			var inset := Settlement._inset(pts, Settlement.TOUCH)
			for j in l.near(&"outlines", (pts[0] + pts[2]) / 2.0, 40.0):
				if j != i and not Geometry2D.intersect_polygons(inset, Settlement._inset(l.outlines[j].points, Settlement.TOUCH)).is_empty():
					bad += 1
					gut.p("%s: houses %d and %d overlap" % [town.name, i, j])
		assert_eq(bad, 0, "%s's houses stand clear" % town.name)


func test_houses_stand_on_ground_they_can_and_streets_climb_within_the_grade() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	for town: Dictionary in IslandTowns.grown:
		for i in range(town.outlines.x, town.outlines.y):
			var pts: PackedVector2Array = l.outlines[i].points
			var lo := INF
			var hi := -INF
			for p in pts + PackedVector2Array([(pts[0] + pts[2]) / 2.0]):
				lo = minf(lo, t._ground(p, false))
				hi = maxf(hi, t._ground(p, false))
			assert_lte(hi - lo, Settlement.STEEP + 0.01, "%s: house %d's ground falls %.1f m" % [town.name, i, hi - lo])
	# Baked, after grade() has levelled the streets and their banks: no corner hangs below its walls' footing, and
	# the streets climb no steeper than the island's roads may.
	for town: Dictionary in IslandTowns.grown:
		var name: String = town.name
		for i in range(town.outlines.x, town.outlines.y):
			var pts: PackedVector2Array = l.outlines[i].points
			var base := l.height_at(OutlineBuilder._middle(pts))
			for p in pts:
				assert_gte(l.height_at(p), base - OutlineBuilder.FOOTING - FOOTING_SLACK, "%s: house %d's corner %s" % [name, i, p])
		var worst := 0.0
		var worst_at := Vector2.ZERO
		for i in range(town.roads.x, town.roads.y):
			var a: Vector2 = l.roads[i].from
			var b: Vector2 = l.roads[i].to
			var steps := maxi(ceili(a.distance_to(b) / 8.0), 1)
			var prev := l.height_at(a)
			for k in range(1, steps + 1):
				var h := l.height_at(a.lerp(b, float(k) / steps))
				var grade := absf(h - prev) / (a.distance_to(b) / steps)
				if grade > worst:
					worst = grade
					worst_at = a.lerp(b, float(k) / steps)
				prev = h
		assert_lt(worst, TerrainShape.ROAD_GRADE + TerrainShape.GRADE_READ_SLACK, "%s's streets climb %.3f at %s" % [name, worst, worst_at])


## A corner may sit this much under the footing (the baked ground is read off a 4 m grid).
const FOOTING_SLACK := 0.5


func test_fields_woods_and_telegraph_poles_keep_out_of_the_settlements() -> void:
	var l := District.layout()
	for f: Dictionary in l.fields:
		var r: Rect2 = f.rect
		for p: Vector2 in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.get_center()]:
			assert_false(IslandTowns.contains(p), "the field at %s" % r.position)
	for f: Dictionary in l.forests:
		assert_false(IslandTowns.contains((f.rect as Rect2).get_center()), "the wood at %s" % (f.rect as Rect2).position)
	for line: Array in IslandRoadside.pole_lines(l):
		for spot: Dictionary in line:
			assert_false(IslandTowns.contains(spot.at), "the pole at %s" % spot.at)
	for i in IslandRoadside.country_roads(l):
		assert_false(l.roads[i].has("town"), "no poles or rails along %s's streets" % l.roads[i].get("town"))


func test_a_settlement_grown_again_comes_out_the_same() -> void:
	# Each grows from its own seed on the layout as it stood: the roads and houses before it, the footprints
	# grown before it to keep out of.
	var l := District.layout()
	var t := WorldMap.terrain()
	for name in REGROWN:
		var town := _town(name)
		var before: Array = []
		for g: Dictionary in IslandTowns.grown:
			if g.name == name:
				break
			before.append(g.zone)
		var m := EstateLayout.new()
		m.size = l.size
		m.terrain = t
		m.roads.assign(l.roads.slice(0, town.roads.x))
		m.outlines.assign(l.outlines.slice(0, town.outlines.x))
		m.areas.assign(l.areas)
		m.blocks.assign(l.blocks)
		m.buildings.assign(l.buildings)
		var spec := IslandTowns.spec_of(m, t, name)
		spec.avoid = IslandTowns.avoid() + before
		var again := Settlement.grow(m, spec, t)
		assert_eq(again.roads.y - again.roads.x, town.roads.y - town.roads.x, "%s's streets" % name)
		assert_eq(again.outlines.y - again.outlines.x, town.outlines.y - town.outlines.x, "%s's houses" % name)
		if again.outlines.y > again.outlines.x:
			assert_eq(m.outlines[again.outlines.x].points, l.outlines[town.outlines.x].points, "%s's first house" % name)
			assert_eq(m.outlines[again.outlines.y - 1].colour, l.outlines[town.outlines.y - 1].colour, "%s's last house" % name)
