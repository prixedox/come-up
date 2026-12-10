extends GutTest
## The island (WorldMap): shape, relief, waters, the trunk road, cover and landmarks.


func test_the_island_layout_validates() -> void:
	assert_eq(District.layout().validate(), "")


func test_the_city_stands_flat_at_sea_level_plus_its_pad_and_the_corners_are_sea() -> void:
	var l := District.layout()
	assert_almost_eq(l.height_at(District.RECT.get_center()), 0.0, 0.01)
	var t := WorldMap.terrain()
	var far := WorldMap.SIZE - Vector2(20, 20)
	for corner: Vector2 in [Vector2(20, 20), Vector2(far.x, 20), Vector2(20, far.y), far]:
		assert_lt(t.coast_distance(corner), 0.0, "%s is sea" % corner)
		assert_lt(t.base_at(corner), WorldMap.SEA_LEVEL, "%s lies under the sea" % corner)


func test_the_docks_quay_meets_the_sea_and_a_beach_lies_south_of_the_city() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	var ring := District.RECT.grow(WorldMap.RING)
	for z: float in [District.RECT.position.y + 50.0, District.MAIN_Z + 100.0, District.RECT.end.y - 50.0]:
		assert_gt(t.coast_distance(Vector2(ring.end.x + 5.0, z)), 0.0, "the quay at z %d is land" % z)
		assert_lt(l.height_at(Vector2(ring.end.x + 40.0, z)), WorldMap.SEA_LEVEL - 2.0, "deep water off the quay at z %d" % z)
	for x: float in [District.RECT.position.x + 100.0, District.EAST_X, District.RECT.end.x - 100.0]:
		var sand := Vector2(x, ring.end.y + 50.0)
		assert_gt(l.height_at(sand), WorldMap.SEA_LEVEL, "the beach at x %d is dry" % x)
		assert_lt(l.height_at(sand), 2.0, "and low")
		assert_gt(WorldMap.sandiness(sand), 0.5, "and sand")
		assert_lt(t.coast_distance(Vector2(x, ring.end.y + 220.0)), 0.0, "the sea beyond it at x %d" % x)


func test_every_isle_stands_out_of_the_sea_with_sea_past_it() -> void:
	var t := WorldMap.terrain()
	District.layout()
	for name: String in WorldMap.ISLES:
		var outline: Array = WorldMap.ISLES[name]
		var middle := Vector2.ZERO
		var box := Rect2(outline[0], Vector2.ZERO)
		for p: Vector2 in outline:
			middle += p / outline.size()
			box = box.expand(p)
		assert_gt(t.coast_distance(middle), 0.0, "%s is land" % name)
		assert_gt(t.base_at(middle), WorldMap.SEA_LEVEL, "%s stands out of the sea" % name)
		assert_true(Rect2(Vector2(90, 90), WorldMap.SIZE - Vector2(180, 180)).encloses(box), "%s keeps sea past it" % name)
	assert_lt(t.coast_distance(Vector2(1100, 4500)), 0.0, "Ember Sound parts the volcano from the main island")


func test_the_spire_towers_over_everything_and_the_volcano_has_a_crater() -> void:
	var t := WorldMap.terrain()
	District.layout()
	var spire := t.base_at(WorldMap.SPIRE)
	assert_almost_eq(spire, WorldMap.SPIRE_HEIGHT, 12.0)
	for summit: Vector2 in [WorldMap.CAPE_HEIGHTS, WorldMap.HOLLOW_WOODS, WorldMap.GULL_PENINSULA, WorldMap.CASTLE_HILL]:
		assert_lt(t.base_at(summit), spire - 100.0, "%s is lower" % summit)
	var rim := t.base_at(WorldMap.VOLCANO + Vector2(WorldMap.CRATER_RADIUS + 5.0, 0))
	assert_almost_eq(rim, WorldMap.VOLCANO_HEIGHT, 25.0, "the volcano's rim")
	assert_lt(t.base_at(WorldMap.VOLCANO), rim - 20.0, "its crater sinks below the rim")
	assert_gt(WorldMap.lava(WorldMap.VOLCANO + Vector2(110, 140)), 0.9, "lava runs down to the sea")


func test_the_desert_holds_mesas_a_crater_above_the_sea_and_a_canyon() -> void:
	var t := WorldMap.terrain()
	District.layout()
	var plain := t.base_at(WorldMap.RED_FLATS)
	for m: Dictionary in WorldMap.MESAS:
		assert_gt(t.base_at(m.at) - t.base_at(m.at + Vector2(m.radii.x + 60.0, 0).rotated(0.4)), 20.0, "the mesa at %s stands proud" % m.at)
	var floor_at := t.base_at(WorldMap.STARFALL_CRATER)
	assert_gt(floor_at, WorldMap.SEA_LEVEL + 1.0, "the crater's floor stays dry")
	assert_gt(t.base_at(WorldMap.STARFALL_CRATER + Vector2(120, 0)), floor_at + 20.0, "its rim")
	var canyon: Vector2 = WorldMap.DRY_CREEK[2]
	assert_lt(t.base_at(canyon), t.base_at(canyon + Vector2(60, 0)) - 12.0, "Dry Creek Canyon cuts down")
	assert_gt(WorldMap.dryness(WorldMap.RED_FLATS), 0.99, "the Red Flats are desert")
	assert_lt(WorldMap.dryness(Vector2(2167, 2333)), 0.01, "Millbrook Vale is not")
	assert_true(plain > WorldMap.SEA_LEVEL)


func test_the_vlna_steps_down_from_the_dam_to_the_sea_and_route_1_bridges_it() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	var last := WorldMap.RESERVOIR_LEVEL
	for reach: Dictionary in WorldMap.RIVER:
		assert_lt(reach.level, last, "each reach lies below the one before")
		last = reach.level
	assert_eq(last, WorldMap.SEA_LEVEL, "the last reaches the sea")
	var mouth: Vector2 = WorldMap.RIVER[-1].points[-1]
	assert_lt(t.coast_distance(mouth), 0.0, "out into the sea")
	var bridged := 0
	var r: Array = WorldMap.route1
	for k in r.size() - 1:
		for f: float in [0.0, 0.25, 0.5, 0.75]:
			var p: Vector2 = (r[k] as Vector2).lerp(r[k + 1], f)
			var w := t.water_at(p)
			if not w.is_empty() and WorldMap.RIVER.any(func(reach: Dictionary) -> bool: return reach.level == w.level):
				bridged += 1
				assert_gt(l.height_at(p), w.level + 1.5, "the deck at %s clears the water" % p)
	assert_gt(bridged, 0, "Route 1 crosses the Vlna on a bridge")


func test_the_dam_holds_the_reservoir_above_the_gorge() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	assert_eq(t.water_level_at(WorldMap.KETTLE.at), WorldMap.RESERVOIR_LEVEL)
	var foot := Vector2((WorldMap.DAM_SPAN.x + WorldMap.DAM_SPAN.y) / 2.0, WorldMap.DAM_Z + 90.0)
	assert_lt(l.height_at(foot), WorldMap.RESERVOIR_LEVEL - 25.0, "the gorge's floor below the wall")
	for end: float in [WorldMap.DAM_SPAN.x, WorldMap.DAM_SPAN.y]:
		assert_gt(l.height_at(Vector2(end, WorldMap.DAM_Z + 30.0)), WorldMap.RESERVOIR_LEVEL, "the wall's end at x %d is set into the hills" % end)


func test_the_kettle_hills_ring_the_reservoir_open_only_at_the_dam_and_route_1s_passes() -> void:
	var t := WorldMap.terrain()
	District.layout()
	var k: Dictionary = WorldMap.KETTLE
	var dam := Vector2((WorldMap.DAM_SPAN.x + WorldMap.DAM_SPAN.y) / 2.0, WorldMap.DAM_Z)
	var high := 0
	var checked := 0
	var bearings := 24
	for i in bearings:
		var a := TAU * i / bearings
		var ray := func(out: float) -> Vector2: return k.at + (Vector2(cos(a), sin(a)) * (k.radii + Vector2(out, out))).rotated(k.rot)
		if (ray.call(WorldMap.RIM_OUT) as Vector2).distance_to(dam) < WorldMap.RIM_PASS:
			continue
		checked += 1
		var top := -INF
		for out: float in [50.0, 100.0, 150.0, 200.0]:
			top = maxf(top, t.base_at(ray.call(out)))
		assert_gt(top, WorldMap.RESERVOIR_LEVEL + 5.0, "the ground at bearing %d holds the reservoir" % i)
		assert_lt(top, WorldMap.KETTLE_RIM + 20.0, "and is a rim, not a peak")
		if top > WorldMap.KETTLE_RIM - 15.0:
			high += 1
	assert_gt(high, checked * 2 / 3, "the hills reach about %d m most of the way round" % WorldMap.KETTLE_RIM)


func test_monk_isle_stands_dry_in_mirror_lake() -> void:
	var t := WorldMap.terrain()
	District.layout()
	var isle: Dictionary = WorldMap.MONK_ISLE
	assert_true(t.water_at(isle.at).is_empty(), "no water on the isle")
	assert_gt(WorldMap.ground_at(isle.at), WorldMap.MIRROR_LEVEL + 1.0, "it stands over the lake")
	for i in 8:
		var off := Vector2.RIGHT.rotated(TAU * i / 8.0) * (maxf(isle.radii.x, isle.radii.y) + 25.0)
		assert_eq(t.water_level_at(isle.at + off), WorldMap.MIRROR_LEVEL, "the lake round it at %s" % (isle.at + off))


func test_every_lake_sits_in_its_basin() -> void:
	var t := WorldMap.terrain()
	var l := District.layout()
	var lakes: Array = [{at = WorldMap.KETTLE.at, radii = WorldMap.KETTLE.radii, rot = WorldMap.KETTLE.rot, level = WorldMap.RESERVOIR_LEVEL}]
	lakes.append_array(WorldMap.LAKES)
	for lake: Dictionary in lakes:
		assert_eq(t.water_level_at(lake.at), lake.level, "the lake at %s" % lake.at)
		for i in 24:
			var a := TAU * i / 24.0
			var bank: Vector2 = lake.at + (Vector2(cos(a), sin(a)) * (lake.radii + Vector2(14, 14))).rotated(lake.rot)
			if t.waters.any(func(w: Dictionary) -> bool: return w.level != lake.level and t._distance_to_line(bank, w.points) < w.width / 2.0 + 25.0):
				continue
			if absf(bank.x - WorldMap.KETTLE.at.x) < 160.0 and bank.y > WorldMap.DAM_Z - 30.0 and lake.level == WorldMap.RESERVOIR_LEVEL:
				continue
			# The baked ground, roads' banks and all.
			assert_gt(l.height_at(bank), lake.level - 0.3, "the bank at %s holds the lake at %s" % [bank, lake.at])


func test_route_1_climbs_no_steeper_than_the_engine_allows_and_stays_dry() -> void:
	var l := District.layout()
	var r: Array = WorldMap.route1
	assert_gt(r.size(), 100)
	var prev := l.height_at(r[0])
	var prev_p: Vector2 = r[0]
	var length := 0.0
	for k in r.size() - 1:
		var a: Vector2 = r[k]
		var b: Vector2 = r[k + 1]
		var steps := maxi(ceili(a.distance_to(b) / 8.0), 1)
		for i in range(1, steps + 1):
			var p := a.lerp(b, float(i) / steps)
			var h := l.height_at(p)
			length += p.distance_to(prev_p)
			assert_lt(absf(h - prev) / p.distance_to(prev_p), TerrainShape.ROAD_GRADE + TerrainShape.GRADE_READ_SLACK, "Route 1 at %s" % p)
			assert_gt(h, WorldMap.SEA_LEVEL + 1.0, "Route 1 at %s is above the sea" % p)
			prev = h
			prev_p = p
	assert_gt(length, 12000.0, "it rounds the island")


func test_regions_name_the_county_and_districts_name_the_city() -> void:
	assert_eq(District.place_name(Vector3(2167, 0, 2333)), "Millbrook")
	assert_eq(District.place_name(Vector3(1683, 0, 760)), "Gullhaven")
	assert_eq(District.place_name(Vector3(840, 0, 4600)), "Ember Isle")
	assert_eq(District.place_name(District.places().garage), "Old Town")
	assert_eq(District.district_at(Vector3(2167, 0, 2333)), "old_town", "the county keeps the nearest district's rules")


func test_every_landmark_stands_on_land_off_the_roads() -> void:
	var l := District.layout()
	var marks := WorldMap.landmarks(l)
	assert_gt(marks.size(), 20)
	for spec: Dictionary in marks:
		var at: Vector3 = spec.at
		if spec.get("float", false):
			assert_eq(at.y, spec.get("level", WorldMap.SEA_LEVEL))
			continue
		if spec.kind in [&"pier", &"ferris_wheel", &"dam"]:
			continue
		if spec.kind == &"sea_stack" and not spec.get("stone", false):
			assert_lt(at.y, WorldMap.SEA_LEVEL - 2.0, "a sea stack at %s stands in the sea" % at)
			continue
		assert_gt(at.y, WorldMap.SEA_LEVEL, "%s at %s" % [spec.kind, at])
		for i in l.roads.size():
			assert_false(EstateLayout.on_segment(l.roads[i], Vector2(at.x, at.z)), "%s at %s is on road %d" % [spec.kind, at, i])


func test_the_island_spots_are_on_open_ground() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	for id: StringName in [&"summit", &"airport", &"power_station", &"quarry", &"raceway", &"truck_stop", &"drive_in", &"trailer_park",
			&"observatory", &"lighthouse", &"old_airfield", &"castle", &"wind_farm", &"millbrook", &"gullhaven", &"mirage", &"marshport"]:
		assert_has(IslandPlaces.spots, id, "the spot %s" % id)
	for id: StringName in IslandPlaces.spots:
		var at: Vector2 = IslandPlaces.spots[id]
		assert_true(l.is_walkable(at) and l.is_point_free(at, 1.0), "%s at %s is open ground" % [id, at])
		assert_true(t.water_at(at).is_empty(), "%s at %s is out of the water" % [id, at])
		assert_gt(WorldMap.spot(l, id).y, WorldMap.SEA_LEVEL + 0.5, "%s at %s is dry" % [id, at])
	assert_lt(IslandPlaces.spots.summit.distance_to(WorldMap.SPIRE), 120.0, "the summit spot is on the Spire's top")


func test_the_county_has_woods_and_fields() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	assert_gte(l.forests.size(), 10)
	assert_gte(l.fields.size(), 30)
	for f: Dictionary in l.forests:
		assert_gt(t.coast_distance((f.rect as Rect2).get_center()), 0.0, "a wood at %s stands on land" % f.rect)
	for f: Dictionary in l.fields:
		assert_true(Geometry2D.is_point_in_polygon((f.rect as Rect2).get_center(), PackedVector2Array(WorldMap.VALE)), "a field at %s lies in the vale" % f.rect)


func test_the_county_has_a_stunt_ramp_by_most_of_the_concepts_jumps() -> void:
	var l := District.layout()
	var t := WorldMap.terrain()
	assert_gte(IslandPlaces.ramps.size(), IslandPlaces.JUMPS.size() - 2)
	for r: Array in IslandPlaces.ramps:
		var at: Vector2 = r[0]
		assert_true(l.props.any(func(p: Dictionary) -> bool: return p.kind == &"ramp" and p.pos == at), "the ramp at %s is a prop" % at)
		assert_true(IslandPlaces.JUMPS.any(func(j: Vector2) -> bool: return j.distance_to(at) <= IslandPlaces.RAMP_REACH), "by a jump")
		assert_true(t.water_at(at).is_empty() and WorldMap.ground_at(at) > WorldMap.SEA_LEVEL + 0.5, "on dry land")
		assert_true(Geometry2D.is_point_in_polygon(at, WorldMap.coasts()[0]), "on the main island")
		var road := INF
		for i in l.near(&"roads", at, 400.0):
			road = minf(road, EstateLayout.segment_distance(l.roads[i], at))
		assert_between(road, IslandSites.SITE_ROAD, 400.0, "the ramp at %s is off a road, and a road leads to it" % at)


func test_every_landmark_builds_and_boats_float_on_water() -> void:
	var l := District.layout()
	var root := IslandLook.landmarks(l)
	assert_eq(root.get_child_count(), IslandPlaces.landmarks.size())
	for spec: Dictionary in WorldMap.landmarks(l):
		assert_true(spec.kind in Landmarks.KINDS or spec.kind in IslandProps.KINDS, String(spec.kind))
		if spec.kind == &"boat":
			var xz := Vector2(spec.at.x, spec.at.z)
			var on_water: bool = not l.terrain.water_at(xz).is_empty() or WorldMap.ground_at(xz) < WorldMap.SEA_LEVEL - 1.0
			assert_true(on_water, "boat at %s is in water" % xz)
	root.free()


func test_out_of_the_way_spots_hide_weapons_and_armour() -> void:
	var l := District.layout()
	var stashes := l.pickups.filter(func(p: Dictionary) -> bool: return not District.RECT.has_point(p.pos))
	assert_gte(stashes.size(), 10)
	assert_true(stashes.any(func(p: Dictionary) -> bool: return p.kind == &"armour"), "armour is among them")
	for p: Dictionary in stashes:
		assert_true(Geometry2D.is_point_in_polygon(p.pos, WorldMap.coasts()[0]), "the %s at %s is on the main island" % [p.kind, p.pos])
		assert_true(l.terrain.water_at(p.pos).is_empty(), "the %s at %s is dry" % [p.kind, p.pos])


func test_no_dry_land_dips_under_the_sea_plane() -> void:
	District.layout()
	var t := WorldMap.terrain()
	var low: Array[Vector2] = []
	for x in range(32, int(WorldMap.SIZE.x), 48):
		for z in range(32, int(WorldMap.SIZE.y), 48):
			var p := Vector2(x, z)
			if t.coast_distance(p) < 60.0 or t.waters.any(func(w: Dictionary) -> bool: return t._distance_to_line(p, w.points) < w.width / 2.0 + 20.0):
				continue
			if WorldMap.ground_at(p) < WorldMap.SEA_LEVEL + 0.5:
				low.append(p)
	assert_eq(low, [] as Array[Vector2], "inland ground under the sea's plane floods with sea")


func test_cars_park_out_on_the_island_on_dry_open_ground() -> void:
	var l := District.layout()
	var island: Array[Transform3D] = []
	for xf: Transform3D in District.places().slots:
		if not District.RECT.grow(District.CITY_FRINGE).has_point(Vector2(xf.origin.x, xf.origin.z)):
			island.append(xf)
	for xf in island:
		var at := Vector2(xf.origin.x, xf.origin.z)
		assert_true(l.is_point_free(at, 2.5), "a car at %s stands clear" % at)
		assert_gt(xf.origin.y, WorldMap.SEA_LEVEL + 0.5, "a car at %s is dry" % at)
	assert_gt(island.size(), 25, "the county's yards and lots hold cars")


func test_the_ground_cache_is_named_by_the_island_scripts_and_old_ones_go() -> void:
	var stale := "user://island_ground_000000000000.scn"
	FileAccess.open(stale, FileAccess.WRITE).store_string("old")
	var path := WorldMap.ground_cache()
	assert_true(path.begins_with("user://island_ground_") and path.ends_with(".scn"), path)
	assert_eq(WorldMap.ground_cache(), path, "the same scripts give the same name")
	assert_eq(District.layout().ground_cache, path, "the island's layout bakes into it")
	assert_false(FileAccess.file_exists(stale), "a cache from other scripts is removed")
