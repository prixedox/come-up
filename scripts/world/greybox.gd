class_name Greybox
extends RefCounted
## The Phase 1 prototype block: one street, a row of parked cars, a garage to rent and a
## fence to sell parts to. Plain boxes; the real district comes with the vertical slice.

const SIZE := 160.0
## Where each parked car stands; a stripped car's replacement appears in the same slot.
const SLOTS: Array[Vector3] = [
	Vector3(-30, 0.6, 6), Vector3(-22, 0.6, 6), Vector3(-14, 0.6, 6), Vector3(-6, 0.6, 6),
	Vector3(6, 0.6, 6), Vector3(14, 0.6, 6), Vector3(22, 0.6, 6), Vector3(30, 0.6, 6),
]
const SPAWN := Vector3(0, 0.1, -4)
const GARAGE_AT := Vector3(-30, 0, -30)
const FENCE_AT := Vector3(34, 0, -22)
const SHARK_AT := Vector3(10, 0, -30)
const FIXER_AT := Vector3(-8, 0, -38)
const MOTEL_AT := Vector3(-60, 0, -13)
## Buys re-VINned cars whole; the car has to be parked within DEALER_LOT of the mark.
const DEALER_AT := Vector3(22, 0, 30)
const DEALER_LOT := 9.0
## Stolen cars the garage floor holds for stripping or a new VIN.
const GARAGE_CARS := 2
## Package drops, taken in turn: the n-th job delivers to DROPS[n % DROPS.size()].
const DROPS: Array[Vector3] = [Vector3(66, 0, -62), Vector3(-68, 0, 60), Vector3(64, 0, 58)]
## Where cars stolen before a save are parked again on loading, one after another along z.
const LOADED_STOLEN_AT := Vector3(-20, 0.6, -24)
const LOADED_STOLEN_GAP := 3.5
## The garage's floor: a car parked on it is stripped as in the garage.
const GARAGE_FLOOR := Rect2(GARAGE_AT.x - 4, GARAGE_AT.z - 10, 8, 10)
## How close (m) a player must stand to the garage door, the fence or the shark to use them.
const REACH := 4.0

const _ASPHALT := Color("3a3d42")
const _PAVEMENT := Color("8d8a84")
const _WALL := Color("b9a58f")
const _GARAGE := Color("5c6b7a")
const _MARK := Color("e2b93b")


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Greybox"
	_box(root, Vector3(0, -0.5, 0), Vector3(SIZE, 1, SIZE), _PAVEMENT)
	_box(root, Vector3(0, -0.49, 0), Vector3(SIZE, 1, 14), _ASPHALT)
	for x in [-60.0, -40.0, 40.0, 60.0]:
		_box(root, Vector3(x, 6, -24), Vector3(14, 12, 14), _WALL)
		_box(root, Vector3(x, 5, 26), Vector3(14, 10, 14), _WALL)
	_garage(root)
	_mark(root, GARAGE_AT, "GARAGE")
	_mark(root, FENCE_AT, "FENCE")
	var fence := BodyMesh.build(7)
	fence.position = FENCE_AT + Vector3(0, 0, -1.5)
	root.add_child(fence)
	_mark(root, SHARK_AT, "LOAN SHARK")
	var shark := BodyMesh.build(3)
	shark.position = SHARK_AT + Vector3(0, 0, -1.5)
	root.add_child(shark)
	_mark(root, MOTEL_AT, "MOTEL")
	_mark(root, DEALER_AT, "CAR DEALER")
	_mark(root, FIXER_AT, "FIXER")
	var fixer := BodyMesh.build(11)
	fixer.position = FIXER_AT + Vector3(0, 0, -1.5)
	root.add_child(fixer)
	for at in DROPS:
		_mark(root, at, "DROP")
	return root


## The printer, against the garage's back wall; its lamp ("Lamp") burns while a batch prints.
static func printer() -> Node3D:
	var root := Node3D.new()
	root.name = "Printer"
	root.position = GARAGE_AT + Vector3(2.6, 0, -9.2)
	_box(root, Vector3(0, 0.55, 0), Vector3(1.6, 1.1, 0.9), Color("3d4145"))
	_box(root, Vector3(0, 1.15, 0.1), Vector3(1.3, 0.1, 0.5), Color("e8e4da"))
	var lamp := MeshInstance3D.new()
	lamp.name = "Lamp"
	var bulb := SphereMesh.new()
	bulb.radius = 0.07
	bulb.height = 0.14
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("4cff6a")
	glow.emission_enabled = true
	glow.emission = Color("4cff6a")
	glow.emission_energy_multiplier = 3.0
	bulb.material = glow
	lamp.mesh = bulb
	lamp.position = Vector3(0.6, 1.15, 0.46)
	lamp.visible = false
	root.add_child(lamp)
	return root


static func in_garage(at: Vector3) -> bool:
	return GARAGE_FLOOR.has_point(Vector2(at.x, at.z))


## Three walls and a roof, open towards the street.
static func _garage(root: Node3D) -> void:
	var c := GARAGE_AT + Vector3(0, 0, -5)
	_box(root, c + Vector3(-4, 2, 0), Vector3(0.4, 4, 10), _GARAGE)
	_box(root, c + Vector3(4, 2, 0), Vector3(0.4, 4, 10), _GARAGE)
	_box(root, c + Vector3(0, 2, -5), Vector3(8.4, 4, 0.4), _GARAGE)
	_box(root, c + Vector3(0, 4.2, 0), Vector3(8.4, 0.4, 10.4), _GARAGE)


static func _box(root: Node3D, center: Vector3, size: Vector3, colour: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	cube.material = mat
	mesh.mesh = cube
	body.add_child(mesh)
	root.add_child(body)


static func _mark(root: Node3D, at: Vector3, text: String) -> void:
	var pad := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = REACH
	disc.bottom_radius = REACH
	disc.height = 0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(_MARK, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material = mat
	pad.mesh = disc
	pad.position = at + Vector3(0, 0.02, 0)
	root.add_child(pad)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at + Vector3(0, 5.5, 0)
	root.add_child(label)
