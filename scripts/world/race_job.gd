class_name RaceJob
extends Node
## Street races against the clock (illegal racket): F at the organiser's mark on the main road stakes
## the bet (HustlerSim.race_bet). Then get a car to the start line: the clock starts at the first
## checkpoint and runs round Old Town's block, the main road, the avenue, the north side street and back.
## Under TARGET_S at the finish wins twice the stake (race_won); slower, or out of the car, loses it.
## Only in the city: the greybox has no streets to race.

## Checkpoints in order, on the streets' middles; the first is the start line, the last the finish.
const ROUTE: Array[Vector2] = [Vector2(District.OX + 190, District.OZ + 200), Vector2(District.OX + 316, District.OZ + 200),
	Vector2(District.OX + 320, District.OZ + 84), Vector2(District.OX + 84, District.OZ + 80), Vector2(District.OX + 80, District.OZ + 196),
	Vector2(District.OX + 190, District.OZ + 200)]
## The grid's round is about this long; another map's round (route()) gets the same pace.
const ROUTE_M := 704.0
const REACH := 9.0
const TARGET_S := 62.0
## A booked race not started within this is called off (the stake is lost).
const SHOW_UP_S := 90.0
const RING_COLOUR := Color(1.0, 0.75, 0.1, 0.55)

var main: Main
## -1: no race booked; 0..: index of the checkpoint to reach next.
var next := -1
var clock_s := 0.0
var _wait_s := 0.0
var _ring: MeshInstance3D


func setup(game: Main) -> void:
	main = game
	name = "RaceJob"


func racing() -> bool:
	return next >= 0


## The host took the stake: the race is on for this player.
func begin() -> void:
	next = 0
	clock_s = 0.0
	_wait_s = 0.0
	_show_ring()
	main._say("Race booked. Get a car to the start line (the ring) within %d s. Beat %s s round the block." % [SHOW_UP_S, Skills.num(target_s())])


func _physics_process(delta: float) -> void:
	if next < 0:
		return
	if next == 0:
		_wait_s += delta
		if _wait_s > SHOW_UP_S:
			_end("You never showed. The stake's gone.")
			return
	else:
		clock_s += delta
		if main.seat.car == null:
			_end("Out of the car: race lost, and the stake with it.")
			return
	var car := main.seat.car
	if car == null or Main._flat(car.global_position, _at(next)) > REACH:
		return
	next += 1
	if next == route().size():
		if clock_s <= target_s():
			Net.request_op({op = "race_won"})
			_end("")
		else:
			_end("%.1f s: too slow, the stake's gone." % clock_s)
		return
	_show_ring()


## The time to beat: TARGET_S, plus this player's driving skill (Skills.race_bonus_s).
func target_s() -> float:
	return TARGET_S * route_m() / ROUTE_M + Skills.race_bonus_s(SkillEffects.my_level(main, "driving"))


## The checkpoints: ROUTE, or the test map's loop (SliceMap.race_route).
static func route() -> Array[Vector2]:
	return SliceMap.race_route() if District.slice else ROUTE


static func route_m() -> float:
	var r := route()
	var m := 0.0
	for i in r.size() - 1:
		m += r[i].distance_to(r[i + 1])
	return m


func _end(message: String) -> void:
	next = -1
	if _ring != null:
		_ring.queue_free()
		_ring = null
	if message != "":
		main._say(message)


func _at(i: int) -> Vector3:
	var at := route()[i]
	return Vector3(at.x, District.layout().height_at(at) if District.slice else 0.0, at.y)


func _show_ring() -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = REACH * 0.6
		mesh.bottom_radius = REACH * 0.6
		mesh.height = 6.0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = RING_COLOUR
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.material = mat
		_ring.mesh = mesh
		_ring.name = "RaceRing"
		main.add_child(_ring)
	_ring.global_position = _at(next) + Vector3(0, 3.0, 0)


func prompt() -> String:
	return "F  Race round the block: stake $%d, win $%d under %s s" % [main.config.race_stake, main.config.race_stake * 2, Skills.num(target_s())]


func hud_line() -> String:
	if next < 0:
		return ""
	if next == 0:
		return "RACE: to the start line, %d s" % ceili(SHOW_UP_S - _wait_s)
	return "RACE: checkpoint %d/%d  %.1f s (beat %s)" % [next, route().size() - 1, clock_s, Skills.num(target_s())]
