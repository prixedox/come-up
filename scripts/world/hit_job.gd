class_name HitJob
extends Node
## A contract (a hit) in the world: while the host's view has one, a red beacon stands over the target's
## corner in its part of town; within ARRIVE the target and BODYGUARDS appear, the guards fight, and the
## target dead asks the host for contract_done. Only in the city: the greybox has no walk graph.
## shortcut: like RaidJob, each player meets their own target and guards; shared fights come with 9.5.

const BODYGUARDS := 2
const ARRIVE := 60.0
const BEACON_COLOUR := Color(1.0, 0.15, 0.1, 0.4)

var main: Main
var _walk: WalkGraph
var target: Pedestrian
var _guards: Array[Pedestrian] = []
## The contract (its seed) the beacon and people are for.
var _for_seed := -1
var _reported := false
var _beacon: MeshInstance3D


func setup(game: Main, walk: WalkGraph) -> void:
	main = game
	_walk = walk
	name = "HitJob"


## Where the target of `contract` stands: a pavement node in its part of town, picked by its seed.
func spot(contract: Dictionary) -> Vector3:
	var nodes: Array[int] = []
	for i in _walk.points.size():
		var p := _walk.points[i]
		if District.district_at(Vector3(p.x, 0, p.y)) == contract.district:
			nodes.append(i)
	if nodes.is_empty():
		push_error("HitJob.spot: no pavement in %s" % contract.district)
		return main.places.spawn
	var p := _walk.points[nodes[contract.seed % nodes.size()]]
	return Vector3(p.x, _walk.height_at(p), p.y)


func _physics_process(_delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	var contract: Dictionary = main.view.get("contract", {})
	if contract.is_empty() or contract.seed != _for_seed:
		_clear()
	if contract.is_empty():
		return
	if _beacon == null:
		_for_seed = contract.seed
		_reported = false
		_show_beacon(spot(contract))
	if target == null and Main._flat(main.player.global_position, _beacon.global_position) <= ARRIVE:
		_arrive(contract)
	if target != null and not _reported and (not is_instance_valid(target) or target.is_dead()):
		_reported = true
		Net.request_op({op = "contract_done"})


func _arrive(contract: Dictionary) -> void:
	var at := spot(contract)
	var node := _walk.nearest(Vector2(at.x, at.z))
	target = Pedestrian.spawn(_walk, node, contract.seed)
	target.name = "HitTarget"
	main.add_child(target)
	target.global_position = at + Vector3(0, 0.05, 0)
	for i in BODYGUARDS:
		var g := Pedestrian.spawn(_walk, node, contract.seed + 7 + i * 13)
		g.name = "Bodyguard_%d" % i
		g.tough = true
		g.arm(&"pistol")
		main.add_child(g)
		g.global_position = at + Vector3((i * 2 - 1) * 1.8, 0.05, 1.5)
		g.attack(main.player)
		_guards.append(g)
	target.flee_from(main.player.global_position)
	main._say("That's the mark, and he's not alone. Make it quick.")


func _clear() -> void:
	for g in _guards + ([target] if target != null else []):
		if is_instance_valid(g):
			g.queue_free()
	_guards.clear()
	target = null
	_for_seed = -1
	if _beacon != null:
		_beacon.queue_free()
		_beacon = null


func _show_beacon(at: Vector3) -> void:
	_beacon = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.2
	mesh.bottom_radius = 1.2
	mesh.height = 60.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BEACON_COLOUR
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	_beacon.mesh = mesh
	_beacon.name = "HitBeacon"
	main.add_child(_beacon)
	_beacon.global_position = at + Vector3(0, 30.0, 0)
