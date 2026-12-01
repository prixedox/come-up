class_name DetectMeter
extends Control
## How close the guards and cameras of a quiet run are to spotting anyone (stealth kit): an arc just
## above the HUD's action line, filled to the highest meter of every live StealthRun, white while
## nobody looks, yellow once someone is suspicious, red when they're about to call it, and a red ALARM
## once they have. A radio check in progress shows its countdown under it. One per overlay, made by
## the first run that needs it (DetectMeter.on); every player has their own, fed by the host's word.

const RADIUS := 26.0
const WIDTH := 6.0
## Pixels above the bottom of the screen: over the HUD's action panel.
const LIFT := 150.0
## The arc runs from START to START + SPAN (radians, 0 points right, clockwise on screen).
const START := PI * 0.75
const SPAN := PI * 1.5
const BACK := Color(1, 1, 1, 0.18)
const CALM := Color(1, 1, 1, 0.9)
const WARY := Color(1.0, 0.85, 0.2)
const DANGER := Color(1.0, 0.2, 0.15)
const NAME := "DetectMeter"

## run id -> {meter: float, alarm: bool, radio: float (-1 for none)}.
var _runs := {}
var _font: Font
var _pulse := 0.0


## The overlay's meter, made the first time; null while Main has no overlay yet.
static func on(main: Main) -> DetectMeter:
	if main == null or main.overlay == null:
		return null
	var found := main.overlay.get_node_or_null(NAME) as DetectMeter
	if found != null:
		return found
	var meter := DetectMeter.new()
	main.overlay.add_child(meter)
	return meter


func _init() -> void:
	name = NAME
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


## Run `run`'s state now.
func report(run: String, value: float, alarm: bool, radio_s := -1.0) -> void:
	_runs[run] = {meter = clampf(value, 0.0, 1.0), alarm = alarm, radio = radio_s}
	visible = true
	queue_redraw()


## Run `run` is over.
func clear(run: String) -> void:
	_runs.erase(run)
	visible = not _runs.is_empty()
	queue_redraw()


## The highest meter, whether any run is alarmed, and the shortest radio countdown (-1 for none).
func summary() -> Dictionary:
	var top := 0.0
	var alarm := false
	var radio := -1.0
	for r: Dictionary in _runs.values():
		top = maxf(top, r.meter)
		alarm = alarm or r.alarm
		if r.radio >= 0.0 and (radio < 0.0 or r.radio < radio):
			radio = r.radio
	return {meter = 1.0 if alarm else top, alarm = alarm, radio = radio}


static func colour_of(value: float) -> Color:
	if value >= StealthGuard.SEARCH_AT:
		return DANGER
	if value >= StealthGuard.SUSPICIOUS_AT:
		return WARY
	return CALM


func _process(delta: float) -> void:
	if visible:
		_pulse += delta
		queue_redraw()


func _draw() -> void:
	if _runs.is_empty():
		return
	var s := summary()
	var centre := Vector2(size.x / 2.0, size.y - LIFT)
	draw_arc(centre, RADIUS, START, START + SPAN, 48, BACK, WIDTH, true)
	var value: float = s.meter
	var colour := colour_of(value)
	if s.alarm:
		colour = DANGER if fmod(_pulse, 0.5) < 0.3 else DANGER.darkened(0.4)
	if value > 0.005:
		draw_arc(centre, RADIUS, START, START + SPAN * value, 48, colour, WIDTH, true)
	var mark := "ALARM" if s.alarm else ("!" if value >= StealthGuard.SEARCH_AT else ("?" if value >= StealthGuard.SUSPICIOUS_AT else ""))
	if mark != "":
		var font_size := 14 if s.alarm else 22
		var w := _font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(_font, centre + Vector2(-w / 2.0, font_size * 0.35), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
	if s.radio >= 0.0:
		var line := "RADIO  %d s" % ceili(s.radio)
		var w2 := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(_font, centre + Vector2(-w2 / 2.0, RADIUS + 22.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WARY)
