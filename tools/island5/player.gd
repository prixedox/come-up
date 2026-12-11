extends CharacterBody3D
## Invisible test walker for the concept island (concept3d.gd -- play).
## Click: grab mouse. Mouse: look. WASD: move. Shift: sprint. Space: jump. F: fly (noclip), wheel sets fly speed.
## M: map; click on it to teleport there. T: day / dusk / night. B: beacons and tags on/off. Esc: free the mouse / close the map.

const WALK := 7.0
const SPRINT := 30.0
const JUMP := 7.0

var map_image: Image            # the concept paint, metres = px * metres_per_px
var metres_per_px := 1.0
var ground: Callable            # (x, z) -> ground height in metres (sea counts as 0)
var flying := false
var on_time: Callable           # T: next time of day
var fly_speed := 80.0

var cam := Camera3D.new()
var _pitch := 0.0
var _map: TextureRect
var _dot := ColorRect.new()
var _info := Label.new()
var _tick := 0.0


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	cam.position.y = 1.65
	cam.near = 0.2
	cam.far = 3000.0
	cam.fov = 70.0
	add_child(cam)
	cam.make_current()
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50)
	var ui := CanvasLayer.new()
	add_child(ui)
	_info.position = Vector2(10, 8)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 4)
	ui.add_child(_info)
	_map = TextureRect.new()
	_map.texture = ImageTexture.create_from_image(map_image)
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.visible = false
	_map.gui_input.connect(_map_click)
	ui.add_child(_map)
	_dot.size = Vector2(10, 10)
	_dot.color = Color.RED
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(_dot)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and not _map.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			fly_speed = minf(fly_speed * 1.25, 3000.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fly_speed = maxf(fly_speed / 1.25, 5.0)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-e.relative.x * 0.003)
		_pitch = clampf(_pitch - e.relative.y * 0.003, -1.5, 1.5)
		cam.rotation.x = _pitch
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				_map.visible = false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_M:
				_map.visible = not _map.visible
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _map.visible else Input.MOUSE_MODE_CAPTURED
			KEY_T:
				if on_time.is_valid():
					on_time.call()
			KEY_B:
				for b in get_tree().get_nodes_in_group("beacons"):
					b.visible = not b.visible
			KEY_F:
				flying = not flying
				$CollisionShape3D.disabled = flying
				velocity = Vector3.ZERO


## Where the image is drawn inside the TextureRect (keep-aspect, centred).
func _map_rect() -> Rect2:
	var img := Vector2(map_image.get_size())
	var s := minf(_map.size.x / img.x, _map.size.y / img.y)
	return Rect2((_map.size - img * s) / 2.0, img * s)


func _map_click(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var r := _map_rect()
	if not r.has_point(e.position):
		return
	var at: Vector2 = (e.position - r.position) / r.size * Vector2(map_image.get_size()) * metres_per_px
	position = Vector3(at.x, ground.call(at.x, at.y) + (2.0 if flying else 4.0), at.y)
	velocity = Vector3.ZERO
	_map.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(dt: float) -> void:
	var wish := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), 0,
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if _map.visible:
		wish = Vector3.ZERO
	if flying:
		var up := float(Input.is_key_pressed(KEY_SPACE)) - float(Input.is_key_pressed(KEY_CTRL))
		var s := fly_speed * (4.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		position += (cam.global_basis * wish + Vector3.UP * up) * s * dt
		return
	var dir := (basis * wish).normalized()
	var speed := SPRINT if Input.is_key_pressed(KEY_SHIFT) else WALK
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if Input.is_key_pressed(KEY_SPACE):
			velocity.y = JUMP
	else:
		velocity.y -= 20.0 * dt
	move_and_slide()
	# Never lost under the world or the sea floor.
	var g: float = ground.call(position.x, position.z)
	if position.y < g - 3.0:
		position.y = g + 1.0
		velocity.y = 0.0


func _process(dt: float) -> void:
	if _map.visible:
		var r := _map_rect()
		_dot.position = r.position + Vector2(position.x, position.z) / metres_per_px / Vector2(map_image.get_size()) * r.size - _dot.size / 2.0
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		_info.text = "%d fps   %s   x %d  z %d  h %d m   [M map  T time  B beacons  F fly  Shift sprint  Esc mouse]" % [
			Engine.get_frames_per_second(), "FLY %d m/s" % fly_speed if flying else "walk",
			position.x, position.z, position.y]
