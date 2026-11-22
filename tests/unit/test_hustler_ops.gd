extends GutTest

const Tier := HustlerConfig.CarTier


func _sim() -> HustlerSim:
	var config := HustlerConfig.new()
	return HustlerSim.new(config, HustlerSim.new_game(config, 1))


func test_unknown_or_malformed_request_is_refused() -> void:
	var sim := _sim()
	for op in [{}, {op = 3}, {op = "print_money"}]:
		assert_ne(HustlerOps.apply(sim, op, &"lidovka"), "", str(op))
	assert_eq(sim.state.stolen_cars.size(), 0)


func test_steal_uses_the_tier_of_the_car_the_host_found() -> void:
	var sim := _sim()
	assert_eq(HustlerOps.apply(sim, {op = "steal", car = "Car1"}, &"lidovka"), "")
	assert_eq(sim.state.stolen_cars, [Tier.JUNKER] as Array[int])
	assert_ne(HustlerOps.apply(sim, {op = "steal", car = "Car2"}, &"hranatka"), "", "mid tier needs lockpick 2")
	assert_ne(HustlerOps.apply(sim, {op = "steal", car = "Nope"}, &""), "")


func test_strip_then_sell_turns_a_car_into_cash() -> void:
	var sim := _sim()
	var cash := sim.state.dirty_cash
	HustlerOps.apply(sim, {op = "steal", car = "Car1"}, &"dvoutaktka")
	assert_ne(HustlerOps.apply(sim, {op = "strip", car = "Car9"}, &""), "")
	assert_eq(HustlerOps.apply(sim, {op = "strip", car = "Car1"}, &"dvoutaktka"), "")
	assert_eq(HustlerOps.apply(sim, {op = "sell"}, &""), "")
	assert_gt(sim.state.dirty_cash, cash)
