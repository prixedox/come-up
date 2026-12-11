class_name SliceMap
extends RefCounted
## The test map: the City cut out of the v5 island (tools/island5, `-- export`), loaded from FILE in place of
## District's grid (District.slice). The cut's roads and streets become the layout's roads, so traffic, people
## and police run on them as on any map; its kit buildings, trees and street furniture stand over the engine's
## ground as instanced meshes with box collision; the Hustler's places sit on the pavements nearest the
## concept's spots.

const FILE := "res://assets/maps/city_slice.dat"
const KIT := "res://assets/kit/"
const MAP_SIZE := Vector2(5120, 5120)
## The cut's districts as the game's four (Districts.LIST).
const GAME_DISTRICT := {
	"Downtown": "downtown", "Crown Hills": "downtown", "Old Town": "old_town", "Motel Row": "old_town",
	"Northside": "old_town", "Riverbend": "old_town", "The Docks": "docks", "Canal Yards": "docks",
	"MARSHPORT": "docks", "Eastside": "suburbs", "Southgate": "suburbs", "The Projects": "suburbs",
}
## Spots on the pavement this far apart along each street.
const SPOT_STEP := 10.0
## Spots keep this far from another road's end or crossing.
const JUNCTION_CLEAR := 14.0
## Street lines turned into straight roads: a new leg where the line turns more than this, or this long.
const LEG_TURN := 0.14
const LEG_MAX := 40.0

static var _data: Dictionary
static var _layout: EstateLayout
static var _places: Places
static var _pavement: Array[Vector3] = []
static var _kerbs: Array[Vector3] = []
## Building footprints (Rect2 in XZ, axis-aligned bounds) in 32 m cells, to keep spots off them.
static var _foot: Dictionary = {}
static var _meshes: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(FILE, FileAccess.READ)
		assert(f != null, "SliceMap: no %s (tools/island5/play.sh export)" % FILE)
		_data = f.get_var()
	return _data


static func rect() -> Rect2:
	return data().rect


static func layout() -> EstateLayout:
	if _layout != null:
		return _layout
	var d := data()
	var l := EstateLayout.new()
	l.size = MAP_SIZE
	var t := TerrainShape.new(5)
	t.set_elevation(d.elevation, d.cols, d.step)
	l.terrain = t
	for r: Dictionary in d.roads:
		var width: float = r.half * 2.0
		WorldMap.road(l, _legs(r.points), width, &"grass" if r.kind == "route" else &"pavement")
	t.grade(l.roads)
	_layout = l
	return l


## A sampled line as straight legs: a corner kept where the line turns by more than LEG_TURN, or every LEG_MAX.
static func _legs(points: PackedVector2Array) -> Array:
	var out: Array = [points[0]]
	for i in range(1, points.size() - 1):
		var last: Vector2 = out[out.size() - 1]
		var turn := absf((points[i] - last).angle_to(points[i + 1] - points[i]))
		if turn > LEG_TURN or last.distance_to(points[i]) > LEG_MAX:
			out.append(points[i])
	out.append(points[points.size() - 1])
	return out


static func places() -> Places:
	if _places != null:
		return _places
	_spots()
	var p := Places.new()
	_places = p
	var s: Dictionary = data().spots
	var taken: Array[Vector3] = []
	var at := func(kind: String, i := 0) -> Vector3:
		var list: Array = s.get(kind, [])
		var middle := rect().get_center()
		var q: Vector3 = _nearest(list[mini(i, list.size() - 1)] if not list.is_empty() else Vector3(middle.x, 0, middle.y), taken)
		taken.append(q)
		return q
	p.garage = at.call("start")
	p.spawn = p.garage + Vector3(0, 0.5, 0)
	# The workshop behind the garage's pavement, away from its street (the kit building there makes way).
	var back := _away_from_street(p.garage)
	var floor_at := Vector2(p.garage.x, p.garage.z) + Vector2(back.x, back.z) * 7.5
	p.garage_floor = Rect2(floor_at - Vector2(5.5, 5.5), Vector2(11, 11))
	p.fence = at.call("fence")
	p.fixer = at.call("fixer")
	p.shark = at.call("rival")
	p.motel = at.call("safe")
	p.front = at.call("front")
	p.chop = at.call("chop")
	p.dealer = at.call("respray")
	p.city_hall = at.call("hall")
	p.bank = at.call("police")
	p.payphone = at.call("hospital")
	p.race = at.call("station")
	p.warehouse = at.call("print")
	# The rest stand on pavements in their game district, each the next free spot from the district's middle.
	var by := {guns = "old_town", flat = "old_town", store = "old_town", jewels = "downtown", club = "old_town",
		agent = "downtown", gallery = "downtown", export = "docks", dorn = "docks", mall = "suburbs"}
	for field: String in by:
		var q := _free_in(by[field], taken, field.hash())
		p.set(field, q)
		taken.append(q)
	p.club_car = _nearest_kerb(p.club)
	p.fronts = {varga = _free_in("docks", taken, 1), kings = _free_in("suburbs", taken, 2)}
	taken.append_array(p.fronts.values())
	p.dealer_lot = 20.0
	for i in 4:
		p.drops.append(_free_in(["old_town", "downtown", "docks", "suburbs"][i], taken, 40 + i))
	# Parked cars where the island parks them; the stolen ones in a row by the garage.
	for g: Dictionary in data().kit:
		if g.group != "cars" or "police" in g.file or "bus" in g.file or "truck" in g.file:
			continue
		for xf: Transform3D in g.xf:
			# Kit cars face -Z along their street; the game's cars face +Z.
			p.slots.append(Transform3D(xf.basis.orthonormalized().rotated(Vector3.UP, PI), xf.origin + Vector3(0, 0.6, 0)))
			p.slot_mix.append(PackedFloat32Array(District.MAIN_MIX))
	var side := _street_dir(p.garage)
	for i in 8:
		var q := p.garage + side * (8.0 + 3.5 * i) * (1.0 if i % 2 == 0 else -1.0)
		p.stolen_parking.append(Transform3D(Basis.IDENTITY, Vector3(q.x, layout().height_at(Vector2(q.x, q.z)) + 0.6, q.z)))
	p.printer = Transform3D(Basis(Vector3.UP, PI), Vector3(floor_at.x, p.garage.y, floor_at.y) + back * 4.0)
	p.unmarked = Transform3D(Basis.IDENTITY, _nearest_kerb(p.fixer) + Vector3(0, 0.6, 0))
	for id in ExtraPlaces.ids():
		var entry: Dictionary = ExtraPlaces.LIST[id]
		ExtraPlaces.put(p, id, extra_spots(entry.kind, entry.district))
	for district: String in Districts.LIST:
		p.corners[district] = _free_in(district, p.points(), 99)
	layout().spawn = p.spawn
	return p


## The district of `at`, as the game's four (Districts.LIST); outside the cut, its nearest edge.
static func district_at(at: Vector3) -> String:
	var name := zone_at(at)
	return GAME_DISTRICT.get(name, "suburbs")


## The island's own name for the part of the City `at` is in, or "" off the streets.
static func zone_at(at: Vector3) -> String:
	var d := data()
	var r: Rect2 = d.rect
	var cell: float = d.zone_cell
	var cols: int = d.zone_cols
	var rows := (d.zones as PackedByteArray).size() / cols
	var i := clampi(int((at.x - r.position.x) / cell), 0, cols - 1)
	var j := clampi(int((at.z - r.position.y) / cell), 0, rows - 1)
	return d.zone_names[d.zones[j * cols + i]]


static func place_name(at: Vector3) -> String:
	var name := zone_at(at)
	return name if name != "" else Districts.name_of(district_at(at))


static func city_lanes(lanes: Array) -> Array[int]:
	var out: Array[int] = []
	var r := rect()
	for i in lanes.size():
		var points: PackedVector2Array = lanes[i].points
		if r.has_point(points[points.size() / 2]):
			out.append(i)
	return out


## Spots for an ExtraPlaces entry: kerbs for "kerb", else pavements, in `district`.
static func extra_spots(kind: String, district: String) -> Array[Vector3]:
	_spots()
	var out: Array[Vector3] = []
	for q in (_kerbs if kind == "kerb" else _pavement):
		if district_at(q) == district:
			out.append(q)
	return out


static func pavement_spots(kerb: bool) -> Array[Vector3]:
	_spots()
	return _kerbs if kerb else _pavement


## Front doors of the cut's small houses, for burglary: a step in front of each house's face.
static func house_doors() -> Array[Vector3]:
	var doors: Array[Vector3] = []
	for g: Dictionary in data().kit:
		if g.group == "buildings" and (g.file as String).get_file().begins_with("house"):
			var box := _aabb_of(g.file)
			for xf: Transform3D in g.xf:
				doors.append(xf * Vector3(box.get_center().x, 0, box.position.z - 1.0))
	return doors


## The cut's world: the engine's streamed ground and roads, the kit over it, the Hustler's marks.
static func build() -> Node3D:
	var world := WorldBuilder.build_streamed(layout())
	if world == null:
		return null
	world.name = "District"
	world.add_child(_kit())
	world.add_child(_sea())
	HustleDressing.add(world, places())
	# A plain workshop at the garage, at its ground's height.
	var garage := Node3D.new()
	garage.name = "Garage"
	garage.position.y = places().garage.y
	world.add_child(garage)
	HustleDressing.garage_shell(garage, places())
	return world


static func _sea() -> MeshInstance3D:
	var d := data()
	var n: int = d.cols
	var mask := Image.create_from_data(n, n, false, Image.FORMAT_L8, d.land)
	var shader := Shader.new()
	# The sea: drawn only off the island's land mask, so low ground inland (the canal, the storm drain) stays dry.
	shader.code = """shader_type spatial;
uniform sampler2D land : filter_linear;
uniform vec4 colour : source_color;
uniform float size;
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 uv = world / size;
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0 && texture(land, uv).r > 0.002) { discard; }
	ALBEDO = colour.rgb;
	ROUGHNESS = 0.1;
}"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("land", ImageTexture.create_from_image(mask))
	m.set_shader_parameter("colour", Color("2a6f8f"))
	m.set_shader_parameter("size", float(n - 1) * float(d.step))
	var plane := PlaneMesh.new()
	plane.size = MAP_SIZE * 2.0
	plane.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Sea"
	mi.mesh = plane
	mi.position = Vector3(MAP_SIZE.x / 2.0, -0.4, MAP_SIZE.y / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Every kit instance of the cut (parked cars aside: the game parks its own), one MultiMesh per model, and a
## static body of boxes round the buildings and street furniture.
static func _kit() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Kit"
	var body := StaticBody3D.new()
	body.name = "KitBodies"
	holder.add_child(body)
	var unit := BoxMesh.new()
	var box_mat := StandardMaterial3D.new()
	box_mat.vertex_color_use_as_albedo = true
	unit.material = box_mat
	var clear := places().garage_floor.grow(3.0)
	for g: Dictionary in data().kit:
		if g.group == "cars":
			continue
		var file: String = g.file
		var xf: Array = g.xf
		var colours: PackedColorArray = g.colours
		if g.group == "buildings":
			var box := _aabb_of(file)
			var keep := range(xf.size()).filter(func(i: int) -> bool:
				var b: AABB = (xf[i] as Transform3D) * box
				return not clear.intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)))
			xf = keep.map(func(i: int) -> Transform3D: return xf[i])
			colours = PackedColorArray(keep.map(func(i: int) -> Color: return colours[i]))
		var mesh: Mesh = unit if file == "box" else _kit_mesh(file)
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_color(i, colours[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = file.get_file().get_basename() if file != "box" else "box_%s" % g.group
		mmi.multimesh = mm
		mmi.visibility_range_end = 900.0 if g.group == "buildings" else 260.0
		holder.add_child(mmi)
		# Only the buildings are solid: lamps, benches and bins stand on the pavements people walk.
		if g.group != "buildings":
			continue
		var aabb := mesh.get_aabb()
		for t: Transform3D in xf:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = aabb.size.max(Vector3.ONE * 0.2)
			shape.shape = box
			shape.transform = t * Transform3D(Basis.IDENTITY, aabb.get_center())
			body.add_child(shape)
	return holder


## A kit model's mesh, loaded from its glb at run time; "wall_", "leaf" and "body" materials take the
## instance colour.
static func _kit_mesh(file: String) -> Mesh:
	if _meshes.has(file):
		return _meshes[file]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(KIT + file, state) != OK:
		push_error("SliceMap: cannot load " + file)
		return null
	var scene := doc.generate_scene(state)
	var mesh: Mesh = null
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		mesh = (node as MeshInstance3D).mesh
		break
	scene.free()
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			m = m.duplicate()
			var name := m.resource_name
			if name.begins_with("wall_") or name.begins_with("leaf") or name.begins_with("body"):
				m.albedo_color = Color.WHITE
				m.vertex_color_use_as_albedo = true
			mesh.surface_set_material(i, m)
	_meshes[file] = mesh
	return mesh


## Pavement and kerb spots every SPOT_STEP along each street of the cut, off the junctions and the buildings.
static func _spots() -> void:
	if not _pavement.is_empty():
		return
	_footprints()
	var l := layout()
	var ends: Array[Vector2] = []
	for r: Dictionary in l.roads:
		ends.append(r.from)
		ends.append(r.to)
	var near_end := SegmentGrid.of_segments(ends.map(func(e: Vector2) -> Dictionary: return {from = e, to = e, width = 0.0}))
	var inner := rect().grow(-10.0)
	for r: Dictionary in l.roads:
		if r.get("verge", &"pavement") != &"pavement":
			continue
		var a: Vector2 = r.from
		var b: Vector2 = r.to
		var dir := (b - a).normalized()
		var side := dir.orthogonal()
		var length := a.distance_to(b)
		var d := SPOT_STEP / 2.0
		while d < length:
			var c := a + dir * d
			d += SPOT_STEP
			if not inner.has_point(c) or _near_junction(near_end, ends, c, a, b):
				continue
			for s: float in [-1.0, 1.0]:
				var walk: Vector2 = c + side * s * (r.width / 2.0 + 1.6)
				var kerb: Vector2 = c + side * s * (r.width / 2.0 + 0.6)
				if _on_road(l, walk) or _under_building(walk):
					continue
				_pavement.append(Vector3(walk.x, l.height_at(walk), walk.y))
				_kerbs.append(Vector3(kerb.x, l.height_at(kerb), kerb.y))


static func _near_junction(grid: SegmentGrid, ends: Array[Vector2], c: Vector2, a: Vector2, b: Vector2) -> bool:
	for k in grid.near(c, JUNCTION_CLEAR):
		var e: Vector2 = ends[k]
		if e.distance_to(c) < JUNCTION_CLEAR and not e.is_equal_approx(a) and not e.is_equal_approx(b):
			return true
	return false


static func _on_road(l: EstateLayout, p: Vector2) -> bool:
	for k in l.near(&"roads", p, 1.0):
		var r: Dictionary = l.roads[k]
		var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
		if q.distance_to(p) < r.width / 2.0 + 0.5:
			return true
	return false


static func _footprints() -> void:
	for g: Dictionary in data().kit:
		if g.group != "buildings":
			continue
		var aabb := _aabb_of(g.file)
		for xf: Transform3D in g.xf:
			var box := xf * aabb
			var r := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(-0.5)
			var key := Vector2i((r.get_center() / 32.0).floor())
			_foot.get_or_add(key, []).append(r)


## The local bounds of a kit model, from its mesh (a box is the unit cube).
static func _aabb_of(file: String) -> AABB:
	if file == "box":
		return AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
	var mesh := _kit_mesh(file)
	return mesh.get_aabb() if mesh != null else AABB(Vector3(-4, 0, -4), Vector3(8, 6, 8))


static func _under_building(p: Vector2) -> bool:
	var key := Vector2i((p / 32.0).floor())
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for r: Rect2 in _foot.get(key + Vector2i(dx, dy), []):
				if r.has_point(p):
					return true
	return false


## The free pavement spot nearest `to`, at least 12 m from every taken one.
static func _nearest(to: Vector3, taken: Array) -> Vector3:
	var best := to
	var dist := INF
	for q in _pavement:
		var d := q.distance_squared_to(to)
		if d < dist and taken.all(func(t: Vector3) -> bool: return t.distance_to(q) > 12.0):
			dist = d
			best = q
	return best


## A free pavement spot in `district`: the seed picks among the 12 nearest its middle.
static func _free_in(district: String, taken: Array, seed: int) -> Vector3:
	var mine := _pavement.filter(func(q: Vector3) -> bool: return district_at(q) == district)
	if mine.is_empty():
		mine = _pavement
	var middle := Vector3.ZERO
	for q: Vector3 in mine:
		middle += q
	middle /= mine.size()
	mine.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	var free := mine.filter(func(q: Vector3) -> bool: return taken.all(func(t: Vector3) -> bool: return t.distance_to(q) > 12.0))
	if free.is_empty():
		free = mine
	return free[absi(seed) % mini(12, free.size())]


static func _nearest_kerb(to: Vector3) -> Vector3:
	var best := to
	var dist := INF
	for q in _kerbs:
		var d := q.distance_squared_to(to)
		if d < dist:
			dist = d
			best = q
	return best


## From the street nearest `at` towards `at`, as a unit XZ vector.
static func _away_from_street(at: Vector3) -> Vector3:
	var l := layout()
	var p := Vector2(at.x, at.z)
	var best := INF
	var out := Vector2.DOWN
	for k in l.near(&"roads", p, 30.0):
		var r: Dictionary = l.roads[k]
		var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
		if q.distance_to(p) < best and q.distance_to(p) > 0.01:
			best = q.distance_to(p)
			out = (p - q).normalized()
	return Vector3(out.x, 0, out.y)


## Along the street nearest `at`, as a unit XZ vector.
static func _street_dir(at: Vector3) -> Vector3:
	var l := layout()
	var p := Vector2(at.x, at.z)
	var best := INF
	var dir := Vector2.RIGHT
	for k in l.near(&"roads", p, 30.0):
		var r: Dictionary = l.roads[k]
		var d := Geometry2D.get_closest_point_to_segment(p, r.from, r.to).distance_to(p)
		if d < best:
			best = d
			dir = (r.to - r.from).normalized()
	return Vector3(dir.x, 0, dir.y)
