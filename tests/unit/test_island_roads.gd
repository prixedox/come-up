extends GutTest
## The island's ways (IslandRoads): every way laid and joined, graded, junctions LaneGraph can work,
## bridges over the river, the Spire's serpentine.


## Legs are read off the layout's points, rounded by bends next to a junction: this much under JOIN_ANGLE
## is still the rule kept.
const ANGLE_READ := 2.0


func _roads_of(l: EstateLayout, name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pts: Array = IslandRoads.ways[name]
	for k in pts.size() - 1:
		out.append({from = pts[k], to = pts[k + 1]})
	return out


func test_every_way_is_laid_or_noted() -> void:
	District.layout()
	for way: Dictionary in IslandRoads.WAYS:
		var laid: bool = IslandRoads.ways.has(way.name)
		var dropped := Array(IslandRoads.notes).any(func(n: String) -> bool: return n.begins_with(way.name + ": dropped"))
		assert_true(laid or dropped, "%s is laid" % way.name)
	for note in IslandRoads.notes:
		assert_false(note.contains("too far apart") or note.contains("no way up") or note.contains("joins no road"), note)


func test_every_road_joins_the_network_and_traffic_reaches_every_lane() -> void:
	var l := District.layout()
	var lanes := LaneGraph.from_layout(l)
	assert_true(lanes.is_strongly_connected())
	var reached := {}
	for lane: Dictionary in lanes.lanes:
		reached[lane.road] = true
	var missing := 0
	for i in l.roads.size():
		if not reached.has(i):
			missing += 1
	assert_eq(missing, 0, "every road leg carries lanes")


func test_every_way_climbs_no_steeper_than_the_engine_allows_and_stays_dry() -> void:
	var l := District.layout()
	for name: String in IslandRoads.ways:
		if IslandRoads.WAYS.any(func(w: Dictionary) -> bool: return w.name == name and w.kind == &"trail"):
			continue
		var pts: Array = IslandRoads.ways[name]
		var worst := 0.0
		var worst_at := Vector2.ZERO
		var prev_p: Vector2 = pts[0]
		var prev := l.height_at(prev_p)
		for k in pts.size() - 1:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var steps := maxi(ceili(a.distance_to(b) / 8.0), 1)
			for i in range(1, steps + 1):
				var p := a.lerp(b, float(i) / steps)
				var h := l.height_at(p)
				var grade := absf(h - prev) / maxf(p.distance_to(prev_p), 0.5)
				if grade > worst:
					worst = grade
					worst_at = p
				assert_gt(h, WorldMap.SEA_LEVEL + 1.0, "%s at %s is above the sea" % [name, p])
				prev = h
				prev_p = p
		assert_lt(worst, TerrainShape.ROAD_GRADE + TerrainShape.GRADE_READ_SLACK, "%s climbs %.3f at %s" % [name, worst, worst_at])


func test_junctions_keep_to_lane_graph_rules() -> void:
	var l := District.layout()
	var city := District.RECT.grow(WorldMap.RING + 2.0)
	var junctions: Array[Vector2] = []
	for i in l.roads.size():
		var r: Dictionary = l.roads[i]
		for end: Vector2 in [r.from, r.to]:
			if city.has_point(end) or junctions.any(func(j: Vector2) -> bool: return j.distance_to(end) < 0.5):
				continue
			var legs: Array[Vector2] = []
			for j in l.near(&"roads", end, 0.5):
				var o: Dictionary = l.roads[j]
				if end.distance_to(Geometry2D.get_closest_point_to_segment(end, o.from, o.to)) >= 0.5:
					continue
				for e: Vector2 in [o.from, o.to]:
					var other: Vector2 = o.to if e == o.from else o.from
					if e.distance_to(end) < 0.5:
						legs.append((other - end).normalized())
				if end.distance_to(o.from) >= 0.5 and end.distance_to(o.to) >= 0.5:
					var t: float = (end - o.from).dot(o.to - o.from) / (o.to - o.from).length_squared()
					assert_true(t > 0.01 and t < 0.99, "a road ending at %s on another's leg is cut there (LaneGraph's 1 %%)" % end)
					legs.append((o.from - end).normalized())
					legs.append((o.to - end).normalized())
			if legs.size() < 3:
				continue
			junctions.append(end)
			assert_lte(legs.size(), IslandRoads.MOST_LEGS, "the junction at %s has %d legs" % [end, legs.size()])
			for a in legs.size():
				for b in range(a + 1, legs.size()):
					var angle := rad_to_deg(absf(legs[a].angle_to(legs[b])))
					assert_gt(angle, IslandRoads.JOIN_ANGLE - ANGLE_READ, "legs at the junction at %s meet at %.0f degrees" % [end, angle])
	assert_gt(junctions.size(), 40, "the island's roads meet at junctions")
	var close := 0
	for a in junctions.size():
		for b in range(a + 1, junctions.size()):
			if junctions[a].distance_to(junctions[b]) < IslandRoads.JUNCTION_GAP:
				close += 1
				gut.p("junctions %s and %s are %.0f m apart" % [junctions[a], junctions[b], junctions[a].distance_to(junctions[b])])
	assert_eq(close, 0, "junctions keep apart")


func test_lanes_pull_back_from_junctions_within_their_pieces() -> void:
	# As LaneGraph.from_layout cuts each road and pulls its lanes back: the pulls at a piece's two ends must
	# fit in MAX_PULL_SHARE of it, or LaneGraph scales them down and the lanes reach into the crossing.
	var l := District.layout()
	var city := District.RECT.grow(WorldMap.RING + 2.0)
	var cramped := 0
	for i in l.roads.size():
		var r: Dictionary = l.roads[i]
		if city.has_point(r.from) and city.has_point(r.to):
			continue
		var cuts := LaneGraph._cuts_along(l, i)
		for k in range(1, cuts.size()):
			var a: Vector2 = (r.from as Vector2).lerp(r.to, cuts[k - 1])
			var b: Vector2 = (r.from as Vector2).lerp(r.to, cuts[k])
			var pull_a := 0.0 if k == 1 and LaneGraph.is_bend(l, i, a) else LaneGraph._pull_back(l, i, a)
			var pull_b := 0.0 if k == cuts.size() - 1 and LaneGraph.is_bend(l, i, b) else LaneGraph._pull_back(l, i, b)
			if pull_a + pull_b > LaneGraph.MAX_PULL_SHARE * a.distance_to(b) + 0.01:
				cramped += 1
				gut.p("the piece %s-%s is %.1f m, its pulls %.1f + %.1f" % [a, b, a.distance_to(b), pull_a, pull_b])
	assert_eq(cramped, 0, "every lane piece has room for its pull-backs")


func test_ways_cross_the_vlna_on_bridges() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	var bridged := {}
	for name: String in IslandRoads.ways:
		for r in _roads_of(l, name):
			var steps := maxi(ceili((r.from as Vector2).distance_to(r.to) / 4.0), 1)
			for i in steps + 1:
				var p: Vector2 = (r.from as Vector2).lerp(r.to, float(i) / steps)
				var w := t.water_at(p)
				if w.is_empty() or not WorldMap.RIVER.any(func(reach: Dictionary) -> bool: return reach.level == w.level):
					continue
				bridged[name] = true
				assert_gt(l.height_at(p), w.level + 1.5, "%s's deck at %s clears the river" % [name, p])
	for name: String in ["Route 2", "R0", "R2", "R10"]:
		assert_true(bridged.has(name), "%s bridges the Vlna" % name)


func test_the_spire_road_climbs_by_hairpins_to_the_summit() -> void:
	var l := District.layout()
	var pts: Array = IslandRoads.ways["R19"]
	var top: Vector2 = pts[-1]
	# Hairpins up the face, then round the cone to a car park on its last ring: a trace turns no tighter
	# than IslandRoads.TURN_RADIUS, so the ring lies about that far out from the summit.
	assert_lt(top.distance_to(WorldMap.SPIRE), IslandRoads.TURN_RADIUS + 12.0, "it ends at the summit")
	assert_gt(l.height_at(top), WorldMap.SPIRE_HEIGHT - 20.0, "near its height")
	assert_lt(top.distance_to(WorldMap.SPIRE + Vector2(24, 10)), 50.0, "beside the Radio Mast")
	var hairpins := 0
	var k := 1
	while k < pts.size() - 1:
		var into: Vector2 = (pts[k] as Vector2) - pts[k - 1]
		var out: Vector2 = (pts[k + 1] as Vector2) - pts[k]
		assert_lt(absf(rad_to_deg(into.angle_to(out))), LaneGraph.BEND_MAX_DEGREES, "a bend at %s, not a junction" % pts[k])
		# A hairpin: the way turns back on itself within 60 m.
		var turned := 0.0
		var walked := 0.0
		var j := k
		while j < pts.size() - 1 and walked < 60.0 and absf(turned) <= PI * 0.8:
			turned += ((pts[j] as Vector2) - pts[j - 1]).angle_to((pts[j + 1] as Vector2) - pts[j])
			walked += (pts[j] as Vector2).distance_to(pts[j + 1])
			j += 1
		if absf(turned) > PI * 0.8:
			hairpins += 1
			k = j
		else:
			k += 1
	assert_gte(hairpins, 3, "it turns back on itself up the face")


func test_ways_keep_to_the_land_and_off_the_lakes() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	# Road banks (the corridors' and the engine's) leave every lake's bank standing over its water, or no
	# lower than the land left it.
	for lake: Dictionary in WorldMap.LAKES:
		for i in 48:
			var a := TAU * i / 48.0
			for out: float in [6.0, 14.0, 24.0]:
				var bank: Vector2 = lake.at + (Vector2(cos(a), sin(a)) * (lake.radii + Vector2(out, out))).rotated(lake.rot)
				# Where a creek or the river leaves the lake its bank is open.
				if not t.water_at(bank).is_empty() or t.waters.any(func(w: Dictionary) -> bool:
						return w.level != lake.level and t._distance_to_line(bank, w.points) < w.width / 2.0 + 25.0):
					continue
				var land := t.base_at(bank) + t._noise.get_noise_2dv(bank) * TerrainShape.NOISE_AMPLITUDE * t._sample_linear(t._rough, bank)
				assert_gt(l.height_at(bank), minf(lake.level, land) - 0.3, "the bank at %s holds %s" % [bank, lake.name])
	for name: String in IslandRoads.ways:
		var pts: Array = IslandRoads.ways[name]
		for k in pts.size() - 1:
			var steps := maxi(ceili((pts[k] as Vector2).distance_to(pts[k + 1]) / 8.0), 1)
			for i in steps + 1:
				var p: Vector2 = (pts[k] as Vector2).lerp(pts[k + 1], float(i) / steps)
				assert_gt(t.coast_distance(p), IslandRoads.SHORE_KEEP - 1.0, "%s at %s is on land" % [name, p])
				var w := t.water_at(p)
				if not w.is_empty():
					assert_true(WorldMap.RIVER.any(func(r: Dictionary) -> bool: return r.level == w.level) or w.width == WorldMap.CREEK_WIDTH,
						"%s at %s crosses a river or creek, not a lake" % [name, p])


func test_telegraph_poles_stand_off_every_carriageway() -> void:
	var l := District.layout()
	var spots := 0
	for line: Array in IslandRoadside.pole_lines(l):
		for spot: Dictionary in line:
			spots += 1
			for i in l.near(&"roads", spot.at, IslandRoadside.POLE_CLEAR):
				assert_gt(EstateLayout.segment_distance(l.roads[i], spot.at), IslandRoadside.POLE_CLEAR - 0.01,
					"the pole at %s is off the road from %s" % [spot.at, l.roads[i].from])
	assert_gt(spots, 1000)


func test_guardrails_line_the_spire_road_and_the_drops() -> void:
	var l := District.layout()
	var rails: Array[Vector3] = []
	var cells := {}
	for name: String in ["R19", "R15", "R20", "Route 2 north"]:
		for p: Vector2 in IslandRoads.ways[name]:
			cells[WorldCells.cell_of(p)] = true
	for cell: Vector2i in cells:
		for xf: Transform3D in IslandRoadside.place(l, cell)[&"rail"]:
			rails.append(xf.origin)
	var near := func(p: Vector2, reach: float) -> int:
		return rails.filter(func(r: Vector3) -> bool: return Vector2(r.x, r.z).distance_to(p) < reach).size()
	var spire := 0
	for p: Vector2 in IslandRoads.ways["R19"]:
		spire += 1 if near.call(p, 12.0) > 0 else 0
	assert_gt(spire, (IslandRoads.ways["R19"] as Array).size() / 3, "the serpentine is railed on its drops")
	# Wherever the ground falls well away beside one of these roads, a rail stands there.
	for name: String in ["R15", "R20", "Route 2 north"]:
		var pts: Array = IslandRoads.ways[name]
		for k in pts.size() - 1:
			var c: Vector2 = (pts[k] as Vector2).lerp(pts[k + 1], 0.5)
			var across: Vector2 = ((pts[k + 1] as Vector2) - pts[k]).normalized().orthogonal()
			var level := l.terrain.road_level_at(c)
			if is_nan(level) or level < 15.0:
				continue
			for s: float in [-1.0, 1.0]:
				var past := c + across * s * 30.0
				if l.height_at(past) < level - 10.0 and is_nan(l.terrain.road_level_at(past)):
					assert_gt(near.call(c, 16.0), 0, "%s at %s is railed over its %.0f m drop" % [name, c, level - l.height_at(past)])


func test_lost_cash_lies_clear_of_the_road_banks() -> void:
	# Bags are set by the bare ground (WorldMap.ground_at) and found by the baked one: a road's bank between
	# the two would leave a bag floating or buried.
	var l := District.layout()
	for at: Vector2 in LostCashJob.SPOTS:
		assert_almost_eq(l.height_at(at), WorldMap.ground_at(at), 1.5, "the bag at %s" % at)


func test_route_2_and_the_country_roads_carry_poles() -> void:
	var l := District.layout()
	for at: Vector2 in [(IslandRoads.ways["R0"] as Array)[10], (IslandRoads.ways["Route 2 north"] as Array)[20]]:
		var near := 0
		for line: Array in IslandRoadside.pole_lines(l):
			for spot: Dictionary in line:
				if (spot.at as Vector2).distance_to(at) < 100.0:
					near += 1
		assert_gt(near, 2, "poles along the road at %s" % at)
