class_name CookMinigame
extends RefCounted
## A cook at the bench, in three steps: bring it to heat, mix, cool. In each a needle sweeps a
## gauge and F stops it; the closer to the step's mark, the better. quality() is the average.
## Logic only; Main shows it on the HUD and passes F in.

const STEPS: Array[String] = ["Heat", "Mix", "Cool"]
const SWEEPS_PER_S := 0.9
## A needle this far or further from the mark scores nothing.
const MISS := 0.5

var step := 0
var marker := 0.0
var target := 0.5
var scores: Array[float] = []
## How far from the mark still scores something: MISS, widened by the cook's skill (Skills.cook_assist).
var miss := MISS

var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _init(seed: int, assist := 0.0) -> void:
	_rng.seed = seed
	miss = MISS * (1.0 + assist)
	target = _rng.randf_range(0.2, 0.8)


func tick(delta: float) -> void:
	_t += delta * SWEEPS_PER_S
	marker = pingpong(_t, 1.0)


## F: scores this step where the needle stands and moves to the next.
func press() -> void:
	if done():
		return
	scores.append(clampf(1.0 - absf(marker - target) / miss, 0.0, 1.0))
	step += 1
	target = _rng.randf_range(0.2, 0.8)


func done() -> bool:
	return step >= STEPS.size()


func quality() -> float:
	return scores.reduce(func(sum: float, s: float) -> float: return sum + s, 0.0) / STEPS.size()
