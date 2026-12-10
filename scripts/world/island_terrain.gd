class_name IslandTerrain
extends TerrainShape
## The island's ground (WorldMap): a base grid of heights STEP metres apart, built once from the map's
## shapes (the coasts, peaks, ridges, tables, valleys, rolling land) and read back bicubically, with the
## engine's noise over it, scaled by how rough each part of the island is. Pads and roads then work as
## on any TerrainShape. A grid lookup costs the same wherever you are, so baking a cell while streaming
## stays inside its budget however many shapes the map has.
##
## Shapes ({type, ...}, heights in metres), applied to the grid in the order given, each to the land the
## ones before it left:
##   peak     {at, height, radius | radii + rot, power}: a mountain, (1 - d / radius) ^ power added; with
##            `radii` (x, z before turning by `rot`) the mountain is an oval.
##   ridge    {points, height, width, power}: the same profile along a line, added.
##   rolling  {rect, height, scale}: gentle hills over `rect`, faded in over 200 m, added.
##   flat     {at, radii, rot, height, edge}: the land set to `height` inside the oval, easing back to its
##            own height over `edge` outside it: a table, a lake's basin, a salt pan, a marsh.
##   valley   {points, floor | floors, inner, outer}: the land carved down to the floor within `inner` of
##            the line, back to its own height at `outer`; nothing before the line's first point (a dam).
##            `floors` gives a floor per point (a river stepping down), lerped along each leg.
##   rough    {at, radius, amount}: the noise's share there (1 by default).
## Sharp shapes are worked out per 4 m post on top of the grid, as their edges are sharper than it:
##   plateau  {at, radius | radii + rot, height, edge}: flat on top, falling over `edge`: a mesa.
##   pit      {at, radius, depth, terrace}: a quarry: terraces `terrace` high down to `depth`.
##   crater   {at, radius, rim, rim_width, depth, lowest}: a bowl `depth` below the land inside `radius`,
##            a rim `rim` high round it falling away over `rim_width`; never below `lowest`.
##   canyon   {points, depth | depths, floor, top, lowest}: a gully `floor` wide at the bottom and `top` at
##            the brim, `depth` deep (`depths` gives one per point, lerped along each leg: a ford);
##            never below `lowest`.
## Corridors ({points, from, to, width}) grade the ground to a road climbing evenly from level `from`
## to `to` along the polyline, cutting with banks at 1 : BANK_RUN and filling at 1 : CORRIDOR_RUN: the engine's grading only
## cuts, so a serpentine up a face steeper than the road needs the ground shaped to it first.
## The coasts are polygons (the main island and its isles): the land falls to SEA_FLOOR over `shore`
## metres across each, shorter where a `shores` entry ({at, radius, width}) says so (cliffs, a quay),
## longer on beaches.

const STEP := 32.0
const SEA_FLOOR := -10.0
const LOWLAND := 2.0
## How far across the coast the land falls to the sea floor where no shore entry says otherwise.
const SHORE := 40.0
## Rolling hills' fade at the edge of their rect.
const ROLLING_FADE := 200.0
## Ground kept at a corridor's level either side of its road before the bank starts.
const CORRIDOR_VERGE := 3.0
## A corridor's fill runs out this many metres for each metre it raises the road: gentler than the
## engine's BANK_RUN (which its cuts keep), so a trunk road's tall fills ease into the land instead of
## standing as berms.
const CORRIDOR_RUN := 3.0
## The furthest a corridor's banks reach past its verge: a 40 m fill at 1 : CORRIDOR_RUN, an 80 m cut.
const CORRIDOR_REACH := 120.0
## The engine's banks beside a graded road reach no further than this past its verge (_with_roads).
const ROAD_BANK_MOST := 24.0
## Corridors and coast segments are filed by cells this size, so a post looks only at those near it.
const INDEX_CELL := 256.0
## coast_distance is exact within this many metres of a coast; further off it reads +-COAST_NEAR.
const COAST_NEAR := 256.0
## Shore entries only matter this close to a coast (wider than the widest beach).
const SHORE_LOOK := 120.0
## The sea's surface (WorldMap.SEA_LEVEL): pads never fill the sea's bed below it.
const SEA_LEVEL := -2.0

var _n := 0
var _base := PackedFloat32Array()
var _rough := PackedFloat32Array()
## The coast polygons, their boxes, and every coast segment (a, b in turn) filed by INDEX_CELL cell.
var coasts: Array[PackedVector2Array] = []
var _coast_boxes: Array[Rect2] = []
var _segments := PackedVector2Array()
var _segment_cells := {}
## Plateaus, pits, craters and canyons: their edges are sharper than the grid, so each post works them out itself.
var _sharp: Array[Dictionary] = []
## Valleys carve plateaus too (a river leaving a raised lake cuts down through its table).
var _valleys: Array[Dictionary] = []
## Corridors with their lengths along the way and a bounding box, filed by INDEX_CELL cell.
var _corridors: Array[Dictionary] = []
var _corridor_cells := {}
## The pads by WorldCells cell, each filed under every cell its rect and margin reach (indices into `pads`, in
## order): TerrainShape scans every pad at every post, about 3 ms a pad for each cell baked, and the island's
## places each stand on a pad of their own.
var _pad_cells := {}


func _init(seed: int) -> void:
	super(seed)


## Builds the base grid over `size` from `shapes` inside `polygons` (the coasts); call before grade().
## TerrainShape.add_pad, filed in _pad_cells.
func add_pad(rect: Rect2, height: float, margin: float) -> void:
	super(rect, height, margin)
	var reach := rect.grow(margin)
	var lo := WorldCells.cell_of(reach.position)
	var hi := WorldCells.cell_of(reach.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			(_pad_cells.get_or_add(Vector2i(x, y), []) as Array).append(pads.size() - 1)


## TerrainShape._pad_at through _pad_cells.
func _pad_at(p: Vector2) -> Dictionary:
	for i: int in _pad_cells.get(WorldCells.cell_of(p), []):
		if (pads[i].rect as Rect2).has_point(p):
			return pads[i]
	return {}


func shape(size: Vector2, polygons: Array[PackedVector2Array], shapes: Array[Dictionary], shores: Array[Dictionary]) -> void:
	_index_coasts(polygons)
	for s: Dictionary in shapes:
		s.box = _box_of(s)
	_sharp.assign(shapes.filter(func(s: Dictionary) -> bool: return s.type in ["plateau", "pit", "crater", "canyon"]))
	_valleys.assign(shapes.filter(func(s: Dictionary) -> bool: return s.type == "valley"))
	var grid := shapes.filter(func(s: Dictionary) -> bool: return not s.type in ["plateau", "pit", "crater", "canyon", "rough"])
	var rough := shapes.filter(func(s: Dictionary) -> bool: return s.type == "rough")
	_n = ceili(maxf(size.x, size.y) / STEP) + 1
	_base.resize(_n * _n)
	_rough.resize(_n * _n)
	var rolling := FastNoiseLite.new()
	rolling.seed = 91
	rolling.frequency = 1.0 / 350.0
	rolling.fractal_octaves = 2
	for iz in _n:
		for ix in _n:
			var p := Vector2(ix, iz) * STEP
			_base[iz * _n + ix] = _land(p, grid, shores, rolling)
			_rough[iz * _n + ix] = _roughness(p, rough)


## Grades the ground along `points` (axis-aligned or not) for a road `width` wide climbing evenly from
## `from` to `to`, its banks reaching at most `reach` past the verge (less where the road lies near the
## ground, so fewer posts look at it). Returns the grade it climbs at.
func add_corridor(points: PackedVector2Array, from: float, to: float, width: float, reach := CORRIDOR_REACH) -> float:
	var along := PackedFloat32Array([0.0])
	var box := Rect2(points[0], Vector2.ZERO)
	for k in range(1, points.size()):
		along.append(along[k - 1] + points[k].distance_to(points[k - 1]))
		box = box.expand(points[k])
	box = box.grow(width / 2.0 + CORRIDOR_VERGE + reach)
	_corridors.append({points = points, along = along, from = from, to = to, half = width / 2.0, box = box, reach = reach})
	_file(_corridor_cells, box, _corridors.size() - 1)
	return absf(to - from) / along[-1]


## The level a corridor's road has at `p`'s nearest point, and how far `p` is from its line.
func _corridor_at(c: Dictionary, p: Vector2) -> Vector2:
	var hit := _along_line(p, c.points)
	var along: PackedFloat32Array = c.along
	var k := int(hit.y)
	var at := along[k] + (along[mini(k + 1, along.size() - 1)] - along[k]) * (hit.y - k)
	return Vector2(lerpf(c.from, c.to, at / along[-1]), hit.x)


## The base height at `p` (bicubic over the grid, then the sharp shapes), before noise and pads.
func base_at(p: Vector2) -> float:
	var h := _sample(_base, p)
	return h + _sharp_at(p, h)


## What the sharp shapes add or take away at `p`, over a grid height `h`.
func _sharp_at(p: Vector2, h: float) -> float:
	var add := 0.0
	for s: Dictionary in _sharp:
		if not (s.box as Rect2).has_point(p):
			continue
		match s.type:
			"plateau":
				var rise: float = s.height * (1.0 - smoothstep(0.0, s.edge, _outside(p, s)))
				add += rise * _uncarved(p) if rise > 0.0 else 0.0
			"pit":
				var d: float = p.distance_to(s.at)
				if d < s.radius:
					# Terraces stepping down to the floor towards the middle.
					var depth: float = s.depth * smoothstep(s.radius, s.radius * 0.35, d)
					add -= ceilf(depth / s.terrace - 0.15) * s.terrace
			"crater":
				var d: float = p.distance_to(s.at)
				var r: float = s.radius
				var dip: float = lerpf(-s.depth, s.rim, smoothstep(r * 0.55, r, d)) if d < r \
					else s.rim * (1.0 - smoothstep(r, r + s.rim_width, d))
				add += maxf(dip, s.lowest - h - add)
			"canyon":
				var hit := _along_line(p, s.points)
				var depth: float = s.get("depth", 0.0)
				if s.has("depths"):
					var depths: PackedFloat32Array = s.depths
					var k := int(hit.y)
					depth = lerpf(depths[k], depths[mini(k + 1, depths.size() - 1)], hit.y - k)
				var cut: float = depth * (1.0 - smoothstep(s.floor / 2.0, s.top / 2.0, hit.x))
				add -= clampf(cut, 0.0, maxf(h + add - s.lowest, 0.0))
	return add


## 0 on a valley's floor rising to 1 past its outer edge (and before its head); 1 away from valleys.
func _uncarved(p: Vector2) -> float:
	var f := 1.0
	for v: Dictionary in _valleys:
		var pts: PackedVector2Array = v.points
		if (v.box as Rect2).has_point(p) and (p - pts[0]).dot((pts[1] - pts[0]).normalized()) > 0.0:
			f = minf(f, smoothstep(v.inner, v.outer, _distance_to_line(p, pts)))
	return f


## Signed distance to the nearest coast: positive on land (inside any coast polygon). Exact within
## COAST_NEAR of a coast, +-COAST_NEAR further off.
func coast_distance(p: Vector2) -> float:
	var d := COAST_NEAR
	var list: PackedInt32Array = _segment_cells.get(_cell(p), PackedInt32Array())
	for i in list:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _segments[i * 2], _segments[i * 2 + 1])))
	for k in coasts.size():
		if _coast_boxes[k].has_point(p) and Geometry2D.is_point_in_polygon(p, coasts[k]):
			return d
	return -d


## TerrainShape's own ground with the base grid under its noise (instead of its ridges): pads and
## cuts as there. Overrides TerrainShape._ground.
func _ground(p: Vector2, with_cuts: bool) -> float:
	var h := base_at(p) + _noise.get_noise_2dv(p) * NOISE_AMPLITUDE * _sample_linear(_rough, p)
	if with_cuts:
		for c: Dictionary in cuts:
			var d: float = _distance_to_line(p, c.points) - c.width / 2.0
			if d < CUT_BANK:
				h = lerpf(-c.depth, h, smoothstep(0.0, CUT_BANK, d)) if d > 0.0 else -c.depth
	h = _corridors_over(p, h)
	# A pad's margin eases the land to it, but leaves the sea's bed alone: a town on the shore ends in a
	# quay wall, not a ramp into shallows.
	for i: int in _pad_cells.get(WorldCells.cell_of(p), []):
		var pad: Dictionary = pads[i]
		var r: Rect2 = pad.rect
		var d := p.distance_to(p.clamp(r.position, r.end))
		if d < pad.margin and (d == 0.0 or h > SEA_LEVEL):
			h = lerpf(pad.height, h, smoothstep(0.0, pad.margin, d))
	return h


## `h` (the land at `p`) graded to the corridors reaching it. Where several reach (a serpentine's legs, a
## crossing), their levels blend, the nearest counting far more, so each road's own verge keeps its level
## and the ground between two legs runs smoothly from one to the other (no step where one takes over).
func _corridors_over(p: Vector2, h: float) -> float:
	var reach := 0.0
	var total := 0.0
	var sum := 0.0
	for i: int in _corridor_cells.get(_cell(p), PackedInt32Array()):
		var c: Dictionary = _corridors[i]
		if not (c.box as Rect2).has_point(p):
			continue
		var hit := _corridor_at(c, p)
		var flat: float = c.half + CORRIDOR_VERGE
		var bank := clampf(absf(h - hit.x) * (CORRIDOR_RUN if h < hit.x else BANK_RUN), 6.0, c.reach)
		if hit.y >= flat + bank:
			continue
		var w := 1.0 - smoothstep(flat, flat + bank, hit.y)
		var e := (hit.y + 1.0) * (hit.y + 1.0)
		var k := w / (e * e)
		reach = maxf(reach, w)
		total += k
		sum += k * hit.x
	return h if total == 0.0 else lerpf(h, sum / total, reach)


## The engine's road banks (TerrainShape._with_roads), reaching at most ROAD_BANK_MOST past a road's verge.
## The engine measures a bank from each post's own height, so a hillside above a road would sag towards
## it over 1.5 times its height (a tarn's bank 100 m off, the Spire's summit over its serpentine); the
## corridors have already cut and filled the land beside the island's roads.
func _with_roads(p: Vector2, ground: float, roads: PackedInt32Array) -> float:
	var reach := 0.0
	var total := 0.0
	var sum := 0.0
	for i in roads:
		var r: Dictionary = _roads[i]
		var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
		var d := p.distance_to(q)
		var off: float = d - r.width / 2.0 - ROAD_VERGE - GRID
		var here := _level_along(r, q)
		var blend := clampf(absf(ground - here) * BANK_RUN, ROAD_BLEND, ROAD_BANK_MOST)
		var w := 1.0 if off <= 0.0 else 1.0 - minf(off / blend, 1.0)
		if w <= 0.0:
			continue
		reach = maxf(reach, w)
		var k := w / ((d + 1.0) * (d + 1.0))
		total += k
		sum += k * here
	return ground if total == 0.0 else lerpf(ground, sum / total, reach)


func _land(p: Vector2, shapes: Array, shores: Array[Dictionary], rolling: FastNoiseLite) -> float:
	var h := LOWLAND
	for s: Dictionary in shapes:
		if not (s.box as Rect2).has_point(p):
			continue
		match s.type:
			"peak":
				var t := _norm(p, s)
				if t < 1.0:
					h += s.height * pow(1.0 - t, s.power)
			"ridge":
				var t: float = _distance_to_line(p, s.points) / s.width
				if t < 1.0:
					h += s.height * pow(1.0 - t, s.power)
			"rolling":
				var r: Rect2 = s.rect
				var inside := minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))
				if inside > 0.0:
					h += s.height * (0.5 + 0.5 * rolling.get_noise_2dv(p / s.scale)) * smoothstep(0.0, ROLLING_FADE, inside)
			"flat":
				h = lerpf(s.height, h, smoothstep(0.0, s.edge, _outside(p, s)))
			"valley":
				var pts: PackedVector2Array = s.points
				if (p - pts[0]).dot((pts[1] - pts[0]).normalized()) > 0.0:
					var hit := _along_line(p, pts)
					var floor_at: float = s.get("floor", 0.0)
					if s.has("floors"):
						var floors: PackedFloat32Array = s.floors
						var k := int(hit.y)
						floor_at = lerpf(floors[k], floors[mini(k + 1, floors.size() - 1)], hit.y - k)
					if h > floor_at:
						h = lerpf(floor_at, h, smoothstep(s.inner, s.outer, hit.x))
	var c := coast_distance(p)
	var width := SHORE
	if c > -SHORE_LOOK and c < SHORE_LOOK:
		for shore: Dictionary in shores:
			if p.distance_to(shore.at) < shore.radius:
				width = shore.width
	var t := clampf((c + width * 0.3) / width, 0.0, 1.0)
	return lerpf(SEA_FLOOR, h, smoothstep(0.0, 1.0, t))


func _roughness(p: Vector2, shapes: Array) -> float:
	var r := 1.0
	for s: Dictionary in shapes:
		var d: float = p.distance_to(s.at)
		if d < s.radius:
			r = lerpf(s.amount, r, smoothstep(s.radius * 0.5, s.radius, d))
	return r


## Where `p` lies in a round or oval shape ({at, radius} or {at, radii, rot}): 0 at its middle, 1 on
## its edge.
static func _norm(p: Vector2, s: Dictionary) -> float:
	var q: Vector2 = p - s.at
	if s.has("radius"):
		return q.length() / s.radius
	return (q.rotated(-s.get("rot", 0.0)) / (s.radii as Vector2)).length()


## How far `p` lies outside a round or oval shape; negative inside. For an oval it is the distance
## scaled along the ray from its middle, close enough near its edge.
static func _outside(p: Vector2, s: Dictionary) -> float:
	var r := _norm(p, s)
	var d: float = (p - s.at).length()
	return (r - 1.0) * (d / r if r > 0.001 else (s.radius if s.has("radius") else minf(s.radii.x, s.radii.y)))


## The box a shape reaches, for skipping it cheaply where it cannot touch a post.
static func _box_of(s: Dictionary) -> Rect2:
	if s.has("points"):
		var pts: PackedVector2Array = s.points
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			box = box.expand(q)
		var reach: float = s.get("width", 0.0) + s.get("outer", 0.0) + s.get("top", 0.0)
		return box.grow(reach + STEP)
	if s.has("rect"):
		return s.rect
	if not s.has("at"):
		return Rect2(-1e6, -1e6, 2e6, 2e6)
	var r: float = s.radius if s.has("radius") else maxf(s.radii.x, s.radii.y)
	r += s.get("edge", 0.0) + s.get("rim_width", 0.0)
	return Rect2(s.at - Vector2(r, r), Vector2(r, r) * 2.0).grow(STEP)


## The distance from `p` to the polyline `pts`, and where along it the nearest point is: x the
## distance, y the leg index plus the fraction along that leg.
static func _along_line(p: Vector2, pts: PackedVector2Array) -> Vector2:
	var best := INF
	var at := 0.0
	for k in pts.size() - 1:
		var leg := pts[k + 1] - pts[k]
		var f := clampf((p - pts[k]).dot(leg) / maxf(leg.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(pts[k] + leg * f)
		if d < best:
			best = d
			at = k + f
	return Vector2(best, at)


func _index_coasts(polygons: Array[PackedVector2Array]) -> void:
	coasts = polygons
	for poly in polygons:
		var box := Rect2(poly[0], Vector2.ZERO)
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			box = box.expand(a)
			_segments.append(a)
			_segments.append(b)
			_file(_segment_cells, Rect2(a, Vector2.ZERO).expand(b).grow(COAST_NEAR), _segments.size() / 2 - 1)
		_coast_boxes.append(box)


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / INDEX_CELL).floor())


## Files `index` under every INDEX_CELL cell `box` touches.
static func _file(cells: Dictionary, box: Rect2, index: int) -> void:
	var lo := _cell(box.position)
	var hi := _cell(box.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			if not cells.has(key):
				cells[key] = PackedInt32Array()
			var list: PackedInt32Array = cells[key]
			list.append(index)
			cells[key] = list


func _sample_linear(grid: PackedFloat32Array, p: Vector2) -> float:
	var g := (p / STEP).clamp(Vector2.ZERO, Vector2(_n - 1.001, _n - 1.001))
	var ix := floori(g.x)
	var iz := floori(g.y)
	var f := g - Vector2(ix, iz)
	var a := lerpf(grid[iz * _n + ix], grid[iz * _n + ix + 1], f.x)
	var b := lerpf(grid[(iz + 1) * _n + ix], grid[(iz + 1) * _n + ix + 1], f.x)
	return lerpf(a, b, f.y)


## Catmull-Rom over the 4 x 4 posts round `p`, clamped at the grid's edge. Unrolled: this runs for
## every post a streamed cell bakes.
func _sample(grid: PackedFloat32Array, p: Vector2) -> float:
	var gx := p.x / STEP
	var gz := p.y / STEP
	var ix := floori(gx)
	var iz := floori(gz)
	var fx := gx - ix
	var fz := gz - iz
	var top := _n - 1
	var x0 := clampi(ix - 1, 0, top)
	var x1 := clampi(ix, 0, top)
	var x2 := clampi(ix + 1, 0, top)
	var x3 := clampi(ix + 2, 0, top)
	var r0 := clampi(iz - 1, 0, top) * _n
	var r1 := clampi(iz, 0, top) * _n
	var r2 := clampi(iz + 1, 0, top) * _n
	var r3 := clampi(iz + 2, 0, top) * _n
	return _cubic(
		_cubic(grid[r0 + x0], grid[r0 + x1], grid[r0 + x2], grid[r0 + x3], fx),
		_cubic(grid[r1 + x0], grid[r1 + x1], grid[r1 + x2], grid[r1 + x3], fx),
		_cubic(grid[r2 + x0], grid[r2 + x1], grid[r2 + x2], grid[r2 + x3], fx),
		_cubic(grid[r3 + x0], grid[r3 + x1], grid[r3 + x2], grid[r3 + x3], fx), fz)


static func _cubic(a: float, b: float, c: float, d: float, t: float) -> float:
	return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)))
