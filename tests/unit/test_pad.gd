extends GutTest


func test_every_action_gets_a_controller_once() -> void:
	for action: StringName in Pad.BUTTONS.keys() + Pad.AXES.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	assert_eq(Pad.bind(), [] as Array[StringName])
	var count := InputMap.action_get_events(&"act").size()
	Pad.bind()
	assert_eq(InputMap.action_get_events(&"act").size(), count, "binding twice adds nothing")
	assert_true(InputMap.action_get_events(&"fire").any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion))


func test_the_right_stick_looks_round() -> void:
	Pad.bind()
	for action: String in InputBindings.STICK_ACTIONS:
		assert_true(InputMap.has_action(action), action)
		assert_almost_eq(InputMap.action_get_deadzone(action), InputBindings.STICK_DEADZONE, 0.0001)
		assert_true(InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion and e.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]))
