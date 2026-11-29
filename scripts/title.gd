class_name Title
extends Control
## The title menu (milestone 17.1): continue the last game, start one in an empty slot, play a slot,
## host or join co-op, settings, quit. The command line (`--host`, `--join=`, `--save=`) skips it, so
## testers' scripts and the co-op check start straight in the game.

## Slot 1 is where every save so far lives; a new game only ever goes into an empty slot.
const SLOTS: Array[String] = ["user://save.json", "user://save_2.json", "user://save_3.json"]
const GAME := "res://scenes/main.tscn"

var _status := Label.new()
var _address := LineEdit.new()
var _settings := Settings.new()
## The game's settings screen, here with no game behind it.
var _menu := PauseMenu.new()
## The slot whose Delete was pressed once and waits for the second press, or -1.
var _deleting := -1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg in ["--host"] or arg.begins_with("--join=") or arg.begins_with("--save="):
			_start.call_deferred("")
			return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color("101317")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)
	var title := Label.new()
	title.text = "COME UP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("7ee08a"))
	box.add_child(title)
	var latest := latest_slot(SLOTS)
	if latest >= 0:
		_button(box, "Continue  (%s)" % describe(SLOTS[latest]), func() -> void: _start(SLOTS[latest]))
	_button(box, "New game", _new_game)
	for i in SLOTS.size():
		if FileAccess.file_exists(SLOTS[i]):
			var row := HBoxContainer.new()
			box.add_child(row)
			var play := _button(row, "Slot %d: %s" % [i + 1, describe(SLOTS[i])], func() -> void: _start(SLOTS[i]))
			play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var delete := _button(row, "Delete", Callable())
			delete.pressed.connect(func() -> void: _delete_pressed(i, delete, row))
	_button(box, "Host co-op (slot 1)", func() -> void: _host(SLOTS[0]))
	_address.placeholder_text = "Host's address, e.g. 192.168.1.20"
	box.add_child(_address)
	_button(box, "Join co-op", _join)
	_button(box, "Settings", _open_settings)
	_button(box, "Quit", func() -> void: get_tree().quit())
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	AudioBuses.ensure()
	if FileAccess.file_exists(Main.SETTINGS_PATH) and _settings.load(Main.SETTINGS_PATH) == OK:
		PauseMenu.apply_fullscreen(_settings.fullscreen)
		AudioBuses.set_master_volume(_settings.master_volume)
		AudioBuses.set_music_volume(_settings.music_volume)
	_menu.setup(_settings, Main.SETTINGS_PATH, null, func(_q: Settings.Quality) -> void: pass, Callable())
	add_child(_menu)


## Which of `slots` was played most recently, or -1 when none holds a save.
static func latest_slot(slots: Array[String]) -> int:
	var best := -1
	for i in slots.size():
		if FileAccess.file_exists(slots[i]) and (best < 0 or FileAccess.get_modified_time(slots[i]) > FileAccess.get_modified_time(slots[best])):
			best = i
	return best


## "day 4, $1200" for the save at `path`, or "unreadable".
static func describe(path: String) -> String:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return "unreadable"
	var d: Dictionary = json.data
	if not (d.get("minute") is float and d.get("dirty_cash") is float):
		return "unreadable"
	return "day %d, $%d" % [int(d.minute) / HustlerConfig.MINUTES_PER_DAY + 1, int(d.dirty_cash)]


## The first of `slots` with no save in it, or -1.
static func empty_slot(slots: Array[String]) -> int:
	for i in slots.size():
		if not FileAccess.file_exists(slots[i]):
			return i
	return -1


## The quality is the game's to apply when it starts (Main reads the settings file).
func _open_settings() -> void:
	_menu.open()


func _new_game() -> void:
	var slot := empty_slot(SLOTS)
	if slot < 0:
		_status.text = "Every slot holds a game. Delete one to start a new game."
		return
	_start(SLOTS[slot])


func _host(save: String) -> void:
	if Net.host() != OK:
		_status.text = "Couldn't host on port %d: is another game running?" % Net.PORT
		return
	_start(save)


func _join() -> void:
	var address := _address.text.strip_edges()
	if address.is_empty():
		_status.text = "Type the host's address first."
		return
	if Net.join(address) != OK:
		_status.text = "Couldn't reach %s." % address
		return
	_start("")


## Into the game, playing `save` ("" keeps what the command line or Main decides).
func _start(save: String) -> void:
	Main.chosen_save = save
	get_tree().change_scene_to_file(GAME)


func _button(box: Container, text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	if pressed.is_valid():
		b.pressed.connect(pressed)
	box.add_child(b)
	return b


## Delete asks twice: the first press arms it, the second (on the same slot) deletes.
func _delete_pressed(slot: int, button: Button, row: Control) -> void:
	if _deleting != slot:
		_deleting = slot
		button.text = "Sure? Delete"
		_status.text = "Press Delete again to delete slot %d. It's kept as a .deleted file till the next delete." % (slot + 1)
		return
	_deleting = -1
	var err := delete_slot(SLOTS[slot])
	if err != OK:
		_status.text = "Couldn't delete slot %d: %s." % [slot + 1, error_string(err)]
		return
	row.queue_free()
	_status.text = "Slot %d deleted." % (slot + 1)


## Moves the save at `path` aside to `<path>.deleted` (replacing an older one), so a slip can be undone
## by hand; returns the error from the rename.
static func delete_slot(path: String) -> Error:
	var aside := path + ".deleted"
	if FileAccess.file_exists(aside):
		var err := DirAccess.remove_absolute(aside)
		if err != OK:
			return err
	return DirAccess.rename_absolute(path, aside)
