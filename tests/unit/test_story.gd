extends GutTest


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
	assert_true(sim.story_mission("ruth").is_empty(), "the end of her chain")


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
