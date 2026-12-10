class_name Landmarks
extends RefCounted
## The island's tall "flags": masts, towers, the dam, the pier and the rest, seen from far away and
## always loaded. Each is a few flat-shaded, vertex-coloured surfaces on a handful of shared
## materials, with simple box and cylinder colliders on Layers.WORLD.
## Spec: {kind: StringName, at: Vector3 (base centre, ground height), yaw: float (0 faces the
## front to -Z), seed: int} plus the kind's own keys (see each builder). Meshes are cached per
## kind and parameters, so repeats (turbines, silos, boats) share them.

const KINDS: Array[StringName] = [&"mast", &"cooling_tower", &"chimney", &"ferris_wheel", &"lighthouse",
	&"church", &"castle_ruin", &"wind_turbine", &"dam", &"water_tower", &"control_tower", &"silo",
	&"sign_mast", &"pier", &"boat", &"crusher"]

const INK := Color("1b2630")
const DEEP := Color("2e3d48")
const SLATE := Color("4a5c66")
const CONCRETE := Color("7f8b8a")
const STONE := Color("a7a89c")
const PALE := Color("cfc8b2")
const PAPER := Color("e6dcc3")
const WOOD := Color("6b4e3a")
const BRICK := Color("8e4a3a")
const TERRA := Color("b5684a")
const OCHRE := Color("c49a5a")
const SAND := Color("d8c39a")
const GREEN := Color("3f6e5a")
const TEAL := Color("4f7f86")
const SKY := Color("8fb3c0")
const RED := Color("e2463c")
const LAMP := Color("f2c14e")
const ORANGE := Color("e8743a")
const GALVANISED := Color("aab1b0")

## Aviation lights: seconds per on-off cycle and their glow when on.
const BLINK_PERIOD := 2.0
const BLINK_ENERGY := 4.0
const LAMP_ENERGY := 3.0
## Ground under a landmark is rarely flat: walls and towers reach this far below their base.
const FOOTING := 2.0
const FERRIS_GONDOLAS := 12
const FERRIS_RIM_SIDES := 24
## Radians per second: one turn of the wheel in 90 s, a turbine at 12 rpm, the lighthouse every 8 s.
const FERRIS_RATE := TAU / 90.0
const TURBINE_RATE := TAU * 12.0 / 60.0
const BEAM_RATE := TAU / 8.0
const GONDOLA_PAINTS: Array[Color] = [RED, SKY, LAMP, GREEN]
const BOAT_PAINTS: Array[Color] = [GREEN, RED, SKY, DEEP]
const DAM_LIFT := 6.0
const DAM_FOOT := -8.0
## The crusher's main conveyor runs this far out along X, and its gravel heaps sit here.
const _CONVEYOR_RUN := 37.1
const _HEAPS: Array[Vector3] = [Vector3(-17, 0, 0), Vector3(0, 0, -19)]

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


## Builds the landmark `spec.kind` names, placed at `spec.at` and turned by `spec.yaw`.
static func build(spec: Dictionary) -> Node3D:
	match StringName(spec.kind):
		&"mast": return mast(spec)
		&"cooling_tower": return cooling_tower(spec)
		&"chimney": return chimney(spec)
		&"ferris_wheel": return ferris_wheel(spec)
		&"lighthouse": return lighthouse(spec)
		&"church": return church(spec)
		&"castle_ruin": return castle_ruin(spec)
		&"wind_turbine": return wind_turbine(spec)
		&"dam": return dam(spec)
		&"water_tower": return water_tower(spec)
		&"control_tower": return control_tower(spec)
		&"silo": return silo(spec)
		&"sign_mast": return sign_mast(spec)
		&"pier": return pier(spec)
		&"boat": return boat(spec)
		&"crusher": return crusher(spec)
	push_error("Landmarks: unknown kind %s" % spec.kind)
	return null


# --- Kinds -------------------------------------------------------------------------------------

## A radio mast on a summit: a tapering four-legged steel lattice `height` tall (default 90), red and
## white bands near the top, an equipment hut at its foot and three blinking red aviation lights.
static func mast(spec: Dictionary) -> Node3D:
	var height: float = spec.get("height", 90.0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("mast:%s" % height, _mast_mesh.bind(height)), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(6, 3, 4), _mast_hut(height))
	MeshKit.add_box_shape(body, Vector3(1.5, height, 1.5), Vector3.ZERO)
	_add_blink(body)
	return body


## A power station's hyperboloid cooling tower, `height` (55) tall on a base of `radius` (24), open at
## the top, with optional slow steam (`steam`, default true).
static func cooling_tower(spec: Dictionary) -> Node3D:
	var height: float = spec.get("height", 55.0)
	var radius: float = spec.get("radius", 24.0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("cooling:%s:%s" % [height, radius], _cooling_mesh.bind(height, radius)), Vector3.ZERO)
	_cylinder_shape(body, radius, height, Vector3.ZERO)
	if spec.get("steam", true):
		var steam := Steam.new()
		steam.name = "Steam"
		var top := _cooling_radius(1.0, radius)
		var rng := _rng(spec)
		# A plume leaning downwind (+X), each puff wider than the one below.
		for i in 6:
			var blob := MeshKit.add_mesh(steam, "Blob%d" % i, _steam_blob(), Vector3.ZERO)
			blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			steam.rest.append(Vector3(i * top * 0.32 + rng.randf_range(-0.15, 0.15) * top, height + i * top * 0.3, rng.randf_range(-0.2, 0.2) * top))
			steam.sizes.append(top * (0.75 + i * 0.1))
		body.add_child(steam)
		steam._process(0.0)
	return body


## A tall industrial stack, `height` (95) tall, tapering from radius 4 to 2.5, red and white stripes
## over its top third and two blinking red lights at the rim.
static func chimney(spec: Dictionary) -> Node3D:
	var height: float = spec.get("height", 95.0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("chimney:%s" % height, _chimney_mesh.bind(height)), Vector3.ZERO)
	_cylinder_shape(body, 4.0, height, Vector3.ZERO)
	_add_blink(body)
	return body


## A fairground wheel of `radius` (18) on A-frame legs over a platform: a 24-sided rim with spokes and
## coloured bulbs, turning once in 90 s, and 12 gondolas that hang upright as it turns.
static func ferris_wheel(spec: Dictionary) -> Node3D:
	var radius: float = spec.get("radius", 18.0)
	var hub := Vector3(0, radius + 4.0, 0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("ferris_frame:%s" % radius, _ferris_frame.bind(radius)), Vector3.ZERO)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = hub
	body.add_child(wheel)
	MeshKit.add_mesh(wheel, "Mesh", _mesh("ferris_wheel:%s" % radius, _ferris_wheel_mesh.bind(radius)), Vector3.ZERO)
	var turn := FerrisTurn.new()
	turn.name = "Turn"
	turn.wheel = wheel
	turn.hub = hub
	turn.radius = radius
	for i in FERRIS_GONDOLAS:
		var paint := i % GONDOLA_PAINTS.size()
		var gondola := MeshKit.add_mesh(body, "Gondola%d" % i, _mesh("gondola:%d" % paint, _gondola_mesh.bind(GONDOLA_PAINTS[paint])), Vector3.ZERO)
		turn.gondolas.append(gondola)
	body.add_child(turn)
	turn._process(0.0)
	MeshKit.add_box_shape(body, Vector3(radius * 1.5, 1.5, 10), Vector3(0, -0.5, 0))
	for leg in _ferris_legs(radius):
		_beam_shape(body, leg[0], leg[1], 0.8)
	return body


## A coastal lighthouse `height` (24) tall: a white tapering tower with two red bands, a railed
## gallery, a glazed lantern with a warm lamp and a slowly sweeping beam, and the keeper's cottage.
static func lighthouse(spec: Dictionary) -> Node3D:
	var height: float = spec.get("height", 24.0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("lighthouse:%s" % height, _lighthouse_mesh.bind(height)), Vector3.ZERO)
	var beam := Node3D.new()
	beam.name = "Beam"
	beam.position = Vector3(0, height + 1.5, 0)
	body.add_child(beam)
	var ray := MeshKit.add_mesh(beam, "Mesh", _mesh("beam", _beam_mesh), Vector3.ZERO)
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(Spin.new(beam, Vector3.UP, BEAM_RATE))
	var glow := NightGlow.new()
	glow.name = "NightGlow"
	glow.mat = material(&"beam")
	glow.beam = beam
	body.add_child(glow)
	glow._process(0.0)
	_cylinder_shape(body, 3.2, height, Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(8, 3.2, 6), Vector3(9.5, 0, 0))
	return body


## A village church: a nave `size` (14 wide, 10 to the eaves, 28 long along Z) under a steep slate
## roof, and at its front (-Z) end a 7 m square tower with a clock and a spire with a cross to ~44 m.
static func church(spec: Dictionary) -> Node3D:
	var size: Vector3 = spec.get("size", Vector3(14, 10, 28))
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("church:%s" % size, _church_mesh.bind(size)), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(size.x, size.y + size.x * 0.375, size.z), Vector3(0, 0, 3.5))
	MeshKit.add_box_shape(body, Vector3(7, 26, 7), Vector3(0, 0, 3.5 - size.z / 2.0 - 3.5))
	return body


## A ruined hilltop castle about 50 x 40: broken curtain walls 4 to 9 m high with gaps, a 20 m keep
## with a jagged top and a 14 m round corner tower. `seed` picks where the walls have fallen.
static func castle_ruin(spec: Dictionary) -> Node3D:
	var seed: int = spec.get("seed", 0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("castle:%d" % seed, _castle_mesh.bind(seed)), Vector3.ZERO)
	for piece: AABB in _castle_walls(seed):
		MeshKit.add_box_shape(body, piece.size, piece.position + Vector3(piece.size.x / 2.0, 0, piece.size.z / 2.0))
	MeshKit.add_box_shape(body, Vector3(10, 22, 10), Vector3(-14, -FOOTING, -9))
	_cylinder_shape(body, 4.6, 14.0, Vector3(21, 0, 16))
	return body


## A modern wind turbine: a white tower `height` (60) tall, a nacelle and three 24 m blades turning
## at about 12 rpm, the rotor on the front (-Z) side.
static func wind_turbine(spec: Dictionary) -> Node3D:
	var height: float = spec.get("height", 60.0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("turbine:%s" % height, _turbine_mesh.bind(height)), Vector3.ZERO)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, height + 1.2, -3.4)
	body.add_child(rotor)
	MeshKit.add_mesh(rotor, "Mesh", _mesh("rotor", _rotor_mesh), Vector3.ZERO)
	var seed: int = spec.get("seed", 0)
	body.add_child(Spin.new(rotor, Vector3.BACK, TURBINE_RATE, fposmod(seed * 0.7, TAU)))
	_cylinder_shape(body, 1.9, height, Vector3.ZERO)
	return body


## A concrete gravity dam `span` (270) long along X and `height` (70) to its flat crest: the upstream
## face is vertical at z = 0 and the downstream face slopes from `thickness_top` (10) at the crest to
## `thickness_base` (45) at the base, which reaches 8 m below `at` so uneven ground shows no gap.
## Darker lift joints mark every 6 m. The crest road is built elsewhere.
static func dam(spec: Dictionary) -> Node3D:
	var span: float = spec.get("span", 270.0)
	var height: float = spec.get("height", 70.0)
	var top: float = spec.get("thickness_top", 10.0)
	var base: float = spec.get("thickness_base", 45.0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("dam:%s:%s:%s:%s" % [span, height, top, base], _dam_mesh.bind(span, height, top, base)), Vector3.ZERO)
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [-span / 2.0, span / 2.0]:
		for p in _dam_section(height, top, base):
			points.append(Vector3(x, p.y, p.x))
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	return body


## A rusty old water tower: four braced legs carrying a cylindrical tank (radius 5, 8 m tall) at
## 18 m under a conical roof.
static func water_tower(spec: Dictionary) -> Node3D:
	var seed: int = spec.get("seed", 0)
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("water_tower:%d" % posmod(seed, 4), _water_tower_mesh.bind(posmod(seed, 4))), Vector3.ZERO)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			MeshKit.add_box_shape(body, Vector3(0.7, 18, 0.7), Vector3(sx * 3.4, 0, sz * 3.4))
	return body


## A small airfield control tower: a 5 m square concrete shaft 14 m tall, a wider glazed cab with a
## flat roof and mast, and an orange and white windsock on a pole beside it.
static func control_tower(spec: Dictionary) -> Node3D:
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("control_tower", _control_tower_mesh), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(5, 14, 5), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(8, 3.5, 8), Vector3(0, 14, 0))
	MeshKit.add_box_shape(body, Vector3(0.4, 7, 0.4), Vector3(11, 0, 4))
	return body


## A farm grain silo: two or three (by `seed`) adjoining corrugated cylinders 16 m tall with conical
## caps, galvanised grey or pale blue, and a bucket elevator beside them.
static func silo(spec: Dictionary) -> Node3D:
	var seed: int = spec.get("seed", 0)
	var count := 2 + posmod(seed, 2)
	var blue := posmod(seed / 2, 2) == 1
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("silo:%d:%s" % [count, blue], _silo_mesh.bind(count, blue)), Vector3.ZERO)
	for i in count:
		_cylinder_shape(body, 3.5, 16.0, Vector3(_silo_x(i, count), 0, 0))
	MeshKit.add_box_shape(body, Vector3(1.4, 23, 1.4), Vector3(_silo_x(count - 1, count) + 5.0, 0, 0))
	return body


## A truck-stop sign: a 22 m pole carrying a brightly painted 8 x 4 board with glowing edging.
static func sign_mast(spec: Dictionary) -> Node3D:
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("sign_mast", _sign_mast_mesh), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(0.9, 22, 0.9), Vector3.ZERO)
	return body


## A wooden pier out to sea along -Z: a walkway `width` (8) wide with its deck `deck` (3.2) above
## `at`, piles every 6 m reaching 12 m below the deck, railings both sides, and a square head
## `head` (44) wide centred `length` (220) out, where a ferris wheel stands. Deck and rails collide.
static func pier(spec: Dictionary) -> Node3D:
	var length: float = spec.get("length", 220.0)
	var width: float = spec.get("width", 8.0)
	var deck: float = spec.get("deck", 3.2)
	var head: float = spec.get("head", 44.0)
	var walk := length - head / 2.0
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("pier:%s:%s:%s:%s" % [length, width, deck, head], _pier_mesh.bind(length, width, deck, head)), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(width, 1.0, walk), Vector3(0, deck - 1.0, -walk / 2.0))
	MeshKit.add_box_shape(body, Vector3(head, 1.0, head), Vector3(0, deck - 1.0, -length))
	for rail in _pier_rails(length, width, head):
		var a: Vector3 = rail[0]
		var b: Vector3 = rail[1]
		MeshKit.add_box_shape(body, Vector3(maxf(absf(b.x - a.x), 0.15), 1.1, maxf(absf(b.z - a.z), 0.15)), (a + b) / 2.0 + Vector3(0, deck, 0))
	return body


## World position of the centre of the pier head's deck surface for a pier `spec`.
static func pier_head_centre(spec: Dictionary) -> Vector3:
	var at: Vector3 = spec.get("at", Vector3.ZERO)
	var yaw: float = spec.get("yaw", 0.0)
	return at + Basis(Vector3.UP, yaw) * Vector3(0, spec.get("deck", 3.2), -spec.get("length", 220.0))


## A small fishing boat for a harbour, bow to -Z: a 9 x 3 hull dipping 0.8 m below the waterline at
## `at.y`, a wheelhouse and a mast, bobbing and rolling gently. `seed` picks the hull paint.
static func boat(spec: Dictionary) -> Node3D:
	var seed: int = spec.get("seed", 0)
	var paint := posmod(seed, BOAT_PAINTS.size())
	var body := _root(spec)
	var hull := Node3D.new()
	hull.name = "Hull"
	body.add_child(hull)
	MeshKit.add_mesh(hull, "Mesh", _mesh("boat:%d" % paint, _boat_mesh.bind(BOAT_PAINTS[paint])), Vector3.ZERO)
	var bob := Bob.new()
	bob.name = "Bob"
	bob.target = hull
	bob.t = seed * 1.37
	body.add_child(bob)
	bob._process(0.0)
	MeshKit.add_box_shape(body, Vector3(3, 2.0, 9), Vector3(0, -0.8, 0))
	return body


## A quarry crushing plant: a steel shed raised on 6 m legs, a 40 m covered conveyor rising 15 m up
## to it on trestles, two stacker conveyors and two conical gravel heaps.
static func crusher(spec: Dictionary) -> Node3D:
	var body := _root(spec)
	MeshKit.add_mesh(body, "Mesh", _mesh("crusher", _crusher_mesh), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(10, 14, 8), Vector3.ZERO)
	MeshKit.add_box_shape(body, Vector3(4, 3, 4), Vector3(4.0 + _CONVEYOR_RUN, -1, 0))
	for heap: Vector3 in _HEAPS:
		_cylinder_shape(body, 8.2, 2.5, heap)
		_cylinder_shape(body, 4.6, 2.5, heap + Vector3(0, 2.5, 0))
	return body


## The shared material `kind` names: &"paint" and &"glass" (vertex colours), &"blink" (red aviation
## light), &"lamp" (warm glow), &"bulbs" (unshaded vertex colours), &"steam", &"beam", &"pane".
static func material(kind: StringName) -> StandardMaterial3D:
	if not _materials.has(kind):
		var mat := StandardMaterial3D.new()
		match kind:
			&"paint", &"glass":
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = true
				mat.roughness = 0.2 if kind == &"glass" else 0.85
			&"blink":
				mat.albedo_color = Color("6a2420")
				mat.emission_enabled = true
				mat.emission = RED
				mat.emission_energy_multiplier = BLINK_ENERGY
			&"lamp":
				mat.albedo_color = LAMP
				mat.emission_enabled = true
				mat.emission = LAMP
				mat.emission_energy_multiplier = LAMP_ENERGY
			&"bulbs":
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = true
			&"steam":
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(1, 1, 1, 0.6)
			&"beam":
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.albedo_color = Color(1.0, 0.92, 0.6, 0.0)
			&"pane":
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(0.12, 0.18, 0.2, 0.45)
				mat.roughness = 0.1
		_materials[kind] = mat
	return _materials[kind]


# --- Animation ---------------------------------------------------------------------------------

## Turns `target` about a local axis at a steady rate: rotors, the lighthouse beam.
class Spin extends Node:
	var target: Node3D
	var axis := Vector3.UP
	var rate := 1.0
	var angle := 0.0

	func _init(turned: Node3D, about: Vector3, per_second: float, start := 0.0) -> void:
		name = "Spin"
		target = turned
		axis = about
		rate = per_second
		angle = start

	func _process(delta: float) -> void:
		angle = fposmod(angle + rate * delta, TAU)
		target.basis = Basis(axis, angle)


## Flashes one shared material on and off, about a second each, so every aviation light on the
## island blinks together without a light source of its own.
class Blink extends Node:
	var mat: StandardMaterial3D
	var t := 0.0

	func _init() -> void:
		# Every blinker counts from the same clock, so several sharing the material keep in step.
		t = fposmod(Time.get_ticks_msec() / 1000.0, BLINK_PERIOD)

	func _process(delta: float) -> void:
		t = fposmod(t + delta, BLINK_PERIOD)
		mat.emission_energy_multiplier = BLINK_ENERGY if t < BLINK_PERIOD / 2.0 else 0.0


## Turns the ferris wheel and keeps each gondola hanging upright under its point on the rim.
class FerrisTurn extends Node:
	var wheel: Node3D
	var gondolas: Array[Node3D] = []
	var hub := Vector3.ZERO
	var radius := 1.0
	var angle := 0.0

	func _process(delta: float) -> void:
		angle = fposmod(angle + FERRIS_RATE * delta, TAU)
		wheel.rotation.z = angle
		for i in gondolas.size():
			var a := angle + TAU * i / gondolas.size()
			gondolas[i].position = hub + Vector3(cos(a), sin(a), 0) * radius


## Steam over a cooling tower: its blobs drift and swell slowly about their rest places.
class Steam extends Node3D:
	var rest := PackedVector3Array()
	var sizes := PackedFloat32Array()
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		for i in rest.size():
			var blob := get_child(i) as Node3D
			blob.position = rest[i] + Vector3(sin(t * 0.23 + i) * 0.8, sin(t * 0.4 + i * 1.3) * 1.2, 0)
			blob.scale = Vector3.ONE * sizes[i] * (1.0 + 0.08 * sin(t * 0.5 + i * 2.1))


## A moored boat's gentle bob and roll.
class Bob extends Node:
	var target: Node3D
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		target.position.y = sin(t * 1.1) * 0.12
		target.rotation = Vector3(sin(t * 0.6 + 1.0) * 0.02, 0, sin(t * 0.8) * 0.05)


## Fades the lighthouse beam in after dark and hides it by day.
class NightGlow extends Node:
	var mat: StandardMaterial3D
	var beam: Node3D

	func _process(_delta: float) -> void:
		var night := NightLights.level()
		beam.visible = night > 0.05
		mat.albedo_color.a = 0.35 * night


# --- Meshes ------------------------------------------------------------------------------------

static func _mast_hut(height: float) -> Vector3:
	return Vector3(0, 0, -(maxf(height * 0.06, 3.0) + 4.0))


static func _mast_mesh(tools: Dictionary, height: float) -> void:
	var p := _parts(tools, &"paint")
	var b0 := maxf(height * 0.06, 3.0)
	var b1 := 0.8
	var levels := maxi(3, ceili(height / 8.0))
	var corners: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for l in levels:
		var y0 := height * l / levels
		var y1 := height * (l + 1) / levels
		var w0 := lerpf(b0, b1, y0 / height)
		var w1 := lerpf(b0, b1, y1 / height)
		var colour := CONCRETE if y1 <= height * 0.7 else (RED if l % 2 == 0 else PAPER)
		for c in 4:
			var p0 := corners[c]
			var p1 := corners[(c + 1) % 4]
			var a0 := Vector3(p0.x * w0, y0, p0.y * w0)
			var a1 := Vector3(p1.x * w0, y0, p1.y * w0)
			var c0 := Vector3(p0.x * w1, y1, p0.y * w1)
			var c1 := Vector3(p1.x * w1, y1, p1.y * w1)
			_beam(p, a0 - Vector3(0, FOOTING if l == 0 else 0.0, 0), c0, 0.5, colour, false)
			_beam(p, a0, c1, 0.2, colour, false)
			_beam(p, a1, c0, 0.2, colour, false)
			_beam(p, c0, c1, 0.25, colour, false)
	TownBuilder.cbox(p, Vector3(b1 * 2.0 + 1.2, 0.3, b1 * 2.0 + 1.2), Vector3(0, height, 0), SLATE)
	_beam(p, Vector3(0, height, 0), Vector3(0, height + 8.0, 0), 0.35, RED)
	var hut := _mast_hut(height)
	TownBuilder.cbox(p, Vector3(6, 3.0 + FOOTING, 4), hut - Vector3(0, FOOTING, 0), PALE)
	TownBuilder.cbox(p, Vector3(6.6, 0.3, 4.6), hut + Vector3(0, 3.0, 0), SLATE)
	TownBuilder.cbox(p, Vector3(1.0, 2.1, 0.08), hut + Vector3(1.6, 0, -2.0), INK)
	_beam(p, hut + Vector3(0, 2.4, 2.0), Vector3(0, 4.0, 0), 0.3, SLATE)
	var lights := _parts(tools, &"blink")
	TownBuilder.cbox(lights, Vector3(0.8, 0.8, 0.8), Vector3(0, height + 8.0, 0), RED)
	for f: float in [1.0 / 3.0, 2.0 / 3.0]:
		var w := lerpf(b0, b1, f) + 0.4
		TownBuilder.cbox(lights, Vector3(0.7, 0.7, 0.7), Vector3(w, height * f, -w), RED)


## Base radius times the hyperbola's spread at fraction `f` of the height: narrowest (0.62) at 75 %.
static func _cooling_radius(f: float, radius: float) -> float:
	var waist := 0.62
	var c := 0.75 / sqrt(1.0 / (waist * waist) - 1.0)
	return radius * waist * sqrt(1.0 + pow((f - 0.75) / c, 2.0))


static func _cooling_mesh(tools: Dictionary, height: float, radius: float) -> void:
	var p := _parts(tools, &"paint")
	var shell := 0.6
	var fs: Array[float] = [0.0, 0.07, 0.2, 0.36, 0.52, 0.66, 0.78, 0.9, 1.0]
	var profile := PackedVector2Array([Vector2(-FOOTING, radius)])
	var colours: Array = [DEEP]
	for i in fs.size():
		profile.append(Vector2(fs[i] * height, _cooling_radius(fs[i], radius)))
		# The inlet band at the foot reads dark, the top band a shade darker than the shell.
		colours.append(DEEP if i == 0 else (CONCRETE if fs[i] >= 0.9 else STONE))
	# Across the rim and back down the inside to the dark basin.
	for i in range(fs.size() - 1, -1, -1):
		profile.append(Vector2(fs[i] * height, _cooling_radius(fs[i], radius) - shell))
		colours.append(CONCRETE if i == fs.size() - 1 else SLATE)
	profile.append(Vector2(0.0, 0.0))
	colours.append(INK)
	_lathe(p, Transform3D(), profile, 16, colours)


static func _steam_blob() -> Mesh:
	if not _meshes.has("steam"):
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 1.6
		sphere.radial_segments = 8
		sphere.rings = 4
		sphere.material = material(&"steam")
		_meshes["steam"] = sphere
	return _meshes["steam"]


static func _chimney_mesh(tools: Dictionary, height: float) -> void:
	var p := _parts(tools, &"paint")
	var radius := func(y: float) -> float: return lerpf(4.0, 2.5, clampf(y / height, 0.0, 1.0))
	var profile := PackedVector2Array([Vector2(-FOOTING, 4.0), Vector2(0, 4.0), Vector2(height * 2.0 / 3.0, radius.call(height * 2.0 / 3.0))])
	var colours: Array = [CONCRETE, CONCRETE]
	var stripes := 6
	for i in stripes:
		var y := lerpf(height * 2.0 / 3.0, height, float(i + 1) / stripes)
		profile.append(Vector2(y, radius.call(y)))
		colours.append(RED if (stripes - i) % 2 == 1 else PAPER)
	profile.append_array([Vector2(height, 2.0), Vector2(height - 1.5, 2.0), Vector2(height - 1.5, 0.0)])
	colours.append_array([DEEP, INK, INK])
	_lathe(p, Transform3D(), profile, 16, colours)
	TownBuilder.cbox(p, Vector3(9.5, 1.2, 9.5), Vector3(0, -FOOTING, 0), CONCRETE.darkened(0.15))
	var lights := _parts(tools, &"blink")
	for s: float in [-1.0, 1.0]:
		TownBuilder.cbox(lights, Vector3(0.8, 0.8, 0.8), Vector3(s * 2.8, height - 1.2, 0), RED)


## The four A-frame legs, foot to top, for the mesh and the colliders.
static func _ferris_legs(radius: float) -> Array:
	var hub_y := radius + 4.0
	var legs := []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			legs.append([Vector3(sx * radius * 0.55, 1.0, sz * 3.4), Vector3(0, hub_y, sz * 2.0)])
	return legs


static func _ferris_frame(tools: Dictionary, radius: float) -> void:
	var p := _parts(tools, &"paint")
	var hub_y := radius + 4.0
	TownBuilder.cbox(p, Vector3(radius * 1.5, 1.5 + FOOTING, 10), Vector3(0, -0.5 - FOOTING, 0), CONCRETE)
	var legs := _ferris_legs(radius)
	for leg: Array in legs:
		_beam(p, leg[0], leg[1], 0.8, DEEP)
	for pair: Array in [[legs[0], legs[2]], [legs[1], legs[3]]]:
		var a: Array = pair[0]
		var b: Array = pair[1]
		_beam(p, (a[0] as Vector3).lerp(a[1], 0.35), (b[0] as Vector3).lerp(b[1], 0.35), 0.4, DEEP)
	_beam(p, Vector3(0, hub_y, -2.6), Vector3(0, hub_y, 2.6), 0.8, INK)
	var booth := Vector3(radius * 0.5, 0, -7.2)
	TownBuilder.cbox(p, Vector3(3, 2.6 + FOOTING, 2.4), booth - Vector3(0, FOOTING, 0), PAPER)
	TownBuilder.cbox(p, Vector3(3.5, 0.3, 2.9), booth + Vector3(0, 2.6, 0), RED)
	TownBuilder.cbox(p, Vector3(1.6, 0.8, 0.06), booth + Vector3(0, 1.1, -1.22), INK)


static func _ferris_wheel_mesh(tools: Dictionary, radius: float) -> void:
	var p := _parts(tools, &"paint")
	var bulbs := _parts(tools, &"bulbs")
	var bulb_paints: Array[Color] = [LAMP, RED, PAPER, SKY]
	var rim: Array[Vector3] = []
	for i in FERRIS_RIM_SIDES:
		var a := TAU * i / FERRIS_RIM_SIDES
		rim.append(Vector3(cos(a), sin(a), 0) * radius)
	for z: float in [-1.2, 1.2]:
		var off := Vector3(0, 0, z)
		for i in FERRIS_RIM_SIDES:
			var v := rim[i]
			_beam(p, v + off, rim[(i + 1) % FERRIS_RIM_SIDES] + off, 0.4, RED, false)
			TownBuilder.cbox(bulbs, Vector3(0.4, 0.4, 0.4), v * (1.0 + 0.4 / radius) + off * 1.1 - Vector3(0, 0.2, 0), bulb_paints[i % bulb_paints.size()])
			var inner := TAU * (i + 0.5) / FERRIS_RIM_SIDES
			if i % 2 == 0:
				var next := TAU * (i + 2.5) / FERRIS_RIM_SIDES
				_beam(p, Vector3(cos(inner), sin(inner), 0) * radius * 0.25 + off, Vector3(cos(next), sin(next), 0) * radius * 0.25 + off, 0.25, PAPER, false)
			# Spokes alternate sides, so they cross when seen edge on.
			if (i % 2 == 0) == (z < 0.0):
				_beam(p, off * 0.5, v + off, 0.18, PAPER, false)
	for i in range(0, FERRIS_RIM_SIDES, FERRIS_RIM_SIDES / FERRIS_GONDOLAS):
		_beam(p, rim[i] - Vector3(0, 0, 1.3), rim[i] + Vector3(0, 0, 1.3), 0.3, PAPER, false)
	TownBuilder.cbox(p, Vector3(2.2, 2.2, 3.0), Vector3(0, -1.1, 0), LAMP)


static func _gondola_mesh(tools: Dictionary, paint: Color) -> void:
	var p := _parts(tools, &"paint")
	_beam(p, Vector3.ZERO, Vector3(0, -1.0, 0), 0.14, INK, false)
	TownBuilder.cbox(p, Vector3(2.3, 0.25, 1.9), Vector3(0, -1.15, 0), PAPER)
	TownBuilder.cbox(p, Vector3(2.0, 1.6, 1.6), Vector3(0, -2.75, 0), paint)
	TownBuilder.cbox(p, Vector3(2.05, 0.55, 1.65), Vector3(0, -1.75, 0), INK)


static func _lighthouse_mesh(tools: Dictionary, height: float) -> void:
	var p := _parts(tools, &"paint")
	var r0 := 3.2
	var r1 := 2.2
	var profile := PackedVector2Array([Vector2(-FOOTING, r0)])
	var colours: Array = []
	for band: Array in [[0.0, PAPER], [0.35, PAPER], [0.45, RED], [0.7, PAPER], [0.8, RED], [1.0, PAPER]]:
		var f: float = band[0]
		profile.append(Vector2(f * (height - 0.4), lerpf(r0, r1, f)))
		colours.append(band[1])
	# The gallery: out under the deck, up its edge and in across the top.
	profile.append_array([Vector2(height - 0.4, 3.4), Vector2(height, 3.4), Vector2(height, 0.0)])
	colours.append_array([DEEP, DEEP, DEEP])
	_lathe(p, Transform3D(), profile, 12, colours)
	var rail_y := height + 1.1
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12) * 3.3
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 12) * 3.3
		_beam(p, a + Vector3(0, rail_y, 0), b + Vector3(0, rail_y, 0), 0.1, INK, false)
		_beam(p, a + Vector3(0, height, 0), a + Vector3(0, rail_y, 0), 0.1, INK, false)
	var top := Transform3D(Basis(), Vector3(0, height, 0))
	_lathe(p, top, PackedVector2Array([Vector2(0, 1.8), Vector2(0.6, 1.8)]), 8, [DEEP])
	_lathe(_parts(tools, &"pane"), top, PackedVector2Array([Vector2(0.6, 1.8), Vector2(2.4, 1.8)]), 8, [DEEP])
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * 1.8
		_beam(p, a + Vector3(0, height + 0.6, 0), a + Vector3(0, height + 2.4, 0), 0.12, INK, false)
	_lathe(_parts(tools, &"lamp"), top, PackedVector2Array([Vector2(0.6, 0.0), Vector2(0.6, 0.8), Vector2(2.1, 0.8), Vector2(2.1, 0.0)]), 8, [LAMP])
	_lathe(p, top, PackedVector2Array([Vector2(2.4, 0.0), Vector2(2.4, 2.1), Vector2(3.6, 0.0)]), 8, [INK, RED])
	TownBuilder.cbox(p, Vector3(0.4, 0.9, 0.4), Vector3(0, height + 3.4, 0), INK)
	TownBuilder.cbox(p, Vector3(1.3, 2.2, 0.3), Vector3(0, 0, -r0 + 0.12), INK)
	_gable(p, p, Vector3(8, 3.2, 6), Vector3(9.5, 0, 0), 2.2, PAPER, TERRA, false)
	TownBuilder.cbox(p, Vector3(1.0, 2.0, 0.08), Vector3(8.0, 0, -3.02), INK)
	for x: float in [10.2, 12.2]:
		TownBuilder.cbox(p, Vector3(1.0, 1.0, 0.08), Vector3(x, 1.2, -3.02), INK)
	TownBuilder.cbox(p, Vector3(0.8, 2.2, 0.8), Vector3(12.0, 3.6, 1.2), BRICK)


static func _beam_mesh(tools: Dictionary) -> void:
	var p := _parts(tools, &"beam")
	for dir: float in [-1.0, 1.0]:
		var near := 0.35
		var far := 3.5
		var z := 55.0 * dir
		var ring_a := [Vector3(near, near, 0.6 * dir), Vector3(-near, near, 0.6 * dir), Vector3(-near, -near, 0.6 * dir), Vector3(near, -near, 0.6 * dir)]
		var ring_b := [Vector3(far, far, z), Vector3(-far, far, z), Vector3(-far, -far, z), Vector3(far, -far, z)]
		for i in 4:
			var j := (i + 1) % 4
			_poly(p, [ring_a[i], ring_a[j], ring_b[j], ring_b[i]], (ring_b[i] as Vector3) + ring_b[j] - Vector3(0, 0, z * 2.0), Color.WHITE)


static func _church_mesh(tools: Dictionary, size: Vector3) -> void:
	var p := _parts(tools, &"paint")
	var nave_z := 3.5
	var front := nave_z - size.z / 2.0
	_gable(p, p, Vector3(size.z, size.y, size.x), Vector3(0, 0, nave_z), size.x * 0.75, PALE, DEEP, true)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var z := front + size.z * (i + 0.75) / 4.5
			TownBuilder.cbox(p, Vector3(0.1, size.y * 0.45, 1.0), Vector3(s * (size.x / 2.0 + 0.02), size.y * 0.25, z), INK)
	TownBuilder.cbox(p, Vector3(1.4, size.y * 0.55, 0.1), Vector3(0, size.y * 0.3, nave_z + size.z / 2.0 + 0.02), INK)
	var tower := Vector3(0, 0, front - 3.5)
	TownBuilder.cbox(p, Vector3(7, 26 + FOOTING, 7), tower - Vector3(0, FOOTING, 0), PALE)
	TownBuilder.cbox(p, Vector3(7.6, 0.6, 7.6), tower + Vector3(0, 26, 0), STONE)
	TownBuilder.cbox(p, Vector3(7.6, 0.8, 7.6), tower - Vector3(0, FOOTING - 0.6, 0), STONE)
	for face: Array in [[Vector3(0, 0, -3.52), Vector3(1.0, 0, 0.1)], [Vector3(0, 0, 3.52), Vector3(1.0, 0, 0.1)], [Vector3(3.52, 0, 0), Vector3(0.1, 0, 1.0)], [Vector3(-3.52, 0, 0), Vector3(0.1, 0, 1.0)]]:
		var at: Vector3 = face[0]
		var slit: Vector3 = face[1]
		TownBuilder.cbox(p, Vector3(slit.x, 3.2, slit.z), tower + at + Vector3(0, 21.5, 0), INK)
	TownBuilder.cbox(p, Vector3(2.0, 3.6, 0.1), tower + Vector3(0, 0, -3.52), INK)
	var clock := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), tower + Vector3(0, 17.0, -3.5))
	_lathe(p, clock, PackedVector2Array([Vector2(0.0, 1.6), Vector2(0.06, 1.6), Vector2(0.06, 0.0)]), 12, [INK, INK])
	_lathe(p, clock, PackedVector2Array([Vector2(0.06, 1.3), Vector2(0.1, 1.3), Vector2(0.1, 0.0)]), 12, [PAPER, PAPER])
	TownBuilder.cbox(p, Vector3(0.14, 1.0, 0.08), tower + Vector3(0, 17.0, -3.64), INK)
	_beam(p, tower + Vector3(0, 17.0, -3.64), tower + Vector3(0.6, 17.35, -3.64), 0.14, INK)
	_lathe(p, Transform3D(Basis(), tower + Vector3(0, 26.6, 0)), PackedVector2Array([Vector2(0, 3.6), Vector2(15.4, 0.0)]), 8, [DEEP])
	TownBuilder.cbox(p, Vector3(0.3, 2.6, 0.3), tower + Vector3(0, 41.6, 0), OCHRE)
	TownBuilder.cbox(p, Vector3(1.4, 0.3, 0.3), tower + Vector3(0, 43.2, 0), OCHRE)


## The castle's standing wall pieces, each an AABB from 2 m below ground to its broken top.
static func _castle_walls(seed: int) -> Array[AABB]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array[AABB] = []
	var hx := 25.0
	var hz := 20.0
	var corners: Array[Vector3] = [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	for e in 4:
		var a := corners[e]
		var b := corners[(e + 1) % 4]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var s := 0.0
		while s < length - 1.0:
			var seg := minf(rng.randf_range(4.0, 10.0), length - s)
			# The front wall keeps a gateway in its middle; elsewhere one stretch in five has fallen.
			var gate := e == 0 and absf(s + seg / 2.0 - length / 2.0) < 4.0
			if not gate and rng.randf() > 0.2:
				var h := rng.randf_range(4.0, 9.0)
				var c := a + dir * (s + seg / 2.0)
				var size := Vector3(absf(dir.x) * seg + absf(dir.z) * 2.0, h + FOOTING, absf(dir.z) * seg + absf(dir.x) * 2.0)
				out.append(AABB(c - Vector3(size.x / 2.0, FOOTING, size.z / 2.0), size))
			s += seg
	return out


static func _castle_mesh(tools: Dictionary, seed: int) -> void:
	var p := _parts(tools, &"paint")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 1
	for piece: AABB in _castle_walls(seed):
		var foot := piece.position + Vector3(piece.size.x / 2.0, 0, piece.size.z / 2.0)
		TownBuilder.cbox(p, piece.size, foot, STONE.darkened(rng.randf_range(0.0, 0.14)))
		# Taller stretches keep some of their battlements.
		if piece.size.y > 8.0:
			var along := Vector3.RIGHT if piece.size.x > piece.size.z else Vector3.BACK
			var length := maxf(piece.size.x, piece.size.z)
			var n := floori(length / 2.4)
			for i in n:
				if rng.randf() < 0.65:
					var off := along * (-length / 2.0 + 1.2 + i * 2.4)
					var dims := Vector3(1.2, 1.4, 2.0) if along == Vector3.RIGHT else Vector3(2.0, 1.4, 1.2)
					TownBuilder.cbox(p, dims, foot + off + Vector3(0, piece.size.y, 0), STONE.darkened(0.08))
	var keep := Vector3(-14, 0, -9)
	TownBuilder.cbox(p, Vector3(10, 20 + FOOTING, 10), keep - Vector3(0, FOOTING, 0), STONE.darkened(0.06))
	for side in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * side / 4)
		var right := out.cross(Vector3.UP)
		for i in 4:
			if rng.randf() < 0.7:
				var at := keep + out * 4.5 + right * (-3.6 + i * 2.4) + Vector3(0, 20, 0)
				var dims := Vector3(absf(right.x) * 1.4 + absf(out.x) * 1.0, 1.8, absf(right.z) * 1.4 + absf(out.z) * 1.0)
				TownBuilder.cbox(p, dims, at, STONE.darkened(0.1))
		for y: float in [8.0, 14.0]:
			var slit := Vector3(absf(right.x) * 0.6 + absf(out.x) * 0.1, 1.8, absf(right.z) * 0.6 + absf(out.z) * 0.1)
			TownBuilder.cbox(p, slit, keep + out * 5.02 + Vector3(0, y, 0), INK)
	TownBuilder.cbox(p, Vector3(2.4, 3.4, 0.12), keep + Vector3(0, 0, 5.02), INK)
	var tower := Vector3(21, 0, 16)
	_lathe(p, Transform3D(Basis(), tower), PackedVector2Array([Vector2(-FOOTING, 4.8), Vector2(0, 4.8), Vector2(14, 4.3), Vector2(14, 3.3), Vector2(12.5, 3.3), Vector2(12.5, 0)]), 10,
		[STONE.darkened(0.1), STONE.darkened(0.04), STONE.darkened(0.1), DEEP, DEEP])
	for i in 10:
		if rng.randf() < 0.6:
			var a := TAU * (i + 0.5) / 10
			TownBuilder.cbox(p, Vector3(1.2, 1.4, 1.2), tower + Vector3(cos(a), 0, sin(a)) * 3.8 + Vector3(0, 14, 0), STONE.darkened(0.1))


static func _turbine_mesh(tools: Dictionary, height: float) -> void:
	var p := _parts(tools, &"paint")
	_lathe(p, Transform3D(), PackedVector2Array([Vector2(-FOOTING, 2.0), Vector2(0, 2.0), Vector2(1.2, 1.9), Vector2(height, 1.0)]), 12, [CONCRETE, STONE, PAPER])
	TownBuilder.cbox(p, Vector3(5.6, 1.2 + FOOTING, 5.6), Vector3(0, -FOOTING, 0), CONCRETE)
	TownBuilder.cbox(p, Vector3(3.0, 3.0, 8.0), Vector3(0, height - 0.3, 1.0), PAPER)
	TownBuilder.cbox(p, Vector3(3.05, 0.4, 8.05), Vector3(0, height + 0.8, 1.0), RED)


static func _rotor_mesh(tools: Dictionary) -> void:
	var p := _parts(tools, &"paint")
	_lathe(p, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, 0.4)), PackedVector2Array([Vector2(0, 0), Vector2(0, 1.3), Vector2(1.6, 1.2), Vector2(3.0, 0.0)]), 8, [PAPER])
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2.0
		var d := Vector3(cos(a), sin(a), 0)
		var w := Vector3(-sin(a), cos(a), 0)
		# Pitched about 15 degrees, so the blades show an edge and a face.
		var chord := w * cos(0.26) + Vector3.BACK * sin(0.26)
		var thick := chord.cross(d).normalized()
		var root := d * 1.0 + Vector3(0, 0, -0.9)
		var tip := d * 24.0 + Vector3(0, 0, -0.9)
		var ra: Array[Vector3] = [chord * 1.0 + thick * 0.25, -chord * 0.8 + thick * 0.25, -chord * 0.8 - thick * 0.25, chord * 1.0 - thick * 0.25]
		var ta: Array[Vector3] = [chord * 0.25 + thick * 0.06, -chord * 0.15 + thick * 0.06, -chord * 0.15 - thick * 0.06, chord * 0.25 - thick * 0.06]
		for i in 4:
			var j := (i + 1) % 4
			_poly(p, [root + ra[i], root + ra[j], tip + ta[j], tip + ta[i]], ra[i] + ra[j], PAPER if i % 2 == 0 else STONE)
		_poly(p, [tip + ta[0], tip + ta[1], tip + ta[2], tip + ta[3]], d, RED)


## The dam's cross-section as (z, y) corners: upstream foot, crest upstream, crest downstream, downstream foot.
static func _dam_section(height: float, top: float, base: float) -> PackedVector2Array:
	var run := (base - top) / height
	return PackedVector2Array([Vector2(0, DAM_FOOT), Vector2(0, height), Vector2(top, height), Vector2(top + (height - DAM_FOOT) * run, DAM_FOOT)])


static func _dam_mesh(tools: Dictionary, span: float, height: float, top: float, base: float) -> void:
	var p := _parts(tools, &"paint")
	var hx := span / 2.0
	var run := (base - top) / height
	var joint := 0.45
	var levels := PackedFloat32Array([DAM_FOOT])
	var y := DAM_LIFT
	while y < height - 1.0:
		levels.append(y)
		y += DAM_LIFT
	levels.append(height)
	var blocks := maxi(1, roundi(span / 15.0))
	for j in levels.size() - 1:
		var bands: Array = [[levels[j] + (joint if j > 0 else 0.0), levels[j + 1], false]]
		if j > 0:
			bands.append([levels[j], levels[j] + joint, true])
		for k in blocks:
			var x0 := -hx + span * k / blocks
			var x1 := -hx + span * (k + 1) / blocks
			var tone := STONE.darkened(0.1 * (1.0 - clampf(levels[j] / height, 0.0, 1.0)) + 0.05 * _hash(k, j))
			for band: Array in bands:
				var y0: float = band[0]
				var y1: float = band[1]
				var colour := CONCRETE.darkened(0.1) if band[2] else tone
				_poly(p, [Vector3(x0, y1, 0), Vector3(x1, y1, 0), Vector3(x1, y0, 0), Vector3(x0, y0, 0)], Vector3.FORWARD, colour)
				var z0 := top + (height - y0) * run
				var z1 := top + (height - y1) * run
				_poly(p, [Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z0), Vector3(x1, y0, z0)], Vector3(0, run, 1), colour)
	var section := _dam_section(height, top, base)
	_poly(p, [Vector3(-hx, height, 0), Vector3(hx, height, 0), Vector3(hx, height, top), Vector3(-hx, height, top)], Vector3.UP, PALE)
	_poly(p, [Vector3(-hx, DAM_FOOT, 0), Vector3(hx, DAM_FOOT, 0), Vector3(hx, DAM_FOOT, section[3].x), Vector3(-hx, DAM_FOOT, section[3].x)], Vector3.DOWN, CONCRETE)
	for s: float in [-1.0, 1.0]:
		var pts := []
		for c in section:
			pts.append(Vector3(s * hx, c.y, c.x))
		_poly(p, pts, Vector3(s, 0, 0), STONE.darkened(0.06))


static func _water_tower_mesh(tools: Dictionary, seed: int) -> void:
	var p := _parts(tools, &"paint")
	var rust := TERRA.darkened(0.1)
	var levels: Array[float] = [-FOOTING, 6.0, 12.0, 18.0]
	var spread := func(y: float) -> float: return lerpf(3.6, 3.1, maxf(y, 0.0) / 18.0)
	var corners: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for l in levels.size() - 1:
		var y0 := levels[l]
		var y1 := levels[l + 1]
		var w0: float = spread.call(y0)
		var w1: float = spread.call(y1)
		for c in 4:
			var p0 := corners[c]
			var p1 := corners[(c + 1) % 4]
			var a0 := Vector3(p0.x * w0, y0, p0.y * w0)
			var c0 := Vector3(p0.x * w1, y1, p0.y * w1)
			var c1 := Vector3(p1.x * w1, y1, p1.y * w1)
			_beam(p, a0, c0, 0.5, DEEP, false)
			_beam(p, c0, c1, 0.25, DEEP, false)
			if l > 0:
				var a1 := Vector3(p1.x * w0, y0, p1.y * w0)
				_beam(p, a0, c1, 0.12, DEEP, false)
				_beam(p, a1, c0, 0.12, DEEP, false)
	_beam(p, Vector3(3.6, 0, -3.0), Vector3(3.1, 18, -2.6), 0.2, INK, false)
	_lathe(p, Transform3D(Basis(Vector3.UP, 0.13 * seed), Vector3.ZERO),
		PackedVector2Array([Vector2(17.7, 0.0), Vector2(17.7, 5.8), Vector2(18.0, 5.8), Vector2(18.0, 5.0), Vector2(20.0, 5.0), Vector2(26.0, 5.0), Vector2(26.0, 5.4), Vector2(28.8, 0.0)]), 12,
		[DEEP, DEEP, DEEP, rust.darkened(0.25), rust, BRICK, BRICK.darkened(0.15)], 0.18)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12) * 5.7
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 12) * 5.7
		_beam(p, a + Vector3(0, 19.0, 0), b + Vector3(0, 19.0, 0), 0.1, INK, false)
		if i % 2 == 0:
			_beam(p, a + Vector3(0, 18.0, 0), a + Vector3(0, 19.0, 0), 0.1, INK, false)


static func _control_tower_mesh(tools: Dictionary) -> void:
	var p := _parts(tools, &"paint")
	TownBuilder.cbox(p, Vector3(5, 14 + FOOTING, 5), Vector3(0, -FOOTING, 0), PALE)
	TownBuilder.cbox(p, Vector3(1.4, 2.4, 0.1), Vector3(0, 0, -2.52), INK)
	for y: float in [4.0, 8.0, 11.5]:
		TownBuilder.cbox(p, Vector3(0.8, 1.2, 0.1), Vector3(1.2, y, -2.52), INK)
	TownBuilder.cbox(p, Vector3(8, 0.8, 8), Vector3(0, 14, 0), PALE)
	TownBuilder.cbox(_parts(tools, &"glass"), Vector3(7.8, 2.2, 7.8), Vector3(0, 14.8, 0), DEEP)
	for sx: float in [-1.0, 0.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			TownBuilder.cbox(p, Vector3(0.25, 2.2, 0.25), Vector3(sx * 3.9, 14.8, sz * 3.9), PALE)
			TownBuilder.cbox(p, Vector3(0.25, 2.2, 0.25), Vector3(sz * 3.9, 14.8, sx * 3.9), PALE)
	TownBuilder.cbox(p, Vector3(8.6, 0.5, 8.6), Vector3(0, 17.0, 0), CONCRETE)
	_beam(p, Vector3(1.5, 17.5, 1.5), Vector3(1.5, 22.5, 1.5), 0.2, INK)
	TownBuilder.cbox(p, Vector3(0.5, 0.5, 0.5), Vector3(1.5, 22.5, 1.5), RED)
	TownBuilder.cbox(p, Vector3(1.6, 1.0, 1.2), Vector3(-2.0, 17.5, -1.5), SLATE)
	var pole := Vector3(11, 0, 4)
	_beam(p, pole - Vector3(0, FOOTING, 0), pole + Vector3(0, 7.2, 0), 0.25, PAPER)
	var sock := Transform3D(Basis(Vector3.BACK, -PI / 2.0 - 0.25), pole + Vector3(0, 6.8, 0))
	_lathe(p, sock, PackedVector2Array([Vector2(0, 0.6), Vector2(1.0, 0.54), Vector2(2.0, 0.47), Vector2(3.0, 0.4), Vector2(4.0, 0.34), Vector2(5.0, 0.28)]), 8,
		[ORANGE, PAPER, ORANGE, PAPER, ORANGE])
	# Inside too, so the open mouth isn't see-through.
	_lathe(p, sock, PackedVector2Array([Vector2(5.0, 0.26), Vector2(0, 0.58)]), 8, [ORANGE.darkened(0.3)])


static func _silo_x(i: int, count: int) -> float:
	return (i - (count - 1) / 2.0) * 7.1


static func _silo_mesh(tools: Dictionary, count: int, blue: bool) -> void:
	var p := _parts(tools, &"paint")
	var sheet := SKY if blue else GALVANISED
	var profile := PackedVector2Array([Vector2(-FOOTING, 3.5)])
	var colours: Array = []
	for i in 9:
		profile.append(Vector2(i * 2.0, 3.5))
		colours.append(sheet.darkened(0.06 if i % 2 == 0 else 0.0))
	profile.append_array([Vector2(16.0, 3.75), Vector2(19.0, 0.7), Vector2(19.5, 0.7), Vector2(19.5, 0.0)])
	colours.append_array([sheet.darkened(0.2), sheet.lightened(0.1), sheet.darkened(0.2), sheet.darkened(0.2)])
	for i in count:
		_lathe(p, Transform3D(Basis(), Vector3(_silo_x(i, count), 0, 0)), profile, 12, colours)
	var leg := Vector3(_silo_x(count - 1, count) + 5.0, 0, 0)
	TownBuilder.cbox(p, Vector3(1.4, 23 + FOOTING, 1.4), leg - Vector3(0, FOOTING, 0), CONCRETE)
	TownBuilder.cbox(p, Vector3(2.2, 1.6, 2.0), leg + Vector3(0, 23, 0), RED)
	for i in count:
		_beam(p, leg + Vector3(-0.8, 23.4, 0), Vector3(_silo_x(i, count), 19.6, 0), 0.35, CONCRETE.darkened(0.1))


static func _sign_mast_mesh(tools: Dictionary) -> void:
	var p := _parts(tools, &"paint")
	# The board hangs just in front (-Z) of the pole, which runs up behind it.
	var board := Vector3(0, 20, -0.85)
	_lathe(p, Transform3D(), PackedVector2Array([Vector2(-FOOTING, 0.45), Vector2(23.0, 0.45), Vector2(23.0, 0.0)]), 8, [SLATE])
	TownBuilder.cbox(p, Vector3(1.6, 0.6 + FOOTING, 1.6), Vector3(0, -FOOTING, 0), CONCRETE)
	for s: float in [-1.0, 1.0]:
		_beam(p, Vector3(0, 17.5, 0), board + Vector3(s * 3.0, 0, 0.2), 0.25, SLATE)
		_beam(p, Vector3(0, 22.5, 0), board + Vector3(s * 3.0, 2.5, 0.25), 0.2, SLATE)
	TownBuilder.cbox(p, Vector3(8, 4, 0.6), board, RED)
	TownBuilder.cbox(p, Vector3(7.0, 1.3, 0.7), board + Vector3(0, 1.8, 0), LAMP)
	TownBuilder.cbox(p, Vector3(2.2, 1.0, 0.72), board + Vector3(-2.2, 0.5, 0), PAPER)
	TownBuilder.cbox(p, Vector3(3.6, 0.5, 0.72), board + Vector3(1.4, 0.75, 0), INK)
	var edge := _parts(tools, &"lamp")
	TownBuilder.cbox(edge, Vector3(8.4, 0.22, 0.8), board - Vector3(0, 0.2, 0), LAMP)
	TownBuilder.cbox(edge, Vector3(8.4, 0.22, 0.8), board + Vector3(0, 3.98, 0), LAMP)
	for s: float in [-1.0, 1.0]:
		TownBuilder.cbox(edge, Vector3(0.22, 4.0, 0.8), board + Vector3(s * 4.09, 0, 0), LAMP)


## The pier's railings as (from, to) pairs at deck level, in the pier's own frame.
static func _pier_rails(length: float, width: float, head: float) -> Array:
	var walk := length - head / 2.0
	var hx := width / 2.0
	var hh := head / 2.0
	var far := -length - hh
	var near := -walk
	return [
		[Vector3(-hx, 0, 0), Vector3(-hx, 0, near)], [Vector3(hx, 0, 0), Vector3(hx, 0, near)],
		[Vector3(-hh, 0, near), Vector3(-hx, 0, near)], [Vector3(hx, 0, near), Vector3(hh, 0, near)],
		[Vector3(-hh, 0, near), Vector3(-hh, 0, far)], [Vector3(hh, 0, near), Vector3(hh, 0, far)],
		[Vector3(-hh, 0, far), Vector3(hh, 0, far)],
	]


static func _pier_mesh(tools: Dictionary, length: float, width: float, deck: float, head: float) -> void:
	var p := _parts(tools, &"paint")
	var walk := length - head / 2.0
	var plank := WOOD.lightened(0.18)
	var pile := WOOD.darkened(0.3)
	TownBuilder.cbox(p, Vector3(width, 0.5, walk), Vector3(0, deck - 0.5, -walk / 2.0), plank)
	TownBuilder.cbox(p, Vector3(head, 0.5, head), Vector3(0, deck - 0.5, -length), plank)
	var piles := floori(walk / 6.0)
	for i in piles + 1:
		var z := -i * 6.0
		for s: float in [-1.0, 1.0]:
			TownBuilder.cbox(p, Vector3(0.45, 11.5, 0.45), Vector3(s * (width / 2.0 - 0.4), deck - 12.0, z), pile)
		TownBuilder.cbox(p, Vector3(width + 0.6, 0.4, 0.5), Vector3(0, deck - 0.9, z), WOOD)
		if i % 2 == 0:
			for s: float in [-1.0, 1.0]:
				TownBuilder.cbox(p, Vector3(0.18, 1.1, 0.18), Vector3(s * width / 2.0, deck, z), PAPER)
	var grid := 6
	for i in grid:
		for j in grid:
			var at := Vector3(-head / 2.0 + 1.0 + (head - 2.0) * i / (grid - 1), deck - 12.0, -length - head / 2.0 + 1.0 + (head - 2.0) * j / (grid - 1))
			TownBuilder.cbox(p, Vector3(0.5, 11.5, 0.5), at, pile)
	for rail: Array in _pier_rails(length, width, head):
		var a: Vector3 = rail[0]
		var b: Vector3 = rail[1]
		var span := Vector3(maxf(absf(b.x - a.x), 0.12), 0.12, maxf(absf(b.z - a.z), 0.12))
		var mid := (a + b) / 2.0
		TownBuilder.cbox(p, span, mid + Vector3(0, deck + 1.0, 0), PAPER)
		TownBuilder.cbox(p, span, mid + Vector3(0, deck + 0.5, 0), PAPER)
		if absf(b.z - a.z) < head + 1.0:
			var posts := maxi(1, floori(a.distance_to(b) / 11.0))
			for k in posts + 1:
				TownBuilder.cbox(p, Vector3(0.18, 1.1, 0.18), a.lerp(b, float(k) / posts) + Vector3(0, deck, 0), PAPER)


static func _boat_mesh(tools: Dictionary, paint: Color) -> void:
	var p := _parts(tools, &"paint")
	var antifoul := BRICK.darkened(0.2)
	var deck := 0.9
	var keel := -0.8
	# Gunwale and keel outlines: stern, midships, bow.
	var top := func(s: float) -> Array: return [Vector3(s * 1.5, deck, 4.5), Vector3(s * 1.5, deck, -1.0), Vector3(0, deck + 0.3, -4.6)]
	var bottom := func(s: float) -> Array: return [Vector3(s * 0.7, keel, 4.1), Vector3(s * 0.7, keel, -1.0), Vector3(0, keel + 0.2, -3.9)]
	for s: float in [-1.0, 1.0]:
		var t: Array = top.call(s)
		var b: Array = bottom.call(s)
		for k in 2:
			var hint := Vector3(s, 0, 0) if k == 0 else Vector3(s, 0, -1)
			# Split at the waterline: paint above, antifouling below.
			var ta: Vector3 = t[k]
			var tb: Vector3 = t[k + 1]
			var ba: Vector3 = b[k]
			var bb: Vector3 = b[k + 1]
			var wa := ta.lerp(ba, ta.y / (ta.y - ba.y))
			var wb := tb.lerp(bb, tb.y / (tb.y - bb.y))
			_poly(p, [ta, tb, wb, wa], hint, paint)
			_poly(p, [wa, wb, bb, ba], hint, antifoul)
		_beam(p, t[0] + Vector3(0, 0.1, 0), t[1] + Vector3(0, 0.1, 0), 0.2, PAPER, false)
		_beam(p, t[1] + Vector3(0, 0.1, 0), t[2] + Vector3(0, 0.1, 0), 0.2, PAPER, false)
	var tl: Array = top.call(-1.0)
	var tr: Array = top.call(1.0)
	var bl: Array = bottom.call(-1.0)
	var br: Array = bottom.call(1.0)
	var wl := (tl[0] as Vector3).lerp(bl[0], 0.9 / 1.7)
	var wr := (tr[0] as Vector3).lerp(br[0], 0.9 / 1.7)
	_poly(p, [tl[0], tr[0], wr, wl], Vector3.BACK, paint)
	_poly(p, [wl, wr, br[0], bl[0]], Vector3.BACK, antifoul)
	_poly(p, [tl[0], tl[1], tl[2], tr[1], tr[0]], Vector3.UP, WOOD.lightened(0.15))
	_poly(p, [bl[0], bl[1], bl[2], br[1], br[0]], Vector3.DOWN, antifoul)
	TownBuilder.cbox(p, Vector3(2.2, 1.9, 2.4), Vector3(0, deck, 1.4), PAPER)
	TownBuilder.cbox(p, Vector3(2.26, 0.55, 2.0), Vector3(0, deck + 1.05, 1.3), DEEP)
	TownBuilder.cbox(p, Vector3(2.5, 0.15, 2.8), Vector3(0, deck + 1.9, 1.4), paint)
	TownBuilder.cbox(p, Vector3(1.4, 0.7, 0.9), Vector3(0, deck, 3.7), INK)
	_beam(p, Vector3(0, deck, -1.8), Vector3(0, deck + 6.0, -1.8), 0.18, PAPER)
	_beam(p, Vector3(0, deck + 1.2, -1.8), Vector3(0, deck + 3.2, -4.2), 0.12, PAPER)
	TownBuilder.cbox(p, Vector3(0.6, 0.4, 0.06), Vector3(0, deck + 5.0, -1.8), RED)


static func _crusher_mesh(tools: Dictionary) -> void:
	var p := _parts(tools, &"paint")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_beam(p, Vector3(sx * 4.6, -FOOTING, sz * 3.6), Vector3(sx * 4.6, 6.0, sz * 3.6), 0.6, DEEP)
		_beam(p, Vector3(sx * 4.6, 0.5, -3.6), Vector3(sx * 4.6, 5.6, 3.6), 0.25, DEEP, false)
		_beam(p, Vector3(sx * 4.6, 0.5, 3.6), Vector3(sx * 4.6, 5.6, -3.6), 0.25, DEEP, false)
	TownBuilder.cbox(p, Vector3(10, 8, 8), Vector3(0, 6, 0), OCHRE)
	TownBuilder.cbox(p, Vector3(10.1, 0.6, 8.1), Vector3(0, 6, 0), OCHRE.darkened(0.3))
	TownBuilder.cbox(p, Vector3(10.6, 0.4, 8.6), Vector3(0, 14, 0), DEEP)
	TownBuilder.cbox(p, Vector3(3.0, 2.6, 0.1), Vector3(-2.0, 9.0, -4.02), INK)
	# Hopper under the shed: a funnel narrowing to the chute.
	var hy0 := 6.0
	var hy1 := 3.4
	var top := [Vector3(3, hy0, 2.5), Vector3(-3, hy0, 2.5), Vector3(-3, hy0, -2.5), Vector3(3, hy0, -2.5)]
	var bot := [Vector3(0.8, hy1, 0.8), Vector3(-0.8, hy1, 0.8), Vector3(-0.8, hy1, -0.8), Vector3(0.8, hy1, -0.8)]
	for i in 4:
		var j := (i + 1) % 4
		_poly(p, [top[i], top[j], bot[j], bot[i]], (top[i] as Vector3) + top[j] - Vector3(0, 2.0 * hy0, 0), SLATE)
	# The main conveyor climbs 15 m from its ground hopper up into the shed.
	var low := Vector3(4.0 + _CONVEYOR_RUN, -2.0, 0)
	var high := Vector3(4.0, 13.0, 0)
	_conveyor(p, low, high)
	TownBuilder.cbox(p, Vector3(4, 3, 4), low + Vector3(0, 1.0, 0), SLATE)
	for f: float in [0.25, 0.5, 0.75]:
		_trestle(p, low.lerp(high, f))
	# Stackers out to the heaps.
	for heap: Vector3 in _HEAPS:
		var start := Vector3(0, 7.0, 0) + (heap * Vector3(1, 0, 1)).normalized() * 3.0
		var end := heap + Vector3(0, 9.0, 0) - (heap * Vector3(1, 0, 1)).normalized() * 1.0
		_conveyor(p, start, end)
		_trestle(p, start.lerp(end, 0.6))
	for h in _HEAPS.size():
		var heap := _HEAPS[h]
		var colour := Color("bdb49c") if h == 0 else STONE
		_lathe(p, Transform3D(Basis(Vector3.UP, h * 0.4), heap), PackedVector2Array([Vector2(-1.0, 10.4), Vector2(0, 10.0), Vector2(3.0, 6.3), Vector2(7.0, 0.0)]), 10,
			[colour, colour, colour.lightened(0.05)], 0.1)


## A covered belt from `a` to `b`.
static func _conveyor(p: MeshParts, a: Vector3, b: Vector3) -> void:
	_beam(p, a, b, 0.5, DEEP, true, 1.6)
	_beam(p, a + Vector3(0, 0.6, 0), b + Vector3(0, 0.6, 0), 0.6, CONCRETE, true, 1.4)


## An A-shaped trestle from the ground up under the belt at `at`.
static func _trestle(p: MeshParts, at: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		_beam(p, Vector3(at.x, -FOOTING, s * 1.6), Vector3(at.x, at.y - 0.25, s * 0.7), 0.3, DEEP, false)
	_beam(p, Vector3(at.x, at.y * 0.5, -1.15), Vector3(at.x, at.y * 0.5, 1.15), 0.2, DEEP, false)


# --- Geometry helpers --------------------------------------------------------------------------

static func _root(spec: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = String(spec.kind).to_pascal_case()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = spec.get("at", Vector3.ZERO)
	body.rotation.y = spec.get("yaw", 0.0)
	return body


static func _rng(spec: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = spec.get("seed", 0)
	return rng


## The mesh cached under `key`, built by `maker(tools)` the first time it is asked for.
static func _mesh(key: String, maker: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var tools: Dictionary = {}
		maker.call(tools)
		_meshes[key] = TownBuilder.commit(tools)
	return _meshes[key]


static func _parts(tools: Dictionary, kind: StringName) -> MeshParts:
	return TownBuilder.tool_for(tools, material(kind))


static func _add_blink(body: Node3D) -> void:
	var blink := Blink.new()
	blink.name = "Blink"
	blink.mat = material(&"blink")
	body.add_child(blink)


## A flat convex polygon with one face normal, wound so its front faces along `out`.
static func _poly(p: MeshParts, pts: Array, out: Vector3, colour: Color) -> void:
	var o: Vector3 = pts[0]
	var n := Vector3.ZERO
	for i in range(1, pts.size() - 1):
		n += ((pts[i + 1] as Vector3) - o).cross((pts[i] as Vector3) - o)
	var flip := n.dot(out) < 0.0
	n = (-n if flip else n).normalized()
	for i in range(1, pts.size() - 1):
		var b: Vector3 = pts[i + 1] if flip else pts[i]
		var c: Vector3 = pts[i] if flip else pts[i + 1]
		if (c - o).cross(b - o).length_squared() < 1e-8:
			continue
		p.add(o, n, Vector2.ZERO, colour)
		p.add(b, n, Vector2.ZERO, colour)
		p.add(c, n, Vector2.ZERO, colour)


## A square-section bar from `a` to `b`, `t` thick (and `w` wide sideways, if given). Lattice bars
## leave their ends open.
static func _beam(p: MeshParts, a: Vector3, b: Vector3, t: float, colour: Color, caps := true, w := 0.0) -> void:
	var d := b - a
	var side := d.cross(Vector3.UP)
	if side.length_squared() < 1e-6 * d.length_squared():
		side = d.cross(Vector3.RIGHT)
	side = side.normalized() * ((w if w > 0.0 else t) / 2.0)
	var up := side.cross(d).normalized() * (t / 2.0)
	var ring: Array[Vector3] = [side + up, up - side, -side - up, side - up]
	for i in 4:
		var c0 := ring[i]
		var c1 := ring[(i + 1) % 4]
		_poly(p, [a + c0, a + c1, b + c1, b + c0], c0 + c1, colour)
	if caps:
		_poly(p, [a + ring[0], a + ring[1], a + ring[2], a + ring[3]], -d, colour)
		_poly(p, [b + ring[0], b + ring[1], b + ring[2], b + ring[3]], d, colour)


## Turns `profile` (Vector2(height, radius) points, bottom first) round the Y axis of `xform` in
## `sides` flat faces. Band k takes colours[k] (or the last), darkened by up to `jitter` face by face.
## The face's outside follows the profile's direction: up the outside, down the inside.
static func _lathe(p: MeshParts, xform: Transform3D, profile: PackedVector2Array, sides: int, colours: Array, jitter := 0.0) -> void:
	for k in profile.size() - 1:
		var lo := profile[k]
		var hi := profile[k + 1]
		var colour: Color = colours[mini(k, colours.size() - 1)]
		var dr := hi.y - lo.y
		var dy := hi.x - lo.x
		for i in sides:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
			var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / sides)
			var out := (a + b).normalized() * dy - Vector3.UP * dr
			var pts := [xform * (a * hi.y + Vector3.UP * hi.x), xform * (b * hi.y + Vector3.UP * hi.x), xform * (b * lo.y + Vector3.UP * lo.x), xform * (a * lo.y + Vector3.UP * lo.x)]
			_poly(p, pts, xform.basis * out, colour.darkened(jitter * _hash(i, k)) if jitter > 0.0 else colour)


## A steady pseudo-random 0..1 for a face, so jittered colours stay put between builds.
static func _hash(i: int, k: int) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


## A box house with a gable roof, ridge along its length (`size.x`, or Z when `along_z`), standing
## on `pos`; `size.y` is the eave height and the ridge rises `rise` above it.
static func _gable(walls: MeshParts, roof: MeshParts, size: Vector3, pos: Vector3, rise: float, wall: Color, tile: Color, along_z: bool) -> void:
	var turn := Basis(Vector3.UP, -PI / 2.0) if along_z else Basis()
	var footprint := Vector3(size.z, size.y + FOOTING, size.x) if along_z else Vector3(size.x, size.y + FOOTING, size.z)
	TownBuilder.cbox(walls, footprint, pos - Vector3(0, FOOTING, 0), wall)
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var e := size.y
	var o := 0.5
	var drop := o * rise / hz
	for s: float in [-1.0, 1.0]:
		var pts := [Vector3(-hx - o, e + rise, 0), Vector3(hx + o, e + rise, 0), Vector3(hx + o, e - drop, s * (hz + o)), Vector3(-hx - o, e - drop, s * (hz + o))]
		var world := pts.map(func(v: Vector3) -> Vector3: return pos + turn * v)
		_poly(roof, world, turn * Vector3(0, hz, s * rise), tile)
		_poly(roof, world, turn * Vector3(0, -hz, -s * rise), tile.darkened(0.3))
		var gable := [Vector3(s * hx, e, -hz), Vector3(s * hx, e + rise, 0), Vector3(s * hx, e, hz)].map(func(v: Vector3) -> Vector3: return pos + turn * v)
		_poly(walls, gable, turn * Vector3(s, 0, 0), wall)


static func _cylinder_shape(body: CollisionObject3D, radius: float, height: float, base: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	shape.shape = cylinder
	shape.position = base + Vector3(0, height / 2.0, 0)
	body.add_child(shape)


static func _beam_shape(body: CollisionObject3D, a: Vector3, b: Vector3, t: float) -> void:
	var d := b - a
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(t, d.length(), t)
	shape.shape = box
	shape.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) / 2.0)
	body.add_child(shape)
