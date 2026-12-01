class_name WashMinigame
extends PanelContainer
## A load washed by hand at the car wash or the laundromat, in three timed steps: spray, scrub, rinse.
## In each a marker sweeps a bar, faster each step; F stops it, best on the target in the middle of the
## step's window, half marks at the window's edges, nothing past SLACK outside it. Emits `finished` with
## the average (0..1, for op hand_wash), or `cancelled` on Esc. The scoring is step(), static.

signal finished(score: float)
signal cancelled

const STEPS: Array[String] = ["Spray", "Scrub", "Rinse"]
const HINTS: Array[String] = [
	"Soak it all before the soap dries: F when the marker is in the window.",
	"Work the foam in, not the grit: F on the mark.",
	"Rinse it off clean, no streaks: F on the mark.",
]
## Per step: the marker's sweeps a second and the window's width (0..1).
const SWEEPS_PER_S: Array[float] = [0.6, 0.8, 1.05]
const WINDOWS: Array[float] = [0.24, 0.18, 0.13]
## How far outside the window (0..1 of the bar) still scores something.
const SLACK := 0.15
## How long the last step's result stays up before the panel closes (s).
const LINGER_S := 0.8

var step := 0
var marker := 0.0
var window_start := 0.0
var scores: Array[float] = []

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _label: Label
var _linger := -1.0


static func open(parent: Node, seed: int) -> WashMinigame:
	var panel := WashMinigame.new()
	panel._rng.seed = seed
	panel._place_window()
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


## The score of stopping at `at` in a window from `start`, `width` wide: 1 on its middle (the target),
## 0.5 at its edges, 0 at SLACK past them.
static func step_score(at: float, start: float, width: float) -> float:
	var target := start + width / 2.0
	var off := absf(at - target)
	if off <= width / 2.0:
		return 1.0 - 0.5 * off / (width / 2.0)
	return clampf(0.5 * (1.0 - (off - width / 2.0) / SLACK), 0.0, 0.5)


func done() -> bool:
	return step >= STEPS.size()


## The average of the steps scored so far (0 before any).
func score() -> float:
	if scores.is_empty():
		return 0.0
	return scores.reduce(func(sum: float, s: float) -> float: return sum + s, 0.0) / STEPS.size()


## Moves the marker on.
func tick(delta: float) -> void:
	if done():
		return
	_t += delta * SWEEPS_PER_S[step]
	marker = pingpong(_t, 1.0)


## F: scores this step where the marker stands and moves to the next.
func press() -> void:
	if done():
		return
	scores.append(step_score(marker, window_start, WINDOWS[step]))
	step += 1
	if not done():
		_t = 0.0
		marker = 0.0
		_place_window()


func _process(delta: float) -> void:
	tick(delta)
	if _label != null:
		_label.text = text()
	if _linger >= 0.0:
		_linger -= delta
		if _linger < 0.0:
			finished.emit(score())
			queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _linger >= 0.0:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()
		queue_free()
		return
	if event.is_action_pressed("act"):
		get_viewport().set_input_as_handled()
		press()
		if done():
			_linger = LINGER_S
		return
	# Any other key the panel keeps: the player stands at the bucket till it is done or given up.
	if event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()


func text() -> String:
	var lines := ["WASHING BY HAND   (Esc: leave it)", ""]
	for i in scores.size():
		lines.append("%s: %s" % [STEPS[i], _grade(scores[i])])
	if done():
		lines.append("")
		lines.append("Done: %d%% clean. The load goes in with tonight's wash." % roundi(score() * 100))
	else:
		lines.append("%d/%d %s. %s" % [step + 1, STEPS.size(), STEPS[step], HINTS[step]])
		lines.append(PrintPanel.bar(marker, Vector2(window_start, window_start + WINDOWS[step])))
	return "\n".join(lines)


func _place_window() -> void:
	if done():
		return
	window_start = _rng.randf_range(0.08, 0.92 - WINDOWS[step])


static func _grade(s: float) -> String:
	if s >= 0.9:
		return "spotless"
	if s >= 0.6:
		return "good"
	if s >= 0.3:
		return "patchy"
	return "a mess"
