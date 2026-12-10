extends GutTest


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func test_the_layout_validates() -> void:
	assert_eq(District.layout().validate(), "")


func test_every_address_is_somewhere_a_player_can_stand() -> void:
	var l := District.layout()
	var p := District.places()
	var named := {spawn = p.spawn, garage = p.garage, fence = p.fence, shark = p.shark, fixer = p.fixer,
		motel = p.motel, dealer = p.dealer, front = p.front, guns = p.guns, flat = p.flat, store = p.store,
		jewels = p.jewels, warehouse = p.warehouse, club = p.club, bank = p.bank, city_hall = p.city_hall}
	for rival: String in p.fronts:
		named["%s front" % rival] = p.fronts[rival]
	for i in p.drops.size():
		named["drop %d" % i] = p.drops[i]
	for name: String in named:
		assert_true(l.is_walkable(_flat(named[name])), "%s at %s is in a building or on a road" % [name, named[name]])


func test_the_garage_floor_is_inside_the_workshop_and_its_door_opens_onto_the_mark() -> void:
	var l := District.layout()
	var p := District.places()
	var workshop: Dictionary = l.buildings.filter(func(b: Dictionary) -> bool: return b.kind == &"workshop")[0]
	assert_true(workshop.rect.encloses(p.garage_floor), "the floor is inside the workshop")
	assert_almost_eq(_flat(p.garage).x, workshop.rect.end.x - 0.8 - ModernBuilder.ROLLER_DOOR.x / 2.0, 0.01,
		"the mark is in front of the roller door")
	assert_lt(_flat(p.printer.origin).distance_to(Vector2(p.garage.x, p.garage_floor.end.y)), 3.0, "the printer is at the back")
	assert_true(p.in_garage(p.printer.origin))


## Stolen cars parked again from an old save are Come Up's own, not in the layout, so nothing
## the layout builds may stand where they go.
func test_the_stolen_parking_is_clear_of_buildings_and_props() -> void:
	var l := District.layout()
	var p := District.places()
	for xform in p.stolen_parking:
		var rect := Rect2(_flat(xform.origin) - Vector2(1.5, 2.5), Vector2(3, 5))
		for f: Dictionary in l.footprints():
			assert_false(rect.intersects(f.rect), "%s overlaps %s" % [rect, f.name])
		for prop: Dictionary in l.props:
			assert_false(rect.grow(0.5).has_point(prop.pos), "%s at %s is in %s" % [prop.kind, prop.pos, rect])
		assert_false(p.in_garage(xform.origin))


func test_street_slots_are_on_the_road_and_apart() -> void:
	var l := District.layout()
	var slots := District.places().slots
	assert_gt(slots.size(), 15, "a district needs a street full of cars to choose from")
	assert_eq(District.places().slot_mix.size(), slots.size())
	for i in slots.size():
		var at := _flat(slots[i].origin)
		var on_road := false
		for road: Dictionary in l.roads:
			on_road = on_road or EstateLayout.segment_rect(road).has_point(at)
		# The island's cars stand on its yards and lots (test_world_map); the city's at the kerbs.
		assert_true(on_road or not District.RECT.has_point(at), "slot %d at %s is off the road" % [i, at])
		for j in i:
			assert_gt(at.distance_to(_flat(slots[j].origin)), EstateLayout.PARKED_MIN_GAP, "slots %d and %d" % [i, j])


func test_the_dealer_lot_reaches_the_showroom_mark() -> void:
	var p := District.places()
	assert_lt(_flat(p.dealer).distance_to(District.DEALER_LOT.get_center()), p.dealer_lot)


func test_the_avenue_parks_richer_cars_than_the_flats() -> void:
	var p := District.places()
	var premium := func(mix: PackedFloat32Array) -> float:
		var total := 0.0
		for w in mix:
			total += w
		var rich := 0.0
		for k in mix.size():
			if HustlerOps.CAR_TIERS[Places.STREET_KINDS[k]] == HustlerConfig.CarTier.PREMIUM:
				rich += mix[k]
		return rich / total
	var avenue := -1
	var flats := -1
	for i in p.slots.size():
		var at := p.slots[i].origin
		# Within float32's grain at island coordinates.
		if absf(absf(at.x - District.AVENUE_X) - District.AVENUE_PARKING) < 0.01 and at.z < District.MAIN_Z:
			avenue = i
		elif absf(at.z - District.SIDE_STREETS[0]) < 4.0 and at.x < District.EAST_X:
			flats = i
	assert_true(avenue >= 0 and flats >= 0, "slots on the avenue and a side street")
	assert_gt(premium.call(p.slot_mix[avenue]), 3.0 * premium.call(p.slot_mix[flats]))


func test_the_main_road_has_bus_stops_and_modern_lamps() -> void:
	# The city's own: the island has lanterns and a bus stop of its own in Millbrook.
	var kinds := District.layout().props.filter(func(p: Dictionary) -> bool: return District.RECT.grow(District.CITY_FRINGE).has_point(p.pos)) \
		.map(func(p: Dictionary) -> StringName: return p.kind)
	assert_eq(kinds.count(&"bus_stop"), District.BUS_STOPS_X.size(), "every bus stop found room")
	assert_gt(kinds.count(&"modern_lamp"), 10)
	assert_gt(kinds.count(&"lamp"), 10, "the side streets keep their lanterns")


func test_traffic_can_reach_every_lane_and_passes_the_parked_cars() -> void:
	CityCars.register_all()
	var lanes := LaneGraph.from_layout(District.layout())
	assert_true(lanes.is_strongly_connected())
	var widest := 0.0
	for kind in Places.STREET_KINDS:
		widest = maxf(widest, CarSpecs.get_spec(kind).body.x)
	for road: Dictionary in District.layout().roads:
		assert_true(road.has("lane_offset"))
	for pair: Vector2 in [Vector2(District.MAIN_LANE, District.MAIN_PARKING), Vector2(District.AVENUE_LANE, District.AVENUE_PARKING),
			Vector2(District.SIDE_LANE, District.SIDE_PARKING)]:
		assert_gte(pair.y - pair.x, widest + TrafficDriver.PARKED_CLEARANCE, "lane %.2f, parking %.2f" % [pair.x, pair.y])


func test_every_street_kind_is_a_registered_car_with_a_tier_and_a_weight_in_each_mix() -> void:
	assert_true(CityCars.register_all())
	for kind in Places.STREET_KINDS:
		assert_false(CarSpecs.get_spec(kind).is_empty(), kind)
		assert_true(HustlerOps.CAR_TIERS.has(kind), kind)
	for mix: Array[float] in [District.MAIN_MIX, District.FLATS_MIX, District.RICH_MIX, District.DOCKS_MIX, District.SUBURB_MIX, Places.MIXED]:
		assert_eq(mix.size(), Places.STREET_KINDS.size())


func test_the_club_managers_car_has_its_own_bit_of_kerb() -> void:
	var p := District.places()
	for slot: Transform3D in p.slots:
		assert_gt(Vector2(slot.origin.x - p.club_car.x, slot.origin.z - p.club_car.z).length(), 6.0, "a parked car at %s" % slot.origin)


func test_the_bank_is_downtown_and_the_shipment_at_the_docks() -> void:
	var p := District.places()
	assert_eq(District.district_at(p.bank), "downtown")
	assert_eq(District.district_at(p.warehouse), "docks")
	assert_eq(District.district_at(p.garage), "old_town")


func test_every_race_checkpoint_is_on_a_street() -> void:
	var lanes := LaneGraph.from_layout(District.layout())
	for point: Vector2 in RaceJob.ROUTE:
		var nearest := INF
		for lane: Dictionary in lanes.lanes:
			for p: Vector2 in lane.points:
				nearest = minf(nearest, p.distance_to(point))
		assert_lt(nearest, RaceJob.REACH, "checkpoint %s is %.1f m from a lane" % [point, nearest])


func test_every_suburban_house_has_a_front_door_to_break_in_at() -> void:
	var doors := District.house_doors()
	var houses := District.layout().buildings.filter(func(b: Dictionary) -> bool: return b.kind in [&"house", &"semi_house"])
	assert_gt(houses.size(), 10)
	assert_gte(doors.size(), houses.size())
	for door: Vector3 in doors:
		assert_eq(District.district_at(door), "suburbs", str(door))
