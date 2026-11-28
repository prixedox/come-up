extends GutTest

const Tier := HustlerConfig.CarTier


func _sim() -> HustlerSim:
	var config := HustlerConfig.new()
	return HustlerSim.new(config, HustlerSim.new_game(config, 1))


func test_unknown_or_malformed_request_is_refused() -> void:
	var sim := _sim()
	for op in [{}, {op = 3}, {op = "print_money"}]:
		assert_ne(HustlerOps.apply(sim, op, {kind = &"beater"}), "", str(op))
	assert_eq(sim.state.stolen_cars.size(), 0)


func test_steal_uses_the_tier_of_the_car_the_host_found() -> void:
	var sim := _sim()
	assert_eq(HustlerOps.apply(sim, {op = "steal", car = "Car1"}, {kind = &"beater"}), "")
	assert_eq(sim.state.stolen_cars.size(), 1)
	assert_eq(sim.state.stolen_cars[0].tier, Tier.JUNKER)
	assert_ne(HustlerOps.apply(sim, {op = "steal", car = "Car2"}, {kind = &"sedan"}), "", "mid tier needs lockpick 2")
	assert_ne(HustlerOps.apply(sim, {op = "steal", car = "Nope"}, {}), "")


func test_a_theft_the_townspeople_saw_or_missed_skips_the_dice() -> void:
	var sim := _sim()
	sim.config.witness_percent = 100
	assert_eq(HustlerOps.apply(sim, {op = "steal", car = "Car1", seen = false}, {kind = &"beater"}), "")
	assert_eq(sim.state.heat, 2, "nobody looked, whatever the odds")
	sim.config.witness_percent = 0
	assert_eq(HustlerOps.apply(sim, {op = "steal", car = "Car2", seen = true}, {kind = &"beater"}), "")
	assert_eq(sim.state.heat, 2 + 4, "seen: double heat")
	assert_eq(sim.events[-1], {ev = "seen", heat = 4})
	assert_ne(HustlerOps.apply(sim, {op = "steal", car = "Car3", seen = "maybe"}, {kind = &"beater"}), "")
	assert_eq(sim.state.thefts, 2, "a malformed claim steals nothing")


func test_a_carjack_needs_no_lock_and_is_always_seen() -> void:
	var sim := _sim()
	sim.config.witness_percent = 0
	assert_eq(HustlerOps.apply(sim, {op = "steal", car = "Traffic1", seen = false}, {kind = &"coupe", carjack = true}), "",
		"a premium car with its engine running needs neither a hacking tool nor a picked lock")
	assert_eq(sim.state.thefts, 1)
	assert_eq(sim.events[-1].ev, "seen", "the driver saw, whatever the townspeople say")


func test_strip_then_sell_turns_a_car_into_cash() -> void:
	var sim := _sim()
	var cash := sim.state.dirty_cash
	HustlerOps.apply(sim, {op = "steal", car = "Car1"}, {kind = &"estate"})
	var car := {id = sim.state.stolen_cars[0].id, place = HustlerSim.Place.ALLEY}
	assert_ne(HustlerOps.apply(sim, {op = "strip", car = "Car9"}, {}), "")
	for i in sim.config.strip_parts.size():
		assert_eq(HustlerOps.apply(sim, {op = "strip", car = "Car1"}, car), "")
		assert_ne(HustlerOps.apply(sim, {op = "strip", car = "Car1"}, car), "", "one part at a time")
		sim.advance(sim.strip_minutes(HustlerSim.Place.ALLEY) / sim.config.strip_parts.size())
	assert_true(sim.state.stolen_cars.is_empty(), "stripped to the shell")
	assert_ne(HustlerOps.apply(sim, {op = "sell"}, {}), "", "ask for an offer first")
	assert_eq(HustlerOps.apply(sim, {op = "offer"}, {}), "")
	assert_eq(HustlerOps.apply(sim, {op = "sell"}, {}), "")
	assert_gt(sim.state.dirty_cash, cash)


func test_paying_the_shark_hands_over_cash_up_to_the_balance() -> void:
	var sim := _sim()
	assert_eq(HustlerOps.apply(sim, {op = "pay_debt"}, {}), "")
	assert_eq(sim.state.dirty_cash, 0)
	assert_eq(sim.state.debt_balance, 5000 - 200)
	assert_ne(HustlerOps.apply(sim, {op = "pay_debt"}, {}), "", "nothing left in hand")
	sim.state.dirty_cash = 9000
	assert_eq(HustlerOps.apply(sim, {op = "pay_debt"}, {}), "")
	assert_eq(sim.state.debt_balance, 0)
	assert_eq(sim.state.dirty_cash, 9000 - 4800)


func test_the_printer_stands_in_the_rented_garage() -> void:
	var sim := _sim()
	sim.state.dirty_cash = 5000
	assert_ne(HustlerOps.apply(sim, {op = "buy_printer"}, {}), "", "no garage yet")
	assert_ne(HustlerOps.apply(sim, {op = "print"}, {}), "")
	assert_eq(HustlerOps.apply(sim, {op = "rent_garage"}, {}), "")
	assert_ne(HustlerOps.apply(sim, {op = "print", quality = 0.5}, {}), "", "no printer yet")
	assert_eq(HustlerOps.apply(sim, {op = "buy_printer"}, {}), "")
	for bad in [null, "high", 1.5, -0.1]:
		assert_ne(HustlerOps.apply(sim, {op = "print", quality = bad}, {}), "", "quality %s" % str(bad))
	assert_eq(HustlerOps.apply(sim, {op = "print", quality = 0.8}, {}), "")
	assert_eq(sim.state.batch.quality, 0.8)
	assert_ne(HustlerOps.apply(sim, {op = "print", quality = 0.8}, {}), "", "one batch at a time")


func test_the_fence_buys_parts_and_fake_cash_together() -> void:
	var sim := _sim()
	assert_ne(HustlerOps.apply(sim, {op = "sell"}, {}), "", "nothing to sell")
	sim.state.parts_value = 100
	sim.state.fake_cash.append({face_value = 1000, quality = 1.0})
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "offer"}, {}), "")
	assert_eq(HustlerOps.apply(sim, {op = "sell"}, {}), "")
	assert_eq(sim.state.dirty_cash, cash + 51 + 450, "his opening offer: 60% less 15%")
	assert_eq(sim.state.parts_value, 0)
	assert_true(sim.state.fake_cash.is_empty())


func test_every_car_kind_has_a_tier_and_a_valid_spec() -> void:
	assert_true(CityCars.register_all())
	# The motorbike and bus are built in but kept out of CarSpecs.kinds() (the engine's car parks and traffic).
	for kind: StringName in HustlerOps.CAR_TIERS:
		assert_true(kind in CarSpecs.kinds() or kind in [CarSpecs.BIKE, CarSpecs.BUS], str(kind))
	for kind: StringName in Places.STREET_KINDS:
		assert_true(HustlerOps.CAR_TIERS.has(kind), str(kind))
	assert_eq(Places.STREET_KINDS.size(), Places.MIXED.size())


func test_a_request_that_is_the_current_job_completes_it() -> void:
	var sim := _sim()
	assert_eq(HustlerOps.apply(sim, {op = "take_job"}, {}), "")
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "steal", car = "Car1"}, {kind = &"beater"}), "")
	assert_eq(sim.state.dirty_cash, cash + Jobs.LIST[0].pay)
	assert_eq(sim.state.jobs_done, 1)
	assert_ne(HustlerOps.apply(sim, {op = "deliver"}, {}), "", "no package")
