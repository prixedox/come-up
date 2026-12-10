class_name IslandScatter
extends RefCounted
## The small things that make open country read as a place: boulders up the mountain and along the
## cliffs, red rocks and cacti on the Red Flats, reeds on the marsh and the riverbanks, hay bales on
## the meadow fields. Built per streamed cell (one MultiMesh per kind and one body for the solid ones)
## when the cell loads, freed when it unloads; the same cell always gets the same things.

const KINDS: Array[StringName] = [&"boulder", &"red_rock", &"cactus", &"reeds", &"hay_bale"]
## Candidate spots per cell are a jittered grid this far apart.
const SPACING := 9.0
## Candidate rows placed per frame while a cell streams in (a whole cell is ~14 ms on a slow CPU).
const ROWS_PER_FRAME := 4
## Each kind fades out past this many metres.
const VISIBLE := {&"boulder": 420.0, &"red_rock": 420.0, &"cactus": 260.0, &"reeds": 160.0, &"hay_bale": 260.0}
const FERRY_MARSH := Vector2(3150, 4570)
const MARSH_RADIUS := 300.0
## Reeds grow within this many metres of a water's edge.
const REED_BANK := 9.0
const STONE := Color("8d8a80")
const RED := Color("b0573a")
const CACTUS := Color("4f7a4a")
const REED := Color("8f9a55")
const STRAW := Color("d6b765")

static var _meshes := {}
static var _materials := {}


## Builds each cell's scatter and roadside (IslandRoadside) as `streamer` loads it, under `parent`.
static func stream(parent: Node3D, layout: EstateLayout, streamer: WorldStreamer) -> void:
	var root := Node3D.new()
	root.name = "Scatter"
	parent.add_child(root)
	var built := {}
	streamer.cell_loaded.connect(func(cell: Vector2i) -> void:
		if built.has(cell) or not is_instance_valid(root):
			return
		built[cell] = null
		var all := empty()
		var n := rows()
		for row in range(0, n, ROWS_PER_FRAME):
			place_rows(layout, cell, row, mini(row + ROWS_PER_FRAME, n), all)
			await root.get_tree().process_frame
			if not is_instance_valid(root) or not built.has(cell):
				return
		var holder := Node3D.new()
		holder.name = "Cell_%d_%d" % [cell.x, cell.y]
		var node := assemble(cell, all)
		if node != null:
			holder.add_child(node)
		var side := IslandRoadside.build_cell(layout, cell)
		if side != null:
			holder.add_child(side)
		root.add_child(holder)
		built[cell] = holder)
	streamer.cell_unloaded.connect(func(cell: Vector2i) -> void:
		if built.has(cell):
			if built[cell] != null and is_instance_valid(built[cell]):
				built[cell].queue_free()
			built.erase(cell))


## What stands in `cell`: {kind: Array[Transform3D]}. Deterministic per cell.
static func place(layout: EstateLayout, cell: Vector2i) -> Dictionary:
	var out := empty()
	place_rows(layout, cell, 0, rows(), out)
	return out


static func empty() -> Dictionary:
	var out := {}
	for kind in KINDS:
		out[kind] = [] as Array[Transform3D]
	return out


## Candidate rows per cell.
static func rows() -> int:
	return int(WorldCells.SIZE / SPACING)


## Adds what stands on candidate rows [from, to) of `cell` to `out` (so a cell can be built over frames).
static func place_rows(layout: EstateLayout, cell: Vector2i, from: int, to: int, out: Dictionary) -> void:
	var area := WorldCells.cell_rect(cell)
	var t := WorldMap.terrain()
	if t == null or District.RECT.grow(District.CITY_FRINGE).encloses(area):
		return
	var biome := IslandLook.biome()
	var meadows: Array[Rect2] = []
	for f: Dictionary in layout.fields:
		if f.get("crop") == &"meadow" and (f.rect as Rect2).intersects(area):
			meadows.append(f.rect)
	var rng := RandomNumberGenerator.new()
	var n := rows()
	for gy in range(from, to):
		for gx in n:
			rng.seed = hash(Vector4i(cell.x, cell.y, gx, gy))
			var at := area.position + (Vector2(gx, gy) + Vector2(0.5, 0.5) + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 0.9) * SPACING
			if District.RECT.grow(District.CITY_FRINGE).has_point(at):
				continue
			var kind := _pick(layout, t, biome, meadows, at, rng.randf())
			if kind == &"":
				continue
			var h := layout.height_at(at)
			# Reeds stand at the water's edge (a bank eases down to the water's level); the rest on dry land.
			if h < WorldMap.SEA_LEVEL + (-0.3 if kind == &"reeds" else 0.4) or not t.water_at(at).is_empty():
				continue
			if not _clear(layout, at, 1.0 if kind == &"reeds" else 3.5):
				continue
			if kind == &"boulder" and h < 60.0 and t.coast_distance(at) > 90.0 and rng.randf() < 0.7:
				continue
			out[kind].append(_transform(kind, at, h, rng))


## The kind for a candidate spot, or &"" for none; `roll` is the spot's own 0..1.
static func _pick(layout: EstateLayout, t: IslandTerrain, biome: Image, meadows: Array[Rect2], at: Vector2, roll: float) -> StringName:
	var px := biome.get_pixelv(Vector2i((at / IslandLook.BIOME_PX).floor()).clamp(Vector2i.ZERO, biome.get_size() - Vector2i.ONE))
	var dry := px.r
	var woods := px.b
	for m in meadows:
		if m.grow(-6.0).has_point(at):
			return &"hay_bale" if roll < 0.035 else &""
	if dry > 0.4:
		if roll < 0.03 * dry:
			return &"cactus"
		if roll < 0.055 * dry:
			return &"red_rock"
		return &""
	if at.distance_to(FERRY_MARSH) < MARSH_RADIUS and roll < 0.3:
		return &"reeds"
	if roll < 0.35 and _near_bank(t, at):
		return &"reeds"
	var base := t.base_at(at)
	if base > 60.0:
		return &"boulder" if roll < lerpf(0.015, 0.07, smoothstep(60.0, 150.0, base)) * (1.0 - 0.6 * woods) else &""
	return &"boulder" if roll < 0.006 else &""


## Open ground `reach` round `at` (GroundDetail only looks 1.5 m out, so a wider stone checks its sides).
static func _clear(layout: EstateLayout, at: Vector2, reach: float) -> bool:
	if not GroundDetail.is_open(layout, at, 1.5):
		return false
	if reach <= 1.5:
		return true
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if not GroundDetail.is_open(layout, at + d * (reach - 1.5), 1.5):
			return false
	return true


static func _near_bank(t: IslandTerrain, at: Vector2) -> bool:
	for w: Dictionary in t.waters:
		if not (w.box as Rect2).grow(REED_BANK).has_point(at):
			continue
		var d: float = TerrainShape._distance_to_line(at, w.points) - w.width / 2.0
		if d > 0.0 and d < REED_BANK:
			return true
	return false


static func _transform(kind: StringName, at: Vector2, h: float, rng: RandomNumberGenerator) -> Transform3D:
	var yaw := rng.randf() * TAU
	var s := 1.0
	var tall := 1.0
	var sink := 0.0
	match kind:
		&"boulder":
			s = rng.randf_range(0.6, 3.2)
			tall = rng.randf_range(0.5, 0.9)
			sink = 0.3 * s
		&"red_rock":
			s = rng.randf_range(1.0, 2.6)
			tall = rng.randf_range(1.2, 2.6)
			sink = 0.4
		&"cactus":
			s = rng.randf_range(0.7, 1.3)
		&"reeds":
			s = rng.randf_range(0.7, 1.4)
		&"hay_bale":
			s = rng.randf_range(0.95, 1.05)
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * tall, s))
	if kind == &"boulder":
		basis = Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized() if rng.randf() < 0.5 else Vector3.UP, rng.randf_range(-0.3, 0.3)) * basis
	return Transform3D(basis, Vector3(at.x, h - sink, at.y))


## One cell's scatter node "Scatter_x_y", or null if nothing stands there.
static func build_cell(layout: EstateLayout, cell: Vector2i) -> Node3D:
	return assemble(cell, place(layout, cell))


static func assemble(cell: Vector2i, all: Dictionary) -> Node3D:
	if all.values().all(func(a: Array) -> bool: return a.is_empty()):
		return null
	var node := Node3D.new()
	node.name = "Scatter_%d_%d" % [cell.x, cell.y]
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	node.add_child(body)
	for kind: StringName in KINDS:
		var list: Array = all[kind]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh(kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = String(kind).to_pascal_case()
		mi.multimesh = mm
		mi.material_override = _material(kind)
		mi.visibility_range_end = VISIBLE[kind]
		mi.visibility_range_end_margin = 30.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if kind == &"reeds":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		if kind != &"reeds":
			for xf: Transform3D in list:
				_collider(body, kind, xf)
	return node


## A rough solid matching each kind: cars stop at a boulder or a bale, not at a reed.
static func _collider(body: StaticBody3D, kind: StringName, xf: Transform3D) -> void:
	var scale := xf.basis.get_scale()
	var shape: Shape3D
	var lift := 0.0
	match kind:
		&"boulder", &"red_rock":
			var box := BoxShape3D.new()
			box.size = Vector3(1.4 * scale.x, 1.6 * scale.y, 1.4 * scale.z)
			shape = box
			lift = 0.6 * scale.y
		&"cactus":
			var c := CylinderShape3D.new()
			c.radius = 0.3 * scale.x
			c.height = 3.2 * scale.y
			shape = c
			lift = 1.6 * scale.y
		&"hay_bale":
			var b := BoxShape3D.new()
			b.size = Vector3(1.5, 1.5, 1.4)
			shape = b
			lift = 0.75
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin + Vector3(0, lift, 0))
	body.add_child(cs)


## The kind's low-poly mesh, flat-shaded and vertex-coloured, built once.
static func mesh(kind: StringName) -> Mesh:
	if not _meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		match kind:
			&"boulder": _rock(st, STONE, 11)
			&"red_rock": _rock(st, RED, 23)
			&"cactus": _cactus(st)
			&"reeds": _reeds(st)
			&"hay_bale": _bale(st)
		st.generate_normals()
		_meshes[kind] = st.commit()
	return _meshes[kind]


static func _material(kind: StringName) -> StandardMaterial3D:
	if not _materials.has(kind):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.95
		if kind == &"reeds":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[kind] = m
	return _materials[kind]


## One flat triangle; with `inside` (a point within its convex piece) wound to face away from it.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, colour: Color, inside := Vector3(NAN, 0, 0)) -> void:
	if not is_nan(inside.x) and (c - a).cross(b - a).dot((a + b + c) / 3.0 - inside) < 0.0:
		var swap := b
		b = c
		c = swap
	for v in [a, b, c]:
		st.set_color(colour)
		st.add_vertex(v)


## A lumpy rock about a metre across: a squashed ring of points round a top and a bottom, jittered.
static func _rock(st: SurfaceTool, colour: Color, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var rings: Array = []
	for ring: Array in [[-0.3, 0.75], [0.45, 0.8], [1.0, 0.5]]:
		var pts: Array[Vector3] = []
		for k in 7:
			var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / 7.0
			var r: float = ring[1] * rng.randf_range(0.8, 1.15)
			pts.append(Vector3(cos(a) * r, ring[0] * rng.randf_range(0.9, 1.1), sin(a) * r))
		rings.append(pts)
	var top := Vector3(rng.randf_range(-0.1, 0.1), 1.25, rng.randf_range(-0.1, 0.1))
	var bottom := Vector3(0, -0.4, 0)
	for k in 7:
		var j := (k + 1) % 7
		var shade := colour.darkened(rng.randf_range(0.0, 0.15))
		_tri(st, bottom, rings[0][j], rings[0][k], shade)
		for r in 2:
			_tri(st, rings[r][k], rings[r][j], rings[r + 1][j], shade)
			_tri(st, rings[r][k], rings[r + 1][j], rings[r + 1][k], shade.lightened(0.05))
		_tri(st, rings[2][k], rings[2][j], top, shade.lightened(0.08))


static func _prism(st: SurfaceTool, from: Vector3, to: Vector3, radius: float, colour: Color, sides := 6) -> void:
	var axis := (to - from).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var up := axis.cross(side)
	for k in sides:
		var a := TAU * k / sides
		var b := TAU * (k + 1) / sides
		var oa := (side * cos(a) + up * sin(a)) * radius
		var ob := (side * cos(b) + up * sin(b)) * radius
		var mid := (from + to) / 2.0
		_tri(st, from + oa, from + ob, to + ob, colour, mid)
		_tri(st, from + oa, to + ob, to + oa, colour, mid)
		_tri(st, to + oa, to + ob, to + axis * radius * 0.6, colour.lightened(0.08), mid)


## A three-metre cactus: a trunk and two arms that bend up.
static func _cactus(st: SurfaceTool) -> void:
	_prism(st, Vector3(0, -0.2, 0), Vector3(0, 3.0, 0), 0.28, CACTUS)
	_prism(st, Vector3(0, 1.2, 0), Vector3(0.75, 1.3, 0), 0.18, CACTUS)
	_prism(st, Vector3(0.75, 1.2, 0), Vector3(0.75, 2.2, 0), 0.18, CACTUS)
	_prism(st, Vector3(0, 1.7, 0), Vector3(-0.6, 1.8, 0), 0.16, CACTUS)
	_prism(st, Vector3(-0.6, 1.7, 0), Vector3(-0.6, 2.5, 0), 0.16, CACTUS)


## A clump of reeds: thin blades leaning out from a point, two seed heads.
static func _reeds(st: SurfaceTool) -> void:
	for k in 9:
		var a := TAU * k / 9.0 + 0.4 * sin(k * 2.3)
		var lean := Vector3(cos(a), 0, sin(a)) * (0.25 + 0.15 * (k % 3))
		var tip := lean + Vector3(0, 1.4 + 0.3 * ((k * 7) % 4), 0)
		var across := Vector3(-sin(a), 0, cos(a)) * 0.05
		var base := lean * 0.2
		_tri(st, base - across, base + across, tip, REED.darkened(0.05 * (k % 3)))
	for x: float in [-0.2, 0.25]:
		_prism(st, Vector3(x, 1.5, 0.1), Vector3(x * 1.1, 1.85, 0.12), 0.05, Color("6b4e3a"), 4)


## A round bale lying on its side, 1.5 m across.
static func _bale(st: SurfaceTool) -> void:
	var sides := 12
	var r := 0.75
	var half := 0.7
	for k in sides:
		var a := TAU * k / sides
		var b := TAU * (k + 1) / sides
		var pa := Vector3(0, r + sin(a) * r, cos(a) * r)
		var pb := Vector3(0, r + sin(b) * r, cos(b) * r)
		var shade := STRAW.darkened(0.06 * (k % 2))
		var mid := Vector3(0, r, 0)
		_tri(st, pa + Vector3(-half, 0, 0), pb + Vector3(-half, 0, 0), pb + Vector3(half, 0, 0), shade, mid)
		_tri(st, pa + Vector3(-half, 0, 0), pb + Vector3(half, 0, 0), pa + Vector3(half, 0, 0), shade, mid)
		_tri(st, Vector3(half, r, 0), pb + Vector3(half, 0, 0), pa + Vector3(half, 0, 0), STRAW.lightened(0.1), mid)
		_tri(st, Vector3(-half, r, 0), pa + Vector3(-half, 0, 0), pb + Vector3(-half, 0, 0), STRAW.lightened(0.1), mid)
