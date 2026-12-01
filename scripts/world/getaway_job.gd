class_name GetawayJob
extends WorldJob
## Getaway driver for hire (Gigs "getaway"): a crew is about to come out of the corner store or the bank
## with the takings and needs wheels at the kerb. Asked for with G at the payphone, or answered when the
## payphone rings (the director's "getaway_call" card: F there while it's live, and a bonus on top).
## Get any car to the red ring at the kerb within PICKUP_S and stop: two armed men run out and get in
## (out of sight: the cars here have no passenger seats, so the job counts them). The alarm goes up,
## two stars and a chase. Lose the police and stop at the drop (a park, the second ring). The pay is
## cut by the car's damage, and halved for a drive over SLOW_S. A wreck before the drop, or leaving
## the crew in the car, blows it.
## The crew, the rings and the chase are this player's own (like their police); the gig itself is the
## host's (gig_start, gig_finish, gig_fail through Net.request_op). The payphone's F still takes a
## contract when no call is ringing. City only.

const GIG := "getaway"
## The director's card that rings the payphone.
const CARD := "getaway_call"
const PAYPHONE := "payphone"
## Where the crew comes out: Places fields.
const TARGETS := {"store": "the corner store", "bank": "the bank"}
## The crew's looks (Pedestrian seeds 900+).
const CREW_SEEDS: Array[int] = [903, 911]
## Real seconds to get a car to the pickup (a game minute is a real second: the plan's "10 game
## minutes" would be 10 s, too short to cross town).
const PICKUP_S := 100.0
## A drive from pickup to drop longer than this pays half at most.
const SLOW_S := 360.0
## Stopped in a car this near the pickup ring, the crew comes out.
const PICKUP_REACH := 8.0
const STOP_SPEED := 2.5
## A crew member this near the passenger door is in.
const BOARD_REACH := 1.8
## After this long running for the car a crew member is counted in anyway (stuck on a bin).
const BOARD_GIVE_UP_S := 10.0
## Driven off while they ran for the car: they wait at the ring this much longer.
const REWAIT_S := 30.0
const DROP_REACH := 12.0
## Out of the car and this far from it with the crew inside: they're gone.
const LEFT_BEHIND := 60.0
## Seconds an asked-for job waits on the host's answer before the ask is forgotten.
const PENDING_S := 5.0
const PICKUP_COLOUR := Color(1.0, 0.3, 0.2, 0.55)
const DROP_COLOUR := Color(0.3, 1.0, 0.45, 0.5)
const PICKUP_LABEL := "Getaway: pick up the crew"
const DROP_LABEL := "Getaway: get the crew to the drop"

enum Stage { IDLE, PICKUP, BOARDING, RUN }

var stage := Stage.IDLE
## Crew members in the car (2 when they're all in).
var aboard := 0
var _pending_s := 0.0
var _from := "store"
var _door := Vector3.ZERO
var _kerb := Vector3.ZERO
var _drop := Vector3.ZERO
var _crew: Array[Pedestrian] = []
var _car: Car
## PICKUP: seconds left; BOARDING: seconds the crew has been running; RUN: seconds since they got in.
var _clock_s := 0.0
var _due := -1
var _ring: MeshInstance3D
var _told_stars := false
var _abandon_sent := false
var _rng := RandomNumberGenerator.new()


func setup(game: Main) -> void:
	super(game)
	name = "GetawayJob"
	_rng.randomize()
	Objective.add_source(_objectives)


func spot(at: Vector3) -> String:
	if main.city != null and near(at, main.places.payphone):
		return PAYPHONE
	return ""


## F at the payphone: answer the ring when the call is for a driver, else take a contract (Main's own F).
func act(_spot_id := "") -> void:
	if _ringing() and stage == Stage.IDLE and _why_not() == "":
		main._say("Payphone: \"You drive? Good. Watch for the ring at the kerb, and don't be late.\"")
		_ask()
		return
	Net.request_op({op = "contract_take"})


## G at the payphone: ask around for driving work.
func second(_spot_id := "") -> bool:
	_ask()
	return true


## H at the payphone: the cargo truck (HijackJob), when one is on offer.
func third(_spot_id := "") -> bool:
	var hijack := _hijack()
	return hijack != null and hijack.payphone_third()


func prompt(_spot_id := "") -> String:
	var hijack := _hijack()
	var cargo := "" if hijack == null else hijack.payphone_prompt()
	return ("%s   %s" % [_prompt(), cargo]) if cargo != "" else _prompt()


## The registered HijackJob, or null.
func _hijack() -> HijackJob:
	for job: WorldJob in main.jobs:
		if job is HijackJob:
			return job as HijackJob
	return null


func _prompt() -> String:
	var contract: String = "F  Answer the payphone (a contract)" if main.view.get("contract", {}).is_empty() \
		else "The payphone: you've a job on (Tab: where)"
	if stage != Stage.IDLE:
		return "%s   (getaway under way)" % contract
	var why := _why_not()
	if why != "":
		return "%s   Driving work: %s" % [contract, why]
	if _ringing():
		return "F  Answer the ring: a crew needs a driver   G  The same"
	return "%s   G  Ask for driving work ($%d-%d)" % [contract, Gigs.LIST[GIG].pay_min, Gigs.LIST[GIG].pay_max]


func busy() -> bool:
	return stage != Stage.IDLE


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if main.city == null or view.get("ext", {}).get("gigs", {}).get("list", {}).get(GIG, {}).is_empty():
		return lines
	match stage:
		Stage.PICKUP, Stage.BOARDING:
			lines.append("Getaway: the crew comes out of %s; stop at the red ring by %s." % [TARGETS[_from], Main._clock(_due)])
		Stage.RUN:
			lines.append("Getaway: %d aboard. Lose the police, then stop at the green ring in %s." % [aboard,
				Districts.name_of(District.district_at(_drop))])
		_:
			var why := FareJob.gig_blocker(view, GIG)
			lines.append("Getaway driver: G at the payphone, $%d-%d dirty, and the heat that comes with it." % [
				Gigs.LIST[GIG].pay_min, Gigs.LIST[GIG].pay_max] if why == "" else "Getaway driver: %s" % why)
	return lines


func event_text(e: Dictionary) -> String:
	if e.get("gig", "") != GIG:
		return ""
	match e.get("ev", ""):
		"gig_started":
			return "A getaway job is on: a crew needs a car at the kerb (Tab)."
		"gig_done":
			return "Getaway done: the crew's clear and you're $%d up." % int(e.get("pay", 0))
		"gig_failed":
			return "The getaway crew stopped waiting: the job's off." if e.get("late", false) else "The getaway's blown: no pay."
	return ""


func _physics_process(delta: float) -> void:
	if main == null or main.view.is_empty() or main.city == null:
		return
	var active: String = main.view.get("ext", {}).get("gigs", {}).get("active", "")
	if _pending_s > 0.0:
		_pending_s -= delta
		if active == GIG and stage == Stage.IDLE:
			_pending_s = 0.0
			_begin()
	if stage != Stage.IDLE and active != GIG and _pending_s <= 0.0:
		# The host ended it (late, or a save loaded).
		_clear()
	match stage:
		Stage.IDLE:
			if active == GIG and _pending_s <= 0.0 and Net.role == Net.Role.OFFLINE and not _abandon_sent:
				# A save from mid-job: nobody is driving it any more.
				_abandon_sent = true
				Net.request_op({op = "gig_fail", gig = GIG})
			elif active != GIG:
				_abandon_sent = false
		Stage.PICKUP:
			_pickup(delta)
		Stage.BOARDING:
			_boarding(delta)
		Stage.RUN:
			_run(delta)


func _ask() -> void:
	if stage != Stage.IDLE:
		main._say("You're on a getaway already.")
		return
	if _pending_s > 0.0:
		return
	_pending_s = PENDING_S
	Net.request_op({op = "gig_start", gig = GIG})


## The host took the job: the crew waits inside, the ring is at the kerb outside.
func _begin() -> void:
	if main.places.drops.is_empty() or main.wanted == null:
		Net.request_op({op = "gig_fail", gig = GIG})
		return
	_from = TARGETS.keys()[_rng.randi() % TARGETS.size()]
	_door = main.places.get(_from)
	_kerb = _kerb_near(_door)
	_drop = main.places.drops[_rng.randi() % main.places.drops.size()]
	aboard = 0
	_told_stars = false
	_spawn_crew()
	stage = Stage.PICKUP
	_clock_s = PICKUP_S
	_due = int(main.view.get("minute", 0)) + int(PICKUP_S)
	_show_ring(_kerb, PICKUP_COLOUR, 2.5, 4.0)
	main._say("Getaway: a crew's inside %s. Get a car to the red ring at the kerb in %d s and stop." % [TARGETS[_from], int(PICKUP_S)])
	_track(PICKUP_LABEL)


func _pickup(delta: float) -> void:
	_clock_s -= delta
	if _clock_s <= 0.0:
		_fail("Too slow: the crew ran for it on foot. Nobody calls a late driver twice.")
		return
	if _crew_lost():
		return
	var car := main.seat.car
	if car == null or car.is_wrecked() or Main._flat(car.global_position, _kerb) > PICKUP_REACH \
			or absf(car.forward_speed()) >= STOP_SPEED:
		return
	_car = car
	stage = Stage.BOARDING
	_clock_s = 0.0
	main._say("Here they come. Hold it still.")


func _boarding(delta: float) -> void:
	if _crew_lost():
		return
	if main.seat.car != _car or not is_instance_valid(_car) or Main._flat(_car.global_position, _kerb) > PICKUP_REACH * 1.5:
		# The car left: they stop on the pavement and wait for it to come back.
		for ped in _crew:
			if is_instance_valid(ped):
				ped.beat = PackedVector3Array()
		stage = Stage.PICKUP
		_clock_s = REWAIT_S
		main._say("Where are you going? They'll wait at the ring %d s more." % int(REWAIT_S))
		return
	_clock_s += delta
	var door := _car.door_point(Car.RIGHT)
	for ped in _crew.duplicate():
		if not is_instance_valid(ped):
			_crew.erase(ped)
			continue
		ped.beat = PackedVector3Array([door])
		ped.flee_from(_door)
		if Main._flat(ped.global_position, door) <= BOARD_REACH or _clock_s >= BOARD_GIVE_UP_S:
			_crew.erase(ped)
			ped.queue_free()
			aboard += 1
			Sfx.at(&"door_close", door)
	if _crew.is_empty():
		_start_run()


## Everyone's in: the alarm goes off behind them and the police come.
func _start_run() -> void:
	stage = Stage.RUN
	_clock_s = 0.0
	_due = -1
	Sfx.at(CrimeSounds.ALARM, _door)
	# The heist inside is called in, and a guard took a beating: two stars.
	main.wanted.report(Wanted.Crime.ASSAULT)
	main.wanted.report(Wanted.Crime.ASSAULT_OFFICER)
	_show_ring(_drop, DROP_COLOUR, DROP_REACH * 0.6, 6.0)
	main._say("\"GO GO GO!\" The alarm's ringing. Lose the police, then the drop: the green ring in %s." % Districts.name_of(District.district_at(_drop)))
	_track(DROP_LABEL)


func _run(delta: float) -> void:
	_clock_s += delta
	if not is_instance_valid(_car) or _car.is_wrecked():
		_fail("The car's wrecked. The crew scatter on foot, and your cut goes with them.")
		return
	if main.seat.car != _car:
		if Main._flat(main.player.global_position, _car.global_position) > LEFT_BEHIND:
			_fail("You left the crew sitting in the car. They're gone, and so is your cut.")
		return
	if Main._flat(_car.global_position, _drop) > DROP_REACH:
		_told_stars = false
		return
	if main.wanted.stars > 0:
		if not _told_stars:
			_told_stars = true
			main._say("Crew: \"Not here, not with the police on us! Lose them!\"")
		return
	if absf(_car.forward_speed()) >= STOP_SPEED + 1.5:
		return
	var clean := 1.0 - 0.5 * (1.0 - clampf(_car.damage.health / 100.0, 0.0, 1.0))
	if _clock_s > SLOW_S:
		clean = minf(clean, 0.5)
	Net.request_op({op = "gig_finish", gig = GIG, clean = clean})
	main._say("The crew piles out and melts into the park.%s" % (" \"Took your time, didn't you.\"" if _clock_s > SLOW_S
		else " \"Clean work, driver.\"" if clean >= 0.9 else " \"Look at the state of this car.\""))
	_clear()


## A crew member shot down before they got in: the job's blown.
func _crew_lost() -> bool:
	for ped in _crew:
		if is_instance_valid(ped) and ped.is_dead():
			_fail("One of the crew is down on the pavement. The rest scatter: the job's blown.")
			return true
	return false


func _fail(why: String) -> void:
	Net.request_op({op = "gig_fail", gig = GIG})
	main._say(why)
	_clear()


func _clear() -> void:
	stage = Stage.IDLE
	_pending_s = 0.0
	for ped in _crew:
		if is_instance_valid(ped):
			ped.queue_free()
	_crew.clear()
	if _ring != null:
		_ring.queue_free()
		_ring = null
	_car = null
	_due = -1


func _spawn_crew() -> void:
	# A one-node walk graph at the shop's door: they stand till they're told to run.
	var walk := WalkGraph.new()
	walk.points.append(Vector2(_door.x, _door.z))
	walk.neighbours.append(PackedInt32Array([0]))
	var side: Vector3 = (_kerb - _door).cross(Vector3.UP).normalized() if Main._flat(_kerb, _door) > 0.5 else Vector3.RIGHT
	for i in CREW_SEEDS.size():
		var ped := Pedestrian.spawn(walk, 0, CREW_SEEDS[i])
		ped.name = "GetawayCrew%d" % i
		ped.hold = true
		ped.tough = false
		ped.onlooked = main.player
		ped.arm(&"pistol")
		add_child(ped)
		ped.global_position = _door + side * (i - 0.5) * 1.2 + Vector3(0, GroundBuilder.KERB_HEIGHT + 0.05, 0)
		_crew.append(ped)


## The kerb nearest `place` (the street in front of it), or the place itself.
func _kerb_near(place: Vector3) -> Vector3:
	var best := place
	var best_d := INF
	for at in FareJob.kerbs():
		var d := Main._flat(at, place)
		if d >= 2.0 and d < best_d:
			best = at
			best_d = d
	return best


## Whether the payphone is ringing for a driver (the director's card is live).
func _ringing() -> bool:
	return (main.view.get("opportunities", []) as Array).any(func(o: Dictionary) -> bool: return o.get("card", "") == CARD)


func _why_not() -> String:
	return FareJob.gig_blocker(main.view, GIG)


func _show_ring(at: Vector3, colour: Color, radius: float, height: float) -> void:
	if _ring != null:
		_ring.queue_free()
	_ring = FareJob.ring(colour, radius, height)
	add_child(_ring)
	_ring.global_position = at + Vector3(0, height / 2.0, 0)


func _objectives(_main: Main, _view: Dictionary) -> Array:
	match stage:
		Stage.PICKUP, Stage.BOARDING:
			return [{pos = _kerb, label = PICKUP_LABEL, kind = "job", due = _due}]
		Stage.RUN:
			return [{pos = _drop, label = DROP_LABEL, kind = "job", due = -1}]
	return []


func _track(label: String) -> void:
	if main.waypoint != null:
		main.waypoint.track_label(label)
