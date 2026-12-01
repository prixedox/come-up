class_name StealthGuard
extends CharacterBody3D
## A heist's guard for a quiet approach (stealth kit): a person (BodyMesh) walking a loop of patrol
## points at PACE, pausing PAUSE_S at each, with a view cone drawn on the floor. What he sees fills his
## detection meter (0..1); its level sets his state: idle (patrolling), suspicious (over SUSPICIOUS_AT:
## stops and turns to where he last saw something), searching (over SEARCH_AT: walks there and looks
## round), alarm (1.0: emits `alarm`, latched for the run). Taken down, he lies out cold for the run.
##
## A CharacterBody3D (a Node3D) on the bodies layer, so a swing or a shot finds him like any person; he
## moves by hand along his route, not by physics. StealthRun owns him: on the host it calls tick() with
## the targets and the physics space; on a guest he is a puppet that follow() moves to the host's word.
## Hits only report `struck`: the run decides what they do.

signal alarm(at: Vector3)
signal struck(amount: float, from: Node3D)

enum State { IDLE, SUSPICIOUS, SEARCHING, ALARM, DOWN }

## Patrol walking speed (m/s).
const PACE := 1.3
## Walking speed while searching (m/s).
const SEARCH_PACE := 1.8
## Seconds he stands at each patrol point.
const PAUSE_S := 2.0
## How far he sees (m), before the run's sight_mult.
const SIGHT := 8.0
## Half the width of his view cone (degrees).
const HALF_CONE_DEG := 55.0
## Meter per second with a target in plain view, within CLOSE, and crouched or in shadow.
const RISE := 0.6
const RISE_CLOSE := 1.5
const RISE_HIDDEN := 0.3
## Closer than this (m), he spots anyone in his cone fast, shadow or not.
const CLOSE := 3.0
## Meter lost per second with nothing in view.
const DECAY := 0.25
const SUSPICIOUS_AT := 0.35
const SEARCH_AT := 0.7
## Seconds he looks round where he searched before going back to his route.
const LOOK_AROUND_S := 4.0
## How fast he turns (rad/s scale for lerp_angle).
const TURN_RATE := 4.0
const EYE := 1.6
const CHEST := 1.4
const ARRIVE := 0.25
const HEALTH := 100.0
const CONE_SEGMENTS := 18
const CONE_LIFT := 0.04
const CONE_ALPHA := 0.16
## The cone's colour by state.
const COLOURS := {
	State.IDLE: Color(1, 1, 1), State.SUSPICIOUS: Color(1.0, 0.85, 0.2), State.SEARCHING: Color(1.0, 0.55, 0.1),
	State.ALARM: Color(1.0, 0.15, 0.1), State.DOWN: Color(0, 0, 0, 0),
}
## Seconds a puppet takes to reach the host's latest position (the host sends at 10 Hz).
const FOLLOW_S := 0.1

var meter := 0.0
var state := State.IDLE
var route: Array[Vector3] = []
## Multiplies SIGHT: player skills shorten it, rolled modifiers may lengthen it.
var sight_mult := 1.0
## Where he last saw something worth a look.
var last_seen := Vector3.ZERO
var health := HEALTH
## Facing, in radians (0 faces -Z).
var yaw := 0.0
## A guest's copy, moved by follow(), never thinking for itself.
var puppet := false

var _body: BodyMesh
var _cone: MeshInstance3D
var _cone_mat: StandardMaterial3D
var _leg := 0
var _pause_s := 0.0
var _look_s := 0.0
var _goal := Vector3.ZERO
var _goal_yaw := 0.0


## A guard with the look of person `seed`, walking `points` (at least one) from the first.
func setup(seed: int, points: Array, as_puppet := false) -> void:
	name = "StealthGuard"
	puppet = as_puppet
	for p: Variant in points:
		if p is Vector3:
			route.append(p)
	if route.is_empty():
		route.append(Vector3.ZERO)
	collision_layer = Layers.BODIES
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = Player.HEIGHT
	capsule.radius = Player.RADIUS
	shape.shape = capsule
	shape.position.y = Player.HEIGHT / 2.0
	add_child(shape)
	_body = BodyMesh.build(seed)
	add_child(_body)
	_cone_mat = cone_material()
	_cone = MeshInstance3D.new()
	_cone.mesh = fan_mesh(SIGHT, deg_to_rad(HALF_CONE_DEG), CONE_SEGMENTS, 0.0)
	_cone.material_override = _cone_mat
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.position.y = CONE_LIFT
	add_child(_cone)
	position = route[0]
	_goal = position
	if route.size() > 1:
		yaw = _yaw_to(route[1] - route[0])
		_leg = 1
	_goal_yaw = yaw
	_show()


## A flat fan on the floor: `radius` m out, `half_angle` rad either side of -Z, from `inner` m out.
static func fan_mesh(radius: float, half_angle: float, segments: int, inner: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	for i in segments:
		var a0 := -half_angle + 2.0 * half_angle * i / segments
		var a1 := -half_angle + 2.0 * half_angle * (i + 1) / segments
		var o0 := Vector3(-sin(a0), 0, -cos(a0))
		var o1 := Vector3(-sin(a1), 0, -cos(a1))
		verts.append_array([o0 * inner, o0 * radius, o1 * radius])
		if inner > 0.0:
			verts.append_array([o0 * inner, o1 * radius, o1 * inner])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The see-through, unlit look of a view cone.
static func cone_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	mat.albedo_color = Color(1, 1, 1, CONE_ALPHA)
	return mat


## Yaw (0 faces -Z) that faces along `d`.
static func _yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


## True when someone at `from` (eye height included) sees `to` within `reach` m and `half_angle` rad of
## facing `facing_yaw`, with nothing solid between.
static func sees(space: PhysicsDirectSpaceState3D, from: Vector3, facing_yaw: float, to: Vector3, reach: float, half_angle: float) -> bool:
	var d := to - from
	if d.length() > reach:
		return false
	var ahead := Vector2(-sin(facing_yaw), -cos(facing_yaw))
	var flat := Vector2(d.x, d.z)
	if flat.length() > 0.05 and absf(ahead.angle_to(flat)) > half_angle:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	return space.intersect_ray(q).is_empty()


func is_down() -> bool:
	return state == State.DOWN


func eye() -> Vector3:
	return global_position + Vector3.UP * EYE


## Host: one step. `targets`: [{pos: Vector3 (feet), concealed: bool}], the people (and the downed
## bodies) he could notice.
func tick(delta: float, targets: Array, space: PhysicsDirectSpaceState3D) -> void:
	if puppet or state == State.DOWN:
		return
	var rate := 0.0
	var reach := SIGHT * sight_mult
	var half := deg_to_rad(HALF_CONE_DEG)
	for t: Dictionary in targets:
		var at: Vector3 = t.pos
		if not sees(space, eye(), yaw, at + Vector3.UP * CHEST, reach, half):
			continue
		var r := RISE
		if Main._flat(at, global_position) <= CLOSE:
			r = RISE_CLOSE
		elif t.get("concealed", false):
			r = RISE_HIDDEN
		if r > rate:
			rate = r
			last_seen = at
	if state != State.ALARM:
		meter = clampf(meter + rate * delta if rate > 0.0 else meter - DECAY * delta, 0.0, 1.0)
	_think(rate > 0.0)
	_move(delta)
	_show()


## Host: something else (a camera, a noise) points him at `at`: at least suspicious, looking there.
func alert(at: Vector3, level := SUSPICIOUS_AT + 0.05) -> void:
	if puppet or state == State.DOWN or state == State.ALARM:
		return
	last_seen = at
	meter = maxf(meter, minf(level, 0.99))


## Host: a new round from now on (a guard sent somewhere else mid-run), walked from its first point.
func reroute(points: Array) -> void:
	if puppet or state == State.DOWN:
		return
	route.clear()
	for p: Variant in points:
		if p is Vector3:
			route.append(p)
	if route.is_empty():
		route.append(global_position)
	_leg = 0
	_pause_s = 0.0


## Host: the alarm is up; he stands and faces the trouble.
func raise_alarm() -> void:
	if state == State.DOWN or state == State.ALARM:
		return
	meter = 1.0
	state = State.ALARM
	_show()


## Out cold for the rest of the run.
func take_down() -> void:
	if state == State.DOWN:
		return
	state = State.DOWN
	meter = 0.0
	collision_layer = 0
	_body.fall()
	_body.looking = false
	_body.set_speed(0.0)
	_show()


## Anything with take_damage can be hit (Combat): the run decides what a hit does.
func take_damage(amount: float, from: Node3D) -> void:
	if state == State.DOWN:
		return
	if not puppet:
		_body.flinch(from.global_position if from != null else global_position)
	struck.emit(amount, from)


## Guest: the host's word on this guard.
func follow(pos: Vector3, facing: float, new_state: int, new_meter: float) -> void:
	_goal = pos
	_goal_yaw = facing
	meter = new_meter
	if new_state == State.DOWN and state != State.DOWN:
		take_down()
	elif new_state != State.DOWN:
		state = new_state as State
	_show()


func _physics_process(delta: float) -> void:
	if not puppet or state == State.DOWN:
		return
	var step := global_position.distance_to(_goal)
	_body.set_speed(step / FOLLOW_S if step < 3.0 else 0.0)
	global_position = global_position.lerp(_goal, minf(1.0, delta / FOLLOW_S)) if step < 3.0 else _goal
	yaw = lerp_angle(yaw, _goal_yaw, minf(1.0, delta / FOLLOW_S))
	_body.rotation.y = yaw
	_cone.rotation.y = yaw


func _think(seeing: bool) -> void:
	if state == State.ALARM:
		return
	if meter >= 1.0:
		state = State.ALARM
		alarm.emit(last_seen)
		return
	if meter > SEARCH_AT and state != State.SEARCHING:
		state = State.SEARCHING
		_look_s = -1.0
		return
	if state == State.SEARCHING:
		# Something new caught his eye: off he goes to the new place.
		if seeing and _look_s >= 0.0:
			_look_s = -1.0
		# He keeps searching till he has been there, looked round and seen nothing more.
		if _look_s == 0.0 and meter < SUSPICIOUS_AT and not seeing:
			state = State.IDLE
			_pause_s = 0.0
		return
	state = State.SUSPICIOUS if meter > SUSPICIOUS_AT else State.IDLE


func _move(delta: float) -> void:
	var speed := 0.0
	match state:
		State.IDLE:
			if _pause_s > 0.0:
				_pause_s -= delta
			else:
				var goal := route[_leg]
				speed = _walk_to(goal, PACE, delta)
				if speed == 0.0:
					_pause_s = PAUSE_S
					_leg = (_leg + 1) % route.size()
		State.SUSPICIOUS, State.ALARM:
			_turn_to(_yaw_to(last_seen - global_position), delta)
		State.SEARCHING:
			if _look_s < 0.0:
				speed = _walk_to(last_seen, SEARCH_PACE, delta)
				if speed == 0.0 or Main._flat(global_position, last_seen) <= 1.0:
					_look_s = LOOK_AROUND_S
					speed = 0.0
			elif _look_s > 0.0:
				_look_s = maxf(0.0, _look_s - delta)
				# A slow look left and right over the place.
				yaw += sin(_look_s * 2.0) * delta * 1.2
	_body.set_speed(speed)
	_body.rotation.y = yaw
	_cone.rotation.y = yaw
	_body.looking = state != State.IDLE
	_body.look_at_point = last_seen + Vector3.UP * CHEST


## Walks towards `goal` this step; the speed walked, 0 once there.
func _walk_to(goal: Vector3, pace: float, delta: float) -> float:
	var d := goal - global_position
	d.y = 0.0
	if d.length() <= ARRIVE:
		return 0.0
	_turn_to(_yaw_to(d), delta)
	var step := minf(d.length(), pace * delta)
	global_position += d.normalized() * step
	global_position.y = lerpf(global_position.y, goal.y, minf(1.0, delta * 4.0))
	return pace


func _turn_to(want: float, delta: float) -> void:
	yaw = lerp_angle(yaw, want, minf(1.0, TURN_RATE * delta))


func _show() -> void:
	_cone.visible = state != State.DOWN
	var c: Color = COLOURS[state]
	_cone_mat.albedo_color = Color(c.r, c.g, c.b, CONE_ALPHA + 0.12 * meter)
	_body.rotation.y = yaw
	_cone.rotation.y = yaw
