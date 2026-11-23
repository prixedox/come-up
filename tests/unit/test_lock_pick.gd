extends GutTest

const Tier := HustlerConfig.CarTier


func _set_pin(pick: LockPick) -> void:
	pick.marker = pick.window_start + pick.window / 2.0
	pick.press()


func test_each_pin_sets_in_its_window_and_a_miss_slips_one() -> void:
	var pick := LockPick.new(Tier.JUNKER, 1, 4)
	assert_eq(pick.pins, 3)
	_set_pin(pick)
	_set_pin(pick)
	assert_eq(pick.pins_set, 2)
	pick.marker = pick.window_start + pick.window + 0.05 if pick.window_start + pick.window < 0.9 else pick.window_start - 0.05
	pick.press()
	assert_eq(pick.pins_set, 1, "missed: one pin slipped")
	_set_pin(pick)
	_set_pin(pick)
	assert_true(pick.done())


func test_mid_cars_have_more_pins_and_skill_widens_the_window() -> void:
	assert_eq(LockPick.new(Tier.MID, 2, 1).pins, 4)
	assert_gt(LockPick.new(Tier.JUNKER, 3, 1).window, LockPick.new(Tier.JUNKER, 1, 1).window)


func test_the_marker_sweeps_back_and_forth() -> void:
	var pick := LockPick.new(Tier.JUNKER, 1, 1)
	pick.tick(0.5)
	var there := pick.marker
	pick.tick(0.5)
	assert_ne(pick.marker, there)
	assert_between(pick.marker, 0.0, 1.0)
