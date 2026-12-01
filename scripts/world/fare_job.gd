class_name FareJob
extends WorldJob
## Hot fares (Gigs "fare"): someone at a kerb who needs to be somewhere else, fast and with no
## questions. G at the race organiser's mark asks for one; with the taxi firm owned, sitting in the
## firm's own car (a sedan the host parks by the car wash) puts you on shift and the dispatcher sends
## fares as they come. The fare waits at a random kerb in a yellow ring: F beside them (or pulling up
## next to them) seats them, out of sight like every passenger here. Drive them to the ring at a kerb in
## another part of town. Each fare comes with one wish from FARE_MODS that pays more when it's met.
## In the firm's car the pay goes through the firm's books: clean cash.
## The fare, its ring and a tail are this player's own (like their police); the gig itself is the
## host's (gig_start, gig_finish, gig_fail through Net.request_op). City only.

const GIG := "fare"
## Main's race organiser mark: G there asks for a fare, F still stakes a race.
const ORGANISER := "organiser"
## The waiting fare: F beside them seats them.
const FARE := "fare"
## Mod id -> {weight, mult (the pay's multiplier when the wish is met), wish (what the fare says)}.
## timed: there under TIMED_S. careful: the car loses under CAREFUL_DROP health. tailed: a car follows
## from the pickup; lose it (over TAIL_LOSE_M away for TAIL_LOSE_S). plain: nothing asked.
const FARE_MODS := {
	"plain": {weight = 4, mult = 1.0, wish = "Just get me there."},
	"timed": {weight = 3, mult = 1.5, wish = "I'm late. Under 90 seconds and you get half again."},
	"careful": {weight = 3, mult = 1.4, wish = "Easy on the bumps, I've something fragile on me. Keep the car in one piece."},
	"tailed": {weight = 2, mult = 1.8, wish = "Someone's following me. Lose them and I'll make it worth your while."},
}
const TIMED_S := 90.0
## Car health (0-100) a careful fare forgives.
const CAREFUL_DROP := 10.0
const TAIL_LOSE_M := 120.0
const TAIL_LOSE_S := 20.0
## The tail starts this far behind and gives up when wrecked or below this health.
const TAIL_START := Vector2(25.0, 60.0)
const TAIL_GIVE_UP_HEALTH := 40.0
const TAIL_KIND := &"sedan"
## A fare waits this long (real seconds) at the kerb before they find another ride.
const WAIT_S := 120.0
## Where the fare is picked from: this far (m) from the player when they ask.
const PICKUP_RANGE := Vector2(60.0, 250.0)
## The drop: in another district, at least this far from the pickup.
const DROP_MIN := 150.0
## F at the fare: they get into the car you came in, if it stands this near.
const CAR_NEAR := 14.0
## Pulling up within this of a waiting fare (and nearly stopped) lets them in without leaving the seat.
const PULL_UP := 6.0
const STOP_SPEED := 2.5
const DROP_REACH := 9.0
## Left the car this far behind with the fare in it: they get out and walk.
const LEFT_BEHIND := 60.0
## Seconds an asked-for fare waits on the host's answer before the ask is forgotten.
const PENDING_S := 5.0
## The taxi firm's car: a name every player knows it by (a late joiner gets it in the snapshot).
const FIRM_CAR := "FirmTaxi"
const FIRM_KIND := &"sedan"
const FIRM_SEED := 5150
## Host: how often the firm's car is checked on (bought, gone, wrecked and abandoned).
const FIRM_CHECK_S := 5.0
## Room (m) the firm's car needs from every other car where it is parked.
const FIRM_ROOM := 6.0
## In the firm's car, the dispatcher sends a fare this long after the last one.
const DISPATCH_S := 6.0
const WAIT_COLOUR := Color(1.0, 0.85, 0.1, 0.6)
const DROP_COLOUR := Color(1.0, 0.75, 0.1, 0.55)
const WAIT_LABEL := "Pick up your fare"
const DROP_LABEL := "Drop your fare"

enum Stage { IDLE, WAIT, RIDE }

## Every kerb spot of the city (District's pavement spots at the road's edge), built once.
static var _kerbs: Array[Vector3] = []

var stage := Stage.IDLE
## The fare's wish, a FARE_MODS key.
var mod := "plain"
var _pending_s := 0.0
var _pickup := Vector3.ZERO
var _drop := Vector3.ZERO
var _passenger: Pedestrian
var _car: Car
var _last_car: Car
var _health_at_pickup := 100.0
## WAIT: seconds left; RIDE: seconds since the fare got in.
var _clock_s := 0.0
var _due := -1
var _tail: Car
var _tail_far_s := 0.0
var _tail_stuck_s := 0.0
var _tail_reverse_s := 0.0
var _lost_tail := false
var _ring: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _firm_check_s := 0.0
var _dispatch_s := DISPATCH_S
var _told_drop_stop := false
var _abandon_sent := false


func setup(game: Main) -> void:
	super(game)
	name = "FareJob"
	_rng.randomize()
	Objective.add_source(_objectives)


func spot(at: Vector3) -> String:
	if main.city == null:
		return ""
	if stage == Stage.WAIT and is_instance_valid(_passenger) and Main._flat(at, _passenger.global_position) <= 2.5:
		return FARE
	if near(at, main.places.race):
		return ORGANISER
	return ""


func act(spot_id := "") -> void:
	if spot_id == FARE:
		_board_on_foot()
		return
	# Main's own F at the organiser: stake a race.
	if main.race_job.racing():
		main._say("You're in a race already: the ring.")
	else:
		Net.request_op({op = "race_bet"})


func second(spot_id := "") -> bool:
	if spot_id != ORGANISER:
		return false
	_ask()
	return true


func prompt(spot_id := "") -> String:
	if spot_id == FARE:
		return "F  Let them in (the car you came in)"
	var g: String = "G  Take a hot fare ($%d-%d)" % [Gigs.LIST[GIG].pay_min, Gigs.LIST[GIG].pay_max] if _why_not() == "" \
		else "Fares: %s" % _why_not()
	if stage != Stage.IDLE:
		g = "Fares: you've one on"
	return "%s   %s" % [main.race_job.prompt(), g]


func busy() -> bool:
	return stage == Stage.RIDE


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var info := _info(view)
	if info.is_empty() or main.city == null:
		return lines
	match stage:
		Stage.WAIT:
			lines.append("Fare: waiting at the yellow ring till %s." % Main._clock(_due))
		Stage.RIDE:
			lines.append("Fare: to the ring in %s. They said: \"%s\"" % [Districts.name_of(District.district_at(_drop)), FARE_MODS[mod].wish])
		_:
			var why := _why_not(view)
			lines.append("Hot fares: G at the race organiser, $%d-%d." % [info.pay_min, info.pay_max] if why == ""
				else "Hot fares: %s" % why)
	if "taxi" in view.get("businesses", []):
		lines.append("Taxi firm: drive the firm's car (by the car wash) and the dispatcher sends fares; it pays clean.")
	return lines


func event_text(e: Dictionary) -> String:
	if e.get("gig", "") != GIG:
		return ""
	match e.get("ev", ""):
		"gig_started":
			return "A fare's waiting at a kerb (the yellow ring)."
		"gig_done":
			return "Fare paid: $%d%s." % [int(e.get("pay", 0)), ", clean, through the taxi firm's books" if e.get("clean_cash", false) else ""]
		"gig_failed":
			return "The fare gave up waiting and took the bus." if e.get("late", false) else "The fare's off: no pay."
	return ""


## Host: the taxi firm's car is never stolen (taking it is a shift, not a theft), and only a player sat
## in it gets a fare's pay in clean cash.
func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"steal", "hack":
			return op.get("car") == FIRM_CAR
		"gig_finish":
			if op.get("gig") == GIG and op.get("clean_pay", false):
				op.clean_pay = _car_of_peer(peer) == FIRM_CAR
	return false


func _physics_process(delta: float) -> void:
	if main == null or main.view.is_empty() or main.city == null:
		return
	if Net.is_host_or_offline() and main.sim != null:
		_firm_tick(delta)
	_mark_firm_car()
	if main.seat.car != null:
		_last_car = main.seat.car
	var gigs: Dictionary = main.view.get("ext", {}).get("gigs", {})
	var active: String = gigs.get("active", "")
	if _pending_s > 0.0:
		_pending_s -= delta
		if active == GIG and stage == Stage.IDLE:
			_pending_s = 0.0
			_begin()
	if stage != Stage.IDLE and active != GIG and _pending_s <= 0.0:
		# The host ended it (late, or a save loaded): nothing left to drive.
		_clear()
	match stage:
		Stage.IDLE:
			_dispatch(delta)
			if active == GIG and _pending_s <= 0.0 and Net.role == Net.Role.OFFLINE and not _abandon_sent:
				# A save from mid-fare: nobody is running it any more.
				_abandon_sent = true
				Net.request_op({op = "gig_fail", gig = GIG})
			elif active != GIG:
				_abandon_sent = false
		Stage.WAIT:
			_wait(delta)
		Stage.RIDE:
			_ride(delta)


## G at the organiser (or the dispatcher): ask the host for a fare.
func _ask() -> void:
	if stage != Stage.IDLE:
		main._say("You've a fare on already.")
		return
	if _pending_s > 0.0:
		return
	_pending_s = PENDING_S
	Net.request_op({op = "gig_start", gig = GIG})


## The host took the fare: someone's waiting at a kerb.
func _begin() -> void:
	var from := main.player.global_position
	_pickup = _pick_kerb(from, PICKUP_RANGE, "")
	if _pickup == Vector3.ZERO:
		Net.request_op({op = "gig_fail", gig = GIG})
		main._say("No fares about right now.")
		return
	mod = _roll_mod()
	stage = Stage.WAIT
	_clock_s = WAIT_S
	_due = int(main.view.get("minute", 0)) + int(WAIT_S)
	_told_drop_stop = false
	_spawn_passenger()
	_show_ring(_pickup, WAIT_COLOUR, 1.4, 0.3)
	main._say("Fare: someone at a kerb in %s needs a ride (the yellow ring). Pull up beside them, or F next to them." % Districts.name_of(District.district_at(_pickup)))
	_track(WAIT_LABEL)


func _wait(delta: float) -> void:
	_clock_s -= delta
	if _clock_s <= 0.0 or not is_instance_valid(_passenger) or _passenger.is_dead():
		_fail("Your fare gave up waiting.")
		return
	var car := main.seat.car
	if car != null and Main._flat(car.global_position, _passenger.global_position) <= PULL_UP and absf(car.forward_speed()) < STOP_SPEED:
		_board(car)


## F next to the fare: they get into the car the player came in, if it's near.
func _board_on_foot() -> void:
	if not is_instance_valid(_last_car) or _last_car.is_wrecked() \
			or Main._flat(_last_car.global_position, main.player.global_position) > CAR_NEAR:
		main._say("Fare: \"You're walking? I said a ride.\" Get a car and pull up.")
		return
	_board(_last_car)


func _board(car: Car) -> void:
	_car = car
	_health_at_pickup = car.damage.health
	if is_instance_valid(_passenger):
		_passenger.queue_free()
	_passenger = null
	_drop = _pick_kerb(_pickup, Vector2(DROP_MIN, 1.0e6), District.district_at(_pickup))
	if _drop == Vector3.ZERO:
		_drop = _pick_kerb(_pickup, Vector2(DROP_MIN, 1.0e6), "")
	stage = Stage.RIDE
	_clock_s = 0.0
	_due = -1
	_lost_tail = false
	_tail_far_s = 0.0
	_show_ring(_drop, DROP_COLOUR, DROP_REACH * 0.6, 6.0)
	Sfx.at(&"door_close", car.global_position)
	main._say("Fare: \"%s\" They want %s (the ring). %s" % [FARE_MODS[mod].wish, Districts.name_of(District.district_at(_drop)),
		"The firm's car: this one goes on the books." if car.name == FIRM_CAR else ""])
	if mod == "tailed":
		_spawn_tail()
	_track(DROP_LABEL)


func _ride(delta: float) -> void:
	_clock_s += delta
	if not is_instance_valid(_car) or _car.is_wrecked():
		_fail("The car's wrecked: your fare limps off without paying.")
		return
	_drive_tail(delta)
	if main.seat.car != _car:
		if Main._flat(main.player.global_position, _car.global_position) > LEFT_BEHIND:
			_fail("You left your fare sitting in the car: they got out and walked.")
		return
	if Main._flat(_car.global_position, _drop) > DROP_REACH:
		_told_drop_stop = false
		return
	if absf(_car.forward_speed()) >= STOP_SPEED + 1.5:
		if not _told_drop_stop:
			_told_drop_stop = true
			main._say("Fare: \"Here! Stop here!\"")
		return
	var mult := 1.0
	var met := false
	match mod:
		"timed":
			met = _clock_s <= TIMED_S
		"careful":
			met = _health_at_pickup - _car.damage.health < CAREFUL_DROP
		"tailed":
			met = _lost_tail
	if met:
		mult = float(FARE_MODS[mod].mult)
	var words := "Fare: \"Keep the change.\""
	if mod != "plain":
		words = "Fare: \"Nicely done, that's extra.\"" if met else "Fare: \"Not what I asked for. Standard rate.\""
	Net.request_op({op = "gig_finish", gig = GIG, clean = 1.0, extra = {mult = mult, wish = mod, met = met},
		clean_pay = _car.name == FIRM_CAR})
	main._say(words)
	_clear()


func _fail(why: String) -> void:
	Net.request_op({op = "gig_fail", gig = GIG})
	main._say(why)
	_clear()


func _clear() -> void:
	stage = Stage.IDLE
	_pending_s = 0.0
	if is_instance_valid(_passenger):
		_passenger.queue_free()
	_passenger = null
	if is_instance_valid(_tail):
		_tail.queue_free()
	_tail = null
	if _ring != null:
		_ring.queue_free()
		_ring = null
	_car = null
	_due = -1
	_dispatch_s = DISPATCH_S


## On shift in the firm's car: the dispatcher sends the next fare once the last one is cold.
func _dispatch(delta: float) -> void:
	var car := main.seat.car
	if car == null or car.name != FIRM_CAR or _pending_s > 0.0:
		_dispatch_s = DISPATCH_S
		return
	_dispatch_s -= delta
	if _dispatch_s > 0.0:
		return
	_dispatch_s = DISPATCH_S
	if _why_not() == "":
		main._say("Dispatch: fare waiting, near you. Go get them.")
		_ask()


# --- the tail -------------------------------------------------------------------------------

## A car of this player's own world behind them, driven after their car till it's lost.
func _spawn_tail() -> void:
	var from := _car.global_position
	var behind := _car.global_basis.z
	if main.lanes == null:
		return
	var taken: Array[Vector3] = []
	var spots := main.lanes.open_spots(from, TAIL_START, taken, 0.0)
	var best := {}
	var best_dot := -INF
	for s: Dictionary in spots:
		var to: Vector3 = (s.at - from).normalized()
		var dot := to.dot(behind)
		if dot > best_dot:
			best_dot = dot
			best = s
	if best.is_empty():
		return
	var seed := 4300 + _rng.randi() % 100
	_tail = CarBuilder.build(TAIL_KIND, seed)
	if _tail == null:
		return
	_tail.name = "FareTail"
	add_child(_tail)
	var at: Vector3 = best.at
	var yaw := atan2(-(from.x - at.x), -(from.z - at.z))
	_tail.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, WorldBuilder.PARKED_DROP, 0))
	_tail.can_sleep = false
	_tail.occupied = true
	_tail.seat(BodyMesh.build(seed), Car.LEFT)
	_tail_far_s = 0.0
	_tail_stuck_s = 0.0
	_tail_reverse_s = 0.0
	main._say("A dark sedan pulled out behind you.")


func _drive_tail(delta: float) -> void:
	if not is_instance_valid(_tail):
		return
	if _tail.is_wrecked() or _tail.damage.health < TAIL_GIVE_UP_HEALTH:
		_tail_lost("The car behind is smoking on the kerb. Tail lost.")
		return
	var target: Vector3 = main.seat.car.global_position if main.seat.car != null else main.player.global_position
	var d := Main._flat(_tail.global_position, target)
	if d > TAIL_LOSE_M:
		_tail_far_s += delta
		if _tail_far_s >= TAIL_LOSE_S:
			_tail_lost("No sign of the sedan in the mirror. Tail lost.")
			return
	else:
		_tail_far_s = 0.0
	var steer := _tail.steer_to(Vector2(target.x, target.z))
	var want: float = 26.0 if d > 40.0 else 16.0 if d > 18.0 else 0.0 if d < 9.0 else 8.0
	if _tail_reverse_s > 0.0:
		_tail_reverse_s -= delta
		_tail.set_controls(0.0, 1.0, -steer, false)
		return
	if want > 3.0 and absf(_tail.forward_speed()) < 1.0:
		_tail_stuck_s += delta
		if _tail_stuck_s > 2.5:
			_tail_stuck_s = 0.0
			_tail_reverse_s = 1.5
	else:
		_tail_stuck_s = 0.0
	var pedals := _tail.pedals_for(want)
	_tail.set_controls(pedals.x, pedals.y, steer, false)


func _tail_lost(text: String) -> void:
	_lost_tail = true
	if is_instance_valid(_tail):
		_tail.queue_free()
	_tail = null
	main._say(text)


# --- the firm's car -------------------------------------------------------------------------

## Host: once the taxi firm is bought, its car stands by the car wash; a wreck left alone is replaced.
func _firm_tick(delta: float) -> void:
	_firm_check_s -= delta
	if _firm_check_s > 0.0:
		return
	_firm_check_s = FIRM_CHECK_S
	if not "taxi" in main.sim.state.businesses or main.lanes == null:
		return
	var car := main._find_car(FIRM_CAR)
	if car != null:
		if car.is_wrecked() and car != main.seat.car and car.get_parent() == main.cars and _nobody_near(car.global_position, 80.0):
			main._emit({ev = "removed", car = FIRM_CAR})
		return
	var at := _firm_spot()
	if at == Vector3.ZERO:
		return
	var lane: Dictionary = main.lanes.lanes[main.lanes.nearest_lane(Vector2(at.x, at.z))]
	var dir: Vector2 = lane.dir
	# The kerb spot is on the pavement's edge: the car stands on the road beside it.
	var kerb := Vector2(at.x, at.z)
	var nearest := kerb
	var nearest_d := INF
	for p: Vector2 in lane.points:
		if p.distance_to(kerb) < nearest_d:
			nearest = p
			nearest_d = p.distance_to(kerb)
	var inward := nearest - kerb
	inward -= dir.normalized() * inward.dot(dir.normalized())
	at += Vector3(inward.x, 0, inward.y).limit_length(1.8)
	main._emit({ev = "spawn", name = FIRM_CAR, kind = FIRM_KIND, seed = FIRM_SEED, slot = -1, stolen = false, sim_id = -1,
		parts_off = 0, hacked = false, revinned = false,
		xform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), at + Vector3(0, WorldBuilder.PARKED_DROP, 0))})


## The kerb nearest the car wash with room for the firm's car (no car within FIRM_ROOM m), or ZERO.
func _firm_spot() -> Vector3:
	var front := main.places.front
	var options := kerbs().filter(func(at: Vector3) -> bool: return Main._flat(at, front) >= 6.0 and Main._flat(at, front) <= 80.0)
	options.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Main._flat(a, front) < Main._flat(b, front))
	for at: Vector3 in options:
		var clear := true
		for car: Node in main.cars.get_children() + main.driven.get_children():
			if car is Node3D and Main._flat((car as Node3D).global_position, at) < FIRM_ROOM:
				clear = false
				break
		if clear:
			return at
	return Vector3.ZERO


## Every player: the firm's car opens without picking its lock and is never anyone's stolen car.
func _mark_firm_car() -> void:
	var car := main._find_car(FIRM_CAR)
	if car != null and not car.has_meta("firm"):
		car.set_meta("firm", true)
		car.set_meta("unlocked", true)


func _nobody_near(at: Vector3, reach: float) -> bool:
	if Main._flat(at, main.player.global_position) <= reach:
		return false
	for puppet: Dictionary in main.puppets.values():
		if Main._flat(at, (puppet.body as Node3D).global_position) <= reach:
			return false
	return true


## The car player `peer` sits in, by name ("" on foot).
func _car_of_peer(peer: int) -> String:
	if peer == 1 or peer == multiplayer.get_unique_id():
		return String(main.seat.car.name) if main.seat.car != null else ""
	return String(main.puppets.get(peer, {}).get("car", ""))


# --- helpers --------------------------------------------------------------------------------

func _spawn_passenger() -> void:
	var walk := WalkGraph.new()
	walk.points.append(Vector2(_pickup.x, _pickup.z))
	walk.neighbours.append(PackedInt32Array([0]))
	var seed := 2000 + _rng.randi() % 5000
	_passenger = Pedestrian.spawn(walk, 0, seed)
	_passenger.name = "FarePassenger"
	_passenger.hold = true
	_passenger.tough = false
	_passenger.onlooked = main.player
	add_child(_passenger)
	_passenger.global_position = _pickup + Vector3(0, GroundBuilder.KERB_HEIGHT + 0.05, 0)


func _roll_mod() -> String:
	var weights := PackedFloat32Array()
	for id: String in FARE_MODS:
		weights.append(float(FARE_MODS[id].weight))
	return FARE_MODS.keys()[_rng.rand_weighted(weights)]


## A random kerb `within` (min, max) metres of `from` (outside district `not_in` when set), or ZERO.
## `nearest` takes the nearest in range instead of a random one.
func _pick_kerb(from: Vector3, within: Vector2, not_in: String, nearest := false) -> Vector3:
	var fits: Array[Vector3] = []
	for at in kerbs():
		var d := Main._flat(at, from)
		if d < within.x or d > within.y or (not_in != "" and District.district_at(at) == not_in):
			continue
		fits.append(at)
	if fits.is_empty():
		return Vector3.ZERO
	if nearest:
		fits.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Main._flat(a, from) < Main._flat(b, from))
		return fits[0]
	return fits[_rng.randi() % fits.size()]


func _show_ring(at: Vector3, colour: Color, radius: float, height: float) -> void:
	if _ring != null:
		_ring.queue_free()
	_ring = ring(colour, radius, height)
	add_child(_ring)
	_ring.global_position = at + Vector3(0, height / 2.0, 0)


## The objective tracker's line for the fare under way.
func _objectives(_main: Main, _view: Dictionary) -> Array:
	match stage:
		Stage.WAIT:
			return [{pos = _pickup, label = WAIT_LABEL, kind = "job", due = _due}]
		Stage.RIDE:
			return [{pos = _drop, label = DROP_LABEL, kind = "job", due = -1}]
	return []


func _track(label: String) -> void:
	if main.waypoint != null:
		main.waypoint.track_label(label)


## The fare gig as the view has it ({} when the gigs block lacks it).
static func _info(view: Dictionary) -> Dictionary:
	return view.get("ext", {}).get("gigs", {}).get("list", {}).get(GIG, {})


## Why a fare can't be had now, from the view, or "".
func _why_not(view: Dictionary = {}) -> String:
	if view.is_empty():
		view = main.view
	return gig_blocker(view, GIG)


## Why gig `id` can't start, read from the view (the host's Gigs refuses the same), or "".
static func gig_blocker(view: Dictionary, id: String) -> String:
	var gigs: Dictionary = view.get("ext", {}).get("gigs", {})
	var info: Dictionary = gigs.get("list", {}).get(id, {})
	if info.is_empty() or info.get("open", false):
		return ""
	if gigs.get("active", "") != "":
		return "finish the %s first." % gigs.get("list", {}).get(gigs.active, {}).get("name", "gig under way").to_lower()
	if int(info.get("ready_at", 0)) > int(view.get("minute", 0)):
		return "nothing till %s." % Main._clock(int(info.ready_at))
	return str(Gigs.list().get(id, {}).get("needs_text", "not for you yet."))


## Every kerb spot of the city, built once.
static func kerbs() -> Array[Vector3]:
	if _kerbs.is_empty():
		_kerbs = District._pavement_spots(true)
	return _kerbs


## A see-through ring of `colour` like the race's checkpoints: a cylinder `radius` wide and `height` tall.
static func ring(colour: Color, radius: float, height: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	out.mesh = mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.name = "GigRing"
	return out
