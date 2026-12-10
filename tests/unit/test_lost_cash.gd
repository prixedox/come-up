extends GutTest


func _sim() -> HustlerSim:
	var config := HustlerConfig.new()
	return HustlerSim.new(config, HustlerSim.new_game(config, 1))


func test_a_bundle_pays_once_and_the_last_pays_the_bonus() -> void:
	var sim := _sim()
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "lost_cash_found", id = 3}, {}), "")
	assert_eq(sim.state.dirty_cash, cash + LostCash.PAY)
	assert_eq(HustlerOps.apply(sim, {op = "lost_cash_found", id = 3}, {}), "", "a second claim is no error")
	assert_eq(sim.state.dirty_cash, cash + LostCash.PAY, "and pays nothing")
	for id in LostCash.COUNT:
		HustlerOps.apply(sim, {op = "lost_cash_found", id = id}, {})
	assert_eq(sim.state.dirty_cash, cash + LostCash.PAY * LostCash.COUNT + LostCash.BONUS)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "lost_cash_all"))


func test_a_bad_bundle_id_is_refused() -> void:
	var sim := _sim()
	for id: Variant in [-1, LostCash.COUNT, "7", null]:
		assert_ne(HustlerOps.apply(sim, {op = "lost_cash_found", id = id}, {}), "", str(id))


func test_a_save_keeps_only_real_ids_once() -> void:
	var d := {found = [1.0, 1, 40, "x", 2]}
	assert_true(LostCash.new().read(d))
	assert_eq(d.found, [1, 2])


func test_every_bundle_lies_on_open_dry_ground_clear_of_landmarks() -> void:
	assert_eq(LostCashJob.SPOTS.size(), LostCash.COUNT)
	var l := District.layout()
	var marks := WorldMap.landmarks(l)
	for i in LostCashJob.SPOTS.size():
		var at := LostCashJob.SPOTS[i]
		assert_true(l.is_point_free(at, 1.0), "bundle %d at %s is off roads and buildings" % [i, at])
		assert_true(l.terrain.water_at(at).is_empty(), "bundle %d at %s is out of the water" % [i, at])
		assert_gt(WorldMap.ground_at(at), WorldMap.SEA_LEVEL + 0.5, "bundle %d at %s is dry" % [i, at])
		assert_false(District.RECT.has_point(at), "bundle %d is out in the county" % i)
		assert_true(Geometry2D.is_point_in_polygon(at, WorldMap.coasts()[0]), "bundle %d at %s is on the main island, where a player can walk to it" % [i, at])
		for m: Dictionary in marks:
			if Vector2(m.at.x, m.at.z).distance_to(at) < 4.0:
				fail_test("bundle %d at %s is inside the %s" % [i, at, m.kind])
