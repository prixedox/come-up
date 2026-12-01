class_name Hints
extends RefCounted
## The first hour (plans/18-full-game-pass.md, onboarding): the opening card on a new game, with the
## shark's and the fixer's first messages and the fixer tracked as the objective until the first job is
## taken, then a tip the first time each of HintsState.TEXTS comes up. Every EVERY_S it checks the view
## (and this player's world) against each unseen tip's trigger, shows the first that fits with
## Main._say and asks the host to mark it seen (hint_seen), which puts it in the inbox from "Tip".
## The seen set is the save's (HintsState), so co-op players share it. The "Tutorial hints" setting
## ([comeup] hints in the settings file, on by default; the pause menu's toggle) turns the tips off.

## The settings file's section and key for the toggle.
const SECTION := "comeup"
const KEY := "hints"
## Seconds between checks, and the quiet after a tip so the next doesn't bury it.
const EVERY_S := 0.5
const GAP_S := 8.0
## A parked car this close (m) brings up the lock tip.
const LOCK_REACH := 3.0
## Night, for the night tip: from this hour to MORNING.
const NIGHT_FROM := 21
const MORNING := 5
## The objective that points a new player at the fixer.
const FIXER_LABEL := "See the fixer"

## Whether tips are shown: the settings file's toggle, read by PauseMenu.setup.
static var enabled := true

var main: Main
var _s := 0.0
## Tips this player asked the host to mark seen, before the view says so.
var _asked := {}


func setup(game: Main) -> void:
	main = game
	Objective.add_source(_fixer_lead)


## The toggle as `path` keeps it; on when the file or the value is missing.
static func load_enabled(path: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return true
	var v: Variant = cfg.get_value(SECTION, KEY, true)
	return v if v is bool else true


## Writes the toggle into `path`, keeping every other section (Settings.save rewrites the file
## without it, so this runs after each Settings.save).
static func save_enabled(path: String, on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, KEY, on)
	var err := cfg.save(path)
	if err != OK:
		push_error("Hints: could not save %s: %s" % [path, error_string(err)])


## The opening card's three lines: the debt, the week the shark gave and the fixer's work.
static func intro_lines(debt: int, due: int, due_day: int, fixer_district: String) -> Array[String]:
	return [
		"You owe the loan shark $%d, and he wants $%d of it by day %d." % [debt, due, due_day],
		"He gave you a week. After that his men come looking, every week, till it's paid.",
		"The fixer in %s has work for someone with nothing to lose. Follow the marker (T picks another)." % fixer_district,
	]


## Host, on a new game: the opening card, the shark's and the fixer's first messages, and the fixer
## tracked.
func intro() -> void:
	var v := main.view
	var where := Districts.name_of(main.district_of(main.places.fixer))
	SummaryPanel.open(main.overlay, SummaryPanel.intro(intro_lines(int(v.get("debt", 0)), int(v.get("due", 0)), int(v.get("due_day", 7)), where)))
	main._log("Shark", "Shark: $%d, kid. $%d of it by day %d, and the same every week after, or my boys come round." % [
		int(v.get("debt", 0)), int(v.get("due", 0)), int(v.get("due_day", 7))])
	main._log("Fixer", "Fixer: Come see me, I'm in %s, under the FIXER sign. I've got work if you want it." % where)
	main.waypoint.track_label(FIXER_LABEL)


## Every frame (Main._physics_process): the next tip, every EVERY_S.
func tick(delta: float) -> void:
	_s -= delta
	if _s > 0.0:
		return
	_s = EVERY_S
	if not enabled or main.view.is_empty() or main.player == null or not main.save_path in Title.SLOTS:
		return
	for id: String in HintsState.TEXTS:
		if _asked.has(id) or HintsState.seen_in(main.view, id) or not triggered(id):
			continue
		_asked[id] = true
		main._say("Tip: %s" % HintsState.TEXTS[id])
		Sfx.ui(&"click")
		Net.request_op({op = "hint_seen", id = id})
		_s = GAP_S
		return


## Whether tip `id`'s moment has come for this player.
func triggered(id: String) -> bool:
	var v := main.view
	match id:
		"locked_car":
			return main.seat.car == null and _parked_car_near()
		"stolen_car":
			return int(v.get("stolen", 0)) > 0
		"part_off":
			return int(v.get("parts", 0)) > 0
		"heat":
			return int(v.get("heat", 0)) > 0
		"wanted":
			return main.wanted != null and main.wanted.stars > 0
		"night":
			var hour := posmod(int(v.get("minute", 0)), int(GameClock.DAY)) / 60
			return hour >= NIGHT_FROM or hour < MORNING
		"fake_cash":
			return int(v.get("fake_cash", 0)) > 0
		"flat":
			return bool(v.get("has_flat", false))
		"crew_hire":
			return not (v.get("crew", []) as Array).is_empty()
		"heist_ready":
			var next: Dictionary = v.get("heist_next", {})
			var blockers: Dictionary = v.get("heist_blockers", {})
			return next.keys().any(func(h: String) -> bool: return next[h] == "" and String(blockers.get(h, "x")) == "")
		"contract":
			return not (v.get("contract", {}) as Dictionary).is_empty()
		"raid_coming":
			return not (v.get("raid", {}) as Dictionary).is_empty()
		"territory":
			var held: Dictionary = v.get("territory", {})
			return held.values().any(func(t: Dictionary) -> bool: return int(t.get("crew", 0)) >= Empire.HOLD)
		"rank_up":
			return int(v.get("rank", 0)) >= 1
	return false


## A parked car, still locked to everyone, within LOCK_REACH of the player.
func _parked_car_near() -> bool:
	var at := main.player.global_position
	for car: Node in main.cars.get_children():
		if not car is Car or car.has_meta("stolen") or car.has_meta("traffic") or car.has_meta("unlocked") or car.has_meta("armoured"):
			continue
		if Main._flat(at, (car as Car).global_position) <= LOCK_REACH:
			return true
	return false


## Objective source: the fixer, until the first job is taken.
func _fixer_lead(game: Main, view: Dictionary) -> Array:
	if int(view.get("jobs_done", 1)) > 0 or bool(view.get("job_active", false)) or bool(view.get("layer_won", false)):
		return []
	return [{pos = game.places.fixer, label = FIXER_LABEL, kind = "job", due = -1}]
