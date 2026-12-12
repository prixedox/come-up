class_name SliceMap
extends RefCounted
## The test map: the City cut out of the v5 island (tools/island5, `-- export`), loaded from FILE in place of
## District's grid (District.slice). The cut's roads and streets become the layout's roads, so traffic, people
## and police run on them as on any map; its kit buildings, trees and street furniture stand over the engine's
## ground as instanced meshes with box collision; the Hustler's places sit on the pavements nearest the
## concept's spots.

const FILE := "res://assets/maps/city_slice.dat"
const KIT := "res://assets/kit/"
const EXTRAS_FILE := "res://assets/maps/city_slice_extras.scn"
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
static var _roads_cleared := false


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
	var lines: Array = []
	for r: Dictionary in d.roads:
		lines.append({points = _legs(r.points), width = r.half * 2.0, verge = &"grass" if r.kind == "route" else &"pavement"})
	_join_ends(lines)
	_bridge(lines)
	# Dropping a street re-cuts the junctions of those it crossed: again till nothing more drops.
	for _round in 12:
		var kept := _connected(lines)
		var same := kept.size() == lines.size()
		lines = kept
		if same:
			break
	var l := EstateLayout.new()
	l.size = MAP_SIZE
	var t := TerrainShape.new(5)
	t.set_elevation(d.elevation, d.cols, d.step)
	l.terrain = t
	for line: Dictionary in lines:
		WorldMap.road(l, line.points, line.width, line.verge)
	_lane_offsets(l)
	t.grade(l.roads)
	_layout = l
	return l


## A street's loose end (one lying on no other road) runs on to the nearest road within SNAP: the concept's
## streets branch off their parents, but simplified into legs their ends no longer quite touch them.
const SNAP := 40.0
## A street network cut off by the slice's edge is joined to the City when it has this much road (m), by a
## street no longer than BRIDGE_MAX.
const BRIDGE_MIN := 150.0
const BRIDGE_MAX := 260.0


static func _join_ends(lines: Array) -> void:
	var l := EstateLayout.new()
	var owner := PackedInt32Array()
	for i in lines.size():
		var pts: Array = lines[i].points
		for k in pts.size() - 1:
			l.roads.append({from = pts[k], to = pts[k + 1], width = lines[i].width})
			owner.append(i)
	for i in lines.size():
		var pts: Array = lines[i].points
		for end in [0, pts.size() - 1]:
			var p: Vector2 = pts[end]
			var best := SNAP
			var to := Vector2.INF
			var touching := false
			for k in l.near(&"roads", p, SNAP):
				if owner[k] == i:
					continue
				var r: Dictionary = l.roads[k]
				if EstateLayout.on_segment(r, p):
					touching = true
					break
				var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
				if q.distance_to(p) < best:
					best = q.distance_to(p)
					to = q
			if touching or to == Vector2.INF:
				continue
			if end == 0:
				pts.insert(0, to)
			else:
				pts.append(to)


## Town streets keep their lanes near the middle, as the grid's side streets do, so cars parked at the kerb
## (PARK_IN from the edge) leave both lanes clear.
static func _lane_offsets(l: EstateLayout) -> void:
	for r: Dictionary in l.roads:
		if r.verge == &"pavement":
			r.lane_offset = clampf(r.width / 2.0 - 3.2, 1.1, r.width / 4.0)


## Streets the cut left as islands of their own (the docks join the City beyond the slice's edge): each
## network of at least BRIDGE_MIN m of road gets a straight street to the nearest point of the biggest one,
## nearest first, when that is within BRIDGE_MAX.
static func _bridge(lines: Array) -> void:
	var l := EstateLayout.new()
	var owner := PackedInt32Array()
	for i in lines.size():
		var pts: Array = lines[i].points
		for k in pts.size() - 1:
			l.roads.append({from = pts[k], to = pts[k + 1], width = lines[i].width})
			owner.append(i)
	# Lines that touch share a network (union-find).
	var root := range(lines.size())
	var find := func(f: Callable, i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	for i in lines.size():
		for p: Vector2 in lines[i].points:
			for k in l.near(&"roads", p, 1.0):
				var r: Dictionary = l.roads[k]
				if Geometry2D.get_closest_point_to_segment(p, r.from, r.to).distance_to(p) < 1.0:
					root[find.call(find, i)] = find.call(find, owner[k])
	var length := {}
	for k in l.roads.size():
		var c: int = find.call(find, owner[k])
		length[c] = length.get(c, 0.0) + (l.roads[k].from as Vector2).distance_to(l.roads[k].to)
	var main: int = length.keys().reduce(func(a: int, b: int) -> int: return a if length[a] >= length[b] else b)
	var joined := {main: true}
	while true:
		var best := BRIDGE_MAX
		var link: Array = []
		for c: int in length:
			if joined.has(c) or length[c] < BRIDGE_MIN:
				continue
			for i in lines.size():
				if find.call(find, i) != c:
					continue
				for p: Vector2 in lines[i].points:
					for k in l.near(&"roads", p, best):
						if not joined.has(find.call(find, owner[k])):
							continue
						var r: Dictionary = l.roads[k]
						var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
						if q.distance_to(p) < best:
							best = q.distance_to(p)
							link = [c, p, q]
		if link.is_empty():
			return
		joined[link[0]] = true
		lines.append({points = [link[1], link[2]], width = 8.0, verge = &"pavement"})
		l.roads.append({from = link[1], to = link[2], width = 8.0})
		owner.append(lines.size() - 1)
		root.append(find.call(find, main))


## Only the roads of the biggest strongly connected part of their lane graph: police, traffic and the GPS
## route between any two lanes, so a street cut off from the rest is left out.
static func _connected(lines: Array) -> Array:
	var l := EstateLayout.new()
	l.size = MAP_SIZE
	var owner := PackedInt32Array()
	for i in lines.size():
		var before := l.roads.size()
		WorldMap.road(l, lines[i].points, lines[i].width, lines[i].verge)
		for k in l.roads.size() - before:
			owner.append(i)
	_lane_offsets(l)
	var g := LaneGraph.from_layout(l)
	var n := g.lanes.size()
	var back: Array[PackedInt32Array] = []
	back.resize(n)
	for a in n:
		for b in g.next[a]:
			back[b].append(a)
	# Kosaraju: finish order on the graph, then components on its reverse.
	var order := PackedInt32Array()
	var seen := PackedByteArray()
	seen.resize(n)
	for s in n:
		if seen[s]:
			continue
		var stack: Array = [[s, 0]]
		seen[s] = 1
		while not stack.is_empty():
			var top: Array = stack[stack.size() - 1]
			var nexts: PackedInt32Array = g.next[top[0]]
			if top[1] < nexts.size():
				var m: int = nexts[top[1]]
				top[1] += 1
				if not seen[m]:
					seen[m] = 1
					stack.append([m, 0])
			else:
				order.append(top[0])
				stack.pop_back()
	var comp := PackedInt32Array()
	comp.resize(n)
	comp.fill(-1)
	var sizes := PackedInt32Array()
	for idx in range(n - 1, -1, -1):
		var s: int = order[idx]
		if comp[s] >= 0:
			continue
		var c := sizes.size()
		sizes.append(0)
		var stack: Array[int] = [s]
		comp[s] = c
		while not stack.is_empty():
			var a: int = stack.pop_back()
			sizes[c] += 1
			for b in back[a]:
				if comp[b] < 0:
					comp[b] = c
					stack.append(b)
	var biggest := 0
	for c in sizes.size():
		if sizes[c] > sizes[biggest]:
			biggest = c
	# A segment stays when every lane on it is in the biggest part; a street is split where segments drop.
	var good := PackedByteArray()
	good.resize(l.roads.size())
	good.fill(1)
	for a in n:
		if comp[a] != biggest:
			good[g.lanes[a].road] = 0
	var out: Array = []
	var k := 0
	for i in lines.size():
		var pts: Array = lines[i].points
		var run: Array = []
		for j in pts.size() - 1:
			if good[k]:
				if run.is_empty():
					run.append(pts[j])
				run.append(pts[j + 1])
			elif run.size() > 1:
				out.append({points = run, width = lines[i].width, verge = lines[i].verge})
				run = []
			k += 1
		if run.size() > 1:
			out.append({points = run, width = lines[i].width, verge = lines[i].verge})
	print("SliceMap: %d of %d segments in the connected network" % [l.roads.size() - Array(good).count(0), l.roads.size()])
	return out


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
	# The island's respray shop is the mod shop (PINNED); the car dealer takes a lot in the suburbs.
	p.dealer = _free_in("suburbs", taken, 5)
	taken.append(p.dealer)
	p.city_hall = at.call("hall")
	# Downtown's far side from the garage: the bank's heist is a drive across town.
	var downtown := _pavement.filter(func(q: Vector3) -> bool: return district_at(q) == "downtown")
	downtown.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(p.garage) > b.distance_squared_to(p.garage))
	p.bank = downtown[0] if not downtown.is_empty() else _free_in("downtown", taken, 7)
	taken.append(p.bank)
	p.hospital = at.call("hospital")
	p.precinct = at.call("police")
	p.payphone = at.call("gas")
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
	# Parked cars where the island parks them, moved to the kerb of their street and facing its traffic; the
	# stolen ones in a row by the garage.
	for g: Dictionary in data().kit:
		if g.group != "cars" or "police" in g.file or "bus" in g.file or "truck" in g.file:
			continue
		for xf: Transform3D in g.xf:
			var slot := _kerb_slot(Vector2(xf.origin.x, xf.origin.z))
			if slot != Transform3D.IDENTITY and p.slots.all(func(t: Transform3D) -> bool: return t.origin.distance_to(slot.origin) > 6.0):
				p.slots.append(slot)
				p.slot_mix.append(PackedFloat32Array(District.MAIN_MIX))
	var side := _street_dir(p.garage)
	for i in 8:
		var q := p.garage + side * (8.0 + 3.5 * i) * (1.0 if i % 2 == 0 else -1.0)
		p.stolen_parking.append(Transform3D(Basis.IDENTITY, Vector3(q.x, layout().height_at(Vector2(q.x, q.z)) + 0.6, q.z)))
	p.printer = Transform3D(Basis(Vector3.UP, PI), Vector3(floor_at.x, p.garage.y, floor_at.y) + back * 4.0)
	p.unmarked = Transform3D(Basis.IDENTITY, _nearest_kerb(p.fixer) + Vector3(0, 0.6, 0))
	for id: String in PINNED:
		var where: String = PINNED[id]
		p.extra[id] = _nearest(s[where][0] if s.has(where) else p.get(where), p.points())
	for id in ExtraPlaces.ids():
		if p.extra.has(id):
			continue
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


## The game's districts as rects for the maps' territory shading: each row of the zone grid's cells cut
## into runs of one district (cells off the streets left out).
static func zone_rects() -> Dictionary:
	var d := data()
	var r: Rect2 = d.rect
	var cell: float = d.zone_cell
	var cols: int = d.zone_cols
	var zones: PackedByteArray = d.zones
	var out := {}
	for id: String in Districts.LIST:
		out[id] = []
	for j in zones.size() / cols:
		var i := 0
		while i < cols:
			var name: String = d.zone_names[zones[j * cols + i]]
			var id: String = GAME_DISTRICT.get(name, "")
			var start := i
			while i < cols and GAME_DISTRICT.get(d.zone_names[zones[j * cols + i]], "") == id:
				i += 1
			if id != "":
				out[id].append(Rect2(r.position + Vector2(start, j) * cell, Vector2(i - start, 1) * cell))
	return out


## The slice's sea, white over its rect (a pixel a terrain step): where the island's land mask has no land.
static func sea_image() -> Image:
	var d := data()
	var n: int = d.cols
	var step: float = d.step
	var r: Rect2 = d.rect
	var from := Vector2i((r.position / step).floor())
	var size := Vector2i((r.size / step).ceil())
	var land: PackedByteArray = d.land
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	for y in size.y:
		for x in size.x:
			var i := clampi(from.x + x, 0, n - 1)
			var j := clampi(from.y + y, 0, n - 1)
			out.set_pixel(x, y, Color.WHITE if land[j * n + i] == 0 else Color.BLACK)
	return out


## Every building's footprint as the four corners it stands on, turned as it stands.
static func building_outlines() -> Array[PackedVector2Array]:
	_clear_roads()
	var out: Array[PackedVector2Array] = []
	for g: Dictionary in data().kit:
		if g.group != "buildings":
			continue
		var box := _aabb_of(g.file)
		for t: Transform3D in g.xf:
			var corners := PackedVector2Array()
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var w := t * (box.position + Vector3(box.size.x * c.x, 0.0, box.size.z * c.y))
				corners.append(Vector2(w.x, w.z))
			out.append(corners)
	return out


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


## The bus's round on the slice: past the garage, the fixer, City Hall, the fence and the motel, a stop at the
## kerb by each.
static func bus_round() -> Array:
	var p := places()
	var route := PackedVector2Array()
	var stops := PackedVector2Array()
	for at: Vector3 in [p.garage, p.fixer, p.city_hall, p.fence, p.motel]:
		var kerb := _nearest_kerb(at)
		route.append(_on_nearest_road(Vector2(kerb.x, kerb.z)))
		stops.append(Vector2(kerb.x, kerb.z))
	return [route, stops]


static func _on_nearest_road(p: Vector2) -> Vector2:
	var l := layout()
	var best := INF
	var out := p
	for k in l.near(&"roads", p, 40.0):
		var r: Dictionary = l.roads[k]
		var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			out = q
	return out


## The street race's checkpoints: a loop of about 700 m on the lanes from the organiser's mark, one every
## RACE_STEP, the first the start line and the last the finish.
const RACE_STEP := 120.0
static var _race: Array[Vector2] = []
static var _lanes: LaneGraph


static func lanes() -> LaneGraph:
	if _lanes == null:
		_lanes = LaneGraph.from_layout(layout())
	return _lanes


static func race_route() -> Array[Vector2]:
	if not _race.is_empty():
		return _race
	var g := lanes()
	var start := _on_nearest_road(Vector2(places().race.x, places().race.z))
	var wps := PackedVector2Array([start])
	for a: float in [0.5, 0.5 + PI / 2.0, 0.5 + PI]:
		wps.append(_on_nearest_road(start + Vector2(120, 0).rotated(a)))
	var loop := LaneRoute.loop(g, wps)
	_race = [start]
	var run := 0.0
	var last := start
	for lane in loop:
		for q: Vector2 in g.lanes[lane].points:
			run += last.distance_to(q)
			last = q
			if run >= RACE_STEP and q.distance_to(start) > RACE_STEP / 2.0:
				_race.append(q)
				run = 0.0
	_race.append(start)
	return _race


## Where the lost cash lies on the slice: LostCash.COUNT spots off the pavements, in yards and behind
## buildings, at least 60 m apart.
static var _cash: Array[Vector2] = []


static func cash_spots() -> Array[Vector2]:
	if not _cash.is_empty():
		return _cash
	_spots()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var l := layout()
	var tries := 0
	while _cash.size() < LostCash.COUNT and tries < 5000:
		tries += 1
		var q3: Vector3 = _pavement[rng.randi() % _pavement.size()]
		var q := Vector2(q3.x, q3.z)
		var out := _away_from_street(q3)
		q += Vector2(out.x, out.z) * rng.randf_range(5.0, 12.0)
		if _on_road(l, q) or _under_building(q) or not rect().grow(-15.0).has_point(q):
			continue
		if _cash.any(func(c: Vector2) -> bool: return c.distance_to(q) < 60.0):
			continue
		_cash.append(q)
	return _cash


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
		var kind := (g.file as String).get_file().get_basename()
		if g.group == "buildings" and (kind.begins_with("villa") or kind.begins_with("cottage") or kind.begins_with("canal")):
			var box := _aabb_of(g.file)
			for xf: Transform3D in g.xf:
				var door := xf * Vector3(box.get_center().x, 0, box.position.z - 1.0)
				if rect().grow(-20.0).has_point(Vector2(door.x, door.z)) and not places().garage_floor.grow(10.0).has_point(Vector2(door.x, door.z)):
					doors.append(door)
	return doors


## The cut's world: the engine's streamed ground and roads, the kit over it, the Hustler's marks.
static func build() -> Node3D:
	var world := WorldBuilder.build_streamed(layout())
	if world == null:
		return null
	world.name = "District"
	world.add_child(_kit())
	world.add_child(_sea())
	# The cut's one-off meshes from the builder: bridges, landmarks, the plaza's fountain, the spots' buildings.
	if ResourceLoader.exists(EXTRAS_FILE):
		var extras: MeshInstance3D = (load(EXTRAS_FILE) as PackedScene).instantiate()
		world.add_child(extras)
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
	_clear_roads()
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
		if file == "box" and g.group == "buildings":
			holder.add_child(_blocks(xf, colours, box_mat))
		else:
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


## Moves the buildings that stand over a road's lanes back off it, and drops those it cannot (some roads were
## joined up or straightened after the island placed its buildings, and no car drives through a wall). Once,
## before anything reads the buildings.
static func _clear_roads() -> void:
	if _roads_cleared:
		return
	_roads_cleared = true
	for g: Dictionary in data().kit:
		if g.group != "buildings":
			continue
		var box := _aabb_of(g.file)
		var xf: Array = []
		var colours := PackedColorArray()
		for i in g.xf.size():
			var t: Transform3D = g.xf[i]
			for _try in 3:
				var push := _off_road(t, box)
				if push == Vector2.ZERO:
					break
				t.origin += Vector3(push.x, 0.0, push.y)
			if _off_road(t, box) == Vector2.ZERO:
				xf.append(t)
				colours.append(g.colours[i])
		g.xf = xf
		g.colours = colours


## How far to move a building at `t` (model box `box`) to clear the lanes of the road it stands over most, or
## ZERO when it stands over none.
static func _off_road(t: Transform3D, box: AABB) -> Vector2:
	var l := layout()
	var inv := t.affine_inverse()
	var centre := t * box.get_center()
	# The footprint shrunk by a metre for the eaves, porches and awnings a car passes under or beside.
	var s3 := t.basis.get_scale()
	var shrink := Vector3(minf(1.0 / s3.x, box.size.x * 0.25), 0.0, minf(1.0 / s3.z, box.size.z * 0.25))
	var inner := AABB(box.position + shrink, box.size - shrink * 2.0)
	var reach := (t.basis * Vector3(box.size.x, 0.0, box.size.z)).length() / 2.0
	var worst := Vector2.ZERO
	for k in l.near(&"roads", Vector2(centre.x, centre.z), reach):
		var r: Dictionary = l.roads[k]
		var need := float(r.get("lane_offset", r.width / 4.0)) + LANE_CLEAR
		var a: Vector2 = r.from
		var b: Vector2 = r.to
		var n := maxi(1, ceili(a.distance_to(b)))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			var q := inv * Vector3(p.x, centre.y, p.y)
			var c := q.clamp(inner.position, inner.end)
			var w := t * Vector3(c.x, q.y, c.z)
			var away := Vector2(w.x, w.z) - p
			if away.length() >= need:
				continue
			# Inside the footprint the road's own side decides which way is out.
			var out := (Vector2(centre.x, centre.z) - Geometry2D.get_closest_point_to_segment(p, a, b)).normalized()
			out = (out - (b - a).normalized() * out.dot((b - a).normalized())).normalized()
			if out == Vector2.ZERO:
				out = (b - a).normalized().orthogonal()
			var push := out * (need - away.dot(out) + 0.3)
			if push.length() > worst.length():
				worst = push
	return worst


## The buildings no kit model fits (the island's plain boxes: unit cubes scaled to size), made in one mesh as
## blocks of their own: walls in their colour, framed windows every BLOCK_BAY a floor, a cap on the roof.
static func _blocks(xf: Array, colours: PackedColorArray, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := Color("1b2630")
	for i in xf.size():
		var t: Transform3D = xf[i]
		var size := t.basis.get_scale()
		var place := Transform3D(t.basis.orthonormalized(), t.origin)
		var wall: Color = colours[i]
		var trim := wall.lightened(0.35)
		_cube(st, place, Vector3.ZERO, size, wall)
		_cube(st, place, Vector3(0, size.y / 2.0 + 0.12, 0), Vector3(size.x + 0.3, 0.24, size.z + 0.3), trim)
		var floors := int(size.y / BLOCK_FLOOR)
		for f in floors:
			var y := -size.y / 2.0 + f * BLOCK_FLOOR + 1.6
			for side in 4:
				var along := size.x if side < 2 else size.z
				var normal := [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT][side] as Vector3
				var across := Vector3.RIGHT if side < 2 else Vector3.BACK
				var depth := size.z if side < 2 else size.x
				var n := int((along - 1.0) / BLOCK_BAY)
				for k in n:
					var a := -along / 2.0 + along * (k + 0.5) / n
					var at := across * a + normal * (depth / 2.0)
					var flat := (across * 1.1 + Vector3.UP * 1.3).abs() + normal.abs() * 0.08
					_cube(st, place, at + Vector3.UP * y, flat, ink)
					_cube(st, place, at + Vector3.UP * (y - 0.72) + normal * 0.06, (across * 1.4 + Vector3.UP * 0.12).abs() + normal.abs() * 0.2, trim)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "blocks"
	mi.mesh = st.commit()
	mi.material_override = material
	mi.visibility_range_end = 900.0
	return mi


## An axis-aligned box of `size` round `centre`, in the frame `place`, coloured `colour`, into `st`.
static func _cube(st: SurfaceTool, place: Transform3D, centre: Vector3, size: Vector3, colour: Color) -> void:
	var h := size / 2.0
	st.set_color(colour)
	for face in 6:
		var axis := face / 2
		var sign := 1.0 if face % 2 == 0 else -1.0
		var n := Vector3.ZERO
		n[axis] = sign
		var u := Vector3.ZERO
		u[(axis + 1) % 3] = 1.0
		var v := n.cross(u)
		var c := centre + n * h[axis]
		var corners: Array[Vector3] = []
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(place * (c + u * q.x * h[(axis + 1) % 3] + v * q.y * h[(axis + 2) % 3]))
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(corners[k])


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
	_clear_roads()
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


## A building's footprint stays this far past a road's lane centre (half a car and a margin).
const LANE_CLEAR := 1.3

## ExtraPlaces entries the island has a building for: id -> the island's spot kind, or a Places field to stand
## on the nearest clear pavement beside.
const PINNED := {mod_shop = "respray", precinct_back = "precinct"}


## The plain blocks' storey height and window spacing (m).
const BLOCK_FLOOR := 3.0
const BLOCK_BAY := 3.2

## Cars park this far in from a street's edge (the middle of a car), on streets at least PARK_HALF wide each way.
const PARK_IN := 1.05
const PARK_HALF := 4.0


## A parking slot at the kerb of the town street nearest `p`, the car facing the way traffic runs on that side
## (right-hand), or IDENTITY where there is none: a country road, too narrow a street, near a junction.
static func _kerb_slot(p: Vector2) -> Transform3D:
	var l := layout()
	var best := INF
	var road := -1
	for k in l.near(&"roads", p, 12.0):
		var r: Dictionary = l.roads[k]
		var d := Geometry2D.get_closest_point_to_segment(p, r.from, r.to).distance_to(p)
		if d < best:
			best = d
			road = k
	if road < 0:
		return Transform3D.IDENTITY
	var r: Dictionary = l.roads[road]
	if r.verge != &"pavement" or r.width / 2.0 < PARK_HALF:
		return Transform3D.IDENTITY
	var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
	if q.distance_to(r.from) < JUNCTION_CLEAR or q.distance_to(r.to) < JUNCTION_CLEAR:
		return Transform3D.IDENTITY
	var dir: Vector2 = (r.to - r.from).normalized()
	var n := dir.orthogonal()
	if (p - q).dot(n) < 0.0:
		n = -n
	var at: Vector2 = q + n * (r.width / 2.0 - PARK_IN)
	if _on_other_road(l, at, road):
		return Transform3D.IDENTITY
	# Right-hand traffic: the kerb on the right of travel direction f is LaneGraph.right_of(f).
	var f := Vector2(n.y, -n.x)
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), Vector3(at.x, l.height_at(at) + 0.6, at.y))


static func _on_other_road(l: EstateLayout, p: Vector2, own: int) -> bool:
	for k in l.near(&"roads", p, 1.0):
		if k == own:
			continue
		var r: Dictionary = l.roads[k]
		if Geometry2D.get_closest_point_to_segment(p, r.from, r.to).distance_to(p) < r.width / 2.0 + 1.0:
			return true
	return false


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
