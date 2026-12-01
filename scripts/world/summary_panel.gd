class_name SummaryPanel
extends PanelContainer
## A centred text panel that holds the keys until F or Esc closes it: the end-of-layer summary.

static func open(parent: Node, text: String) -> SummaryPanel:
	var panel := SummaryPanel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(640, 0)
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 20)
	# Monospace, so the money column lines up.
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace"])
	label.add_theme_font_override("font", mono)
	label.text = text + "\n\n(F or Esc to close)"
	panel.add_child(label)
	parent.add_child(panel)
	return panel


## The opening card of a new game (Hints.intro): a heading over `lines` (the debt, the week, the fixer).
static func intro(lines: Array[String]) -> String:
	return "\n".join(["COME UP", "", "\n\n".join(lines)])


## The morning report's card: last night's books (Ledger.report_lines) under a heading.
static func day_report(report: Dictionary) -> String:
	var lines: Array[String] = ["MORNING REPORT: DAY %d's BOOKS" % int(report.get("day", 0)), ""]
	lines.append_array(Ledger.report_lines(report))
	lines.append("")
	lines.append("(Kept in the phone's Bank app.)")
	return "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	# The pad's B or A closes it too.
	if event is InputEventJoypadButton and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		queue_free()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if key.physical_keycode in [KEY_F, KEY_ESCAPE]:
		queue_free()
