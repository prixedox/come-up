class_name LockPick
extends RefCounted
## Picking a car's lock, pin by pin: a marker sweeps across each pin and E sets it when the marker
## is in the pin's window. A miss slips the last pin set. Higher lockpick skill widens the window.
## Logic only; Main shows it on the HUD and passes E in.

## Pins by car tier: a junker's lock is simpler than a mid car's.
const PINS := {HustlerConfig.CarTier.JUNKER: 3, HustlerConfig.CarTier.MID: 4}
const SWEEPS_PER_S := 1.1
## Window width at lockpick level 1, and how much each level above adds.
const WINDOW := 0.16
const WINDOW_PER_LEVEL := 0.05

var pins: int
var pins_set := 0
var window: float
var window_start := 0.0
var marker := 0.0

var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _init(tier: HustlerConfig.CarTier, level: int, seed: int) -> void:
	_rng.seed = seed
	pins = PINS[tier]
	window = WINDOW + WINDOW_PER_LEVEL * (level - 1)
	_next_window()


func tick(delta: float) -> void:
	_t += delta * SWEEPS_PER_S
	marker = pingpong(_t, 1.0)


## E pressed: sets the pin if the marker is in its window, else the last pin slips.
func press() -> void:
	if done():
		return
	if marker >= window_start and marker <= window_start + window:
		pins_set += 1
	else:
		pins_set = maxi(0, pins_set - 1)
	_next_window()


func done() -> bool:
	return pins_set == pins


func _next_window() -> void:
	window_start = _rng.randf_range(0.05, 0.95 - window)
