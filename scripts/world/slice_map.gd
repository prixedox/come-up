class_name SliceMap
extends RefCounted
## The test map: the City cut out of the v5 island (tools/island5, `-- export`), loaded from FILE in place of
## District's grid (District.slice). The cut's roads and streets become the layout's roads, so traffic, people
## and police run on them as on any map; its kit buildings, trees and street furniture stand over the engine's
## ground as instanced meshes with box collision; the Hustler's places sit on the pavements nearest the
## concept's spots.

const FILE := "res://assets/maps/city_slice.dat"
const KIT := "res://assets/kit/"
## Realistic textured models (asset-kit/real) that stand in for kit buildings of the same name and footprint.
const REAL := "res://assets/real/"
const EXTRAS_FILE := "res://assets/maps/city_slice_extras.scn"
const MAP_SIZE := Vector2(5120, 5120)
## The cut's districts as the game's four (Districts.LIST).
const GAME_DISTRICT := {
	"Downtown": "downtown", "Crown Hills": "downtown", "Old Town": "old_town", "Motel Row": "old_town",
	"Northside": "old_town", "Riverbend": "old_town", "The Docks": "docks", "Canal Yards": "docks",
	"MARSHPORT": "docks", "Eastside": "suburbs", "Southgate": "suburbs", "The Projects": "suburbs",
}
## How far paving reaches from a building, a street's edge and a place's mark (m), in the paved districts.
const PAVED_ROUND_BUILDING := 14.0
const PAVED_ROUND_STREET := 8.0
const PAVED_ROUND_PLACE := 34.0
static var _paving: Image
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


## Digs `plot` level with its mark `at`, easing back to the hillside over PLOT_BANK. The mark is only known once
## the roads are graded, too late for a TerrainShape pad, so this patches the baked heights. Ground on the
## street's side of the mark (`back` points away from it) keeps its height.
const PLOT_BANK := 8.0
static func _level_plot(plot: Rect2, at: Vector3, back: Vector2) -> void:
	var t := layout().terrain
	# Every height post of a grid square the plot touches.
	var flat := plot.grow(TerrainShape.GRID)
	var reach := flat.grow(PLOT_BANK)
	var lo := WorldCells.cell_of(reach.position)
	var hi := WorldCells.cell_of(reach.end)
	var n := int(WorldCells.SIZE / TerrainShape.GRID)
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var cell := Vector2i(cx, cy)
			var heights := t.tile(cell).duplicate()
			for iz in n + 1:
				for ix in n + 1:
					var q := Vector2(cell) * WorldCells.SIZE + Vector2(ix, iz) * TerrainShape.GRID
					var off := q.distance_to(q.clamp(flat.position, flat.end))
					if off < PLOT_BANK and (q - Vector2(at.x, at.z)).dot(back) > 0.0:
						var i := iz * (n + 1) + ix
						heights[i] = lerpf(at.y, heights[i], smoothstep(0.0, PLOT_BANK, off))
			t.restore_tiles({cell: heights})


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
	_level_plot(p.garage_floor, p.garage, Vector2(back.x, back.z))
	layout().areas.append({rect = p.garage_floor, surface = &"concrete"})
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


## The paved districts as an image over the zone grid (RealGround's mask): R downtown, B docks, each only round its
## buildings, streets and places: the empty ground between is left to grass, not paved to the horizon. The old
## town (G) stays grass: its open ground is yards and slopes, and cobbles there read as mud.
static func paving_image() -> Image:
	if _paving != null:
		return _paving
	places()
	var d := data()
	var cols: int = d.zone_cols
	var rows := (d.zones as PackedByteArray).size() / cols
	var near := PackedByteArray()
	near.resize(cols * rows)
	var origin: Vector2 = d.rect.position
	var cell: float = d.zone_cell
	# A cell counts when its middle lies in `r`.
	var fill := func(r: Rect2) -> void:
		var lo := ((r.position - origin) / cell - Vector2(0.5, 0.5)).ceil()
		var hi := ((r.end - origin) / cell - Vector2(0.5, 0.5)).floor()
		for j in range(maxi(int(lo.y), 0), mini(int(hi.y), rows - 1) + 1):
			for i in range(maxi(int(lo.x), 0), mini(int(hi.x), cols - 1) + 1):
				near[j * cols + i] = 1
	for feet: Array in _foot.values():
		for r: Rect2 in feet:
			fill.call(r.grow(PAVED_ROUND_BUILDING))
	for r: Dictionary in layout().roads:
		var steps := maxi(ceili(r.from.distance_to(r.to) / cell), 1)
		for k in steps + 1:
			fill.call(Rect2(r.from.lerp(r.to, float(k) / steps), Vector2.ZERO).grow(r.width / 2.0 + PAVED_ROUND_STREET))
	var p := places()
	for at: Vector3 in [p.bank, p.city_hall, p.warehouse, p.export, p.motel]:
		fill.call(Rect2(at.x, at.z, 0, 0).grow(PAVED_ROUND_PLACE))
	_paving = Image.create(cols, rows, false, Image.FORMAT_RGB8)
	for j in rows:
		for i in cols:
			var id: String = GAME_DISTRICT.get(d.zone_names[d.zones[j * cols + i]], "") if near[j * cols + i] else ""
			_paving.set_pixel(i, j, Color(1.0 if id == "downtown" else 0.0, 0.0, 1.0 if id == "docks" else 0.0))
	return _paving


## Whether the ground at `p` is paved downtown or in the docks (paving_image): no grass grows there.
static func paved_at(p: Vector2) -> bool:
	var img := paving_image()
	var d := data()
	var q := Vector2i(((p - (d.rect as Rect2).position) / float(d.zone_cell)).floor())
	if not Rect2i(Vector2i.ZERO, img.get_size()).has_point(q):
		return false
	var c := img.get_pixelv(q)
	return c.r > 0.5 or c.b > 0.5


## The world rect the zone grid covers.
static func zone_world_rect() -> Rect2:
	var d := data()
	var cols: int = d.zone_cols
	var rows := (d.zones as PackedByteArray).size() / cols
	var r: Rect2 = d.rect
	return Rect2(r.position, Vector2(cols, rows) * float(d.zone_cell))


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
		# A hair under the game's own roads: the island's bridge decks lie on the same surface and fought it.
		extras.position.y -= 0.06
		world.add_child(extras)
		# Its flat paint gets a weathered concrete grain, each surface keeping its colour.
		var grey := RealGround._texture("res://assets/real/tex/Concrete047A_1K-JPG_Color.jpg").get_image()
		grey.adjust_bcs(1.15, 0.0, 1.0)
		grey.generate_mipmaps()
		var grain := ImageTexture.create_from_image(grey)
		for si in extras.mesh.get_surface_count():
			var m := extras.mesh.surface_get_material(si) as StandardMaterial3D
			if m == null or m.emission_enabled:
				continue
			m = m.duplicate()
			var c := m.albedo_color
			m.uv1_scale = Vector3.ONE * 0.25
			if c.g > c.r * 1.2 and c.g > c.b * 1.2:
				# Green paint (the pitch) is mown turf: bands a little lighter and darker, 5 m wide.
				var bands := Image.create(2, 1, false, Image.FORMAT_RGB8)
				bands.set_pixel(0, 0, Color(1.0, 1.0, 1.0))
				bands.set_pixel(1, 0, Color(0.8, 0.86, 0.78))
				m.albedo_texture = ImageTexture.create_from_image(bands)
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				m.albedo_color = c * 1.15
				m.uv1_scale = Vector3.ONE * 0.1
			else:
				m.albedo_texture = grain
				m.albedo_color = c * 1.4
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			extras.set_surface_override_material(si, m)
	HustleDressing.add(world, places())
	world.add_child(_spot_buildings())
	# A plain workshop at the garage, at its ground's height.
	var garage := Node3D.new()
	garage.name = "Garage"
	garage.position.y = places().garage.y
	world.add_child(garage)
	HustleDressing.garage_shell(garage, places())
	# Its walls in brick rather than the greybox's flat paint.
	var brick := _world_material("res://assets/real/ground/brick_color.jpg", "res://assets/real/ground/brick_normal.jpg", 0.45, Color("c9b8a6"))
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color("2e2f31")
	roof.roughness = 0.95
	for mi: MeshInstance3D in garage.find_children("*", "MeshInstance3D", true, false):
		var size: Vector3 = (mi.mesh as BoxMesh).size if mi.mesh is BoxMesh else Vector3.ZERO
		if size.y < 0.5:
			mi.material_override = roof
			continue
		mi.material_override = brick
		# A stone coping on the wall's top and a plinth course at its foot.
		for band: Array in [[size.y / 2.0 - 0.15, 0.3, 0.12], [-size.y / 2.0 + 0.25, 0.5, 0.06]]:
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(size.x + band[2] * 2.0, band[1], size.z + band[2] * 2.0)
			b.mesh = bm
			b.position = Vector3(0, band[0], 0)
			b.material_override = _stone_material()
			mi.add_child(b)
	_fit_out_garage(garage, places())
	return world


## What makes the garage a workshop: a fascia over the door, strip lights, a workbench under a tool board, shelves
## of boxes and stacks of tyres, all along the side walls so cars and the printer keep the floor. Looks only.
static func _fit_out_garage(garage: Node3D, p: Places) -> void:
	var middle := p.garage_floor.get_center()
	var out := Vector2(p.garage.x, p.garage.z) - middle
	# The walls lie along the axes: the door is on the side facing the mark, -Z of `root`.
	out = Vector2(signf(out.x), 0) if absf(out.x) > absf(out.y) else Vector2(0, signf(out.y))
	var root := Node3D.new()
	root.name = "FitOut"
	root.position = Vector3(middle.x, 0, middle.y)
	root.rotation.y = atan2(-out.x, -out.y)
	garage.add_child(root)
	var half := p.garage_floor.size.x / 2.0
	var mats := {}
	var piece := func(at: Vector3, size: Vector3, colour: String, glow := 0.0) -> void:
		if not mats.has(colour):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(colour)
			m.roughness = 0.8
			if glow > 0.0:
				m.emission_enabled = true
				m.emission = Color(colour)
				m.emission_energy_multiplier = glow
			mats[colour] = m
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mats[colour]
		mi.position = at
		root.add_child(mi)
	var top := HustleDressing.GARAGE_HEIGHT
	# Fascia, its trim, and a rolled-up shutter behind it.
	piece.call(Vector3(0, top - 0.35, -half - 0.05), Vector3(half * 2.0 + 0.5, 0.9, 0.14), "2f4a3c")
	piece.call(Vector3(0, top - 0.82, -half - 0.05), Vector3(half * 2.0 + 0.5, 0.06, 0.2), "b9b4a6")
	piece.call(Vector3(0, top - 0.55, -half + 0.3), Vector3(half * 2.0 - 0.5, 0.5, 0.45), "6d7174")
	var sign := Label3D.new()
	sign.text = "GARAGE  ·  REPAIRS"
	sign.font_size = 96
	sign.pixel_size = 0.006
	sign.modulate = Color("e9e2cc")
	sign.outline_size = 0
	sign.shaded = true
	sign.position = Vector3(0, top - 0.35, -half - 0.13)
	sign.rotation.y = PI
	root.add_child(sign)
	for z: float in [-2.6, 1.6]:
		piece.call(Vector3(0, top - 0.1, z), Vector3(3.2, 0.1, 0.4), "8d9092")
		piece.call(Vector3(0, top - 0.17, z), Vector3(3.0, 0.05, 0.28), "fff2d6", 2.5)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, top - 0.7, 0)
	lamp.light_color = Color("ffe9c4")
	lamp.light_energy = 1.6
	lamp.omni_range = 9.0
	root.add_child(lamp)
	# Workbench along one wall, its tool board above.
	var x := half - 0.65
	piece.call(Vector3(x, 0.92, 0.5), Vector3(0.8, 0.08, 4.4), "7a5a3a")
	for z: float in [-1.6, 0.5, 2.6]:
		piece.call(Vector3(x, 0.44, z), Vector3(0.7, 0.88, 0.1), "3f4346")
	piece.call(Vector3(x - 0.05, 1.08, 1.5), Vector3(0.45, 0.24, 0.7), "a5281f")
	piece.call(Vector3(x, 1.06, -0.9), Vector3(0.22, 0.2, 0.3), "2f5f8a")
	piece.call(Vector3(half - 0.24, 1.95, 0.5), Vector3(0.05, 1.1, 3.8), "8b6b45")
	for i in 9:
		piece.call(Vector3(half - 0.29, 2.0 - 0.07 * (i % 3), -1.0 + i * 0.38), Vector3(0.04, 0.35 + 0.12 * (i % 3), 0.07), "2b2d2f")
	# Shelves on the other wall.
	x = -half + 0.5
	for y: float in [0.35, 1.05, 1.75]:
		piece.call(Vector3(x, y, 1.2), Vector3(0.55, 0.05, 3.2), "6d7174")
		for i in 5:
			if (i + int(y * 3.0)) % 4 != 0:
				piece.call(Vector3(x, y + 0.2, -0.1 + i * 0.65), Vector3(0.4, 0.34, 0.46), ["9c7a4c", "2f5f8a", "a5281f"][(i + int(y * 5.0)) % 3])
	for z: float in [-0.4, 2.8]:
		piece.call(Vector3(x, 1.1, z), Vector3(0.55, 2.2, 0.05), "3f4346")
	var tyre := TorusMesh.new()
	tyre.inner_radius = 0.17
	tyre.outer_radius = 0.33
	tyre.rings = 20
	tyre.ring_segments = 10
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("1b1b1c")
	rubber.roughness = 0.95
	for stack: Array in [[-half + 0.65, -3.6, 4], [-half + 0.7, -2.6, 2], [half - 0.65, -3.7, 3]]:
		for k: int in stack[2]:
			var mi := MeshInstance3D.new()
			mi.mesh = tyre
			mi.material_override = rubber
			mi.position = Vector3(stack[0] + 0.03 * (k % 2), 0.09 + 0.17 * k, stack[1])
			root.add_child(mi)


## The real building behind each place's mark, where the ground behind it is free: place id and model.
## Each place tries its models in order, biggest first, till one fits.
const SPOT_MODELS := [["chop", ["warehouse_a", "warehouse_b", "town_shop_b"]], ["motel", ["motel", "apartment_a"]],
	["dealer", ["sales_office"]], ["warehouse", ["warehouse_b", "warehouse_a"]],
	["front", ["town_shop_b", "town_shop_a"]], ["export", ["warehouse_a", "warehouse_b"]], ["fence", ["town_shop_a", "cottage_a"]],
	["shark", ["town_shop_a", "cottage_a"]], ["fixer", ["villa_b", "cottage_b"]], ["bank", ["bank"]], ["city_hall", ["city_hall"]],
	["hospital", ["apartment_a"]]]


static func _spot_buildings() -> Node3D:
	var root := Node3D.new()
	root.name = "SpotBuildings"
	var p := places()
	var l := layout()
	for pair: Array in SPOT_MODELS:
		var at: Vector3 = p.get(pair[0])
		if at == Vector3.ZERO:
			continue
		var mesh: Mesh = null
		var box: AABB
		var xf: Transform3D
		var back := _away_from_street(at)
		var tries: Array = []
		for model: String in pair[1]:
			for shift: float in [0.0, 2.0, -2.0, 4.0, -4.0, 6.0, -6.0, 8.0, -8.0, 12.0, -12.0, 16.0, -16.0]:
				tries.append([model, shift])
		for t: Array in tries:
			var model: String = t[0]
			mesh = _kit_mesh(REAL + model + ".gltf")
			if mesh == null:
				continue
			box = mesh.get_aabb()
			# Front (-Z) to the street, the front wall 3 m behind the mark, slid along the street by the try's shift.
			xf = Transform3D(Basis.looking_at(-back, Vector3.UP), at + back * (3.0 - box.position.z) + back.cross(Vector3.UP) * t[1])
			# Free means no building or road on a 5 x 5 grid over the footprint and 1 m round it.
			var free := true
			var grown := box.grow(1.0)
			for i in 25:
				var c := Vector3(lerpf(grown.position.x, grown.end.x, (i % 5) / 4.0), 0, lerpf(grown.position.z, grown.end.z, (i / 5) / 4.0))
				var q := xf * c
				if _in_building(q) or _on_road(l, Vector2(q.x, q.z)):
					free = false
					break
			if free:
				break
			mesh = null
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = pair[0]
		mi.mesh = mesh
		mi.transform = xf
		root.add_child(mi)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = box.size
		shape.position = box.get_center()
		body.add_child(shape)
		mi.add_child(body)
	return root


## Kit buildings as [inverse transform, local bounds] in 32 m cells: exact turned footprints for _in_building.
static var _exact := {}


## Whether `p` lies inside a kit building's own turned footprint (not its axis-aligned bounds, as _under_building).
static func _in_building(p: Vector3) -> bool:
	if _exact.is_empty():
		for g: Dictionary in _groups():
			if g.group != "buildings":
				continue
			var box := _aabb_of(g.file)
			for xf: Transform3D in g.xf:
				var w := xf * box
				for cx in range(floori(w.position.x / 32.0), floori(w.end.x / 32.0) + 1):
					for cz in range(floori(w.position.z / 32.0), floori(w.end.z / 32.0) + 1):
						_exact.get_or_add(Vector2i(cx, cz), []).append([xf.affine_inverse(), box])
	for e: Array in _exact.get(Vector2i(floori(p.x / 32.0), floori(p.z / 32.0)), []):
		var local: Vector3 = e[0] * p
		var box: AABB = e[1]
		if local.x > box.position.x and local.x < box.end.x and local.z > box.position.z and local.z < box.end.z:
			return true
	return false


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
	var plinths := SurfaceTool.new()
	plinths.begin(Mesh.PRIMITIVE_TRIANGLES)
	var raised := false
	for g: Dictionary in _groups():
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
		var mesh: Mesh = unit if file in ["box", "plinth"] else _kit_mesh(file)
		if mesh == null:
			continue
		if file == "box" and g.group == "buildings":
			holder.add_child(_blocks(xf, colours, box_mat))
		elif file == "plinth":
			holder.add_child(_stones(xf, colours, _stone_material()))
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
			mmi.visibility_range_end = 900.0 if g.group == "buildings" else (600.0 if g.group == "trees" else 260.0)
			holder.add_child(mmi)
			if file.get_file().get_basename() == "street_lamp":
				holder.add_child(_lamp_pools(xf))
			elif file.get_file().begins_with("tower_"):
				# The lit lobby spills onto the pavement: a pool 2 m out from each tower's door (its -Z face).
				var door := Vector3(0, 0, mesh.get_aabb().position.z - 2.0)
				holder.add_child(_lamp_pools(xf.map(func(t: Transform3D) -> Transform3D:
					var at := t * door
					at.y = layout().height_at(Vector2(at.x, at.z))
					return Transform3D(Basis.IDENTITY, at + Vector3(0, 0, LAMP_REACH)))))
		# Only the buildings are solid: lamps, benches and bins stand on the pavements people walk.
		if g.group != "buildings":
			continue
		var aabb := mesh.get_aabb()
		for i in xf.size():
			var t: Transform3D = xf[i]
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = aabb.size.max(Vector3.ONE * 0.2)
			shape.shape = box
			shape.transform = t * Transform3D(Basis.IDENTITY, aabb.get_center())
			body.add_child(shape)
			var stone := FileAccess.file_exists(REAL + file.get_file().get_basename() + ".gltf")
			raised = _plinth(plinths, body, t, aabb, Color("a29e94") if stone else colours[i]) or raised
	if not raised:
		return holder
	plinths.generate_normals()
	var under := MeshInstance3D.new()
	under.name = "plinths"
	under.mesh = plinths.commit()
	under.material_override = _stone_material()
	under.visibility_range_end = 900.0
	holder.add_child(under)
	return holder


## Real buildings that may stand in for the cut's plain blocks, by best fit to each block's footprint.
const BOX_STANDINS := ["oldtown_a", "oldtown_b", "town_shop_a", "town_shop_b", "apartment_a", "apartment_b", "cottage_b"]


## The cut's kit groups, with every plain block 4 m or taller swapped for the real building that fits it best
## (turned a quarter if that fits better, then scaled to the block). Lower blocks (plinths) stay boxes.
static func _groups() -> Array:
	if not FileAccess.file_exists(REAL + "oldtown_a.gltf"):
		return data().kit
	if OS.has_environment("NO_STANDINS"):
		return _split_variants(data().kit)
	var out := []
	var extra := {}
	for g: Dictionary in data().kit:
		if g.file != "box" or g.group != "buildings":
			out.append(g)
			continue
		var low := {group = g.group, file = "plinth", xf = [], colours = PackedColorArray()}
		for i in g.xf.size():
			var t: Transform3D = g.xf[i]
			var size := t.basis.get_scale()
			if size.y < 4.0:
				low.xf.append(t)
				low.colours.append(Color("a29e94"))
				continue
			var best := ""
			var turn := false
			var miss := INF
			for name: String in BOX_STANDINS:
				var a := _aabb_of("buildings/%s.glb" % name)
				for q in [false, true]:
					var ax := a.size.z if q else a.size.x
					var az := a.size.x if q else a.size.z
					var m := absf(log(size.x / ax)) + absf(log(size.z / az)) + 0.5 * absf(log(size.y / a.size.y))
					if m < miss:
						miss = m
						best = name
						turn = q
			var a := _aabb_of("buildings/%s.glb" % best)
			var rot := t.basis.orthonormalized()
			var base := t.origin - rot.y * size.y / 2.0
			var fit := Basis(Vector3.UP, PI / 2.0) if turn else Basis.IDENTITY
			var ax := a.size.z if turn else a.size.x
			var az := a.size.x if turn else a.size.z
			var b := rot * Basis.from_scale(Vector3(size.x / ax, clampf(size.y / a.size.y, 0.8, 1.25), size.z / az)) * fit
			var origin := base - b * Vector3(a.get_center().x, a.position.y, a.get_center().z)
			var key := "buildings/%s.glb" % best
			if not extra.has(key):
				extra[key] = {group = "buildings", file = key, xf = [], colours = PackedColorArray()}
			extra[key].xf.append(Transform3D(b, origin))
			extra[key].colours.append(Color.WHITE)
		out.append(low)
	out.append_array(extra.values())
	out.append_array(_yard_trees())
	return _split_variants(_sink(out))


## A building on a slope stands on a plinth as tall as the drop under it; it is let down into the hill by up to
## SINK of that drop, so the plinth is shorter and the uphill side sits in the ground as hillside houses do.
const SINK := 0.5


static func _sink(groups: Array) -> Array:
	var l := layout()
	for g: Dictionary in groups:
		if g.group != "buildings":
			continue
		var box := _aabb_of(g.file)
		for i in g.xf.size():
			var t: Transform3D = g.xf[i]
			var floor_y := (t * Vector3(box.get_center().x, box.position.y, box.get_center().z)).y
			var lo := INF
			var hi := -INF
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var w := t * Vector3(lerpf(box.position.x, box.end.x, c.x), box.position.y, lerpf(box.position.z, box.end.z, c.y))
				var h := l.height_at(Vector2(w.x, w.z))
				lo = minf(lo, h)
				hi = maxf(hi, h)
			var drop := floor_y - lo
			if drop < PLINTH_FROM:
				continue
			# Never below the uphill corner by more than a storey's sill.
			var down := minf(drop * SINK, maxf(0.0, floor_y - hi + 1.2))
			t.origin.y -= down
			g.xf[i] = t
	return groups


## Trees per 64 m² cell of open ground by district: gardens in the suburbs, a few in the old town's yards.
const TREE_DENSITY := {"suburbs": 0.2, "old_town": 0.07, "downtown": 0.04, "docks": 0.02, "": 0.12}
const TREE_CELL := 8.0
## The island's landmark grounds no tree grows in (concept3d.gd's KEEP_OUT, in its pixels, and metres).
const TREE_KEEP_OUT := [[Vector2(2400, 2640), 70.0]]
## Each district's trees and how often each is picked.
const TREE_MIX := {"suburbs": ["oak_a", "oak_a", "oak_b", "birch", "bush_a", "bush_b", "bush_a"],
	"old_town": ["oak_b", "birch", "bush_a", "bush_b"], "downtown": ["birch", "bush_b"], "docks": ["bush_a", "oak_b"],
	"": ["oak_a", "oak_b", "birch", "birch", "bush_a"]}


## The island leaves the City bare of trees (its woods are painted outside it): garden and yard trees over
## the slice's open ground, 3.5 m clear of every street's edge and 2.5 m of every building.
static func _yard_trees() -> Array:
	places()
	var l := layout()
	var r := rect()
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var per := {}
	for iz in int(r.size.y / TREE_CELL):
		for ix in int(r.size.x / TREE_CELL):
			var roll := rng.randf()
			var p := r.position + Vector2(ix + rng.randf(), iz + rng.randf()) * TREE_CELL
			var pick := rng.randi()
			var size := rng.randf_range(0.8, 1.25)
			var yaw := rng.randf() * TAU
			var tint := rng.randf()
			var g := l.height_at(p)
			var at := Vector3(p.x, g, p.y)
			var zone := zone_at(at)
			var district: String = district_at(at) if zone != "" else ""
			# Unpaved ground in a paved district is open land: a park's trees, not a plaza's.
			if district in ["downtown", "docks"] and not paved_at(p):
				district = "suburbs"
			if roll > TREE_DENSITY[district] or g < 0.5:
				continue
			if TREE_KEEP_OUT.any(func(c: Array) -> bool: return p.distance_to(c[0] * (5120.0 / 3072.0)) < c[1]):
				continue
			var clear := true
			for k in l.near(&"roads", p, 12.0):
				var road: Dictionary = l.roads[k]
				if Geometry2D.get_closest_point_to_segment(p, road.from, road.to).distance_to(p) < road.width / 2.0 + 3.5:
					clear = false
					break
			for o: Vector2 in [Vector2.ZERO, Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
				if not clear or _under_building(p + o):
					clear = false
					break
			if not clear:
				continue
			var kinds: Array = TREE_MIX[district]
			var file := "nature/%s.glb" % kinds[pick % kinds.size()]
			if not per.has(file):
				per[file] = {group = "trees", file = file, xf = [], colours = PackedColorArray()}
			per[file].xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at - Vector3.UP * 0.1))
			per[file].colours.append(Color(0.82, 0.85, 0.7).lerp(Color(1.05, 1.0, 0.92), tint))
	return per.values()


## Groups whose real model has variants (<name>_v2.gltf, _v3, ...) split across them by each instance's position,
## so a street of the same building is not one model repeated.
static func _split_variants(groups: Array) -> Array:
	var out := []
	for g: Dictionary in groups:
		var file: String = g.file
		var name := file.get_file().get_basename()
		var names := [name]
		var k := 2
		while FileAccess.file_exists(REAL + "%s_v%d.gltf" % [name, k]):
			names.append("%s_v%d" % [name, k])
			k += 1
		if names.size() == 1:
			out.append(g)
			continue
		var parts := []
		for n: String in names:
			parts.append({group = g.group, file = file.get_base_dir().path_join(n + ".glb"), xf = [], colours = PackedColorArray()})
		for i in g.xf.size():
			var t: Transform3D = g.xf[i]
			var h := absi(hash(Vector2i(roundi(t.origin.x), roundi(t.origin.z)))) % names.size()
			parts[h].xf.append(t)
			parts[h].colours.append(g.colours[i])
		out.append_array(parts.filter(func(p: Dictionary) -> bool: return not p.xf.is_empty()))
	return out


## The island stands a building on a slope at its uphill corner: a plinth from the ground's lowest point under
## it up to its floor, so its downhill side does not hang in the air (solid too).
static func _plinth(st: SurfaceTool, body: StaticBody3D, t: Transform3D, box: AABB, colour: Color) -> bool:
	var scale := t.basis.get_scale()
	var place := Transform3D(t.basis.orthonormalized(), t.origin)
	var l := layout()
	# The footprint shrunk as _off_road shrinks it (eaves, porches, awnings): the ground cleared of roads.
	var foot := Vector3(box.size.x * scale.x - 2.0 * minf(1.0, box.size.x * scale.x * 0.25), 0.0,
		box.size.z * scale.z - 2.0 * minf(1.0, box.size.z * scale.z * 0.25))
	var centre := Vector3(box.get_center().x * scale.x, 0.0, box.get_center().z * scale.z)
	var floor_y := (t * Vector3(box.get_center().x, box.position.y, box.get_center().z)).y
	var lo := INF
	for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2.ZERO]:
		var w := place * (centre + Vector3(foot.x * c.x, 0.0, foot.z * c.y))
		lo = minf(lo, l.height_at(Vector2(w.x, w.z)))
	if floor_y - lo < PLINTH_FROM:
		return false
	var bottom := lo - 0.4 - t.origin.y
	var top := floor_y + 0.02 - t.origin.y
	var size := Vector3(foot.x, top - bottom, foot.z)
	var mid := centre + Vector3(0.0, (top + bottom) / 2.0, 0.0)
	_cube(st, place, mid, size, colour.darkened(0.3))
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	shape.transform = place * Transform3D(Basis.IDENTITY, mid)
	body.add_child(shape)
	return true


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
			# Squeezed between streets, it is tried smaller (its footprint, not its height).
			for size: float in [1.0, 0.8, 0.65]:
				var t: Transform3D = g.xf[i]
				t.basis = t.basis * Basis.from_scale(Vector3(size, 1.0, size))
				for _try in 8:
					var push := _off_road(t, box)
					if push == Vector2.ZERO:
						break
					t.origin += Vector3(push.x, 0.0, push.y)
				if _off_road(t, box) == Vector2.ZERO:
					xf.append(t)
					colours.append(g.colours[i])
					break
		g.xf = xf
		g.colours = colours


## How far to move a building at `t` (model box `box`) to clear the road and pavement it stands over most, or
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
		var need := float(r.width) / 2.0 + GroundBuilder.verge_width(r) + LANE_CLEAR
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


## Where a street lamp's light falls: a warm glow on the ground under its head after dark, added over
## whatever is there (a light per lamp would cost more than the Compatibility renderer allows).
const POOL_RADIUS := 8.0
## The head hangs this far out along the lamp's -Z.
const LAMP_REACH := 1.65


static func _lamp_pools(xf: Array) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * POOL_RADIUS * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color.BLACK)
	g.add_point(0.3, Color(0.5, 0.5, 0.5))
	g.add_point(0.7, Color(0.12, 0.12, 0.12))
	glow.gradient = g
	# Black and matte, so only its glow adds: NightLights turns that up after dark.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.emission = Color(1.0, 0.75, 0.45)
	mat.emission_texture = glow
	# Colour times gradient: the default adds the two, which tints the whole square.
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	# After the road paint, which is blended too and would otherwise cover the light.
	mat.render_priority = 1
	NightLights.register(mat, 1.0)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = xf.size()
	for i in xf.size():
		var t: Transform3D = xf[i]
		var head := t * Vector3(0, 0, -LAMP_REACH)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(head.x, t.origin.y + 0.3, head.z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "lamp_pools"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 260.0
	return mmi


static var _stone: StandardMaterial3D


## Dressed stone blocks (CC0, ambientCG Bricks066) in world space for the plinths: they have no UVs of their own.
static func _stone_material() -> StandardMaterial3D:
	if _stone == null:
		_stone = _world_material("res://assets/real/ground/stone_color.jpg", "res://assets/real/ground/stone_normal.jpg", 0.4, Color("d8cdb8"))
	return _stone


## A photographed surface laid in world space (triplanar, `per_metre` repeats a metre), for meshes without UVs.
static func _world_material(colour: String, normal: String, per_metre: float, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = RealGround._texture(colour)
	m.normal_enabled = true
	m.normal_texture = RealGround._texture(normal)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * per_metre
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	Wetness.register(m)
	return m


## The island's slope plinths under the real kit: plain stone boxes, no windows.
static func _stones(xf: Array, colours: PackedColorArray, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in xf.size():
		var t: Transform3D = xf[i]
		_cube(st, Transform3D(t.basis.orthonormalized(), t.origin), Vector3.ZERO, t.basis.get_scale(), colours[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "plinth_stones"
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
	var path := KIT + file
	var real := REAL + file.get_file().get_basename() + ".gltf"
	if FileAccess.file_exists(real):
		path = real
	if doc.append_from_file(path, state) != OK:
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
			# The real kit's lit rooms and lamp heads glow after dark only.
			if m is StandardMaterial3D and (name.begins_with("window_lit") or name.begins_with("lamp")):
				NightLights.register(m, 3.0 if name.begins_with("lamp") else 0.8)
			elif m is StandardMaterial3D and not name.begins_with("glass") and not name.begins_with("leaf"):
				# Walls, roofs and stone darken and gloss in the rain like the paving.
				Wetness.register(m)
			# glb textures loaded at run time come without mipmaps: they would shimmer at a distance
			for slot in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_ROUGHNESS]:
				var tex := m.get_texture(slot) as ImageTexture
				if tex != null and not tex.get_image().has_mipmaps():
					var img := tex.get_image()
					img.generate_mipmaps()
					tex.set_image(img)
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
	if file == "box" or file == "plinth":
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


## A building's footprint stays this far past the back of a road's pavement (or its edge, with none).
const LANE_CLEAR := 0.3

## ExtraPlaces entries the island has a building for: id -> the island's spot kind, or a Places field to stand
## on the nearest clear pavement beside.
const PINNED := {mod_shop = "respray", precinct_back = "precinct"}


## A building's floor this far (m) over the lowest ground under it stands on a plinth.
const PLINTH_FROM := 0.1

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
