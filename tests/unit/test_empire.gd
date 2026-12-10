extends GutTest


func _sim() -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = 10000
	sim.state.has_motel_room = false
	sim.state.layer_won = true
	return sim


func _night(sim: HustlerSim) -> void:
	sim.events.clear()
	Empire.new_day(sim)


func test_the_rivals_hold_their_home_districts_at_the_start() -> void:
	var sim := _sim()
	assert_false(Empire.holds(sim, "docks"))
	assert_eq(sim.state.territory.docks.rival, Empire.DISTRICTS.docks.start)
	for d: String in Empire.DISTRICTS:
		assert_true(d in Districts.LIST, "%s is a part of town" % d)


func test_deals_and_a_shakedown_win_a_district_which_then_pays_protection() -> void:
	var sim := _sim()
	sim.state.stock = {chalk = {units = 200, quality = 0.6}}
	sim.config.undercover_percent = 0
	for i in 12:
		# Heat has its own tests: kept down here so no raid takes the stock.
		sim.state.heat = 0
		HustlerOps.apply(sim, {op = "sell_drug", product = "chalk", units = 10, district = "old_town"}, {})
	assert_true(Empire.holds(sim, "old_town"), "120 units sold there")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "district_taken"))
	var t: Dictionary = sim.state.territory.old_town
	assert_lte(t.crew + t.rival, 100)
	var cash := sim.state.dirty_cash
	var heat := sim.state.heat
	_night(sim)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "protection" and e.district == "old_town"))
	var rival_dock: int = sim.state.territory.docks.rival
	assert_eq(HustlerOps.apply(sim, {op = "shakedown", rival = "varga"}, {}), "")
	assert_lt(sim.state.territory.docks.rival, rival_dock)
	assert_gt(sim.state.rivals.varga.anger, 0)


func test_an_unled_district_slips_and_a_lieutenant_keeps_it() -> void:
	var sim := _sim()
	sim.state.territory.old_town = {crew = 70, rival = 10, lieutenant = -1}
	_night(sim)
	assert_eq(sim.state.territory.old_town.crew, 70 - Empire.DECAY)
	var person := Crew.generate(1, 5, 100)
	person.loyalty = 1.0
	person.greed = 0.0
	person.days = 20
	sim.state.crew.append(person)
	assert_eq(HustlerOps.apply(sim, {op = "appoint", crew = 1, district = "old_town"}, {}), "")
	var before: int = sim.state.territory.old_town.crew
	_night(sim)
	assert_eq(sim.state.territory.old_town.crew, before, "led ground holds")
	assert_ne(HustlerOps.apply(sim, {op = "appoint", crew = 1, district = "docks"}, {}), "", "the docks aren't ours")


func test_a_greedy_disloyal_lieutenant_sells_out_sooner_or_later() -> void:
	var sim := _sim()
	sim.state.territory.old_town = {crew = 80, rival = 10, lieutenant = 1}
	var person := Crew.generate(1, 5, 100)
	person.loyalty = 0.0
	person.greed = 1.0
	sim.state.crew.append(person)
	var nights := 0
	while sim.state.territory.old_town.lieutenant == 1 and nights < 200:
		_night(sim)
		nights += 1
	assert_eq(sim.state.territory.old_town.lieutenant, -1, "sold out within %d nights" % nights)
	assert_true(sim.crew_member(1).is_empty(), "and left")


func test_an_angry_rival_hits_back_and_a_truce_stops_it() -> void:
	var sim := _sim()
	sim.state.stock = {chalk = {units = 30, quality = 0.6}}
	sim.state.rivals.varga.anger = 100
	_night(sim)
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "rival_hit" and e.rival == "varga"))
	assert_eq(HustlerOps.apply(sim, {op = "truce", rival = "varga"}, {}), "")
	sim.state.rivals.varga.anger = 100
	_night(sim)
	assert_false(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "rival_hit" and e.rival == "varga"))


func test_officials_are_bought_with_clean_money_by_the_week() -> void:
	var sim := _sim()
	assert_ne(HustlerOps.apply(sim, {op = "bribe_official", official = "judge"}, {}), "", "no clean money")
	sim.state.clean_cash = 5000
	assert_eq(HustlerOps.apply(sim, {op = "bribe_official", official = "judge"}, {}), "")
	assert_true(Empire.bought(sim, "judge"))
	var person := Crew.generate(1, 5, 100)
	person.jailed_until = 999
	sim.state.crew.append(person)
	sim.state.dirty_cash = 0
	assert_eq(sim.bail(1), "", "the judge makes bail free")
	sim.state.minute += HustlerConfig.MINUTES_PER_DAY * 8
	assert_false(Empire.bought(sim, "judge"), "a week, then pay again")


func test_the_boss_layer_survives_a_save_and_old_saves_start_it_fresh() -> void:
	var sim := _sim()
	sim.state.territory.old_town = {crew = 61, rival = 9, lieutenant = 3}
	sim.state.officials = {captain = 12}
	sim.state.market = {neon = {mult = 1.5, until = 4}}
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.territory.old_town, {crew = 61, rival = 9, lieutenant = 3})
	assert_eq(copy.officials, {captain = 12})
	assert_eq(copy.market.neon.until, 4)
	var old := sim.state.to_dict()
	old.version = 15
	for key in ["territory", "rivals", "officials", "market"]:
		old.erase(key)
	assert_eq(HustlerState.from_dict(old).territory, Empire.fresh_territory())
	var bad := sim.state.to_dict()
	bad.territory.old_town.crew = 95
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("malformed district")


## Nights with Varga furious until the hit he picks (RivalMoves.pick_hit) is a raid.
func _raid_night(sim: HustlerSim) -> void:
	for i in 20:
		sim.state.rivals.varga.anger = 100
		_night(sim)
		if not sim.state.raid.is_empty():
			return


func test_an_angry_rival_raids_the_flat_and_is_beaten_there_or_takes_its_loot_when_due() -> void:
	var sim := _sim()
	sim.state.has_flat = true
	sim.state.rivals.varga.anger = 100
	sim.state.rivals.kings.truce_until = 99
	_raid_night(sim)
	assert_eq(sim.state.raid.get("target"), "flat")
	assert_true(sim.events.any(func(e: Dictionary) -> bool: return e.ev == "raid_coming"))
	var cash := sim.state.dirty_cash
	assert_eq(HustlerOps.apply(sim, {op = "raid_beaten"}, {}), "")
	assert_gt(sim.state.dirty_cash, cash, "their pockets")
	assert_eq(sim.state.raid, {})
	assert_ne(HustlerOps.apply(sim, {op = "raid_beaten"}, {}), "", "beaten once")
	_raid_night(sim)
	cash = sim.state.dirty_cash
	sim.advance(Empire.RAID_MINUTES + 1)
	assert_eq(sim.state.raid, {})
	assert_lt(sim.state.dirty_cash, cash, "nobody home: they robbed the place")


func test_a_raid_on_the_way_survives_a_save_and_an_old_save_has_none() -> void:
	var sim := _sim()
	sim.state.raid = {rival = "kings", target = "garage", due = 700}
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.raid, {rival = "kings", target = "garage", due = 700})
	var old := sim.state.to_dict()
	old.version = 17
	old.erase("raid")
	assert_eq(HustlerState.from_dict(old).raid, {})
	var bad := sim.state.to_dict()
	bad.raid = {rival = "nobody", target = "flat", due = 1}
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("raid")


func test_on_a_rivals_ground_their_dealers_undercut_and_every_deal_angers_them() -> void:
	var takes := {}
	for held: bool in [true, false]:
		var sim := _sim()
		sim.config.undercover_percent = 0
		sim.state.territory.docks.rival = 75 if held else 0
		sim.state.stock = {moss = {units = 10, quality = 1.0}}
		var cash := sim.state.dirty_cash
		var anger: int = sim.state.rivals.varga.anger
		assert_eq(HustlerOps.apply(sim, {op = "sell_drug", product = "moss", units = 10, district = "docks"}, {}), "")
		takes[held] = sim.state.dirty_cash - cash
		assert_eq(sim.state.rivals.varga.anger - anger, Empire.RIVAL_GROUND_ANGER if held else 0)
	assert_eq(takes[true], roundi(takes[false] * Empire.RIVAL_GROUND_PRICE))
