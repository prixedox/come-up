class_name IslandProps
extends RefCounted
## Small one-off pieces the island's places need besides Landmarks' tall ones: a petrol station's
## canopy over its pumps, the cape villa's pool, the drive-in's screen and speaker posts, the
## desert's trailers and the observatory on Hollow Woods' ridge. Same spec as Landmarks.build: {kind, at: Vector3,
## yaw, ...}.

const KINDS: Array[StringName] = [&"petrol_canopy", &"pool", &"drive_in_screen", &"speaker_post", &"trailer", &"observatory", &"road_sign", &"lifeguard_tower", &"umbrella", &"sea_stack", &"light_plane", &"lava_pool"]
const UMBRELLA_PAINTS: Array[Color] = [Color("e2463c"), Color("f2c14e"), Color("4f7f86"), Color("e8743a"), Color("f2ede0")]
const SIGN_GREEN := Color("2f6b4f")
const SIGN_LINE := 0.55
## Small pieces stop drawing past these metres (the screen, the observatory and sea stacks never do).
const VISIBLE := {&"petrol_canopy": 450.0, &"pool": 250.0, &"speaker_post": 110.0, &"trailer": 400.0,
	&"road_sign": 220.0, &"lifeguard_tower": 400.0, &"umbrella": 180.0, &"light_plane": 500.0}
const PLANE_PAINTS: Array[Color] = [Color("e6dcc3"), Color("e2463c"), Color("4f7f86")]
const SCREEN := Vector3(30, 13, 1.2)
const SCREEN_GLOW := 1.6
const TRAILER := Vector3(11, 3.0, 3.2)
const TRAILER_PAINTS: Array[Color] = [Color("e6dcc3"), Color("8fb3c0"), Color("c49a5a"), Color("b5684a"), Color("cfc8b2")]
const CANOPY := Vector3(16, 5.2, 9)
const CANOPY_PAINT := Color("e6dcc3")
const CANOPY_BAND := Color("e2463c")
const PUMP := Color("3f6e5a")
const POOL_WATER := Color("4fa3b8")
const POOL_EDGE := Color("cfc8b2")
## The volcano's lava lake: its crust's colour and the glow of the molten middle.
const LAVA_CRUST := Color("4a3d38")
const LAVA_GLOW := Color("e8552c")


static func build(spec: Dictionary) -> Node3D:
	var body := StaticBody3D.new()
	body.name = String(spec.kind).to_pascal_case()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = spec.at
	body.rotation.y = spec.get("yaw", 0.0)
	match spec.kind:
		&"petrol_canopy": _canopy(body)
		&"pool": _pool(body, spec.get("size", Vector2(20, 9)))
		&"drive_in_screen": _screen(body)
		&"speaker_post": _speaker(body)
		&"trailer": _trailer(body, spec.get("seed", 0))
		&"observatory": _observatory(body)
		&"road_sign": _road_sign(body, spec.get("lines", PackedStringArray()))
		&"lifeguard_tower": _lifeguard(body)
		&"umbrella": _umbrella(body, spec.get("seed", 0))
		&"sea_stack": _sea_stack(body, spec.get("height", 20.0), spec.get("seed", 0))
		&"light_plane": _plane(body, spec.get("wreck", false), spec.get("seed", 0))
		&"lava_pool": _lava_pool(body, spec.get("size", Vector2(60, 44)))
	if VISIBLE.has(spec.kind):
		for g: Node in body.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = VISIBLE[spec.kind]
			(g as GeometryInstance3D).visibility_range_end_margin = 20.0
			(g as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return body


## A flat roof on four posts over two islands of pumps, a red band round its edge.
static func _canopy(body: StaticBody3D) -> void:
	var c := CANOPY
	MeshKit.add_box(body, "Roof", Vector3(c.x, 0.7, c.z), Vector3(0, c.y, 0), MeshKit.flat(CANOPY_PAINT))
	MeshKit.add_box(body, "Band", Vector3(c.x + 0.1, 0.35, c.z + 0.1), Vector3(0, c.y + 0.1, 0), MeshKit.flat(CANOPY_BAND))
	for x: float in [-c.x / 2.0 + 1.5, c.x / 2.0 - 1.5]:
		for z: float in [-c.z / 2.0 + 1.5, c.z / 2.0 - 1.5]:
			MeshKit.add_box(body, "Post", Vector3(0.4, c.y, 0.4), Vector3(x, 0, z), MeshKit.flat(Color("7f8b8a")))
			MeshKit.add_box_shape(body, Vector3(0.4, c.y, 0.4), Vector3(x, 0, z))
	for x: float in [-3.5, 3.5]:
		MeshKit.add_box(body, "Island", Vector3(1.2, 0.2, 5.0), Vector3(x, 0, 0), MeshKit.flat(Color("a7a89c")))
		MeshKit.add_box(body, "Pump", Vector3(0.7, 1.7, 1.0), Vector3(x, 0.2, 0), MeshKit.flat(PUMP))
		MeshKit.add_box_shape(body, Vector3(1.2, 1.9, 5.0), Vector3(x, 0, 0))


## A pool sunk into its terrace: a stone kerb round a sheet of water just below it.
static func _pool(body: StaticBody3D, size: Vector2) -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = POOL_WATER
	water.roughness = 0.15
	MeshKit.add_box(body, "Water", Vector3(size.x, 0.05, size.y), Vector3(0, 0.02, 0), water)
	var kerb := MeshKit.flat(POOL_EDGE)
	for side: float in [-1.0, 1.0]:
		MeshKit.add_box(body, "Kerb", Vector3(size.x + 1.2, 0.25, 0.6), Vector3(0, 0, side * (size.y + 0.6) / 2.0), kerb)
		MeshKit.add_box(body, "Kerb", Vector3(0.6, 0.25, size.y), Vector3(side * (size.x + 0.6) / 2.0, 0, 0), kerb)


## The lava lake on a crater's floor: an oval of glowing rock `size` across (along x, z), a darker crust
## round its edge. Seen from far off: it never fades out.
static func _lava_pool(body: StaticBody3D, size: Vector2) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = LAVA_GLOW
	glow.emission_enabled = true
	glow.emission = LAVA_GLOW
	glow.emission_energy_multiplier = 2.5
	for part: Array in [["Crust", 1.0, LAVA_CRUST, 0.0], ["Lava", 0.7, LAVA_GLOW, 0.15]]:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.5
		disc.bottom_radius = 0.5
		disc.height = 0.3
		disc.radial_segments = 24
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = disc
		mi.material_override = glow if part[0] == "Lava" else MeshKit.flat(part[2])
		mi.scale = Vector3(size.x * part[1], 1.0, size.y * part[1])
		mi.position.y = part[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)


## The drive-in's screen: a white board on a dark frame of legs, its back braced. Faces -Z.
static func _screen(body: StaticBody3D) -> void:
	var s := SCREEN
	var frame := MeshKit.flat(Color("3a3530"))
	for x: float in [-s.x / 2.0 + 2.0, -s.x / 6.0, s.x / 6.0, s.x / 2.0 - 2.0]:
		MeshKit.add_box(body, "Leg", Vector3(0.6, 5.0 + s.y, 0.6), Vector3(x, 0, 0.8), frame)
		MeshKit.add_box(body, "Brace", Vector3(0.4, 0.4, 6.0), Vector3(x, 4.0, 3.5), frame)
	MeshKit.add_box(body, "Board", Vector3(s.x + 1.0, s.y + 1.0, 0.5), Vector3(0, 4.5, 0.2), frame)
	# A film on after dark: the screen glows a cold blue-white (NightLights scales it with the night).
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f2ede0")
	white.emission_enabled = true
	white.emission = Color("cfe0ff")
	NightLights.register(white, SCREEN_GLOW)
	MeshKit.add_box(body, "Screen", Vector3(s.x, s.y, 0.2), Vector3(0, 5.0, -0.1), white)
	MeshKit.add_box_shape(body, Vector3(s.x + 1.0, s.y + 5.5, 1.6), Vector3(0, 0, 0.4))


## A speaker post at a drive-in's parking row.
static func _speaker(body: StaticBody3D) -> void:
	MeshKit.add_box(body, "Post", Vector3(0.12, 1.2, 0.12), Vector3.ZERO, MeshKit.flat(Color("7f8b8a")))
	MeshKit.add_box(body, "Box", Vector3(0.35, 0.3, 0.2), Vector3(0, 1.1, 0), MeshKit.flat(Color("3f6e5a")))


## A trailer home on blocks: a long box in a faded paint, a band of windows, a door and steps.
static func _trailer(body: StaticBody3D, seed: int) -> void:
	var t := TRAILER
	var paint: Color = TRAILER_PAINTS[absi(seed) % TRAILER_PAINTS.size()]
	MeshKit.add_box(body, "Blocks", Vector3(t.x - 1.0, 0.5, t.z - 0.6), Vector3.ZERO, MeshKit.flat(Color("6e6a62")))
	MeshKit.add_box(body, "Body", Vector3(t.x, t.y, t.z), Vector3(0, 0.5, 0), MeshKit.flat(paint))
	MeshKit.add_box(body, "Stripe", Vector3(t.x + 0.02, 0.3, t.z + 0.02), Vector3(0, 1.1, 0), MeshKit.flat(paint.darkened(0.35)))
	MeshKit.add_box(body, "Windows", Vector3(t.x * 0.7, 0.8, t.z + 0.04), Vector3(-0.8, 1.8, 0), MeshKit.flat(Color("2e3d48")))
	MeshKit.add_box(body, "Door", Vector3(0.9, 2.0, 0.06), Vector3(t.x / 2.0 - 1.4, 0.6, t.z / 2.0), MeshKit.flat(paint.darkened(0.5)))
	MeshKit.add_box(body, "Steps", Vector3(1.2, 0.5, 1.0), Vector3(t.x / 2.0 - 1.4, 0, t.z / 2.0 + 0.5), MeshKit.flat(Color("8d8a80")))
	MeshKit.add_box(body, "Roof", Vector3(t.x + 0.2, 0.15, t.z + 0.2), Vector3(0, 0.5 + t.y, 0), MeshKit.flat(Color("aab1b0")))
	MeshKit.add_box_shape(body, Vector3(t.x, t.y + 0.5, t.z), Vector3.ZERO)


## A small observatory: a round white drum with a dome and a dark slit, a mast beside it.
static func _observatory(body: StaticBody3D) -> void:
	var drum := MeshInstance3D.new()
	drum.name = "Drum"
	var c := CylinderMesh.new()
	c.top_radius = 6.0
	c.bottom_radius = 6.2
	c.height = 7.0
	c.radial_segments = 16
	drum.mesh = c
	drum.position = Vector3(0, 3.5, 0)
	drum.material_override = MeshKit.flat(Color("e6dcc3"))
	body.add_child(drum)
	var dome := MeshInstance3D.new()
	dome.name = "Dome"
	var d := SphereMesh.new()
	d.radius = 6.0
	d.height = 6.0
	d.is_hemisphere = true
	d.radial_segments = 16
	d.rings = 6
	dome.mesh = d
	dome.position = Vector3(0, 7.0, 0)
	dome.material_override = MeshKit.flat(Color("cfd3d0"))
	body.add_child(dome)
	MeshKit.add_box(body, "Slit", Vector3(1.6, 5.6, 0.3), Vector3(0, 7.2, -5.2), MeshKit.flat(Color("1b2630")))
	MeshKit.add_box(body, "Door", Vector3(1.4, 2.4, 0.3), Vector3(0, 0, 6.05), MeshKit.flat(Color("4a5c66")))
	MeshKit.add_box(body, "Mast", Vector3(0.3, 16.0, 0.3), Vector3(9.0, 0, 0), MeshKit.flat(Color("aab1b0")))
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 6.2
	cyl.height = 13.0
	shape.shape = cyl
	shape.position = Vector3(0, 6.5, 0)
	body.add_child(shape)


## A green direction sign on two posts, a line of white text per destination. Reads from +Z.
static func _road_sign(body: StaticBody3D, lines: PackedStringArray) -> void:
	var height := 0.4 + SIGN_LINE * lines.size()
	var width := 3.6
	var posts := MeshKit.flat(Color("7f8b8a"))
	for x: float in [-width / 2.0 + 0.4, width / 2.0 - 0.4]:
		MeshKit.add_box(body, "Post", Vector3(0.1, 1.6 + height, 0.1), Vector3(x, 0, -0.08), posts)
	MeshKit.add_box(body, "Board", Vector3(width, height, 0.06), Vector3(0, 1.6, 0), MeshKit.flat(SIGN_GREEN))
	MeshKit.add_box(body, "Edge", Vector3(width - 0.12, height - 0.12, 0.02), Vector3(0, 1.66, 0.025), MeshKit.flat(Color("f2ede0")))
	MeshKit.add_box(body, "Inner", Vector3(width - 0.22, height - 0.22, 0.02), Vector3(0, 1.71, 0.035), MeshKit.flat(SIGN_GREEN))
	var label := Label3D.new()
	label.name = "Text"
	label.text = "\n".join(lines)
	label.font_size = 48
	label.pixel_size = 0.0085
	label.outline_size = 0
	label.modulate = Color("f2ede0")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.width = (width - 0.4) / label.pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.line_spacing = 2.0
	label.position = Vector3(0, 1.6 + height / 2.0, 0.06)
	label.double_sided = false
	label.shaded = false
	body.add_child(label)
	MeshKit.add_box_shape(body, Vector3(width, 1.6 + height, 0.2), Vector3(0, 0, 0))


## A lifeguard's hut on stilts with a ramp down to the sand and a flag. Faces -Z (the sea, placed so).
static func _lifeguard(body: StaticBody3D) -> void:
	var wood := MeshKit.flat(Color("e6dcc3"))
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.4, 1.4]:
			MeshKit.add_box(body, "Leg", Vector3(0.2, 2.6, 0.2), Vector3(x, 0, z), MeshKit.flat(Color("8d8a80")))
	MeshKit.add_box(body, "Deck", Vector3(3.6, 0.2, 4.2), Vector3(0, 2.5, -0.3), wood)
	MeshKit.add_box(body, "Hut", Vector3(3.0, 2.2, 3.0), Vector3(0, 2.7, 0.2), MeshKit.flat(Color("8fb3c0")))
	MeshKit.add_box(body, "Window", Vector3(2.4, 0.8, 0.05), Vector3(0, 3.8, -1.31), MeshKit.flat(Color("2e3d48")))
	MeshKit.add_box(body, "Roof", Vector3(3.4, 0.2, 3.4), Vector3(0, 4.9, 0.2), MeshKit.flat(Color("e2463c")))
	MeshKit.add_box(body, "Ramp", Vector3(1.0, 0.12, 4.6), Vector3(0, 1.2, 3.6), wood).rotation.x = -0.55
	MeshKit.add_box(body, "Pole", Vector3(0.08, 3.0, 0.08), Vector3(1.5, 5.0, 1.5), MeshKit.flat(Color("c8c8c0")))
	MeshKit.add_box(body, "Flag", Vector3(0.05, 0.6, 1.0), Vector3(1.5, 7.3, 2.0), MeshKit.flat(Color("e2463c")))
	MeshKit.add_box_shape(body, Vector3(3.6, 5.0, 4.2), Vector3(0, 0, -0.3))


## A beach umbrella in a bright paint over a towel.
static func _umbrella(body: StaticBody3D, seed: int) -> void:
	var paint: Color = UMBRELLA_PAINTS[absi(seed) % UMBRELLA_PAINTS.size()]
	MeshKit.add_box(body, "Pole", Vector3(0.06, 2.2, 0.06), Vector3.ZERO, MeshKit.flat(Color("e6dcc3")))
	var canopy := MeshInstance3D.new()
	canopy.name = "Canopy"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 1.3
	cone.height = 0.5
	cone.radial_segments = 8
	canopy.mesh = cone
	canopy.position = Vector3(0, 2.25, 0)
	canopy.material_override = MeshKit.flat(paint)
	body.add_child(canopy)
	MeshKit.add_box(body, "Towel", Vector3(0.9, 0.02, 1.8), Vector3(0.9, 0.01, 0.4), MeshKit.flat(UMBRELLA_PAINTS[(absi(seed) + 2) % UMBRELLA_PAINTS.size()]))


## A pillar of rock standing in the sea off a cliff: the scatter's boulder, stretched up and leaning.
static func _sea_stack(body: StaticBody3D, height: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var width := height * rng.randf_range(0.3, 0.45)
	var mi := MeshInstance3D.new()
	mi.name = "Rock"
	mi.mesh = IslandScatter.mesh(&"boulder")
	mi.material_override = IslandScatter._material(&"boulder")
	mi.scale = Vector3(width, height / 1.25, width * rng.randf_range(0.7, 1.0))
	mi.rotation = Vector3(rng.randf_range(-0.06, 0.06), rng.randf() * TAU, rng.randf_range(-0.06, 0.06))
	body.add_child(mi)
	MeshKit.add_box_shape(body, Vector3(width * 1.2, height, width * 1.2), Vector3.ZERO)


## A high-winged light plane on its wheels, nose to -Z; as a wreck it lies burnt and broken, nose in
## the dirt, a wing torn off beside it.
static func _plane(body: StaticBody3D, wreck: bool, seed: int) -> void:
	var paint: Color = PLANE_PAINTS[absi(seed) % PLANE_PAINTS.size()]
	if wreck:
		paint = paint.darkened(0.6)
	var hull := MeshKit.flat(paint)
	var trim := MeshKit.flat(Color("2e3d48") if not wreck else Color("1e1c1a"))
	var craft := Node3D.new()
	craft.name = "Craft"
	body.add_child(craft)
	MeshKit.add_box(craft, "Fuselage", Vector3(1.3, 1.3, 7.5), Vector3(0, 0.9, 0), hull)
	MeshKit.add_box(craft, "Cabin", Vector3(1.32, 0.6, 1.8), Vector3(0, 1.6, -1.2), trim)
	MeshKit.add_box(craft, "Tail", Vector3(0.15, 1.5, 1.4), Vector3(0, 2.2, 3.1), hull)
	MeshKit.add_box(craft, "Stabiliser", Vector3(3.4, 0.12, 1.0), Vector3(0, 1.9, 3.3), hull)
	MeshKit.add_box(craft, "Prop", Vector3(2.0, 0.18, 0.08), Vector3(0, 1.45, -3.8), trim)
	if not wreck:
		MeshKit.add_box(craft, "Wing", Vector3(11.0, 0.15, 1.6), Vector3(0, 2.25, -0.8), hull)
		for x: float in [-1.1, 1.1]:
			MeshKit.add_box(craft, "Strut", Vector3(0.08, 1.0, 0.08), Vector3(x, 1.3, -0.8), trim)
			MeshKit.add_box(craft, "Wheel", Vector3(0.25, 0.6, 0.6), Vector3(x, 0, -0.5), trim)
		MeshKit.add_box(craft, "NoseWheel", Vector3(0.2, 0.5, 0.5), Vector3(0, 0, -3.0), trim)
		MeshKit.add_box_shape(body, Vector3(11.0, 2.6, 7.5), Vector3.ZERO)
		return
	MeshKit.add_box(craft, "Wing", Vector3(5.6, 0.15, 1.6), Vector3(2.8, 2.25, -0.8), hull)
	# Nose down (-Z dips under the dirt), rolled onto the stub wing's side.
	craft.rotation = Vector3(-0.22, 0.0, -0.3)
	craft.position.y = -0.5
	var torn := MeshKit.add_box(body, "TornWing", Vector3(5.4, 0.15, 1.6), Vector3(-6.0, 0.05, 2.0), hull)
	torn.rotation = Vector3(0.0, 0.6, 0.08)
	MeshKit.add_box(body, "Scorch", Vector3(7.0, 0.02, 9.0), Vector3(0, 0.01, 0), MeshKit.flat(Color("2a2420")))
	MeshKit.add_box_shape(body, Vector3(4.0, 2.4, 7.5), Vector3.ZERO)
