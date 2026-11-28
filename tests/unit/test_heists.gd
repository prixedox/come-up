extends GutTest


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = 1000
	sim.state.has_motel_room = false
	return sim


func test_every_heist_names_preps_that_exist() -> void:
	for id: String in Heists.LIST:
		for prep: String in Heists.LIST[id].preps:
			assert_true(Heists.PREPS.has(prep), "%s needs %s" % [id, prep])


func test_a_heist_needs_a_gun_its_preps_in_order_and_little_heat() -> void:
	var sim := _sim()
	assert_string_contains(sim.heist_blocker("van"), "gun")
	sim.state.weapons.append("bat")
	assert_string_contains(sim.heist_blocker("van"), "gun", "a bat won't stop an armoured van")
	sim.state.weapons.append("pistol")
	assert_string_contains(sim.heist_blocker("van"), "Learn the van's route")
	assert_ne(sim.prep_done("van", "getaway_car"), "", "the route first")
	assert_eq(HustlerOps.apply(sim, {op = "heist_prep", heist = "van", prep = "van_route"}, {}), "")
	assert_eq(sim.next_prep("van"), "getaway_car")
	assert_eq(sim.prep_done("van", "getaway_car"), "")
	assert_eq(sim.heist_blocker("van"), "")
	sim.state.heat = 90
	assert_string_contains(sim.heist_blocker("van"), "heat")


func test_the_finale_pays_by_how_clean_it_went_and_shuts_the_target_for_a_while() -> void:
	var sim := _sim()
	sim.state.weapons.append("pistol")
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "heist_finish", heist = "store", clean = 1.0}, {}), "")
	var take: int = sim.events.filter(func(e: Dictionary) -> bool: return e.ev == "heist_done")[0].take
	assert_between(take, Heists.LIST.store.take_min, Heists.LIST.store.take_max)
	assert_eq(sim.state.dirty_cash, cash + take)
	assert_eq(sim.state.earned.heists, take)
	assert_eq(sim.state.heat, Heists.LIST.store.heat)
	assert_string_contains(sim.heist_blocker("store"), "Too soon")
	sim.advance(HustlerConfig.MINUTES_PER_DAY * Heists.LIST.store.cooldown_days)
	assert_eq(sim.heist_blocker("store"), "")
	assert_eq(sim.finish_heist("store", 0.0), "")
	assert_eq(sim.events[-2].take if sim.events[-1].ev != "heist_done" else sim.events[-1].take, 0, "botched: nothing got away")


func test_heists_survive_a_save() -> void:
	var sim := _sim()
	sim.prep_done("van", "van_route")
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_not_null(copy)
	assert_eq(copy.heists, {van = {preps = ["van_route"], ready_day = 0}})
	var bad := sim.state.to_dict()
	bad.heists = {casino = {preps = [], ready_day = 0}}
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("malformed heist")


func test_a_bought_prep_costs_its_price() -> void:
	var sim := _sim()
	var price: int = Heists.PREPS.inside_info.price
	sim.state.dirty_cash = price - 1
	assert_ne(sim.prep_done("shipment", "inside_info"), "", "too poor")
	assert_eq(sim.next_prep("shipment"), "inside_info")
	sim.state.dirty_cash = price
	assert_eq(sim.prep_done("shipment", "inside_info"), "")
	assert_eq(sim.state.dirty_cash, 0)
	assert_eq(sim.heist_blocker("shipment"), "", "no gun needed for a truck")
