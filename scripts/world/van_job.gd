class_name VanJob
extends Node
## The armoured van heist in the world (milestone 11.3). The host keeps one money van driving the
## district's lanes, synced to guests like traffic. Prep "van_route": tail it, between TAIL_NEAR and
## TAIL_FAR, for TAIL_S without getting close for SPOTTED_S. Finale: damage it (bullets, rams) below
## STOP_HEALTH and the crew stops and runs; then F at its back doors for CRACK_S takes the cash, with
## two wanted stars. A wreck burns part of the take. Prep "getaway_car" is in Main (a stolen car
## parked by the garage).

const VAN := "MoneyVan"
const TAIL_NEAR := 15.0
const TAIL_FAR := 60.0
const TAIL_S := 60.0
const SPOTTED_S := 3.0
const STOP_HEALTH := 60.0
const CRACK_S := 8.0
const CRACK_REACH := 3.5
## How much of the take gets away from a burnt-out wreck.
const WRECK_CLEAN := 0.5
## The host looks for a van to put back on the road this often.
const RESPAWN_CHECK_S := 10.0

var main: Main
var tail_s := 0.0
var close_s := 0.0
## Seconds left cracking the back, or -1.
var crack_s := -1.0
var _check_s := 0.0


func setup(game: Main) -> void:
	main = game
	name = "VanJob"


func van() -> Car:
	return main.cars.get_node_or_null(VAN) as Car


## Whether F at the van is ours to handle.
func at_back_doors() -> bool:
	var v := van()
	return v != null and v.has_meta("stopped") and _flat(main.player.global_position, _back_of(v)) <= CRACK_REACH


## F at the stopped van's back: start cracking it, unless the job isn't ready.
func act() -> void:
	var blocker: String = main.view.get("heist_blockers", {}).get("van", "")
	if blocker != "":
		main._say(blocker)
		return
	crack_s = CRACK_S
	main._say("Cracking the back doors: stay with it.")
	HeistRoles.spawn_ally(main, main.view, "van")


func _physics_process(delta: float) -> void:
	if main == null or main.lanes == null:
		return
	if Net.is_host_or_offline() and main.sim != null:
		_host_tick(delta)
	var v := van()
	if v == null:
		return
	if main.view.get("van_next_prep", "") == "van_route" and v.has_meta("traffic"):
		_tail(v, delta)
	if crack_s >= 0.0:
		if not at_back_doors():
			crack_s = -1.0
			main._say("You left the van's doors.")
			return
		crack_s -= delta
		if crack_s <= 0.0:
			crack_s = -1.0
			Net.request_op({op = "heist_finish", heist = "van", clean = WRECK_CLEAN if v.is_wrecked() else 1.0})
			Sfx.at(CrimeSounds.ALARM, main.player.global_position)
			if main.wanted != null:
				main.wanted.report(Wanted.Crime.ASSAULT_OFFICER)


func _tail(v: Car, delta: float) -> void:
	var d := _flat(main.player.global_position, v.global_position)
	if d < TAIL_NEAR:
		close_s += delta
		if close_s >= SPOTTED_S:
			close_s = 0.0
			tail_s = 0.0
			main._say("The van's crew made you. Drop back and start over.")
		return
	close_s = 0.0
	if d <= TAIL_FAR:
		tail_s += delta
		if tail_s >= TAIL_S:
			tail_s = 0.0
			Net.request_op({op = "heist_prep", heist = "van", prep = "van_route"})


## Host: stop a van hurt badly enough, and put a new one on the road once the target is open again.
func _host_tick(delta: float) -> void:
	var v := van()
	if v != null and v.has_meta("traffic") and (v.damage.health < STOP_HEALTH or v.is_wrecked()):
		main._emit({ev = "van_stopped"})
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = RESPAWN_CHECK_S
	if van() == null and main.sim.state.day() >= main.sim.state.heists.get("van", {ready_day = 0}).ready_day:
		spawn()


## Host: the van on a random lane in the city (not out on the island's country roads), driven like traffic.
func spawn() -> void:
	var city := District.city_lanes(main.lanes.lanes)
	var lane := city[main._rng.randi() % city.size()] if not city.is_empty() else main._rng.randi() % main.lanes.lanes.size()
	var info: Dictionary = main.lanes.lanes[lane]
	var at: Vector2 = info.points[info.points.size() / 2]
	main._emit({ev = "spawn", name = VAN, kind = &"van", seed = 777, slot = -1, stolen = false, sim_id = -1, parts_off = 0,
		hacked = false, revinned = false, driven_by_town = true, armoured = true,
		xform = Transform3D(Basis(Vector3.UP, atan2(-info.dir.x, -info.dir.y)), Vector3(at.x, WorldBuilder.PARKED_DROP, at.y))})
	TrafficDriver.attach(van(), main.lanes, lane, 777, main.population.junction_locks, BodyMesh.build(777))


## Every player: the van's crew bail out and it stands where it stopped.
func stopped() -> void:
	var v := van()
	if v == null:
		return
	v.set_meta("stopped", true)
	main._take_from_town(v)
	v.freeze = false
	main._say("The van's stopped and the crew ran. Its back doors: F, and hold on there.")


## Done: the van goes (the host removes it); the next one comes after the cooldown.
func taken() -> void:
	crack_s = -1.0


static func _back_of(v: Car) -> Vector3:
	return v.global_position + v.global_basis.z * (v.spec.body.z / 2.0 + 0.8)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
