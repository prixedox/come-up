extends GutTest


func test_every_weapon_registers_with_an_english_name_and_a_price() -> void:
	assert_true(CityWeapons.register_all())
	var config := HustlerConfig.new()
	for id: StringName in WeaponSpecs.order():
		assert_false(CityWeapons.name_of(id).is_empty(), "%s has a name" % id)
		if id != &"fists":
			assert_has(config.weapon_prices, String(id), "the dealer prices %s" % id)
	assert_eq(CityWeapons.name_of(&"samopal"), "Assault rifle")
	assert_gte(WeaponSpecs.order().size(), 18)
	assert_eq(WeaponSpecs.group_of(&"carbine"), 4)
	assert_eq(WeaponSpecs.look_of(&"revolver"), &"sokol")
