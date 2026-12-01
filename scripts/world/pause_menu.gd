class_name PauseMenu
extends Control
## Esc opens and closes it. Settings (milestone 14.3): mouse sensitivity, volume, music,
## fullscreen and graphics quality, saved to the settings file on close. Offline the game
## pauses; in co-op the town keeps running for the others, only the mouse is freed. The title
## screen opens it too, with no camera and no game to quit.

const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High"]

var _settings: Settings
var _settings_path := ""
var _camera: FollowCamera
var _apply_quality: Callable
var _quit: Callable
var _sensitivity := HSlider.new()
var _volume := HSlider.new()
var _music := HSlider.new()
var _fullscreen := CheckButton.new()
## First-hour tips (Hints), kept in the settings file's [comeup] section.
var _hints := CheckButton.new()
var _quality := OptionButton.new()
var _quit_button := Button.new()


func _init() -> void:
	name = "PauseMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_sensitivity.min_value = Settings.MIN_SENSITIVITY
	_sensitivity.max_value = Settings.MAX_SENSITIVITY
	for s: HSlider in [_sensitivity, _volume, _music]:
		if s != _sensitivity:
			s.max_value = 1.0
		s.step = 0.05
		s.custom_minimum_size = Vector2(320, 24)
	_sensitivity.value_changed.connect(_on_sensitivity)
	_volume.value_changed.connect(_on_volume)
	_music.value_changed.connect(_on_music)
	_fullscreen.text = "Fullscreen"
	_fullscreen.toggled.connect(_on_fullscreen)
	_hints.text = "Tutorial hints"
	_hints.toggled.connect(func(on: bool) -> void: Hints.enabled = on)
	for q in QUALITY_NAMES:
		_quality.add_item(q)
	_quality.item_selected.connect(_on_quality)


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)
	var title := Label.new()
	title.text = "COME UP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	for entry: Array in [["Mouse sensitivity", _sensitivity], ["Volume", _volume], ["Music", _music]]:
		var label := Label.new()
		label.text = entry[0]
		box.add_child(label)
		box.add_child(entry[1])
	box.add_child(_fullscreen)
	box.add_child(_hints)
	var quality_label := Label.new()
	quality_label.text = "Graphics quality"
	box.add_child(quality_label)
	box.add_child(_quality)
	var resume := Button.new()
	resume.text = "Resume" if _quit.is_valid() else "Back"
	resume.pressed.connect(close)
	box.add_child(resume)
	_quit_button.text = "Save and quit"
	_quit_button.pressed.connect(func() -> void: _quit.call())
	_quit_button.visible = _quit.is_valid()
	box.add_child(_quit_button)


## `apply_quality` takes a Settings.Quality and sets the renderer to it; `quit` saves the game and leaves.
## On the title `camera` is null and `quit` an empty Callable. Call before adding it to the tree.
func setup(settings: Settings, settings_path: String, camera: FollowCamera, apply_quality: Callable, quit: Callable) -> void:
	_settings = settings
	_settings_path = settings_path
	_camera = camera
	_apply_quality = apply_quality
	_quit = quit
	_sensitivity.value = settings.mouse_sensitivity
	_volume.value = settings.master_volume
	_music.value = settings.music_volume
	_fullscreen.set_pressed_no_signal(settings.fullscreen)
	_quality.select(settings.quality)
	Hints.enabled = Hints.load_enabled(settings_path)
	_hints.set_pressed_no_signal(Hints.enabled)


## The settings file's values on the camera, the mixer and the window, at the start of a game.
static func apply_all(settings: Settings, camera: FollowCamera) -> void:
	camera.sensitivity = settings.mouse_sensitivity
	AudioBuses.set_master_volume(settings.master_volume)
	AudioBuses.set_music_volume(settings.music_volume)
	apply_fullscreen(settings.fullscreen)


## The headless test runner has no window to change.
static func apply_fullscreen(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func open() -> void:
	# F8 may have changed it since.
	_quality.select(_settings.quality)
	visible = true
	get_tree().paused = Net.role == Net.Role.OFFLINE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	get_tree().paused = false
	# The game looks with the mouse; the title needs it to click.
	if DisplayServer.get_name() != "headless" and _camera != null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var err := _settings.save(_settings_path)
	if err != OK:
		push_error("PauseMenu: could not save settings to %s: %s" % [_settings_path, error_string(err)])
	# Settings.save writes the file afresh: the hints toggle goes back in beside it.
	Hints.save_enabled(_settings_path, Hints.enabled)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _on_sensitivity(value: float) -> void:
	_settings.mouse_sensitivity = value
	if _camera != null:
		_camera.sensitivity = _settings.mouse_sensitivity


func _on_volume(value: float) -> void:
	_settings.master_volume = value
	AudioBuses.set_master_volume(_settings.master_volume)


func _on_music(value: float) -> void:
	_settings.music_volume = value
	AudioBuses.set_music_volume(_settings.music_volume)


func _on_fullscreen(on: bool) -> void:
	_settings.fullscreen = on
	apply_fullscreen(on)


func _on_quality(index: int) -> void:
	_settings.quality = index as Settings.Quality
	_apply_quality.call(_settings.quality)
