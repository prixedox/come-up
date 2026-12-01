class_name TailJob
extends WorldJob
## Police tails on Dorn's crates. With the docks hot, a crate taken at Dorn's yard comes with plain
## clothes behind it (HustlerSim.contraband_pickup marks it tailed when HustlerConfig.tail_in_world is
## on, which Main sets for a world with streets). The host puts an unmarked dark grey sedan on a lane
## about TAIL_GAP behind the player who took the crate, driven by the engine's StoryDriver after a follow
## target this job moves onto that player every frame; it hangs back instead of ramming. Lose it (more
## than LOST_RANGE off for LOST_S, or its health under SHAKEN_HEALTH) and the host sends
## contraband_shaken; hand the crate over with it still on you and it is seized at the drop, with a
## wanted star for everyone standing there.

## Spawned cars are named TAIL + a number, so every player (a late joiner too) knows them by name.
const TAIL := "Tail"
const SEED := 4243
const PAINT := Color("2d3034")
## Where the sedan likes to sit behind its mark, and the lane points it may start from.
const TAIL_GAP := 30.0
const SPAWN_MIN := 25.0
const SPAWN_MAX := 80.0
## Closer than CLOSE it stops; out to PACE it matches the mark's speed; beyond that it floors it.
const CLOSE := 22.0
const PACE := 45.0
const CRUISE_MAX := 15.0
## How the tail is lost.
const LOST_RANGE := 120.0
const LOST_S := 20.0
const SHAKEN_HEALTH := 40.0
## A tail that's done stops where it is and goes once every player is this far from it.
const LEAVE_RANGE := 90.0
## Everyone this close to the drop when a tailed crate is seized there gets a wanted star.
const BUST_RANGE := 40.0
## The carrier is warned once on the way into the drop with the tail still on.
const DROP_WARN := 60.0

## Host: the sedan on the road now, or null; the node it follows; the peer it follows (1: the host).
var _car: Car
var _target: Node3D
var _peer := 1
var _lost_s := 0.0
## Host: the sedan has given up (lost, wrecked, taken, or the crate is gone).
var _retired := false
var _mark_speed := 0.0
var _mark_last := Vector3.INF
## This player has been told the drop is watched.
var _warned := false


func setup(game: Main) -> void:
	super(game)
	name = "TailJob"


func busy() -> bool:
	return tailed(main.view)


static func tailed(view: Dictionary) -> bool:
	return view.get("contraband", {}).get("tailed", false) == true


func phone_lines(view: Dictionary) -> Array[String]:
	if not tailed(view):
		return []
	return ["Tail: an unmarked grey sedan is on Dorn's load. Lose it (%d m off it for %d s, or wreck it) before the drop." % [
		roundi(LOST_RANGE), roundi(LOST_S)]]


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"crate_tailed":
			return "Dorn, low: \"Grey sedan's been sat by my gate all morning. It's on you now. Lose it before the drop, or don't go to the drop.\""
		"tail_shaken":
			return "No grey sedan in the mirrors. Dorn's load is clean again: get it to the drop."
		"crate_seized":
			var drops: Array[Vector3] = main.places.drops
			if not drops.is_empty():
				var at: Vector3 = drops[int(e.get("to", 0)) % drops.size()]
				main._emit({ev = "tail_bust", x = at.x, z = at.z})
			return "The grey sedan pulled up at the drop. Plain clothes: the load's gone, and they're after you."
	return ""


func on_net_event(e: Dictionary) -> bool:
	if e.get("ev", "") != "tail_bust":
		return false
	var at := Vector3(float(e.get("x", 0.0)), 0.0, float(e.get("z", 0.0)))
	if main.wanted != null and Main._flat(main.player.global_position, at) <= BUST_RANGE:
		main.wanted.report(Wanted.Crime.EVADING)
		Sfx.ui(&"sting_caught")
	return true


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	_paint_tails()
	_warn_at_drop()
	if Net.is_host_or_offline() and main.sim != null and main.lanes != null:
		_host_tick(delta)


## Every player: the tail's sedans in their dark grey, however they arrived (spawn, snapshot).
func _paint_tails() -> void:
	for car: Car in main.cars.get_children():
		if String(car.name).begins_with(TAIL) and not car.has_meta("tail_painted"):
			car.set_meta("tail_painted", true)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = PAINT
			mat.roughness = 0.35
			mat.metallic_specular = 0.7
			CarBuilder.apply_paint(car, mat)


func _warn_at_drop() -> void:
	if not tailed(main.view):
		_warned = false
		return
	if _warned or Main._flat(main.player.global_position, main._crate_drop()) > DROP_WARN:
		return
	_warned = true
	main._say("The grey sedan's still behind you. Hand the load over with it watching and they take it, and you.")


## --- host ---------------------------------------------------------------------------------------

func _host_tick(delta: float) -> void:
	var tail: bool = main.sim.state.contraband.get("tailed", false) == true
	if _car != null and not is_instance_valid(_car):
		_car = null
	if _car == null:
		if tail:
			_spawn()
		return
	if _retired:
		if _taken(_car):
			# The old sedan is a player's car now: a new tail gets a sedan of its own.
			_car = null
		elif tail or _all_far(_car.global_position, LEAVE_RANGE):
			main._emit({ev = "removed", car = String(_car.name)})
			_car = null
		return
	if not tail:
		_retire()
		return
	if _taken(_car):
		# A player pulled the plain clothes out of it: that's one way to lose them.
		Net.request_op({op = "contraband_shaken"})
		_retire()
		return
	if _car.is_wrecked() or _car.damage.health < SHAKEN_HEALTH:
		Net.request_op({op = "contraband_shaken"})
		_retire()
		return
	var mark := _mark()
	if mark == null:
		return
	var at := mark.global_position
	_target.global_position = at
	if _mark_last.is_finite() and delta > 0.0:
		_mark_speed = lerpf(_mark_speed, Main._flat(at, _mark_last) / delta, 0.1)
	_mark_last = at
	var d := Main._flat(_car.global_position, at)
	_pace(d)
	if d > LOST_RANGE:
		if _lost_s == 0.0:
			Net.tell(_peer, {ev = "done", text = "The grey sedan's out of your mirrors. Stay clear of it for %d s." % roundi(LOST_S)})
		_lost_s += delta
		if _lost_s >= LOST_S:
			Net.request_op({op = "contraband_shaken"})
			_retire()
	else:
		_lost_s = 0.0


## Hangs back: stops when close, keeps the mark's pace in the gap, catches up from further off.
func _pace(d: float) -> void:
	var driver := _car.get_node_or_null("StoryDriver") as StoryDriver
	if driver == null:
		return
	if d < CLOSE:
		driver.brain.cruise = 0.0
		driver.brain.junction_speed = 0.0
	elif d < PACE:
		driver.brain.cruise = clampf(_mark_speed + 1.0, 4.0, CRUISE_MAX)
		driver.brain.junction_speed = minf(driver.brain.cruise, StoryDriver.FLEE_JUNCTION)
	else:
		driver.brain.cruise = CRUISE_MAX
		driver.brain.junction_speed = StoryDriver.FLEE_JUNCTION


## The sedan on a lane behind the player nearest Dorn's yard (who took the crate), driven after them.
func _spawn() -> void:
	_peer = _nearest_peer(main.places.dorn)
	var mark := _mark()
	if mark == null:
		return
	var at := mark.global_position
	var heading: Vector3 = (mark as Car).linear_velocity if mark is Car else Vector3.ZERO
	var start := _start(at, heading)
	main._next_car += 1
	var car_name := "%s%d" % [TAIL, main._next_car]
	var from: Vector2 = start.at
	var dir: Vector2 = start.dir
	var xform := Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)),
		Vector3(from.x, main.lanes.height_at(from) + WorldBuilder.PARKED_DROP, from.y))
	main._emit({ev = "spawn", name = car_name, kind = &"sedan", seed = SEED, slot = -1, stolen = false, sim_id = -1,
		parts_off = 0, hacked = false, revinned = false, driven_by_town = true, xform = xform})
	_car = main.cars.get_node_or_null(car_name) as Car
	if _car == null:
		return
	# Moved like traffic (synced to guests, a carjacker can pull the driver out), but no townsperson's car.
	_car.set_meta("traffic", true)
	_car.seat(BodyMesh.build(SEED), Car.LEFT)
	if _target == null:
		_target = Node3D.new()
		_target.name = "TailTarget"
		main.add_child(_target)
	_target.global_position = at
	StoryDriver.chase(_car, main.lanes, _target)
	_retired = false
	_lost_s = 0.0
	_mark_speed = 0.0
	_mark_last = Vector3.INF


## A lane point SPAWN_MIN..SPAWN_MAX from `at`, near TAIL_GAP off and behind `heading` when it has one:
## {at: Vector2, dir: Vector2}.
func _start(at: Vector3, heading: Vector3) -> Dictionary:
	var here := Vector2(at.x, at.z)
	var flat := Vector2(heading.x, heading.z)
	var back: Vector2 = -flat.normalized() if flat.length() > 1.0 else Vector2.ZERO
	var best := {}
	var best_score := INF
	for info: Dictionary in main.lanes.lanes:
		var pts: PackedVector2Array = info.points
		for p: Vector2 in pts:
			var d := p.distance_to(here)
			if d < SPAWN_MIN or d > SPAWN_MAX:
				continue
			var score := absf(d - TAIL_GAP)
			if back != Vector2.ZERO:
				score += (1.0 - (p - here).normalized().dot(back)) * 15.0
			if score < best_score:
				best_score = score
				best = {at = p, dir = info.dir}
	if best.is_empty():
		var lane: Dictionary = main.lanes.lanes[main.lanes.nearest_lane(here)]
		best = {at = (lane.points as PackedVector2Array)[0], dir = lane.dir}
	return best


## The sedan stops where it is and its driver gives up.
func _retire() -> void:
	_retired = true
	_lost_s = 0.0
	if _car == null:
		return
	var driver := _car.get_node_or_null("StoryDriver")
	if driver != null:
		driver.queue_free()
	if not _taken(_car):
		_car.set_controls(0.0, 1.0, 0.0, true)


## A player has the sedan: in it, driving it, or it's on the books as stolen.
func _taken(car: Car) -> bool:
	return car.has_meta("stolen") or car.get_parent() != main.cars or car == main.seat.car


## What the tail follows: the followed player's car when they drive, else their body; the nearest player
## to the sedan when that player has gone.
func _mark() -> Node3D:
	var players := _players()
	if not players.has(_peer):
		_peer = _nearest_peer(_car.global_position if _car != null else main.places.dorn)
	return players.get(_peer) as Node3D


## peer id -> the node standing for that player now (1: this host).
func _players() -> Dictionary:
	var me: Node3D = main.player
	if main.seat.car != null:
		me = main.seat.car
	var out := {1: me}
	for peer: int in main.puppets:
		var puppet: Dictionary = main.puppets[peer]
		var car: Car = main._find_car(String(puppet.car)) if String(puppet.car) != "" else null
		out[peer] = car if car != null else puppet.body
	return out


func _nearest_peer(at: Vector3) -> int:
	var players := _players()
	var best := 1
	var best_d := INF
	for peer: int in players:
		var d := Main._flat((players[peer] as Node3D).global_position, at)
		if d < best_d:
			best_d = d
			best = peer
	return best


func _all_far(at: Vector3, range_m: float) -> bool:
	var players := _players()
	for peer: int in players:
		if Main._flat((players[peer] as Node3D).global_position, at) < range_m:
			return false
	return true
