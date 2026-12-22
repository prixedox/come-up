class_name HustleDressing
extends RefCounted
## What every Come Up world adds over its streets and buildings: the yellow marks where F does something, the fence, the shark and the fixer standing
## at theirs, and the printer's model; and a plain garage shell for a world without a workshop. Placed from a Places, so the greybox and the district share it.

const GARAGE_COLOUR := Color("5c6b7a")
const MARK_COLOUR := Color("e2b93b")
const WALL := 0.4
const GARAGE_HEIGHT := 4.0


static func add(root: Node3D, places: Places) -> void:
	mark(root, places.garage, "GARAGE")
	mark(root, places.fence, "FENCE")
	mark(root, places.shark, "LOAN SHARK")
	mark(root, places.motel, "MOTEL")
	mark(root, places.front, "CAR WASH")
	mark(root, places.guns, "GUNS")
	mark(root, places.flat, "FLAT")
	mark(root, places.store, "CORNER SHOP")
	mark(root, places.jewels, "JEWELLER")
	jewel_cases(root, places.jewels)
	mark(root, places.warehouse, "WAREHOUSE")
	mark(root, places.club, "CLUB")
	mark(root, places.bank, "BANK")
	mark(root, places.fronts.varga, "VARGA BAR")
	mark(root, places.fronts.kings, "KINGS")
	mark(root, places.city_hall, "CITY HALL")
	mark(root, places.agent, "PROPERTY")
	mark(root, places.gallery, "GALLERY")
	mark(root, places.dorn, "DORN")
	mark(root, places.chop, "CHOP SHOP")
	mark(root, places.export, "EXPORT")
	mark(root, places.mall, "LOADING BAY")
	if places.race != Vector3.ZERO:
		mark(root, places.race, "STREET RACE")
		mark(root, places.payphone, "PAYPHONE")
	mark(root, places.dealer, "CAR DEALER")
	if places.hospital != Vector3.ZERO:
		mark(root, places.hospital, "HOSPITAL")
	if places.precinct != Vector3.ZERO:
		mark(root, places.precinct, "POLICE")
	mark(root, places.fixer, "FIXER")
	for at in places.drops:
		mark(root, at, "DROP")
	for id: String in places.extra:
		if ExtraPlaces.mark_label(id) != "":
			mark(root, places.extra[id], ExtraPlaces.mark_label(id))
	for person: Array in PEOPLE:
		var at: Vector3 = places.get(person[0])
		# The greybox has no race.
		if at != Vector3.ZERO:
			stand(root, person[1], at + Vector3(0, 0, -1.5), at)


## Who stands behind each mark (a place id and the body's seed): the people the player deals with.
const PEOPLE := [["fence", 7], ["shark", 3], ["fixer", 11], ["store", 19], ["dorn", 23], ["chop", 29],
	["race", 31], ["guns", 37], ["dealer", 41], ["city_hall", 43], ["agent", 59], ["gallery", 67], ["export", 71], ["mall", 47], ["jewels", 53]]


## A person with body `seed` standing at `at`, facing `toward`.
static func stand(root: Node3D, seed: int, at: Vector3, toward: Vector3) -> void:
	var body := BodyMesh.build(seed)
	root.add_child(body)
	body.position = at
	# BodyMesh faces -Z; turning only, as the body's own scale is its height.
	body.rotation.y = atan2(at.x - toward.x, at.z - toward.z)


## The jeweller's display cases in a row behind its mark, glass over gold; JewelJob hides each one smashed.
static func jewel_cases(root: Node3D, at: Vector3) -> void:
	var cases := Node3D.new()
	cases.name = JewelJob.CASES_NODE
	root.add_child(cases)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("d9b44a")
	gold.metallic = 1.0
	gold.roughness = 0.25
	for i in JewelJob.CASES:
		var case := Node3D.new()
		case.position = at + Vector3((i - (JewelJob.CASES - 1) / 2.0) * 1.1, 0, -1.0)
		cases.add_child(case)
		for part: Array in [[Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.5), gold], [Vector3(0, 1.05, 0), Vector3(0.9, 0.3, 0.5), glass]]:
			var mesh := MeshInstance3D.new()
			var cube := BoxMesh.new()
			cube.size = part[1]
			cube.material = part[2]
			mesh.mesh = cube
			mesh.position = part[0]
			case.add_child(mesh)


## Three walls and a roof around the garage floor, open on the side facing the garage's mark: for
## a world with no garage building of its own.
static func garage_shell(root: Node3D, places: Places) -> void:
	var floor := places.garage_floor
	var door := Vector2(places.garage.x, places.garage.z)
	var centre := floor.get_center()
	var sides := {
		west = Vector2(floor.position.x, centre.y), east = Vector2(floor.end.x, centre.y),
		north = Vector2(centre.x, floor.position.y), south = Vector2(centre.x, floor.end.y),
	}
	var open: String = sides.keys().reduce(func(best: String, side: String) -> String:
		return side if door.distance_to(sides[side]) < door.distance_to(sides[best]) else best, "west")
	for side: String in sides:
		if side == open:
			continue
		var mid: Vector2 = sides[side]
		var along_x := side in ["north", "south"]
		var size := Vector3(floor.size.x + WALL, GARAGE_HEIGHT, WALL) if along_x else Vector3(WALL, GARAGE_HEIGHT, floor.size.y + WALL)
		box(root, Vector3(mid.x, GARAGE_HEIGHT / 2.0, mid.y), size, GARAGE_COLOUR)
	box(root, Vector3(centre.x, GARAGE_HEIGHT + WALL / 2.0, centre.y),
		Vector3(floor.size.x + WALL, WALL, floor.size.y + WALL), GARAGE_COLOUR)


## The printer; its lamp ("Lamp") burns while a batch prints. Main stands it at Places.printer.
static func printer() -> Node3D:
	var root := Node3D.new()
	root.name = "Printer"
	box(root, Vector3(0, 0.55, 0), Vector3(1.6, 1.1, 0.9), Color("3d4145"))
	box(root, Vector3(0, 1.15, 0.1), Vector3(1.3, 0.1, 0.5), Color("e8e4da"))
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


static func box(root: Node3D, center: Vector3, size: Vector3, colour: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = center
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	box_mesh.material = mat
	mesh.mesh = box_mesh
	body.add_child(mesh)
	root.add_child(body)


static func mark(root: Node3D, at: Vector3, text: String) -> void:
	# A soft ring at the reach's edge, clear in the middle: it marks the spot without painting the ground.
	var pad := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * Places.REACH * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var ring := Gradient.new()
	ring.offsets = PackedFloat32Array([0.0, 0.8, 0.93, 1.0])
	ring.colors = PackedColorArray([Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = ring
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var mat := StandardMaterial3D.new()
	mat.albedo_color = MARK_COLOUR
	mat.albedo_texture = tex
	# Lit like the ground it lies on, with a faint glow of its own: unshaded, it blazed at night.
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = MARK_COLOUR
	mat.emission_energy_multiplier = 0.25
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	pad.mesh = quad
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Just above the kerb (0.12 m), so the pavement does not cut the ring.
	pad.position = at + Vector3(0, 0.14, 0)
	root.add_child(pad)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at + Vector3(0, 5.5, 0)
	root.add_child(label)
