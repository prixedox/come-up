class_name CityMap
extends Control
## The full city map (M, or the pad's Select pressed again while the phone is up). The whole city with
## north up: drag or a stick pans, the wheel or the shoulders zoom (ZOOM_MIN..ZOOM_MAX). Districts are
## shaded by who holds them (view.territory: the crew green, rivals red, as strong as their control), and
## a legend turns each icon category on and off (the minimap follows it). A click drops the player's pin
## (Main.custom_pin, tracked at once); a click on the pin lifts it. Gps's route shows as a yellow line.
## Offline the game pauses while it is open, like PauseMenu; online the town keeps running. Presentation
## only.

const ZOOM_MIN := 0.5
## At zoom 1 the whole 5 km island fits; at the most the city's streets read (MapData.PX a pixel).
const ZOOM_MAX := 8.0
## Share of the screen the whole island fills at zoom 1.
const FIT := 0.9
## Each wheel notch or shoulder press zooms by this.
const ZOOM_STEP := 1.2
const ICON_R := 9.0
## Labels show beside icons from this zoom up, and always for the one under the cursor.
const LABELS_FROM := 2.0
## A click this near the pin (px) lifts it.
const PIN_HIT := 14.0
## A press that moves less than this (px) is a click, not a drag.
const DRAG := 6.0
## Stick pan speed (px/s at full tilt) and its dead zone.
const PAD_PAN := 700.0
const DEADZONE := 0.2
const BACK := Color(0.02, 0.03, 0.04, 0.94)
const TEXT := Color(1, 1, 1, 0.92)
const DIM_TEXT := Color(1, 1, 1, 0.6)
const BORDER := Color(1, 1, 1, 0.25)
## How strongly territory shades the map.
const TERRITORY := 0.38

var main: Main
var map: MapData
var _zoom := 1.0
## The world point (x, z) in the middle of the screen.
var _centre := Vector2.ZERO
var _mouse := Vector2(-1000, -1000)
## Where a mouse press began, and whether it has moved far enough to be a drag.
var _press := Vector2.INF
var _dragged := false
## The last input came from a pad: the crosshair in the middle stands in for the cursor.
var _pad := false
var _legend: VBoxContainer
var _checks := {}
## The legend row the pad's d-pad is on.
var _focus := 0
## This map paused the game (offline) and froze the player (online), so it undoes that on closing.
var _paused := false
var _held := false
var _note := ""
## The GPS route ahead (Gps), world (x, z); empty for none.
var _route := PackedVector2Array()


func setup(game: Main) -> void:
	main = game
	name = "CityMap"
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.08, 0.85)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(24, 64)
	add_child(panel)
	_legend = VBoxContainer.new()
	panel.add_child(_legend)
	var title := Label.new()
	title.text = "SHOW"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", DIM_TEXT)
	_legend.add_child(title)
	for category in MapData.CATEGORIES:
		var check := CheckButton.new()
		check.text = MapData.CATEGORY_NAMES[category]
		check.button_pressed = not MapData.hidden.get(category, false)
		check.add_theme_color_override("font_color", MapData.CATEGORY_COLOURS[category])
		check.add_theme_color_override("font_pressed_color", MapData.CATEGORY_COLOURS[category])
		check.add_theme_color_override("font_hover_color", MapData.CATEGORY_COLOURS[category])
		check.add_theme_color_override("font_hover_pressed_color", MapData.CATEGORY_COLOURS[category])
		check.toggled.connect(func(on: bool) -> void:
			MapData.hidden[category] = not on
			queue_redraw())
		_legend.add_child(check)
		_checks[category] = check
	var key := Label.new()
	key.text = "Green: your crew's ground\nRed: rivals' ground\nCyan: partners\nRed and blue: police\nOrange: stolen cars"
	key.add_theme_font_size_override("font_size", 13)
	key.add_theme_color_override("font_color", DIM_TEXT)
	_legend.add_child(key)


## The GPS route to draw (Gps calls it), world (x, z).
func set_route(points: PackedVector2Array) -> void:
	_route = points


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	map = MapData.of(main)
	_zoom = 1.0
	var at := main.seat.car.global_position if main.seat.car != null else main.player.global_position
	_centre = _clamp_centre(Vector2(at.x, at.z))
	_note = ""
	_press = Vector2.INF
	if main.phone.visible:
		main.phone.toggle()
	visible = true
	for category: String in _checks:
		(_checks[category] as CheckButton).set_pressed_no_signal(not MapData.hidden.get(category, false))
	_paused = Net.role == Net.Role.OFFLINE and not get_tree().paused
	if _paused:
		get_tree().paused = true
	# A panel (the printer, a cook) may already hold the player; then it lets them go, not this.
	_held = not _paused and main._print_panel == null and main._cooking == null
	if _held:
		main._hold_still(true)
		main.arsenal.set_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func close() -> void:
	visible = false
	if _paused and not main.pause_menu.visible:
		get_tree().paused = false
	_paused = false
	if _held:
		main._hold_still(false)
		main.arsenal.set_enabled(true)
	_held = false
	if DisplayServer.get_name() != "headless" and not main.pause_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not visible or main == null:
		return
	# The pause menu may have been opened over the map and closed again: it unpauses and takes the mouse.
	if not main.pause_menu.visible:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _paused and not get_tree().paused:
			get_tree().paused = true
	_pad_sticks(delta)
	queue_redraw()


func _pad_sticks(delta: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var device: int = pads[0]
	var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
	if stick.length() < DEADZONE:
		stick = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if stick.length() < DEADZONE:
		return
	_pad = true
	_centre = _clamp_centre(_centre + stick * PAD_PAN * delta / _scale())


func _unhandled_input(event: InputEvent) -> void:
	if main == null or main.pause_menu.visible:
		return
	if event.is_action_pressed("map"):
		# The pad's Select is the phone's too: pressed with the phone up, it swaps the phone for the map.
		if event is InputEventJoypadButton and not visible and not main.phone.visible:
			return
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event is InputEventJoypadButton and event.pressed:
		_pad = true
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				_click(size / 2.0)
			JOY_BUTTON_B:
				close()
			JOY_BUTTON_LEFT_SHOULDER:
				_zoom_at(size / 2.0, 1.0 / ZOOM_STEP)
			JOY_BUTTON_RIGHT_SHOULDER:
				_zoom_at(size / 2.0, ZOOM_STEP)
			JOY_BUTTON_DPAD_UP:
				_focus_row(-1)
			JOY_BUTTON_DPAD_DOWN:
				_focus_row(1)
			JOY_BUTTON_X:
				var check: CheckButton = _checks[MapData.CATEGORIES[_focus]]
				check.button_pressed = not check.button_pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.is_action_pressed("pause"):
		# The game's keys (F, G, Tab...) wait till the map is closed.
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_pad = false
		_mouse = motion.position
		if _press != Vector2.INF and (motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0:
			if _dragged or motion.position.distance_to(_press) > DRAG:
				_dragged = true
				_centre = _clamp_centre(_centre - motion.relative / _scale())
		accept_event()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		_pad = false
		_mouse = button.position
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					_zoom_at(button.position, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					_zoom_at(button.position, 1.0 / ZOOM_STEP)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if button.pressed:
					_press = button.position
					_dragged = false
				else:
					if button.button_index == MOUSE_BUTTON_LEFT and not _dragged and _press != Vector2.INF:
						_click(button.position)
					_press = Vector2.INF
					_dragged = false
		accept_event()


func _focus_row(step: int) -> void:
	_focus = posmod(_focus + step, MapData.CATEGORIES.size())
	(_checks[MapData.CATEGORIES[_focus]] as CheckButton).grab_focus()


## Pixels per metre now.
func _scale() -> float:
	if map == null:
		return 1.0
	var fit := minf(size.x / map.bounds.size.x, size.y / map.bounds.size.y) * FIT
	return fit * _zoom


func _to_screen(at: Vector3) -> Vector2:
	return size / 2.0 + (Vector2(at.x, at.z) - _centre) * _scale()


func _to_world(at: Vector2) -> Vector2:
	return _centre + (at - size / 2.0) / _scale()


func _clamp_centre(at: Vector2) -> Vector2:
	if map == null:
		return at
	return at.clamp(map.bounds.position, map.bounds.end)


## Zooms by `factor`, keeping the world point under `at` where it is.
func _zoom_at(at: Vector2, factor: float) -> void:
	var before := _to_world(at)
	_zoom = clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	_centre = _clamp_centre(before - (at - size / 2.0) / _scale())


## A click at `at`: on the pin it lifts it, anywhere else on the city it drops the pin there.
func _click(at: Vector2) -> void:
	if map == null:
		return
	if main.custom_pin != Vector3.ZERO and _to_screen(main.custom_pin).distance_to(at) <= PIN_HIT:
		main.custom_pin = Vector3.ZERO
		_note = "Pin lifted."
		return
	var xz := _to_world(at)
	if not map.bounds.has_point(xz):
		return
	var y := 0.0 if main.use_greybox else District.layout().height_at(xz)
	main.custom_pin = Vector3(xz.x, y, xz.y)
	if main.custom_pin == Vector3.ZERO:
		main.custom_pin = Vector3(0.01, 0, 0)
	var where := _where(xz)
	main.waypoint.track_label(Objective.PIN_LABEL)
	_note = "Pin dropped%s and tracked. Click it again to lift it." % ((" " + where) if where != "" else "")


## "in Old Town", or "" outside every district.
func _where(xz: Vector2) -> String:
	var zone := map.zone_at(xz)
	return "in %s" % Districts.name_of(zone) if zone in Districts.LIST else ""


func _draw() -> void:
	if map == null:
		return
	var screen := Rect2(Vector2.ZERO, size)
	draw_rect(screen, BACK)
	var s := _scale()
	draw_set_transform(size / 2.0 - _centre * s, 0.0, Vector2(s, s))
	draw_texture_rect(map.texture, map.bounds, false)
	var territory: Dictionary = main.view.get("territory", {})
	for id: String in map.zones:
		for r: Rect2 in map.zones[id]:
			if territory.has(id):
				draw_rect(r, MapData.territory_colour(territory[id], TERRITORY))
			draw_rect(r, BORDER, false, 2.0 / s)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var font := get_theme_default_font()
	_draw_districts(font, territory)
	_draw_regions(font)
	_draw_route()
	var cursor := size / 2.0 if _pad else _mouse
	var hovered := {}
	var hovered_d := ICON_R * 1.6
	var icons := map.icons(main.view)
	for icon in icons:
		var at := _to_screen(icon.pos)
		if not screen.grow(ICON_R).has_point(at):
			continue
		MapData.draw_icon(self, font, at, icon, ICON_R)
		if _zoom >= LABELS_FROM:
			_label(font, at + Vector2(ICON_R + 4, 5), icon.label, 14, DIM_TEXT)
		if at.distance_to(cursor) < hovered_d:
			hovered_d = at.distance_to(cursor)
			hovered = icon
	_draw_people()
	if main.custom_pin != Vector3.ZERO:
		MapData.draw_pin(self, _to_screen(main.custom_pin), 8.0)
	var tracked: Dictionary = main.waypoint.target if main.waypoint != null else {}
	if not tracked.is_empty():
		var colour: Color = Beacon.COLOURS.get(tracked.get("kind", ""), Color.WHITE)
		var at := _to_screen(tracked.pos)
		draw_arc(at, ICON_R + 6.0, 0.0, TAU, 32, Color(0, 0, 0, 0.6), 4.0)
		draw_arc(at, ICON_R + 6.0, 0.0, TAU, 32, colour, 2.5)
	if not hovered.is_empty():
		var at := _to_screen(hovered.pos)
		_label(font, at + Vector2(ICON_R + 6, -ICON_R - 2), hovered.label, 17, TEXT)
	if _pad:
		var c := size / 2.0
		for d: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
			draw_line(c - d * 14.0, c - d * 4.0, TEXT, 2.0)
			draw_line(c + d * 4.0, c + d * 14.0, TEXT, 2.0)
	_draw_header(font, tracked)


## The GPS route as a 3 px yellow line over a dark edge.
func _draw_route() -> void:
	if _route.size() < 2:
		return
	var line := PackedVector2Array()
	for p in _route:
		line.append(_to_screen(Vector3(p.x, 0, p.y)))
	draw_polyline(line, Gps.SHADOW, 5.0, true)
	draw_polyline(line, Gps.COLOUR, 3.0, true)


## Each district's name and who holds how much, in the middle of its ground.
func _draw_districts(font: Font, territory: Dictionary) -> void:
	for id: String in map.zones:
		if not id in Districts.LIST or (map.zones[id] as Array).is_empty():
			continue
		var r: Rect2 = map.zones[id][0]
		var at := _to_screen(Vector3(r.get_center().x, 0, r.get_center().y))
		var lines: Array[String] = [Districts.name_of(id).to_upper()]
		if territory.has(id):
			var t: Dictionary = territory[id]
			lines.append("Crew %d  Rivals %d" % [int(t.get("crew", 0)), int(t.get("rival", 0))])
			if String(t.get("lieutenant_name", "")) != "":
				lines.append("Run by %s" % t.lieutenant_name)
		for i in lines.size():
			var size_px := 20 if i == 0 else 14
			var width := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
			_label(font, at + Vector2(-width / 2.0, i * 20.0 - 10.0), lines[i], size_px, Color(1, 1, 1, 0.5 if i == 0 else 0.7))


## The island's places by name (WorldMap.REGIONS), out in the county, in small light letters; the villages'
## only from LABELS_FROM up, where there is room for them.
func _draw_regions(font: Font) -> void:
	if not map.bounds.encloses(Rect2(Vector2.ZERO, WorldMap.SIZE).grow(-1.0)):
		return
	var screen := Rect2(Vector2.ZERO, size)
	var villages := IslandTowns.VILLAGES.map(func(v: Array) -> String: return v[0])
	for name: String in WorldMap.REGIONS:
		var xz: Vector2 = WorldMap.REGIONS[name]
		if District.RECT.has_point(xz) or _zoom < LABELS_FROM and name in villages:
			continue
		var at := _to_screen(Vector3(xz.x, 0, xz.y))
		if not screen.has_point(at):
			continue
		var width := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_label(font, at - Vector2(width / 2.0, -5.0), name, 14, Color(1, 1, 0.92, 0.75))


## Partners, police cars, stolen cars and the player's own arrow.
func _draw_people() -> void:
	if main.dispatch != null:
		for unit: Dictionary in main.dispatch.units:
			var car: Variant = unit.get("car")
			if is_instance_valid(car) and car is Node3D and not unit.get("leaving", false):
				var at := _to_screen((car as Node3D).global_position)
				var lit := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
				draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Minimap.POLICE if lit else Minimap.POLICE_OFF)
	for car: Node in main.cars.get_children() + main.driven.get_children():
		if car is Car and car.has_meta("stolen") and car != main.seat.car:
			var at := _to_screen((car as Car).global_position)
			draw_rect(Rect2(at - Vector2(4.5, 4.5), Vector2(9, 9)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), Minimap.STOLEN)
	for puppet: Dictionary in main.puppets.values():
		var body: Variant = puppet.get("body")
		if is_instance_valid(body) and body is Node3D:
			var at := _to_screen((body as Node3D).global_position)
			draw_circle(at, 7.0, Color(0, 0, 0, 0.6))
			draw_circle(at, 5.5, Minimap.PARTNER)
	var driving := main.seat.car != null
	var from := main.seat.car.global_position if driving else main.player.global_position
	var facing := main.seat.car.global_basis * Vector3.FORWARD if driving else main.player.facing()
	var dir := Vector2(facing.x, facing.z)
	MapData.draw_arrow(self, _to_screen(from), dir.normalized() if dir.length() > 0.01 else Vector2.UP, 11.0, Minimap.PLAYER)


func _draw_header(font: Font, tracked: Dictionary) -> void:
	var help := "Stick: pan   LB/RB: zoom   A: pin   D-pad + X: show   B or Select: close" if _pad \
		else "Drag: pan   Wheel: zoom   Click: drop or lift your pin   M: close"
	var lines: Array[String] = ["CITY MAP", help]
	if not tracked.is_empty():
		lines.append("Tracking: %s" % tracked.label)
	if _note != "":
		lines.append(_note)
	var y := 30.0
	for i in lines.size():
		var size_px := 26 if i == 0 else 16
		var width := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		_label(font, Vector2((size.x - width) / 2.0, y), lines[i], size_px, TEXT if i != 1 else DIM_TEXT)
		y += size_px + 8.0


func _label(font: Font, at: Vector2, text: String, size_px: int, colour: Color) -> void:
	draw_string(font, at + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0, 0, 0, 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, colour)
