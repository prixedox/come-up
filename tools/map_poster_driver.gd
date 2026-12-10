extends Node
## Started by tools/map_poster.gd.

## Metres a pixel of the shaded relief (sampled), and of the drawn map.
const SAMPLE := 4.0
const PX := 2.0
const HEADER := 64
const SIDEBAR := 300
## Labels moved off one another, in map pixels.
const NUDGE := {"Hollow Woods": Vector2(0, -110), "Hollow Pond": Vector2(0, 34)}
## What each region is, under its name.
const KINDS := {
	"Sunny Strand": "beach & pier", "Vlna Valley": "river valley", "Kettle Dam": "reservoir & dam",
	"The Spire": "mountain", "Millbrook": "village & farmland", "Hollow Woods": "forest hills",
	"Gull Bay": "fishing cove", "Red Flats": "desert", "Power Station": "industry",
	"Ferry Marsh": "marshland", "Truck Stop": "roadside diner", "Castle Hill": "hill & castle ruin",
	"Red Flats Raceway": "dirt race track", "The Cape": "clifftop villa", "Quarry": "stone quarry",
	"Old Airfield": "abandoned airstrip", "Fort Point": "sea fort ruin", "Vlna Drive-In": "drive-in cinema",
	"Dry Creek Trailers": "trailer park", "Ridge Observatory": "hilltop observatory", "Hollow Pond": "woodland pond",
}
## Big areas get big labels.
const MAJOR := ["Sunny Strand", "Vlna Valley", "The Spire", "Millbrook", "Hollow Woods", "Red Flats", "Ferry Marsh", "Gull Bay", "Kettle Dam"]
const LEGEND := [
	["Deep sea", "2a5873"], ["Shallows", "4f8fa8"], ["Lakes & rivers", "5fa6c6"], ["Beach", "e6d39c"],
	["Meadows", "8fae5a"], ["Farmland", "d3c164"], ["Forest", "3c6636"], ["Marsh", "6d8c64"],
	["Desert", "c8763f"], ["Hills", "a3a36e"], ["Mountain rock", "998c7c"], ["Peaks", "d6d0c4"],
	["City", "bab4aa"], ["Buildings", "5f5850"], ["Roads", "353535"], ["Gravel tracks", "a58f68"],
]


func _ready() -> void:
	var out := "/tmp/maps"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	await _poster(_map(), out + "/island_map.png")
	get_tree().quit()


func _c(hex: String) -> Color:
	return Color(hex)


func _colour_for(name: String) -> Color:
	for row: Array in LEGEND:
		if row[0] == name:
			return Color(row[1])
	return Color.MAGENTA


## The shaded relief coloured by land type, then fields, forests, the city, buildings and roads on it.
func _map() -> Image:
	var l := District.layout()
	var t := WorldMap.terrain()
	var n := int(WorldMap.SIZE.x / SAMPLE)
	var h := PackedFloat32Array()
	h.resize((n + 1) * (n + 1))
	for y in n + 1:
		for x in n + 1:
			h[y * (n + 1) + x] = WorldMap.ground_at(Vector2(x, y) * SAMPLE)
	var base := Image.create(n, n, false, Image.FORMAT_RGB8)
	var light := Vector3(-1, 1.6, -1).normalized()
	var marsh := WorldMap.REGIONS["Ferry Marsh"] as Vector2
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * SAMPLE
			var z: float = h[y * (n + 1) + x]
			var dx: float = h[y * (n + 1) + x + 1] - z
			var dz: float = h[(y + 1) * (n + 1) + x] - z
			var normal := Vector3(-dx, SAMPLE, -dz).normalized()
			var shade := clampf(normal.dot(light), 0.0, 1.0)
			var col: Color
			if z < WorldMap.SEA_LEVEL - 0.3:
				col = _colour_for("Shallows").lerp(_colour_for("Deep sea"), clampf((WorldMap.SEA_LEVEL - z) / 14.0, 0, 1))
				shade = 0.75
			elif not t.water_at(p).is_empty():
				col = _colour_for("Lakes & rivers")
				shade = 0.75
			elif District.RECT.has_point(p):
				col = _colour_for("City")
			else:
				var hi := z - WorldMap.SEA_LEVEL
				col = _colour_for("Meadows")
				if hi > 40.0:
					col = col.lerp(_colour_for("Hills"), smoothstep(40.0, 70.0, hi))
				if hi > 80.0:
					col = col.lerp(_colour_for("Mountain rock"), smoothstep(80.0, 110.0, hi))
				if hi > 135.0:
					col = col.lerp(_colour_for("Peaks"), smoothstep(135.0, 155.0, hi))
				col = col.lerp(_colour_for("Desert"), WorldMap.dryness(p))
				if p.distance_to(marsh) < 260.0 and hi < 4.0:
					col = _colour_for("Marsh")
				col = col.lerp(_colour_for("Beach"), WorldMap.sandiness(p) * (1.0 - smoothstep(4.0, 9.0, hi)))
			base.set_pixel(x, y, col * (0.62 + 0.5 * shade))
	var size := int(WorldMap.SIZE.x / PX)
	base.resize(size, size, Image.INTERPOLATE_BILINEAR)
	for f: Dictionary in l.fields:
		var r := _px(f.rect)
		for row in range(r.position.y, r.end.y):
			var stripe := _colour_for("Farmland") * (0.9 if (row / 3) % 2 == 0 else 1.05)
			base.fill_rect(Rect2i(r.position.x, row, r.size.x, 1), stripe)
	for f: Dictionary in l.forests:
		var r := _px(f.rect)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(f.get("seed", 1))
		var count := int(r.get_area() * 0.05 * clampf(f.get("density", 0.5), 0.2, 1.0) * 2.0)
		for k in count:
			var at := Vector2i(rng.randi_range(r.position.x, r.end.x - 3), rng.randi_range(r.position.y, r.end.y - 3))
			if not t.water_at(Vector2(at) * PX).is_empty():
				continue
			var d := rng.randi_range(3, 5)
			base.fill_rect(Rect2i(at, Vector2i(d, d)), _colour_for("Forest") * rng.randf_range(0.8, 1.1))
	for a: Dictionary in l.areas:
		base.fill_rect(_px(a.rect), _colour_for("Gravel tracks") if a.surface == &"gravel" else _colour_for("City").darkened(0.15))
	for road: Dictionary in l.roads:
		var gravel: bool = road.get("surface", &"asphalt") == &"gravel"
		_line(base, road.from, road.to, maxf(road.width / PX, 2.0), _colour_for("Gravel tracks" if gravel else "Roads"))
	for b: Dictionary in l.buildings:
		base.fill_rect(_px(b.rect), _colour_for("Buildings"))
	return base


func _px(r: Rect2) -> Rect2i:
	return Rect2i(Vector2i((r.position / PX).floor()), Vector2i((r.size / PX).ceil()).maxi(1))


func _line(img: Image, from: Vector2, to: Vector2, width: float, col: Color) -> void:
	var steps := int(from.distance_to(to) / PX) + 1
	var w := int(ceilf(width))
	for i in steps + 1:
		var p := from.lerp(to, float(i) / steps) / PX
		img.fill_rect(Rect2i(int(p.x - w / 2.0), int(p.y - w / 2.0), w, w), col)


func _settings(size: int, colour := Color.WHITE, outline := 6) -> LabelSettings:
	var s := LabelSettings.new()
	s.font_size = size
	s.font_color = colour
	s.outline_size = outline
	s.outline_color = Color(0, 0, 0, 0.85)
	return s


func _label(parent: Control, text: String, at: Vector2, s: LabelSettings, centred := true) -> Label:
	var lab := Label.new()
	lab.text = text
	lab.label_settings = s
	parent.add_child(lab)
	lab.reset_size()
	lab.position = at - (lab.size / 2.0 if centred else Vector2.ZERO)
	return lab


func _poster(img: Image, path: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(img.get_width() + SIDEBAR, img.get_height() + HEADER)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var ui := Control.new()
	ui.size = Vector2(vp.size)
	vp.add_child(ui)
	var bg := ColorRect.new()
	bg.color = Color("1c2328")
	bg.size = ui.size
	ui.add_child(bg)
	var map := TextureRect.new()
	map.texture = ImageTexture.create_from_image(img)
	map.position = Vector2(0, HEADER)
	ui.add_child(map)
	_label(ui, "COME UP  -  the island", Vector2(24, 10), _settings(34, Color("f2e6c4"), 0), false)
	_label(ui, "3 x 3 km  ·  north up", Vector2(img.get_width() - 40, 20), _settings(22, Color("c9c2b0"), 0), false)
	var name_big := _settings(30)
	var name_small := _settings(21)
	var kind_big := _settings(20, Color("ffe9a8"))
	var kind_small := _settings(16, Color("ffe9a8"), 5)
	for region: String in WorldMap.REGIONS:
		var at: Vector2 = WorldMap.REGIONS[region] / PX + Vector2(0, HEADER) + NUDGE.get(region, Vector2.ZERO)
		var big := region in MAJOR
		_label(ui, region, at, name_big if big else name_small)
		_label(ui, KINDS.get(region, ""), at + Vector2(0, 26 if big else 20), kind_big if big else kind_small)
	var city := District.RECT.get_center() / PX + Vector2(0, HEADER)
	_label(ui, "THE CITY", city, _settings(40))
	_label(ui, "downtown · old town · docks · suburbs", city + Vector2(0, 32), _settings(20, Color("ffe9a8")))
	# Legend in the sidebar.
	var box := ColorRect.new()
	box.color = Color(0.08, 0.1, 0.12, 0.82)
	var rows := LEGEND.size()
	box.size = Vector2(250, 40 + rows * 26)
	box.position = Vector2(img.get_width() + 25, HEADER + 20)
	ui.add_child(box)
	_label(ui, "Land", box.position + Vector2(14, 6), _settings(22, Color("f2e6c4"), 0), false)
	for i in rows:
		var row: Array = LEGEND[i]
		var sw := ColorRect.new()
		sw.color = Color(row[1])
		sw.size = Vector2(26, 18)
		sw.position = box.position + Vector2(14, 40 + i * 26)
		ui.add_child(sw)
		_label(ui, row[0], sw.position + Vector2(38, -3), _settings(18, Color.WHITE, 0), false)
	# Scale bar: 500 m.
	var bar := ColorRect.new()
	bar.color = Color.WHITE
	bar.size = Vector2(500.0 / PX, 6)
	bar.position = Vector2(img.get_width() + 25, box.position.y + box.size.y + 60)
	ui.add_child(bar)
	_label(ui, "500 m", bar.position + Vector2(0, -30), _settings(20), false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)
	print("POSTER ", path)
	vp.queue_free()
