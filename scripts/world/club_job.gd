class_name ClubJob
extends WorldJob
## The club's counting room (milestone 11.6, plans/18-full-game-pass.md jewel-club-finales). Prep
## "disguise": F at the club's door by day buys a spare bouncer's jacket. Prep "keycard": the manager's
## car stands outside at night; steal it and the keycard is in the glovebox. Finale, at night: in through
## the door (E) to the counting room, F at the safe against its back wall and stay there DRILL_S while
## the drill eats it. Leaving the safe stops it.
##
## Quiet (the plan's "quiet"): a StealthRun puts a staff man on his round of the room; in the jacket he
## sees less (DISGUISE_SIGHT), and a quiet takedown has his radio to answer. Being seen, a gun out or the
## police on you makes it loud. Loud (planned loud, or tripped): the alarm, a star, and BOUNCERS bouncers
## come through the door (HostEnemies group GROUP, tough, the host's, so every player fights the same
## men). The take drops to LOUD_CLEAN, or FOUGHT_CLEAN if every bouncer is down when the drill is through.
##
## The drill is the player's own; going loud, the bouncers and the staff man are the host's, and every
## player hears of them as {ev = "club_loud"} and {ev = "club_reset"}.

const MANAGER_CAR := "ManagerCar"
const DRILL_S := 25.0
const LOUD_CLEAN := 0.6
const FOUGHT_CLEAN := 0.85
const CHECK_S := 5.0
const GROUP := "club"
const BOUNCERS := 3
const BOUNCER_HEALTH := 130.0
## The bouncers' guns, one each: "" fights with his fists. (A bat needs the engine to arm a man with a
## melee weapon: docs/plans/8-engine-requests.md.)
const BOUNCER_WEAPONS: Array[String] = ["", "pistol", ""]
const BOUNCER_SEED := 7300
## The staff man's sight in the jacket: he takes you for one of theirs until you're close.
const DISGUISE_SIGHT := 0.7
## Host: seconds the room stands empty before the night's run, the bouncers and the noise are over.
const EMPTY_ROOM_S := 5.0
## How close (m, on the ground) to the safe's front the drill has to stay.
const SAFE_REACH := 1.8

## The counting room (Interiors "club", 12 x 9 m, its door on +Z), in the room's own coordinates.
## The safe stands against the middle of the back wall; the drill works from its front.
const SAFE_AT := Vector3(0, 0, -4.0)
const SAFE_SIZE := Vector3(1.2, 1.4, 0.9)
const DRILL_AT := Vector3(0, 0, -3.1)
## Where the bouncers come in: by the door.
const BOUNCER_AT: Array[Vector3] = [Vector3(-1.5, 0, 2.8), Vector3(0, 0, 3.0), Vector3(1.5, 0, 2.8)]
## The staff man's round of the room, and a second man's (the "extra guard" modifier) by the safe.
const STAFF_ROUND: Array[Vector3] = [Vector3(-4.5, 0, 1.8), Vector3(3.5, 0, 1.8), Vector3(3.5, 0, -2.0), Vector3(-1.5, 0, -2.0)]
const EXTRA_STAFF_ROUND: Array[Vector3] = [Vector3(4.5, 0, -3.6), Vector3(1.5, 0, -3.6)]
const STAFF_SEED := 7401

## Seconds left on the drill, or -1.
var drill_s := -1.0
## Gone loud tonight (every player's copy of the host's word).
var loud_on := false
## Bouncers put down since it went loud.
var downed := 0
var _check_s := 0.0
var _loud_asked := false
var _run: StealthRun
## Host: it went loud and the bouncers are out; the room's empty this long; bouncer waves so far.
var _tripped := false
var _empty_s := 0.0
var _wave := 0


func setup(game: Main) -> void:
	super(game)
	name = "ClubJob"
	_run = StealthRun.make(main, "club")
	_run.alarm.connect(_on_alarm)
	if main.enemies != null:
		main.enemies.downed.connect(_on_downed)


## At the club's street door (outside, not in the room under it).
func at_door() -> bool:
	return _at_door(main.player.global_position)


func drilling() -> bool:
	return drill_s >= 0.0


## A job going on in the counting room: the drill, or the noise after it went loud.
func heist_on() -> bool:
	return drilling() or loud_on or _run.active


func manager_car() -> Car:
	return main.cars.get_node_or_null(MANAGER_CAR) as Car


func busy() -> bool:
	return drilling() or ((loud_on or _run.active) and HeistRoom.me_in(main, "club"))


func spot(at: Vector3) -> String:
	if main.player == null or _run.spot(at) != "":
		return ""
	if main.interiors.room_at(at) == "club":
		return "safe" if _flat(at, _world(DRILL_AT)) <= SAFE_REACH else ""
	return "door" if _at_door(at) else ""


func act(spot_id := "") -> void:
	var next: String = main.view.get("heist_next", {}).get("club", "")
	var night := ShipmentJob.is_night(main.view.minute)
	if spot_id == "door":
		if next == "disguise":
			if night:
				main._say("The bouncers are on the door now. Come back by day for the jacket.")
			else:
				Net.request_op({op = "heist_prep", heist = "club", prep = "disguise"})
		elif next == "keycard":
			main._say("The manager's car stands outside at night: the keycard's in its glovebox.")
		else:
			main._say("The counting room's inside (E): the safe stands against its back wall.")
		return
	if spot_id != "safe" or drilling():
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("club", "")
	if blocker != "":
		main._say(blocker)
		return
	if not night:
		main._say("The counting room only fills after %02d:00." % (ShipmentJob.NIGHT_FROM / 60))
		return
	drill_s = DRILL_S * HeistRoles.timer_mult(main.view)
	HeistRoles.spawn_ally(main, main.view, "club")
	if HeistRoom.approach(main.view, "club") == "loud" and not loud_on:
		main._say("Drill on the safe, and no hiding it: the bouncers are coming. Hold the room till it's through.")
		_go_loud()
	elif loud_on:
		main._say("Drill on the safe. The bouncers know: hold the room till it's through.")
	else:
		main._say("In the jacket, at the safe. The drill's on: stay with it, keep the gun away, keep out of his eyes.")


func prompt(spot_id := "") -> String:
	if spot_id == "door":
		match main.view.get("heist_next", {}).get("club", ""):
			"disguise":
				var price := Wardrobe.shown_prep_price(main.view, main.my_profile_id, "disguise", Heists.PREPS.disguise.price)
				return "F  Buy a bouncer's jacket ($%d)" % price if price > 0 else "F  Show them the bouncer's jacket you're wearing"
			"keycard": return "F  Ask about the counting room"
		return "The club: the counting room's inside (E)"
	if spot_id != "safe":
		return ""
	if drilling():
		if loud_on:
			return "Drilling: %d s   bouncers down %d/%d (all down keeps the take at %d%%)" % [ceili(drill_s), downed, BOUNCERS, roundi(FOUGHT_CLEAN * 100)]
		return "Drilling: %d s" % ceili(drill_s)
	return "F  Drill the safe"


func phone_lines(view: Dictionary) -> Array[String]:
	if loud_on:
		return ["Club: it's loud. Bouncers down %d of %d: all of them down before the drill's through keeps %d%% of the take." % [
			downed, BOUNCERS, roundi(FOUGHT_CLEAN * 100)]]
	if HeistRoom.approach(view, "club") != "quiet":
		return []
	return ["Club, quiet: after %02d:00, in the jacket, through the door (E) and drill the safe at the back wall. A staff man walks the room: seen, and %d bouncers come." % [
		ShipmentJob.NIGHT_FROM / 60, BOUNCERS]]


func host_op(op: Dictionary, peer: int) -> bool:
	if op.get("op") != "club_loud":
		return false
	var at := HeistRoom.peer_pos(main, peer)
	if main.interiors.room_at(at) == "club" or _at_door(at):
		_trip_loud()
	return true


func on_net_event(e: Dictionary) -> bool:
	match e.get("ev"):
		"club_loud":
			loud_on = true
			downed = 0
			if HeistRoom.me_in(main, "club") or drilling():
				Sfx.at(CrimeSounds.ALARM, main.player.global_position)
				if main.wanted != null and main.wanted.stars == 0:
					main.wanted.report(Wanted.Crime.ASSAULT)
				main._say("The staff know. Bouncers through the door: put them all down before the drill's through and the take holds.")
			return true
		"club_reset":
			loud_on = false
			downed = 0
			_loud_asked = false
			return true
	return false


func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	if drilling():
		_drill(delta)
	if main.sim != null and Net.is_host_or_offline():
		_host_tick(delta)
		_host_room(delta)


func _drill(delta: float) -> void:
	var at := main.player.global_position
	if main.interiors.room_at(at) != "club" or _flat(at, _world(DRILL_AT)) > SAFE_REACH + 0.5:
		drill_s = -1.0
		main._say("You left the drill. The safe holds.")
		return
	if not loud_on and (main.arsenal.aiming or (main.wanted != null and main.wanted.stars > 0)):
		_go_loud()
	drill_s -= delta
	if drill_s <= 0.0:
		drill_s = -1.0
		Net.request_op({op = "heist_finish", heist = "club", clean = _clean()})


## The share of the count still there: all of it on a quiet night; loud, more if the bouncers are down.
func _clean() -> float:
	if not loud_on:
		return 1.0
	return FOUGHT_CLEAN if downed >= BOUNCERS else LOUD_CLEAN


## Asks the host to make it loud (once, till it answers).
func _go_loud() -> void:
	if _loud_asked or loud_on:
		return
	_loud_asked = true
	Net.request_op({op = "club_loud"})


func _on_alarm(_reason: String) -> void:
	if Net.is_host_or_offline():
		_trip_loud()


func _on_downed(_id: String, group: String, _by_peer: int) -> void:
	if group != GROUP or not loud_on:
		return
	downed += 1
	if downed >= BOUNCERS and (drilling() or HeistRoom.me_in(main, "club")):
		main._say("The bouncers are down. Nobody's hiding the count now.")


# --- host ----------------------------------------------------------------------------------

## Host: the manager's car outside at night while the keycard is the next prep.
func _host_tick(delta: float) -> void:
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	if manager_car() == null and main.sim.next_prep("club") == "keycard" and ShipmentJob.is_night(main.sim.state.minute):
		spawn_manager_car()


## Host: the staff man's run starts when someone's in the room on a quiet night; it all ends when the
## room has stood empty a while, and the run once the job's done.
func _host_room(delta: float) -> void:
	var blocker: String = main.view.get("heist_blockers", {}).get("club", "")
	if HeistRoom.anyone_in(main, "club"):
		_empty_s = 0.0
		if not _run.active and not _tripped and blocker == "" and HeistRoom.approach(main.view, "club") == "quiet" \
				and ShipmentJob.is_night(int(main.view.get("minute", 0))):
			_start_quiet()
		elif _run.active and blocker != "" and not _run.alarmed:
			# The safe's done (or the night's off): the staff man's round is no longer anyone's problem.
			_run.stop()
		return
	_empty_s += delta
	if _empty_s >= EMPTY_ROOM_S and (_run.active or _tripped or loud_on):
		_end_night()


func _start_quiet() -> void:
	var guards: Array = [{seed = STAFF_SEED, route = _world_list(STAFF_ROUND)}]
	if HeistPlans.extra_guards(main.view, "club") > 0:
		guards.append({seed = STAFF_SEED + 1, route = _world_list(EXTRA_STAFF_ROUND)})
	_run.sight_mult = DISGUISE_SIGHT
	_run.start({guards = guards, cameras = []})
	main._emit({ev = "done", text = "A staff man walks the counting room. In the jacket he takes you for one of theirs from afar, not up close: keep out of his eyes, or put him down quietly and answer his radio."})


## Host: it's loud: the alarm on the run, and the bouncers through the door.
func _trip_loud() -> void:
	if _tripped:
		return
	_tripped = true
	if _run.active and not _run.alarmed:
		_run.raise_alarm("seen")
	if main.enemies != null:
		_wave += 1
		for i in BOUNCERS:
			var man := main.enemies.spawn({id = "club:%d:%d" % [_wave, i], seed = BOUNCER_SEED + i * 17 + _wave,
				at = _world(BOUNCER_AT[i]) + Vector3(0, 0.05, 0), weapon = BOUNCER_WEAPONS[i], tough = true,
				health = BOUNCER_HEALTH, group = GROUP})
			if man != null:
				main.enemies.engage(man)
	main._emit({ev = "club_loud"})


func _end_night() -> void:
	if _run.active:
		_run.stop()
	if main.enemies != null:
		main.enemies.clear(GROUP)
	_tripped = false
	main._emit({ev = "club_reset"})


func spawn_manager_car() -> void:
	main._emit({ev = "spawn", name = MANAGER_CAR, kind = &"exec", seed = 5150, slot = -1, stolen = false, sim_id = -1,
		parts_off = 0, hacked = false, revinned = false, manager = true,
		xform = Transform3D(Basis(Vector3.UP, PI / 2.0), main.places.club_car + Vector3(0, WorldBuilder.PARKED_DROP, 0))})


# --- the room ------------------------------------------------------------------------------

func _at_door(at: Vector3) -> bool:
	return at.y > main.places.club.y - Interiors.DEPTH / 2.0 and near(at, main.places.club)


## A point of the counting room in the world.
func _world(local: Vector3) -> Vector3:
	return main.interiors.room("club").global_position + local


func _world_list(points: Array[Vector3]) -> Array:
	var out: Array = []
	for p in points:
		out.append(_world(p))
	return out


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
