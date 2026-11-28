class_name Crew
extends RefCounted
## Crew members as plain data (DESIGN.md pillar 3, people not machines): skills for the work they
## can be given, character traits that decide the trouble they cause, and a record of past arrests.
## {id: int, name: String, seed: int (their look), steal, strip, print, drive: float 0..1,
##  loyalty, greed, nerve: float 0..1, record: int, wage: int ($ a day), task: one of TASKS,
##  progress: float 0..1, how far the current piece of work has got}

const SKILLS: Array[String] = ["steal", "strip", "print", "drive"]
const TRAITS: Array[String] = ["loyalty", "greed", "nerve"]
## What a worker can be told to do; "" is waiting for orders.
const TASKS: Array[String] = ["", "steal", "strip", "print"]
const FIRST_NAMES: Array[String] = [
	"Dario", "Mick", "Tomas", "Leon", "Vince", "Andre", "Kasia", "Nina", "Rosa", "Petra", "Jules", "Marek",
	"Ozzy", "Sam", "Lina", "Rafa", "Ivo", "Dee", "Kurt", "Mila",
]
const NICKNAMES: Array[String] = [
	"Spanner", "Quiet", "Two-Tone", "Rabbit", "Socket", "Lucky", "Ghost", "Brick", "Wheels", "Smudge",
]
## Skills and traits are drawn in this range, so nobody is useless or perfect.
const LOW := 0.2
const HIGH := 0.9


## A new person from `seed`, the same person for the same seed.
static func generate(id: int, seed: int, wage: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var person := {id = id, seed = seed, wage = wage, task = "", progress = 0.0, record = rng.randi_range(0, 3),
		name = "%s \"%s\"" % [FIRST_NAMES[rng.randi() % FIRST_NAMES.size()], NICKNAMES[rng.randi() % NICKNAMES.size()]]}
	for key in SKILLS + TRAITS:
		person[key] = snappedf(rng.randf_range(LOW, HIGH), 0.01)
	return person


## `d` as a crew member, or {} when a save holds something that isn't one.
static func from_save(d: Variant) -> Dictionary:
	if not (d is Dictionary and d.get("name") is String and d.get("task") in TASKS):
		return {}
	for key in ["id", "seed", "wage", "record", "progress"] + SKILLS + TRAITS:
		if not (d.get(key) is float or d.get(key) is int):
			return {}
	var person := {id = int(d.id), seed = int(d.seed), wage = int(d.wage), record = int(d.record), name = String(d.name),
		task = String(d.task), progress = clampf(float(d.progress), 0.0, 1.0)}
	for key in SKILLS + TRAITS:
		if d[key] < 0.0 or d[key] > 1.0:
			return {}
		# On the 0.01 grid they were drawn on: a save's JSON floats come back a hair off.
		person[key] = snappedf(float(d[key]), 0.01)
	return person
