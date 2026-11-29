class_name Phone
extends PanelContainer
## The player's phone (Tab, milestone 7.3): the messages they've had, newest first, and the work
## on offer: the fixer's job and each heist with what it still needs.

const WIDTH := 460.0

var _jobs: Label
var _messages: Label


func _init() -> void:
	name = "Phone"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.08, 0.88)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(16)
	add_theme_stylebox_override("panel", box)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	position.x -= 24
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	add_child(column)
	for entry: Array in [["JOBS", "_jobs"], ["MESSAGES", "_messages"]]:
		var title := Label.new()
		title.text = entry[0]
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", Color("7ee08a"))
		column.add_child(title)
		var body := Label.new()
		body.add_theme_font_size_override("font_size", 15)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size.x = WIDTH - 32.0
		column.add_child(body)
		set(entry[1], body)


func toggle() -> void:
	visible = not visible


## jobs and messages: lines, shown as they come.
func refresh(jobs: Array[String], messages: Array[String]) -> void:
	_jobs.text = "\n".join(jobs)
	_messages.text = "\n".join(messages) if not messages.is_empty() else "No messages."
