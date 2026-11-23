extends GutTest

const DAY := HustlerConfig.MINUTES_PER_DAY
const Tier := HustlerConfig.CarTier


func _sim(dirty_cash := 200, seed := 1) -> HustlerSim:
	var config := HustlerConfig.new()
	var state := HustlerSim.new_game(config, seed)
	state.dirty_cash = dirty_cash
	return HustlerSim.new(config, state)


func test_new_game_starts_from_economy_doc() -> void:
	var config := HustlerConfig.new()
	var s := HustlerSim.new_game(config, 1)
	assert_eq(s.dirty_cash, 200)
	assert_eq(s.debt_balance, 5000)
	assert_true(s.has_motel_room)
	assert_eq(s.version, HustlerState.VERSION)


func test_midnight_charges_motel_and_garage() -> void:
	var sim := _sim(1000)
	assert_eq(sim.rent_garage(), "")
	sim.advance(DAY)
	assert_eq(sim.state.dirty_cash, 1000 - 150 - 40 - 150)
	assert_true(sim.state.has_garage)


func test_unpaid_rent_loses_garage_and_motel() -> void:
	var sim := _sim(150)
	sim.rent_garage()
	sim.advance(DAY)
	assert_false(sim.state.has_garage)
	assert_false(sim.state.has_motel_room)


func test_week_end_collects_shortfall_of_installment() -> void:
	var sim := _sim(5000)
	sim.pay_debt(400)
	sim.advance(7 * DAY)
	assert_eq(sim.state.debt_balance, 4000)
	assert_eq(sim.state.dirty_cash, 5000 - 1000 - 7 * 40)
	assert_eq(sim.state.missed_payments, 0)


func test_week_end_paid_ahead_collects_nothing() -> void:
	var sim := _sim(5000)
	sim.pay_debt(1500)
	sim.advance(7 * DAY)
	assert_eq(sim.state.debt_balance, 3500)
	assert_eq(sim.state.debt_paid_this_week, 0)


func test_week_end_cant_pay_adds_penalty() -> void:
	var sim := _sim(1000)
	sim.advance(7 * DAY)
	assert_eq(sim.state.debt_balance, 6000)
	assert_eq(sim.state.missed_payments, 1)
	assert_eq(sim.state.dirty_cash, 1000 - 7 * 40)


func test_last_small_balance_collects_only_what_is_owed() -> void:
	var sim := _sim(6000)
	sim.pay_debt(4700)
	sim.advance(14 * DAY)
	assert_eq(sim.state.debt_balance, 0)
	assert_eq(sim.state.dirty_cash, 6000 - 4700 - 300 - 14 * 40)


func test_pay_debt_refuses_more_than_cash_or_balance() -> void:
	var sim := _sim(100)
	assert_ne(sim.pay_debt(101), "")
	sim.state.dirty_cash = 10_000
	assert_ne(sim.pay_debt(5001), "")


func test_steal_car_needs_lockpick_and_hacking_tool() -> void:
	var sim := _sim()
	assert_eq(sim.steal_car(Tier.JUNKER), "")
	assert_ne(sim.steal_car(Tier.MID), "")
	sim.state.lockpick_level = 3
	assert_ne(sim.steal_car(Tier.PREMIUM), "")
	sim.state.has_hacking_tool = true
	assert_eq(sim.steal_car(Tier.PREMIUM), "")


func test_strip_in_garage_full_value_in_alley_reduced() -> void:
	var garage := _sim(1000, 7)
	var alley := _sim(1000, 7)
	garage.rent_garage()
	garage.steal_car(Tier.JUNKER)
	alley.steal_car(Tier.JUNKER)
	garage.strip_car(Tier.JUNKER)
	alley.strip_car(Tier.JUNKER)
	assert_between(garage.state.parts_value, 250, 400)
	assert_eq(alley.state.parts_value, garage.state.parts_value * 60 / 100)
	assert_eq(garage.state.stolen_cars.size(), 0)


func test_sell_parts_pays_fence_rate_with_haggle() -> void:
	for case in [[-1.0, 510], [0.0, 600], [1.0, 690]]:
		var sim := _sim(0)
		sim.state.parts_value = 1000
		sim.sell_parts(case[0])
		assert_eq(sim.state.dirty_cash, case[1], "haggle %s" % case[0])
		assert_eq(sim.state.parts_value, 0)


func test_print_batch_finishes_after_20_real_minutes_and_sells_by_quality() -> void:
	for case in [[0.0, 200], [1.0, 450]]:
		var sim := _sim(HustlerConfig.new().printer_price + 100)
		sim.buy_printer()
		sim.start_print_batch(case[0])
		assert_eq(sim.state.dirty_cash, 0)
		sim.advance(HustlerConfig.real_minutes(20) - 1)
		assert_ne(sim.sell_fake_cash(), "")
		sim.advance(1)
		assert_eq(sim.sell_fake_cash(), "")
		assert_eq(sim.state.dirty_cash, case[1], "quality %s" % case[0])


func test_same_seed_same_outcome() -> void:
	assert_eq(_strip_twenty(42), _strip_twenty(42))
	assert_ne(_strip_twenty(42), _strip_twenty(43))


func _strip_twenty(seed: int) -> int:
	var sim := _sim(200, seed)
	for i in 20:
		sim.steal_car(Tier.JUNKER)
		sim.strip_car(Tier.JUNKER)
	return sim.state.parts_value


func test_practice_on_junkers_unlocks_mid_then_premium_lockpicking() -> void:
	var sim := _sim()
	for i in 4:
		assert_eq(sim.steal_car(Tier.JUNKER), "")
	assert_eq(sim.state.lockpick_level, 1)
	assert_ne(sim.steal_car(Tier.MID), "", "a refused theft is no practice")
	assert_eq(sim.state.thefts, 4)
	sim.steal_car(Tier.JUNKER)
	assert_eq(sim.state.lockpick_level, 2, "5 thefts")
	assert_eq(sim.steal_car(Tier.MID), "")
	for i in 9:
		sim.steal_car(Tier.MID)
	assert_eq(sim.state.lockpick_level, 3, "15 thefts")


func test_strip_takes_the_tier_of_the_car_stripped() -> void:
	var sim := _sim()
	sim.state.lockpick_level = 2
	sim.steal_car(Tier.JUNKER)
	sim.steal_car(Tier.MID)
	assert_ne(sim.strip_car(Tier.PREMIUM), "")
	assert_eq(sim.strip_car(Tier.MID), "")
	assert_eq(sim.state.stolen_cars, [Tier.JUNKER] as Array[int])
	assert_between(sim.state.parts_value, 600 * 60 / 100, 900 * 60 / 100, "mid parts, alley yield")


func test_save_round_trip_through_json_keeps_playing_the_same() -> void:
	var sim := _sim(3000, 9)
	sim.buy_printer()
	sim.start_print_batch(0.4)
	sim.steal_car(Tier.JUNKER)
	sim.advance(500)
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_not_null(copy)
	assert_eq(copy.to_dict(), sim.state.to_dict())
	var other := HustlerSim.new(sim.config, copy)
	for s: HustlerSim in [sim, other]:
		s.strip_car(Tier.JUNKER)
		s.advance(HustlerConfig.real_minutes(20))
	assert_eq(other.state.to_dict(), sim.state.to_dict(), "same rolls and the batch finishes the same")


func test_a_damaged_save_is_refused_not_half_loaded() -> void:
	var good := _sim().state.to_dict()
	for broken: Dictionary in [{}, {version = 99}]:
		assert_null(HustlerState.from_dict(broken))
	for field in ["dirty_cash", "has_garage", "rng_state", "stolen_cars"]:
		var d := good.duplicate(true)
		d[field] = "garbage"
		assert_null(HustlerState.from_dict(d), field)
	var d := good.duplicate(true)
	d.stolen_cars = [7]
	assert_null(HustlerState.from_dict(d), "unknown car tier")
	assert_push_error_count(7)
