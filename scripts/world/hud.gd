class_name Hud
extends Control
## The on-screen HUD (milestone 7.2): money top left, clock, wanted stars, heat and the weapon in hand
## top right, what the player has going on down the left, and what to do right now (a minigame, a
## holdup, the last message) at the bottom middle. Main fills it from show() with its sections.

const MONEY := Color("7ee08a")
const DANGER := Color("ff5a4e")
const DIM := Color(1, 1, 1, 0.82)
const PANEL := Color(0.04, 0.05, 0.07, 0.55)

var _money: Label
var _debt: Label
var _clock: Label
var _wanted: Label
var _heat: ProgressBar
var _heat_text: Label
var _weapon: Label
var _status: Label
var _action: Label
var _message: Label


func _init() -> void:
	name = "Hud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace"])
	var left := _panel(Control.PRESET_TOP_LEFT, Vector2(20, 18))
	_money = _label(left, 34, MONEY)
	_debt = _label(left, 17, DIM)
	_status = _label(left, 16, DIM)
	var right := _panel(Control.PRESET_TOP_RIGHT, Vector2(-20, 18))
	_clock = _label(right, 26, Color.WHITE)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wanted = _label(right, 26, DANGER)
	_wanted.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_heat = ProgressBar.new()
	_heat.custom_minimum_size = Vector2(220, 10)
	_heat.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("ff8a3c")
	_heat.add_theme_stylebox_override("fill", fill)
	right.get_child(0).add_child(_heat)
	_heat_text = _label(right, 15, DIM)
	_heat_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon = _label(right, 18, Color.WHITE)
	_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var bottom := _panel(Control.PRESET_CENTER_BOTTOM, Vector2(0, -40))
	_action = _label(bottom, 20, Color.WHITE)
	_action.add_theme_font_override("font", mono)
	_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message = _label(bottom, 20, Color("ffe08a"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.x = 900


## sections: {money, debt, clock, wanted (stars), heat (0..100), heat_text, weapon, status: [lines],
## action: [lines], message}
func refresh(sections: Dictionary) -> void:
	_money.text = sections.money
	_debt.text = sections.debt
	_clock.text = sections.clock
	_wanted.text = "★".repeat(sections.wanted)
	_wanted.visible = sections.wanted > 0
	_heat.value = sections.heat
	_heat_text.text = sections.heat_text
	_weapon.text = sections.weapon
	_weapon.visible = sections.weapon != ""
	_status.text = "\n".join(sections.status)
	_action.text = "\n".join(sections.action)
	_action.visible = not sections.action.is_empty()
	_message.text = sections.message
	_message.visible = sections.message != ""
	# The bottom panel hides when there's nothing to do or say.
	_action.get_parent().get_parent().visible = _action.visible or _message.visible


func _panel(preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.set_corner_radius_all(8)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", box)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	var grow := {Control.PRESET_TOP_RIGHT: Control.GROW_DIRECTION_BEGIN, Control.PRESET_CENTER_BOTTOM: Control.GROW_DIRECTION_BOTH}
	panel.grow_horizontal = grow.get(preset, Control.GROW_DIRECTION_END)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_END
	panel.position += offset
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	return panel


func _label(panel: PanelContainer, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	panel.get_child(0).add_child(label)
	return label
