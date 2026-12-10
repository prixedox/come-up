extends GutTest


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.has_motel_room = false
	sim.state.dirty_cash = 10000
	sim.state.stock = {chalk = {units = 20, quality = 0.6}}
	return sim


func test_soda_stretches_a_lot_and_weakens_it() -> void:
	var sim := _sim()
	assert_eq(HustlerOps.apply(sim, {op = "mix_drug", product = "chalk", mix = "soda"}, {}), "")
	assert_eq(sim.state.dirty_cash, 10000 - Drugs.mix_cost("chalk", "soda", 20))
	assert_eq(sim.state.stock.chalk.units, 30)
	assert_almost_eq(sim.state.stock.chalk.quality, 0.4, 0.001)
	assert_ne(sim.mix_drug("chalk", "soda"), "", "each mix once a lot")
	assert_eq(sim.mix_drug("chalk", "rush"), "", "stacked on the soda")
	assert_eq(sim.mix_drug("chalk", "syrup"), "")
	assert_ne(sim.mix_drug("chalk", "cocoa"), "", "at most Drugs.MAX_MIXES a lot")


func test_rush_sells_dearer_and_syrup_draws_less_heat() -> void:
	var plain := _sim()
	var rushed := _sim()
	rushed.mix_drug("chalk", "rush")
	plain.sell_drug("chalk", 1, "old_town")
	rushed.sell_drug("chalk", 1, "old_town")
	assert_gt(rushed.state.earned.drugs, plain.state.earned.drugs)
	var calm := _sim()
	calm.config.drug_heat_percent = 100
	calm.state.stock.chalk.units = 100
	assert_eq(calm.mix_drug("chalk", "syrup"), "")
	var loud := _sim()
	loud.config.drug_heat_percent = 100
	loud.state.stock.chalk.units = 100
	calm.sell_drug("chalk", 20, "downtown")
	loud.sell_drug("chalk", 20, "downtown")
	assert_lt(calm.state.heat, loud.state.heat)


func test_a_fresh_batch_makes_the_lot_plain_and_a_mix_survives_a_save() -> void:
	var sim := _sim()
	sim.mix_drug("chalk", "rush")
	var loaded := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(Drugs.mixes_of(loaded.stock.chalk), ["rush"])
	sim._add_stock("chalk", 5, 0.6)
	assert_true(Drugs.mixes_of(sim.state.stock.chalk).is_empty())
	assert_ne(sim.mix_drug("moss", "soda"), "", "nothing to mix")
	assert_ne(sim.mix_drug("chalk", "glitter"), "", "not sold here")
