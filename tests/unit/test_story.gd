extends GutTest


## Heists no story mission unlocks (plans/18-full-game-pass.md, pharmacy-heist: a director tip instead).
const OPEN_HEISTS := ["pharmacy"]


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = 10000
	sim.state.has_motel_room = false
	return sim


func test_every_story_mission_asks_for_a_request_that_exists_and_every_heist_is_unlocked_by_one() -> void:
	for id: String in Story.CONTACTS:
		for m: Dictionary in Story.CONTACTS[id].missions:
			assert_has(HustlerOps.OPS, m.op, "%s: %s" % [id, m.title])
	for heist: String in Heists.LIST:
		if heist in OPEN_HEISTS:
			assert_true(Story.heist_mission(heist).is_empty(), "%s is in no chain" % heist)
			assert_eq(_sim()._story_blocker(heist), "", "%s is open from the start" % heist)
			continue
		assert_false(Story.heist_mission(heist).is_empty(), "%s is in someone's chain" % heist)


func test_a_contact_calls_once_met_and_their_missions_pay_in_order() -> void:
	var sim := _sim()
	assert_true(sim.story_mission("kovac").is_empty(), "no gun, no Kovac")
	assert_ne(sim.heist_blocker("store"), "")
	sim.state.weapons.append("pistol")
	assert_eq(sim.story_mission("kovac").title, "Show me")
	assert_eq(sim.heist_blocker("store"), "")
	assert_string_contains(sim.heist_blocker("jewels"), "Kovac")
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "heist_finish", heist = "store", clean = 1.0}, {}), "")
	assert_eq(sim.story_mission("kovac").title, "Shine")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "story_done" and e.contact == "kovac"))
	assert_gte(sim.state.dirty_cash - cash, Heists.LIST.store.take_min + Story.CONTACTS.kovac.missions[0].pay)
	assert_false(sim.heist_blocker("jewels").contains("Kovac"), "the jeweller is open now")


func test_a_counted_mission_counts_units_and_only_the_right_district() -> void:
	var sim := _sim()
	sim.state.has_flat = true
	sim.state.story = {ruth = {index = 5, progress = 0}}
	assert_eq(sim.story_mission("ruth").title, "Uptown")
	sim.state.stock = {chalk = {units = 30, quality = 0.5}}
	sim.config.undercover_percent = 0
	HustlerOps.apply(sim, {op = "sell_drug", product = "chalk", units = 5, district = "old_town"}, {})
	assert_eq(sim.state.story.ruth.progress, 0, "not downtown")
	for i in 4:
		HustlerOps.apply(sim, {op = "sell_drug", product = "chalk", units = 5, district = "downtown"}, {})
	assert_eq(sim.state.story.ruth.index, 6, "twenty units downtown")
	assert_eq(sim.story_mission("ruth").title, "Halo", "then her last: the top shelf")


func test_story_survives_a_save_and_an_old_save_starts_it_fresh() -> void:
	var sim := _sim()
	sim.state.story = {kovac = {index = 2, progress = 1}}
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.story, {kovac = {index = 2, progress = 1}})
	var old := sim.state.to_dict()
	old.version = 14
	old.erase("story")
	assert_eq(HustlerState.from_dict(old).story, {})
	var bad := sim.state.to_dict()
	bad.story = {nobody = {index = 0, progress = 0}}
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("malformed story")


func test_the_bank_ends_the_story() -> void:
	var sim := _sim()
	sim.state.weapons.append("pistol")
	var last: int = Story.CONTACTS.kovac.missions.size() - 1
	sim.state.story = {kovac = {index = last, progress = 0}}
	for prep: String in Heists.LIST.bank.preps:
		sim.prep_done("bank", prep)
	assert_eq(HustlerOps.apply(sim, {op = "heist_finish", heist = "bank", clean = 1.0}, {}), "")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "story_end"))


func test_dorn_calls_after_the_warehouse_job_and_his_crates_pay_on_time() -> void:
	var sim := _sim()
	assert_ne(sim.contraband_pickup(), "", "a stranger at the docks gets nothing")
	sim.state.story = {kovac = {index = Story.KOVAC_SHIPMENT + 1, progress = 0}}
	assert_eq(sim.story_mission("dorn").title, "First crate")
	assert_eq(HustlerOps.apply(sim, {op = "contraband_pickup"}, {}), "")
	var crate: Dictionary = sim.state.contraband
	assert_between(crate.value, sim.config.contraband_min, sim.config.contraband_max)
	assert_between(crate.to, 0, sim.config.contraband_drops - 1)
	assert_ne(sim.contraband_pickup(), "", "one crate at a time")
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "contraband_drop"}, {}), "")
	assert_eq(sim.state.dirty_cash - cash, crate.value + Story.CONTACTS.dorn.missions[0].pay)
	assert_eq(sim.state.earned.get("smuggling", 0), crate.value)
	assert_eq(sim.story_mission("dorn").title, "Regular")
	assert_ne(sim.contraband_drop(), "", "nothing left to drop")


func test_a_truckload_pays_more_heats_more_and_survives_a_save() -> void:
	var sim := _sim()
	sim.state.story = {dorn = {index = 0, progress = 0}}
	assert_eq(HustlerOps.apply(sim, {op = "contraband_pickup", truck = true}, {}), "")
	var load: Dictionary = sim.state.contraband
	assert_true(load.truck)
	assert_between(load.value, sim.config.truck_min, sim.config.truck_max)
	assert_eq(load.due, sim.state.minute + sim.config.truck_minutes)
	assert_eq(HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict()))).contraband, load)
	var heat := sim.state.heat
	sim.contraband_drop()
	assert_eq(sim.state.earned.get("smuggling", 0), load.value)
	assert_eq(sim.state.heat - heat, sim.config.truck_heat)


func test_a_late_crate_is_lost_and_a_hot_one_can_be_seized() -> void:
	var sim := _sim()
	sim.state.story = {dorn = {index = 0, progress = 0}}
	sim.contraband_pickup()
	sim.advance(sim.config.contraband_minutes + 1)
	assert_eq(sim.state.contraband, {})
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "contraband_late"))
	sim.contraband_pickup()
	sim.state.heat = sim.config.contraband_stop_heat
	sim.config.contraband_stop_percent = 100
	var cash := sim.state.dirty_cash
	assert_eq(sim.contraband_drop(), "")
	assert_eq(sim.state.dirty_cash, cash, "seized, unpaid")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "contraband_seized"))


func test_a_crate_on_the_way_survives_a_save_and_an_old_save_has_none() -> void:
	var sim := _sim()
	sim.state.contraband = {to = 1, due = 900, value = 700}
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.contraband, {to = 1, due = 900, value = 700})
	var old := sim.state.to_dict()
	old.version = 16
	old.erase("contraband")
	assert_eq(HustlerState.from_dict(old).contraband, {})
	var bad := sim.state.to_dict()
	bad.contraband = {to = "far"}
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("contraband")
