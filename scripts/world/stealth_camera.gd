class_name StealthCamera
extends Node3D
## A security camera for a quiet approach (stealth kit): a box on a wall bracket MOUNT m up, sweeping
## SWEEP_DEG either side of its facing, one way in SWEEP_S seconds, with its view drawn on the floor.
## What it sees (SIGHT m, HALF_CONE_DEG wide) fills its own detection meter at RISE a second; at 1.0 it
## emits `alarm`. disable() (a cut wire, a hack) blinds it for the run.
##
## StealthRun owns it: on the host it calls tick(); on a guest it is a puppet that follow() turns.

signal alarm(at: Vector3)

const SWEEP_DEG := 50.0
## Seconds for one pass from one side to the other.
const SWEEP_S := 6.0
const SIGHT := 12.0
const HALF_CONE_DEG := 22.0
const RISE := 0.8
const DECAY := 0.25
## Height (m) of the lens above the floor point it stands on.
const MOUNT := 3.0
const CHEST := 1.4
const CONE_ALPHA := 0.14
const LIVE := Color(1.0, 0.1, 0.05)
const BLIND := Color(0.15, 0.15, 0.15)

var meter := 0.0
var enabled := true
var alarmed := false
## The facing the sweep swings round (rad, 0 faces -Z).
var base_yaw := 0.0
## Where the lens points now.
var yaw := 0.0
var sight_mult := 1.0
var last_seen := Vector3.ZERO
var puppet := false

var _t := 0.0
var _head: Node3D
var _cone: MeshInstance3D
var _cone_mat: StandardMaterial3D
var _led_mat: StandardMaterial3D


## A camera over floor point `at`, facing `facing` (rad), starting `phase` s into its sweep.
func setup(at: Vector3, facing: float, phase := 0.0, as_puppet := false) -> void:
	name = "StealthCamera"
	puppet = as_puppet
	position = at
	base_yaw = facing
	yaw = facing
	_t = phase
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2a2c30")
	dark.roughness = 0.5
	var pole := MeshInstance3D.new()
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.06, 0.35, 0.06)
	pole.mesh = pole_mesh
	pole.material_override = dark
	pole.position.y = MOUNT + 0.2
	add_child(pole)
	_head = Node3D.new()
	_head.position.y = MOUNT
	add_child(_head)
	var box := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.18, 0.16, 0.34)
	box.mesh = box_mesh
	box.material_override = dark
	box.rotation.x = -0.35
	_head.add_child(box)
	var led := MeshInstance3D.new()
	var led_mesh := SphereMesh.new()
	led_mesh.radius = 0.025
	led_mesh.height = 0.05
	led.mesh = led_mesh
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = LIVE
	led.material_override = _led_mat
	led.position = Vector3(0.06, 0.09, -0.12)
	_head.add_child(led)
	_cone_mat = StealthGuard.cone_material()
	_cone = MeshInstance3D.new()
	var reach := sqrt(SIGHT * SIGHT - MOUNT * MOUNT)
	_cone.mesh = StealthGuard.fan_mesh(reach, deg_to_rad(HALF_CONE_DEG), 10, 1.0)
	_cone.material_override = _cone_mat
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.position.y = StealthGuard.CONE_LIFT
	add_child(_cone)
	_show()


func lens() -> Vector3:
	return global_position + Vector3.UP * MOUNT


## Host: one step of the sweep and the watch. `targets`: [{pos: Vector3 (feet), concealed: bool}].
func tick(delta: float, targets: Array, space: PhysicsDirectSpaceState3D) -> void:
	if puppet or not enabled:
		return
	if not alarmed:
		_t += delta
		yaw = base_yaw + deg_to_rad(SWEEP_DEG) * sin(_t * PI / SWEEP_S)
	var seeing := false
	for t: Dictionary in targets:
		var at: Vector3 = t.pos
		if StealthGuard.sees(space, lens(), yaw, at + Vector3.UP * CHEST, SIGHT * sight_mult, deg_to_rad(HALF_CONE_DEG)):
			seeing = true
			last_seen = at
			break
	if not alarmed:
		meter = clampf(meter + (RISE if seeing else -DECAY) * delta, 0.0, 1.0)
		if meter >= 1.0:
			alarmed = true
			alarm.emit(last_seen)
	# Once it has rung, it stays on what it saw.
	if alarmed and seeing:
		yaw = lerp_angle(yaw, StealthGuard._yaw_to(last_seen - global_position), minf(1.0, delta * 3.0))
	_show()


## Blind for the rest of the run: the wire cut or the feed hacked.
func disable() -> void:
	enabled = false
	meter = 0.0
	_show()


## Guest: the host's word on this camera.
func follow(facing: float, on: bool, new_meter: float) -> void:
	yaw = facing
	meter = new_meter
	if not on and enabled:
		disable()
	_show()


func _show() -> void:
	_head.rotation.y = yaw
	_cone.rotation.y = yaw
	_cone.visible = enabled
	_led_mat.albedo_color = LIVE if enabled else BLIND
	var c := Color(1, 1, 1).lerp(Color(1.0, 0.15, 0.1), meter)
	_cone_mat.albedo_color = Color(c.r, c.g, c.b, CONE_ALPHA + 0.12 * meter)
