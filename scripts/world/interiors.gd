class_name Interiors
extends Node3D
## Rooms behind the doors of the places the player works in (milestone 14.4), San Andreas style: E at the
## place's mark on the street goes in, E at the door inside comes out. Each room is built DEPTH under its
## mark, centred on it, so everything the mark offers (Main._spot measures flat distance) works inside too.
## Wanted players can't go in: the police would only wait outside. A heist can start inside (the store,
## the jeweller, the club's counting room), but once it's over a wanted player is put back on the street
## after EJECT_S: a room is no place to wait out the police. The bank's lobby is a room too (BankJob runs
## its finale in it): its front door is locked out of hours unless BankJob says otherwise, and while a bank
## job is on, wanted players may come and go.

const DEPTH := 40.0
const HEIGHT := 3.0
## Where the door stands in a room: this far in from its +Z wall.
const DOOR_IN := 1.2
## place id (a Places field or an ExtraPlaces id) -> {size: room's floor (x, z), floor, wall: texture names
## below, light: lamp colour, keeper: the seed of whoever works there (HustleDressing.PEOPLE's), when someone
## does, extras: an ExtraPlaces id prefix: no Places field of its own, but one room like it under each extra
## place whose id starts with it, named by that id, its door open only to its owner (open()), job_only: no E
## door from the street (its world job lets the player in), extra: the ExtraPlaces id whose spot the
## room is under, for a room that is no Places field (none built when this world has no such spot), height: the ceiling, when not HEIGHT (a room
## with a camera on the wall needs it above StealthCamera.MOUNT)}
const ROOMS := {
	# The motel room's copy, under each of Properties' safehouses.
	"safehouse": {size = Vector2(7, 8), floor = &"planks", wall = &"wallpaper", light = Color("ffe6c0"), extras = "safehouse_"},
	"pharmacy": {size = Vector2(8, 6), floor = &"tiles", wall = &"block", light = Color("e6fff4"), job_only = true},
	"flat": {size = Vector2(9, 8), floor = &"planks", wall = &"wallpaper", light = Color("ffd9a0")},
	"motel": {size = Vector2(7, 8), floor = &"carpet", wall = &"wallpaper", light = Color("fff0d0")},
	"guns": {size = Vector2(8, 7), floor = &"tiles", wall = &"block", light = Color("e8f0ff"), keeper = 37},
	"store": {size = Vector2(9, 8), floor = &"tiles", wall = &"block", light = Color("f0f6ff"), keeper = 19},
	"jewels": {size = Vector2(12, 9), floor = &"carpet", wall = &"wallpaper", light = Color("fff4e0"), keeper = 53, height = 3.6},
	"gallery": {size = Vector2(12, 9), floor = &"planks", wall = &"wallpaper", light = Color("fffaf0")},
	"club": {size = Vector2(12, 9), floor = &"planks", wall = &"block", light = Color("ffb070")},
	"bank": {size = Vector2(20, 14), floor = &"tiles", wall = &"block", light = Color("f4f0e4"), height = 4.5},
	"basement": {size = Vector2(12, 12), floor = &"concrete", wall = &"block", light = Color("ffc890"), extra = "ring_door",
		job_only = true},
}
## The bank's lobby, in room coordinates (x across, z from the back wall at -7 to the front door at +7):
## the counter's middle on the lobby side, the vault door in the back wall behind the counter and the
## staff door at the back of the office. BankJob works from these.
const BANK_COUNTER := Vector3(-4.5, 0, 0.0)
const BANK_VAULT := Vector3(6.5, 0, -6.5)
const BANK_STAFF_DOOR := Vector3(-8.0, 0, -7.0)
## Seconds a wanted player may stay in a room with no heist going on in it.
const EJECT_S := 2.0

var main: Main
## room id (a place id, or an extra place's id) -> the room's Node3D
var _rooms := {}
## room id -> its mark on the street
var _marks := {}
## room id -> its ROOMS key
var _kinds := {}
var _materials := {}
var _wanted_inside_s := 0.0


func setup(game: Main) -> void:
	main = game
	name = "Interiors"
	for kind: String in ROOMS:
		var prefix: String = ROOMS[kind].get("extras", "")
		if prefix == "":
			if ROOMS[kind].has("extra") and mark_of(kind) == Vector3.ZERO:
				continue
			_add_room(kind, kind, mark_of(kind))
			continue
		var ids: Array = main.places.extra.keys()
		ids.sort()
		for id: String in ids:
			if id.begins_with(prefix):
				_add_room(id, kind, main.places.extra[id])


func _add_room(id: String, kind: String, mark: Vector3) -> void:
	var room := _build(kind, ROOMS[kind])
	room.name = "Room_" + id
	add_child(room)
	room.global_position = mark - Vector3(0, DEPTH, 0)
	_rooms[id] = room
	_marks[id] = mark
	_kinds[id] = kind


## The Node3D of room `id`, for a job to furnish (null when this world has no spot for it).
func room(id: String) -> Node3D:
	return _rooms.get(id)


## Whether room `id`'s street door lets the player in: a safehouse only once it is the crew's.
func open(id: String) -> bool:
	if _kinds.get(id, "") == "safehouse":
		return main.view.get("ext", {}).get("props", {}).get("owned", {}).has(Properties.id_of(id))
	return true


## Room `id`'s mark on the street: its Places field, or its ExtraPlaces spot (its own id, or the ROOMS
## entry's extra; ZERO when this world has none).
func mark_of(id: String) -> Vector3:
	if ExtraPlaces.LIST.has(id):
		return main.places.extra_at(id)
	var extra: String = ROOMS.get(id, {}).get("extra", "")
	if extra != "":
		return main.places.extra_at(extra)
	return main.places.get(id)


## The place whose street door the player stands at, or "".
func door_outside(at: Vector3) -> String:
	for id: String in _rooms:
		if ROOMS[_kinds[id]].get("job_only", false):
			continue
		var mark: Vector3 = _marks[id]
		if at.y > mark.y - DEPTH / 2.0 and Main._flat(at, mark) <= Places.REACH and open(id):
			return id
	return ""


## The room the player is in, or "".
func room_at(at: Vector3) -> String:
	for id: String in _rooms:
		var mark: Vector3 = _marks[id]
		var half: Vector2 = ROOMS[_kinds[id]].size / 2.0
		if at.y < mark.y - DEPTH / 2.0 and absf(at.x - mark.x) <= half.x and absf(at.z - mark.z) <= half.y:
			return id
	return ""


## Where the door inside room `id` is.
func door_inside(id: String) -> Vector3:
	return _rooms[id].global_position + Vector3(0, 0.05, ROOMS[_kinds[id]].size.y / 2.0 - DOOR_IN)


## E: in through the door the player stands at, or out of the room they're in. False when there's no
## door here (so E is left to the cars).
func use() -> bool:
	var at := main.player.global_position
	var inside := room_at(at)
	if inside != "":
		main.player.teleport(_marks[inside] + Vector3(0, 0.1, 0))
		return true
	var door := door_outside(at)
	if door == "":
		return false
	if main.wanted != null and main.wanted.stars > 0 and not (door == "bank" and heist_on(door)):
		main._say("Not with the police on you: lose them first.")
		return true
	if door == "bank" and main.bank_job != null and main.bank_job.front_refusal() != "":
		main._say(main.bank_job.front_refusal())
		return true
	if door == "jewels" and main.jewel_job.front_shut():
		main._say("The jeweller's is shut, shutters down. A quiet job goes in by the staff door (F at the window).")
		return true
	main.player.teleport(door_inside(door) - Vector3(0, 0, 0.8))
	return true


func _physics_process(delta: float) -> void:
	if main.player == null or main.wanted == null or main.wanted.stars == 0:
		_wanted_inside_s = 0.0
		return
	var inside := room_at(main.player.global_position)
	if inside == "" or heist_on(inside):
		_wanted_inside_s = 0.0
		return
	_wanted_inside_s += delta
	if _wanted_inside_s >= EJECT_S:
		_wanted_inside_s = 0.0
		main.player.teleport(_marks[inside] + Vector3(0, 0.1, 0))
		main._say("Sirens at the door: you can't hide in here. Run.")


## A heist running in room `id` right now.
func heist_on(id: String) -> bool:
	match id:
		"store": return main.holding_up()
		"jewels": return main.jewel_job.heist_on()
		"club": return main.club_job.heist_on()
		"gallery": return main.gallery_job.active()
		"pharmacy": return main.pharmacy_job != null and main.pharmacy_job.robbing()
		"bank": return main.bank_job != null and main.bank_job.busy()
	return false


func prompt(at: Vector3) -> String:
	if room_at(at) != "":
		return "E  Go out"
	return "E  Go in" if door_outside(at) != "" else ""


func _build(id: String, spec: Dictionary) -> Node3D:
	var room := Node3D.new()
	room.name = "Room_" + id
	var size: Vector2 = spec.size
	var height: float = spec.get("height", HEIGHT)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	room.add_child(body)
	var t := 0.3
	# Floor, ceiling and four walls, each a box: solid to walk on and to keep the camera in.
	_slab(room, body, Vector3(size.x, t, size.y), Vector3(0, -t / 2.0, 0), _material(spec.floor, Vector3(size.x / 2.0, size.y / 2.0, 1)))
	_slab(room, body, Vector3(size.x, t, size.y), Vector3(0, height + t / 2.0, 0), _material(&"ceiling", Vector3.ONE))
	var wall := _material(spec.wall, Vector3(size.x / 2.0, height / 2.0, 1))
	_slab(room, body, Vector3(size.x, height, t), Vector3(0, height / 2.0, -size.y / 2.0 - t / 2.0), wall)
	_slab(room, body, Vector3(size.x, height, t), Vector3(0, height / 2.0, size.y / 2.0 + t / 2.0), wall)
	_slab(room, body, Vector3(t, height, size.y), Vector3(-size.x / 2.0 - t / 2.0, height / 2.0, 0), wall)
	_slab(room, body, Vector3(t, height, size.y), Vector3(size.x / 2.0 + t / 2.0, height / 2.0, 0), wall)
	# The door: a dark panel on the +Z wall.
	_box(room, Vector3(1.0, 2.1, 0.06), Vector3(0, 1.05, size.y / 2.0 - 0.03), MeshKit.flat(Color("4a3424")))
	for item: Array in _furniture(id, size):
		var piece: Vector3 = item[0]
		var at: Vector3 = item[1]
		var mat := MeshKit.flat(item[2])
		if item.size() > 3 and item[3]:
			# A lit piece (the vault door's rim): it glows in its own colour.
			mat.emission_enabled = true
			mat.emission = item[2]
			mat.emission_energy_multiplier = 1.5
		_slab(room, body, piece, at + Vector3(0, piece.y / 2.0, 0), mat)
	if spec.has("keeper"):
		# The one who works here, behind the counter, facing the door.
		HustleDressing.stand(room, spec.keeper, Vector3(0, 0, -size.y / 2.0 + 0.9), Vector3(0, 0, size.y / 2.0))
	var lamp := OmniLight3D.new()
	lamp.light_color = spec.light
	lamp.light_energy = 1.6
	lamp.omni_range = maxf(size.x, size.y) * 1.1
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, height - 0.4, 0)
	room.add_child(lamp)
	var bulb := Vector3(0.3, 0.15, 0.3)
	var glow := MeshKit.flat(spec.light)
	glow.emission_enabled = true
	glow.emission = spec.light
	_box(room, bulb, Vector3(0, height - 0.1, 0), glow)
	return room


## [size, where (floor centre), colour, lit (optional: glows in its colour)] for each piece of furniture in
## room `id`.
static func _furniture(id: String, size: Vector2) -> Array:
	var back := -size.y / 2.0
	var left := -size.x / 2.0
	match id:
		"flat":
			# The cook bench at the middle (where the mark is), pots along the back wall (GrowRoom grows the
			# plants in them and adds the lab kit), the supply shelf by the door, a bed, a sofa.
			var out := [[GrowRoom.BENCH_SIZE, GrowRoom.BENCH, Color("8a8f96")],
				[Vector3(2.0, 0.5, 1.5), Vector3(left + 1.1, 0, back + 0.9), Color("6b4a8a")],
				[Vector3(2.2, 0.8, 0.9), Vector3(size.x / 2.0 - 1.2, 0, 1.0), Color("5a6b3a")],
				[GrowRoom.SHELF_SIZE, GrowRoom.SHELF, GrowRoom.SHELF_COLOUR]]
			for i in GrowRoom.FLOOR_POTS:
				out.append([GrowRoom.POT, GrowRoom.pot_at(i, size), GrowRoom.POT_COLOUR])
			return out
		"safehouse":
			# The motel room's bed and cupboard, the stash crates in the corner, the weapon locker (SafehouseJob).
			return [[Vector3(1.6, 0.55, 2.1), Vector3(0, 0, back + 1.2), Color("8a8478")],
				[Vector3(0.5, 0.5, 0.5), Vector3(-1.2, 0, back + 0.4), Color("6e5038")],
				[Vector3(0.9, 1.9, 0.5), Vector3(size.x / 2.0 - 0.6, 0, -0.6), Color("4a4e54")],
				[Vector3(0.8, 0.6, 0.6), Vector3(left + 0.6, 0, 1.2), Color("7a5a34")],
				[Vector3(0.6, 0.5, 0.6), Vector3(left + 0.6, 0.6, 1.2), Color("6a4a2a")],
				[Vector3(1.2, 0.75, 0.8), Vector3(left + 1.0, 0, -0.4), Color("5a4a3a")]]
		"motel":
			return [[Vector3(1.6, 0.55, 2.1), Vector3(0, 0, back + 1.2), Color("c9c2b0")],
				[Vector3(0.5, 0.5, 0.5), Vector3(-1.2, 0, back + 0.4), Color("6e5038")],
				[Vector3(1.2, 1.4, 0.5), Vector3(size.x / 2.0 - 0.8, 0, 0), Color("6e5038")]]
		"guns":
			# The counter across the middle, racks on the back wall.
			return [[Vector3(4.0, 1.0, 0.7), Vector3(0, 0, -0.8), Color("4a3a2a")],
				[Vector3(5.0, 2.0, 0.4), Vector3(0, 0, back + 0.25), Color("2e2e30")],
				[Vector3(0.8, 1.2, 0.8), Vector3(left + 0.7, 0, 1.5), Color("3a4a3a")]]
		"store":
			# The counter and till by the mark, shelves down both sides, the fridges at the back.
			var out := [[Vector3(2.4, 1.0, 0.7), Vector3(0, 0, -1.0), Color("7a6a58")],
				[Vector3(0.4, 0.3, 0.35), Vector3(0.6, 1.0, -1.0), Color("2c2c2e")],
				[Vector3(6.0, 2.0, 0.6), Vector3(0, 0, back + 0.35), Color("c8ccd2")]]
			for side in [-1, 1]:
				out.append([Vector3(0.6, 1.6, 4.0), Vector3(side * (size.x / 2.0 - 0.5), 0, 0.5), Color("b04a3a")])
			return out
		"jewels":
			# Two rows of glass cases either side of the case aisle, a tall display wall between them and
			# the shop front, the jeweller's desk and safe at the back by the staff door (JewelJob).
			var out := [[JewelJob.DISPLAY_SIZE, JewelJob.DISPLAY_AT, Color("5a3e2a")],
				[Vector3(2.0, 0.8, 0.8), JewelJob.DESK_AT, Color("5a3e2a")],
				[Vector3(0.9, 1.3, 0.8), JewelJob.SAFE_AT, Color("3a3c40")],
				[Vector3(1.0, 2.1, 0.06), Vector3(JewelJob.BACK_DOOR_AT.x, 0, back + 0.03), Color("4a3424")]]
			for at: Vector3 in JewelJob.CASE_AT:
				out.append([JewelJob.CASE_SIZE, at, Color("bfe4f0")])
			return out
		"club":
			# The counting room: the safe against the back wall (ClubJob drills it), the counting table and
			# its cash in the corner, a bar down the side, a battered sofa and crates by the door.
			return [[ClubJob.SAFE_SIZE, ClubJob.SAFE_AT, Color("2e3034")],
				[Vector3(2.0, 0.8, 1.0), Vector3(left + 2.2, 0, back + 1.5), Color("4a3a2a")],
				[Vector3(0.5, 0.12, 0.3), Vector3(left + 2.2, 0.8, back + 1.5), Color("5a8a4a")],
				[Vector3(0.6, 1.1, 3.0), Vector3(size.x / 2.0 - 0.7, 0, -1.0), Color("3a2a2a")],
				[Vector3(2.2, 0.7, 0.8), Vector3(size.x / 2.0 - 1.8, 0, 3.2), Color("5a2a30")],
				[Vector3(1.0, 1.0, 1.0), Vector3(left + 0.8, 0, 3.6), Color("6a5a3a")]]
		"pharmacy":
			# The back room: the stock shelves (PharmacyJob.SHELVES, whose boxes the job puts on them) and a
			# packing table by the door.
			var out := [[Vector3(1.4, 0.85, 0.6), Vector3(2.0, 0, 2.4), Color("9a9ea6")]]
			for shelf: Array in PharmacyJob.SHELVES:
				out.append([shelf[1], shelf[0], Color("d6dade")])
			return out
		"bank":
			return _bank_furniture(size)
		"gallery":
			# Benches down the middle; the walls are for the paintings (GalleryJob).
			return [[Vector3(1.6, 0.45, 0.5), Vector3(-2.0, 0, 2.6), Color("3a3a3e")],
				[Vector3(1.6, 0.45, 0.5), Vector3(2.0, 0, 2.6), Color("3a3a3e")]]
		"basement":
			# The fight ring (FightJob): four low rope boxes round a square, low enough to step over, a post
			# at each corner; crates at the back for the crowd and the bookie's table by the door.
			var c := FightJob.RING_CENTRE
			var span := FightJob.RING_HALF * 2.0
			var low := FightJob.ROPE_HEIGHT
			var rope := Color("b02a22")
			var out := [[Vector3(span, low, 0.15), c + Vector3(0, 0, -FightJob.RING_HALF), rope],
				[Vector3(span, low, 0.15), c + Vector3(0, 0, FightJob.RING_HALF), rope],
				[Vector3(0.15, low, span), c + Vector3(-FightJob.RING_HALF, 0, 0), rope],
				[Vector3(0.15, low, span), c + Vector3(FightJob.RING_HALF, 0, 0), rope]]
			for x in [-1, 1]:
				for z in [-1, 1]:
					out.append([Vector3(0.22, 1.1, 0.22), c + Vector3(x * FightJob.RING_HALF, 0, z * FightJob.RING_HALF), Color("2a2a2c")])
			out.append([Vector3(1.0, 0.8, 1.0), Vector3(left + 0.7, 0, back + 0.7), Color("6e5038")])
			out.append([Vector3(1.0, 0.8, 1.0), Vector3(size.x / 2.0 - 0.7, 0, back + 0.7), Color("6e5038")])
			out.append([Vector3(1.4, 0.8, 0.7), Vector3(left + 1.2, 0, size.y / 2.0 - 1.4), Color("4a3a2a")])
			return out
	push_error("Interiors._furniture: no furniture for room %s" % id)
	return []


## The bank: a public lobby at the front, the tellers' counter across the middle (a row of boxes with a
## gap to walk through), a glass screen from the counter to the right-hand wall, and behind them the office
## with its desks, the staff door at the back on the left and the vault door in the back wall on the right,
## a big grey box with a lit rim.
static func _bank_furniture(size: Vector2) -> Array:
	var back := -size.y / 2.0
	var right := size.x / 2.0
	var wood := Color("5a4030")
	var out := []
	# The counter: five boxes from the left wall, a gap (x 0..1.6) and one more.
	for i in 5:
		out.append([Vector3(1.8, 1.1, 0.8), Vector3(-8.1 + i * 1.8, 0, -1.0), wood])
	out.append([Vector3(1.8, 1.1, 0.8), Vector3(2.5, 0, -1.0), wood])
	# The glass screen from the counter's end to the right wall.
	out.append([Vector3(right - 3.4, 2.2, 0.08), Vector3((3.4 + right) / 2.0, 0, -1.0), Color(0.75, 0.88, 0.92)])
	# The office: two desks, filing cabinets by the left wall.
	out.append([Vector3(1.6, 0.75, 0.8), Vector3(-5.5, 0, -4.0), Color("6e5a46")])
	out.append([Vector3(1.6, 0.75, 0.8), Vector3(-1.5, 0, -4.0), Color("6e5a46")])
	out.append([Vector3(0.6, 1.3, 1.6), Vector3(-size.x / 2.0 + 0.35, 0, -3.5), Color("7a7e84")])
	# The staff door, flat on the back wall.
	out.append([Vector3(1.0, 2.1, 0.06), Vector3(BANK_STAFF_DOOR.x, 0, back + 0.03), Color("3a2a1e")])
	# The vault door, its lit rim and its wheel.
	var vault := BANK_VAULT
	out.append([Vector3(2.8, 2.8, 0.5), Vector3(vault.x, 0, back + 0.25), Color("8a8c90")])
	out.append([Vector3(3.1, 0.12, 0.06), Vector3(vault.x, 2.8, back + 0.53), Color("ffd27a"), true])
	out.append([Vector3(0.12, 2.9, 0.06), Vector3(vault.x - 1.5, 0, back + 0.53), Color("ffd27a"), true])
	out.append([Vector3(0.12, 2.9, 0.06), Vector3(vault.x + 1.5, 0, back + 0.53), Color("ffd27a"), true])
	out.append([Vector3(0.8, 0.8, 0.1), Vector3(vault.x, 1.0, back + 0.55), Color("4a4c50")])
	# The lobby: two benches, four pillars, a plant by the door.
	out.append([Vector3(1.8, 0.45, 0.5), Vector3(-5.0, 0, 3.6), Color("3a3a3e")])
	out.append([Vector3(1.8, 0.45, 0.5), Vector3(5.0, 0, 3.6), Color("3a3a3e")])
	for x in [-7.0, 7.0]:
		for z in [2.2, 5.6]:
			out.append([Vector3(0.6, 4.5, 0.6), Vector3(x, 0, z), Color("d8d4ca")])
	out.append([Vector3(0.5, 0.9, 0.5), Vector3(right - 0.6, 0, size.y / 2.0 - 0.6), Color("3e6b2a")])
	return out


func _slab(room: Node3D, body: StaticBody3D, size: Vector3, at: Vector3, mat: Material) -> void:
	_box(room, size, at, mat)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


func _box(room: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	room.add_child(mi)


## A material from one of Come Up's own room textures, tiled `uv_scale` times.
func _material(kind: StringName, uv_scale: Vector3) -> StandardMaterial3D:
	var key := "%s %s" % [kind, uv_scale]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(texture(kind))
		mat.uv1_scale = uv_scale
		mat.roughness = 0.85
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_materials[key] = mat
	return _materials[key]


## 64 px room textures drawn in code: wood planks, carpet, floor tiles, striped wallpaper, painted
## block wall, a plain ceiling.
static func texture(kind: StringName) -> Image:
	var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for y in 64:
		for x in 64:
			var noise := rng.randf_range(-0.04, 0.04)
			var c: Color
			match kind:
				&"planks":
					var plank := y / 16
					c = Color("8a6040").lightened(0.08 * (plank % 2)) if (x + plank * 23) % 64 != 0 and y % 16 != 0 else Color("4a3020")
				&"carpet":
					c = Color("7a3b3b").lightened(rng.randf_range(0.0, 0.1))
				&"tiles":
					c = Color("4a4a4c") if x % 32 == 0 or y % 32 == 0 else Color("b8b4aa")
				&"wallpaper":
					c = Color("d8c9a8") if (x / 8) % 2 == 0 else Color("cbb894")
				&"block":
					c = Color("6a6c70") if y % 16 == 0 or (x + (y / 16) * 16) % 32 == 0 else Color("a4a6a8")
				&"ceiling":
					c = Color("e6e2da")
				&"concrete":
					c = Color("4c4a46") if (x * 7 + y * 3) % 61 == 0 else Color("6c6a66").lightened(rng.randf_range(0.0, 0.08))
				_:
					push_error("Interiors.texture: no texture %s" % kind)
					c = Color.MAGENTA
			img.set_pixel(x, y, Color(c.r + noise, c.g + noise, c.b + noise))
	img.generate_mipmaps()
	return img
