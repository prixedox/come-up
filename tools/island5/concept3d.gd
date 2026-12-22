extends "res://tools/island5/concept3.gd"
## The concept island (concept3.gd) as the simplest 3D map: the concept's own paint (no labels) on terrain from its
## own height field, the sea round it, and a box for every house the concept draws. Renders views as PNGs.
##   tools/island5/play.sh            (walk it; see the README in this folder)
##   godot --rendering-driver opengl3 --path . -s tools/island5/concept3d.gd   (render the views to out/)
## Metres: concept units * K; the map is 5120 m square, x east, z south.

const GRID := 4.0          # paint pixels per terrain step (about 9.3 m)
const SEA_FLOOR := -6.0
const OUT := "res://tools/island5/out/"

var houses: Array = []     # [centre_m: Vector2, dir: Vector2, half_m: Vector2, colour: Color, zone: String]
var fits: Array = []       # per house, from _boxes: [lowest corner ground, highest corner ground, floors]
const KIT := "res://assets/kit/"
var _kit_cache := {}
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sea_mat: ShaderMaterial
var _windows: Array = []   # window ShaderMaterials, their glow set by _set_time
var _pools: MultiMeshInstance3D   # light pools under the street lamps, shown at dusk and night
var traffic: Array = []    # play mode: [kind, line index, sample, dir, speed, colour] for traffic.gd
var recording := true      # first paint pass records houses and streets; the game-map pass only draws
var full := false          # game-map pass: labels, icons and grid drawn as in concept3.gd

## Crime-empire pass (2026-12-11): three more City districts, each a crew's ground, so the City has the poor and
## rich sides, the industrial back yard and the highway edge that turf wars and dealing need.
## [blobs, street seeds, options, zone, label at] as in concept3.gd's _city.
const NEW_DISTRICTS := [
	# The Projects: tower slabs in rows with wide gaps (car parks, courts), north of Eastside.
	[[[Vector2(2850, 2152), 115.0, 56.0, 0.05]], [[Vector2(2850, 2155), 0.05], [Vector2(2850, 2155), 3.19], [Vector2(2800, 2150), 1.62], [Vector2(2900, 2160), 4.76]],
		{"seg": 11.0, "turn": 0.02, "side_turn": 0.03, "steps": 20, "branch": 0.6, "skew": 0.05, "depth": 2, "max": 40, "gap": 12.0,
		"fill": 0.85, "setback": 5.0, "w": Vector2(16, 22), "d": Vector2(6, 8), "street_w": 2.4,
		"palette": ["8d8a86", "9a948c", "7f7d80", "a39d94"], "ground": "8f8c84", "edge": "5f5c56"}, "The Projects", Vector2(2800, 2140)],
	# Motel Row: motels, diners and car lots along Route 1 where it comes into the City.
	[[[Vector2(2330, 2100), 115.0, 30.0, 1.19]], [[Vector2(2330, 2100), 1.19], [Vector2(2330, 2100), 4.33]],
		{"seg": 8.0, "turn": 0.04, "side_turn": 0.1, "steps": 30, "branch": 0.5, "skew": 0.2, "depth": 1, "max": 30, "gap": 7.0,
		"fill": 0.85, "setback": 3.0, "w": Vector2(12, 18), "d": Vector2(4, 6), "street_w": 2.4, "pool": 0.3,
		"palette": ["e7b8a0", "9fd3c7", "f2d27a", "e88a8a", "c9b8e8"], "ground": "c9bfa6", "edge": "8f8670"}, "Motel Row", Vector2(2280, 2120)],
	# Canal Yards: warehouses, scrap and lock-ups between Riverbend and Route 2, the Vargas' back door to Marshport.
	[[[Vector2(2215, 2540), 62.0, 72.0, 0.2]], [[Vector2(2215, 2540), 0.2], [Vector2(2215, 2540), 1.77], [Vector2(2215, 2540), 3.34]],
		{"seg": 10.0, "turn": 0.03, "side_turn": 0.04, "steps": 20, "branch": 0.6, "skew": 0.05, "depth": 2, "max": 50, "gap": 9.0,
		"fill": 0.9, "setback": 3.0, "w": Vector2(11, 18), "d": Vector2(8, 12), "street_w": 2.4,
		"palette": ["7a6a5c", "6c7378", "8a5a48", "5e6a5a"], "ground": "8e8a80", "edge": "5c5a54"}, "Canal Yards", Vector2(2200, 2540)],
]
## Roads tying the new districts in.
const NEW_ROADS := [[Vector2(2790, 2232), Vector2(2800, 2160), Vector2(2812, 2088)], [Vector2(2300, 2600), Vector2(2222, 2560), Vector2(2172, 2420)]]
## Turf the new districts add to concept3.gd's CREWS.
const TURF_ADD := {"the Kings": ["The Projects"], "the Varga family": ["Canal Yards"], "Dust Riders": ["Motel Row"]}
var zone_now := ""
var streets_px: Array = []   # [polyline px, width px]


func _initialize() -> void:
	font = ThemeDB.fallback_font
	layer = "map"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	rng.seed = 11
	# 1. The concept's paint, as in concept3.gd, while its houses are recorded.
	var vp := SubViewport.new()
	vp.size = Vector2i(W + int(SIDE), H + int(TOP))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)
	var c := Control.new()
	c.size = Vector2(vp.size)
	vp.add_child(c)
	c.draw.connect(_paint.bind(c))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var paint := vp.get_texture().get_image().get_region(Rect2i(0, int(TOP), W, H))
	paint.save_png(OUT + "paint.png")
	vp.queue_free()
	print("houses: %d" % houses.size())
	# The game map (play mode's M): the same paint with concept3.gd's game layer, icons and labels.
	var game_map := paint
	if "play" in OS.get_cmdline_user_args():
		recording = false
		full = true
		layer = "game"
		rng.seed = 11
		var gv := SubViewport.new()
		gv.size = Vector2i(W + int(SIDE), H + int(TOP))
		gv.render_target_update_mode = SubViewport.UPDATE_ONCE
		root.add_child(gv)
		var gc := Control.new()
		gc.size = Vector2(gv.size)
		gv.add_child(gc)
		gc.draw.connect(_paint.bind(gc))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		game_map = gv.get_texture().get_image().get_region(Rect2i(0, int(TOP), W, H))
		game_map.save_png(OUT + "game_map.png")
		gv.queue_free()
		if "paintonly" in OS.get_cmdline_user_args():
			print("zones: ", zone_counts())
			quit()
			return
		recording = true
		full = false
		layer = "map"
	# 2. The 3D island.
	var world := Node3D.new()
	root.add_child(world)
	var heights := _heights()
	_ease_towns(heights)
	var spans := _road_beds(heights)
	_refill_lakes(heights)
	_storm_drain(heights)
	print("bridge spans: %d" % spans.size())
	world.add_child(_terrain(heights, paint))
	world.add_child(_sea(paint))
	world.add_child(_lakes(heights))
	# Play mode (-- play): a walker and a map; houses and trees in tiles that switch off with distance.
	var play := "play" in OS.get_cmdline_user_args()
	if "export" in OS.get_cmdline_user_args():
		_boxes(heights).free()
		# Not the crime layer: its spot blocks are the concept's markers; the game marks its own places.
		var extras: Array = [_structures(heights), _landmarks(heights)]
		for e: Node3D in extras:
			world.add_child(e)
		_export_extras(extras)
		_export(heights, {buildings = _buildings(), trees = _trees(heights, paint), props = _props(heights), cars = _cars(heights, true)})
		quit()
		return
	var boxes := _boxes(heights)
	var structures := _structures(heights)
	var trees := _trees(heights, paint)
	var town := _buildings()
	if play:
		for b: MultiMeshInstance3D in town.get_children():
			var tall := b.name.begins_with("tower") or b.name.begins_with("apartment") or b.name.begins_with("church")
			world.add_child(_tiles(b, 500.0, 3500.0 if tall else 1300.0))
		town.free()
		world.add_child(_house_bodies(boxes.multimesh))
		structures.create_trimesh_collision()
		world.add_child(_ground_body(heights))
		for t: MultiMeshInstance3D in trees.get_children():
			world.add_child(_tiles(t, 300.0, 800.0))
		trees.free()
		boxes.free()
	else:
		world.add_child(town)
		boxes.free()
		world.add_child(trees)
	world.add_child(structures)
	world.add_child(_ribbons(heights))
	world.add_child(_landmarks(heights))
	world.add_child(_crime(heights))
	world.add_child(_dirt(heights))
	var cars := _cars(heights, play)
	var props := _props(heights)
	world.add_child(_pools)
	if play:
		world.add_child(_mm_bodies(cars))
		world.add_child(_traffic(heights))
		for cm: MultiMeshInstance3D in cars.get_children():
			world.add_child(_tiles(cm, 300.0, 700.0))
		cars.free()
		for pm in props.get_children():
			if pm is MultiMeshInstance3D:
				world.add_child(_tiles(pm, 300.0, 650.0))
		for pm in props.get_children():
			if not pm is MultiMeshInstance3D:
				pm.reparent(world)
		props.free()
	else:
		world.add_child(cars)
		world.add_child(props)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 400.0 if play else 3000.0
	world.add_child(_sun)
	var env := WorldEnvironment.new()
	_env = Environment.new()
	env.environment = _env
	_sky = ProceduralSkyMaterial.new()
	_env.sky = Sky.new()
	_env.sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 1.6
	_env.fog_enabled = true
	_fog_base = 0.00022 if play else 0.00012
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_hdr_threshold = 1.0
	world.add_child(env)
	_set_time(0)
	# 3. Views: [name, camera position, look at, orthographic size or 0].
	var views := [
		["top", Vector3(2560, 3000, 2560), Vector3(2560, 0, 2559), 5200.0],
		["overview", Vector3(3900, 2300, 6900), Vector3(2560, 0, 2500), 0.0],
		["city", Vector3(4500, 420, 4950), Vector3(4320, 0, 4250), 0.0],
		["gullhaven", Vector3(1900, 380, 1450), Vector3(1650, 60, 720), 0.0],
		["mirage", Vector3(1900, 360, 3900), Vector3(1650, 20, 3230), 0.0],
		["marshport", Vector3(3400, 360, 5200), Vector3(3200, 0, 4500), 0.0],
		["highcliff", Vector3(4700, 480, 2550), Vector3(4450, 80, 1800), 0.0],
		# Driver's eye on Route 1: [name, concept point to start near, samples ahead (negative: drive the other way)].
		["drive_fjord", Vector2(1000, 260), -25, -1.0],
		["drive_city", Vector2(1900, 2310), 25, -1.0],
		["drive_mirage", Vector2(800, 2100), 18, -1.0],
		["drive_spire", Vector2(1600, 620), -18, -1.0],
	]
	if play:
		var me: CharacterBody3D = load("res://tools/island5/player.gd").new()
		me.map_image = game_map
		me.on_time = func() -> void: _set_time((_time_now + 1) % 3)
		me.metres_per_px = K / S
		me.ground = func(x: float, z: float) -> float: return maxf(_height_at(heights, Vector2(x, z)), 0.0)
		var start: Vector2 = SPOTS["start"][0] * K + Vector2(0, 30)
		me.position = Vector3(start.x, _height_at(heights, start) + 3.0, start.y)
		world.add_child(me)
		root.get_window().size = Vector2i(1600, 900)
		root.get_window().title = "Come Up concept (test walk)"
		if "shot" in OS.get_cmdline_user_args():   # self-check: street view and the map, then quit
			for i in 90:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png(OUT + "play_walk.png")
			me.flying = true
			for shot: Array in [["air_city", Vector3(3300, 700, 4800), Vector3(4300, 0, 3900)],
					["air_west", Vector3(4300, 450, 3100), Vector3(3700, 0, 4100)],
					["drain", Vector2(2330, 2420), Vector2(2335, 2560)], ["drain_air", Vector3(3960, 90, 4150), Vector3(3870, 0, 4060)],
					["projects", Vector3(4560, 160, 3420), Vector3(4740, 20, 3590)],
					["gull", Vector3(1480, 200, 980), Vector3(1683, 50, 733)], ["mirage_low", Vector3(1950, 90, 3400), Vector3(1800, 10, 3267)],
					["downtown", Vector3(4330, 60, 4170), Vector3(4220, 40, 4060)],
					["street", Vector2(2560, 2490), Vector2(2470, 2440)], ["woods", Vector3(700, 70, 2250), Vector3(520, 30, 2060)],
					["route1", Vector3(3900, 30, 3480), Vector3(3980, 15, 3700)]]:
				if shot[1] is Vector2:
					var a: Vector2 = shot[1] * K
					var b: Vector2 = shot[2] * K
					me.position = Vector3(a.x, _height_at(heights, a) + 1.0, a.y)
					me.cam.look_at(Vector3(b.x, _height_at(heights, b) + 2.0, b.y), Vector3.UP)
				else:
					me.position = shot[1]
					me.cam.look_at(shot[2], Vector3.UP)
				for i in 40:
					await process_frame
				root.get_viewport().get_texture().get_image().save_png(OUT + "play_%s.png" % shot[0])
			_set_time(2)
			for shot: Array in [["night_air", Vector3(3300, 700, 4800), Vector3(4300, 0, 3900)], ["night_street", Vector3(4266, 4, 4150), Vector3(4120, 10, 4065)],
					["dusk_route1", Vector3(3900, 30, 3480), Vector3(3980, 15, 3700)]]:
				if shot[0] == "dusk_route1":
					_set_time(1)
				me.position = shot[1]
				me.cam.look_at(shot[2], Vector3.UP)
				for i in 40:
					await process_frame
				root.get_viewport().get_texture().get_image().save_png(OUT + "play_%s.png" % shot[0])
			_set_time(0)
			me._map.visible = true
			for i in 10:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png(OUT + "play_map.png")
			print("fps: %d" % Engine.get_frames_per_second())
			quit()
		return
	var cam := Camera3D.new()
	cam.near = 4.0
	cam.far = 16000.0
	world.add_child(cam)
	root.get_viewport().size = Vector2i(1920, 1080)
	for v: Array in views:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL if v[3] > 0.0 else Camera3D.PROJECTION_PERSPECTIVE
		cam.near = 0.5 if v[3] < 0.0 else 4.0
		if v[3] > 0.0:
			cam.size = v[3]
			root.get_viewport().size = Vector2i(1600, 1600)
		else:
			cam.fov = 55.0
			root.get_viewport().size = Vector2i(1920, 1080)
		if v[3] < 0.0:
			var line: Array = heights.lines[0]
			var at: PackedVector2Array = line[0]
			var prof: PackedFloat32Array = line[1]
			var best := 0
			for i in at.size():
				if at[i].distance_to(v[1] * K) < at[best].distance_to(v[1] * K):
					best = i
			var ahead := clampi(best + int(v[2]), 0, at.size() - 1)
			cam.position = Vector3(at[best].x, prof[best] + 2.4, at[best].y)
			cam.look_at(Vector3(at[ahead].x, prof[ahead] + 2.0, at[ahead].y), Vector3.UP)
		else:
			cam.position = v[1]
			cam.look_at(v[2], Vector3.FORWARD if v[3] > 0.0 else Vector3.UP)
		cam.make_current()
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(OUT + "view_%s.png" % v[0])
		print("saved view_%s" % v[0])
	quit()


# --- What the paint leaves out: labels, legend, grid, icons. ------------------------------------------------------

func _labels(c: Control) -> void:
	if full:
		super(c)


func _side(_c: Control) -> void:
	pass


func _grid(c: Control) -> void:
	if full:
		super(c)


func _icons(c: Control) -> void:
	if full:
		super(c)


func _label(c: Control, text: String, at: Vector2, size: int, colour: Color, outline := 5) -> void:
	if full:
		super(c, text, at, size, colour, outline)


## The City as concept3.gd grows it, then the three crime-pass districts round its edge and their link roads.
func _city(c: Control) -> void:
	super(c)
	var taken := {}
	var avoid: Array = []
	for key: String in ["Downtown", "Old Town", "Eastside", "The Docks", "Crown Hills", "Southgate"]:
		if zones.has(key):
			avoid.append(zones[key])
	for line: Array in [ROUTE1, RAIL, STORM_DRAIN, ROUTE2] + ROADS + EXTRA_ROADS:
		_mark_line(taken, pts(line, false, 10), HASH, -1)
	for i in NEW_DISTRICTS.size():
		var d: Array = NEW_DISTRICTS[i]
		var o: Dictionary = d[2].duplicate()
		o["zone"] = d[3]
		var grown := _grow(c, 2001 + i * 17, d[0], d[1], o, Callable(), taken, avoid)
		if grown.has("area"):
			avoid.append(grown["area"])
		_label(c, d[3], P(d[4]), 13, col("fff3c4"), 4)
	for r: Array in NEW_ROADS:
		_stroke(c, pts(r, false, 8), "2f2f2f", "f2efe6", 3.0)


## concept3.gd's turf, plus the new districts' crews.
func _turf(c: Control) -> void:
	super(c)
	for crew: Array in CREWS:
		var tint := col(crew[1])
		for key: String in TURF_ADD.get(crew[0], []):
			if not zones.has(key):
				continue
			for poly in Geometry2D.offset_polygon(zones[key], 5.0):
				c.draw_colored_polygon(poly, Color(tint, 0.2))
				var rim := poly + PackedVector2Array([poly[0]])
				c.draw_polyline(rim, Color(0.1, 0.1, 0.1, 0.6), 6.5, true)
				_dashed(c, rim, tint, 4.0, 8.0)


## Pixel to metres.
func _m(px: Vector2) -> Vector2:
	return (px - Vector2(0, TOP)) / S * K


func _house(c: Control, centre: Vector2, dir: Vector2, half: Vector2, colour: Color) -> void:
	super(c, centre, dir, half, colour)
	if recording:
		houses.append([_m(centre), dir, half / S * K, colour, zone_now])


func _grow(c: Control, seed: int, blobs: Array, seeds: Array, o: Dictionary, under: Callable, taken: Dictionary, avoid: Array) -> Dictionary:
	zone_now = o.get("zone", "")
	var out := super(c, seed, blobs, seeds, o, under, taken, avoid)
	zone_now = ""
	var w: float = o.get("street_w", 2.5)
	for st: Array in out.get("streets", []) if recording else []:
		streets_px.append([st[0], w + 1.5 if st[1] == 0 else w, o.get("zone", "")])
	return out


func _village(c: Control, at: Vector2, n: int) -> void:
	# As concept3.gd's, recording each house.
	var r := RandomNumberGenerator.new()
	r.seed = int(at.x * 31 + at.y)
	var ang := r.randf() * TAU
	var a := P(at + Vector2(-35, 0).rotated(ang))
	var b := P(at + Vector2(35, 0).rotated(ang + r.randf_range(-0.5, 0.5)))
	c.draw_line(a, b, col("efe9dc"), 2.0)
	for k in n:
		var p := P(at + Vector2(r.randf_range(-32, 32), r.randf_range(-16, 16)).rotated(ang))
		var size := Vector2(r.randf_range(5, 7), r.randf_range(4, 6))
		var rect := Rect2(p - Vector2(3, 2.5), size)
		var colour := col("b9785e") if r.randf() < 0.6 else col("8a7a6a")
		c.draw_rect(rect, colour)
		c.draw_rect(rect, col("4a3a30"), false, 1.0)
		if recording:
			houses.append([_m(rect.get_center()), Vector2.RIGHT, size / 2.0 / S * K, colour, "village"])


# --- Terrain ---------------------------------------------------------------------------------------------------

## Heights per grid post, in metres: concept3.gd's relief field, with ridges on the massifs, shores that slope
## into shallow sea (steep only where the concept draws cliffs), the river, its gorge and the creeks dug in, and
## the lakes' beds below their water. Also each lake's water level.
func _heights() -> Dictionary:
	var n := int(W / GRID) + 1
	var step := GRID / S * K
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.0025
	noise.fractal_octaves = 3
	var ridged := FastNoiseLite.new()
	ridged.seed = 9
	ridged.frequency = 0.004
	ridged.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridged.fractal_octaves = 4
	var peaks: Array = []
	for m: Array in MOUNTAINS:
		var r := 0.0
		for q: Vector2 in m[0]:
			r = maxf(r, q.distance_to(m[1]))
		var ring := false
		for l: Array in LAKES:
			ring = ring or (l[0] as Vector2).distance_to(m[1]) < 80.0
		peaks.append([m[1], r, r * 0.8, ring])
	var land_polys: Array[PackedVector2Array] = [coast_px]
	for k: String in ISLES:
		if k != "monk":
			land_polys.append(pts(ISLES[k], true, 6))
	var land := PackedByteArray()
	land.resize(n * n)
	var base := PackedFloat32Array()
	base.resize(n * n)
	var lake_of := PackedInt32Array()
	lake_of.resize(n * n)
	lake_of.fill(-1)
	for j in n:
		for i in n:
			var px := Vector2(i * GRID, TOP + j * GRID)
			var on := false
			for poly in land_polys:
				if Geometry2D.is_point_in_polygon(px, poly):
					on = true
					break
			var u := (px - Vector2(0, TOP)) / S
			for li in LAKES.size():
				var l: Array = LAKES[li]
				var q := (u - (l[0] as Vector2)).rotated(-float(l[3]))
				if pow(q.x / float(l[1]), 2) + pow(q.y / float(l[2]), 2) <= 1.0:
					lake_of[j * n + i] = li
			land[j * n + i] = 1 if on else 0
			var h := 10.0 + noise.get_noise_2dv(u) * 22.0
			for pk: Array in peaks:
				var d := u.distance_to(pk[0]) / float(pk[1])
				if pk[3]:
					h += float(pk[2]) * exp(-pow(d - 0.8, 2) * 10.0)
				else:
					# A sharper summit than a dome, and ridges down its flanks.
					var dome := exp(-d * d * 2.2)
					var cone := pow(maxf(0.0, 1.0 - d * 0.8), 1.7)
					h += float(pk[2]) * (0.45 * dome + 0.55 * cone)
				if d < 1.3:
					var rid := 1.0 - absf(ridged.get_noise_2dv(u))
					# Rocky ridges on the big mountains; small hills stay gentle (villas and lanes on them).
					var rough := 0.12 if float(pk[1]) > 330.0 else 0.03
					h += float(pk[2]) * rough * rid * rid * clampf(1.3 - d, 0.0, 1.0)
			for m: Array in MESAS:
				h += 45.0 * clampf((float(m[1]) - u.distance_to(m[0])) / 12.0 + 0.5, 0.0, 1.0)
			var cd := u.distance_to(CRATER[0]) / float(CRATER[1])
			h += 35.0 * exp(-pow((cd - 1.0) * 4.0, 2)) - (30.0 if cd < 0.9 else 0.0)
			base[j * n + i] = maxf(h, 3.0)
	# Distances in metres: inland to the sea, offshore to the land, to cliffs, beaches, the river and creeks.
	var to_sea := _distance(n, func(k: int) -> bool: return land[k] == 0, step)
	var to_land := _distance(n, func(k: int) -> bool: return land[k] == 1, step)
	var to_cliff := _distance_to_lines(n, CLIFFS, step)
	var to_beach := _distance_to_lines(n, BEACHES, step)
	var to_river := _distance_to_lines(n, [RIVER], step)
	var to_gorge := _distance_to_lines(n, [RIVER.slice(1, 6)], step)
	var to_creek := _distance_to_lines(n, CREEKS, step)
	# Each lake's water: just under the lowest ground round its shore.
	var levels: Array[float] = []
	for li in LAKES.size():
		var lowest := INF
		for k in n * n:
			if lake_of[k] == li:
				continue
			# A shore post: next to a post of this lake.
			var i := k % n
			var j := k / n
			for nb: int in [k - 1, k + 1, k - n, k + n]:
				if nb >= 0 and nb < n * n and lake_of[nb] == li and land[k] == 1:
					lowest = minf(lowest, base[k])
		levels.append((lowest if lowest < INF else 10.0) - 1.0)
	var hts := PackedFloat32Array()
	hts.resize(n * n)
	for k in n * n:
		if land[k] == 0:
			# Shelving sea: shallow by the shore, deep further out.
			hts[k] = -minf(1.0 + to_land[k] * 0.07, 16.0)
			continue
		var h := base[k]
		# The shore: a long beach, a short bank, or a cliff face.
		var reach := 90.0
		var beach := 1.0 - smoothstep(60.0, 160.0, to_beach[k])
		var cliff := 1.0 - smoothstep(40.0, 120.0, to_cliff[k])
		reach = lerpf(reach, 220.0, beach)
		reach = lerpf(reach, 14.0 + 30.0 * absf(noise.get_noise_2d(k % n * 7.0, k / n * 7.0)), cliff)
		var shore := lerpf(1.0, 2.5, cliff)
		h = lerpf(shore, h, smoothstep(0.0, reach, to_sea[k]))
		# The river, its gorge and the creeks: channels with banks.
		var gorge := 1.0 - smoothstep(14.0, 60.0, to_gorge[k])
		h -= gorge * 22.0
		h -= (1.0 - smoothstep(10.0, 45.0, to_river[k])) * 5.0
		h -= (1.0 - smoothstep(4.0, 22.0, to_creek[k])) * 2.0
		if lake_of[k] >= 0:
			h = minf(h, levels[lake_of[k]] - 4.0)
		hts[k] = maxf(h, -3.0) if lake_of[k] < 0 else h
	return {n = n, h = hts, levels = levels, lake_of = lake_of, land = land, to_river = to_river}


## Towns are neither flat nor raw slope: under every settlement the ground eases towards a broad average of the
## hill (gentle grades a car can take) and steps down it in soft terraces, a few metres each, like a real hill town.
## Highcliff keeps more of its hill, in taller terraces, so its villas still look down on the City.
func _ease_towns(heights: Dictionary) -> void:
	var n: int = heights.n
	var step := GRID / S * K
	var h: PackedFloat32Array = heights.h
	var seeds := PackedByteArray()
	seeds.resize(n * n)
	for hs: Array in houses:
		var g: Vector2 = (hs[0] as Vector2) / step
		seeds[clampi(int(round(g.y)), 0, n - 1) * n + clampi(int(round(g.x)), 0, n - 1)] = 1
	var to_town := _distance(n, func(k: int) -> bool: return seeds[k] == 1, step)
	var broad := _blur(n, h, 10)
	var near := _blur(n, h, 3)
	var low := _blur(n, _min_filter(n, h, 16), 6)
	var highcliff := Vector2(2640, 1270) * K
	for k in n * n:
		var w := 1.0 - smoothstep(25.0, 110.0, to_town[k])
		if w <= 0.0 or h[k] < 0.5 or heights.lake_of[k] >= 0:
			continue
		var at := Vector2(k % n, k / n) * step
		var villas := 1.0 - smoothstep(250.0, 450.0, at.distance_to(highcliff))
		# The hill under a town keeps its sense of slope at about a third (Highcliff three quarters).
		var base := lerpf(broad[k], near[k], villas * 0.8)
		var floor_h := maxf(low[k], 1.5)
		var eased := floor_h + (base - floor_h) * lerpf(0.35, 0.75, villas)
		var terraced := _terrace(eased, lerpf(3.0, 6.0, villas))
		h[k] = lerpf(h[k], maxf(terraced, 1.2), w)


## Soft terraces: flat treads `rise` metres apart, joined by short ramps.
func _terrace(v: float, rise: float) -> float:
	var f := v / rise
	var lo := floorf(f)
	return (lo + smoothstep(0.65, 1.0, f - lo)) * rise


## Separable minimum filter of a grid field, radius in posts.
func _min_filter(n: int, src: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var a := src
	for axis in 2:
		var out := PackedFloat32Array()
		out.resize(n * n)
		for line in n:
			for t in n:
				var v := INF
				for u in range(maxi(0, t - radius), mini(n, t + radius + 1)):
					v = minf(v, a[line * n + u] if axis == 0 else a[u * n + line])
				out[line * n + t if axis == 0 else t * n + line] = v
		a = out
	return a


## Separable box blur (twice, so near-Gaussian) of a grid field, radius in posts.
func _blur(n: int, src: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var a := src.duplicate()
	for pass_i in 2:
		for axis in 2:
			var out := PackedFloat32Array()
			out.resize(n * n)
			for line in n:
				var sum := 0.0
				var count := 0
				for t in range(-radius, radius + 1):
					var tt := clampi(t, 0, n - 1)
					sum += a[line * n + tt] if axis == 0 else a[tt * n + line]
					count += 1
				for t in n:
					var k := line * n + t if axis == 0 else t * n + line
					out[k] = sum / count
					var add := clampi(t + radius + 1, 0, n - 1)
					var sub := clampi(t - radius, 0, n - 1)
					sum += (a[line * n + add] - a[line * n + sub]) if axis == 0 else (a[add * n + line] - a[sub * n + line])
			a = out
	return a


## Road beds: each road's height profile along its length is smoothed and held to a drivable grade, then the
## ground is cut or filled to it with a soft margin either side. Where a road crosses sea, a lake or the river it
## is not stamped: those stretches come back as bridge spans [from, to] in 3D (deck ends at road height).
func _road_beds(heights: Dictionary) -> Array:
	var n: int = heights.n
	var step := GRID / S * K
	var h: PackedFloat32Array = heights.h
	var best_d := PackedFloat32Array()
	best_d.resize(n * n)
	best_d.fill(1e9)
	var best_h := PackedFloat32Array()
	best_h.resize(n * n)
	var best_w := PackedFloat32Array()
	best_w.resize(n * n)
	var spans: Array = []
	var tunnels: Array = []
	var lines: Array = []
	var roads: Array = [[ROUTE1, 7.0, 0.12], [ROUTE2, 6.5, 0.12], [ROUTE2_N, 6.5, 0.12]]
	for r: Array in ROADS + EXTRA_ROADS + NEW_ROADS:
		roads.append([r, 4.5, 0.16])
	roads.append([RAIL, 3.0, 0.035, "rail"])
	for road: Array in roads:
		var line := PackedVector2Array()
		for p in pts(road[0], false, 10):
			line.append(_m(p))
		# Samples every 8 m.
		var at := PackedVector2Array()
		for i in line.size() - 1:
			var count := maxi(1, int(line[i].distance_to(line[i + 1]) / 8.0))
			for t in count:
				at.append(line[i].lerp(line[i + 1], float(t) / count))
		at.append(line[line.size() - 1])
		var m := at.size()
		var prof := PackedFloat32Array()
		prof.resize(m)
		var wet := PackedByteArray()
		wet.resize(m)
		for i in m:
			prof[i] = _height_at(heights, at[i])
			var g := Vector2i(clampi(int(round(at[i].x / step)), 0, n - 1), clampi(int(round(at[i].y / step)), 0, n - 1))
			var k := g.y * n + g.x
			wet[i] = 1 if (heights.land[k] == 0 or heights.lake_of[k] >= 0 or heights.to_river[k] < 16.0) else 0
		# Wet runs: the profile bridges them straight from bank to bank.
		var i0 := 0
		while i0 < m:
			if wet[i0] == 0:
				i0 += 1
				continue
			var i1 := i0
			while i1 < m and wet[i1] == 1:
				i1 += 1
			var a := maxi(i0 - 1, 0)
			var b := mini(i1, m - 1)
			for i in range(i0, i1):
				prof[i] = lerpf(maxf(prof[a], 2.5), maxf(prof[b], 2.5), float(i - a) / maxf(1.0, b - a))
			spans.append([Vector3(at[a].x, maxf(prof[a], 2.5), at[a].y), Vector3(at[b].x, maxf(prof[b], 2.5), at[b].y), road[1]])
			i0 = i1
		# Smooth over about 120 m, then hold the grade.
		for pass_i in 3:
			var sm := prof.duplicate()
			for i in m:
				var sum := 0.0
				var c := 0
				for t in range(maxi(0, i - 7), mini(m, i + 8)):
					sum += prof[t]
					c += 1
				sm[i] = sum / c
			prof = sm
		var grade: float = road[2] * 8.0
		for i in range(1, m):
			prof[i] = clampf(prof[i], prof[i - 1] - grade, prof[i - 1] + grade)
		for i in range(m - 2, -1, -1):
			prof[i] = clampf(prof[i], prof[i + 1] - grade, prof[i + 1] + grade)
		var half: float = road[1]
		var reach := half + 70.0
		var r_posts := int(ceil(reach / step))
		# Where the bed would cut more than 22 m under the hill, the road goes through it in a tunnel instead.
		var bored := PackedByteArray()
		bored.resize(m)
		for i in m:
			bored[i] = 1 if wet[i] == 0 and _height_at(heights, at[i]) - prof[i] > 22.0 else 0
		var t0 := 0
		while t0 < m:
			if bored[t0] == 0:
				t0 += 1
				continue
			var t1 := t0
			while t1 < m and bored[t1] == 1:
				t1 += 1
			if t1 - t0 >= 3:
				tunnels.append([Vector3(at[t0].x, prof[t0], at[t0].y), Vector3(at[t1 - 1].x, prof[t1 - 1], at[t1 - 1].y), road[1]])
			t0 = t1
		if road.size() > 3:
			heights.rail = [at, prof, wet, bored]
		lines.append([at, prof, road[1], wet, bored, road.size() > 3])
		for i in m:
			if wet[i] == 1 or bored[i] == 1:
				continue
			var gx := int(round(at[i].x / step))
			var gy := int(round(at[i].y / step))
			for dy in range(-r_posts, r_posts + 1):
				for dx in range(-r_posts, r_posts + 1):
					var x := gx + dx
					var y := gy + dy
					if x < 0 or y < 0 or x >= n or y >= n:
						continue
					var k := y * n + x
					var d := Vector2(x * step, y * step).distance_to(at[i])
					if d < best_d[k]:
						best_d[k] = d
						best_h[k] = prof[i]
						best_w[k] = half
	for k in n * n:
		if best_d[k] > 1e8 or heights.land[k] == 0 or heights.lake_of[k] >= 0:
			continue
		# Embankments and cuttings: the deeper the cut or fill, the wider its slope (about 1 in 2.5).
		var margin := clampf(absf(best_h[k] - h[k]) * 2.5, 12.0, 68.0)
		var t := 1.0 - smoothstep(best_w[k] + 2.0, best_w[k] + 2.0 + margin, best_d[k])
		h[k] = lerpf(h[k], best_h[k], t)
	# The concept's named crossings that no road line covers (causeways, the rail trestle) get their own spans.
	for b: Array in BRIDGES:
		var a2: Vector2 = (b[0] as Vector2) * K
		var z2: Vector2 = (b[1] as Vector2) * K
		var mid := (a2 + z2) / 2.0
		var covered := false
		for sp: Array in spans:
			if Vector2((sp[0].x + sp[1].x) / 2.0, (sp[0].z + sp[1].z) / 2.0).distance_to(mid) < 150.0:
				covered = true
		if not covered:
			var ya := maxf(_height_at(heights, a2), 3.0)
			var yz := maxf(_height_at(heights, z2), 3.0)
			if b[2] == "Gorge Trestle":
				ya = maxf(ya, yz)
				yz = ya
			spans.append([Vector3(a2.x, ya, a2.y), Vector3(z2.x, yz, z2.y), 4.0 if b[2] == "Gorge Trestle" else 5.0])
	heights.spans = spans
	heights.tunnels = tunnels
	heights.lines = lines
	print("tunnels: %d" % tunnels.size())
	return spans


## Lake water again after towns and roads moved the ground: just under the lowest shore, the bed below it.
func _refill_lakes(heights: Dictionary) -> void:
	var n: int = heights.n
	var h: PackedFloat32Array = heights.h
	var lake_of: PackedInt32Array = heights.lake_of
	var lowest: Array[float] = []
	for li in LAKES.size():
		lowest.append(INF)
	for k in n * n:
		if lake_of[k] >= 0 or heights.land[k] == 0:
			continue
		for nb: int in [k - 1, k + 1, k - n, k + n]:
			if nb >= 0 and nb < n * n and lake_of[nb] >= 0:
				lowest[lake_of[nb]] = minf(lowest[lake_of[nb]], h[k])
	for li in LAKES.size():
		heights.levels[li] = (lowest[li] if lowest[li] < INF else 10.0) - 0.6
	for k in n * n:
		if lake_of[k] >= 0:
			h[k] = minf(h[k], heights.levels[lake_of[k]] - 3.0)


## Chamfer distance (metres) from every grid post to the nearest post where `is_seed` holds.
func _distance(n: int, is_seed: Callable, step: float) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(n * n)
	for k in n * n:
		d[k] = 0.0 if is_seed.call(k) else 1e9
	return _chamfer(n, d, step)


## Chamfer distance (metres) from every grid post to the polylines (concept units), sampled every half step.
func _distance_to_lines(n: int, lines: Array, step: float) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(n * n)
	d.fill(1e9)
	for line: Array in lines:
		var smooth := pts(line, false, 10)
		for s in smooth.size() - 1:
			var a: Vector2 = smooth[s]
			var b: Vector2 = smooth[s + 1]
			var count := int(ceil(a.distance_to(b) / (GRID * 0.5))) + 1
			for t in count:
				var p := a.lerp(b, float(t) / count)
				var i := int(round(p.x / GRID))
				var j := int(round((p.y - TOP) / GRID))
				if i >= 0 and j >= 0 and i < n and j < n:
					d[j * n + i] = 0.0
	return _chamfer(n, d, step)


func _chamfer(n: int, d: PackedFloat32Array, step: float) -> PackedFloat32Array:
	var a := step
	var b := step * 1.4142
	for j in n:
		for i in n:
			var k := j * n + i
			var v := d[k]
			if i > 0: v = minf(v, d[k - 1] + a)
			if j > 0:
				v = minf(v, d[k - n] + a)
				if i > 0: v = minf(v, d[k - n - 1] + b)
				if i < n - 1: v = minf(v, d[k - n + 1] + b)
			d[k] = v
	for j in range(n - 1, -1, -1):
		for i in range(n - 1, -1, -1):
			var k := j * n + i
			var v := d[k]
			if i < n - 1: v = minf(v, d[k + 1] + a)
			if j < n - 1:
				v = minf(v, d[k + n] + a)
				if i < n - 1: v = minf(v, d[k + n + 1] + b)
				if i > 0: v = minf(v, d[k + n - 1] + b)
			d[k] = v
	return d


## Height in metres at a point in metres, bilinear over the grid.
func _height_at(heights: Dictionary, at: Vector2) -> float:
	var n: int = heights.n
	var step := GRID / S * K
	var g := at / step
	var i := clampi(int(g.x), 0, n - 2)
	var j := clampi(int(g.y), 0, n - 2)
	var fx := clampf(g.x - i, 0.0, 1.0)
	var fy := clampf(g.y - j, 0.0, 1.0)
	var h: PackedFloat32Array = heights.h
	var top := lerpf(h[j * n + i], h[j * n + i + 1], fx)
	var bottom := lerpf(h[(j + 1) * n + i], h[(j + 1) * n + i + 1], fx)
	return lerpf(top, bottom, fy)


func _terrain(heights: Dictionary, paint: Image) -> MeshInstance3D:
	var n: int = heights.n
	var h: PackedFloat32Array = heights.h
	var step := GRID / S * K
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	uvs.resize(n * n)
	for j in n:
		for i in n:
			verts[j * n + i] = Vector3(i * step, h[j * n + i], j * step)
			uvs[j * n + i] = Vector2(float(i) / (n - 1), float(j) / (n - 1))
	# Normals from the height grid, and a rock tint on faces steeper than about 35 degrees.
	var normals := PackedVector3Array()
	normals.resize(n * n)
	var tints := PackedColorArray()
	tints.resize(n * n)
	var rock := Color(0.66, 0.6, 0.54)
	for j in n:
		for i in n:
			var k := j * n + i
			var dx := (h[j * n + mini(i + 1, n - 1)] - h[j * n + maxi(i - 1, 0)]) / (2.0 * step)
			var dz := (h[mini(j + 1, n - 1) * n + i] - h[maxi(j - 1, 0) * n + i]) / (2.0 * step)
			normals[k] = Vector3(-dx, 1.0, -dz).normalized()
			var steep := smoothstep(0.6, 1.3, Vector2(dx, dz).length())
			tints[k] = Color.WHITE.lerp(rock, steep) if h[k] > 0.5 else Color.WHITE
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var uv2 := PackedVector2Array()
	uv2.resize(n * n)
	for k in n * n:
		uv2[k] = Vector2(verts[k].x, verts[k].z) / 12.0
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(paint)
	mat.albedo_color = Color(0.86, 0.86, 0.84)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.roughness = 1.0
	mat.vertex_color_use_as_albedo = true
	# Close up, a fine mottled grain over the paint so the ground reads as ground, not a blurred picture.
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	var gn := FastNoiseLite.new()
	gn.frequency = 0.03
	grain.noise = gn
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.78, 0.78, 0.76))
	ramp.set_color(1, Color(1.08, 1.08, 1.05))
	grain.color_ramp = ramp
	mat.detail_enabled = true
	mat.detail_uv_layout = BaseMaterial3D.DETAIL_UV_2
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_albedo = grain
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


## Roads you can actually drive on: an asphalt ribbon along every road bed with white edge lines and a dashed
## centre line (solid yellow on the two routes), and narrower lanes along every town street, on the ground.
func _ribbons(heights: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var asphalt := Color("3b3e44")
	var paint_w := Color("e9e6dc")
	var paint_y := Color("f0b43a")
	for li in heights.lines.size():
		var line: Array = heights.lines[li]
		if line[5]:
			continue
		var at: PackedVector2Array = line[0]
		var prof: PackedFloat32Array = line[1]
		var half: float = line[2]
		var skip := func(i: int) -> bool: return line[3][i] == 1 or line[4][i] == 1
		var ys := PackedFloat32Array()
		ys.resize(at.size())
		for i in at.size():
			ys[i] = maxf(prof[i], _height_at(heights, at[i])) + 0.3
		_strip(st, at, ys, skip, 0.0, half, asphalt, 0.0)
		for side: float in [-1.0, 1.0]:
			_strip(st, at, ys, skip, side * (half - 0.7), 0.18, paint_w, 0.03)
		_strip(st, at, ys, skip, 0.0, 0.15, paint_y if li < 3 else paint_w, 0.03, li >= 3)
	for street: Array in streets_px:
		var at := PackedVector2Array()
		var ys := PackedFloat32Array()
		var line: PackedVector2Array = street[0]
		for i in line.size() - 1:
			var a := _m(line[i])
			var b := _m(line[i + 1])
			var count := maxi(1, int(a.distance_to(b) / 5.0))
			for t in count:
				at.append(a.lerp(b, float(t) / count))
		at.append(_m(line[line.size() - 1]))
		for p in at:
			ys.append(_height_at(heights, p) + 0.25)
		var half: float = float(street[1]) / S * K * 0.5
		_strip(st, at, ys, func(_i: int) -> bool: return false, 0.0, half + 2.4, Color("a9a59b"), -0.08)
		_strip(st, at, ys, func(_i: int) -> bool: return false, 0.0, half, Color("4a4c51"), 0.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	print("ribbon verts: %d" % mi.mesh.surface_get_array_len(0))
	return mi


## One flat band along a sampled line: `offset` metres to the side of centre, `half` wide each way, `lift` above
## the road; dashed if asked (6 m on, 6 m off).
func _strip(st: SurfaceTool, at: PackedVector2Array, ys: PackedFloat32Array, skip: Callable, offset: float, half: float,
		colour: Color, lift: float, dashed := false) -> void:
	st.set_color(colour)
	for i in at.size() - 1:
		if skip.call(i) or skip.call(i + 1):
			continue
		if dashed and (i / 1) % 2 == 1:
			continue
		var d := (at[i + 1] - at[i]).normalized()
		var d0 := (at[i] - at[maxi(i - 1, 0)]).normalized() if i > 0 else d
		var n0 := (d0 + d).normalized().orthogonal()
		var d2 := (at[mini(i + 2, at.size() - 1)] - at[i + 1]).normalized()
		var n1 := (d + d2).normalized().orthogonal() if d2 != Vector2.ZERO else d.orthogonal()
		var a := at[i] + n0 * offset
		var b := at[i + 1] + n1 * offset
		var l0 := Vector3(a.x + n0.x * half, ys[i] + lift, a.y + n0.y * half)
		var r0 := Vector3(a.x - n0.x * half, ys[i] + lift, a.y - n0.y * half)
		var l1 := Vector3(b.x + n1.x * half, ys[i + 1] + lift, b.y + n1.y * half)
		var r1 := Vector3(b.x - n1.x * half, ys[i + 1] + lift, b.y - n1.y * half)
		for v: Vector3 in [l0, r0, l1, r0, r1, l1]:
			st.add_vertex(v)


## Builds boxes into one mesh: each [centre, size, basis, colour].
func _box_mesh(parts: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for part: Array in parts:
		var c: Vector3 = part[0]
		var half: Vector3 = (part[1] as Vector3) / 2.0
		var b: Basis = part[2]
		st.set_color(part[3])
		for f: Array in faces:
			var nrm: Vector3 = f[0]
			var u: Vector3 = f[1]
			var v: Vector3 = f[2]
			var q := []
			for s2: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				q.append(c + b * ((nrm + u * s2.y + v * s2.x) * half))
			st.set_normal((b * nrm).normalized())
			for t: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[t])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## A box from a to b (centre line), `w` wide and `t` thick.
func _beam(a: Vector3, b: Vector3, w: float, t: float, colour: Color) -> Array:
	var d := b - a
	var flat := Vector3(d.x, 0, d.z).normalized()
	var x := flat.cross(Vector3.UP).normalized()
	var z := d.normalized()
	var y := z.cross(x).normalized()
	return [(a + b) / 2.0, Vector3(w, t, d.length()), Basis(x, y, z), colour]


## Bridges where roads cross water (deck, piers; long ones get towers and cables), and portals where roads go
## into the hills.
func _structures(heights: Dictionary) -> MeshInstance3D:
	var parts: Array = []
	var deck := Color("3d3f44")
	var concrete := Color("c9c2b0")
	var steel := Color("c0503c")
	for span: Array in heights.spans:
		var a: Vector3 = span[0]
		var b: Vector3 = span[1]
		var half: float = span[2]
		var length := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var rise := clampf(length * 0.05, 0.0, 16.0)
		var segs := maxi(2, int(length / 20.0))
		var prev := a
		for i in range(1, segs + 1):
			var t := float(i) / segs
			var p := a.lerp(b, t) + Vector3.UP * rise * sin(PI * t)
			parts.append(_beam(prev + Vector3.UP * 0.3, p + Vector3.UP * 0.3, half * 2.0 + 2.0, 1.4, deck))
			for side: float in [-1.0, 1.0]:
				var off := (p - prev).cross(Vector3.UP).normalized() * side * (half + 0.8)
				parts.append(_beam(prev + off + Vector3.UP * 1.5, p + off + Vector3.UP * 1.5, 0.4, 1.0, concrete))
			if i % 3 == 0 and i < segs:
				parts.append([Vector3(p.x, (p.y - 12.0) / 2.0, p.z), Vector3(3.0, p.y + 12.0, 3.0), Basis(), concrete])
			prev = p
		if length > 240.0:
			for t: float in [0.25, 0.75]:
				var p := a.lerp(b, t) + Vector3.UP * rise * sin(PI * t)
				for side: float in [-1.0, 1.0]:
					var off := (b - a).cross(Vector3.UP).normalized() * side * (half + 1.5)
					parts.append([p + off + Vector3.UP * 20.0, Vector3(2.5, 40.0 + 12.0, 2.5), Basis(), steel])
			for side: float in [-1.0, 1.0]:
				var off := (b - a).cross(Vector3.UP).normalized() * side * (half + 1.5)
				var tops := [a + Vector3.UP * 2.0, a.lerp(b, 0.25) + Vector3.UP * (rise * sin(PI * 0.25) + 42.0),
					a.lerp(b, 0.5) + Vector3.UP * (rise + 6.0), a.lerp(b, 0.75) + Vector3.UP * (rise * sin(PI * 0.75) + 42.0), b + Vector3.UP * 2.0]
				for i in tops.size() - 1:
					parts.append(_beam(tops[i] + off, tops[i + 1] + off, 0.6, 0.6, steel))
	for tun: Array in heights.tunnels:
		var ends := [[tun[0], tun[1]], [tun[1], tun[0]]]
		for e: Array in ends:
			var at: Vector3 = e[0]
			var other: Vector3 = e[1]
			var dir := Vector3(other.x - at.x, 0, other.z - at.z).normalized()
			var x := dir.cross(Vector3.UP).normalized()
			var basis := Basis(x, Vector3.UP, dir)
			var w: float = tun[2] * 2.0 + 6.0
			parts.append([at + Vector3.UP * 5.0 + dir * 2.0, Vector3(w, 10.0, 5.0), basis, concrete])
			parts.append([at + Vector3.UP * 3.6 + dir * 1.0, Vector3(w - 4.0, 7.2, 5.2), basis, Color("15181c")])
	# The railway: ballast and a dark track on its graded bed (bridges and tunnels come from the spans above).
	var rail: Array = heights.rail
	var r_at: PackedVector2Array = rail[0]
	var r_h: PackedFloat32Array = rail[1]
	for i in range(0, r_at.size() - 3, 3):
		if rail[3][i] == 1:
			continue
		var a := Vector3(r_at[i].x, r_h[i] + 0.4, r_at[i].y)
		var b := Vector3(r_at[i + 3].x, r_h[i + 3] + 0.4, r_at[i + 3].y)
		parts.append(_beam(a, b, 5.0, 1.0, Color("8a8378")))
		parts.append(_beam(a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, 2.4, 0.3, Color("2a2622")))
	print("structure parts: %d" % parts.size())
	return _box_mesh(parts)


# --- Landmarks, stunts and trees -------------------------------------------------------------------------------

var _lm: Node3D
var _lm_parts: Array = []
var _lm_h: Dictionary


## A point on the ground (concept units in, metres out), raised by `up`.
func U(v: Vector2, up := 0.0) -> Vector3:
	var m := v * K
	return Vector3(m.x, _height_at(_lm_h, m) + up, m.y)


func _mat(colour: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.8
	if glow:
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = 1.5
	return m


## A cylinder (or cone) standing on `base`.
func _cyl(base: Vector3, r_bottom: float, r_top: float, h: float, colour: Color, glow := false) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r_bottom
	c.top_radius = r_top
	c.height = h
	c.radial_segments = 16
	c.material = _mat(colour, glow)
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position = base + Vector3.UP * h / 2.0
	_lm.add_child(mi)


func _ball(centre: Vector3, r: float, colour: Color, squash := 1.0, glow := false) -> void:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0 * squash
	b.material = _mat(colour, glow)
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = centre
	_lm.add_child(mi)


func _ring(centre: Vector3, r: float, thick: float, colour: Color, basis: Basis) -> void:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r
	t.rings = 48
	t.material = _mat(colour)
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.transform = Transform3D(basis, centre)
	_lm.add_child(mi)


## A box standing on `base`, turned `yaw` radians.
func _block(base: Vector3, size: Vector3, colour: Color, yaw := 0.0) -> void:
	_lm_parts.append([base + Vector3.UP * size.y / 2.0, size, Basis(Vector3.UP, yaw), colour])


## The places you steer by: every landmark the concept names stands tall enough to be seen from far off, so
## from anywhere two or three are in sight. Plus the island's stunts: ramps at the concept's jump spots, a
## loop at the speedway, a mega-ramp down the Spire, a ferris wheel at Funland and the pier.
func _landmarks(heights: Dictionary) -> Node3D:
	_lm = Node3D.new()
	_lm_parts = []
	_lm_h = heights
	var white := Color("efebe2")
	var red := Color("c8402e")
	var concrete := Color("b9b2a2")
	var dark := Color("3a3d44")
	# Radio Mast on the Spire: a 140 m needle with guy wires and a red light.
	var mast := U(Vector2(1230, 480))
	_cyl(mast, 2.0, 0.8, 140.0, white)
	for i in 5:
		_cyl(mast + Vector3.UP * (i * 28.0 + 10.0), 2.3, 2.3, 4.0, red)
	_ball(mast + Vector3.UP * 142.0, 2.5, Color("ff3020"), 1.0, true)
	for a in 3:
		var foot := mast + Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0)) * 70.0
		_lm_parts.append(_beam(Vector3(foot.x, _height_at(heights, Vector2(foot.x, foot.z)), foot.z), mast + Vector3.UP * 110.0, 0.3, 0.3, dark))
	# Lighthouse at the Cape: red and white bands, a glowing lamp.
	var lh := U(Vector2(3030, 165))
	for i in 6:
		_cyl(lh + Vector3.UP * i * 5.0, 4.6 - i * 0.25, 4.6 - (i + 1) * 0.25, 5.0, red if i % 2 == 0 else white)
	_cyl(lh + Vector3.UP * 30.0, 3.0, 3.0, 4.0, Color("ffe9a0"), true)
	_cyl(lh + Vector3.UP * 34.0, 3.6, 0.5, 3.0, red)
	# Giant Statue on Cape Heights: a 45 m figure with a raised torch, looking out to sea.
	var st := U(Vector2(2820, 1110))
	var bronze := Color("6fa08a")
	_block(st, Vector3(16, 10, 16), concrete)
	_block(st + Vector3.UP * 10.0, Vector3(9, 26, 6), bronze, 0.4)
	_ball(st + Vector3.UP * 40.0, 4.0, bronze)
	_lm_parts.append(_beam(st + Vector3(3, 32, 0), st + Vector3(6, 50, -2), 2.2, 2.2, bronze))
	_ball(st + Vector3(6.5, 52, -2.2), 2.5, Color("ffcf5a"), 1.3, true)
	# Power Station by East Bay: a hall, two striped chimneys and a cooling tower.
	var ps := U(Vector2(2560, 1430))
	_block(ps, Vector3(90, 24, 40), Color("8c8a86"), 0.3)
	for off: Vector3 in [Vector3(-30, 0, 30), Vector3(10, 0, 40)]:
		for i in 6:
			_cyl(ps + off + Vector3.UP * i * 20.0, 5.0 - i * 0.3, 5.0 - (i + 1) * 0.3, 20.0, red if i % 2 == 1 else white)
	_cyl(ps + Vector3(70, 0, -30), 28.0, 18.0, 55.0, Color("cfc9bc"))
	# Kettle Dam: a curved concrete wall closing the reservoir, the spillway falling to the river.
	var lake: Array = LAKES[0]
	var level: float = heights.levels[0]
	for i in 9:
		var a0 := -0.55 + i * 0.12
		var a1 := a0 + 0.12
		var p0 := (Vector2(2150, 520) + Vector2(sin(a0), cos(a0)) * 200.0) * K
		var p1 := (Vector2(2150, 520) + Vector2(sin(a1), cos(a1)) * 200.0) * K
		var bed := minf(_height_at(heights, p0), _height_at(heights, p1)) - 30.0
		var top := level + 4.0
		_lm_parts.append(_beam(Vector3(p0.x, (top + bed) / 2.0, p0.y), Vector3(p1.x, (top + bed) / 2.0, p1.y), 14.0, top - bed, concrete))
	# Wind Farm: a field of 70 m turbines on the ridge.
	var wr := RandomNumberGenerator.new()
	wr.seed = 77
	for i in 9:
		var at := U(Vector2(2350, 820) + Vector2(wr.randf_range(-110, 110), wr.randf_range(-70, 70)))
		_cyl(at, 1.8, 1.0, 70.0, white)
		var hub := at + Vector3.UP * 71.0
		var spin := wr.randf() * TAU
		for b in 3:
			var a := spin + b * TAU / 3.0
			_lm_parts.append(_beam(hub, hub + Vector3(cos(a), sin(a), 0).normalized() * 32.0, 1.2, 0.5, white))
	# Castle Ruin on Castle Hill: four round towers and broken curtain walls.
	var cs := U(Vector2(1730, 990))
	var stone := Color("a39b8a")
	var corners := [Vector3(-25, 0, -25), Vector3(25, 0, -25), Vector3(25, 0, 25), Vector3(-25, 0, 25)]
	for i in 4:
		_cyl(cs + corners[i], 6.0, 5.5, 22.0 - i * 3.0, stone)
		if i != 2:
			var a: Vector3 = cs + corners[i]
			var b: Vector3 = cs + corners[(i + 1) % 4]
			_lm_parts.append(_beam(a + Vector3.UP * 6.0, b + Vector3.UP * 6.0, 3.0, 12.0, stone))
	# Ridge Observatory: a white drum and dome.
	var ob := U(Vector2(1020, 560))
	_cyl(ob, 11.0, 11.0, 9.0, white)
	_ball(ob + Vector3.UP * 9.0, 11.0, white)
	# Water Tower over Millbrook, Fire Lookout over the woods, Sugar Mill chimney.
	for t: Array in [[Vector2(1330, 1340), 26.0, 7.0, Color("7fb0c0")], [Vector2(240, 1420), 24.0, 4.0, Color("8a5a3a")]]:
		var at := U(t[0])
		for q: Vector3 in [Vector3(-3, 0, -3), Vector3(3, 0, -3), Vector3(3, 0, 3), Vector3(-3, 0, 3)]:
			_lm_parts.append(_beam(at + q * 1.5, at + q * 0.6 + Vector3.UP * t[1], 0.6, 0.6, dark))
		_cyl(at + Vector3.UP * t[1], t[2], t[2], 8.0, t[3])
		_cyl(at + Vector3.UP * (t[1] + 8.0), t[2] + 0.5, 0.5, 4.0, t[3].darkened(0.3))
	var mill := U(Vector2(2000, 1800))
	_block(mill, Vector3(40, 12, 22), Color("9a6a4a"), 0.2)
	_cyl(mill + Vector3(25, 0, 0), 3.2, 2.2, 48.0, Color("8e4a3a"))
	# Dish Array: five radio telescopes on the desert's edge.
	for i in 5:
		var at := U(Vector2(150, 2420) + Vector2(i * 22 - 44, (i % 2) * 20 - 10))
		_cyl(at, 2.0, 1.5, 14.0, white)
		var dish := SphereMesh.new()
		dish.radius = 12.0
		dish.height = 6.0
		dish.material = _mat(white)
		var mi := MeshInstance3D.new()
		mi.mesh = dish
		mi.transform = Transform3D(Basis(Vector3.RIGHT, -0.7), at + Vector3.UP * 18.0)
		_lm.add_child(mi)
	# TV Tower: the City's needle, 190 m, with a viewing pod.
	var tv := U(Vector2(2520, 2330))
	_cyl(tv, 6.0, 2.5, 150.0, concrete)
	_ball(tv + Vector3.UP * 140.0, 13.0, Color("d8d4cc"), 0.6)
	_cyl(tv + Vector3.UP * 150.0, 1.2, 0.3, 45.0, red)
	_ball(tv + Vector3.UP * 196.0, 1.8, Color("ff3020"), 1.0, true)
	# Marsh Spire: the cathedral over the delta.
	var ca := U(Vector2(2010, 2600))
	_block(ca, Vector3(22, 20, 60), Color("cfc4ae"), 0.3)
	_block(ca + Vector3(0, 0, 0), Vector3(12, 34, 12), Color("cfc4ae"), 0.3)
	_cyl(ca + Vector3.UP * 34.0, 6.0, 0.2, 42.0, Color("5f6f78"))
	# Radar Domes at the abandoned base.
	for off: Vector2 in [Vector2(0, 0), Vector2(30, 18), Vector2(-26, 22)]:
		_ball(U(Vector2(2860, 620) + off, 4.0), 14.0, white)
	# Stadium in Southgate.
	var sd := U(Vector2(2400, 2640))
	# The pitch, its lines, and round it a bowl of stands in bands, piers carrying a roof ring, four floodlights.
	_cyl(sd, 34.0, 34.0, 0.6, Color("5f8a4a"))
	for line: Array in [[Vector3(-20, 0, 0), Vector3(20, 0, 0)], [Vector3(-20, 0, -30), Vector3(20, 0, -30)], [Vector3(-20, 0, 30), Vector3(20, 0, 30)],
			[Vector3(-20, 0, -30), Vector3(-20, 0, 30)], [Vector3(20, 0, -30), Vector3(20, 0, 30)]]:
		_lm_parts.append(_beam(sd + line[0] + Vector3.UP * 0.65, sd + line[1] + Vector3.UP * 0.65, 0.5, 0.05, white))
	var segs := 48
	for i in segs:
		var ang := i * TAU / segs
		var dir := Vector3(cos(ang), 0, sin(ang))
		var w := TAU * 50.0 / segs + 0.4
		_lm_parts.append(_beam(sd + dir * 36.0 + Vector3.UP * 1.0, sd + dir * 52.0 + Vector3.UP * 17.0, w, 1.2, red if i % 6 < 3 else white))
		_lm_parts.append(_beam(sd + dir * 54.0, sd + dir * 54.05 + Vector3.UP * 18.0, w, 3.0, concrete))
		if i % 2 == 0:
			_lm_parts.append(_beam(sd + dir * 55.8, sd + dir * 55.85 + Vector3.UP * 26.0, 1.4, 1.4, dark))
		_lm_parts.append(_beam(sd + dir * 48.0 + Vector3.UP * 25.5, sd + dir * 58.0 + Vector3.UP * 26.5, w, 0.8, concrete))
	for i in 4:
		var ang := PI / 4.0 + i * TAU / 4.0
		var foot := sd + Vector3(cos(ang), 0, sin(ang)) * 60.0
		_lm_parts.append(_beam(foot, foot + Vector3(cos(ang), 0, sin(ang)) * 0.05 + Vector3.UP * 44.0, 1.6, 1.6, dark))
		_lm_parts.append(_beam(foot + Vector3(0, 44, 0) - Vector3(-sin(ang), 0, cos(ang)) * 3.0, foot + Vector3(0, 44, 0) + Vector3(-sin(ang), 0, cos(ang)) * 3.0, 3.0, 2.2, white))
	# Funland: a 60 m ferris wheel and a coaster loop in the abandoned park.
	var fl := U(Vector2(2150, 2810))
	_ring(fl + Vector3.UP * 34.0, 30.0, 1.6, Color("e04a8a"), Basis(Vector3.RIGHT, PI / 2.0))
	for a in 8:
		var ang := a * TAU / 8.0
		_lm_parts.append(_beam(fl + Vector3.UP * 34.0, fl + Vector3.UP * 34.0 + Vector3(cos(ang), sin(ang), 0) * 29.0, 0.5, 0.5, Color("e04a8a")))
	_lm_parts.append(_beam(fl, fl + Vector3(0, 34, -4), 1.2, 1.2, dark))
	_lm_parts.append(_beam(fl + Vector3(0, 0, -8), fl + Vector3(0, 34, -4), 1.2, 1.2, dark))
	# Sunny Strand pier, out over the sea.
	var pier_a := U(Vector2(2449, 2950))
	_lm_parts.append(_beam(Vector3(pier_a.x, 3.0, pier_a.z), Vector3(pier_a.x, 3.0, pier_a.z + 110.0), 8.0, 1.2, Color("a58f68")))
	_ring(Vector3(pier_a.x, 20.0, pier_a.z + 100.0), 16.0, 1.0, Color("e2463c"), Basis(Vector3.RIGHT, PI / 2.0))
	# Oil Rig offshore: legs, a deck, a derrick and a flare.
	var rig := Vector3(3030 * K, 0, 1500 * K)
	for q: Vector2 in [Vector2(-15, -15), Vector2(15, -15), Vector2(15, 15), Vector2(-15, 15)]:
		_cyl(rig + Vector3(q.x, -10, q.y), 2.0, 2.0, 32.0, Color("c88a2a"))
	_block(rig + Vector3.UP * 22.0, Vector3(44, 6, 44), dark)
	_cyl(rig + Vector3(8, 28, 8), 5.0, 1.0, 40.0, Color("c8402e"))
	_ball(rig + Vector3(-18, 40, -18), 3.0, Color("ffa030"), 1.6, true)
	# Sea fort, island prison.
	_cyl(Vector3(1535 * K, -4.0, 2990 * K), 30.0, 28.0, 18.0, stone)
	var gi := U(Vector2(170, 105))
	_block(gi, Vector3(50, 14, 22), Color("8f8a80"))
	_block(gi + Vector3(0, 0, 30), Vector3(22, 30, 10), Color("8f8a80"))
	# Airport: control tower and hangars.
	var ap := Vector2(2430 + 380, 1800 + 210)
	_cyl(U(ap), 4.0, 3.0, 38.0, white)
	_block(U(ap, 38.0), Vector3(12, 6, 12), Color("7fb0c0"))
	for i in 3:
		_block(U(ap + Vector2(-60 - i * 40, 10)), Vector3(50, 16, 36), Color("9aa3a8"))
	# Rocket Range: a rocket on its gantry.
	var rk := U(Vector2(1150, 2620))
	_cyl(rk, 4.0, 4.0, 40.0, white)
	_cyl(rk + Vector3.UP * 40.0, 4.0, 0.2, 10.0, red)
	_block(rk + Vector3(10, 0, 0), Vector3(5, 52, 5), Color("c88a2a"))
	# Ship graveyard: rusting hulls in the shallows.
	var wr2 := RandomNumberGenerator.new()
	wr2.seed = 5
	for i in 6:
		var at := Vector3((880 + wr2.randf_range(-60, 60)) * K, -2.0, (2930 + wr2.randf_range(-40, 40)) * K)
		_lm_parts.append([at, Vector3(14, 10, 60), Basis(Vector3.UP, wr2.randf() * TAU) * Basis(Vector3.BACK, wr2.randf_range(-0.4, 0.4)), Color("7a4a32")])
	# Boneyard of planes on the Old Airfield.
	for i in 10:
		var at := U(Vector2(1050, 2760) + Vector2((i % 5) * 26 - 52, (i / 5) * 40 - 20), 2.0)
		_block(at, Vector3(4, 4, 30), Color("c9ccd0"), i * 0.3)
		_block(at + Vector3.UP * 1.5, Vector3(34, 1, 6), Color("c9ccd0"), i * 0.3)
	# Standing stones, windmills.
	for i in 12:
		var a := i * TAU / 12.0
		_block(U(Vector2(1560, 1560) + Vector2(cos(a), sin(a)) * 18.0), Vector3(3, 7, 1.6), stone, a)
	for i in 3:
		var at := U(Vector2(1150, 1250) + Vector2(i * 30 - 30, (i % 2) * 20))
		_cyl(at, 6.0, 4.0, 18.0, Color("e6dcc3"))
		for b in 4:
			var a := b * TAU / 4.0 + 0.4
			_lm_parts.append(_beam(at + Vector3(0, 17, -5), at + Vector3(0, 17, -5) + Vector3(cos(a), sin(a), 0) * 14.0, 2.5, 0.3, Color("6b4e3a")))
	_stunts(heights)
	_pois()
	_docks(heights)
	_mirage_3d()
	_volcano_3d()
	_lm.add_child(_box_mesh(_lm_parts))
	return _lm


## Every other named place gets a small compound so nothing on the map is empty paint; gas stations and police
## stations from the game spots; farmsteads across the vale; billboards along Route 1.
func _pois() -> void:
	var built := ["Radio Mast", "Lighthouse", "Giant Statue", "Power Station", "Kettle Dam", "Wind Farm", "Castle Ruin",
		"Ridge Observatory", "Water Tower", "Fire Lookout", "Sugar Mill", "Dish Array", "TV Tower", "Marsh Spire", "Radar Domes",
		"Stadium", "Funland", "Oil Rig", "Fort Rook", "Gull Isle", "Rocket Range", "Ship Graveyard", "Old Airfield",
		"Standing Stones", "Windmills"]
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var tones := [Color("b9785e"), Color("8a7a6a"), Color("c9b48a"), Color("7d8a94"), Color("a0705a")]
	for pl: Array in PLACES:
		if pl[3] != 0 or built.has(pl[0]):
			continue
		var at: Vector2 = pl[1]
		if _height_at(_lm_h, at * K) < 1.0:
			continue
		var yaw := r.randf() * TAU
		for i in r.randi_range(2, 4):
			var off := Vector2(r.randf_range(-22, 22), r.randf_range(-22, 22))
			_block(U(at + off * 0.6), Vector3(r.randf_range(8, 20), r.randf_range(4, 9), r.randf_range(8, 16)), tones[r.randi() % tones.size()], yaw)
		# A pole with a coloured sign, so the place reads from the road.
		var pole := U(at + Vector2(14, 0))
		_block(pole, Vector3(0.6, 12, 0.6), Color("3a3d44"))
		_block(pole + Vector3.UP * 12.0, Vector3(6, 3, 0.5), Color.from_hsv(r.randf(), 0.6, 0.9), yaw)
	# Gas stations: a canopy on four posts over the pumps, a shop behind.
	for g: Vector2 in SPOTS["gas"]:
		var at := U(g)
		for q: Vector3 in [Vector3(-7, 0, -4), Vector3(7, 0, -4), Vector3(-7, 0, 4), Vector3(7, 0, 4)]:
			_block(at + q, Vector3(0.6, 5.5, 0.6), Color("d8d4cc"))
		_block(at + Vector3.UP * 5.5, Vector3(18, 1.2, 12), Color("e2463c"))
		_block(at + Vector3(0, 0, 14), Vector3(16, 4.5, 9), Color("efe6d2"))
	# Police stations: blue-trimmed block with a radio mast.
	for g: Vector2 in SPOTS["police"]:
		var at := U(g)
		_block(at, Vector3(26, 8, 16), Color("dfe3e8"))
		_block(at + Vector3.UP * 8.0, Vector3(26.5, 1.0, 16.5), Color("2f6fd6"))
		_block(at + Vector3(10, 9, 5), Vector3(0.5, 16, 0.5), Color("3a3d44"))
	# Farmsteads across Millbrook Vale: farmhouse, red barn, silo.
	var farms := ragged(FARMS, 10.0)
	var placed_farms := 0
	var tries := 0
	while placed_farms < 34 and tries < 2000:
		tries += 1
		var u := Vector2(r.randf_range(800, 2000), r.randf_range(1050, 1900))
		if not inside(P(u), farms):
			continue
		var m := u * K
		var near_house := false
		for hs: Array in houses:
			if (hs[0] as Vector2).distance_to(m) < 160.0:
				near_house = true
				break
		if near_house or _height_at(_lm_h, m) < 1.5:
			continue
		var yaw := r.randf_range(-0.3, 0.3)
		_block(U(u), Vector3(12, 7, 9), Color("efe6d2"), yaw)
		_block(U(u + Vector2(14, 6)), Vector3(16, 9, 22), Color("9e3b2e"), yaw)
		_cyl(U(u + Vector2(4, 16)), 3.2, 3.2, 16.0, Color("c9ccd0"))
		placed_farms += 1
	# Billboards along Route 1, facing the traffic.
	var route := pts(ROUTE1, false, 10)
	var walked := 0.0
	var ads := [Color("ffd75e"), Color("ff4fa8"), Color("5ff0e0"), Color("e2463c"), Color("7d5fff")]
	for i in route.size() - 1:
		var a := _m(route[i])
		var b := _m(route[i + 1])
		walked += a.distance_to(b)
		if walked < 650.0:
			continue
		walked = 0.0
		var dir := (b - a).normalized()
		var side := dir.orthogonal() * 34.0
		var base := Vector3(a.x + side.x, _height_at(_lm_h, a + side), a.y + side.y)
		_block(base, Vector3(0.8, 9, 0.8), Color("3a3d44"))
		_block(base + Vector3.UP * 9.0, Vector3(14, 6, 0.6), ads[r.randi() % ads.size()], -dir.angle())


## Gantry cranes on the docks' sea edge.
func _docks(heights: Dictionary) -> void:
	var cranes: Array[Vector2] = []
	for hs: Array in houses:
		if hs[4] != "The Docks":
			continue
		var at: Vector2 = hs[0]
		for d: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
			if _height_at(heights, at + d * 45.0) < 0.0 and cranes.all(func(c: Vector2) -> bool: return c.distance_to(at) > 70.0):
				cranes.append(at + d * 25.0)
	for c: Vector2 in cranes.slice(0, 8):
		var base := Vector3(c.x, maxf(_height_at(heights, c), 1.5), c.y)
		for q: Vector3 in [Vector3(-8, 0, -6), Vector3(8, 0, -6), Vector3(-8, 0, 6), Vector3(8, 0, 6)]:
			_block(base + q, Vector3(1.4, 34, 1.4), Color("d9a030"))
		_block(base + Vector3.UP * 34.0, Vector3(20, 3, 60), Color("d9a030"))
	print("cranes: %d" % mini(cranes.size(), 8))


## Mirage: a black glass pyramid casino at the end of the Strip, its beam lighting the sky; a neon arch at the start.
func _mirage_3d() -> void:
	var casinos: Array[Vector2] = []
	for hs: Array in houses:
		if (hs[3] as Color) == Color("2e2a36"):
			casinos.append(hs[0])
	if casinos.size() < 2:
		return
	var first: Vector2 = casinos[0]
	var last: Vector2 = casinos[casinos.size() - 1]
	var dir := (last - first).normalized()
	var at := last + dir * 70.0
	var base := Vector3(at.x, _height_at(_lm_h, at), at.y)
	var pyr := CylinderMesh.new()
	pyr.top_radius = 0.0
	pyr.bottom_radius = 60.0
	pyr.height = 70.0
	pyr.radial_segments = 4
	pyr.material = _mat(Color("2a2430"))
	var mi := MeshInstance3D.new()
	mi.mesh = pyr
	mi.transform = Transform3D(Basis(Vector3.UP, -dir.angle() + PI / 4.0), base + Vector3.UP * 35.0)
	_lm.add_child(mi)
	_cyl(base + Vector3.UP * 70.0, 2.0, 2.0, 600.0, Color("fff2c0"), true)
	var arch := first - dir * 40.0
	_ring(Vector3(arch.x, _height_at(_lm_h, arch), arch.y), 22.0, 2.0, Color("ff4fa8"), Basis(Vector3.UP, -dir.angle() + PI / 2.0))


## Ember Isle: a glowing crater lake of lava and a smoke plume leaning downwind.
func _volcano_3d() -> void:
	var top := U(Vector2(500, 2880))
	_cyl(top - Vector3.UP * 2.0, 24.0, 26.0, 3.0, Color("ff5a1f"), true)
	var r := RandomNumberGenerator.new()
	r.seed = 8
	for i in 10:
		_ball(top + Vector3(i * 9.0, 20.0 + i * 16.0, -i * 4.0), 14.0 + i * 3.5 + r.randf() * 4.0, Color(0.42, 0.4, 0.4).lightened(i * 0.04))


## Stunts: kicker ramps at every jump the concept marks, a loop at the Speedway, a mega-ramp at the bottom of the
## Spire downhill run, a launch over the Vlna gorge, and a half-pipe in the storm drain.
func _stunts(heights: Dictionary) -> void:
	var ramp := Color("e0a030")
	for j: Vector2 in JUMPS:
		var at := U(j)
		var yaw := atan2(j.x - 1600, j.y - 1600)
		_lm_parts.append([at + Vector3.UP * 2.0, Vector3(10, 1.2, 18), Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.32), ramp])
	# The loop at the Speedway.
	var sp := U(Vector2(2080, 2050))
	_ring(sp + Vector3.UP * 16.0, 16.0, 1.5, Color("e04040"), Basis(Vector3.UP, 0.3))
	# The mega-ramp: a 40 m launch at the foot of the downhill run.
	var end: Vector2 = DOWNHILL[DOWNHILL.size() - 1]
	var mr := U(end)
	var dir := (DOWNHILL[DOWNHILL.size() - 1] - DOWNHILL[DOWNHILL.size() - 2] as Vector2).normalized()
	var yaw := atan2(dir.x, dir.y)
	_lm_parts.append([mr + Vector3.UP * 9.0, Vector3(14, 1.5, 48), Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.38), ramp])
	_lm_parts.append([mr + Vector3.UP * 4.5 + Vector3(dir.x, 0, dir.y) * 20.0, Vector3(14, 9, 8), Basis(Vector3.UP, yaw), Color("6b6b6b")])
	# Gorge launch: a ramp on the Vlna Gorge rim, aimed across.
	var gl := U(Vector2(2235, 1185))
	_lm_parts.append([gl + Vector3.UP * 3.0, Vector3(10, 1.2, 22), Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -0.35), ramp])


## Trees from the paint: pines and broadleaves wherever the concept painted forest, lone trees and hedgerows
## over meadows and farmland, cacti in the desert.
func _trees(heights: Dictionary, paint: Image) -> Node3D:
	var holder := Node3D.new()
	var per := {}   # kit file -> [[transform, leaf tint], ...]
	var forest := [Color("3c6636"), Color("4b7a40"), Color("1f3a1e")]
	var meadow := [Color("8fae5a"), Color("d3c164")]
	var desert := Color("c8763f")
	var palms := [Vector2(1080, 1960) * K, Vector2(2420, 2950) * K, Vector2(2720, 2830) * K, Vector2(2930, 3020) * K]
	var tints := {"pine": Color("2f5a3e"), "oak": Color("4f7a42"), "birch": Color("8fae5a"), "palm": Color("5f8a3a"),
		"cactus": Color("5f7a3a"), "bush": Color("4a6e3c"), "dead": Color("8a7a5a")}
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var step := 3
	for py in range(0, H, step):
		for px in range(0, W, step):
			var c := paint.get_pixel(px, py)
			var kind := ""
			var dist := 9.0
			for f: Color in forest:
				dist = minf(dist, _cdist(c, f))
			var at := _m(Vector2(px + r.randf_range(0, step), py + TOP + r.randf_range(0, step)))
			var near_palm := palms.any(func(q: Vector2) -> bool: return q.distance_to(at) < 650.0)
			if dist < 0.09:
				var dark := _cdist(c, forest[2]) < 0.09
				var roll := r.randf()
				kind = ["pine_a", "pine_b", "pine_c"][r.randi() % 3] if roll < (0.75 if dark else 0.45) else ("birch" if roll > 0.92 else ["oak_a", "oak_b"][r.randi() % 2])
			else:
				var md := 9.0
				for f: Color in meadow:
					md = minf(md, _cdist(c, f))
				var roll := r.randf()
				if md < 0.1 and roll < 0.02:
					kind = ["oak_a", "oak_b", "bush_a", "bush_b", "birch"][r.randi() % 5]
					if near_palm and r.randf() < 0.6:
						kind = ["palm_a", "palm_b"][r.randi() % 2]
				elif _cdist(c, desert) < 0.12 and roll < 0.008:
					kind = ["cactus", "cactus", "bush_a", "dead_tree"][r.randi() % 4]
					if near_palm and r.randf() < 0.5:
						kind = ["palm_a", "palm_b"][r.randi() % 2]
			if kind == "":
				continue
			var g := _height_at(heights, at)
			if g < 0.8:
				continue
			var tint: Color = tints[kind.get_slice("_", 0)]
			tint = Color.from_hsv(tint.h + r.randf_range(-0.03, 0.03), tint.s * r.randf_range(0.85, 1.1), tint.v * r.randf_range(0.85, 1.15))
			per.get_or_add(kind, [])
			per[kind].append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.75, 1.25)), Vector3(at.x, g - 0.2, at.y)), tint])
	var counts := {}
	for kind: String in per:
		var list: Array = per[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _kit_mesh("nature/%s.glb" % kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		holder.add_child(mmi)
		counts[kind] = list.size()
	print("trees: ", counts)
	return holder


func _cdist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## A flat water surface over each lake at its level.
func _lakes(heights: Dictionary) -> Node3D:
	var holder := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("4f9fc0")
	mat.roughness = 0.2
	for li in LAKES.size():
		var l: Array = LAKES[li]
		var poly := ellipse(l[0], float(l[1]) + 4.0, float(l[2]) + 4.0, float(l[3]), 0.0)
		var flat := PackedVector2Array()
		for p in poly:
			flat.append(_m(p))
		var tris := Geometry2D.triangulate_polygon(flat)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var level: float = heights.levels[li]
		for t in tris:
			st.add_vertex(Vector3(flat[t].x, level, flat[t].y))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		holder.add_child(mi)
	return holder


func _sea(paint: Image) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(30000, 30000)
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = load("res://tools/island5/sea.gdshader")
	_sea_mat.set_shader_parameter("paint", ImageTexture.create_from_image(paint))
	for k in ["ripple_a", "ripple_b"]:
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.as_normal_map = true
		t.bump_strength = 6.0
		var nz := FastNoiseLite.new()
		nz.frequency = 0.04 if k == "ripple_a" else 0.07
		nz.seed = 3 if k == "ripple_a" else 9
		t.noise = nz
		_sea_mat.set_shader_parameter(k, t)
	plane.material = _sea_mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(2560, 0.0, 2560)
	return mi


func zone_counts() -> Dictionary:
	var out := {}
	for hs: Array in houses:
		out[hs[4]] = out.get(hs[4], 0) + 1
	return out


## Floors by place: a real skyline in Downtown (a ridge of towers peaking at the plaza, a few landmark
## supertalls), housing slabs in Eastside, low docks, tall narrow harbour houses in Gullhaven, casino hotels on
## Mirage's Strip, two-storey villas, and one or two floors in towns and villages.
func _floors(r: RandomNumberGenerator, hs: Array, _prev: Array) -> int:
	var at: Vector2 = hs[0]
	var zone: String = hs[4]
	match zone:
		"Downtown":
			var d := at.distance_to(Vector2(2530, 2430) * K)
			var peak := 34.0 * exp(-pow(d / 260.0, 2))
			if r.randf() < 0.05:
				return r.randi_range(45, 70)
			return 6 + int(peak * r.randf_range(0.5, 1.0))
		"Old Town":
			return r.randi_range(2, 5)
		"Eastside":
			return r.randi_range(9, 15)
		"The Docks":
			return r.randi_range(2, 4)
		"Crown Hills", "HIGHCLIFF":
			return 2
		"Southgate":
			return r.randi_range(1, 2)
		"GULLHAVEN":
			return r.randi_range(3, 5)
		"MARSHPORT":
			return r.randi_range(2, 4)
		"MIRAGE", "Motel Row":
			return r.randi_range(1, 2)
		"The Projects":
			return r.randi_range(10, 16)
		"Canal Yards":
			return r.randi_range(2, 3)
		"":
			if (hs[3] as Color) == Color("2e2a36"):
				return r.randi_range(10, 28)
	return r.randi_range(1, 2) if (hs[2] as Vector2).x * (hs[2] as Vector2).y < 120.0 else r.randi_range(2, 3)


## A box per concept house, as tall as its kind suggests: towers in the City's core, terraces in towns, low elsewhere.
func _boxes(heights: Dictionary) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = houses.size()
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var casino := 0
	for k in houses.size():
		var hs: Array = houses[k]
		var at: Vector2 = hs[0]
		var dir: Vector2 = hs[1]
		var half: Vector2 = hs[2]
		var floors := _floors(r, hs, houses[k - 1] if k > 0 else [])
		if hs[3] == Color("2e2a36"):
			casino = floors
		elif k > 0 and (houses[k - 1][3] as Color) == Color("2e2a36") and at.distance_to(houses[k - 1][0]) < 1.0:
			floors = casino + 2
		var height := floors * 3.2
		# Sit on the highest corner's ground, with a plinth down to the lowest (a retaining base on a slope).
		var lo := INF
		var hi := -INF
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var g := _height_at(heights, at + (corner * half).rotated(dir.angle()))
			lo = minf(lo, g)
			hi = maxf(hi, g)
		fits.append([lo, hi, floors])
		var top := hi + height
		var bottom := lo - 0.5
		var basis := Basis(Vector3.UP, -dir.angle()).scaled(Vector3(half.x * 2.0, top - bottom, half.y * 2.0))
		mm.set_instance_transform(k, Transform3D(basis, Vector3(at.x, (top + bottom) / 2.0, at.y)))
		var colour: Color = hs[3]
		mm.set_instance_color(k, colour.lightened(0.1))
	print("zones: ", zone_counts())
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


# --- Play mode: distance tiles and collision. ---------------------------------------------------------------------

## A MultiMeshInstance3D cut into square tiles, each hidden beyond `far` metres from the camera.
func _tiles(src_mmi: MultiMeshInstance3D, cell: float, far: float) -> Node3D:
	var src := src_mmi.multimesh
	var buckets := {}
	for i in src.instance_count:
		var o := src.get_instance_transform(i).origin
		var key := Vector2i(floori(o.x / cell), floori(o.z / cell))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(i)
	var holder := Node3D.new()
	for key: Vector2i in buckets:
		var list: Array = buckets[key]
		var centre := Vector3((key.x + 0.5) * cell, 0, (key.y + 0.5) * cell)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = src.use_colors
		mm.mesh = src.mesh
		mm.instance_count = list.size()
		for j in list.size():
			var t := src.get_instance_transform(list[j])
			t.origin -= centre
			mm.set_instance_transform(j, t)
			if src.use_colors:
				mm.set_instance_color(j, src.get_instance_color(list[j]))
		var part := MultiMeshInstance3D.new()
		part.multimesh = mm
		part.position = centre
		part.visibility_range_end = far
		holder.add_child(part)
	return holder


## One static body with a box per house, from the house MultiMesh (unit boxes scaled per instance).
func _house_bodies(mm: MultiMesh) -> StaticBody3D:
	var body := StaticBody3D.new()
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		var box := BoxShape3D.new()
		box.size = t.basis.get_scale()
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(t.basis.orthonormalized(), t.origin)
		body.add_child(shape)
	return body


## The terrain height grid as a height-map collider.
func _ground_body(heights: Dictionary) -> StaticBody3D:
	var n: int = heights.n
	var step := GRID / S * K
	var hm := HeightMapShape3D.new()
	hm.map_width = n
	hm.map_depth = n
	hm.map_data = heights.h
	var shape := CollisionShape3D.new()
	shape.shape = hm
	shape.scale = Vector3(step, 1.0, step)
	shape.position = Vector3((n - 1) * step / 2.0, 0.0, (n - 1) * step / 2.0)
	var body := StaticBody3D.new()
	body.add_child(shape)
	return body


# --- Crime layer: what concept3.gd's game layer marks, built in 3D. ----------------------------------------------

## The storm drain: a concrete channel cut 7 m into the City, flat-floored and steep-walled, a chase route
## under every road (each crossing gets a short bridge).
func _storm_drain(heights: Dictionary) -> void:
	var n: int = heights.n
	var h: PackedFloat32Array = heights.h
	var step := GRID / S * K
	var line := PackedVector2Array()
	for p in pts(STORM_DRAIN, false, 10):
		line.append(_m(p))
	# Floor profile: 7 m under the lowest ground near each point, never rising downstream.
	var at := PackedVector2Array()
	for i in line.size() - 1:
		var count := maxi(1, int(line[i].distance_to(line[i + 1]) / 8.0))
		for t in count:
			at.append(line[i].lerp(line[i + 1], float(t) / count))
	at.append(line[line.size() - 1])
	var floor_h := PackedFloat32Array()
	floor_h.resize(at.size())
	for i in at.size():
		floor_h[i] = _height_at(heights, at[i]) - 7.0
	for i in range(1, at.size()):
		floor_h[i] = minf(floor_h[i], floor_h[i - 1] - 0.02)
	floor_h[at.size() - 1] = minf(floor_h[at.size() - 1], -1.0)
	var half := 12.0
	var wall := 6.0
	var r := int((half + wall) / step) + 2
	for i in at.size():
		var g := Vector2i(at[i] / step)
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var ii := g.x + di
				var jj := g.y + dj
				if ii < 0 or jj < 0 or ii >= n or jj >= n:
					continue
				var d := Vector2(ii * step, jj * step).distance_to(at[i])
				if d > half + wall:
					continue
				var want := floor_h[i] if d <= half else lerpf(floor_h[i], h[jj * n + ii], (d - half) / wall)
				h[jj * n + ii] = minf(h[jj * n + ii], want)
	print("storm drain: %d samples, floor %.1f .. %.1f m" % [at.size(), floor_h[0], floor_h[at.size() - 1]])
	# Bridges where roads cross it.
	for road: Array in heights.lines:
		if road[5]:
			continue
		var ra: PackedVector2Array = road[0]
		var prof: PackedFloat32Array = road[1]
		for k in ra.size() - 1:
			for i in at.size() - 1:
				if Geometry2D.segment_intersects_segment(ra[k], ra[k + 1], at[i], at[i + 1]) == null:
					continue
				var dir := (ra[k + 1] - ra[k]).normalized()
				var a := ra[k] - dir * 26.0
				var b := ra[k] + dir * 26.0
				heights.spans.append([Vector3(a.x, prof[k], a.y), Vector3(b.x, prof[k], b.y), road[2]])


## Turf, spots, stashes, roadblocks, coves and smuggling buoys: concept3.gd's game layer, standing in the world.
## Every spot has a light column and a name tag so you can find it on foot (B hides the columns).
func _crime(heights: Dictionary) -> Node3D:
	_lm = Node3D.new()
	_lm_parts = []
	_lm_h = heights
	var r := RandomNumberGenerator.new()
	r.seed = 77
	# The Downtown plaza's fountain.
	var fountain := U(Vector2(2530, 2430))
	_cyl(fountain - Vector3.UP * 0.2, 7.0, 7.2, 1.0, Color("b9b2a2"))
	_cyl(fountain + Vector3.UP * 0.6, 6.3, 6.3, 0.25, Color("5fa6c6"), true)
	_cyl(fountain, 0.8, 0.6, 4.5, Color("b9b2a2"))
	_cyl(fountain + Vector3.UP * 4.5, 2.2, 1.2, 0.5, Color("b9b2a2"))
	_ball(fountain + Vector3.UP * 5.6, 1.1, Color("bfe3f0"), 1.4, true)
	# Spots: a building in the kind's colour, a beacon and a tag.
	var shapes := {"safe": Vector3(12, 5, 10), "fixer": Vector3(10, 6, 10), "chop": Vector3(22, 7, 16), "print": Vector3(14, 6, 12),
		"cove": Vector3(8, 4, 6), "fence": Vector3(14, 5, 10), "front": Vector3(18, 8, 14), "respray": Vector3(20, 7, 14),
		"station": Vector3(24, 6, 9), "boat": Vector3(16, 6, 10), "hall": Vector3(40, 18, 26), "rival": Vector3(14, 7, 12),
		"start": Vector3(14, 6, 12), "hospital": Vector3(36, 14, 24)}
	for kind: String in SPOTS:
		var colour := col(SPOT_KINDS[kind][0])
		for at: Vector2 in SPOTS[kind]:
			if kind in ["gas", "police"]:
				_beacon(U(at), colour, SPOT_KINDS[kind][2])
				continue
			var size: Vector3 = shapes.get(kind, Vector3(12, 6, 10))
			var yaw := r.randf() * TAU
			_block(U(at, -1.0), size + Vector3.UP, Color("cfc8ba").lerp(colour, 0.35), yaw)
			_block(U(at, size.y - 1.0), Vector3(size.x + 0.6, 1.0, size.z + 0.6), colour, yaw)
			if kind in ["chop", "respray"]:
				_block(U(at) + Vector3(size.x * 0.25, 0, 0).rotated(Vector3.UP, yaw) + Vector3(0, 0, 0), Vector3(5, 4.5, size.z + 0.4), Color("2a2c30"), yaw)
			_beacon(U(at, size.y), colour, SPOT_KINDS[kind][2])
			if kind == "cove":
				_jetty(at)
	# Stashes: a crate pile and a gold column beside the place.
	for name: String in STASHES:
		for p: Array in PLACES:
			if p[0] == name:
				var at: Vector2 = p[1] + Vector2(24, -20)
				for i in 3:
					_block(U(at + Vector2(i * 2.2, (i % 2) * 2.0)), Vector3(1.8, 1.4 + i * 0.4, 1.8), Color("8a6a3a"), 0.3 * i)
				_beacon(U(at, 2.0), Color("ffd75e"), "Stash: " + name)
	# Roadblocks at the chokepoints: two cruisers nose to nose across the nearest road, striped barriers.
	for cp: Vector2 in CHOKEPOINTS:
		var m := cp * K
		var best := [INF, Vector2.ZERO, Vector2.RIGHT, 0.0]
		for road: Array in _lm_h.lines:
			var ra: PackedVector2Array = road[0]
			for k in ra.size() - 1:
				var d := ra[k].distance_to(m)
				if d < best[0]:
					best = [d, ra[k], (ra[k + 1] - ra[k]).normalized(), (road[1] as PackedFloat32Array)[k]]
		var on: Vector2 = best[1]
		var dir: Vector2 = best[2]
		var side := dir.orthogonal()
		var y := maxf(best[3], _height_at(heights, on))
		for s in [-1.0, 1.0]:
			var c: Vector2 = on + side * s * 2.6
			var yaw := -side.angle()
			_block(Vector3(c.x, y + 0.3, c.y), Vector3(4.8, 1.2, 2.0), Color("1c2a4a"), yaw)
			_block(Vector3(c.x, y + 1.5, c.y), Vector3(2.6, 0.8, 1.9), Color("f2f2f2"), yaw)
			_block(Vector3(c.x, y + 2.3, c.y), Vector3(0.6, 0.25, 1.4), Color("e03c31") if s < 0 else Color("2f6fd6"), yaw)
			var bar: Vector2 = on + dir * 9.0 * s
			for k in 5:
				var q: Vector2 = bar + side * (k - 2) * 2.0
				_block(Vector3(q.x, y + 0.3, q.y), Vector3(2.0, 1.0, 0.3), Color("e03c31") if k % 2 == 0 else Color.WHITE, -dir.angle() + PI / 2.0)
		_beacon(Vector3(on.x, y + 3.0, on.y), Color("2f6fd6"), "Roadblock")
	# Turf: crew flags round each district they hold, and the crew's name over it.
	for crew: Array in CREWS:
		var tint := col(crew[1])
		var held: Array = crew[3] + TURF_ADD.get(crew[0], [])
		for key: String in held:
			if not zones.has(key):
				continue
			var poly: PackedVector2Array = zones[key]
			var walked := 0.0
			var sum := Vector2.ZERO
			for i in poly.size():
				sum += poly[i]
				var a := _m(poly[i])
				var b := _m(poly[(i + 1) % poly.size()])
				walked += a.distance_to(b)
				if walked < 140.0:
					continue
				walked = 0.0
				var g := _height_at(heights, a)
				if g < 0.5:
					continue
				_block(Vector3(a.x, g, a.y), Vector3(0.4, 9, 0.4), Color("2a2c30"))
				_block(Vector3(a.x + 1.6, g + 7.6, a.y), Vector3(3.2, 2.0, 0.15), tint)
			var mid := _m(sum / poly.size())
			_tag(Vector3(mid.x, _height_at(heights, mid) + 70.0, mid.y), "%s\n%s" % [_zone_name(key), crew[0]], tint, 2200.0, 0.22, 250.0).no_depth_test = false
	# Smuggling runs: glowing buoys every 120 m.
	for run: Array in SMUGGLE_RUNS:
		var line := pts(run, false, 10)
		var walked := 120.0
		for i in line.size() - 1:
			var a := _m(line[i])
			var b := _m(line[i + 1])
			var dist := a.distance_to(b)
			var t := 0.0
			while t < dist:
				walked += 8.0
				t += 8.0
				if walked < 120.0:
					continue
				walked = 0.0
				var q := a.lerp(b, t / dist)
				if _height_at(heights, q) > -0.5:
					continue
				_cyl(Vector3(q.x, -0.5, q.y), 0.9, 0.5, 2.6, Color("e04a3c"))
				_ball(Vector3(q.x, 2.4, q.y), 0.5, Color("2bd0e0"), 1.0, true)
	_lm.add_child(_box_mesh(_lm_parts))
	return _lm


## A light column and a floating name tag; the column is in the "beacons" group.
func _beacon(at: Vector3, colour: Color, text: String) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 1.6
	c.bottom_radius = 1.6
	c.height = 90.0
	c.radial_segments = 8
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(colour, 0.35)
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position = at + Vector3.UP * 45.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 2500.0
	mi.add_to_group("beacons")
	_lm.add_child(mi)
	_tag(at + Vector3.UP * 6.0, text, colour, 300.0, 0.05)


func _tag(at: Vector3, text: String, colour: Color, far: float, px: float, near := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = px
	l.modulate = colour.lightened(0.3)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.no_depth_test = true
	l.visibility_range_end = far
	l.visibility_range_begin = near
	l.add_to_group("beacons")
	_lm.add_child(l)
	return l


## A plank jetty from a cove out to the deepest nearby water, and a boat tied to it.
func _jetty(at: Vector2) -> void:
	var m := at * K
	var best := Vector2.RIGHT
	var low := INF
	for i in 16:
		var d := Vector2.RIGHT.rotated(i * TAU / 16.0)
		var g := _height_at(_lm_h, m + d * 60.0)
		if g < low:
			low = g
			best = d
	for k in 8:
		var q := m + best * (k * 5.0 + 2.5)
		_block(Vector3(q.x, 0.4, q.y), Vector3(2.4, 0.3, 5.0), Color("8a6a4a"), -best.angle() + PI / 2.0)
		_block(Vector3(q.x, -3.0, q.y), Vector3(0.3, 3.5, 0.3), Color("5a4030"))
	var boat := m + best * 36.0 + best.orthogonal() * 3.5
	_block(Vector3(boat.x, -0.3, boat.y), Vector3(2.6, 1.2, 8.0), Color("f2f2f2"), -best.angle() + PI / 2.0)
	_block(Vector3(boat.x, 0.9, boat.y), Vector3(1.8, 1.0, 2.4), Color("2bd0e0"), -best.angle() + PI / 2.0)


## Back routes: the concept's dirt tracks and trails as packed-earth ribbons on the ground.
func _dirt(heights: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for t: Array in TRACKS + TRAILS:
		var at := PackedVector2Array()
		var line := pts(t, false, 8)
		for i in line.size() - 1:
			var a := _m(line[i])
			var b := _m(line[i + 1])
			var count := maxi(1, int(a.distance_to(b) / 6.0))
			for k in count:
				at.append(a.lerp(b, float(k) / count))
		at.append(_m(line[line.size() - 1]))
		var ys := PackedFloat32Array()
		for q in at:
			ys.append(_height_at(heights, q))
		_strip(st, at, ys, func(i: int) -> bool: return ys[i] < 0.3, 0.0, 2.2, Color("8a6a46"), 0.25)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi


## "town:<seed>" zone keys as the town's place name.
func _zone_name(key: String) -> String:
	if not key.begins_with("town:"):
		return key
	for t: Array in TOWNS:
		if "town:%d" % t[4] == key:
			var best := ""
			var dist := INF
			for p: Array in PLACES:
				if p[3] == 1 and (p[1] as Vector2).distance_to(t[0]) < dist:
					dist = (p[1] as Vector2).distance_to(t[0])
					best = p[0]
			return best
	return key


# --- Kit models: asset-kit glb files in place of boxes. ------------------------------------------------------------

## A kit model's mesh, loaded at run time (no import step). "wall" materials turn white and take the instance colour,
## so each building keeps the concept's colour for its district; roofs, windows and trim keep the kit's inks.
func _kit_mesh(file: String) -> Mesh:
	if _kit_cache.has(file):
		return _kit_cache[file]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(KIT + file, state) != OK:
		push_error("kit: cannot load " + file)
		return null
	var scene := doc.generate_scene(state)
	var mesh: Mesh = null
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		mesh = (node as MeshInstance3D).mesh
		break
	scene.free()
	mesh.set_meta("kit", file)
	for i in mesh.get_surface_count():
		var m: Material = mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			m = m.duplicate()
			var name := m.resource_name
			if name.begins_with("wall_") or name.begins_with("leaf") or name.begins_with("body"):
				m.albedo_color = Color.WHITE
				m.vertex_color_use_as_albedo = true
			if file.begins_with("buildings/") and (name.begins_with("window") or name.begins_with("glass")):
				var w := ShaderMaterial.new()
				w.shader = preload("res://tools/island5/window.gdshader")
				w.set_shader_parameter("albedo", (m as BaseMaterial3D).albedo_color)
				if name.begins_with("glass"):
					w.set_shader_parameter("cell", Vector3(4.0, 3.2, 4.0))
					w.set_shader_parameter("share", 0.45)
					w.set_shader_parameter("roughness", 0.15)
				_windows.append(w)
				m = w
			mesh.surface_set_material(i, m)
	_kit_cache[file] = mesh
	return mesh


func _misfit(name: String, lot: float) -> float:
	var box := _kit_mesh("buildings/%s.glb" % name).get_aabb()
	return absf(log(box.size.x / box.size.z / lot))


## Which kit building stands on each concept house: by district, then by size.
func _pick(k: int, r: RandomNumberGenerator) -> String:
	var hs: Array = houses[k]
	var zone: String = hs[4]
	var floors: int = fits[k][2]
	var area: float = (hs[2] as Vector2).x * (hs[2] as Vector2).y * 4.0
	# Of the district's models, one of the two whose shape is closest to the lot's, so few are stretched.
	var lot := (hs[2] as Vector2).x / maxf((hs[2] as Vector2).y, 0.1)
	var choose := func(list: Array) -> String:
		var ranked := list.duplicate()
		ranked.sort_custom(func(a: String, b: String) -> bool: return _misfit(a, lot) < _misfit(b, lot))
		return ranked[0] if ranked.size() == 1 or r.randf() < 0.7 else ranked[1]
	if (hs[3] as Color) == Color("2e2a36"):
		return choose.call(["tower_b", "tower_c"])
	if k > 0 and (houses[k - 1][3] as Color) == Color("2e2a36") and (hs[0] as Vector2).distance_to(houses[k - 1][0]) < 1.0:
		return ""   # the neon crown over a casino stays a glowing box
	match zone:
		"Downtown":
			return choose.call(["tower_a", "tower_b", "tower_c"] if floors >= 12 else ["apartment_a", "apartment_b", "oldtown_b"])
		"Old Town":
			return choose.call(["oldtown_a", "oldtown_b", "harbour_a", "harbour_b"])
		"Eastside", "The Projects":
			return choose.call(["apartment_a", "apartment_b"])
		"The Docks", "Canal Yards":
			return choose.call(["warehouse_a", "warehouse_b"])
		"Crown Hills", "HIGHCLIFF":
			return choose.call(["villa_a", "villa_b"])
		"Southgate":
			return choose.call(["cottage_a", "cottage_b", "villa_b"])
		"GULLHAVEN":
			return choose.call(["harbour_a", "harbour_b", "harbour_c", "oldtown_a"])
		"MIRAGE":
			return choose.call(["desert_a", "desert_b", "desert_c"])
		"MARSHPORT":
			return choose.call(["canal_a", "canal_b"])
		"Motel Row":
			return "motel" if area > 250.0 else "desert_c"
		"village":
			return choose.call(["cottage_a", "cottage_b", "cottage_a", "farmhouse"])
	if zone.begins_with("town:"):
		return choose.call(["town_shop_a", "town_shop_b", "oldtown_a"] if area > 120.0 else ["cottage_a", "cottage_b"])
	return choose.call(["cottage_a", "cottage_b"])


## The kit buildings, one MultiMesh per model: each fitted to its concept lot, its front to the nearest street,
## standing on the lot's highest corner with a stone plinth down to the lowest.
## Landmarks' ground no house stands on: [centre in concept units, radius in metres].
const KEEP_OUT := [[Vector2(2400, 2640), 66.0]]


func _buildings() -> Node3D:
	# Street points (metres) in 40 m cells, to turn fronts to the street.
	var cells := {}
	for st: Array in streets_px:
		for p: Vector2 in st[0]:
			var m := _m(p)
			var key := Vector2i((m / 40.0).floor())
			if not cells.has(key):
				cells[key] = []
			cells[key].append(m)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var per := {}          # file -> [transforms, colours]
	var plinths: Array = []
	for k in houses.size():
		var hs: Array = houses[k]
		var at: Vector2 = hs[0]
		# Not inside a landmark's ground (the stadium's bowl).
		if KEEP_OUT.any(func(c: Array) -> bool: return at.distance_to(c[0] * K) < c[1]):
			continue
		var dir: Vector2 = hs[1]
		var half: Vector2 = hs[2]
		var lo: float = fits[k][0]
		var hi: float = fits[k][1]
		var floors: int = fits[k][2]
		var name := _pick(k, r)
		if name == "":
			per.get_or_add("", [[], []])
			per[""][0].append(Transform3D(Basis(Vector3.UP, -dir.angle()).scaled(Vector3(half.x * 2.0, floors * 3.2, half.y * 2.0)),
				Vector3(at.x, hi + floors * 1.6, at.y)))
			per[""][1].append(hs[3])
			continue
		var mesh := _kit_mesh("buildings/%s.glb" % name)
		var box := mesh.get_aabb()
		# Front: towards the nearest street point, else a random side.
		var side := dir.orthogonal()
		var best := INF
		var key := Vector2i((at / 40.0).floor())
		var face := side if r.randf() < 0.5 else -side
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for q: Vector2 in cells.get(key + Vector2i(dx, dy), []):
					var d := q.distance_squared_to(at)
					if d < best:
						best = d
						face = side if (q - at).dot(side) > 0.0 else -side
		var z := -Vector3(face.x, 0, face.y)
		var x := Vector3.UP.cross(z)
		var w := half.x * 2.0
		var dd := half.y * 2.0
		var sx := w / box.size.x
		var sz := dd / box.size.z
		var s := sqrt(sx * sz)
		sx = clampf(sx, s / 1.3, s * 1.3)
		sz = clampf(sz, s / 1.3, s * 1.3)
		var sy := clampf(s, 0.75, 1.4)
		if name.begins_with("tower") or name.begins_with("apartment"):
			sy = maxf(floors * 3.2, 8.0) / box.size.y
		var basis := Basis(x * sx, Vector3.UP * sy, z * sz)
		var origin := Vector3(at.x, hi, at.y) - basis * Vector3(box.get_center().x, 0, box.get_center().z)
		per.get_or_add(name, [[], []])
		per[name][0].append(Transform3D(basis, origin))
		per[name][1].append((hs[3] as Color).lightened(0.15))
		if hi - lo > 0.4:
			plinths.append([Vector3(at.x, (hi + lo - 0.5) / 2.0, at.y), Vector3(w + 0.6, hi - lo + 0.5, dd + 0.6), -dir.angle()])
	var holder := Node3D.new()
	var unit := BoxMesh.new()
	var box_mat := StandardMaterial3D.new()
	box_mat.vertex_color_use_as_albedo = true
	box_mat.roughness = 0.9
	unit.material = box_mat
	for name: String in per:
		var list: Array = per[name][0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = unit if name == "" else _kit_mesh("buildings/%s.glb" % name)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			mm.set_instance_color(i, per[name][1][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = name if name != "" else "crown"
		holder.add_child(mmi)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = unit
	mm.instance_count = plinths.size()
	for i in plinths.size():
		var p: Array = plinths[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p[2]).scaled(p[1]), p[0]))
		mm.set_instance_color(i, Color("a7a89c"))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	holder.add_child(mmi)
	var counts := {}
	for name: String in per:
		counts[name] = per[name][0].size()
	print("buildings: ", counts, " plinths: ", plinths.size())
	return holder


## Cars from the vehicle kit: traffic in the right-hand lane of every road (trucks and buses on the routes), cars
## parked along town streets (taxis downtown), three cruisers outside each police station.
func _cars(heights: Dictionary, moving := false) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var paints := [Color("c8402e"), Color("2f5a8a"), Color("e6e2d8"), Color("2a2c30"), Color("8a8f94"), Color("d9a441"),
		Color("4f7a42"), Color("7a2f3a"), Color("b8bcc0"), Color("3a6f8f"), Color("e07b2e")]
	var per := {}
	var place := func(kind: String, at: Vector3, fwd: Vector3, colour: Color) -> void:
		per.get_or_add(kind, [])
		per[kind].append([Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), at), colour])
	var cars := ["sedan", "sedan", "hatchback", "suv", "pickup", "van", "sports"]
	# Traffic.
	for li in heights.lines.size():
		var line: Array = heights.lines[li]
		if line[5]:
			continue
		var at: PackedVector2Array = line[0]
		var prof: PackedFloat32Array = line[1]
		var half: float = line[2]
		var bored: PackedByteArray = line[4]
		var i := r.randi_range(2, 12)
		while i < at.size() - 2:
			if not bored[i]:
				var back := r.randf() < 0.5
				var d := (at[i + 1] - at[i]).normalized() * (-1.0 if back else 1.0)
				var p := at[i] - d.orthogonal() * half * 0.42
				var y := maxf(prof[i], _height_at(heights, at[i])) + 0.3
				var y2 := maxf(prof[i + 1], _height_at(heights, at[i + 1])) + 0.3
				var kind: String = cars[r.randi() % cars.size()]
				if li < 3 and r.randf() < 0.2:
					kind = ["truck", "bus", "truck"][r.randi() % 3]
				if moving:
					traffic.append([kind, li, float(i), -1 if back else 1, r.randf_range(18.0, 26.0) if li < 3 else r.randf_range(10.0, 16.0),
						paints[r.randi() % paints.size()]])
				else:
					place.call(kind, Vector3(p.x, y, p.y), Vector3(d.x, (y2 - y) * (-1.0 if back else 1.0) / 8.0, d.y), paints[r.randi() % paints.size()])
			i += r.randi_range(6, 16) if li < 3 else r.randi_range(10, 28)
	# Parked along town streets.
	for st: Array in streets_px:
		var line: PackedVector2Array = st[0]
		var half: float = float(st[1]) / S * K * 0.5
		for k in line.size() - 1:
			if r.randf() > 0.22:
				continue
			var a := _m(line[k])
			var b := _m(line[k + 1])
			var d := (b - a).normalized()
			if d == Vector2.ZERO:
				continue
			var side := 1.0 if r.randf() < 0.5 else -1.0
			var p := a.lerp(b, r.randf()) + d.orthogonal() * side * maxf(half - 1.1, 1.2)
			var g := _height_at(heights, p)
			if g < 0.5:
				continue
			var kind: String = cars[r.randi() % (cars.size() - 1)]
			if Vector2(2530, 2430).distance_to(p / K) < 160.0 and r.randf() < 0.35:
				kind = "taxi"
			place.call(kind, Vector3(p.x, g + 0.25, p.y), Vector3(d.x, 0, d.y) * side, paints[r.randi() % paints.size()])
	# Police stations.
	for g: Vector2 in SPOTS["police"]:
		var at := g * K
		for k in 3:
			var p := at + Vector2(-8 + k * 3.2, 12)
			place.call("police", Vector3(p.x, _height_at(heights, p) + 0.25, p.y), Vector3(0, 0, -1), Color.WHITE)
	var holder := Node3D.new()
	var counts := {}
	for kind: String in per:
		var list: Array = per[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _kit_mesh("vehicles/%s.glb" % kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		holder.add_child(mmi)
		counts[kind] = list.size()
	print("cars: ", counts)
	return holder


## A static body with a box round every instance of each MultiMesh under `node` (cars: solid to walk into).
func _mm_bodies(node: Node) -> StaticBody3D:
	var body := StaticBody3D.new()
	for mmi: MultiMeshInstance3D in node.get_children():
		var mm := mmi.multimesh
		var box := mm.mesh.get_aabb()
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var shape := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = box.size * t.basis.get_scale()
			shape.shape = b
			shape.transform = Transform3D(t.basis.orthonormalized(), t * box.get_center())
			body.add_child(shape)
	return body


## Street furniture from the props kit: lamps, benches, bins and hydrants along town streets, dumpsters and barrels
## in the rough districts, traffic lights at City junctions, power lines along country roads, bus stops on the routes
## near houses, guard rails where a route runs on a high bank, post-and-rail fences along roads through the farmland.
func _props(heights: Dictionary) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = 909
	var per := {}
	var put := func(kind: String, at: Vector2, face: Vector2, lift := 0.0) -> void:
		per.get_or_add(kind, [])
		var f := Vector3(face.x, 0, face.y).normalized()
		per[kind].append(Transform3D(Basis.looking_at(f, Vector3.UP), Vector3(at.x, _height_at(heights, at) + lift, at.y)))
	var city := ["Downtown", "Old Town", "Eastside", "The Docks", "Southgate", "The Projects", "Crown Hills"]
	var lamps: Array = []
	# The Downtown plaza: a ring of trees and benches round the fountain (built in _crime).
	var plaza := Vector2(2530, 2430) * K
	for k in 10:
		var a := k * TAU / 10.0
		var q := plaza + Vector2(cos(a) * 34.0, sin(a) * 24.0)
		put.call("nature/%s.glb" % ["oak_a", "oak_b", "birch"][k % 3], q, Vector2(cos(a), sin(a)))
		put.call("bench", plaza + Vector2(cos(a + 0.3) * 18.0, sin(a + 0.3) * 13.0), -Vector2(cos(a + 0.3), sin(a + 0.3)))
	var rough := ["Canal Yards", "The Docks", "Old Town", "Eastside", "The Projects", "MARSHPORT", "Motel Row"]
	# Town streets.
	for st: Array in streets_px:
		var line: PackedVector2Array = st[0]
		var half: float = float(st[1]) / S * K * 0.5
		var zone: String = st[2] if st.size() > 2 else ""
		var pts_m := PackedVector2Array()
		for p in line:
			pts_m.append(_m(p))
		if zone in city and pts_m.size() > 2:
			var d0 := (pts_m[1] - pts_m[0]).normalized()
			put.call("traffic_light", pts_m[0] + d0 * 4.0 + d0.orthogonal() * (half + 1.4), -d0.orthogonal())
		var walked := r.randf_range(0.0, 30.0)
		var side := 1.0
		for i in pts_m.size() - 1:
			var a := pts_m[i]
			var b := pts_m[i + 1]
			var len := a.distance_to(b)
			if len < 0.1:
				continue
			var d := (b - a) / len
			var t := 0.0
			while t < len:
				var step := minf(len - t, 32.0 - walked)
				t += step
				walked += step
				if walked < 32.0:
					break
				walked = 0.0
				side = -side
				var n := d.orthogonal() * side
				var q := a + d * t
				if _height_at(heights, q) < 0.5:
					continue
				put.call("street_lamp", q + n * (half + 1.6), -n)
				lamps.append(q + n * half * 0.3)
				var roll := r.randf()
				var kerb := q + n * (half + 0.8) + d * 6.0
				if roll < 0.15:
					put.call("bench", q - n * (half + 1.2) + d * 10.0, n)
				elif roll < 0.3:
					put.call("bin", kerb, -n)
				elif roll < 0.4:
					put.call("hydrant", kerb, -n)
				if zone in rough and r.randf() < 0.35:
					var y := q - n * (half + 2.6) + d * 14.0
					put.call("dumpster" if r.randf() < 0.6 else "barrel", y, n)
	# Roads: power lines, bus stops, guard rails, farm fences, signs.
	var house_cells := {}
	for hs: Array in houses:
		house_cells[Vector2i(((hs[0] as Vector2) / 150.0).floor())] = true
	var farms := ragged(FARMS, 10.0)
	var wires: Array = []
	for li in heights.lines.size():
		var line: Array = heights.lines[li]
		if line[5]:
			continue
		var at: PackedVector2Array = line[0]
		var prof: PackedFloat32Array = line[1]
		var half: float = line[2]
		var wet: PackedByteArray = line[3]
		var bored: PackedByteArray = line[4]
		var route: bool = li < 3
		var last_pole := Vector3.INF
		for i in range(1, at.size() - 1):
			if wet[i] or bored[i]:
				last_pole = Vector3.INF
				continue
			var d := (at[i + 1] - at[i - 1]).normalized()
			var n := d.orthogonal()
			if not route and i % 6 == 0:
				var p := at[i] + n * (half + 5.0)
				if _height_at(heights, p) > 0.5:
					put.call("power_pole", p, d)
					var top := Vector3(p.x, _height_at(heights, p) + 8.9, p.y)
					if last_pole != Vector3.INF and last_pole.distance_to(top) < 70.0:
						for x in [-1.0, 0.0, 1.0]:
							var off: Vector3 = Vector3(n.x, 0, n.y) * x
							wires.append(_beam(last_pole + off, top + off, 0.05, 0.05, Color("2a2c30")))
					last_pole = top
			if route and i % 75 == 0 and house_cells.has(Vector2i((at[i] / 150.0).floor())):
				put.call("bus_stop", at[i] + n * (half + 3.0), -n)
			if route and i % 110 == 40:
				put.call("road_sign", at[i] + n * (half + 2.5), -n)
			for s2 in [-1.0, 1.0]:
				var edge: Vector2 = at[i] + n * s2 * (half + 8.0)
				var along := Basis(Vector3(d.x, 0, d.y) * 2.0, Vector3.UP, Vector3(d.x, 0, d.y).cross(Vector3.UP))
				if route and prof[i] - _height_at(heights, edge) > 3.0:
					var rail: Vector2 = at[i] + n * s2 * (half + 0.6)
					per.get_or_add("guard_rail", [])
					per["guard_rail"].append(Transform3D(along, Vector3(rail.x, prof[i] + 0.3, rail.y)))
				if not route and inside(P(at[i] / K), farms):
					var fp: Vector2 = at[i] + n * s2 * (half + 7.0)
					per.get_or_add("fence", [])
					per["fence"].append(Transform3D(along, Vector3(fp.x, _height_at(heights, fp), fp.y)))
	var holder := Node3D.new()
	var counts := {}
	for kind: String in per:
		var list: Array = per[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _kit_mesh(kind if "/" in kind else "props/%s.glb" % kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = kind
		holder.add_child(mmi)
		counts[kind] = list.size()
	if not wires.is_empty():
		var w := _box_mesh(wires)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(w)
	# Light pools: a soft additive disc on the street under each lamp, for dusk and night.
	var disc := QuadMesh.new()
	disc.size = Vector2(16, 16)
	disc.orientation = PlaneMesh.FACE_Y
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(1.0, 0.5)
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color.WHITE)
	grad.gradient.set_color(1, Color(1, 1, 1, 0))
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_texture = grad
	pm.albedo_color = Color(1.0, 0.8, 0.5, 0.5)
	disc.material = pm
	var pools := MultiMesh.new()
	pools.transform_format = MultiMesh.TRANSFORM_3D
	pools.mesh = disc
	pools.instance_count = lamps.size()
	for i in lamps.size():
		var q: Vector2 = lamps[i]
		pools.set_instance_transform(i, Transform3D(Basis(), Vector3(q.x, _height_at(heights, q) + 0.4, q.y)))
	_pools = MultiMeshInstance3D.new()
	_pools.multimesh = pools
	_pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pools.visible = _time_now > 0
	print("props: ", counts, " wire spans: ", wires.size() / 3)
	return holder


## Moving traffic (play mode): one MultiMesh per kind, moved every frame by traffic.gd.
func _traffic(heights: Dictionary) -> Node3D:
	var node: Node3D = load("res://tools/island5/traffic.gd").new()
	for line: Array in heights.lines:
		var at: PackedVector2Array = line[0]
		var prof: PackedFloat32Array = line[1]
		var ys := PackedFloat32Array()
		for i in at.size():
			ys.append(maxf(prof[i], _height_at(heights, at[i])) + 0.3)
		node.lines.append([at, ys, line[2]])
	# Junctions: for each road's ends, the samples of other roads within 40 m.
	var cells := {}
	for li in heights.lines.size():
		if heights.lines[li][5]:
			continue
		var at: PackedVector2Array = heights.lines[li][0]
		for k in at.size():
			cells.get_or_add(Vector2i((at[k] / 40.0).floor()), []).append([li, k])
	for li in heights.lines.size():
		if heights.lines[li][5]:
			continue
		var at: PackedVector2Array = heights.lines[li][0]
		for end in 2:
			var p: Vector2 = at[0] if end == 0 else at[at.size() - 1]
			var found := {}
			var key := Vector2i((p / 40.0).floor())
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for e: Array in cells.get(key + Vector2i(dx, dy), []):
						if e[0] != li and (heights.lines[e[0]][0][e[1]] as Vector2).distance_to(p) < 40.0 and not found.has(e[0]):
							found[e[0]] = e
			if not found.is_empty():
				node.links[Vector2i(li, end)] = found.values()
	print("junction ends linked: %d" % node.links.size())
	var by_kind := {}
	for t: Array in traffic:
		by_kind.get_or_add(t[0], [])
		by_kind[t[0]].append(t)
	for kind: String in by_kind:
		var list: Array = by_kind[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _kit_mesh("vehicles/%s.glb" % kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_color(i, list[i][5])
			node.cars.append([mm, i, list[i][1], list[i][2], list[i][3], list[i][4]])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		node.add_child(mmi)
	print("moving cars: %d" % traffic.size())
	return node


var _time_now := 0
var _fog_base := 0.00022

## Day (0), dusk (1), night (2): sun, sky, fog and ambient, the sea's tint, and at dusk and night lit windows,
## glowing street lamps and car lights.
func _set_time(i: int) -> void:
	_time_now = i
	var presets := [
		# sun rotation, sun colour, energy, ambient, ambient energy, sky top, horizon, fog, night, window glow, lamp glow
		[Vector3(-50, -35, 0), Color(1.0, 0.97, 0.9), 1.0, Color(0.75, 0.78, 0.8), 0.45, Color("3f7fb8"), Color("b9d2df"), Color("b9d2df"), 0.0, 0.0, 1.0],
		[Vector3(-7, -105, 0), Color(1.0, 0.62, 0.38), 0.85, Color(0.62, 0.52, 0.58), 0.35, Color("34487a"), Color("e8a27a"), Color("a88a8c"), 0.3, 0.6, 3.0],
		[Vector3(-40, 60, 0), Color(0.55, 0.65, 0.95), 0.12, Color(0.22, 0.27, 0.42), 0.32, Color("04070e"), Color("17213a"), Color("121a2c"), 1.0, 1.6, 6.0],
	]
	var p: Array = presets[i]
	_sun.rotation_degrees = p[0]
	_sun.light_color = p[1]
	_sun.light_energy = p[2]
	_env.ambient_light_color = p[3]
	_env.ambient_light_energy = p[4]
	_sky.sky_top_color = p[5]
	_sky.sky_horizon_color = p[6]
	_sky.ground_horizon_color = p[6]
	_sky.ground_bottom_color = (p[5] as Color).darkened(0.4)
	_env.fog_light_color = p[7]
	_env.fog_density = _fog_base * [1.0, 0.65, 1.1][i]
	for w: ShaderMaterial in _windows:
		w.set_shader_parameter("glow", p[9])
	if _pools:
		_pools.visible = i > 0
		(_pools.multimesh.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(1.0, 0.8, 0.5, 0.22 if i == 1 else 0.5)
	if _sea_mat:
		_sea_mat.set_shader_parameter("night", p[8])
		_sea_mat.set_shader_parameter("sky", p[6])
	for key: String in _kit_cache:
		var mesh: Mesh = _kit_cache[key]
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			if m == null:
				continue
			var name := m.resource_name
			var glow := 0.0
			var colour := Color("f2d28a")
			if name.begins_with("light") or name.begins_with("tail") or name.begins_with("siren"):
				glow = p[10]
				colour = m.albedo_color
			else:
				continue
			m.emission_enabled = glow > 0.0
			m.emission = colour
			m.emission_energy_multiplier = glow


## The game's test map: this cut of the island (concept units), the City from Canal Yards to the Docks.
const SLICE := Rect2(Vector2(2120, 2170), Vector2(720, 600))
const SLICE_FILE := "res://assets/maps/city_slice.dat"


## Writes SLICE for the game (SliceMap): the island's whole height grid, the roads and streets crossing the
## cut as centrelines, every kit instance standing in it (by group and model), the game spots and a grid of
## the district each square belongs to.
func _export(heights: Dictionary, groups: Dictionary) -> void:
	var rect := Rect2(SLICE.position * K, SLICE.size * K)
	var kit: Array = []
	for group: String in groups:
		var node: Node = groups[group]
		for mmi: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
			var mm := mmi.multimesh
			var file: String = mm.mesh.get_meta("kit", "box" if mm.mesh is BoxMesh else "")
			if file == "":
				continue
			var xf: Array[Transform3D] = []
			var colours := PackedColorArray()
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				if rect.has_point(Vector2(t.origin.x, t.origin.z)):
					xf.append(t)
					colours.append(mm.get_instance_color(i) if mm.use_colors else Color.WHITE)
			if not xf.is_empty():
				kit.append({group = group, file = file, xf = xf, colours = colours})
		node.free()
	# Roads: runs of samples inside the cut (tunnels left out), as [points, half width, kind].
	var roads: Array = []
	var add_runs := func(at: PackedVector2Array, half: float, kind: String, skip: Callable) -> void:
		var run := PackedVector2Array()
		for i in at.size():
			if rect.grow(20.0).has_point(at[i]) and not skip.call(i):
				run.append(at[i])
			else:
				if run.size() > 1:
					roads.append({points = run, half = half, kind = kind})
				run = PackedVector2Array()
		if run.size() > 1:
			roads.append({points = run, half = half, kind = kind})
	for li in heights.lines.size():
		var line: Array = heights.lines[li]
		if line[5]:
			continue
		add_runs.call(line[0], line[2], "route" if li < 3 else "road", func(i: int) -> bool: return line[4][i] == 1)
	var zone_pts: Array = []
	for st: Array in streets_px:
		var at := PackedVector2Array()
		for p: Vector2 in st[0]:
			at.append(_m(p))
		add_runs.call(at, float(st[1]) / S * K * 0.5, "street", func(_i: int) -> bool: return false)
		for q in at:
			zone_pts.append([q, _zone_name(st[2])])
	# Districts: each 16 m square takes the zone of the nearest street point within 120 m, else "".
	var names: Array[String] = [""]
	var cell := 16.0
	var cols := int(rect.size.x / cell)
	var rows := int(rect.size.y / cell)
	var by_cell := {}
	for e: Array in zone_pts:
		by_cell.get_or_add(Vector2i(((e[0] as Vector2) / 120.0).floor()), []).append(e)
	var zones := PackedByteArray()
	zones.resize(cols * rows)
	for j in rows:
		for i in cols:
			var q := rect.position + Vector2(i + 0.5, j + 0.5) * cell
			var best := 120.0
			var name := ""
			var key := Vector2i((q / 120.0).floor())
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for e: Array in by_cell.get(key + Vector2i(dx, dy), []):
						var d := (e[0] as Vector2).distance_to(q)
						if d < best:
							best = d
							name = e[1]
			if not name in names:
				names.append(name)
			zones[j * cols + i] = names.find(name)
	var spots := {}
	for kind: String in SPOTS:
		for g: Vector2 in SPOTS[kind]:
			var m := g * K
			if rect.has_point(m):
				spots.get_or_add(kind, []).append(Vector3(m.x, _height_at(heights, m), m.y))
	var data := {version = 1, rect = rect, elevation = heights.h, land = heights.land, cols = heights.n, step = GRID / S * K, roads = roads, kit = kit,
		spots = spots, zone_cell = cell, zone_cols = cols, zone_names = names, zones = zones}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SLICE_FILE.get_base_dir()))
	var f := FileAccess.open(SLICE_FILE, FileAccess.WRITE)
	f.store_var(data)
	f.close()
	var counts := {}
	for k: Dictionary in kit:
		counts[k.group] = counts.get(k.group, 0) + (k.xf as Array).size()
	print("slice: %s m, %d roads, kit %s, spots %s, zones %s" % [rect, roads.size(), counts, spots.keys(), names])


const EXTRAS_FILE := "res://assets/maps/city_slice_extras.scn"


## The cut's one-off meshes (bridges, landmarks, the fountain, the spots' buildings, turf flags) as one mesh in
## world space, every triangle whose middle lies in SLICE; beacons and tags left out (the game marks its own).
func _export_extras(roots: Array) -> void:
	var rect := Rect2(SLICE.position * K, SLICE.size * K)
	var mesh := ArrayMesh.new()
	for root: Node in roots:
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mi.is_in_group("beacons") or mi.mesh == null:
				continue
			var xf := mi.global_transform
			for si in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if index.is_empty():
					index = PackedInt32Array(range(verts.size()))
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var kept := 0
				for t in range(0, index.size() - 2, 3):
					var a := xf * verts[index[t]]
					var b := xf * verts[index[t + 1]]
					var c := xf * verts[index[t + 2]]
					var mid := (a + b + c) / 3.0
					if not rect.has_point(Vector2(mid.x, mid.z)):
						continue
					kept += 1
					for k in 3:
						var v: int = index[t + k]
						if not colours.is_empty():
							st.set_color(colours[v])
						if not normals.is_empty():
							st.set_normal((xf.basis * normals[v]).normalized())
						st.add_vertex([a, b, c][k])
				if kept == 0:
					continue
				st.set_material(mi.get_active_material(si))
				st.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "Extras"
	mi.mesh = mesh
	var scene := PackedScene.new()
	scene.pack(mi)
	ResourceSaver.save(scene, EXTRAS_FILE)
	print("extras: %d surfaces" % mesh.get_surface_count())
