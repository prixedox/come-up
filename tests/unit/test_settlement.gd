extends GutTest
## Settlement on flat ground (no island): one town of each style off a winding entry road, as
## tools/settlement_preview.gd grows them (the delta one round two canals).

const PREVIEW := "res://tools/settlement_preview.gd"

## Style -> {l: EstateLayout, t: TerrainShape, town: Dictionary, ms: float}, grown once.
var _grown := {}


func before_all() -> void:
	for style: StringName in Settlement.STYLES:
		_grown[style] = _grow(style)


func _grow(style: StringName) -> Dictionary:
	var l := EstateLayout.new()
	l.size = load(PREVIEW).SIZE
	l.spawn = Vector3(20, 0, 20)
	var t := TerrainShape.new(7)
	var spec: Dictionary = load(PREVIEW).spec_for(style, l, t)
	var t0 := Time.get_ticks_usec()
	var town := Settlement.grow(l, spec, t)
	return {l = l, t = t, town = town, ms = (Time.get_ticks_usec() - t0) / 1000.0}


func test_every_style_grows_streets_and_houses_and_validates() -> void:
	for style: StringName in _grown:
		var g: Dictionary = _grown[style]
		var town: Dictionary = g.town
		assert_gt(town.streets.size(), 2, "%s grows streets" % style)
		assert_gt(town.outlines.y - town.outlines.x, 20, "%s builds houses" % style)
		assert_eq(town.spots.door.size(), town.outlines.y - town.outlines.x, "%s: a door spot per house" % style)
		assert_eq(g.l.validate(), "", "%s validates" % style)
		for i in range(town.roads.x, town.roads.y):
			assert_eq(g.l.roads[i].get("town"), town.name, "%s's legs are tagged" % style)


func test_the_same_seed_grows_the_same_town() -> void:
	for style: StringName in [&"harbour", &"delta"]:
		var a: Dictionary = _grown[style]
		var b := _grow(style)
		assert_eq(b.l.roads.size(), a.l.roads.size(), style)
		assert_eq(b.l.outlines.size(), a.l.outlines.size(), style)
		for i in a.l.roads.size():
			assert_eq(b.l.roads[i].from, a.l.roads[i].from)
			assert_eq(b.l.roads[i].to, a.l.roads[i].to)
		assert_eq(b.l.outlines[0].points, a.l.outlines[0].points, style)
		assert_eq(b.l.outlines[-1].colour, a.l.outlines[-1].colour, style)


func test_streets_meet_by_lane_graphs_rules() -> void:
	for style: StringName in _grown:
		var l: EstateLayout = _grown[style].l
		var nodes := PackedVector2Array()
		var dead_ends := 0
		for p in _ends(l):
			var away := _away(l, p)
			var bend := away.size() == 2 and away[0].dot(away[1]) < cos(deg_to_rad(180.0 - LaneGraph.BEND_MAX_DEGREES))
			if bend:
				var turn := 180.0 - absf(rad_to_deg(away[0].angle_to(away[1])))
				assert_lte(turn, Settlement.BEND_DEGREES + 0.5, "%s: a curve at %s turns %.1f°" % [style, p, turn])
				continue
			nodes.append(p)
			dead_ends += 1 if away.size() == 1 and not _on_entry(l, _grown[style].town, p) else 0
			assert_lte(away.size(), Settlement.MAX_LEGS, "%s: legs at %s" % [style, p])
			if away.size() == 2:
				var turn := 180.0 - absf(rad_to_deg(away[0].angle_to(away[1])))
				assert_between(turn, Settlement.CORNER_TURN.x - 0.5, Settlement.CORNER_TURN.y + 0.5, "%s: a corner at %s" % [style, p])
				continue
			for i in away.size():
				for j in i:
					var angle := rad_to_deg(away[i].angle_to(away[j]))
					assert_gte(absf(angle), Settlement.JOIN_DEGREES - 0.5, "%s: legs at %s meet at %.1f°" % [style, p, angle])
		for i in nodes.size():
			for j in i:
				assert_gte(nodes[i].distance_to(nodes[j]), Settlement.JUNCTION_SPACING - 0.5, "%s: junctions %s and %s" % [style, nodes[i], nodes[j]])
		var town: Dictionary = _grown[style].town
		# A village's lanes are mostly cul-de-sacs; a town's streets mostly join up. A slanting street that would leave
		# LaneGraph too little room to pull back on the short legs it meets ends short instead (Settlement._room_at).
		assert_lte(dead_ends, town.streets.size() * 2 / 3 + 2, "%s: %d dead ends for %d streets" % [style, dead_ends, town.streets.size()])
		_assert_no_crossings(l, style)


func test_traffic_reaches_every_lane() -> void:
	for style: StringName in _grown:
		assert_true(LaneGraph.from_layout(_grown[style].l).is_strongly_connected(), "%s is strongly connected" % style)


func test_no_house_stands_on_a_road_a_pavement_water_or_another_house() -> void:
	for style: StringName in _grown:
		var g: Dictionary = _grown[style]
		var l: EstateLayout = g.l
		var t: TerrainShape = g.t
		var range_: Vector2i = g.town.outlines
		for i in range(range_.x, range_.y):
			var pts: PackedVector2Array = l.outlines[i].points
			for r in l.grid(&"roads").near_rect(OutlineBuilder.bounds(pts).grow(20.0)):
				var road: Dictionary = l.roads[r]
				var off: float = Settlement._distance(pts, road.from, road.to) - road.width / 2.0 - GroundBuilder.verge_width(road)
				assert_gte(off, 0.0, "%s: house %d is off road %d and its pavement" % [style, i, r])
			for w: Dictionary in t.waters:
				for k in w.points.size() - 1:
					assert_gte(Settlement._distance(pts, w.points[k], w.points[k + 1]), w.width / 2.0, "%s: house %d is dry" % [style, i])
			# Terraced houses may touch: both shrunk a little.
			var inset := Settlement._inset(pts, Settlement.TOUCH)
			for j in l.near(&"outlines", (pts[0] + pts[2]) / 2.0, 40.0):
				if j != i:
					var other := Settlement._inset(l.outlines[j].points, Settlement.TOUCH)
					assert_true(Geometry2D.intersect_polygons(inset, other).is_empty(), "%s: houses %d and %d overlap" % [style, i, j])


func test_it_stays_inside_its_footprint() -> void:
	for style: StringName in _grown:
		var g: Dictionary = _grown[style]
		var zone: PackedVector2Array = g.town.zone
		for i in range(g.town.outlines.x, g.town.outlines.y):
			for p: Vector2 in g.l.outlines[i].points:
				assert_true(Geometry2D.is_point_in_polygon(p, zone), "%s: house %d's corner %s" % [style, i, p])
		var wide: PackedVector2Array = Geometry2D.offset_polygon(zone, 1.0)[0]
		for i in range(g.town.roads.x, g.town.roads.y):
			for p: Vector2 in [g.l.roads[i].from, g.l.roads[i].to]:
				# Inside, or where it joins the entry road (which runs on out of the town).
				assert_true(Geometry2D.is_point_in_polygon(p, wide) or _on_entry(g.l, g.town, p), "%s: street point %s" % [style, p])


func test_a_town_of_some_three_hundred_houses_grows_in_a_fraction_of_a_second() -> void:
	var g := _grow(&"quarter")
	var houses: int = g.town.outlines.y - g.town.outlines.x
	gut.p("quarter: %d houses, %d road legs in %.0f ms" % [houses, g.town.roads.y - g.town.roads.x, g.ms])
	assert_gt(houses, 230)
	assert_lt(g.ms, 1500.0, "about 0.3 s on a quiet machine")


## Every road end in `l`, each once.
func _ends(l: EstateLayout) -> PackedVector2Array:
	var out := PackedVector2Array()
	for r: Dictionary in l.roads:
		for p: Vector2 in [r.from, r.to]:
			if not Array(out).any(func(q: Vector2) -> bool: return q.distance_to(p) < Settlement.MEET):
				out.append(p)
	return out


## The directions away from `p` of every road leg touching it.
func _away(l: EstateLayout, p: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in l.near(&"roads", p, Settlement.MEET):
		var r: Dictionary = l.roads[i]
		if Geometry2D.get_closest_point_to_segment(p, r.from, r.to).distance_to(p) >= Settlement.MEET:
			continue
		var u: Vector2 = (r.to - r.from).normalized()
		if p.distance_to(r.from) < Settlement.MEET:
			out.append(u)
		elif p.distance_to(r.to) < Settlement.MEET:
			out.append(-u)
		else:
			out.append_array([u, -u])
	return out


## No two legs cross other than where one ends on the other.
func _assert_no_crossings(l: EstateLayout, style: StringName) -> void:
	for i in l.roads.size():
		var a: Dictionary = l.roads[i]
		for j in l.grid(&"roads").near_rect(EstateLayout.segment_rect(a)):
			if j <= i:
				continue
			var b: Dictionary = l.roads[j]
			var cross: Variant = Geometry2D.segment_intersects_segment(a.from, a.to, b.from, b.to)
			if cross == null:
				continue
			var at := cross as Vector2
			var at_end := false
			for p: Vector2 in [a.from, a.to, b.from, b.to]:
				at_end = at_end or p.distance_to(at) < Settlement.MEET
			assert_true(at_end, "%s: legs %d and %d cross at %s" % [style, i, j, at])


func _on_entry(l: EstateLayout, town: Dictionary, p: Vector2) -> bool:
	for i in town.roads.x:
		if Geometry2D.get_closest_point_to_segment(p, l.roads[i].from, l.roads[i].to).distance_to(p) < Settlement.MEET:
			return true
	return false
