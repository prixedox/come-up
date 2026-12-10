extends GutTest


func _sim(cash := 10000) -> HustlerSim:
	var sim := HustlerSim.new(HustlerConfig.new(), HustlerState.new())
	sim.state.dirty_cash = cash
	return sim


func test_every_weapon_on_sale_is_one_the_engine_has() -> void:
	CityWeapons.register_all()
	for id: String in HustlerConfig.new().weapon_prices:
		assert_true(StringName(id) in WeaponSpecs.order(), id)


func test_a_weapon_is_bought_once_and_rounds_need_it() -> void:
	var sim := _sim()
	assert_ne(HustlerOps.apply(sim, {op = "buy_ammo", weapon = "pistol"}, {}), "", "no pistol yet")
	assert_eq(HustlerOps.apply(sim, {op = "buy_weapon", weapon = "pistol"}, {}), "")
	assert_eq(sim.state.dirty_cash, 10000 - sim.config.weapon_prices.pistol)
	assert_ne(sim.buy_weapon("pistol"), "", "one is enough")
	assert_eq(sim.buy_ammo("pistol"), "")
	assert_eq(sim.state.dirty_cash, 10000 - sim.config.weapon_prices.pistol - sim.config.ammo_price)
	assert_ne(sim.buy_weapon("railgun"), "")
	assert_ne(HustlerOps.apply(sim, {op = "buy_weapon", weapon = 5}, {}), "")
	var poor := _sim(10)
	poor.state.rep = Rep.RANKS.keys()[Rep.weapon_rank("shotgun")]
	assert_ne(poor.buy_weapon("shotgun"), "", "too poor")


func test_weapons_survive_a_save_and_a_bad_one_is_refused() -> void:
	var sim := _sim()
	sim.state.rep = Rep.RANKS.keys()[Rep.weapon_rank("shotgun")]
	assert_eq(sim.buy_weapon("shotgun"), "")
	var copy := HustlerState.from_dict(JSON.parse_string(JSON.stringify(sim.state.to_dict())))
	assert_eq(copy.weapons, ["shotgun"] as Array[String])
	var bad := sim.state.to_dict()
	bad.weapons = ["railgun"]
	assert_null(HustlerState.from_dict(bad))
	assert_push_error("weapons")


func test_the_hospital_bill_is_a_share_of_the_dirty_cash() -> void:
	var sim := _sim(1000)
	assert_eq(sim.hospital(), "")
	assert_eq(sim.state.dirty_cash, 1000 - 1000 * sim.config.hospital_percent / 100)
