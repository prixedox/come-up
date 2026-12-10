class_name WaypointMarker
extends Control
## The tracked objective on screen (Objective, picked by Main.tracked_index): a chevron over it with the
## distance, held MARGIN px inside the screen's edge and pointing the way when it is off screen or
## behind the camera, a line at the top centre ("Drop the package  230 m NE  by 14:00") and a Beacon
## standing over it in the world. Presentation only: it reads the view every player has.

## Pixels the chevron keeps from the screen's edge.
const MARGIN := 40.0
## The chevron points at this much above the objective's mark (m).
const LIFT := 2.0
## Seconds between rereading the candidates.
const REFRESH_S := 0.25
## Closer than this (m) the chevron gives way to the place's own prompt.
const HERE := 4.0
const SIZE := 12.0
const COLOUR_TEXT := Color(1, 1, 1, 0.92)

var main: Main
var beacon: Beacon
## The tracked objective now, or {}.
var target := {}
var _list: Array[Dictionary] = []
## The label of the objective the player picked, kept so new objectives don't shift the pick.
var _picked := ""
var _refresh_s := 0.0
var _line: Label
## Where the chevron is drawn this frame, which way it points and its distance text; empty when hidden.
var _at := Vector2.ZERO
var _dir := Vector2.DOWN
var _distance := ""


func setup(game: Main) -> void:
	main = game
	name = "WaypointMarker"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line = Label.new()
	_line.add_theme_font_size_override("font_size", 18)
	_line.add_theme_color_override("font_color", COLOUR_TEXT)
	_line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_line.add_theme_constant_override("shadow_offset_x", 1)
	_line.add_theme_constant_override("shadow_offset_y", 1)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	_line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_line.position.y += 18
	beacon = Beacon.new()
	main.add_child(beacon)


## T (or the pad's d-pad right) asks to track the next objective; this says whether `event` is that.
## The pad's d-pad right is also hire: on foot it tracks only where hire has nothing to do.
func takes(event: InputEvent) -> bool:
	if not event.is_action_pressed("track"):
		return false
	if not (event is InputEventJoypadButton) or main.seat.car != null:
		return true
	var at := main.player.global_position
	for place: Vector3 in [main.places.fixer, main.places.flat, main.places.guns]:
		if Main._flat(at, place) <= Places.REACH:
			return false
	return (main.view.get("crew", []) as Array).is_empty()


## Tracks the objective after the current one and says which.
func track_next() -> void:
	_list = Objective.candidates(main, main.view)
	if _list.is_empty():
		main.tracked_index = -1
		_picked = ""
		main._say("Nothing to track right now.")
		return
	main.tracked_index = Objective.next_index(main.tracked_index, _list.size())
	_picked = _list[main.tracked_index].label
	_refresh_s = 0.0
	main._say("Tracking: %s." % _picked)


## Tracks the objective labelled `label` from the next refresh (the phone's Track buttons pick the pin).
func track_label(label: String) -> void:
	_picked = label
	_refresh_s = 0.0


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_refresh_s -= delta
	if _refresh_s <= 0.0:
		_refresh_s = REFRESH_S
		_list = Objective.candidates(main, main.view)
		if _picked != "":
			var found := _list.map(func(c: Dictionary) -> String: return c.label).find(_picked)
			main.tracked_index = found
			if found < 0:
				_picked = ""
		target = Objective.pick(_list, main.tracked_index)
	var from := _from()
	if target.is_empty():
		beacon.clear()
		_line.visible = false
		_distance = ""
		queue_redraw()
		return
	beacon.show_at(target.pos, target.kind, from)
	_line.text = Objective.line(target, from)
	_line.visible = true
	_place_chevron(from)
	queue_redraw()


## Where the player is: their car's position when driving.
func _from() -> Vector3:
	return main.seat.car.global_position if main.seat != null and main.seat.car != null else main.player.global_position


func _place_chevron(from: Vector3) -> void:
	_distance = ""
	var cam := get_viewport().get_camera_3d()
	var metres := Main._flat(from, target.pos)
	if cam == null or metres < HERE:
		return
	var screen := size
	# Before the first layout the control has no size yet.
	if screen.x <= MARGIN * 2.0 or screen.y <= MARGIN * 2.0:
		return
	var centre := screen / 2.0
	var world: Vector3 = target.pos + Vector3(0, LIFT, 0)
	var behind := cam.is_position_behind(world)
	var p := cam.unproject_position(world)
	if behind:
		# Behind the camera the projection comes out mirrored through the centre.
		p = screen - p
	var inner := Rect2(Vector2(MARGIN, MARGIN), screen - Vector2(MARGIN, MARGIN) * 2.0)
	if not behind and inner.has_point(p):
		_at = p
		_dir = Vector2.DOWN
	else:
		var d := p - centre
		if behind and d.length() < 1.0:
			d = Vector2.DOWN
		var half := inner.size / 2.0
		var scale_to := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
		_at = centre + d * scale_to
		_dir = d.normalized()
	_distance = "%d m" % roundi(metres)


func _draw() -> void:
	if _distance == "" or target.is_empty():
		return
	var colour: Color = Beacon.COLOURS.get(target.kind, Color.WHITE)
	var side := Vector2(-_dir.y, _dir.x)
	var tip := _at + _dir * SIZE
	var chevron := PackedVector2Array([tip, _at + side * SIZE - _dir * SIZE * 0.6, _at - _dir * SIZE * 0.1,
		_at - side * SIZE - _dir * SIZE * 0.6])
	var shadow := PackedVector2Array()
	for point in chevron:
		shadow.append(point + Vector2(1.5, 1.5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.5))
	draw_colored_polygon(chevron, colour)
	var font := get_theme_default_font()
	var text_at := _at - _dir * (SIZE + 14.0) + Vector2(-60.0, 6.0)
	draw_string(font, text_at + Vector2(1, 1), _distance, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 16, Color(0, 0, 0, 0.7))
	draw_string(font, text_at, _distance, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 16, COLOUR_TEXT)
