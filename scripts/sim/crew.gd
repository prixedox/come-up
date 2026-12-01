class_name Crew
extends RefCounted
## Crew members as plain data (DESIGN.md pillar 3, people not machines): skills for the work they
## can be given, character traits that decide the trouble they cause, and a record of past arrests.
## {id: int, name: String, seed: int (their look), steal, strip, print, drive, deal, hack, shoot: float 0..1,
##  loyalty, greed, nerve: float 0..1, record: int, wage: int ($ a day), task: one of TASKS,
##  progress: float 0..1, how far the current piece of work has got, jailed_until: int (in-game minute
##  their bail runs out and they talk, -1 when free), days: int (days worked), raise_asked: bool,
##  benched_until: int (in-game minute they're fit again after a rival's beating, -1 when fit; saves
##  from before it load as -1)}
## Skills grow with use (CrewRoles): a day at a task, a heist in a role.

const SKILLS: Array[String] = ["steal", "strip", "print", "drive", "deal", "hack", "shoot"]
const TRAITS: Array[String] = ["loyalty", "greed", "nerve"]
## Skills added after the first saves: a save without them loads them at this.
const LATE_SKILLS: Array[String] = ["hack", "shoot"]
const LATE_DEFAULT := 0.5
## The order skills and traits are drawn in: the late skills last, so a seed rolls the same person it
## always did, plus the new skills.
const ROLL_ORDER: Array[String] = ["steal", "strip", "print", "drive", "deal", "loyalty", "greed", "nerve", "hack", "shoot"]
## What a worker can be told to do; "" is waiting for orders.
## "heist_driver", "heist_hacker", "heist_gunman": along on the next heist in that role
## (HustlerSim.finish_heist, CrewRoles), then back to waiting.
## "cook": cooks at the flat's free bench every few hours (Lab).
const TASKS: Array[String] = ["", "steal", "strip", "print", "deal", "cook", "heist_driver", "heist_hacker", "heist_gunman"]
## Tasks from older saves and what they are now.
const OLD_TASKS := {"heist": "heist_gunman"}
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
	var person := {id = id, seed = seed, wage = wage, task = "", corner = "old_town", progress = 0.0, jailed_until = -1, benched_until = -1, days = 0,
		raise_asked = false, record = rng.randi_range(0, 3),
		name = "%s \"%s\"" % [FIRST_NAMES[rng.randi() % FIRST_NAMES.size()], NICKNAMES[rng.randi() % NICKNAMES.size()]]}
	for key in ROLL_ORDER:
		person[key] = snappedf(rng.randf_range(LOW, HIGH), 0.01)
	return person


## `d` as a crew member, or {} when a save holds something that isn't one.
static func from_save(d: Variant) -> Dictionary:
	if not (d is Dictionary and d.get("name") is String and (d.get("task") in TASKS or d.get("task") in OLD_TASKS) and d.get("corner") in Districts.LIST):
		return {}
	if not d.get("raise_asked") is bool:
		return {}
	d = d.duplicate()
	for key in LATE_SKILLS:
		if not d.has(key):
			d[key] = LATE_DEFAULT
	for key in ["id", "seed", "wage", "record", "progress", "jailed_until", "days"] + SKILLS + TRAITS:
		if not (d.get(key) is float or d.get(key) is int):
			return {}
	var person := {id = int(d.id), seed = int(d.seed), wage = int(d.wage), record = int(d.record), name = String(d.name),
		task = String(OLD_TASKS.get(d.task, d.task)), corner = String(d.corner), progress = clampf(float(d.progress), 0.0, 1.0), jailed_until = int(d.jailed_until),
		days = int(d.days), raise_asked = d.raise_asked,
		benched_until = int(d.benched_until) if (d.get("benched_until") is float or d.get("benched_until") is int) else -1}
	for key in SKILLS + TRAITS:
		if d[key] < 0.0 or d[key] > 1.0:
			return {}
		# On the 0.01 grid they were drawn on: a save's JSON floats come back a hair off.
		person[key] = snappedf(float(d[key]), 0.01)
	return person
