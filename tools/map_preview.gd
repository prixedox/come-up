extends SceneTree
## Renders the island (WorldMap) from above to a PNG: height in colour with hill shading, the sea and
## waters, paved areas and lots, roads, buildings, pads, forests and fields, and a dot for each landmark (red),
## stunt ramp (orange), stash (yellow) and named spot (blue). For iterating on the map without the game.
##   godot --headless -s tools/map_preview.gd -- [out.png] [metres per pixel] [x,z,size: a square to show]

## The world point at the image's top left corner.
var origin := Vector2.ZERO

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/island.png"
	var mpp := float(args[1]) if args.size() > 1 else 4.0
	var t0 := Time.get_ticks_msec()
	var l := District.layout()
	print("layout built in %d ms" % (Time.get_ticks_msec() - t0))
	var err := l.validate()
	if err != "":
		print("VALIDATE: ", err)
	var t: TerrainShape = l.terrain
	var size := WorldMap.SIZE.x
	if args.size() > 2:
		var crop := args[2].split_floats(",")
		origin = Vector2(crop[0], crop[1])
		size = crop[2]
	var n := int(size / mpp)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	t0 = Time.get_ticks_msec()
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for y in n:
		for x in n:
			heights[y * n + x] = l.height_at(origin + Vector2(x + 0.5, y + 0.5) * mpp)
	print("heights in %d ms" % (Time.get_ticks_msec() - t0))
	for y in n:
		for x in n:
			var h := heights[y * n + x]
			var hx := heights[y * n + mini(x + 1, n - 1)] - heights[y * n + maxi(x - 1, 0)]
			var hy := heights[mini(y + 1, n - 1) * n + x] - heights[maxi(y - 1, 0) * n + x]
			var normal := Vector3(-hx, 2.0 * mpp, -hy).normalized()
			var shade := clampf(normal.dot(Vector3(-0.6, 0.7, -0.4).normalized()), 0.0, 1.0) * 0.7 + 0.35
			var p := origin + Vector2(x + 0.5, y + 0.5) * mpp
			var c: Color
			var water := t.water_level_at(p)
			if not is_nan(water) and h < water:
				c = Color("3d6f8e")
			elif h < WorldMap.SEA_LEVEL and (t as IslandTerrain).coast_distance(p) < 0.0:
				c = Color("2b5571").lerp(Color("4a86a6"), clampf((h + 10.0) / 8.0, 0, 1))
			else:
				c = _hypso(h).lerp(Color("c8763f"), WorldMap.dryness(p) * 0.7).lerp(Color("4a3d38"), WorldMap.ash(p) * 0.8)
				c = c.lerp(Color("e8552c"), WorldMap.lava(p)) * shade
			img.set_pixel(x, y, c)
	for f: Dictionary in l.fields:
		_rect(img, f.rect, mpp, Color("d8c25a") if f.crop == &"rapeseed" else Color("b9a46a"), 0.5)
	for f: Dictionary in l.forests:
		_rect(img, f.rect, mpp, Color("2f5a33"), 0.45)
	for pad: Dictionary in t.pads:
		_outline(img, pad.rect, mpp, Color("ffffff"))
	for a: Dictionary in l.areas:
		_rect(img, a.rect, mpp, Color("c8c2b4") if a.get("surface", &"") == &"concrete" else Color("a89a80"), 0.9)
	for lot: Rect2 in l.parking:
		_rect(img, lot, mpp, Color("9a9a9a"), 0.9)
	for road: Dictionary in l.roads:
		var c := Color("8a7a5c") if road.get("surface", &"asphalt") == &"gravel" else Color("202020")
		var w: float = maxf(road.width, mpp)
		var steps := ceili(road.from.distance_to(road.to) / mpp)
		for k in steps + 1:
			var p: Vector2 = road.from.lerp(road.to, float(k) / steps)
			_rect(img, Rect2(p - Vector2(w, w) / 2.0, Vector2(w, w)), mpp, c, 1.0)
	for path: Dictionary in l.paths:
		var steps := ceili(path.from.distance_to(path.to) / mpp)
		for k in steps + 1:
			var p: Vector2 = path.from.lerp(path.to, float(k) / steps)
			_rect(img, Rect2(p - Vector2(mpp, mpp) / 2.0, Vector2(mpp, mpp)), mpp, Color("e0d0a0"), 1.0)
	for o: Dictionary in l.outlines:
		var pts: PackedVector2Array = o.points
		var box := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			box = box.expand(p)
		_rect(img, box, mpp, Color("6b3b30"), 1.0, 1.0)
	print("outlines: ", l.outlines.size())
	for f: Dictionary in l.footprints():
		_rect(img, f.rect, mpp, Color("6b3b30"), 1.0)
	# Landmarks red, stunt ramps orange, stashes yellow, named spots blue: a dot each, 3 px at least.
	var dot := maxf(mpp * 3.0, 6.0)
	for m: Dictionary in IslandPlaces.landmarks:
		_rect(img, Rect2((m.at as Vector2) - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), mpp, Color("e2463c"), 1.0)
	for pr: Dictionary in l.props:
		if pr.kind == &"ramp":
			_rect(img, Rect2((pr.pos as Vector2) - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), mpp, Color("f08a24"), 1.0)
	for pk: Dictionary in l.pickups:
		_rect(img, Rect2((pk.pos as Vector2) - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), mpp, Color("f2e14e"), 1.0)
	for id: StringName in IslandPlaces.spots:
		_rect(img, Rect2((IslandPlaces.spots[id] as Vector2) - Vector2(dot, dot) / 4.0, Vector2(dot, dot) / 2.0), mpp, Color("2f6fd6"), 1.0)
	img.save_png(out)
	print("saved ", out)
	quit()


func _hypso(h: float) -> Color:
	var stops := [[-2.0, Color("e8d9a8")], [2.0, Color("9fbf72")], [15.0, Color("7fa65a")], [40.0, Color("8a9a58")],
		[80.0, Color("9a8a62")], [130.0, Color("8f8478")], [190.0, Color("c9c4bc")], [250.0, Color("ffffff")]]
	for i in stops.size() - 1:
		if h <= stops[i + 1][0]:
			return (stops[i][1] as Color).lerp(stops[i + 1][1], clampf((h - stops[i][0]) / (stops[i + 1][0] - stops[i][0]), 0, 1))
	return stops[-1][1]


func _rect(img: Image, r: Rect2, mpp: float, c: Color, alpha: float, min_px := 0.0) -> void:
	var a := ((r.position - origin) / mpp).floor()
	var b := ((r.end - origin) / mpp).ceil()
	if b.x - a.x < min_px: b.x = a.x + min_px
	if b.y - a.y < min_px: b.y = a.y + min_px
	for y in range(maxi(int(a.y), 0), mini(int(b.y), img.get_height())):
		for x in range(maxi(int(a.x), 0), mini(int(b.x), img.get_width())):
			img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, alpha))


func _outline(img: Image, r: Rect2, mpp: float, c: Color) -> void:
	var a := Vector2i((r.position - origin) / mpp)
	var b := Vector2i((r.end - origin) / mpp)
	for x in range(maxi(a.x, 0), mini(b.x, img.get_width())):
		for y: int in [a.y, b.y]:
			if y >= 0 and y < img.get_height():
				img.set_pixel(x, y, c)
	for y in range(maxi(a.y, 0), mini(b.y, img.get_height())):
		for x: int in [a.x, b.x]:
			if x >= 0 and x < img.get_width():
				img.set_pixel(x, y, c)
