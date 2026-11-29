extends GutTest


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.has_motel_room = false
	sim.state.story = {dorn = {index = 0, progress = 0}}
	return sim


func test_the_buyer_takes_todays_kind_once_for_more_than_stripping() -> void:
	var sim := _sim()
	var want := sim.export_kind()
	assert_true(want in HustlerSim.EXPORT_KINDS)
	var id := sim._add_stolen_car(HustlerOps.CAR_TIERS[want])
	var other: StringName = HustlerSim.EXPORT_KINDS[(HustlerSim.EXPORT_KINDS.find(want) + 1) % HustlerSim.EXPORT_KINDS.size()]
	assert_ne(sim.export_car(id, other), "", "not what he ordered")
	var value: int = sim.stolen_car(id).value
	assert_eq(HustlerOps.apply(sim, {op = "export_car"}, {id = id, kind = want}), "")
	assert_eq(sim.state.earned.cars, value * sim.config.export_percent / 100)
	assert_eq(sim.export_kind(), &"", "one a day")
	var again := sim._add_stolen_car(HustlerOps.CAR_TIERS[want])
	assert_ne(sim.export_car(again, want), "")
	sim.advance(HustlerConfig.MINUTES_PER_DAY)
	assert_ne(sim.export_kind(), &"", "a new order tomorrow")


func test_strangers_cant_export_and_the_filled_day_survives_a_save() -> void:
	var sim := _sim()
	sim.state.story = {}
	var id := sim._add_stolen_car(HustlerConfig.CarTier.MID)
	assert_ne(sim.export_car(id, sim.export_kind()), "")
	sim.state.export_done_day = 3
	var loaded := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(loaded.export_done_day, 3)
