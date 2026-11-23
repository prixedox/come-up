class_name PrintPanel
extends PanelContainer
## Shows a PrintMinigame and takes its keys: 1-3 pick the paper, F stops the drying, R rubs,
## F ends the aging, Esc gives up. Emits `finished` with the batch quality, or `cancelled`.

signal finished(quality: float)
signal cancelled

const BAR_CELLS := 40

var game: PrintMinigame
var _label: Label


static func open(parent: Node, seed: int) -> PrintPanel:
	var panel := PrintPanel.new()
	panel.game = PrintMinigame.new(seed)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(760, 0)
	panel._label = Label.new()
	panel._label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Monospace, so the bar's cells line up.
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace"])
	panel._label.add_theme_font_override("font", mono)
	panel._label.add_theme_font_size_override("font_size", 20)
	panel.add_child(panel._label)
	parent.add_child(panel)
	return panel


func _process(delta: float) -> void:
	game.tick(delta)
	_label.text = text()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			game.pick_paper(key.physical_keycode - KEY_1)
		KEY_F:
			if game.step == PrintMinigame.Step.DRYING:
				game.stop_drying()
			else:
				game.finish_aging()
		KEY_R:
			game.rub()
		KEY_ESCAPE:
			cancelled.emit()
			queue_free()
			return
	if game.step == PrintMinigame.Step.DONE:
		finished.emit(game.quality())
		queue_free()


func text() -> String:
	var lines := ["PRINTING A BATCH   (Esc: give up)", ""]
	match game.step:
		PrintMinigame.Step.PAPER:
			lines.append("1/3 Paper. %s" % PrintMinigame.PAPER_HINT)
			for i in game.paper_order.size():
				lines.append("  %d: %s" % [i + 1, PrintMinigame.PAPERS[game.paper_order[i]].name])
		PrintMinigame.Step.DRYING:
			lines.append("2/3 Drying. F to take the sheets off when the marker is in the zone.")
			lines.append(_bar(game.marker, Vector2(game.zone_start, game.zone_start + PrintMinigame.ZONE)))
		PrintMinigame.Step.AGING:
			lines.append("3/3 Aging. R to rub the bills, F when they look handled but not worn out.")
			lines.append(_bar(game.wear, PrintMinigame.WEAR_BAND))
	return "\n".join(lines)


## [....====|====....]: the band as '=', the marker as '|'.
static func _bar(at: float, band: Vector2) -> String:
	var cells := ""
	var mark := clampi(roundi(at * (BAR_CELLS - 1)), 0, BAR_CELLS - 1)
	for i in BAR_CELLS:
		var x := float(i) / (BAR_CELLS - 1)
		cells += "|" if i == mark else ("=" if x >= band.x and x <= band.y else ".")
	return "[%s]" % cells
