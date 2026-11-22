class_name Main
extends Node3D
## The Phase 1 prototype: steal a parked car, strip it, sell the parts to the fence, with
## up to four players in one block. The host (or a lone player) runs the Hustler simulation;
## a guest sees what the host sends and asks it for every change.

## How close (m) a player must be to a stolen car to strip it.
const STRIP_REACH := 3.5
## Seconds a refusal or result stays on screen.
const MESSAGE_S := 4.0
const CAR_YAW := PI / 2.0
## Everyone is one of these MakeHuman people (assets/people/specs, made with the engine's
## tools/people/make_person.py) instead of the engine's built-in low-poly bodies.
const PEOPLE: Array[PackedScene] = [
	preload("res://assets/people/man_jacket.gltf"), preload("res://assets/people/man_worker.gltf"),
	preload("res://assets/people/man_sweater.gltf"), preload("res://assets/people/man_old.gltf"),
	preload("res://assets/people/woman_casual.gltf"), preload("res://assets/people/woman_coat.gltf"),
]

var config := HustlerConfig.new()
## Host and offline only; null on a guest.
var sim: HustlerSim
## What the HUD shows, kept on every player: the host fills it from the simulation.
var view := {}
var cars: Node3D
## Cars another player is driving: out of `cars` so our CarSeat can't take them, and frozen
## so only that player's updates move them.
var driven: Node3D
var player: Player
var camera: FollowCamera
var seat: CarSeat
var hud: Label
## peer id -> {body: BodyMesh, car: String}
var puppets := {}
var _rng := RandomNumberGenerator.new()
var _next_car := 0
var _minute_s := 0.0
var _view_s := 0.0
var _message := ""
var _message_s := 0.0


func _ready() -> void:
	BodyMesh.use_people(PEOPLE)
	_add_environment()
	add_child(Greybox.build())
	cars = Node3D.new()
	cars.name = "Cars"
	add_child(cars)
	driven = Node3D.new()
	driven.name = "Driven"
	add_child(driven)
	camera = FollowCamera.new()
	add_child(camera)
	player = Player.new()
	player.camera_yaw_source = camera.yaw_pivot
	add_child(player)
	player.global_position = Greybox.SPAWN
	camera.follow(player)
	camera.camera.make_current()
	seat = CarSeat.new()
	add_child(seat)
	seat.setup(player, camera, cars)
	seat.entered.connect(_on_entered)
	seat.exited.connect(func(car: Car) -> void: Net.send_parked(car.name, car.global_transform))
	var overlay := CanvasLayer.new()
	add_child(overlay)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 22)
	overlay.add_child(hud)
	if not InputMap.has_action("act"):
		InputMap.add_action("act")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F
		InputMap.action_add_event("act", key)
	if Net.is_host_or_offline():
		_rng.seed = Time.get_ticks_usec()
		sim = HustlerSim.new(config, HustlerSim.new_game(config, _rng.randi()))
		for slot in Greybox.SLOTS.size():
			_spawn_car(_new_car(slot))
		view = _sim_view()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("act") and seat.car == null:
		act()


func _physics_process(delta: float) -> void:
	if sim != null:
		_minute_s += delta * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE / 60.0
		if _minute_s >= 1.0:
			sim.advance(int(_minute_s))
			_minute_s -= int(_minute_s)
		_view_s -= delta
		if _view_s <= 0.0:
			_view_s = 1.0
			_emit({ev = "view", view = _sim_view()})
	var driving := seat.car
	var facing := player.facing()
	Net.send_state(delta, player.global_position, atan2(-facing.x, -facing.z),
		driving.name if driving else "", driving.global_transform if driving else Transform3D.IDENTITY)
	_message_s -= delta
	hud.text = _hud_text()


## F on foot: sell to the fence, rent the garage, or strip the nearest stolen car.
func act() -> void:
	var at := player.global_position
	if _flat(at, Greybox.FENCE_AT) <= Greybox.REACH:
		Net.request_op({op = "sell"})
	elif _flat(at, Greybox.GARAGE_AT) <= Greybox.REACH and not view.get("has_garage", false):
		Net.request_op({op = "rent_garage"})
	else:
		var car := _nearest_stolen(at)
		if car:
			Net.request_op({op = "strip", car = String(car.name)})
		else:
			_say("Nothing to do here. Steal a car (E), strip it (F), sell parts at the fence (F).")


func _on_entered(car: Car) -> void:
	if not car.has_meta("stolen"):
		Net.request_op({op = "steal", car = String(car.name)})


# --- host ---------------------------------------------------------------------------

## Host: a player (peer 1 is the host) asks for a change.
func host_op(op: Dictionary, peer: int) -> void:
	var car_name: Variant = op.get("car", "")
	var car: Car = _find_car(car_name) if car_name is String else null
	var kind := &""
	if car != null and op.get("op") == "steal" and not car.has_meta("stolen"):
		kind = car.kind
	# Stripping needs the car stolen, parked and nobody in it.
	if car != null and op.get("op") == "strip" and car.has_meta("stolen") and car.get_parent() == cars \
			and car != seat.car:
		kind = car.kind
	var err := HustlerOps.apply(sim, op, kind)
	if err != "":
		Net.tell(peer, {ev = "refused", reason = err, op = op})
		return
	match op.op:
		"steal":
			_emit({ev = "stolen", car = String(car.name)})
		"strip":
			var slot: int = car.get_meta("slot")
			_emit({ev = "removed", car = String(car.name)})
			_emit(_new_car(slot))
			Net.tell(peer, {ev = "done", text = "Stripped: $%d of parts." % sim.state.parts_value})
		"sell":
			Net.tell(peer, {ev = "done", text = "Sold the parts."})
		"rent_garage":
			Net.tell(peer, {ev = "done", text = "Garage rented: full value when stripping."})
	_emit({ev = "view", view = _sim_view()})


## Host: the world as it is now, for a guest who just joined.
func snapshot() -> Dictionary:
	var list := []
	for car: Car in cars.get_children() + driven.get_children():
		list.append({name = String(car.name), kind = car.kind, seed = car.get_meta("seed"), slot = car.get_meta("slot"),
			xform = car.global_transform, stolen = car.has_meta("stolen")})
	return {cars = list, view = _sim_view()}


func on_peer_left(peer: int) -> void:
	var puppet: Dictionary = puppets.get(peer, {})
	if puppet.is_empty():
		return
	var car := _find_car(puppet.car)
	if car != null:
		_release(car, car.global_transform)
	puppet.body.queue_free()
	puppets.erase(peer)


func _emit(event: Dictionary) -> void:
	apply_event(event)
	Net.broadcast(event)


func _new_car(slot: int) -> Dictionary:
	var kinds := HustlerOps.CAR_TIERS.keys()
	_next_car += 1
	return {ev = "spawn", name = "Car%d" % _next_car, kind = kinds[_rng.randi() % kinds.size()],
		seed = _rng.randi() % 100000, slot = slot,
		xform = Transform3D(Basis(Vector3.UP, CAR_YAW), Greybox.SLOTS[slot]), stolen = false}


func _sim_view() -> Dictionary:
	var s := sim.state
	return {minute = s.minute, cash = s.dirty_cash, debt = s.debt_balance, parts = s.parts_value,
		stolen = s.stolen_cars.size(), has_garage = s.has_garage, lockpick = s.lockpick_level}


# --- every player -------------------------------------------------------------------

## Guest: the host's world arrives on joining.
func load_snapshot(world: Dictionary) -> void:
	for car in cars.get_children() + driven.get_children():
		# Detached first: a car only queued for freeing still holds its name, and the
		# snapshot's car of that name would be renamed.
		car.get_parent().remove_child(car)
		car.queue_free()
	for entry: Dictionary in world.cars:
		_spawn_car(entry)
	view = world.view


## A change the host made (or a message only for us).
func apply_event(event: Dictionary) -> void:
	match event.ev:
		"spawn":
			_spawn_car(event)
		"stolen":
			var car := _find_car(event.car)
			if car != null:
				car.set_meta("stolen", true)
		"removed":
			var car := _find_car(event.car)
			if car == null:
				return
			if car == seat.car:
				seat.force_exit(car.door_point(Car.LEFT))
			car.get_parent().remove_child(car)
			car.queue_free()
		"view":
			view = event.view
		"refused":
			_say("Can't: %s" % event.reason)
			if event.op.get("op") == "steal" and seat.car != null and seat.car.name == event.op.get("car"):
				seat.force_exit(seat.car.door_point(Car.LEFT))
		"done":
			_say(event.text)


## Another player's body and, while they drive, their car.
func on_peer_state(peer: int, pos: Vector3, yaw: float, car_name: String, car_xform: Transform3D) -> void:
	if not puppets.has(peer):
		var body := BodyMesh.build(peer % 1000)
		add_child(body)
		puppets[peer] = {body = body, car = ""}
	var puppet: Dictionary = puppets[peer]
	var body: BodyMesh = puppet.body
	body.set_speed(body.global_position.distance_to(pos) * Net.SEND_RATE)
	body.global_position = pos
	body.rotation.y = yaw
	body.visible = car_name == ""
	puppet.car = car_name
	var car := _find_car(car_name)
	if car == null or car == seat.car:
		return
	if car.get_parent() == cars:
		car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		car.freeze = true
		car.reparent(driven)
	car.global_transform = car_xform


func on_peer_parked(_peer: int, car_name: String, xform: Transform3D) -> void:
	var car := _find_car(car_name)
	if car != null and car.get_parent() == driven:
		_release(car, xform)


func _release(car: Car, xform: Transform3D) -> void:
	car.reparent(cars)
	car.global_transform = xform
	car.freeze = false


func _spawn_car(entry: Dictionary) -> void:
	var car := CarBuilder.build(entry.kind, entry.seed)
	if car == null:
		push_error("Main: could not build car %s of kind %s" % [entry.name, entry.kind])
		return
	car.name = entry.name
	car.set_meta("seed", entry.seed)
	car.set_meta("slot", entry.slot)
	if entry.stolen:
		car.set_meta("stolen", true)
	cars.add_child(car)
	car.global_transform = entry.xform


func _find_car(car_name: String) -> Car:
	if car_name == "":
		return null
	var car := cars.get_node_or_null(car_name) as Car
	return car if car != null else driven.get_node_or_null(car_name) as Car


func _nearest_stolen(at: Vector3) -> Car:
	var best: Car = null
	var best_d := STRIP_REACH
	for car: Car in cars.get_children():
		var d := _flat(at, car.global_position)
		if car.has_meta("stolen") and d <= best_d:
			best = car
			best_d = d
	return best


func _say(text: String) -> void:
	_message = text
	_message_s = MESSAGE_S


func _hud_text() -> String:
	if view.is_empty():
		return "Joining..."
	var minute: int = view.minute
	var lines := [
		"Day %d  %02d:%02d" % [minute / HustlerConfig.MINUTES_PER_DAY + 1, minute / 60 % 24, minute % 60],
		"Dirty cash $%d   Debt $%d" % [view.cash, view.debt],
		"Parts $%d   Stolen cars waiting %d   Garage %s" % [view.parts, view.stolen, "yes" if view.has_garage else "no"],
	]
	if Net.role != Net.Role.OFFLINE:
		lines.append("%s, %d other player(s)" % ["Hosting" if Net.role == Net.Role.HOST else "Guest", puppets.size()])
	if _message_s > 0.0:
		lines.append("")
		lines.append(_message)
	return "\n".join(lines)


func _add_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("6f8fb4")
	sky_mat.sky_horizon_color = Color("c4c8c8")
	sky_mat.ground_horizon_color = Color("c4c8c8")
	sky_mat.ground_bottom_color = Color("8c8a84")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Filmic response and contact shadows: without them bodies and cars look like plastic
	# floating over the street. Settings follow Hradov '91's, plus ambient occlusion.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 0.9
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.06
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0025
	env.fog_light_color = Color("c4c8c8")
	env.fog_sky_affect = 0.3
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("fff1dc")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
