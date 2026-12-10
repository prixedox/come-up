extends GutTest


func _sim(cash := 10000) -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = cash
	sim.state.has_motel_room = false
	return sim


func test_plants_in_the_flat_grow_into_moss_and_dry_ones_yield_less() -> void:
	var sim := _sim()
	assert_ne(sim.plant(), "", "no flat")
	assert_eq(HustlerOps.apply(sim, {op = "rent_flat"}, {}), "")
	for i in sim.config.grow_slots:
		assert_eq(HustlerOps.apply(sim, {op = "plant"}, {}), "")
	assert_ne(sim.plant(), "", "the flat is full")
	assert_ne(sim.harvest(), "", "not grown yet")
	# Watered on time all the way.
	var t := 0
	while t < sim.config.grow_minutes:
		sim.advance(sim.config.water_minutes)
		t += sim.config.water_minutes
		sim.water()
	assert_eq(HustlerOps.apply(sim, {op = "harvest"}, {}), "")
	assert_eq(sim.state.stock.moss.units, sim.config.grow_slots * Drugs.PRODUCTS.moss.units)
	assert_almost_eq(sim.state.stock.moss.quality, 1.0, 0.001)
	# Left dry: worse, and fewer units.
	sim.plant()
	sim.advance(sim.config.grow_minutes)
	sim.harvest()
	assert_lt(sim.state.stock.moss.quality, 1.0)
	assert_lt(sim.state.stock.moss.units, (sim.config.grow_slots + 1) * Drugs.PRODUCTS.moss.units)


func test_cooking_takes_ingredients_and_time_and_neon_needs_practice() -> void:
	var sim := _sim()
	sim.rent_flat()
	assert_ne(sim.start_cook("neon", 1.0), "", "Neon takes practice")
	assert_eq(HustlerOps.apply(sim, {op = "cook", product = "chalk", quality = 1.0}, {}), "")
	assert_ne(sim.start_cook("chalk", 1.0), "", "the bench is busy")
	assert_ne(HustlerOps.apply(sim, {op = "cook", product = "chalk", quality = 3}, {}), "")
	sim.advance(Drugs.PRODUCTS.chalk.cook_minutes)
	assert_eq(sim.state.stock.chalk.units, Drugs.PRODUCTS.chalk.units)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "cooked"))
	for i in Drugs.PRODUCTS.neon.unlock_cooks - 1:
		sim.start_cook("chalk", 0.0)
		sim.advance(Drugs.PRODUCTS.chalk.cook_minutes)
	assert_eq(sim.start_cook("neon", 0.5), "")


func test_street_sales_pay_by_quality_bring_heat_and_a_cop_may_be_buying() -> void:
	var sim := _sim(1000)
	sim._add_stock("chalk", 10, 1.0)
	assert_eq(HustlerOps.apply(sim, {op = "sell_drug", product = "chalk", units = 2}, {}), "")
	assert_eq(sim.state.dirty_cash, 1000 + 2 * Drugs.unit_price("chalk", 1.0))
	assert_eq(sim.state.heat, 2 * Drugs.PRODUCTS.chalk.heat)
	assert_eq(sim.state.earned.drugs, 2 * Drugs.unit_price("chalk", 1.0))
	assert_ne(sim.sell_drug("chalk", 99), "", "only what's in hand")
	assert_ne(sim.sell_drug("moss", 1), "")
	sim.state.heat = sim.config.undercover_heat
	sim.config.undercover_percent = 100
	var cash := sim.state.dirty_cash
	assert_eq(sim.sell_drug("chalk", 1), "")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "undercover"))
	assert_lt(sim.state.dirty_cash, cash, "fined")
	assert_eq(sim.state.stock.chalk.units, 7, "and the deal's units are gone")


func test_the_racket_survives_a_save_and_unpaid_rent_loses_the_flat() -> void:
	var sim := _sim()
	sim.rent_flat()
	sim.plant()
	sim.start_cook("chalk", 0.7)
	sim._add_stock("moss", 3, 0.5)
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_not_null(copy)
	assert_eq(copy.to_dict(), sim.state.to_dict())
	var bad := sim.state.to_dict()
	bad.stock = {crack = {units = 1, quality = 1.0}}
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("malformed stock")
	sim.state.dirty_cash = 0
	sim.advance(HustlerConfig.MINUTES_PER_DAY - sim.state.minute % HustlerConfig.MINUTES_PER_DAY)
	assert_false(sim.state.has_flat)
	assert_true(sim.state.plants.is_empty())


func test_a_corner_dealer_sells_product_slower_than_the_player_and_keeps_a_cut() -> void:
	var sim := _sim()
	sim.config.robbed_percent = 0
	sim.state.layer_won = true
	sim._new_candidates()
	sim.hire(0)
	var dealer: Dictionary = sim.state.crew[0]
	dealer.deal = 1.0
	dealer.task = "deal"
	sim._add_stock("chalk", 5, 1.0)
	var cash := sim.state.dirty_cash
	sim.advance(ceili(sim.config.deal_minutes / sim.pace(1.0)) * 5 + 5)
	assert_false(sim.state.stock.has("chalk"), "all five sold")
	# Each unit sold on the corner saturates the street a little more (Recipes.sale_mult).
	var take := 0
	for i in 5:
		var price := roundi(Drugs.unit_price("chalk", 1.0) * (1.0 - Recipes.PER_UNIT * i))
		take += price - price * sim.config.dealer_cut_percent / 100
	assert_eq(sim.state.dirty_cash - cash, take)


func test_a_corner_dealer_can_be_robbed() -> void:
	var sim := _sim()
	sim.config.robbed_percent = 100
	sim.state.layer_won = true
	sim._new_candidates()
	sim.hire(0)
	sim.state.crew[0].task = "deal"
	sim._add_stock("moss", 10, 0.5)
	sim.advance(ceili(sim.config.deal_minutes / sim.pace(0.2)) + 1)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "dealer_robbed"))
	assert_eq(sim.state.stock.moss.units, 10 - sim.config.robbed_units)


func test_a_version_12_crew_learns_to_deal_at_average() -> void:
	var sim := _sim()
	sim.state.layer_won = true
	sim._new_candidates()
	sim.hire(0)
	var d := sim.state.to_dict()
	d.version = 12
	for person: Dictionary in d.crew + d.candidates:
		person.erase("deal")
	var s := HustlerState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(s)
	assert_eq(s.crew[0].deal, 0.5)


func test_downtown_pays_more_and_is_watched_more_than_the_docks() -> void:
	var takes := {}
	var heats := {}
	for district: String in Districts.LIST:
		var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
		sim.config.undercover_percent = 0
		# Moss: the docks have no taste of their own for it, so their low prices show (chalk they want).
		sim.state.stock = {moss = {units = 10, quality = 0.8}}
		var cash := sim.state.dirty_cash
		assert_eq(HustlerOps.apply(sim, {op = "sell_drug", product = "moss", units = 10, district = district}, {}), "")
		takes[district] = sim.state.dirty_cash - cash
		heats[district] = sim.state.heat
	assert_gt(takes.downtown, takes.old_town)
	assert_gt(takes.old_town, takes.docks)
	assert_gt(heats.downtown, heats.docks)
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.stock = {chalk = {units = 1, quality = 0.8}}
	assert_ne(HustlerOps.apply(sim, {op = "sell_drug", product = "chalk", units = 1, district = "moon"}, {}), "")


func test_a_corner_dealer_works_the_district_they_were_put_in() -> void:
	var takes := {}
	for district: String in ["old_town", "downtown"]:
		var sim := _sim()
		sim.config.robbed_percent = 0
		sim.state.layer_won = true
		sim._new_candidates()
		sim.hire(0)
		assert_eq(HustlerOps.apply(sim, {op = "assign", crew = sim.state.crew[0].id, task = "deal", district = district}, {}), "")
		assert_eq(sim.state.crew[0].corner, district)
		sim.state.crew[0].deal = 1.0
		sim._add_stock("chalk", 5, 1.0)
		var cash := sim.state.dirty_cash
		var control: int = sim.state.territory[district].crew
		sim.advance(ceili(sim.config.deal_minutes / sim.pace(1.0)) * 5 + 5)
		takes[district] = sim.state.dirty_cash - cash
		assert_gt(sim.state.territory[district].crew, control, "a corner wins the street over")
	assert_gt(takes.downtown, takes.old_town)
	var sim := _sim()
	sim.state.layer_won = true
	sim._new_candidates()
	sim.hire(0)
	assert_ne(HustlerOps.apply(sim, {op = "assign", crew = sim.state.crew[0].id, task = "deal", district = "moon"}, {}), "")


func test_a_version_18_crew_deals_in_old_town() -> void:
	var sim := _sim()
	sim.state.layer_won = true
	sim._new_candidates()
	sim.hire(0)
	var d := sim.state.to_dict()
	d.version = 18
	for person: Dictionary in d.crew + d.candidates:
		person.erase("corner")
	var s := HustlerState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(s)
	assert_eq(s.crew[0].corner, "old_town")


func test_each_district_wants_its_own_product() -> void:
	assert_gt(Districts.price_mult("downtown", "neon") / Districts.LIST.downtown.price, 1.0, "the clubs want neon")
	assert_gt(Districts.price_mult("docks", "chalk"), Districts.price_mult("old_town", "chalk"), "the docks pay for chalk")
	assert_gt(Districts.price_mult("suburbs", "moss"), Districts.price_mult("downtown", "moss"))
	for district: String in Districts.LIST:
		for product: String in Districts.LIST[district].demand:
			assert_has(Drugs.PRODUCTS, product, "%s wants a product that exists" % district)
	var takes := {}
	for district: String in ["old_town", "docks"]:
		var sim := _sim()
		sim.config.undercover_percent = 0
		sim._add_stock("chalk", 10, 1.0)
		var cash := sim.state.dirty_cash
		sim.sell_drug("chalk", 10, district)
		takes[district] = sim.state.dirty_cash - cash
	assert_eq(takes.docks, roundi(Drugs.unit_price("chalk", 1.0) * 10 * Districts.price_mult("docks", "chalk")))


func test_halo_needs_eight_cooks_and_pays_most() -> void:
	var sim := _sim(100000)
	sim.state.rep = Rep.RANKS.keys()[Rep.unlock_rank("halo")]
	sim.rent_flat()
	assert_ne(sim.start_cook("halo", 1.0), "", "halo takes practice")
	for i in Drugs.PRODUCTS.halo.unlock_cooks:
		assert_eq(sim.start_cook("chalk", 0.5), "")
		sim.advance(Drugs.PRODUCTS.chalk.cook_minutes)
	assert_eq(sim.start_cook("halo", 1.0), "")
	sim.advance(Drugs.PRODUCTS.halo.cook_minutes)
	assert_eq(sim.state.stock.halo.units, Drugs.PRODUCTS.halo.units)
	for product: String in Drugs.PRODUCTS:
		assert_lte(Drugs.PRODUCTS[product].price, Drugs.PRODUCTS.halo.price, product)
