extends GutTest
## The island's places to visit (IslandSites), its signs, its region names and its map.


func test_every_place_finds_open_ground_off_the_roads() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	assert_eq(IslandSites.notes, PackedStringArray(), "every place found its ground")
	for id: StringName in IslandSites.PLACES:
		assert_ne(IslandSites.where(id), Vector2.INF, "%s stands somewhere" % id)
	for s: Dictionary in IslandSites.found:
		var at: Vector2 = s.at
		assert_gt(t.coast_distance(at), 0.0, "%s at %s is on land" % [s.name, at])
		assert_true(t.water_at(at).is_empty(), "%s at %s is out of the water" % [s.name, at])
		assert_false(District.RECT.has_point(at), "%s is out of the City" % s.name)
		for i in l.near(&"roads", at, s.radius):
			if l.roads[i].get("site", &"") != s.id:
				assert_gt(EstateLayout.segment_distance(l.roads[i], at), s.radius, "%s keeps its ground off road %d" % [s.name, i])


func test_what_each_place_lays_stands_dry_on_its_own_ground() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	var laid := 0
	for a: Dictionary in l.areas:
		if not a.has("site"):
			continue
		laid += 1
		var at := IslandSites.where(a.site)
		var yard: Rect2 = a.rect
		for p: Vector2 in [yard.position, Vector2(yard.end.x, yard.position.y), yard.end, Vector2(yard.position.x, yard.end.y)]:
			assert_true(t.water_at(p).is_empty(), "%s's yard corner %s is dry" % [a.site, p])
			assert_lt(p.distance_to(at), IslandSites.PLACES[a.site].radius + 0.5, "%s's yard corner %s is on its ground" % [a.site, p])
	for p: Dictionary in l.props:
		if not p.has("site"):
			continue
		laid += 1
		assert_true(t.water_at(p.pos).is_empty(), "%s's %s at %s is dry" % [p.site, p.kind, p.pos])
		assert_lt((p.pos as Vector2).distance_to(IslandSites.where(p.site)), IslandSites.PLACES[p.site].radius, "%s's %s is on its ground" % [p.site, p.kind])
	assert_gt(laid, 100)
	# The whole disc is dry, not only its rim: a river slips between points on the rim of a big place.
	for s: Dictionary in IslandSites.found:
		var r := 0.0
		while r <= s.radius:
			var n := maxi(1, ceili(TAU * r / 8.0))
			for k in n:
				var p: Vector2 = s.at + Vector2.RIGHT.rotated(TAU * k / n) * r
				assert_true(t.water_at(p).is_empty(), "%s's ground at %s is dry" % [s.name, p])
			r += 8.0


func test_the_yards_and_raceways_have_drives_traffic_can_use() -> void:
	var l := District.layout()
	for id: StringName in IslandSites.PLACES:
		var p: Dictionary = IslandSites.PLACES[id]
		if p.get("drive", false) or id in [&"raceway", &"speedway", &"fort_sable"]:
			assert_has(IslandRoads.ways, "%s drive" % p.name, "%s has a drive" % p.name)
	for name: String in ["Salt Pan Raceway", "Speedway"]:
		var loop: Array = IslandRoads.ways["%s track" % name]
		assert_true((loop[0] as Vector2).is_equal_approx(loop[-1]), "%s's track closes" % name)
		var drive: Array = IslandRoads.ways["%s drive" % name]
		assert_eq(IslandRoads._legs_at(l, drive[-1]), 3, "%s's drive meets its track" % name)
	var lot: Rect2 = l.parking.filter(func(q: Rect2) -> bool: return IslandSites.AIRPORT.intersects(q))[0]
	var airport: Array = IslandRoads.ways["Vlna Airport drive"]
	assert_true(lot.grow(0.5).has_point(airport[-1]), "the airport's drive reaches its car park")
	assert_true(IslandSites.notes.is_empty(), "every drive was laid: %s" % IslandSites.notes)
	assert_true(LaneGraph.from_layout(l).is_strongly_connected())


func test_the_places_buildings_stand_off_the_roads_on_their_footing() -> void:
	var l := District.layout()
	var checked := 0
	for i in l.outlines.size():
		var o: Dictionary = l.outlines[i]
		var middle := OutlineBuilder.bounds(o.points).get_center()
		if IslandSites.clear(middle, 2.0):
			continue
		checked += 1
		assert_eq(l.outline_road(i), -1, "the building at %s is off the roads" % middle)
		var h := l.height_at(middle)
		for p: Vector2 in o.points:
			assert_gt(l.height_at(p), h - OutlineBuilder.FOOTING, "the building at %s stands on its footing at %s" % [middle, p])
	assert_gt(checked, 20, "the places have buildings")


func test_vlna_airports_runway_lies_on_a_flat_pad_no_road_crosses() -> void:
	var l := District.layout()
	var r := IslandSites.RUNWAY
	assert_gt(r.size.x, 600.0, "a runway for light planes and a cargo prop")
	assert_true(IslandSites.AIRPORT.encloses(r))
	assert_true(l.areas.any(func(a: Dictionary) -> bool: return a.rect == r and not a.get("lot", true)), "paved, and no car lot")
	var level := l.height_at(r.get_center())
	for f: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		for side: float in [r.position.y, r.end.y]:
			var p := Vector2(lerpf(r.position.x, r.end.x, f), side)
			assert_almost_eq(l.height_at(p), level, 0.3, "the runway at %s is level" % p)
	var lot: Rect2 = l.parking.filter(func(p: Rect2) -> bool: return IslandSites.AIRPORT.intersects(p))[0]
	for i in l.roads.size():
		# Only the drive up from R13 reaches the pad, and only at its car park's edge.
		var road_i: Dictionary = l.roads[i]
		var at_lot: bool = lot.grow(0.5).has_point(road_i.from) or lot.grow(0.5).has_point(road_i.to)
		assert_true(at_lot or not EstateLayout.segment_hits_rect(road_i, IslandSites.AIRPORT), "road %d keeps off the airport" % i)
		assert_false(EstateLayout.segment_hits_rect(road_i, IslandSites.RUNWAY.grow(30.0)), "road %d keeps off the runway" % i)
	assert_true(IslandSites.AIRPORT.encloses(lot), "the car park lies on the pad")
	var drive: Array = IslandRoads.ways["Vlna Airport drive"]
	assert_true(lot.grow(0.5).has_point(drive[-1]), "its drive reaches it")
	assert_lt((drive[0] as Vector2).distance_to(drive[-1]), 60.0, "up from R13 close by")


func test_the_concepts_landmarks_and_towers_stand_where_landmarks_builds_them() -> void:
	District.layout()
	var kinds := {}
	for m: Dictionary in IslandPlaces.landmarks:
		kinds[m.kind] = kinds.get(m.kind, 0) + 1
	# Radio Mast and TV Tower; Lighthouse; Power Station and Sugar Mill; Kettle Dam; Wind Farm; Castle Ruin, the
	# citadel and Fort Rook; Ridge Observatory; Water Tower; Fire Lookout and the airfields' towers; Marsh Spire.
	var wanted := {&"mast": 2, &"lighthouse": 1, &"chimney": 2, &"cooling_tower": 2, &"dam": 1, &"wind_turbine": 4,
		&"castle_ruin": 3, &"observatory": 1, &"water_tower": 1, &"control_tower": 3, &"church": 1}
	for kind: StringName in wanted:
		assert_gte(kinds.get(kind, 0), wanted[kind], "%s" % kind)


func test_direction_signs_stand_beside_the_main_roads() -> void:
	var l := District.layout()
	var signs := IslandPlaces.landmarks.filter(func(m: Dictionary) -> bool: return m.kind == &"road_sign")
	assert_gte(signs.size(), IslandPlaces.SIGNS.size() - 2)
	for s: Dictionary in signs:
		var at: Vector2 = s.at
		assert_true(l.is_point_free(at, 0.5), "the sign at %s is off the road" % at)
		var road := INF
		for i in l.near(&"roads", at, 20.0):
			road = minf(road, EstateLayout.segment_distance(l.roads[i], at))
		assert_lt(road, 5.0, "and right beside it")
		for line: String in s.lines:
			assert_string_contains(line, " km")


func test_every_settlement_names_its_ground_and_is_a_region() -> void:
	District.layout()
	for d: Array in IslandTowns.TOWNS + IslandTowns.VILLAGES:
		assert_has(WorldMap.REGIONS, d[0], "%s is a region" % d[0])
	for d: Dictionary in IslandTowns.CITIES:
		assert_has(WorldMap.REGIONS, d.name, "%s is a region" % d.name)
	for town: Dictionary in IslandTowns.grown:
		var zone: PackedVector2Array = town.zone
		var inside := Vector2.INF
		for p in zone:
			var q := p.lerp(Settlement._bounds(zone).get_center(), 0.05)
			if Geometry2D.is_point_in_polygon(q, zone):
				inside = q
				break
		assert_ne(inside, Vector2.INF)
		assert_eq(WorldMap.region_at(inside), town.name, "the ground at %s is %s's" % [inside, town.name])


func test_jobs_that_pick_a_random_lane_keep_to_the_city() -> void:
	var lanes := LaneGraph.from_layout(District.layout())
	var city := District.city_lanes(lanes.lanes)
	assert_gt(city.size(), 100)
	assert_lt(city.size(), lanes.lanes.size() / 2, "the island's country lanes are left out")
	for i in city:
		var points: PackedVector2Array = lanes.lanes[i].points
		assert_true(District.RECT.grow(District.CITY_FRINGE).has_point(points[points.size() / 2]))


func test_the_map_shows_the_whole_island_in_a_texture_of_twenty_megabytes_or_less() -> void:
	var m := MapData._from_layout(District.layout(), District.places())
	assert_eq(m.bounds, Rect2(Vector2.ZERO, WorldMap.SIZE), "the whole island")
	var size := Vector2i(m.texture.get_size())
	assert_eq(size, Vector2i(WorldMap.SIZE / MapData.PX))
	assert_lte(size.x * size.y * 3, 20 * 1024 * 1024, "RGB8")
	assert_eq(m.to_texture(Vector3(WorldMap.SIZE.x, 0, WorldMap.SIZE.y)), WorldMap.SIZE / MapData.PX)
