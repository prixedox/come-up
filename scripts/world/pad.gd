class_name Pad
extends RefCounted
## A controller for every action (milestone 17.3), added beside the keys: left stick moves (and steers),
## the triggers aim and fire, the face buttons act, the right stick looks (the engine's FollowCamera reads
## its look_* actions).

const BUTTONS := {
	&"jump": JOY_BUTTON_A, &"handbrake": JOY_BUTTON_A, &"act": JOY_BUTTON_X, &"second": JOY_BUTTON_B,
	&"use": JOY_BUTTON_Y, &"sprint": JOY_BUTTON_LEFT_STICK, &"next_weapon": JOY_BUTTON_RIGHT_SHOULDER,
	&"prev_weapon": JOY_BUTTON_LEFT_SHOULDER, &"reload": JOY_BUTTON_DPAD_DOWN, &"radio": JOY_BUTTON_DPAD_UP,
	&"crew": JOY_BUTTON_DPAD_LEFT, &"hire": JOY_BUTTON_DPAD_RIGHT, &"phone": JOY_BUTTON_BACK, &"pause": JOY_BUTTON_START,
	&"toggle_view": JOY_BUTTON_RIGHT_STICK,
	# Shares d-pad right with hire: WaypointMarker.takes tracks with it only where hire has nothing to do.
	&"track": JOY_BUTTON_DPAD_RIGHT,
	# Shares Select with the phone: CityMap opens on it only while the phone is up (Select, Select).
	&"map": JOY_BUTTON_BACK,
}
## [axis, direction]
const AXES := {
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0], &"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"aim": [JOY_AXIS_TRIGGER_LEFT, 1.0], &"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}


## Adds the controller to every action that exists; returns the ones it found missing.
static func bind() -> Array[StringName]:
	var missing: Array[StringName] = []
	for action: StringName in BUTTONS:
		if not InputMap.has_action(action):
			missing.append(action)
			continue
		var button := InputEventJoypadButton.new()
		button.button_index = BUTTONS[action]
		if not InputMap.action_has_event(action, button):
			InputMap.action_add_event(action, button)
	for action: StringName in AXES:
		if not InputMap.has_action(action):
			missing.append(action)
			continue
		var motion := InputEventJoypadMotion.new()
		motion.axis = AXES[action][0]
		motion.axis_value = AXES[action][1]
		if not InputMap.action_has_event(action, motion):
			InputMap.action_add_event(action, motion)
	# The game binds its own keys, so the engine's stick look is added here, with the engine's deadzone.
	var look := {}
	for action: String in InputBindings.STICK_ACTIONS:
		if not InputMap.has_action(action):
			look[action] = [InputBindings.stick(InputBindings.STICK_ACTIONS[action][0], InputBindings.STICK_ACTIONS[action][1])]
	InputBindings.register(look)
	for action: String in InputBindings.STICK_ACTIONS:
		InputMap.action_set_deadzone(action, InputBindings.STICK_DEADZONE)
	return missing
