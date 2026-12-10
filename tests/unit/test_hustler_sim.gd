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
	assert_eq(sim.state.dirty_cash, 0, "the shark's men took the %d left after rent" % (1000 - 7 * 40))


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


## Takes every part off the oldest stolen car; returns the in-game minutes it took.
func _strip_whole(sim: HustlerSim, place: HustlerSim.Place) -> int:
	var id: int = sim.state.stolen_cars[0].id
	var start := sim.state.minute
	while not sim.stolen_car(id).is_empty():
		assert_eq(sim.strip_part(id, place), "")
		sim.advance(sim.stolen_car(id).working_until - sim.state.minute)
	return sim.state.minute - start


func test_strip_in_garage_full_value_and_faster_in_alley_reduced() -> void:
	var garage := _sim(1000, 7)
	var alley := _sim(1000, 7)
	garage.rent_garage()
	garage.steal_car(Tier.JUNKER)
	alley.steal_car(Tier.JUNKER)
	var value: int = garage.state.stolen_cars[0].value
	assert_between(value, 250, 400)
	assert_eq(_strip_whole(garage, HustlerSim.Place.GARAGE), HustlerConfig.real_minutes(3))
	assert_eq(_strip_whole(alley, HustlerSim.Place.ALLEY), HustlerConfig.real_minutes(6))
	var shares := 0
	for part in garage.config.strip_parts:
		shares += value * part.share / 100
	assert_eq(garage.state.parts_value, shares, "each part pays its share")
	assert_almost_eq(float(alley.state.parts_value), garage.state.parts_value * 0.6, 3.0)
	assert_eq(garage.state.stolen_cars.size(), 0)


func test_each_part_comes_off_in_order_and_stopping_keeps_it_on() -> void:
	var sim := _sim()
	sim.steal_car(Tier.JUNKER)
	var id: int = sim.state.stolen_cars[0].id
	assert_ne(sim.strip_part(id, HustlerSim.Place.GARAGE), "", "no garage rented")
	assert_eq(sim.strip_part(id, HustlerSim.Place.ALLEY), "")
	sim.advance(10)
	assert_eq(sim.stop_work(id), "")
	sim.advance(200)
	assert_eq(sim.stolen_car(id).parts_off, 0, "stopped half way: nothing came off")
	assert_eq(sim.state.parts_value, 0)
	assert_ne(sim.stop_work(id), "", "nobody working")
	sim.strip_part(id, HustlerSim.Place.ALLEY)
	sim.advance(sim.stolen_car(id).working_until - sim.state.minute)
	assert_eq(sim.stolen_car(id).parts_off, 1)
	assert_eq(sim.events[-1].part, "wheels")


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
	return sim.state.stolen_cars.reduce(func(sum: int, car: Dictionary) -> int: return sum + car.value, 0)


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


func test_each_stolen_car_keeps_its_tier_and_value() -> void:
	var sim := _sim()
	sim.state.lockpick_level = 2
	sim.steal_car(Tier.JUNKER)
	sim.steal_car(Tier.MID)
	assert_ne(sim.strip_part(99, HustlerSim.Place.ALLEY), "", "no such car")
	var mid: Dictionary = sim.state.stolen_cars[1]
	assert_eq(mid.tier, Tier.MID)
	assert_between(mid.value, 600, 900)
	assert_ne(mid.id, sim.state.stolen_cars[0].id)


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
		s.strip_part(s.state.stolen_cars[0].id, HustlerSim.Place.ALLEY)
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
	d.stolen_cars = [{id = 1, tier = 7, value = 300, parts_off = 0, working_until = -1, place = 0}]
	assert_null(HustlerState.from_dict(d), "unknown car tier")
	assert_push_error_count(7)


func test_a_stolen_car_keeps_where_it_was_left_and_a_bad_spot_is_refused() -> void:
	var sim := _sim()
	sim.steal_car(Tier.JUNKER)
	sim.state.stolen_cars[0].merge({kind = "estate", seed = 412, at = [10.5, -3.0, 1.2]}, true)
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.stolen_cars[0].at, [10.5, -3.0, 1.2])
	assert_eq([copy.stolen_cars[0].kind, copy.stolen_cars[0].seed], ["estate", 412])
	for bad: Dictionary in [{at = [1.0, 2.0]}, {at = ["x", 0, 0]}, {kind = "tank"}, {seed = "red"}]:
		var d := sim.state.to_dict()
		d.stolen_cars[0].merge(bad, true)
		assert_null(HustlerState.from_dict(d), str(bad))
	assert_push_error_count(4)


func test_a_version_7_save_parks_its_stolen_cars_by_the_garage() -> void:
	var sim := _sim()
	assert_eq(sim.steal_car(Tier.JUNKER), "")
	var d := sim.state.to_dict()
	d.version = 7
	for key in ["kind", "seed", "at"]:
		d.stolen_cars[0].erase(key)
	var s := HustlerState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(s)
	assert_eq([s.stolen_cars[0].kind, s.stolen_cars[0].at], ["", []], "nowhere known: Main parks it by the garage")


func test_a_save_from_the_old_island_parks_its_stolen_cars_by_the_garage() -> void:
	var sim := _sim()
	assert_eq(sim.steal_car(Tier.JUNKER), "")
	sim.state.stolen_cars[0].merge({kind = "beater", seed = 7, at = [200.0, 210.0, 0.5]}, true)
	var d := sim.state.to_dict()
	for old: int in [22, 23]:
		d.version = old
		var s := HustlerState.from_dict(JSON.parse_string(JSON.stringify(d)))
		assert_not_null(s)
		assert_eq(s.stolen_cars[0].at, [], "version %d: its old spot is on an older island: Main parks it by the garage" % old)
		assert_eq(s.stolen_cars[0].kind, "beater", "the car itself is kept")
	d.version = HustlerState.VERSION
	assert_eq(HustlerState.from_dict(JSON.parse_string(JSON.stringify(d))).stolen_cars[0].at, [200.0, 210.0, 0.5],
		"a save from this island keeps where it was left")


func test_the_fixer_pays_for_each_job_in_order() -> void:
	var sim := _sim(0)
	assert_eq(sim.job_event("steal"), 0, "no job taken yet")
	assert_eq(sim.take_job(), "")
	assert_ne(sim.take_job(), "", "one job at a time")
	assert_eq(sim.job_event("sell"), 0, "not this job's goal")
	assert_eq(sim.job_event("steal"), Jobs.LIST[0].pay)
	assert_eq(sim.state.dirty_cash, Jobs.LIST[0].pay)
	assert_eq(sim.current_job(), Jobs.LIST[1])
	assert_false(sim.state.job_active)


func test_a_late_package_is_lost_and_counted() -> void:
	var sim := _sim()
	sim.state.jobs_done = Jobs.LIST.find_custom(func(j: Dictionary) -> bool: return j.goal == "deliver")
	assert_ne(sim.deliver(), "", "no package before taking the job")
	sim.take_job()
	var due := sim.state.package_due
	assert_eq(due, sim.state.minute + sim.current_job().minutes)
	sim.advance(due - sim.state.minute)
	assert_eq(sim.deliver(), "", "on time")
	sim.advance(1)
	assert_false(sim.state.job_active)
	assert_eq(sim.events[-1].ev, "job_failed")
	assert_ne(sim.deliver(), "", "the package is gone")
	assert_eq(sim.current_job().goal, "deliver", "and the fixer offers it again")


func test_a_job_already_met_pays_when_taken() -> void:
	var sim := _sim()
	sim.state.jobs_done = Jobs.LIST.find_custom(func(j: Dictionary) -> bool: return j.has("done_if"))
	sim.state.has_garage = true
	var cash := sim.state.dirty_cash
	assert_eq(sim.take_job(), "")
	assert_gt(sim.state.dirty_cash, cash)
	assert_false(sim.state.job_active)


func test_after_the_tutorial_the_last_job_repeats_once_a_day() -> void:
	var sim := _sim()
	sim.state.jobs_done = Jobs.LIST.size() + 3
	assert_eq(sim.current_job(), Jobs.LIST[-1])
	assert_eq(sim.take_job(), "")
	sim.deliver()
	sim.job_event("deliver")
	assert_ne(sim.take_job(), "", "one run a day")
	sim.advance(DAY)
	assert_eq(sim.take_job(), "", "next day")


func test_a_version_1_save_loads_with_the_fixer_from_the_start() -> void:
	var d := _sim().state.to_dict()
	d.version = 1
	for key in ["jobs_done", "job_active", "package_due", "job_taken_day", "next_car_id"]:
		d.erase(key)
	d.stolen_cars = [Tier.MID]
	var s := HustlerState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(s)
	assert_eq(s.jobs_done, 0)
	assert_eq(s.package_due, -1)
	assert_eq(s.version, HustlerState.VERSION)
	assert_eq(s.stolen_cars[0].tier, Tier.MID, "old stolen cars keep their tier")
	assert_eq(s.stolen_cars[0].value, 750, "and are worth the middle of it")
	assert_eq(s.next_car_id, 2)


func test_haggling_pushes_the_offer_up_a_step_at_a_time() -> void:
	var sim := _sim(0)
	sim.config.haggle_walk_percent = [0, 0, 0] as Array[int]
	assert_ne(sim.fence_offer(), "", "no parts")
	sim.state.parts_value = 1000
	assert_ne(sim.push_fence(), "", "no offer yet")
	assert_eq(sim.fence_offer(), "")
	assert_eq(sim.offer(), 510, "opens at the bottom of the haggle range")
	for i in 3:
		assert_eq(sim.push_fence(), "")
	assert_eq(sim.offer(), 690, "pushed all the way")
	assert_ne(sim.push_fence(), "", "no higher")
	assert_eq(sim.sell_to_fence(), "")
	assert_eq(sim.state.dirty_cash, 690)
	assert_eq(sim.state.haggle_pushes, -1)


func test_a_fence_who_walks_off_wont_deal_for_an_hour() -> void:
	var sim := _sim(0)
	sim.config.haggle_walk_percent = [100, 100, 100] as Array[int]
	sim.state.parts_value = 1000
	sim.fence_offer()
	assert_eq(sim.push_fence(), "")
	assert_eq(sim.state.haggle_pushes, -1, "the offer is gone")
	assert_eq(sim.events[-1].ev, "fence_walked")
	assert_ne(sim.fence_offer(), "")
	assert_ne(sim.sell_to_fence(), "")
	sim.advance(sim.config.fence_sulk_minutes)
	assert_eq(sim.fence_offer(), "", "back after his hour")
	assert_eq(sim.state.parts_value, 1000, "the parts were never sold")


func _miss_a_payment(sim: HustlerSim) -> void:
	sim.state.dirty_cash = 50
	sim.advance(DAY * 7 - sim.state.minute % (DAY * 7))


func test_the_shark_takes_more_with_each_missed_payment() -> void:
	var sim := _sim()
	sim.state.lockpick_level = 2
	sim.state.has_motel_room = false
	sim.steal_car(Tier.JUNKER)
	sim.steal_car(Tier.MID)
	sim.state.has_printer = true
	_miss_a_payment(sim)
	var visit: Dictionary = sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "shark_collected")[-1]
	assert_eq([visit.missed, visit.cash, visit.car_id, visit.printer], [1, 50, -1, false], "first: the cash")
	assert_eq(sim.state.dirty_cash, 0)
	var newest: int = sim.state.stolen_cars[-1].id
	_miss_a_payment(sim)
	visit = sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "shark_collected")[-1]
	assert_eq(visit.car_id, newest, "second: the newest stolen car")
	assert_eq(sim.state.stolen_cars.size(), 1)
	assert_true(sim.state.has_printer)
	_miss_a_payment(sim)
	visit = sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "shark_collected")[-1]
	assert_true(visit.printer, "third: the printer")
	assert_false(sim.state.has_printer)
	assert_gt(sim.state.debt_balance, 5000, "and the debt still grows")


func test_the_shark_reminds_a_day_before_the_installment() -> void:
	var sim := _sim(0)
	sim.state.has_motel_room = false
	sim.advance(DAY * 6)
	var soon := sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "installment_soon")
	assert_eq(soon.size(), 1)
	assert_eq(soon[0].due, 1000)
	assert_eq(soon[0].day, 8, "shown as day 8, when he collects")


func test_unpaid_rent_is_announced() -> void:
	var sim := _sim(0)
	sim.advance(DAY)
	assert_eq(sim.events[0], {ev = "rent_unpaid", what = "motel room"})


func test_sleep_at_night_wakes_in_the_morning_and_time_runs_on() -> void:
	var sim := _sim()
	assert_eq(sim.state.minute, 8 * 60, "a new game starts at 08:00")
	assert_ne(sim.sleep(), "", "too early")
	sim.advance(13 * 60)
	assert_eq(sim.sleep(), "")
	assert_eq(sim.state.minute, DAY + 7 * 60, "07:00 next day")
	assert_eq(sim.state.dirty_cash, 200 - 40, "a night's rent was paid while asleep")


func test_a_lost_room_can_be_rented_again() -> void:
	var sim := _sim(0)
	sim.advance(DAY)
	assert_false(sim.state.has_motel_room)
	sim.advance(13 * 60)
	assert_ne(sim.sleep(), "", "no room")
	assert_ne(sim.rent_motel(), "", "no money")
	sim.state.dirty_cash = 100
	assert_eq(sim.rent_motel(), "")
	assert_eq(sim.state.dirty_cash, 60)
	assert_ne(sim.rent_motel(), "", "already rented")


func test_the_fixer_sells_the_hacking_tool_once_he_knows_you() -> void:
	var sim := _sim(5000)
	assert_false(sim.hacking_tool_for_sale())
	assert_ne(sim.buy_hacking_tool(), "", "not after no jobs")
	sim.state.jobs_done = 3
	assert_true(sim.hacking_tool_for_sale())
	assert_eq(sim.buy_hacking_tool(), "")
	assert_eq(sim.state.dirty_cash, 3000)
	assert_false(sim.hacking_tool_for_sale())
	assert_ne(sim.buy_hacking_tool(), "", "one is enough")


func test_a_revinned_car_sells_whole_at_the_dealer() -> void:
	var sim := _sim(1000)
	sim.steal_car(Tier.JUNKER)
	var id: int = sim.state.stolen_cars[0].id
	var value: int = sim.state.stolen_cars[0].value
	assert_ne(sim.sell_car(id), "", "old VIN")
	assert_ne(sim.start_revin(id, HustlerSim.Place.ALLEY), "", "needs the garage")
	sim.rent_garage()
	assert_eq(sim.start_revin(id, HustlerSim.Place.GARAGE), "")
	assert_ne(sim.strip_part(id, HustlerSim.Place.GARAGE), "", "busy")
	sim.advance(sim.config.revin_minutes)
	assert_true(sim.stolen_car(id).revinned)
	assert_eq(sim.events[-1], {ev = "revinned", id = id})
	var cash := sim.state.dirty_cash
	assert_eq(sim.sell_car(id), "")
	assert_eq(sim.state.dirty_cash, cash + value * 80 / 100)
	assert_true(sim.state.stolen_cars.is_empty())


func test_a_half_stripped_car_cant_get_a_new_vin() -> void:
	var sim := _sim(1000)
	sim.rent_garage()
	sim.steal_car(Tier.JUNKER)
	var id: int = sim.state.stolen_cars[0].id
	sim.strip_part(id, HustlerSim.Place.GARAGE)
	sim.advance(sim.config.strip_part_minutes)
	assert_ne(sim.start_revin(id, HustlerSim.Place.GARAGE), "")


func test_the_layer_is_won_once_with_debt_paid_garage_and_printer() -> void:
	var sim := _sim(20000)
	sim.state.parts_value = 1000
	sim.state.haggle_pushes = 0
	sim.sell_to_fence()
	assert_eq(sim.state.earned.cars, 510)
	sim.pay_debt(5000)
	sim.rent_garage()
	assert_false(sim.state.layer_won, "no printer yet")
	sim.buy_printer()
	assert_true(sim.state.layer_won)
	var won := sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "layer_won")
	assert_eq(won.size(), 1)
	assert_eq(won[0].earned, {cars = 510})
	sim.state.has_garage = false
	sim.rent_garage()
	assert_eq(sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "layer_won").size(), 1, "only once")
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_true(copy.layer_won)
	assert_eq(copy.earned, {cars = 510})


func _unseen(sim: HustlerSim) -> void:
	sim.config.witness_percent = 0


func test_thefts_raise_heat_by_tier_and_a_witness_doubles_it() -> void:
	var sim := _sim()
	_unseen(sim)
	sim.state.lockpick_level = 2
	sim.steal_car(Tier.JUNKER)
	sim.steal_car(Tier.MID)
	assert_eq(sim.state.heat, 2 + 4)
	sim.config.witness_percent = 100
	sim.steal_car(Tier.JUNKER)
	assert_eq(sim.state.heat, 6 + 4)
	assert_eq(sim.events[-1], {ev = "seen", heat = 4})


func test_heat_cools_each_day_and_faster_lying_low() -> void:
	var sim := _sim()
	sim.state.heat = 50
	sim.state.crime_today = true
	# Crime in old town: a district with none that day cools 1.5x faster (DistrictHeat.decay).
	sim.state.crime_in = {old_town = true}
	sim.advance(DAY - sim.state.minute % DAY)
	assert_eq(sim.state.heat, 45, "10% on a day with crime")
	sim.advance(DAY)
	assert_eq(sim.state.heat, 45 - 45 * 30 / 100, "30% lying low")


func test_heat_walks_the_investigation_up_to_a_raid() -> void:
	var sim := _sim(1000)
	_unseen(sim)
	sim.rent_garage()
	sim.steal_car(Tier.JUNKER)
	sim.state.parts_value = 300
	sim._add_stock("moss", 6, 0.5)
	sim.state.heat = 23
	sim.steal_car(Tier.JUNKER)
	assert_eq(sim.state.investigation, 1, "rumour at 25")
	assert_eq(sim.events[-1], {ev = "investigation", step = 1})
	sim.state.heat = 99
	sim.steal_car(Tier.JUNKER)
	var raid: Dictionary = sim.events[-1]
	assert_eq(raid.ev, "raid")
	assert_eq(raid.car_ids.size(), 3, "every stolen car taken")
	assert_eq(raid.parts, 300)
	assert_eq(raid.product, 6)
	assert_true(sim.state.stock.is_empty(), "the stash goes too")
	assert_true(sim.state.stolen_cars.is_empty())
	assert_eq(sim.state.heat, 50)
	assert_eq(sim.state.investigation, 2, "still watched after the raid")
	assert_true(sim.garage_sealed())
	sim.state.batch = {}
	sim.state.has_printer = true
	assert_string_contains(sim.start_print_batch(0.5), "sealed")
	sim.advance(2 * DAY)
	assert_false(sim.garage_sealed())


func test_a_bribe_cools_things_once_a_day_at_a_rising_price() -> void:
	var sim := _sim(5000)
	assert_ne(sim.bribe(), "", "no heat")
	sim.state.heat = 60
	sim.state.investigation = 3
	var price := sim.bribe_price()
	assert_eq(price, 200 + 600)
	assert_eq(sim.bribe(), "")
	assert_eq(sim.state.heat, 40)
	assert_eq(sim.state.investigation, 2, "informant dropped below 65")
	assert_eq(sim.state.dirty_cash, 5000 - price)
	assert_ne(sim.bribe(), "", "once a day")


func test_alley_strips_poor_fakes_and_whole_cars_draw_heat() -> void:
	var sim := _sim(1000)
	_unseen(sim)
	sim.steal_car(Tier.JUNKER)
	var id: int = sim.state.stolen_cars[0].id
	sim.state.heat = 0
	sim.strip_part(id, HustlerSim.Place.ALLEY)
	sim.advance(sim.stolen_car(id).working_until - sim.state.minute)
	var alley: int = sim.config.heat_alley_part
	assert_eq(sim.state.heat, alley, "a part off in the open")
	sim.state.fake_cash.append({face_value = 1000, quality = 0.5})
	sim.sell_fake_cash()
	assert_eq(sim.state.heat, alley + 3, "half-good fakes: half of 6")


func test_a_theft_seen_at_high_heat_brings_a_chase() -> void:
	var sim := _sim()
	assert_eq(sim.steal_car_witnessed(HustlerConfig.CarTier.JUNKER, true), "")
	assert_false(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "chase"), "a first theft is not worth a chase")
	sim.events.clear()
	sim.state.heat = sim.config.chase_heat - 1
	assert_eq(sim.steal_car_witnessed(HustlerConfig.CarTier.JUNKER, false), "")
	assert_false(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "chase"), "nobody saw it")
	assert_eq(sim.steal_car_witnessed(HustlerConfig.CarTier.JUNKER, true), "")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "chase"))


func test_busted_costs_a_share_of_the_cash_the_car_and_heat() -> void:
	var sim := _sim(1000)
	sim.steal_car_witnessed(HustlerConfig.CarTier.JUNKER, false)
	var id: int = sim.state.stolen_cars[0].id
	var heat := sim.state.heat
	sim.events.clear()
	assert_eq(sim.bust(id), "")
	assert_eq(sim.state.dirty_cash, 1000 - 1000 * sim.config.busted_fine_percent / 100)
	assert_true(sim.state.stolen_cars.is_empty(), "they keep the car")
	assert_eq(sim.state.heat, heat + sim.config.heat_busted)
	assert_eq(sim.events[0], {ev = "busted", fine = 300, car_id = id})
	assert_eq(sim.bust(-1), "", "caught on foot")
	assert_eq(sim.events[-1].car_id, -1)
	sim.state.dirty_cash = 100000
	sim.bust(-1)
	assert_eq(sim.state.dirty_cash, 100000 - sim.config.busted_fine_max, "a fortune loses the capped fine only")


func test_the_chop_shop_pays_less_than_the_dealer_but_wants_no_new_vin() -> void:
	var sim := _sim()
	sim.state.lockpick_level = 3
	sim.steal_car(Tier.MID)
	var car: Dictionary = sim.state.stolen_cars[0]
	var cash := sim.state.dirty_cash
	assert_eq(sim.chop_car(car.id), "")
	assert_eq(sim.state.dirty_cash - cash, car.value * sim.config.chop_percent / 100)
	assert_lt(sim.config.chop_percent, sim.config.dealer_percent)
	assert_ne(sim.chop_car(car.id), "", "sold once")


func test_a_theft_downtown_brings_more_heat_than_at_the_docks() -> void:
	var heats := {}
	for district: String in ["downtown", "docks"]:
		var sim := _sim()
		sim.state.lockpick_level = 3
		sim.steal_car_witnessed(Tier.MID, false, district)
		heats[district] = sim.state.heat
	assert_gt(heats.downtown, heats.docks)


func test_a_race_won_pays_the_stake_twice_and_only_after_a_stake() -> void:
	var sim := _sim(1000)
	assert_ne(sim.race_won(), "", "no stake, no prize")
	assert_eq(sim.race_bet(), "")
	assert_eq(sim.state.dirty_cash, 1000 - sim.config.race_stake)
	assert_eq(sim.race_won(), "")
	assert_eq(sim.state.dirty_cash, 1000 + sim.config.race_stake)
	assert_eq(sim.state.earned.racing, sim.config.race_stake * 2)
	assert_ne(sim.race_won(), "", "one prize a stake")
	sim.state.dirty_cash = 0
	assert_ne(sim.race_bet(), "")


func test_a_house_is_burgled_by_night_once_a_night() -> void:
	var sim := _sim(0)
	sim.config.burglary_wake_percent = 0
	sim.state.minute = 3 * DAY + 13 * 60
	assert_ne(sim.burgle(4), "", "not by day")
	sim.state.minute = 3 * DAY + 23 * 60
	assert_eq(sim.burgle(4), "")
	assert_between(sim.state.dirty_cash, sim.config.burglary_min, sim.config.burglary_max)
	assert_eq(sim.state.earned.burglary, sim.state.dirty_cash)
	sim.state.minute = 4 * DAY + 2 * 60
	assert_ne(sim.burgle(4), "", "the same night, past midnight")
	assert_eq(sim.burgle(5), "", "next door is fair game")
	sim.state.minute = 4 * DAY + 23 * 60
	assert_eq(sim.burgle(4), "", "the next night")
	sim.config.burglary_wake_percent = 100
	var heat := sim.state.heat
	sim.state.minute = 5 * DAY + 23 * 60
	sim.burgle(6)
	assert_eq(sim.state.heat, heat + sim.config.burglary_heat)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "burglar_seen"))
