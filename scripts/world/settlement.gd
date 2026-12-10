class_name Settlement
extends RefCounted
## A town grown organically from a spec, the concept's way (~/come-up-map/concept3.gd `_grow`): lumpy blobs
## merged into a footprint, streets grown breadth-first from seeds that wander, branch and stop where they come
## near another street (joining it there), then houses square to every street on both sides. It writes plain
## EstateLayout data in one batch at the end: road legs (WorldMap.road, each tagged `town`), outlines and paved
## areas, and returns the spots jobs can use. Everything it tests runs against its own hash, never against the
## layout's grids, so a town of hundreds of houses costs no O(n²) rebuilds (docs/plans/20-island-v5/towns.md § 3.5).
##
## Streets keep LaneGraph's junction rules (towns.md § 3.3) so traffic runs through them: a street starts and
## ends exactly on another's centre line, meets it at JOIN_DEGREES or more, no junction lies within
## JUNCTION_SPACING of another, none has more than MAX_LEGS legs, curves are legs turning BEND_DEGREES at most,
## streets never cross, and only streets joined (through others) to a road already in the layout are kept.
##
## Spec: {name: String, seed: int, style: StringName (a STYLES key), blobs: [[centre: Vector2, rx, rz, rot], ...]
## (metres), seeds: [[start: Vector2, heading], ...] (a start within SEED_REACH of a road begins on it; the
## heading is radians, 0 east, PI/2 south), and optionally core: Vector2 (bigger, taller houses and shops round it;
## the first seed's start if absent), reserved: [{points: PackedVector2Array, surface: StringName (optional,
## paves it)}] (squares, parks, harbours: streets stop at them and houses keep off), avoid: [PackedVector2Array]
## (cut out of the footprint: neighbouring towns, whose streets its own may end on), coast: PackedVector2Array (the
## footprint keeps inside it), streets: int (caps the style's count), tune: Dictionary (style keys overriding the
## style's for this settlement)}. Pass the terrain for its waters, and an IslandTerrain also for slopes and the coast.

## The style presets in metres. seg: a street step; turn, side_turn: the most a main or side street turns each
## step (radians); steps: a main street's most steps (side streets take a quarter to three quarters); branch: the
## chance a step sprouts a side street, at a right angle give or take skew; depth: how many generations of side
## streets; streets: the most streets; gap: how close a street may come to another before it joins it (about the
## spacing of parallel streets); width, side_width: main and side carriageways; verge: &"pavement" or &"grass";
## front, deep: a house's frontage and depth; spacing: the gap between houses along a street; back: how far a
## house stands behind the pavement (or the road's edge on grass); floors; fill: the chance a lot gets a house;
## corner: how far a house's front keeps from a junction; roofs: picked from per house; core_r: the core's radius
## round `core`, where houses grow by core_scale and core_floors, arcade the chance one gets shops under arches;
## church: one church on the lot nearest the core; colours, roof_colours: picked from per house.
const STYLES := {
	# Old harbour town (Gullhaven, the City's Old Town): crooked lanes packed with terraced houses, clay roofs,
	# cream and ochre render.
	&"harbour": {seg = 18.0, turn = 0.30, side_turn = 0.40, steps = 40, branch = 0.5, skew = 0.6, depth = 4, streets = 160,
		gap = 34.0, width = 8.0, side_width = 7.0, verge = &"pavement", front = Vector2(9, 16), deep = Vector2(8, 13),
		spacing = Vector2(0, 1), back = Vector2(0.5, 1.0), floors = Vector2i(2, 4), fill = 0.95, corner = 6.0,
		roofs = [&"gabled"], core_r = 110.0, core_scale = 1.15, core_floors = 1, arcade = 0.4, church = true,
		colours = [Color("efe3cc"), Color("e8dcc4"), Color("d9a066"), Color("d98b5f"), Color("c96f4a"), Color("e8d2a8")],
		roof_colours = [Color("b5553a"), Color("c4683f"), Color("a0482e"), Color("8e4a36")]},
	# Desert sprawl (Mirage): wide, near-straight main roads (the Strip), looping side streets of low houses with
	# front yards, mostly flat roofs, sand and tan.
	&"desert": {seg = 22.0, turn = 0.07, side_turn = 0.45, steps = 40, branch = 0.35, skew = 0.5, depth = 3, streets = 140,
		gap = 40.0, width = 12.0, side_width = 7.0, verge = &"pavement", front = Vector2(12, 16), deep = Vector2(10, 14),
		spacing = Vector2(3, 10), back = Vector2(2, 5), floors = Vector2i(1, 2), fill = 0.8, corner = 12.0,
		roofs = [&"flat", &"flat", &"hipped"], core_r = 150.0, core_scale = 1.4, core_floors = 1, arcade = 0.3, church = false,
		colours = [Color("e6c9a0"), Color("f0dcb8"), Color("d8b48a"), Color("c9a27a"), Color("ead7b4")],
		roof_colours = [Color("b9785e"), Color("a58e78"), Color("c9b28a")]},
	# Delta town (Marshport): gently bending streets cut short by the channels, terraced houses in red, cream,
	# ochre and sea green.
	&"delta": {seg = 18.0, turn = 0.12, side_turn = 0.20, steps = 40, branch = 0.45, skew = 0.25, depth = 3, streets = 160,
		gap = 36.0, width = 7.0, side_width = 7.0, verge = &"pavement", front = Vector2(9, 14), deep = Vector2(8, 12),
		spacing = Vector2(0, 1), back = Vector2(0.5, 1.0), floors = Vector2i(2, 3), fill = 0.9, corner = 6.0,
		roofs = [&"gabled"], core_r = 100.0, core_scale = 1.1, core_floors = 1, arcade = 0.3, church = true,
		colours = [Color("c96f4a"), Color("e8dcc4"), Color("d9a066"), Color("8fb3a8"), Color("efe3cc")],
		roof_colours = [Color("7a4a32"), Color("5b6168"), Color("b5553a")]},
	# Cliff villas (Highcliff, Crown Hills): narrow winding lanes with grass verges, big white villas set well back
	# (Highcliff's sizes, spec.md).
	&"villas": {seg = 22.0, turn = 0.40, side_turn = 0.55, steps = 30, branch = 0.35, skew = 0.8, depth = 2, streets = 60,
		gap = 46.0, width = 6.0, side_width = 6.0, verge = &"grass", front = Vector2(14, 21), deep = Vector2(12, 16),
		spacing = Vector2(8, 20), back = Vector2(5, 8), floors = Vector2i(2, 2), fill = 0.7, corner = 14.0,
		roofs = [&"hipped"], core_r = 0.0, core_scale = 1.0, core_floors = 0, arcade = 0.0, church = false,
		colours = [Color("f4efe4"), Color("efe6d2"), Color("e6ddd0")],
		roof_colours = [Color("b5553a"), Color("c4683f")]},
	# Country town (Millbrook, Baywater, the City's outer towns): a few streets out of its middle, side lanes,
	# detached houses of one to three floors with gaps between, a church, some shops near the middle.
	&"town": {seg = 20.0, turn = 0.22, side_turn = 0.32, steps = 16, branch = 0.3, skew = 0.45, depth = 2, streets = 30,
		gap = 38.0, width = 8.0, side_width = 7.0, verge = &"pavement", front = Vector2(12, 19), deep = Vector2(9, 14),
		spacing = Vector2(2, 8), back = Vector2(1.0, 3.0), floors = Vector2i(1, 3), fill = 0.85, corner = 10.0,
		roofs = [&"gabled", &"gabled", &"hipped"], core_r = 70.0, core_scale = 1.1, core_floors = 1, arcade = 0.35, church = true,
		colours = [Color("d1a46a"), Color("e8dcc4"), Color("c9a27a"), Color("efe3cc"), Color("b4ada3")],
		roof_colours = [Color("b9785e"), Color("8a7a6a"), Color("c96f4a"), Color("7a4a32")]},
	# Village: a lane or two off the island road, cottages strung along both (IslandPlaces._hamlet's), a chapel.
	&"village": {seg = 20.0, turn = 0.25, side_turn = 0.35, steps = 8, branch = 0.3, skew = 0.5, depth = 1, streets = 4,
		gap = 40.0, width = 6.0, side_width = 6.0, verge = &"grass", front = IslandPlaces.COTTAGE_FRONT,
		deep = IslandPlaces.COTTAGE_DEPTH, spacing = IslandPlaces.COTTAGE_GAP, back = Vector2(4, 9), floors = Vector2i(1, 2),
		fill = 0.8, corner = 10.0, roofs = [&"gabled"], core_r = 0.0, core_scale = 1.0, core_floors = 0, arcade = 0.0,
		church = true, colours = IslandPlaces.COTTAGE_COLOURS, roof_colours = IslandPlaces.COTTAGE_ROOFS},
	# City quarter (the City's organic quarters round District's grid): broad, barely bending streets lined with
	# three to five storey terraces, shops under arcades in the core.
	&"quarter": {seg = 26.0, turn = 0.10, side_turn = 0.22, steps = 30, branch = 0.4, skew = 0.3, depth = 3, streets = 120,
		gap = 44.0, width = 10.0, side_width = 8.0, verge = &"pavement", front = Vector2(14, 24), deep = Vector2(12, 17),
		spacing = Vector2(0, 1), back = Vector2(0.5, 1.0), floors = Vector2i(3, 5), fill = 0.95, corner = 8.0,
		roofs = [&"hipped", &"flat", &"gabled"], core_r = 140.0, core_scale = 1.2, core_floors = 2, arcade = 0.6, church = true,
		colours = [Color("e8dcc0"), Color("d9c9a3"), Color("e3cdb6"), Color("cfd6c4"), Color("c9d2d8"), Color("d8b99a")],
		roof_colours = [Color("5b6168"), Color("6e6a74"), Color("7a4a32"), Color("8e4a36")]},
}
## Words lettered on the fascias of arcade shops.
const SHOP_WORDS: Array[String] = ["CAFE", "BAKERY", "BAR", "FISH", "TABAC", "PHARMACY", "BUTCHER", "LAUNDRY", "PAWN", "DELI"]

## Streets meet at this angle or more: shallower, LaneGraph's pull-back is too short and lanes overlap.
const JOIN_DEGREES := 35.0
## A street ending on another's dead end makes a corner. It turns BEND_DEGREES at most (a curve), or turns
## between CORNER_TURN.x and .y degrees: LaneGraph takes up to 50° for a bend and links no lane round more than 120°.
const CORNER_TURN := Vector2(55.0, 120.0)
## No two junctions (or dead ends) closer than this, so LaneGraph never merges two into one 12 m cluster and the
## pieces between them stay long enough to pull back from both ends.
const JUNCTION_SPACING := 25.0
const MAX_LEGS := 4
## Curves are legs turning at most this much (as WorldMap.bend), well inside LaneGraph's 50° bend.
const BEND_DEGREES := 15.0
## The sharpest corner where a street swings onto the street it joins; it is rounded (WorldMap.bend).
const KINK_DEGREES := 45.0
## A junction on a street keeps this far from the street's own corners (mid-leg). At a corner LaneGraph pulls the
## through lanes back as if the street's next leg crossed it at 20°: some 20 m.
const VERTEX_CLEAR := 6.0
## Kept on top of the room a piece needs for its pull-backs (_clear_of), for lanes offset off centre lines that
## LaneGraph reads a little apart.
const PULL_SLACK := 1.0
## A dead end's last leg is at least this long: LaneGraph pulls its lanes back DEAD_END_ROOM from the end, within
## LaneGraph.MAX_PULL_SHARE of the leg.
const DEAD_END_LEG := LaneGraph.DEAD_END_ROOM / LaneGraph.MAX_PULL_SHARE + PULL_SLACK
## How close two centre lines' points must be to meet (LaneGraph.MEET).
const MEET := 0.5
## A dead end's last two legs reach at least this much more than the street's width. Shorter, LaneGraph links the
## lane into the dead end on to its own street's lane starting behind it (within the width plus LINK_SLACK), and
## cars never turn round there (docs/plans/8-engine-requests.md).
const DEAD_END_TAIL := LaneGraph.LINK_SLACK + LaneGraph.DEAD_END_ROOM + 2.0
## How far LaneGraph pulls a street's lanes back from the junction it leaves (about, at a slant): a dead end is at
## least this plus its width and DEAD_END_TAIL long, or its lanes are too short to turn round.
const PULL_ROOM := 20.0
## How far a dead end looks for a street to join instead, and a seed for a road to start on.
const LINK_REACH := 30.0
const SEED_REACH := 40.0
## The shortest last leg onto the joined street.
const MIN_JOIN := 8.0
## Near a junction, legs of other streets may come this close: they meet there.
const JUNCTION_ZONE := 12.0
## The hash's cell.
const CELL := 16.0
## No outline already in the layout reaches further than this from its first corner.
const OUTLINE_REACH := 80.0
## A house keeps this much past the pavement or ROAD_CLEARANCE, whichever is wider.
const HOUSE_CLEAR := 0.25
## A house keeps this far off a trail's edge (EstateLayout.paths).
const PATH_CLEAR := 1.0
## Banks kept dry each side of a water, for streets and houses.
const WATER_BANK := 3.0
## On an IslandTerrain: houses keep this far inside the coast, stand on ground falling at most STEEP across
## them (inside OutlineBuilder.FOOTING), and streets climb at most MAX_GRADE (under the 8 % grade() cuts to).
## Houses read the ground as the island's roads have shaped it (their cuttings and banks) and as grade() will
## bank it onto the nearest road (_banked), streets the land under them (grade() levels a street's banks into
## the road it leaves).
const COAST_CLEAR := 8.0
const STEEP := 1.2
## How far round a house's corner its ground looks for the road whose bank grade() eases it onto: the widest
## carriageway's half, the engine's verge and the longest bank.
const BANK_LOOK := 8.0 + TerrainShape.ROAD_VERGE + TerrainShape.GRID + IslandTerrain.ROAD_BANK_MOST
const MAX_GRADE := 0.07
## Neighbouring houses may touch (terraces share walls): each is tested shrunk by this much.
const TOUCH := 0.05
## A lot that does not fit is tried again this much further along.
const LOT_STEP := 3.0
## _segs' street for an island road (joinable) and a water (an obstacle).
const ENTRY := -1
const WATER := -2
const NONE := -3


## Items filed in square cells by their bounds: the generator's own hash.
class Cells:
	var size: float
	var _cells := {}

	func _init(cell: float) -> void:
		size = cell

	func add(box: Rect2, id: int) -> void:
		for key in _keys(box):
			var ids: PackedInt32Array = _cells.get(key, PackedInt32Array())
			ids.append(id)
			_cells[key] = ids

	## Ids filed in any cell `box` touches, each once.
	func near(box: Rect2) -> PackedInt32Array:
		var out := PackedInt32Array()
		var seen := {}
		for key in _keys(box):
			for id in _cells.get(key, PackedInt32Array()):
				if not seen.has(id):
					seen[id] = true
					out.append(id)
		return out

	func _keys(box: Rect2) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for y in range(floori(box.position.y / size), floori(box.end.y / size) + 1):
			for x in range(floori(box.position.x / size), floori(box.end.x / size) + 1):
				out.append(Vector2i(x, y))
		return out


var _l: EstateLayout
## An empty layout for WorldMap.bend: on it every corner rounds.
var _open := EstateLayout.new()
var _t: TerrainShape
var _o: Dictionary
var _rng := RandomNumberGenerator.new()
var _area := PackedVector2Array()
var _area_box := Rect2()
## Centre lines near the settlement: {a, b, width, side (half the width plus the verge: two streets' sides never
## overlap), clear (how far a house keeps from the line), quad (validate's box round a road, the bank round a water:
## a house keeps out of it too), street (index in _streets, ENTRY or WATER)}.
var _segs: Array[Dictionary] = []
var _seg_cells := Cells.new(CELL)
## Polygons houses keep off; streets also stop at those whose _stops is 1.
var _blocks: Array[PackedVector2Array] = []
var _stops := PackedByteArray()
var _block_cells := Cells.new(CELL)
## The houses placed, each shrunk by TOUCH.
var _lots: Array[PackedVector2Array] = []
var _lot_cells := Cells.new(CELL)
## Junctions and dead ends.
var _nodes := PackedVector2Array()
var _node_cells := Cells.new(JUNCTION_SPACING)
## {points: PackedVector2Array, depth, width, links: Array (streets or ENTRY it starts or ends on), kept}
var _streets: Array[Dictionary] = []
## The island roads through the footprint as polylines (_entry_lines).
var _entries: Array = []


## Grows the settlement `spec` into `l` and returns {name, zone: PackedVector2Array (the footprint), roads:
## Vector2i (the first road leg and one past the last), outlines: Vector2i (the same), core: Vector2, streets:
## Array[PackedVector2Array] (the centre lines), spots: {door, shopfront, kerb: Array of {at: Vector2, yaw}}}
## (yaw 0 looks towards -Z; a door spot looks at its door, a kerb spot along the lane). Empty when the footprint
## comes to nothing.
static func grow(l: EstateLayout, spec: Dictionary, terrain: TerrainShape = null) -> Dictionary:
	return Settlement.new()._grow(l, spec, terrain if terrain != null else l.terrain)


func _grow(l: EstateLayout, spec: Dictionary, terrain: TerrainShape) -> Dictionary:
	_l = l
	_t = terrain
	_o = STYLES[spec.style].merged(spec.get("tune", {}), true)
	_rng.seed = spec.seed
	_area = _footprint(spec)
	if _area.size() < 3:
		return {}
	_area_box = _bounds(_area)
	_index(spec)
	_entries = _entry_lines()
	_grow_streets(spec)
	_keep_joined()
	var core: Vector2 = spec.get("core", spec.seeds[0][0])
	var built := _houses(core)
	return _write(spec, built, core)


# --- Footprint and hash ------------------------------------------------------------------------------------

## The blobs merged (the largest piece kept), cut to the coast, the avoided outlines and the estate.
func _footprint(spec: Dictionary) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for b: Array in spec.blobs:
		var blob := _blob(b[0], b[1], b[2], b[3])
		poly = blob if poly.is_empty() else _largest(Geometry2D.merge_polygons(poly, blob))
	if spec.has("coast"):
		poly = _largest(Geometry2D.intersect_polygons(poly, spec.coast))
	for a: PackedVector2Array in spec.get("avoid", []):
		if poly.size() >= 3:
			poly = _largest(Geometry2D.clip_polygons(poly, a))
	var estate := Rect2(Vector2.ZERO, _l.size).grow(-EstateLayout.EDGE_MARGIN - 1.0)
	return _largest(Geometry2D.intersect_polygons(poly, _rect_points(estate))) if poly.size() >= 3 else poly


## An ellipse whose radius wobbles with harmonics 2..6 of random size and phase (concept3.gd `_blob`).
func _blob(at: Vector2, rx: float, rz: float, rot: float) -> PackedVector2Array:
	var harm: Array[Vector3] = []
	for k in range(2, 7):
		harm.append(Vector3(k, _rng.randf_range(0.0, 0.3 / (k - 1)), _rng.randf() * TAU))
	var out := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72.0
		var f := 1.0
		for h in harm:
			f += h.y * sin(a * h.x + h.z)
		out.append(at + Vector2(cos(a) * rx * f, sin(a) * rz * f).rotated(rot))
	return out


## Files the island roads, waters and features near the footprint, the reserved and avoided outlines, the
## trails, and the junctions already on the roads.
func _index(spec: Dictionary) -> void:
	var box := _bounds(_area).grow(_o.gap + 20.0)
	# Bounds compared inline: the layout holds thousands of legs and outlines, and this runs per settlement.
	var wide := box.grow(OUTLINE_REACH)
	for r: Dictionary in _l.roads:
		var a: Vector2 = r.from
		var b: Vector2 = r.to
		if minf(a.x, b.x) <= wide.end.x and maxf(a.x, b.x) >= wide.position.x and minf(a.y, b.y) <= wide.end.y \
				and maxf(a.y, b.y) >= wide.position.y and EstateLayout.segment_rect(r).intersects(box):
			_add_seg(a, b, r.width, GroundBuilder.verge_width(r), ENTRY)
	if _t != null:
		for w: Dictionary in _t.waters:
			if (w.box as Rect2).intersects(box):
				for k in w.points.size() - 1:
					_add_seg(w.points[k], w.points[k + 1], w.width, WATER_BANK, WATER)
		for pad: Dictionary in _t.pads:
			_add_block(_rect_points(pad.rect), false, box)
	for r: Dictionary in spec.get("reserved", []):
		_add_block(r.points, true, box)
	# Houses keep off a neighbour; a street may end on one of its streets (the footprint keeps the rest out).
	for a: PackedVector2Array in spec.get("avoid", []):
		_add_block(a, false, box)
	for o: Dictionary in _l.outlines:
		if wide.has_point(o.points[0]):
			_add_block(o.points, true, box)
	for a: Dictionary in _l.areas:
		_add_block(a.points if a.has("points") else _rect_points(a.rect), true, box)
	# Houses keep off the trails (a footpath, no junctions).
	for path: Dictionary in _l.paths:
		_add_block(EstateLayout.segment_corners(path, PATH_CLEAR), false, box)
	for list: Array in [_l.forests, _l.fields]:
		for f: Dictionary in list:
			_add_block(_rect_points(f.rect), false, box)
	for b: Rect2 in _l.footprints().map(func(f: Dictionary) -> Rect2: return f.rect):
		_add_block(_rect_points(b), true, box)
	for i in _segs.size():
		for p: Vector2 in [_segs[i].a, _segs[i].b]:
			if _segs[i].street == ENTRY and _is_node(p):
				_add_node(p)


func _add_seg(a: Vector2, b: Vector2, width: float, verge: float, street: int) -> void:
	var clear := width / 2.0 + (WATER_BANK if street == WATER else maxf(verge, EstateLayout.ROAD_CLEARANCE) + HOUSE_CLEAR)
	var seg := {a = a, b = b, width = width, side = width / 2.0 + verge, street = street, clear = clear,
		quad = EstateLayout.segment_corners({from = a, to = b, width = width}, clear - width / 2.0 if street == WATER else EstateLayout.ROAD_CLEARANCE)}
	_seg_cells.add(Rect2(a, Vector2.ZERO).expand(b).grow(clear), _segs.size())
	_segs.append(seg)


func _add_block(points: PackedVector2Array, stops: bool, box: Rect2) -> void:
	var bounds := _bounds(points)
	if not bounds.intersects(box):
		return
	_block_cells.add(bounds, _blocks.size())
	_blocks.append(points)
	_stops.append(1 if stops else 0)


func _add_node(p: Vector2) -> void:
	for n in _node_cells.near(Rect2(p, Vector2.ZERO).grow(MEET)):
		if _nodes[n].distance_to(p) < MEET:
			return
	_node_cells.add(Rect2(p, Vector2.ZERO), _nodes.size())
	_nodes.append(p)


## The node within `radius` of `p` nearest it, or -1.
func _near_node(p: Vector2, radius: float) -> int:
	var best := -1
	for n in _node_cells.near(Rect2(p, Vector2.ZERO).grow(radius)):
		if _nodes[n].distance_to(p) < radius and (best < 0 or _nodes[n].distance_to(p) < _nodes[best].distance_to(p)):
			best = n
	return best


## Whether roads meet at `p` other than one bending on into the next: a dead end, a junction or a sharp corner.
func _is_node(p: Vector2) -> bool:
	var away := _away(p)
	return away.size() != 2 or away[0].dot(away[1]) > cos(deg_to_rad(180.0 - LaneGraph.BEND_MAX_DEGREES))


## The directions away from `p` of every kept street or road leg touching it: one for a leg ending there, two for a
## leg passing through.
func _away(p: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in _seg_cells.near(Rect2(p, Vector2.ZERO).grow(MEET)):
		var s: Dictionary = _segs[i]
		if not _joinable(s) or Geometry2D.get_closest_point_to_segment(p, s.a, s.b).distance_to(p) >= MEET:
			continue
		var u: Vector2 = (s.b - s.a).normalized()
		if p.distance_to(s.a) < MEET:
			out.append(u)
		elif p.distance_to(s.b) < MEET:
			out.append(-u)
		else:
			out.append_array([u, -u])
	return out


## The street (or ENTRY) a junction at `p` joins: one of those touching it (all meet there).
func _link_at(p: Vector2) -> int:
	for i in _seg_cells.near(Rect2(p, Vector2.ZERO).grow(MEET)):
		var s: Dictionary = _segs[i]
		if _joinable(s) and Geometry2D.get_closest_point_to_segment(p, s.a, s.b).distance_to(p) < MEET:
			return s.street if s.street >= 0 else ENTRY
	return NONE


func _joinable(s: Dictionary) -> bool:
	return s.street == ENTRY or (s.street >= 0 and _streets[s.street].kept)


# --- Streets -------------------------------------------------------------------------------------------------

## The concept's `_streets` in metres: breadth-first from the seeds, then side streets sprouted off random streets
## until the style's count or its tries run out.
func _grow_streets(spec: Dictionary) -> void:
	var queue: Array = []
	for s: Array in spec.seeds:
		queue.append([s[0], float(s[1]), 0, NONE])
	var cap: int = spec.get("streets", _o.streets)
	var tries := cap * 4
	while _streets.size() < cap and tries > 0:
		if queue.is_empty():
			tries -= 1
			if _streets.is_empty() and _entries.is_empty():
				break
			var sprout := _sprout()
			if sprout.is_empty():
				continue
			queue.append(sprout)
		var q: Array = queue.pop_front()
		_street(q[0], q[1], q[2], q[3], queue)


## A side street off a random point of a random street or island road in the footprint, square to it give or
## take skew: [start, heading, 1, the street or ENTRY], or [] when the pick lands outside the footprint.
func _sprout() -> Array:
	# Picked by length, so long streets sprout more.
	var lengths := PackedFloat32Array()
	var total := 0.0
	for line: Dictionary in _streets + _entries:
		total += _length(line.points) if line.get("kept", true) else 0.0
		lengths.append(total)
	var pick := clampi(lengths.bsearch(_rng.randf() * total), 0, lengths.size() - 1)
	var line: Dictionary = _streets[pick] if pick < _streets.size() else _entries[pick - _streets.size()]
	var along: PackedFloat32Array = _cumulative(line.points)
	var at := _rng.randf_range(0.0, along[along.size() - 1])
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var skew := _rng.randf_range(-_o.skew, _o.skew)
	var p := _at({points = line.points, along = along}, at)
	var tangent := _at({points = line.points, along = along}, at + 1.0) - _at({points = line.points, along = along}, at - 1.0)
	if not line.get("kept", true) or not Geometry2D.is_point_in_polygon(p, _area):
		return []
	return [p, tangent.angle() + side * (PI / 2.0 + skew), 1, pick if pick < _streets.size() else ENTRY]


## Grows one street from `at` along `heading`; kept if long enough, its side streets queued.
func _street(at: Vector2, heading: float, depth: int, parent: int, queue: Array) -> void:
	var start := _start(at, heading, parent)
	if start.is_empty():
		return
	var line := PackedVector2Array([start.at])
	var h := heading
	var width: float = _o.width if depth == 0 else _o.side_width
	var turn: float = _o.turn if depth == 0 else _o.side_turn
	var steps: int = _o.steps if depth == 0 else int(_o.steps * _rng.randf_range(0.25, 0.75))
	var kids: Array = []
	var end_link := NONE
	for i in steps:
		var dh := _graded(line[line.size() - 1], h, _rng.randf_range(-turn, turn))
		if is_nan(dh):
			break
		var step := _step(line[line.size() - 1], h, dh)
		var n := step[step.size() - 1]
		if not Geometry2D.is_point_in_polygon(n, _area):
			break
		var hits := _hits(line[0], line[line.size() - 1], n)
		if not hits.is_empty():
			var joined := _join_any(line, hits, width)
			if not joined.is_empty():
				line = joined.line
				end_link = joined.link
			break
		if not _clear(line, step, width, false):
			break
		# The junction was checked for the heading it set out on: the first leg turns from that.
		if i == 0 and start.link != NONE and not (_angle_ok(line[0], step[0] - line[0]) and _room_at(line[0], step[0] - line[0], width)):
			return
		line.append_array(step)
		h += dh
		# Side streets leave from the middle of a straight step (VERTEX_CLEAR).
		if depth < _o.depth and i >= 1 and step.size() == 1 and _rng.randf() < _o.branch:
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			kids.append([line.size() - 2, h + side * (PI / 2.0 + _rng.randf_range(-_o.skew, _o.skew))])
	if end_link == NONE:
		var linked := _link(line, width)
		if not linked.is_empty():
			line = linked.line
			end_link = linked.link
	if end_link == NONE:
		# A dead end: back off any junction it ran up to, and off short legs.
		while line.size() > 1 and (_near_node(line[line.size() - 1], JUNCTION_SPACING) >= 0
				or line[line.size() - 1].distance_to(line[0]) < JUNCTION_SPACING or _tail(line) < width + DEAD_END_TAIL
				or line[line.size() - 1].distance_to(line[line.size() - 2]) < DEAD_END_LEG):
			line.resize(line.size() - 1)
	if _length(line) < (_o.seg if depth == 0 else _o.seg * 2.0):
		return
	# A dead end's lanes start PULL_ROOM past the junction it leaves and need DEAD_END_TAIL to turn round in.
	if end_link == NONE and start.link != NONE and _length(line) < PULL_ROOM + width + DEAD_END_TAIL:
		return
	if start.link == NONE and (_tail(line.slice(0, 3)) < width + DEAD_END_TAIL or line[0].distance_to(line[1]) < DEAD_END_LEG):
		return
	var id := _streets.size()
	var links := [start.link, end_link].filter(func(k: int) -> bool: return k != NONE)
	_streets.append({points = line, depth = depth, width = width, links = links, kept = true})
	for k in line.size() - 1:
		_add_seg(line[k], line[k + 1], width, GroundBuilder.verge_width({verge = _o.verge}), id)
	_add_node(line[0])
	_add_node(line[line.size() - 1])
	for kid: Array in kids:
		if kid[0] < line.size() - 1:
			queue.append([(line[kid[0]] + line[kid[0] + 1]) / 2.0, kid[1], depth + 1, id])


## Where a street starts: on its parent (a side street: at `at`, kept off the parent's corners), on the nearest
## road or street within SEED_REACH (a seed), or free. {at, link} or {} when no junction may go there.
func _start(at: Vector2, heading: float, parent: int) -> Dictionary:
	var ahead: Vector2 = at + Vector2.from_angle(heading) * _o.seg
	if parent != NONE:
		var on := _nearest_line(at, MEET)
		var q := _junction(on.at, on.seg, ahead, false) if not on.is_empty() else Vector2.INF
		return {at = q, link = parent} if q.is_finite() else {}
	var near := _nearest_line(at, SEED_REACH)
	if near.is_empty():
		var free := Geometry2D.is_point_in_polygon(at, _area) and _near_node(at, JUNCTION_SPACING) < 0
		return {at = at, link = NONE} if free else {}
	# Along the road from the nearest point, both ways, for the first spot a junction may take.
	var u: Vector2 = (_segs[near.seg].b - _segs[near.seg].a).normalized()
	for d: float in [0.0, 30.0, -30.0, 50.0, -50.0, 70.0, -70.0]:
		var spot := _nearest_line(near.at + u * d, 2.0) if d != 0.0 else near
		if spot.is_empty():
			continue
		var q := _junction(spot.at, spot.seg, spot.at + Vector2.from_angle(heading) * _o.seg, d == 0.0)
		if q.is_finite():
			return {at = q, link = _link_at(q)}
	return {}


## The point on a kept street or island road within `reach` of `p` nearest it: {at, seg}, or {}.
func _nearest_line(p: Vector2, reach: float) -> Dictionary:
	var best := {}
	for i in _seg_cells.near(Rect2(p, Vector2.ZERO).grow(reach)):
		var s: Dictionary = _segs[i]
		if not _joinable(s):
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, s.a, s.b)
		var d := q.distance_to(p)
		if d <= reach and (best.is_empty() or d < best.d):
			best = {at = q, seg = i, d = d}
	return best


## Where a street from `from` may meet seg i near `q`: q moved off the seg's ends far enough that LaneGraph has room
## to pull the seg's lanes back from it and from the junction at that end (_clear_of), or (with `merge`) the
## junction or dead end within JUNCTION_SPACING; INF when that junction would be too close to another, have too
## many legs, or meet at too flat an angle.
func _junction(q: Vector2, i: int, from: Vector2, merge := true) -> Vector2:
	var s: Dictionary = _segs[i]
	var length: float = s.a.distance_to(s.b)
	var pull := _pull_from(s, from - q, _o.width)
	var lo := maxf(VERTEX_CLEAR, _clear_of(i, s.a, pull))
	var hi := length - maxf(VERTEX_CLEAR, _clear_of(i, s.b, pull))
	var mid := Vector2.INF
	if lo <= hi:
		mid = (s.a as Vector2).lerp(s.b, clampf(q.distance_to(s.a), lo, hi) / length)
	var n := _near_node(mid if mid.is_finite() else q, JUNCTION_SPACING)
	if n >= 0:
		if not merge:
			return Vector2.INF
		q = _nodes[n]
	elif mid.is_finite():
		q = mid
	else:
		return Vector2.INF
	if _away(q).size() >= MAX_LEGS or not _angle_ok(q, from - q) or not _room_at(q, from - q, _o.width):
		return Vector2.INF
	return q


## Whether a street `width` wide leaving `q` along `w` leaves every leg through `q` room to pull its lanes back
## from it (and from the next junction or corner along), as LaneGraph does: within LaneGraph.MAX_PULL_SHARE of
## the piece between them; and the new leg (`w` long) room to pull back from them. A leg ending at `q` that bent
## on into one other there is pulled back for the first time.
func _room_at(q: Vector2, w: Vector2, width: float) -> bool:
	for j in _seg_cells.near(Rect2(q, Vector2.ZERO).grow(MEET)):
		var s: Dictionary = _segs[j]
		if not _joinable(s) or s.street == WATER or Geometry2D.get_closest_point_to_segment(q, s.a, s.b).distance_to(q) >= MEET:
			continue
		var pull := maxf(_pull_from(s, w, width), _pull(j, q))
		for end: Vector2 in [s.a, s.b]:
			if end.distance_to(q) < MEET:
				continue
			var cut := _next_cut(j, q, end)
			var at_cut := 0.0 if cut.distance_to(end) < MEET and _bends(j, end) else _pull(j, cut)
			if pull + at_cut > LaneGraph.MAX_PULL_SHARE * q.distance_to(cut):
				return false
		# The new leg's own lanes pull back from this one (its far end taken for a bend).
		if _pull_from({a = q, b = q + w, width = width}, s.b - s.a, s.width) > LaneGraph.MAX_PULL_SHARE * w.length():
			return false
	return true


## The first point from `q` toward `end` along seg j where another leg starts or ends (or `end`).
func _next_cut(j: int, q: Vector2, end: Vector2) -> Vector2:
	var s: Dictionary = _segs[j]
	var best := end
	for k in _seg_cells.near(Rect2(s.a, Vector2.ZERO).expand(s.b).grow(MEET)):
		var o: Dictionary = _segs[k]
		if k == j or not _joinable(o) or o.street == WATER:
			continue
		for e: Vector2 in [o.a, o.b]:
			if e.distance_to(q) >= MEET and e.distance_to(q) < best.distance_to(q) and (e - q).dot(end - q) > 0.0 \
					and Geometry2D.get_closest_point_to_segment(e, s.a, s.b).distance_to(e) < MEET:
				best = e
	return best


## How far LaneGraph pulls seg `s`'s lanes back from a street `width` wide leaving it along `w` (LaneGraph._pull_back).
static func _pull_from(s: Dictionary, w: Vector2, width: float) -> float:
	var dir: Vector2 = (s.b - s.a).normalized()
	var other := w.normalized()
	var sine := maxf(absf(dir.cross(other)), LaneGraph.MIN_CROSSING_SINE)
	return (width / 2.0 + LaneGraph.JUNCTION_GAP + s.width / 4.0 * absf(dir.dot(other))) / sine


## How far a junction pulling `pull` must keep from seg i's end `e`: both pulls (none at a bend, where the lanes run
## on) within LaneGraph.MAX_PULL_SHARE of the piece between them.
func _clear_of(i: int, e: Vector2, pull: float) -> float:
	var at_end := 0.0 if _bends(i, e) else _pull(i, e)
	return (pull + at_end) / LaneGraph.MAX_PULL_SHARE + PULL_SLACK


## Whether a leg leaving `p` along `w` meets every leg already there at JOIN_DEGREES or more (with a dead end:
## makes a curve or a corner, CORNER_TURN).
func _angle_ok(p: Vector2, w: Vector2) -> bool:
	var dir := w.normalized()
	var away := _away(p)
	if away.size() == 1:
		var turn := 180.0 - rad_to_deg(away[0].angle_to(dir) * signf(away[0].angle_to(dir)))
		return turn <= BEND_DEGREES or (turn >= CORNER_TURN.x and turn <= CORNER_TURN.y)
	for a in away:
		if a.dot(dir) > cos(deg_to_rad(JOIN_DEGREES)):
			return false
	return true


## The points of a step from `p` heading `h` that turns by `dh`: split into legs turning BEND_DEGREES at most.
func _step(p: Vector2, h: float, dh: float) -> PackedVector2Array:
	var k := maxi(1, ceili(absf(dh) / deg_to_rad(BEND_DEGREES)))
	var out := PackedVector2Array()
	for j in k:
		p += Vector2.from_angle(h + dh * (j + 1) / k) * (_o.seg / k)
		out.append(p)
	return out


## `dh`, or on an IslandTerrain the turn nearest it (±15°, ±30°, ±45° more) whose step climbs MAX_GRADE at most;
## NAN when none does.
func _graded(p: Vector2, h: float, dh: float) -> float:
	var land := _t as IslandTerrain
	if land == null:
		return dh
	for extra: float in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0]:
		var turn := dh + deg_to_rad(extra)
		var n: Vector2 = p + Vector2.from_angle(h + turn) * _o.seg
		if absf(land.base_at(n) - land.base_at(p)) <= MAX_GRADE * _o.seg:
			return turn
	return NAN


## Kept streets and roads whose centre line comes within the style's gap of `n` ahead of `p`, not back towards
## the street it started from nor round its `start` (it leaves from there), nearest first: [{at (the nearest
## point), seg}].
func _hits(start: Vector2, p: Vector2, n: Vector2) -> Array:
	var out: Array = []
	var dir := (n - p).normalized()
	for i in _seg_cells.near(Rect2(n, Vector2.ZERO).grow(_o.gap)):
		var s: Dictionary = _segs[i]
		if not _joinable(s):
			continue
		var q := Geometry2D.get_closest_point_to_segment(n, s.a, s.b)
		if q.distance_to(n) < _o.gap and (q - p).dot(dir) > 0.25 * q.distance_to(p) and q.distance_to(start) >= _o.gap:
			out.append({at = q, seg = i, d = q.distance_to(n)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.d < y.d)
	return out.slice(0, 4)


## Ends `line` on the first of `hits` it can join: at the nearest point, where its heading runs into the street,
## or square across from its end. {line (the street so ended), link (the street joined, or ENTRY)}, or {}.
func _join_any(line: PackedVector2Array, hits: Array, width: float) -> Dictionary:
	var p := line[line.size() - 1]
	var dir := (p - line[line.size() - 2]).normalized() if line.size() > 1 else Vector2.ZERO
	for hit: Dictionary in hits:
		var s: Dictionary = _segs[hit.seg]
		var spots: Array[Vector2] = [hit.at, Geometry2D.get_closest_point_to_segment(p, s.a, s.b)]
		if dir != Vector2.ZERO:
			var cross: Variant = Geometry2D.segment_intersects_segment(p, p + dir * (_o.seg + _o.gap), s.a, s.b)
			if cross != null:
				spots.insert(1, cross)
		for q in spots:
			var joined := _join(line, q, hit.seg, width)
			if not joined.is_empty():
				return {line = joined, link = _link_at(joined[joined.size() - 1])}
	return {}


## A dead end's last try: the nearest street within LINK_REACH it can swing onto. As _join_any.
func _link(line: PackedVector2Array, width: float) -> Dictionary:
	if line.size() < 2:
		return {}
	var p := line[line.size() - 1]
	var near: Array = []
	for i in _seg_cells.near(Rect2(p, Vector2.ZERO).grow(LINK_REACH)):
		if _joinable(_segs[i]):
			var q := Geometry2D.get_closest_point_to_segment(p, _segs[i].a, _segs[i].b)
			if q.distance_to(p) < LINK_REACH:
				near.append({at = q, seg = i, d = q.distance_to(p)})
	near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.d < y.d)
	for hit: Dictionary in near.slice(0, 4):
		var joined := _join(line, hit.at, hit.seg, width)
		if not joined.is_empty():
			return {line = joined, link = _link_at(joined[joined.size() - 1])}
	return {}


## `line` ended on seg i at (or near) `q`, if a junction may go there and the way there is clear: its last
## corner rounded when it turns more than BEND_DEGREES, refused past KINK_DEGREES. Empty when it may not.
func _join(line: PackedVector2Array, q: Vector2, i: int, width: float) -> PackedVector2Array:
	var p := line[line.size() - 1]
	q = _junction(q, i, p)
	if not q.is_finite() or p.distance_to(q) < MIN_JOIN or q.distance_to(line[0]) < JUNCTION_SPACING:
		return PackedVector2Array()
	var tail := PackedVector2Array([q])
	var keep := line.size()
	if line.size() == 1:
		if not _angle_ok(p, q - p) or _link_at(p) != NONE and not _room_at(p, q - p, width):
			return PackedVector2Array()
	else:
		var turn := absf((p - line[line.size() - 2]).angle_to(q - p))
		if turn > deg_to_rad(KINK_DEGREES):
			return PackedVector2Array()
		if turn > deg_to_rad(BEND_DEGREES):
			tail = PackedVector2Array(WorldMap.bend(_open, [line[line.size() - 2], p, q], _o.seg).slice(1))
			keep -= 1
			# Short legs leave too little room to round it in BEND_DEGREES steps.
			var path := PackedVector2Array([line[keep - 1]]) + tail
			for k in range(1, path.size() - 1):
				if absf((path[k] - path[k - 1]).angle_to(path[k + 1] - path[k])) > deg_to_rad(BEND_DEGREES) + 0.001:
					return PackedVector2Array()
	for k in tail.size() - 1:
		if not Geometry2D.is_point_in_polygon(tail[k], _area):
			return PackedVector2Array()
	var head := line.slice(0, keep)
	if not _clear(head, tail, width, true):
		return PackedVector2Array()
	head.append_array(tail)
	if not _room_at(q, head[head.size() - 2] - q, width):
		return PackedVector2Array()
	return head


## Whether the legs from `line`'s end through `pts` stay clear: off waters and stopping outlines, crossing no
## street, alongside none closer than their sides (except near a junction: the street's start, and its end when
## `joins`), and not doubling back on `line` itself.
func _clear(line: PackedVector2Array, pts: PackedVector2Array, width: float, joins: bool) -> bool:
	var side := width / 2.0 + GroundBuilder.verge_width({verge = _o.verge})
	var start := line[0]
	var end := pts[pts.size() - 1]
	var a := line[line.size() - 1]
	for k in pts.size():
		var b := pts[k]
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(side + 20.0)
		for i in _seg_cells.near(box):
			var s: Dictionary = _segs[i]
			if s.street >= 0 and not _streets[s.street].kept:
				continue
			var close := Geometry2D.get_closest_points_between_segments(a, b, s.a, s.b)
			var gap := close[0].distance_to(close[1])
			if s.street == WATER:
				if gap < s.width / 2.0 + side + WATER_BANK:
					return false
				continue
			var near_junction := close[0].distance_to(start) < JUNCTION_ZONE or (joins and close[0].distance_to(end) < JUNCTION_ZONE)
			if gap < MEET and (close[0].distance_to(start) < MEET or (joins and close[0].distance_to(end) < MEET)):
				continue
			if Geometry2D.segment_intersects_segment(a, b, s.a, s.b) != null:
				return false
			if gap < side + s.side and not near_junction:
				return false
		var quad := EstateLayout.segment_corners({from = a, to = b, width = width}, side - width / 2.0)
		for i in _block_cells.near(box):
			if _stops[i] and not Geometry2D.intersect_polygons(quad, _blocks[i]).is_empty():
				return false
		# Its own legs, but for the last two steps' worth, which it bends on from.
		var back := 0.0
		for j in range(line.size() - 2, -1, -1):
			back += line[j].distance_to(line[j + 1])
			if back < _o.seg * 2.0:
				continue
			var close := Geometry2D.get_closest_points_between_segments(a, b, line[j], line[j + 1])
			if close[0].distance_to(close[1]) < side * 2.0 and close[0].distance_to(start) >= JUNCTION_ZONE:
				return false
		a = b
	return true


## Keeps only the streets joined, through others, to an island road (or, with none, to the first street).
func _keep_joined() -> void:
	var adj: Array[Array] = []
	adj.resize(_streets.size())
	var todo: Array[int] = []
	var any_entry := _segs.any(func(s: Dictionary) -> bool: return s.street == ENTRY)
	for i in _streets.size():
		adj[i] = []
		_streets[i].kept = false
	for i in _streets.size():
		for k: int in _streets[i].links:
			if k == ENTRY:
				todo.append(i)
			else:
				adj[i].append(k)
				adj[k].append(i)
	if not any_entry and not _streets.is_empty():
		todo.append(0)
	while not todo.is_empty():
		var i: int = todo.pop_back()
		if _streets[i].kept:
			continue
		_streets[i].kept = true
		todo.append_array(adj[i])


## How far LaneGraph pulls seg i's lanes back from `p` (LaneGraph._pull_back): from every other centre line
## through `p`, wider the more it slants; a dead end's turning room where none is.
func _pull(i: int, p: Vector2) -> float:
	var s: Dictionary = _segs[i]
	var dir: Vector2 = (s.b - s.a).normalized()
	var offset: float = s.width / 4.0
	var pull := 0.0
	for j in _seg_cells.near(Rect2(p, Vector2.ZERO).grow(MEET)):
		var o: Dictionary = _segs[j]
		if j == i or not _joinable(o) or o.street == WATER or Geometry2D.get_closest_point_to_segment(p, o.a, o.b).distance_to(p) >= MEET:
			continue
		var other: Vector2 = (o.b - o.a).normalized()
		var sine := maxf(absf(dir.cross(other)), LaneGraph.MIN_CROSSING_SINE)
		pull = maxf(pull, (o.width / 2.0 + LaneGraph.JUNCTION_GAP + offset * absf(dir.dot(other))) / sine)
	return pull if pull > 0.0 else LaneGraph.DEAD_END_ROOM


## Whether seg i only bends on into one other leg at its end `p` (LaneGraph.is_bend).
func _bends(i: int, p: Vector2) -> bool:
	var s: Dictionary = _segs[i]
	var into: Vector2 = (s.b - s.a).normalized()
	if p.distance_to(s.a) < MEET:
		into = -into
	elif p.distance_to(s.b) >= MEET:
		return false
	var other := -1
	for j in _seg_cells.near(Rect2(p, Vector2.ZERO).grow(MEET)):
		var o: Dictionary = _segs[j]
		if j == i or not _joinable(o) or o.street == WATER or Geometry2D.get_closest_point_to_segment(p, o.a, o.b).distance_to(p) >= MEET:
			continue
		if other >= 0:
			return false
		other = j
	if other < 0:
		return false
	var o: Dictionary = _segs[other]
	var out: Vector2 = (o.b - o.a).normalized()
	if p.distance_to(o.b) < MEET:
		out = -out
	elif p.distance_to(o.a) >= MEET:
		return false
	return into.dot(out) > cos(deg_to_rad(LaneGraph.BEND_MAX_DEGREES))


# --- Houses --------------------------------------------------------------------------------------------------

## Lots along every kept street and every island road through the footprint, both sides: the church first on the
## free lot nearest the core, then houses. [{lot, outline}].
func _houses(core: Vector2) -> Array:
	var lines: Array = []
	for s: Dictionary in _streets:
		if s.kept:
			lines.append({points = s.points, width = s.width, verge = GroundBuilder.verge_width({verge = _o.verge})})
	lines.append_array(_entries.map(func(e: Dictionary) -> Dictionary: return e.duplicate()))
	for line: Dictionary in lines:
		line.along = _cumulative(line.points)
	var out: Array = []
	if _o.church:
		var church := _church(lines, core)
		if not church.is_empty():
			out.append(church)
	for line: Dictionary in lines:
		for side: float in [-1.0, 1.0]:
			var along := _rng.randf_range(0.0, _o.spacing.y)
			var length: float = line.along[line.along.size() - 1]
			while along < length:
				var size := Vector2(_rng.randf_range(_o.front.x, _o.front.y), _rng.randf_range(_o.deep.x, _o.deep.y))
				var t: float = core.distance_to(_at(line, along)) / _o.core_r if _o.core_r > 0.0 else 1.0
				var in_core := t < 1.0 and _rng.randf() > t
				if in_core:
					size *= _o.core_scale
				var lot := _lot(line, along, side, size, _rng.randf_range(_o.back.x, _o.back.y))
				if _rng.randf() >= _o.fill:
					along += size.x + _rng.randf_range(_o.spacing.x, _o.spacing.y)
				elif along + size.x <= length and _fits(lot):
					_take(lot.points)
					out.append({lot = lot, outline = _house(lot, in_core)})
					along += size.x + _rng.randf_range(_o.spacing.x, _o.spacing.y)
				else:
					along += LOT_STEP
	return out


## The island roads through the footprint as polylines (consecutive legs that meet end to end).
func _entry_lines() -> Array:
	var out: Array = []
	var pts := PackedVector2Array()
	var last := {}
	for s: Dictionary in _segs:
		if s.street != ENTRY:
			continue
		if not last.is_empty() and (last.b as Vector2).distance_to(s.a) < MEET and is_equal_approx(last.width, s.width):
			pts.append(s.b)
		else:
			if pts.size() > 1:
				out.append({points = pts, width = last.width, verge = last.side - last.width / 2.0})
			pts = PackedVector2Array([s.a, s.b])
		last = s
	if pts.size() > 1:
		out.append({points = pts, width = last.width, verge = last.side - last.width / 2.0})
	return out


## The church: on the free lot nearest `core` (IslandPlaces.CHAPEL, its gable and spire to the street).
func _church(lines: Array, core: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for line: Dictionary in lines:
		var length: float = line.along[line.along.size() - 1]
		for side: float in [-1.0, 1.0]:
			var along := 0.0
			while along + IslandPlaces.CHAPEL.x <= length:
				var lot := _lot(line, along, side, IslandPlaces.CHAPEL, 3.0)
				var d := (lot.near as Vector2).distance_to(core)
				if d < best_d and _fits(lot):
					best = lot
					best_d = d
				along += 6.0
	if best.is_empty():
		return {}
	_take(best.points)
	var outline := {points = best.points, height = 6.5, look = &"church", seed = _rng.randi(), roof = &"gabled",
		ridge = (best.normal as Vector2).angle(), colour = Color("efe9dc"), roof_colour = IslandPlaces.COTTAGE_ROOFS[2],
		towers = [{at = best.near + best.normal * 2.5, size = 3.6, top = 17.0, cap = &"spire", cap_colour = Color("5b6168")}]}
	return {lot = best, outline = outline}


## A lot `along` metres down `line` on `side` (+1 right of travel, -1 left): `size` (frontage, depth) set `back`
## behind the pavement, square to the street's chord over its frontage and clear of the street's curve.
## {points (front corners first), near (the front's middle), normal (away from the street), dir, line, back}.
func _lot(line: Dictionary, along: float, side: float, size: Vector2, back: float) -> Dictionary:
	var p1 := _at(line, along)
	var p2 := _at(line, along + size.x)
	var mid := _at(line, along + size.x / 2.0)
	var dir := (p2 - p1).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var normal := Vector2(-dir.y, dir.x) * side
	# How far the curve between p1 and p2 bulges towards the lot past the chord's middle.
	var bulge := 0.0
	var pts: PackedVector2Array = line.points
	var along_pts: PackedFloat32Array = line.along
	for k in range(along_pts.bsearch(along, false), mini(along_pts.bsearch(along + size.x), pts.size())):
		bulge = maxf(bulge, (pts[k] - (p1 + p2) / 2.0).dot(normal))
	var base := (p1 + p2) / 2.0 + normal * maxf(0.0, maxf(bulge, (mid - (p1 + p2) / 2.0).dot(normal)))
	var near: Vector2 = base + normal * (line.width / 2.0 + line.verge + back)
	var half := dir * size.x / 2.0
	var points := PackedVector2Array([near - half, near + half, near + half + normal * size.y, near - half + normal * size.y])
	return {points = points, near = near, normal = normal, dir = dir, line = line, back = back, kerb = base}


## Whether a lot is inside the footprint and the estate, clear of every road, water, house and blocked outline,
## far enough from junctions, and (on an IslandTerrain) inside the coast on ground flat enough.
func _fits(lot: Dictionary) -> bool:
	var points: PackedVector2Array = lot.points
	var estate := Rect2(Vector2.ZERO, _l.size).grow(-EstateLayout.EDGE_MARGIN - 0.5)
	for p in points:
		if not estate.has_point(p) or not _area_box.has_point(p) or not Geometry2D.is_point_in_polygon(p, _area):
			return false
	var box := _bounds(points)
	for i in _seg_cells.near(box.grow(1.0)):
		var s: Dictionary = _segs[i]
		if s.street >= 0 and not _streets[s.street].kept:
			continue
		if _distance(points, s.a, s.b) < s.clear or not Geometry2D.intersect_polygons(points, s.quad).is_empty():
			return false
	var inset := _inset(points, TOUCH)
	for i in _lot_cells.near(box):
		if not Geometry2D.intersect_polygons(inset, _lots[i]).is_empty():
			return false
	for i in _block_cells.near(box):
		if not Geometry2D.intersect_polygons(points, _blocks[i]).is_empty():
			return false
	for n in _node_cells.near(Rect2(lot.near, Vector2.ZERO).grow(_o.corner)):
		if _nodes[n].distance_to(lot.near) < _o.corner and _away(_nodes[n]).size() >= 3:
			return false
	var land := _t as IslandTerrain
	if land == null:
		return true
	var middle := (points[0] + points[2]) / 2.0
	var round_ := PackedVector2Array(points) + PackedVector2Array([middle])
	# The coast lies no nearer a corner than to the middle less the corner's distance from it.
	if land.coast_distance(middle) < COAST_CLEAR + middle.distance_to(points[0]):
		for p in points:
			if land.coast_distance(p) < COAST_CLEAR:
				return false
	var ground := PackedFloat32Array()
	for p in round_:
		ground.append(land._ground(p, false))
	if _fall(ground) > STEEP:
		return false
	return _fall(_banked(land, round_, ground, middle, _banks(box))) <= STEEP


## The kept streets and roads whose banks may reach into `box`.
func _banks(box: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in _seg_cells.near(box.grow(BANK_LOOK)):
		var s: Dictionary = _segs[i]
		if s.street != WATER and (s.street < 0 or _streets[s.street].kept):
			out.append(i)
	return out


## `ground` (read at `pts`, round `middle`) as grade() will leave it: eased on the bank of the nearest of
## `banks` (roads and streets) towards its level (the ground under its centre line, read nearest `middle`), as
## IslandTerrain._with_roads does.
func _banked(land: IslandTerrain, pts: PackedVector2Array, ground: PackedFloat32Array, middle: Vector2,
		banks: PackedInt32Array) -> PackedFloat32Array:
	var out := ground.duplicate()
	var levels := {}
	for k in pts.size():
		var near := -1
		var near_d := INF
		for i in banks:
			var s: Dictionary = _segs[i]
			var d: float = Geometry2D.get_closest_point_to_segment(pts[k], s.a, s.b).distance_to(pts[k]) - s.width / 2.0
			if d < near_d:
				near_d = d
				near = i
		var off := near_d - TerrainShape.ROAD_VERGE - TerrainShape.GRID
		if near < 0 or off >= IslandTerrain.ROAD_BANK_MOST:
			continue
		if not levels.has(near):
			levels[near] = land._ground(Geometry2D.get_closest_point_to_segment(middle, _segs[near].a, _segs[near].b), false)
		var here: float = levels[near]
		var blend := clampf(absf(ground[k] - here) * TerrainShape.BANK_RUN, TerrainShape.ROAD_BLEND, IslandTerrain.ROAD_BANK_MOST)
		out[k] = lerpf(ground[k], here, 1.0 - clampf(off / blend, 0.0, 1.0))
	return out


## How far `heights` spread.
static func _fall(heights: PackedFloat32Array) -> float:
	var lo := INF
	var hi := -INF
	for h in heights:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


func _take(points: PackedVector2Array) -> void:
	_lot_cells.add(_bounds(points), _lots.size())
	_lots.append(_inset(points, TOUCH))


## The outline of a house on `lot`: the style's look, floors, colours and roof, ridge along the street; in the core
## taller and sometimes with shops under an arcade on its front.
func _house(lot: Dictionary, in_core: bool) -> Dictionary:
	var floors := _rng.randi_range(_o.floors.x, _o.floors.y) + (int(_o.core_floors) if in_core else 0)
	var o := {points = lot.points, height = floors * _rng.randf_range(3.0, 3.4) + _rng.randf_range(0.6, 1.4), look = &"house",
		seed = _rng.randi(), roof = _pick(_o.roofs), ridge = (lot.dir as Vector2).angle(), floors = floors,
		colour = _pick(_o.colours), roof_colour = _pick(_o.roof_colours)}
	if in_core and _rng.randf() < _o.arcade and (lot.points[0] as Vector2).distance_to(lot.points[1]) >= 8.0:
		o.arcade = [0]
		o.shops = [_pick(SHOP_WORDS), _pick(SHOP_WORDS)]
	return o


func _pick(list: Array) -> Variant:
	return list[_rng.randi() % list.size()]


# --- Output --------------------------------------------------------------------------------------------------

## Appends the kept streets, paved reservations and houses to the layout in one go; the result and its spots.
func _write(spec: Dictionary, built: Array, core: Vector2) -> Dictionary:
	var first_road := _l.roads.size()
	var lines: Array[PackedVector2Array] = []
	for s: Dictionary in _streets:
		if s.kept:
			WorldMap.road(_l, Array(s.points), s.width, _o.verge)
			lines.append(s.points)
	for i in range(first_road, _l.roads.size()):
		_l.roads[i].town = spec.name
	for r: Dictionary in spec.get("reserved", []):
		if r.has("surface"):
			_l.areas.append(EstateLayout.area(r.points, r.surface))
	var first_outline := _l.outlines.size()
	var spots := {door = [], shopfront = [], kerb = []}
	for b: Dictionary in built:
		_l.outlines.append(b.outline)
		var lot: Dictionary = b.lot
		var normal: Vector2 = lot.normal
		var front: float = lot.line.width / 2.0 + lot.line.verge + lot.back
		var at: Vector2 = lot.kerb + normal * (lot.line.width / 2.0 + (front - lot.line.width / 2.0) / 2.0)
		var spot := {at = at, yaw = atan2(-normal.x, -normal.y)}
		spots.door.append(spot)
		if b.outline.has("shops"):
			spots.shopfront.append(spot)
		if lot.line.width >= 8.0:
			var travel := Vector2(normal.y, -normal.x)
			spots.kerb.append({at = lot.kerb + normal * (lot.line.width / 2.0 - 1.1), yaw = atan2(-travel.x, -travel.y)})
	return {name = spec.name, zone = _area, roads = Vector2i(first_road, _l.roads.size()), outlines = Vector2i(first_outline,
		_l.outlines.size()), core = core, streets = lines, spots = spots}


# --- Geometry ------------------------------------------------------------------------------------------------

## The biggest of `polys` (a hole is always smaller than the outline round it).
static func _largest(polys: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p in polys:
		if absf(_area_of(p)) > absf(_area_of(best)):
			best = p
	return best


static func _area_of(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return sum / 2.0


static func _bounds(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box


static func _rect_points(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## `points` (a convex outline) with each corner moved `by` metres in towards its middle.
static func _inset(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var middle := Vector2.ZERO
	for p in points:
		middle += p / points.size()
	var out := PackedVector2Array()
	for p in points:
		out.append(p + (middle - p).normalized() * by)
	return out


## How far the segment a-b comes to the polygon `points` (0 when it touches or runs inside).
static func _distance(points: PackedVector2Array, a: Vector2, b: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(a, points):
		return 0.0
	var best := INF
	for k in points.size():
		var close := Geometry2D.get_closest_points_between_segments(points[k], points[(k + 1) % points.size()], a, b)
		best = minf(best, close[0].distance_to(close[1]))
	return best


## The length of `pts`'s last two legs (its only one when it has one).
static func _tail(pts: PackedVector2Array) -> float:
	return _length(pts.slice(maxi(0, pts.size() - 3)))


static func _length(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for k in pts.size() - 1:
		sum += pts[k].distance_to(pts[k + 1])
	return sum


static func _cumulative(pts: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for k in pts.size() - 1:
		out.append(out[k] + pts[k].distance_to(pts[k + 1]))
	return out


## The point `along` metres down `line` (clamped to its ends).
static func _at(line: Dictionary, along: float) -> Vector2:
	var pts: PackedVector2Array = line.points
	var cum: PackedFloat32Array = line.along
	along = clampf(along, 0.0, cum[cum.size() - 1])
	var k := clampi(cum.bsearch(along) - 1, 0, pts.size() - 2)
	var span := cum[k + 1] - cum[k]
	return pts[k].lerp(pts[k + 1], (along - cum[k]) / span if span > 0.0 else 0.0)
