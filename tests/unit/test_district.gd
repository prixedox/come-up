extends GutTest


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func test_the_layout_validates() -> void:
	assert_eq(District.layout().validate(), "")


func test_every_address_is_somewhere_a_player_can_stand() -> void:
	var l := District.layout()
	var p := District.places()
	var named := {spawn = p.spawn, garage = p.garage, fence = p.fence, shark = p.shark, fixer = p.fixer,
		motel = p.motel, dealer = p.dealer}
	for i in p.drops.size():
		named["drop %d" % i] = p.drops[i]
	for name: String in named:
		assert_true(l.is_walkable(_flat(named[name])), "%s at %s is in a building or on a road" % [name, named[name]])


## The garage shell, the printer and parked stolen cars are Come Up's own, not in the layout, so
## nothing the layout builds may stand where they go.
func test_the_garage_and_its_yard_are_clear_of_buildings_and_props() -> void:
	var l := District.layout()
	var p := District.places()
	var keep_clear: Array[Rect2] = [p.garage_floor.grow(1.0)]
	for xform in p.stolen_parking:
		keep_clear.append(Rect2(_flat(xform.origin) - Vector2(1.5, 2.5), Vector2(3, 5)))
	for rect in keep_clear:
		for f: Dictionary in l.footprints():
			assert_false(rect.intersects(f.rect), "%s overlaps %s" % [rect, f.name])
		for prop: Dictionary in l.props:
			assert_false(rect.grow(0.5).has_point(prop.pos), "%s at %s is in %s" % [prop.kind, prop.pos, rect])
		assert_true(p.in_garage(Vector3(rect.get_center().x, 0, rect.get_center().y)) == (rect == keep_clear[0]),
			"only the garage floor counts as in the garage")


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
		assert_true(on_road, "slot %d at %s is off the road" % [i, at])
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
		return (mix[4] + mix[5]) / total
	var avenue := -1
	var flats := -1
	for i in p.slots.size():
		var at := p.slots[i].origin
		if is_equal_approx(absf(at.x - District.AVENUE_X), 4.5) and at.z < District.MAIN_Z:
			avenue = i
		elif absf(at.z - District.SIDE_STREETS[0]) < 4.0:
			flats = i
	assert_true(avenue >= 0 and flats >= 0, "slots on the avenue and a side street")
	assert_gt(premium.call(p.slot_mix[avenue]), 3.0 * premium.call(p.slot_mix[flats]))
