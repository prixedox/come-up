class_name PrintMinigame
extends RefCounted
## The hand-done steps of a print run, each scored 0..1: pick the paper, stop the drying at the
## right moment, rub the bills until they look used. quality() turns the scores into the batch's
## quality. Logic only; PrintPanel shows it and passes the keys in.

enum Step { PAPER, DRYING, AGING, DONE }

## Nobody prints worse than this: the minigame's floor (decided 2026-11-23).
const FLOOR := 0.3
## Paper stocks offered, and how close each is to a real note.
const PAPERS: Array[Dictionary] = [
	{name = "90% cotton", score = 0.5},
	{name = "75% cotton, 25% linen", score = 1.0},
	{name = "50% cotton, 50% wood pulp", score = 0.0},
]
const PAPER_HINT := "Real notes: three parts cotton, one part linen."
## Drying: a marker sweeps 0..1 and back; stop it inside the zone (ZONE wide, placed at random).
const SWEEPS_PER_S := 0.7
const ZONE := 0.16
## Aging: each rub adds this much wear, at random; stop with the wear in the band.
const RUB := Vector2(0.07, 0.16)
const WEAR_BAND := Vector2(0.55, 0.75)
## How far outside a zone or band (as a fraction of 0..1) still scores something.
const SLACK := 0.3

var step := Step.PAPER
var scores: Array[float] = []
## Order the paper stocks are shown in: indices into PAPERS.
var paper_order: Array[int] = [0, 1, 2]
var marker := 0.0
var zone_start := 0.0
var wear := 0.0

var _rng := RandomNumberGenerator.new()
var _sweep_t := 0.0


func _init(seed: int) -> void:
	_rng.seed = seed
	for i in range(paper_order.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap := paper_order[i]
		paper_order[i] = paper_order[j]
		paper_order[j] = swap
	zone_start = _rng.randf_range(0.1, 0.9 - ZONE)


## Paper step: the `shown`-th stock on screen (0-based).
func pick_paper(shown: int) -> void:
	if step != Step.PAPER or shown < 0 or shown >= paper_order.size():
		return
	scores.append(PAPERS[paper_order[shown]].score)
	step = Step.DRYING


## Drying step: moves the marker on.
func tick(delta: float) -> void:
	if step != Step.DRYING:
		return
	_sweep_t += delta * SWEEPS_PER_S
	marker = pingpong(_sweep_t, 1.0)


## Drying step: stops the marker where it is.
func stop_drying() -> void:
	if step != Step.DRYING:
		return
	scores.append(_score(marker, Vector2(zone_start, zone_start + ZONE)))
	step = Step.AGING


## Aging step: rubs the bills once more.
func rub() -> void:
	if step == Step.AGING:
		wear = minf(1.0, wear + _rng.randf_range(RUB.x, RUB.y))


## Aging step: done rubbing.
func finish_aging() -> void:
	if step != Step.AGING:
		return
	scores.append(_score(wear, WEAR_BAND))
	step = Step.DONE


func quality() -> float:
	var sum := 0.0
	for s in scores:
		sum += s
	return FLOOR + (1.0 - FLOOR) * (sum / 3.0)


## 1 inside `band`, falling to 0 at SLACK outside it.
static func _score(at: float, band: Vector2) -> float:
	var off := maxf(band.x - at, at - band.y)
	return clampf(1.0 - off / SLACK, 0.0, 1.0) if off > 0.0 else 1.0
