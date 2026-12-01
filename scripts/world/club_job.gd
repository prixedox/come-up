class_name ClubJob
extends Node
## The club's counting room (milestone 11.6). Prep "disguise": F at the club by day buys a spare
## bouncer's jacket. Prep "keycard": the manager's car stands outside at night; steal it and the
## keycard is in the glovebox. Finale, at night: F at the club's back door and stay there DRILL_S
## while the drill eats the safe. Leaving stops it; a gun out or police on you while drilling
## brings the staff and the take drops to LOUD_CLEAN.

const MANAGER_CAR := "ManagerCar"
const DRILL_S := 25.0
const LOUD_CLEAN := 0.6
const CHECK_S := 5.0

var main: Main
## Seconds left on the drill, or -1.
var drill_s := -1.0
var loud := false
var _check_s := 0.0


func setup(game: Main) -> void:
	main = game
	name = "ClubJob"


func at_door() -> bool:
	return Main._flat(main.player.global_position, main.places.club) <= Places.REACH


func drilling() -> bool:
	return drill_s >= 0.0


func manager_car() -> Car:
	return main.cars.get_node_or_null(MANAGER_CAR) as Car


func act() -> void:
	var next: String = main.view.get("heist_next", {}).get("club", "")
	var night := ShipmentJob.is_night(main.view.minute)
	if next == "disguise":
		if night:
			main._say("The bouncers are on the door now. Come back by day for the jacket.")
		else:
			Net.request_op({op = "heist_prep", heist = "club", prep = "disguise"})
		return
	if next == "keycard":
		main._say("The manager's car stands outside at night: the keycard's in its glovebox.")
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("club", "")
	if blocker != "":
		main._say(blocker)
	elif not night:
		main._say("The counting room only fills after 20:00.")
	elif not drilling():
		drill_s = DRILL_S * HeistRoles.timer_mult(main.view)
		loud = false
		HeistRoles.spawn_ally(main, main.view, "club")
		main._say("In the jacket, through the back. The drill's on the safe: stay with it, keep the gun away.")


func prompt() -> String:
	match main.view.get("heist_next", {}).get("club", ""):
		"disguise":
			var price := Wardrobe.shown_prep_price(main.view, main.my_profile_id, "disguise", Heists.PREPS.disguise.price)
			return "F  Buy a bouncer's jacket ($%d)" % price if price > 0 else "F  Show them the bouncer's jacket you're wearing"
		"keycard": return "F  Ask about the counting room"
	return "Drilling: %d s" % ceili(drill_s) if drilling() else "F  Drill the counting room's safe"


func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	if drilling():
		_drill(delta)
	if main.sim != null and Net.is_host_or_offline():
		_host_tick(delta)


func _drill(delta: float) -> void:
	if not at_door():
		drill_s = -1.0
		main._say("You left the drill. The safe holds.")
		return
	if not loud and (main.arsenal.aiming or (main.wanted != null and main.wanted.stars > 0)):
		loud = true
		main._say("Staff saw you. Finish fast: the count's being hidden.")
		Sfx.at(CrimeSounds.ALARM, main.player.global_position)
		if main.wanted != null:
			main.wanted.report(Wanted.Crime.ASSAULT)
	drill_s -= delta
	if drill_s <= 0.0:
		drill_s = -1.0
		Net.request_op({op = "heist_finish", heist = "club", clean = LOUD_CLEAN if loud else 1.0})


## Host: the manager's car outside at night while the keycard is the next prep.
func _host_tick(delta: float) -> void:
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	if manager_car() == null and main.sim.next_prep("club") == "keycard" and ShipmentJob.is_night(main.sim.state.minute):
		spawn_manager_car()


func spawn_manager_car() -> void:
	main._emit({ev = "spawn", name = MANAGER_CAR, kind = &"exec", seed = 5150, slot = -1, stolen = false, sim_id = -1,
		parts_off = 0, hacked = false, revinned = false, manager = true,
		xform = Transform3D(Basis(Vector3.UP, PI / 2.0), main.places.club_car + Vector3(0, WorldBuilder.PARKED_DROP, 0))})
