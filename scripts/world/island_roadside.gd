class_name IslandRoadside
extends RefCounted
## What lines the island's country roads: telegraph poles with three wires on one side of every
## asphalt road out of town, and guardrails where a road's edge drops away down a slope. Placed per
## streamed cell like IslandScatter (each pole belongs to the cell it stands in; its wires run on to
## the next pole), always the same for the same cell.

const KINDS: Array[StringName] = [&"pole", &"wire", &"rail"]
const POLE_GAP := 40.0
## Metres from the road's edge to the poles.
const POLE_OFF := 5.0
const POLE_HEIGHT := 7.5
## The cross-arm's wire ends, metres either side of the pole.
const ARM := 0.9
const RAIL_GAP := 4.0
## A rail goes up where the ground RAIL_LOOK past the road's flat verge (the engine's ROAD_VERGE + GRID
## past its edge, which grading holds at the road's level) lies RAIL_DROP or more below the road: a fill or
## a slope falling away at 1 : 3 or steeper.
const RAIL_LOOK := 12.0
const RAIL_DROP := 4.0
## A pole spot on a road's carriageway (or this close to its edge) slides on POLE_SLIDE along its line, up
## to POLE_TRIES times, or is left out (the wires span on to the next pole).
const POLE_CLEAR := 1.0
const POLE_SLIDE := 5.0
const POLE_TRIES := 3
const WOOD := Color("6b4e3a")
const WIRE := Color("25221f")
const STEEL := Color("b8bdb8")
const VISIBLE := {&"pole": 500.0, &"wire": 260.0, &"rail": 300.0}

static var _meshes := {}
static var _material: StandardMaterial3D


## The roads poles and rails follow: asphalt, out of the City, not a settlement's streets (IslandTowns).
static func country_roads(layout: EstateLayout) -> Array[int]:
	var out: Array[int] = []
	var town := District.RECT.grow(District.CITY_FRINGE + 30.0)
	for i in layout.roads.size():
		var r: Dictionary = layout.roads[i]
		if r.has("surface") or r.has("town") or town.has_point((r.from + r.to) / 2.0):
			continue
		out.append(i)
	return out


## {kind: Array[Transform3D]} for `cell`.
static func place(layout: EstateLayout, cell: Vector2i) -> Dictionary:
	var out := {}
	for kind in KINDS:
		out[kind] = [] as Array[Transform3D]
	var area := WorldCells.cell_rect(cell)
	for line: Array in pole_lines(layout):
		_poles(layout, line, area, out)
	for i in country_roads(layout):
		var r: Dictionary = layout.roads[i]
		if Rect2(r.from, Vector2.ZERO).expand(r.to).grow(r.width / 2.0 + 2.0).intersects(area):
			_rails(layout, r, area, out)
	return out


## The pole spots of every line of poles: one line down each chain of country roads that run on into each
## other (a road drawn as a curve is many short legs), a spot every POLE_GAP along the chain, POLE_OFF past
## the road's left edge. A line stops where its road enters a settlement and starts again where it leaves.
## Each spot {at: Vector2, yaw}. Worked out once per layout.
static func pole_lines(layout: EstateLayout) -> Array:
	if _lines_of == layout:
		return _lines
	_lines_of = layout
	_lines = []
	for chain: Array in _chains(layout):
		var line: Array = []
		var next := POLE_GAP / 2.0
		var walked := 0.0
		for leg: Array in chain:
			var a: Vector2 = leg[0]
			var b: Vector2 = leg[1]
			var w: float = leg[2]
			var length := a.distance_to(b)
			var dir := (b - a) / length
			var side := Vector2(-dir.y, dir.x) * (w / 2.0 + POLE_OFF)
			while next <= walked + length:
				var at := a + dir * (next - walked) + side
				for _try in POLE_TRIES:
					if not _on_road(layout, at) or next + POLE_SLIDE > walked + length:
						break
					next += POLE_SLIDE
					at = a + dir * (next - walked) + side
				if IslandTowns.contains(at):
					# The line stops at a settlement and starts again past it.
					if not line.is_empty():
						_lines.append(line)
					line = []
				elif not _on_road(layout, at):
					line.append({at = at, yaw = atan2(-dir.y, dir.x)})
				next += POLE_GAP
			walked += length
		_lines.append(line)
	return _lines


static var _lines_of: EstateLayout
static var _lines: Array = []


## Whether `at` lies on a road's carriageway or within POLE_CLEAR of its edge.
static func _on_road(layout: EstateLayout, at: Vector2) -> bool:
	for i in layout.near(&"roads", at, POLE_CLEAR):
		if EstateLayout.segment_distance(layout.roads[i], at) < POLE_CLEAR:
			return true
	return false


## The country roads strung into chains, each an Array of legs [from, to, width] in running order. Two
## roads chain where they are the only two country roads ending at a point and turn less than a bend's
## most there (LaneGraph.BEND_MAX_DEGREES); anywhere else a chain ends.
static func _chains(layout: EstateLayout) -> Array:
	var roads := country_roads(layout)
	var ends := {}
	for i in roads:
		var r: Dictionary = layout.roads[i]
		for p: Vector2 in [r.from, r.to]:
			var key := Vector2i((p * 10.0).round())
			if not ends.has(key):
				ends[key] = []
			ends[key].append(i)
	var used := {}
	var out: Array = []
	# Chain ends first (a road whose `from` joins no other), then whatever is left: loops.
	var order: Array[int] = []
	for i in roads:
		if _partner(layout, ends, i, layout.roads[i].from) < 0:
			order.append(i)
	order.append_array(roads)
	for start in order:
		if used.has(start):
			continue
		var chain: Array = []
		var i: int = start
		var from: Vector2 = layout.roads[i].from
		while i >= 0 and not used.has(i):
			used[i] = true
			var r: Dictionary = layout.roads[i]
			var to: Vector2 = r.to if from.is_equal_approx(r.from) else r.from
			chain.append([from, to, float(r.width)])
			i = _partner(layout, ends, i, to)
			from = to
		out.append(chain)
	return out


## The one other country road that runs on from road `i` at its end `p`, or -1.
static func _partner(layout: EstateLayout, ends: Dictionary, i: int, p: Vector2) -> int:
	var there: Array = ends.get(Vector2i((p * 10.0).round()), [])
	if there.size() != 2:
		return -1
	var j: int = there[0] if there[1] == i else there[1]
	var r: Dictionary = layout.roads[i]
	var q: Dictionary = layout.roads[j]
	var into: Vector2 = (p - (r.from if p.is_equal_approx(r.to) else r.to)).normalized()
	var out: Vector2 = ((q.to if p.is_equal_approx(q.from) else q.from) - p).normalized()
	return j if into.dot(out) > cos(deg_to_rad(LaneGraph.BEND_MAX_DEGREES)) else -1


## Where pole spot `spot` stands on the ground, or a Vector3 with NAN y where it can't: on a road, a
## building, water or the sea.
static func pole_ground(layout: EstateLayout, spot: Dictionary) -> Vector3:
	var at: Vector2 = spot.at
	if not GroundDetail.is_open(layout, at, 1.0) or not layout.terrain.water_at(at).is_empty():
		return Vector3(at.x, NAN, at.y)
	var h := layout.height_at(at)
	return Vector3(at.x, h if h > WorldMap.SEA_LEVEL + 0.3 else NAN, at.y)


static func _slanted(r: Dictionary) -> bool:
	return not is_equal_approx(r.from.x, r.to.x) and not is_equal_approx(r.from.y, r.to.y)


## A turn about Y that lays local X along `r` (and a pole's cross-arm, local Z, across it).
static func _yaw(r: Dictionary) -> float:
	if not _slanted(r):
		return 0.0 if is_equal_approx(r.from.y, r.to.y) else PI / 2.0
	var dir: Vector2 = (r.to - r.from).normalized()
	return atan2(-dir.y, dir.x)


static func _poles(layout: EstateLayout, line: Array, area: Rect2, out: Dictionary) -> void:
	for k in line.size():
		var spot: Dictionary = line[k]
		if not area.has_point(spot.at):
			continue
		var p := pole_ground(layout, spot)
		if is_nan(p.y):
			continue
		out[&"pole"].append(Transform3D(Basis(Vector3.UP, spot.yaw), p))
		if k == line.size() - 1:
			continue
		var q := pole_ground(layout, line[k + 1])
		if is_nan(q.y):
			continue
		var across := Basis(Vector3.UP, spot.yaw) * Vector3(0, 0, ARM)
		var across_next := Basis(Vector3.UP, line[k + 1].yaw) * Vector3(0, 0, ARM)
		for side: Array in [[across, across_next], [-across, -across_next], [Vector3(0, 0.6, 0), Vector3(0, 0.6, 0)]]:
			var a: Vector3 = p + Vector3(0, POLE_HEIGHT - 0.3, 0) + side[0]
			var b: Vector3 = q + Vector3(0, POLE_HEIGHT - 0.3, 0) + side[1]
			out[&"wire"].append(_stretch(a, b))


## A unit-long mesh along +Z stretched from `a` to `b`.
static func _stretch(a: Vector3, b: Vector3) -> Transform3D:
	var d := b - a
	var basis := Basis.looking_at(d, Vector3.UP, true) * Basis.from_scale(Vector3(1, 1, d.length()))
	return Transform3D(basis, a)


static func _rails(layout: EstateLayout, r: Dictionary, area: Rect2, out: Dictionary) -> void:
	var t := layout.terrain
	var dir: Vector2 = (r.to - r.from).normalized()
	var length: float = (r.to - r.from).length()
	var yaw := _yaw(r)
	var steps := int(length / RAIL_GAP)
	for k in range(1, steps):
		var centre: Vector2 = r.from + dir * (k * RAIL_GAP)
		if not area.has_point(centre):
			continue
		var level := t.road_level_at(centre)
		if is_nan(level) or level < 15.0:
			continue
		for s: float in [-1.0, 1.0]:
			var normal := Vector2(-dir.y, dir.x) * s
			var edge: Vector2 = centre + normal * (r.width / 2.0 + 0.7)
			var past: Vector2 = centre + normal * (r.width / 2.0 + TerrainShape.ROAD_VERGE + TerrainShape.GRID + RAIL_LOOK)
			if not t.water_at(past).is_empty() or t.height_at(past) > level - RAIL_DROP:
				continue
			if not is_nan(t.road_level_at(past)) and absf(t.road_level_at(past) - level) < RAIL_DROP:
				continue
			out[&"rail"].append(Transform3D(Basis(Vector3.UP, yaw), Vector3(edge.x, level, edge.y)))


## One cell's roadside node "Roadside_x_y", or null; rails and poles solid.
static func build_cell(layout: EstateLayout, cell: Vector2i) -> Node3D:
	var all := place(layout, cell)
	if all.values().all(func(a: Array) -> bool: return a.is_empty()):
		return null
	var node := Node3D.new()
	node.name = "Roadside_%d_%d" % [cell.x, cell.y]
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
		mi.material_override = material()
		mi.visibility_range_end = VISIBLE[kind]
		mi.visibility_range_end_margin = 30.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if kind == &"wire":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		for xf: Transform3D in list:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			match kind:
				&"pole":
					box.size = Vector3(0.3, POLE_HEIGHT, 0.3)
					cs.transform = Transform3D(xf.basis, xf.origin + Vector3(0, POLE_HEIGHT / 2.0, 0))
				&"rail":
					box.size = Vector3(RAIL_GAP, 0.8, 0.3)
					cs.transform = Transform3D(xf.basis, xf.origin + Vector3(0, 0.4, 0))
				_:
					continue
			cs.shape = box
			body.add_child(cs)
	return node


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.9
	return _material


static func mesh(kind: StringName) -> Mesh:
	if not _meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		match kind:
			&"pole":
				_box(st, Vector3(0, POLE_HEIGHT / 2.0 - 0.5, 0), Vector3(0.24, POLE_HEIGHT + 1.0, 0.24), WOOD)
				_box(st, Vector3(0, POLE_HEIGHT - 0.3, 0), Vector3(0.14, 0.14, ARM * 2.0 + 0.3), WOOD.darkened(0.1))
				for z: float in [-ARM, ARM]:
					_box(st, Vector3(0, POLE_HEIGHT - 0.15, z), Vector3(0.1, 0.18, 0.1), Color("d8d2c0"))
				_box(st, Vector3(0, POLE_HEIGHT + 0.3, 0), Vector3(0.1, 0.18, 0.1), Color("d8d2c0"))
			&"wire":
				_box(st, Vector3(0, 0, 0.5), Vector3(0.035, 0.035, 1.0), WIRE)
			&"rail":
				_box(st, Vector3(0, 0.62, 0), Vector3(RAIL_GAP, 0.3, 0.08), STEEL)
				_box(st, Vector3(-RAIL_GAP / 2.0 + 0.1, 0.1, 0.05), Vector3(0.12, 1.0, 0.12), STEEL.darkened(0.25))
		st.generate_normals()
		_meshes[kind] = st.commit()
	return _meshes[kind]


static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, colour: Color) -> void:
	var h := size / 2.0
	var c: Array[Vector3] = []
	for k in 8:
		c.append(centre + Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z))
	for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		IslandScatter._tri(st, c[f[0]], c[f[1]], c[f[2]], colour, centre)
		IslandScatter._tri(st, c[f[0]], c[f[2]], c[f[3]], colour, centre)
