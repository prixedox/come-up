extends SceneTree
## Test-drives every street car on a flat floor and prints how it handles: 0-50 km/h and 0-100 km/h
## times, speed after 15 s, braking distance from 50 km/h, and whether a full-lock turn at speed
## rolls it. Exits 1 if a car rolls, can't reach 50 km/h, or reports a non-finite transform.
##   godot --headless --fixed-fps 60 -s tools/car_check.gd

const KMH := 3.6
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	CityCars.register_all()
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4000, 1, 4000)
	shape.position.y = -0.5
	floor.add_child(shape)
	floor.collision_layer = Layers.WORLD
	root.add_child(floor)
	var bad := 0
	print("kind      kg    0-50   0-100  15s km/h  brake 50-0  full-lock 60 km/h")
	for kind: StringName in HustlerOps.CAR_TIERS:
		var r := await _drive(kind)
		var spec := CarSpecs.get_spec(kind)
		print("%-8s %5.0f  %5s  %6s  %8.0f  %8.1f m  %s" % [kind, spec.mass, _t(r.t50), _t(r.t100), r.top * KMH,
			r.brake, "ROLLED" if r.rolled else "upright, %.0f m radius" % r.radius])
		if r.rolled or r.t50 < 0.0 or not r.finite:
			bad += 1
	quit(1 if bad > 0 else 0)


func _drive(kind: StringName) -> Dictionary:
	var r := {t50 = -1.0, t100 = -1.0, top = 0.0, brake = 0.0, rolled = false, radius = 0.0, finite = true}
	var car := CarBuilder.build(kind, 1)
	root.add_child(car)
	car.global_position = Vector3(0, 0.8, 0)
	car.occupied = true
	await _steps(60)
	var t := 0.0
	while t < 15.0:
		car.set_controls(1.0, 0.0, 0.0, false)
		await physics_frame
		t += DT
		var v := car.forward_speed()
		if r.t50 < 0.0 and v * KMH >= 50.0:
			r.t50 = t
		if r.t100 < 0.0 and v * KMH >= 100.0:
			r.t100 = t
		r.top = maxf(r.top, v)
	# Brake from 50 km/h: coast down to it first.
	while car.forward_speed() * KMH > 50.0:
		car.set_controls(0.0, 0.0, 0.0, true)
		await physics_frame
	var from := car.global_position
	while car.linear_velocity.length() > 0.3:
		car.set_controls(0.0, 1.0, 0.0, true)
		await physics_frame
	r.brake = car.global_position.distance_to(from)
	# Full lock at 60 km/h: build speed, then turn for 4 s and watch the roof.
	while car.forward_speed() * KMH < 60.0 and t < 40.0:
		car.set_controls(1.0, 0.0, 0.0, false)
		await physics_frame
		t += DT
	var points: Array[Vector3] = []
	for i in 240:
		car.set_controls(0.6, 0.0, 1.0, false)
		await physics_frame
		points.append(car.global_position)
		if car.global_basis.y.y < 0.3:
			r.rolled = true
		r.finite = r.finite and car.global_transform.is_finite()
	r.radius = _radius(points)
	car.queue_free()
	await _steps(2)
	return r


static func _radius(points: Array[Vector3]) -> float:
	var centre := Vector3.ZERO
	for p in points:
		centre += p
	centre /= points.size()
	var sum := 0.0
	for p in points:
		sum += Vector2(p.x - centre.x, p.z - centre.z).length()
	return sum / points.size()


static func _t(s: float) -> String:
	return "%.1f s" % s if s >= 0.0 else "never"


func _steps(n: int) -> void:
	for i in n:
		await physics_frame
