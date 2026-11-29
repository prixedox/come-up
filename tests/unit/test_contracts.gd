extends GutTest


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.has_motel_room = false
	sim.state.layer_won = true
	sim.state.weapons.append("pistol")
	return sim


func test_a_contract_needs_the_shark_paid_and_a_gun() -> void:
	var sim := _sim()
	sim.state.weapons.clear()
	assert_ne(sim.contract_take(), "")
	sim.state.weapons.append("bat")
	assert_ne(sim.contract_take(), "", "a bat isn't a gun")
	sim.state.weapons.append("pistol")
	sim.state.layer_won = false
	assert_ne(sim.contract_take(), "")


func test_a_contract_pays_once_for_heat_and_one_runs_at_a_time() -> void:
	var sim := _sim()
	assert_eq(HustlerOps.apply(sim, {op = "contract_take"}, {}), "")
	var hit: Dictionary = sim.state.contract
	assert_true(hit.district in Districts.LIST)
	assert_between(hit.pay, sim.config.contract_min, sim.config.contract_max)
	assert_ne(sim.contract_take(), "", "one at a time")
	var heat := sim.state.heat
	assert_eq(HustlerOps.apply(sim, {op = "contract_done"}, {}), "")
	assert_eq(sim.state.earned.contracts, hit.pay)
	assert_eq(sim.state.heat - heat, sim.config.contract_heat)
	assert_ne(sim.contract_done(), "", "paid once")


func test_a_late_contract_is_lost_and_one_on_the_clock_survives_a_save() -> void:
	var sim := _sim()
	sim.contract_take()
	var loaded := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(loaded.contract, sim.state.contract)
	sim.advance(sim.config.contract_minutes + 1)
	assert_eq(sim.state.contract, {})
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "contract_late"))
