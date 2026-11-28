extends GutTest


func _won() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = 1000
	sim.state.layer_won = true
	sim._new_candidates()
	sim.events.clear()
	return sim


func test_a_person_is_the_same_for_the_same_seed_and_never_useless_or_perfect() -> void:
	assert_eq(Crew.generate(1, 42, 100), Crew.generate(1, 42, 100))
	assert_ne(Crew.generate(1, 42, 100).name + str(Crew.generate(1, 42, 100).steal), Crew.generate(1, 43, 100).name + str(Crew.generate(1, 43, 100).steal))
	for seed in 50:
		var p := Crew.generate(1, seed, 100)
		for key in Crew.SKILLS + Crew.TRAITS:
			assert_between(p[key], Crew.LOW, Crew.HIGH, "%s of seed %d" % [key, seed])
		assert_eq(Crew.from_save(JSON.parse_string(JSON.stringify(p))), p, "survives a save")


func test_no_crew_before_the_hustler_layer_is_won() -> void:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = 1000
	assert_true(sim.state.candidates.is_empty())
	assert_ne(sim.hire(0), "")
	assert_true(sim.state.crew.is_empty())


func test_hiring_takes_a_candidate_for_the_fee_up_to_the_slots() -> void:
	var sim := _won()
	assert_eq(sim.state.candidates.size(), sim.config.crew_candidates)
	var picked: Dictionary = sim.state.candidates[1]
	assert_eq(HustlerOps.apply(sim, {op = "hire", index = 1}, {}), "")
	assert_eq(sim.state.dirty_cash, 1000 - sim.config.crew_signing_fee)
	assert_eq(sim.state.crew[0].name, picked.name)
	assert_eq(sim.state.crew[0].id, 1)
	assert_eq(sim.state.candidates.size(), sim.config.crew_candidates - 1)
	assert_ne(sim.hire(0), "", "one worker slot to start with")
	assert_ne(HustlerOps.apply(sim, {op = "hire", index = "1"}, {}), "", "a malformed request")
	assert_eq(HustlerOps.apply(sim, {op = "assign", crew = 1, task = "strip"}, {}), "")
	assert_eq(sim.state.crew[0].task, "strip")
	assert_ne(HustlerOps.apply(sim, {op = "assign", crew = 1, task = "dance"}, {}), "")
	assert_ne(HustlerOps.apply(sim, {op = "assign", crew = 7, task = "steal"}, {}), "")


func test_the_fixer_has_new_people_every_week() -> void:
	var sim := _won()
	var first := sim.state.candidates.map(func(p: Dictionary) -> String: return p.name + str(p.seed))
	sim.advance(HustlerConfig.DAYS_PER_WEEK * HustlerConfig.MINUTES_PER_DAY)
	assert_ne(sim.state.candidates.map(func(p: Dictionary) -> String: return p.name + str(p.seed)), first)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "candidates"))


func test_crew_survives_a_save_and_a_version_8_save_has_none() -> void:
	var sim := _won()
	sim.hire(0)
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_not_null(copy)
	assert_eq(copy.to_dict(), sim.state.to_dict())
	var old := HustlerState.new().to_dict()
	old.version = 8
	old.erase("crew")
	old.erase("candidates")
	old.erase("next_crew_id")
	var loaded := HustlerState.from_dict(JSON.parse_string(JSON.stringify(old)))
	assert_not_null(loaded)
	assert_true(loaded.crew.is_empty())
	var broken := sim.state.to_dict()
	broken.crew[0].loyalty = 3.0
	assert_null(HustlerState.from_dict(broken), "a trait out of range")
	assert_push_error("malformed crew member")


func _worker(sim: HustlerSim, task: String, skill := 0.9) -> Dictionary:
	sim.hire(0)
	var person: Dictionary = sim.state.crew[0]
	for key in Crew.SKILLS:
		person[key] = skill
	person.task = task
	return person


func test_a_worker_steals_at_most_sixty_percent_of_the_players_pace() -> void:
	var sim := _won()
	_worker(sim, "steal")
	var hours := 8
	sim.advance(HustlerConfig.real_minutes(60) * hours)
	var player_cars := hours * 60.0 / (sim.config.player_steal_minutes / HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE)
	assert_eq(sim.state.stolen_cars.size(), floori(player_cars * sim.config.worker_pace * 0.9))
	assert_eq(sim.state.thefts, 0, "a worker's thefts are no lockpick practice for the player")
	assert_gt(sim.state.heat, 0, "their thefts bring heat all the same")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "crew_stole"))


func test_a_worker_strips_in_the_garage_slower_than_the_player() -> void:
	var sim := _won()
	sim.state.has_garage = true
	sim.state.dirty_cash = 100000
	_worker(sim, "strip")
	sim._add_stolen_car(HustlerConfig.CarTier.JUNKER)
	var part := sim._part_minutes(HustlerSim.Place.GARAGE)
	sim.advance(part)
	assert_eq(sim.state.stolen_cars[0].parts_off, 0, "the player would have the first part off by now")
	sim.advance(ceili(part / (sim.config.worker_pace * 0.9)) - part)
	assert_eq(sim.state.stolen_cars[0].parts_off, 1)
	assert_gt(sim.state.parts_value, 0)


func test_a_worker_keeps_the_printer_going_at_lower_quality() -> void:
	var sim := _won()
	sim.state.has_printer = true
	_worker(sim, "print", 0.5)
	sim.advance(1)
	assert_almost_eq(sim.state.batch.quality, sim.config.worker_print_quality + sim.config.worker_print_quality_span * 0.5, 0.001)


func test_wages_are_paid_at_midnight_and_an_unpaid_worker_trusts_less() -> void:
	var sim := _won()
	var person := _worker(sim, "")
	var loyalty: float = person.loyalty
	sim.state.dirty_cash = person.wage
	sim.state.has_motel_room = false
	sim.advance(HustlerConfig.MINUTES_PER_DAY - sim.state.minute % HustlerConfig.MINUTES_PER_DAY)
	assert_eq(sim.state.dirty_cash, 0, "paid")
	assert_eq(person.loyalty, loyalty)
	sim.advance(HustlerConfig.MINUTES_PER_DAY)
	assert_almost_eq(person.loyalty, loyalty - sim.config.unpaid_loyalty, 0.001)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "wage_unpaid"))


func test_the_car_wash_washes_dirty_cash_into_clean_at_midnight_up_to_its_capacity() -> void:
	var sim := _won()
	sim.state.dirty_cash = 10000
	sim.state.has_motel_room = false
	assert_ne(sim.launder(1000), "", "no front yet")
	assert_eq(HustlerOps.apply(sim, {op = "buy_front"}, {}), "")
	assert_eq(sim.state.dirty_cash, 10000 - sim.config.front_price)
	assert_eq(HustlerOps.apply(sim, {op = "launder", amount = 2000}, {}), "")
	assert_ne(sim.launder(100000), "", "only what's in hand")
	sim.advance(HustlerConfig.MINUTES_PER_DAY - sim.state.minute % HustlerConfig.MINUTES_PER_DAY)
	var washed := sim.config.front_capacity
	assert_eq(sim.state.clean_cash, washed - washed * sim.config.front_fee_percent / 100)
	assert_eq(sim.state.laundering, 2000 - washed, "the rest waits for the next night")
	sim.advance(HustlerConfig.MINUTES_PER_DAY)
	assert_eq(sim.state.laundering, 0)


func test_clean_money_buys_room_for_another_worker() -> void:
	var sim := _won()
	assert_ne(sim.buy_crew_slot(), "", "no clean money")
	sim.state.clean_cash = sim.config.crew_slot_price
	assert_eq(HustlerOps.apply(sim, {op = "buy_crew_slot"}, {}), "")
	assert_eq(sim.state.crew_slots, 2)
	assert_eq(sim.hire(0), "")
	assert_eq(sim.hire(0), "", "two workers now")
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.crew_slots, 2, "kept in the save")
