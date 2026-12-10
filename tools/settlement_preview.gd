extends SceneTree
## Grows one settlement of each Settlement style on flat ground, each off a winding entry road, and saves a
## top-down PNG per style (roofs in their colours, streets, waters, the footprint), printing its counts, timing,
## dead ends, LaneGraph's verdict and validate's.
##   godot --headless -s tools/settlement_preview.gd -- [out dir] [metres per pixel] [style]

const SIZE := Vector2(1100, 1100)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0] if args.size() > 0 else "/tmp"
	var mpp := float(args[1]) if args.size() > 1 else 1.0
	var only := StringName(args[2]) if args.size() > 2 else &""
	for style: StringName in Settlement.STYLES:
		if only == &"" or only == style:
			_preview(style, "%s/settlement_%s.png" % [dir, style], mpp)
	quit()


func _preview(style: StringName, out: String, mpp: float) -> void:
	var l := EstateLayout.new()
	l.size = SIZE
	l.spawn = Vector3(20, 0, 20)
	var t := TerrainShape.new(7)
	var spec := spec_for(style, l, t)
	var t0 := Time.get_ticks_usec()
	var town := Settlement.grow(l, spec, t)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var graph := LaneGraph.from_layout(l)
	var r: Vector2i = town.roads
	print("%-8s %3d streets %4d legs %4d houses %3d doors %3d shops %3d kerbs  %6.1f ms  dead ends %d  connected %s  validate '%s'" % [
		style, town.streets.size(), r.y - r.x, town.outlines.y - town.outlines.x, town.spots.door.size(),
		town.spots.shopfront.size(), town.spots.kerb.size(), ms, _dead_ends(l), graph.is_strongly_connected(), l.validate()])
	_draw(l, t, spec, town, out, mpp)


## A spec for `style` round the middle of `l`, its entry road added to `l` and its waters to `t`.
static func spec_for(style: StringName, l: EstateLayout, t: TerrainShape) -> Dictionary:
	var c := SIZE / 2.0
	var road := WorldMap.bend(l, [Vector2(10, c.y + 40), c + Vector2(-250, -30), c + Vector2(150, 50), Vector2(SIZE.x - 10, c.y - 20)], 250.0)
	WorldMap.road(l, road, 8.0, &"pavement" if style != &"village" and style != &"villas" else &"grass")
	var on := c + Vector2(-60, -8)
	match style:
		&"harbour":
			return {name = "Harbour", seed = 2002, style = style, core = on, blobs = [[c, 260.0, 170.0, 0.2],
				[c + Vector2(110, 160), 140.0, 180.0, -0.4], [c + Vector2(-200, 120), 120.0, 140.0, 0.5], [c + Vector2(160, -140), 150.0, 95.0, -0.3]],
				seeds = [[on, -1.2], [on, 1.7], [c + Vector2(180, 30), -1.6], [c + Vector2(180, 30), 1.4]],
				reserved = [{points = _circle(c + Vector2(-230, -90), 55.0, 38.0)}, {points = _circle(on + Vector2(0, 40), 18.0, 12.0), surface = &"cobble"}]}
		&"desert":
			return {name = "Desert", seed = 3003, style = style, core = c, blobs = [[c + Vector2(-220, -150), 200.0, 130.0, 0.5],
				[c, 270.0, 160.0, 0.45], [c + Vector2(230, 150), 210.0, 150.0, 0.6], [c + Vector2(-60, 200), 140.0, 90.0, 0.1]],
				seeds = [[c + Vector2(-300, -200), 0.6], [on, 2.0], [c + Vector2(200, 60), -1.2], [c + Vector2(100, 40), 1.6]]}
		&"delta":
			var canal := PackedVector2Array([c + Vector2(-40, -420), c + Vector2(-10, -200), c + Vector2(40, 0), c + Vector2(20, 220), c + Vector2(70, 430)])
			t.add_water(canal, 14.0, 0.0)
			t.add_water(PackedVector2Array([c + Vector2(30, 120), c + Vector2(-150, 220), c + Vector2(-330, 260)]), 12.0, 0.0)
			return {name = "Delta", seed = 4004, style = style, core = on, blobs = [[c + Vector2(0, -80), 240.0, 200.0, 0.3],
				[c + Vector2(60, 150), 260.0, 170.0, -0.2], [c + Vector2(-180, 220), 180.0, 100.0, 0.15]],
				seeds = [[on, -1.4], [on, 1.6], [c + Vector2(200, 50), -1.7], [c + Vector2(200, 50), 1.3], [c + Vector2(-260, 10), 1.2]]}
		&"villas":
			var seeds: Array = []
			var blobs: Array = [[c, 110.0, 80.0, 0.0]]
			for f: Array in [[2.3, 380.0], [3.0, 280.0], [1.4, 380.0], [0.6, 250.0], [-1.0, 300.0], [-2.2, 260.0]]:
				blobs.append([c + Vector2(f[1] / 2.0, 0).rotated(f[0]), f[1] / 2.0 + 40.0, 80.0, f[0]])
				seeds.append([c + Vector2(30, 0).rotated(f[0]), f[0]])
			return {name = "Villas", seed = 5005, style = style, core = c, blobs = blobs, seeds = seeds}
		&"village":
			return {name = "Village", seed = 6006, style = style, core = on, blobs = [[c + Vector2(-60, 0), 190.0, 90.0, 0.05],
				[c + Vector2(60, 60), 90.0, 70.0, 0.4]], seeds = [[on, 1.5], [c + Vector2(40, 10), -1.7]]}
		_:
			return {name = "Quarter", seed = 7007, style = style, core = on, blobs = [[c, 300.0, 230.0, 0.3],
				[c + Vector2(200, -150), 180.0, 150.0, 0.0], [c + Vector2(-220, 160), 170.0, 140.0, 0.6]],
				seeds = [[on, -1.5], [on, 1.65], [c + Vector2(250, 60), -1.4], [c + Vector2(250, 60), 1.8], [c + Vector2(-330, -10), 1.5]],
				reserved = [{points = _circle(on + Vector2(30, -70), 45.0, 30.0), surface = &"cobble"}]}


static func _circle(at: Vector2, rx: float, rz: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24:
		out.append(at + Vector2(cos(TAU * i / 24.0) * rx, sin(TAU * i / 24.0) * rz))
	return out


## Road ends that touch no other road.
static func _dead_ends(l: EstateLayout) -> int:
	var count := 0
	for i in l.roads.size():
		for p: Vector2 in [l.roads[i].from, l.roads[i].to]:
			var touching := 0
			for j in l.near(&"roads", p, 0.5):
				if j != i and Geometry2D.get_closest_point_to_segment(p, l.roads[j].from, l.roads[j].to).distance_to(p) < 0.5:
					touching += 1
			count += 1 if touching == 0 else 0
	return count


func _draw(l: EstateLayout, t: TerrainShape, spec: Dictionary, town: Dictionary, out: String, mpp: float) -> void:
	var img := Image.create(int(SIZE.x / mpp), int(SIZE.y / mpp), false, Image.FORMAT_RGB8)
	img.fill(Color("b7c08f"))
	_fill(img, town.zone, Color("d8cfb8"), mpp)
	# Reserved ground without paving (a harbour basin here) in water blue.
	for r: Dictionary in spec.get("reserved", []):
		if not r.has("surface"):
			_fill(img, r.points, Color("5fa6c6"), mpp)
	for w: Dictionary in t.waters:
		for k in w.points.size() - 1:
			_fill(img, EstateLayout.segment_corners({from = w.points[k], to = w.points[k + 1], width = w.width}), Color("5fa6c6"), mpp)
	for a: Dictionary in l.areas:
		_fill(img, a.points, Color("a9a194"), mpp)
	for r: Dictionary in l.roads:
		_fill(img, EstateLayout.segment_corners(r, GroundBuilder.verge_width(r)), Color("c9c2b4"), mpp)
	for r: Dictionary in l.roads:
		_fill(img, EstateLayout.segment_corners(r), Color("55524c"), mpp)
	for o: Dictionary in l.outlines:
		_fill(img, o.points, o.get("roof_colour", Color("8e4a36")), mpp)
		var pts: PackedVector2Array = o.points
		for k in pts.size():
			_line(img, pts[k], pts[(k + 1) % pts.size()], Color("3a2e26"), mpp)
		if o.has("arcade"):
			_line(img, pts[0], pts[1], Color("ffd75e"), mpp)
	img.save_png(out)
	print("saved ", out)


## Fills `pts` (any simple polygon) row by row.
static func _fill(img: Image, pts: PackedVector2Array, c: Color, mpp: float) -> void:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	for y in range(maxi(0, floori(box.position.y / mpp)), mini(img.get_height(), ceili(box.end.y / mpp))):
		var yc := (y + 0.5) * mpp
		var xs: Array[float] = []
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			if (a.y <= yc) != (b.y <= yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			for x in range(maxi(0, roundi(xs[k] / mpp)), mini(img.get_width(), roundi(xs[k + 1] / mpp))):
				img.set_pixel(x, y, c)


static func _line(img: Image, a: Vector2, b: Vector2, c: Color, mpp: float) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) / mpp))
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps) / mpp
		if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
			img.set_pixel(int(p.x), int(p.y), c)
