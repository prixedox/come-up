extends GutTest


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.has_motel_room = false
	return sim


func test_a_business_is_bought_with_clean_cash_only_once() -> void:
	var sim := _sim()
	sim.state.dirty_cash = 100000
	assert_ne(sim.buy_business("laundromat"), "", "dirty cash doesn't buy a business")
	sim.state.clean_cash = Businesses.LIST.laundromat.price
	assert_eq(HustlerOps.apply(sim, {op = "buy_business", business = "laundromat"}, {}), "")
	assert_eq(sim.state.clean_cash, 0)
	assert_eq(sim.state.businesses, ["laundromat"] as Array[String])
	sim.state.clean_cash = 100000
	assert_ne(sim.buy_business("laundromat"), "", "one of each")
	assert_ne(sim.buy_business("casino"), "", "nothing that isn't for sale")


func test_businesses_wash_more_and_take_clean_cash_every_night() -> void:
	var sim := _sim()
	sim.state.has_front = true
	sim.state.businesses.append("pizzeria")
	var washes := sim.config.front_capacity + Businesses.LIST.pizzeria.capacity
	assert_eq(sim.wash_capacity(), washes)
	sim.state.laundering = washes + 1000
	sim.advance(HustlerConfig.MINUTES_PER_DAY - sim.state.minute % HustlerConfig.MINUTES_PER_DAY)
	assert_eq(sim.state.laundering, 1000, "the rest waits for tomorrow")
	var fee := washes * sim.config.front_fee_percent / 100
	assert_eq(sim.state.clean_cash, washes - fee + Businesses.LIST.pizzeria.income)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "business_takings"))


func test_a_business_alone_can_launder_and_survives_a_save() -> void:
	var sim := _sim()
	sim.state.dirty_cash = 500
	assert_ne(sim.launder(100), "", "nowhere to wash")
	sim.state.businesses.append("taxi")
	assert_eq(sim.launder(100), "")
	var loaded := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(loaded.businesses, ["taxi"] as Array[String])
	var old := sim.state.to_dict()
	old.erase("businesses")
	old.version = 19
	assert_eq(HustlerState.from_dict(old).businesses, [] as Array[String], "older saves own none")
