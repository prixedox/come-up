class_name MapData
extends RefCounted
## What the minimap and the city map draw, built once per world: the streets and buildings painted into
## one texture (PX metres a pixel, Vector2(x, z) with north up), each district's ground for territory shading,
## and the icons of every Places address, sorted into categories the city map's legend can hide.
## Presentation only: it reads the layout, Places and the view, never the simulation.

## The legend's categories, in its order.
const CATEGORIES: Array[String] = ["contacts", "shops", "rackets", "heists", "city"]
const CATEGORY_NAMES := {
	"contacts": "Contacts", "shops": "Shops", "rackets": "Rackets", "heists": "Heists", "city": "City",
}
const CONTACTS := Color("ffd24a")
const SHOPS := Color("5aa9ff")
const RACKETS := Color("7ee08a")
const HEISTS := Color("ff6a7a")
const CITY := Color("c9a0ff")
const CATEGORY_COLOURS := {
	"contacts": CONTACTS, "shops": SHOPS, "rackets": RACKETS, "heists": HEISTS, "city": CITY,
}
## Places field -> {glyph, colour, category, label, heist (optional: a Heists.LIST id, dimmed while the
## story hasn't opened it)}. `fronts` is a Dictionary of rival -> where, one icon each.
const ICONS := {
	"fixer": {glyph = "F", colour = CONTACTS, category = "contacts", label = "The fixer"},
	"shark": {glyph = "$", colour = CONTACTS, category = "contacts", label = "The loan shark"},
	"dorn": {glyph = "D", colour = CONTACTS, category = "contacts", label = "Dorn's yard"},
	"payphone": {glyph = "P", colour = CONTACTS, category = "contacts", label = "Payphone"},
	"agent": {glyph = "A", colour = CONTACTS, category = "contacts", label = "Property office"},
	"guns": {glyph = "G", colour = SHOPS, category = "shops", label = "Gun dealer"},
	"dealer": {glyph = "C", colour = SHOPS, category = "shops", label = "Car dealer"},
	"store": {glyph = "S", colour = SHOPS, category = "shops", label = "Corner shop"},
	"fence": {glyph = "F", colour = SHOPS, category = "shops", label = "The fence"},
	"motel": {glyph = "M", colour = SHOPS, category = "shops", label = "Motel"},
	"garage": {glyph = "G", colour = RACKETS, category = "rackets", label = "Your garage"},
	"flat": {glyph = "L", colour = RACKETS, category = "rackets", label = "The flat"},
	"front": {glyph = "W", colour = RACKETS, category = "rackets", label = "Car wash"},
	"chop": {glyph = "C", colour = RACKETS, category = "rackets", label = "Chop shop"},
	"export": {glyph = "E", colour = RACKETS, category = "rackets", label = "Export quay"},
	"race": {glyph = "R", colour = RACKETS, category = "rackets", label = "Street races"},
	"jewels": {glyph = "J", colour = HEISTS, category = "heists", label = "Jeweller", heist = "jewels"},
	"warehouse": {glyph = "W", colour = HEISTS, category = "heists", label = "Warehouse", heist = "shipment"},
	"club": {glyph = "K", colour = HEISTS, category = "heists", label = "Club", heist = "club"},
	"mall": {glyph = "M", colour = HEISTS, category = "heists", label = "Mall", heist = "mall"},
	"gallery": {glyph = "A", colour = HEISTS, category = "heists", label = "Art gallery", heist = "gallery"},
	"bank": {glyph = "B", colour = HEISTS, category = "heists", label = "Bank", heist = "bank"},
	"city_hall": {glyph = "H", colour = CITY, category = "city", label = "City Hall"},
	"fronts": {glyph = "X", colour = CITY, category = "city", label = "Rival front"},
}
## The texture's colours.
const GROUND := Color(0.11, 0.13, 0.13)
const AREA := Color(0.2, 0.21, 0.22)
const LOT := Color(0.17, 0.18, 0.2)
const BUILDING := Color(0.27, 0.28, 0.31)
const PATH := Color(0.3, 0.3, 0.3)
const ROAD := Color(0.52, 0.53, 0.56)
## The island's sea, rivers and lake, woods and fields on the map, and its painting's grain (m a pixel).
const SEA := Color(0.07, 0.1, 0.14)
const WATER := Color(0.1, 0.17, 0.22)
const WOOD := Color(0.09, 0.15, 0.1)
const FIELD := Color(0.2, 0.19, 0.12)
const ISLAND_PX := 16.0
## Metres a pixel of the texture: the 5120 m island at 1 m a pixel would take 105 MB as RGBA8 (and as much
## again on the GPU); at 2 m it is 20 MB as RGB8, and a 6 m road is still 3 pixels wide.
const PX := 2.0

## Categories the city map's legend has turned off; the minimap hides them too.
static var hidden := {}
## Later tasks' extra icons: each is c(view) -> Array of {pos, glyph, colour, category, label}.
static var _sources: Array[Callable] = []
static var _city: MapData
static var _greybox: MapData

## The whole world in metres (x, z).
var bounds := Rect2()
## district id (Districts.LIST) -> the Rect2s it covers.
var zones := {}
## Every street and building painted in, PX metres a pixel from bounds.position (draw it over `bounds`).
var texture: ImageTexture
## The Places icons, without the sources': {pos, glyph, colour, category, label, heist}.
var _static_icons: Array[Dictionary] = []


## Adds a source of icons (see _sources).
static func add_source(c: Callable) -> void:
	if not c in _sources:
		_sources.append(c)


## The map of the world `main` plays in, built the first time it is asked for.
static func of(main: Main) -> MapData:
	if main.use_greybox:
		if _greybox == null:
			_greybox = _from_greybox(main.places)
		return _greybox
	if _city == null:
		_city = _from_slice(main.places) if District.slice else _from_layout(District.layout(), main.places)
	return _city


## The test map: the slice's rect, its sea and land from the island's mask, the island's parts of the City as
## the game's districts, its buildings turned as they stand, and its streets.
static func _from_slice(places: Places) -> MapData:
	var m := MapData.new()
	m.bounds = SliceMap.rect()
	m.zones = SliceMap.zone_rects()
	var image := m._blank()
	var sea := SliceMap.sea_image()
	sea.resize(image.get_width(), image.get_height(), Image.INTERPOLATE_BILINEAR)
	for y in image.get_height():
		for x in image.get_width():
			if sea.get_pixel(x, y).r > 0.5:
				image.set_pixel(x, y, SEA)
	for corners: PackedVector2Array in SliceMap.building_outlines():
		m._fill_polygon(image, corners, BUILDING)
	for road: Dictionary in SliceMap.layout().roads:
		m._fill_segment(image, road, ROAD)
	m.texture = ImageTexture.create_from_image(image)
	m._static_icons = _place_icons(places)
	return m


static func _from_layout(layout: EstateLayout, places: Places) -> MapData:
	var m := MapData.new()
	m.bounds = Rect2(Vector2.ZERO, layout.size)
	var city := District.RECT
	m.zones = {
		"old_town": [Rect2(city.position, Vector2(District.EAST_X - city.position.x, District.SOUTH_Z - city.position.y))],
		"downtown": [Rect2(District.EAST_X, city.position.y, city.end.x - District.EAST_X, District.MAIN_Z - city.position.y)],
		"docks": [Rect2(District.EAST_X, District.MAIN_Z, city.end.x - District.EAST_X, District.SOUTH_Z - District.MAIN_Z)],
		"suburbs": [Rect2(city.position.x, District.SOUTH_Z, District.WIDTH, city.end.y - District.SOUTH_Z)],
	}
	var image := m._blank()
	if layout.terrain is IslandTerrain:
		m._paint_island(image, layout)
	for area: Dictionary in layout.areas:
		m._fill(image, area.rect, AREA)
	for lot: Rect2 in layout.parking:
		m._fill(image, lot, LOT)
	for path: Dictionary in layout.paths:
		m._fill_segment(image, path, PATH)
	for footprint: Dictionary in layout.solid_footprints():
		m._fill(image, footprint.rect, BUILDING)
	for outline: Dictionary in layout.outlines:
		m._fill_polygon(image, outline.points, BUILDING)
	for road: Dictionary in layout.roads:
		m._fill_segment(image, road, ROAD)
	m.texture = ImageTexture.create_from_image(image)
	m._static_icons = _place_icons(places)
	return m


static func _from_greybox(places: Places) -> MapData:
	var m := MapData.new()
	var half := Greybox.SIZE / 2.0
	m.bounds = Rect2(-half, -half, Greybox.SIZE, Greybox.SIZE)
	m.zones = {"old_town": [m.bounds]}
	var image := m._blank()
	var block := Vector2(Greybox.BLOCK_SIZE, Greybox.BLOCK_SIZE)
	for x in Greybox.BLOCKS_X:
		for z in Greybox.BLOCKS_Z:
			m._fill(image, Rect2(Vector2(x, z) - block / 2.0, block), BUILDING)
	m._fill(image, Rect2(-half, -7.0, Greybox.SIZE, 14.0), ROAD)
	m.texture = ImageTexture.create_from_image(image)
	m._static_icons = _place_icons(places)
	return m


## The island under the streets: sea, land shaded by its relief, woods, fields and waters, painted
## coarse (ISLAND_PX a pixel) and scaled up smooth.
func _paint_island(image: Image, layout: EstateLayout) -> void:
	var t := layout.terrain as IslandTerrain
	var n := ceili(bounds.size.x / ISLAND_PX)
	var small := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	var wet := PackedByteArray()
	wet.resize(n * n)
	for y in n:
		for x in n:
			heights[y * n + x] = t.base_at(bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * ISLAND_PX)
	for y in n:
		for x in n:
			var p := bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * ISLAND_PX
			var h := heights[y * n + x]
			var c := GROUND
			if h < WorldMap.SEA_LEVEL:
				c = SEA
				wet[y * n + x] = 1
			elif not t.water_at(p).is_empty():
				c = WATER
				wet[y * n + x] = 1
			else:
				var east := heights[y * n + mini(x + 1, n - 1)] - heights[y * n + maxi(x - 1, 0)]
				var south := heights[mini(y + 1, n - 1) * n + x] - heights[maxi(y - 1, 0) * n + x]
				var light := clampf((south + east) / (4.0 * ISLAND_PX), -0.6, 0.6)
				c = GROUND.lightened(clampf(h / 400.0, 0.0, 0.25)).darkened(light) if light > 0.0 else GROUND.lightened(clampf(h / 400.0, 0.0, 0.25) - light * 0.6)
			small.set_pixel(x, y, c)
	for list: Array in [[layout.forests, WOOD, 0.6], [layout.fields, FIELD, 0.35]]:
		for f: Dictionary in list[0]:
			var r: Rect2 = f.rect
			var lo := Vector2i(((r.position - bounds.position) / ISLAND_PX).round()).clamp(Vector2i.ZERO, Vector2i(n, n))
			var hi := Vector2i(((r.end - bounds.position) / ISLAND_PX).round()).clamp(Vector2i.ZERO, Vector2i(n, n))
			for y in range(lo.y, hi.y):
				for x in range(lo.x, hi.x):
					if wet[y * n + x] == 0:
						small.set_pixel(x, y, small.get_pixel(x, y).lerp(list[1], list[2]))
	small.resize(image.get_width(), image.get_height(), Image.INTERPOLATE_BILINEAR)
	image.blit_rect(small, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)


func _blank() -> Image:
	var image := Image.create_empty(maxi(1, ceili(bounds.size.x / PX)), maxi(1, ceili(bounds.size.y / PX)), false, Image.FORMAT_RGB8)
	image.fill(GROUND)
	return image


## A road or path: its rect when it runs along X or Z, else stamped square by square along its slant.
func _fill_segment(image: Image, seg: Dictionary, colour: Color) -> void:
	var a: Vector2 = seg.from
	var b: Vector2 = seg.to
	if is_equal_approx(a.x, b.x) or is_equal_approx(a.y, b.y):
		_fill(image, EstateLayout.segment_rect(seg), colour)
		return
	var w: float = seg.width
	var steps := ceili(a.distance_to(b) / PX)
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps)
		_fill(image, Rect2(p - Vector2(w, w) / 2.0, Vector2(w, w)), colour)


## Every pixel whose middle lies inside `points` (an outline at any angle).
func _fill_polygon(image: Image, points: PackedVector2Array, colour: Color) -> void:
	var box := OutlineBuilder.bounds(points)
	var from := Vector2i(((box.position - bounds.position) / PX).floor()).max(Vector2i.ZERO)
	var to := Vector2i(((box.end - bounds.position) / PX).ceil()).min(image.get_size())
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			if Geometry2D.is_point_in_polygon(bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * PX, points):
				image.set_pixel(x, y, colour)


func _fill(image: Image, r: Rect2, colour: Color) -> void:
	var px := Rect2i(Vector2i(((r.position - bounds.position) / PX).floor()), Vector2i((r.size / PX).ceil()))
	px = px.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if px.has_area():
		image.fill_rect(px, colour)


static func _place_icons(places: Places) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for field: String in ICONS:
		var icon: Dictionary = ICONS[field]
		if field == "fronts":
			for rival: Variant in places.fronts:
				var front: String = Empire.RIVALS[String(rival)].front if String(rival) in Empire.RIVALS else String(icon.label)
				_add(out, places.fronts[rival], icon.glyph, icon.colour, icon.category, front.left(1).to_upper() + front.substr(1), "")
			continue
		_add(out, places.get(field), icon.glyph, icon.colour, icon.category, icon.label, String(icon.get("heist", "")))
	for id: Variant in places.extra:
		var label := ExtraPlaces.mark_label(String(id))
		if label != "":
			_add(out, places.extra[id], label.left(1).to_upper(), RACKETS, "rackets", label, "")
	return out


static func _add(out: Array[Dictionary], pos: Variant, glyph: String, colour: Color, category: String, label: String, heist: String) -> void:
	# The greybox leaves city-only places (the payphone, the races) at ZERO.
	if pos is Vector3 and pos != Vector3.ZERO:
		out.append({pos = pos, glyph = glyph, colour = colour, category = category, label = label, heist = heist})


## Every icon to draw now, those of hidden categories left out: the places' (a heist the story hasn't
## opened yet dimmed) and the sources'. Each is {pos: Vector3, glyph, colour, category, label, dim: bool}.
func icons(view: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var blockers: Dictionary = view.get("heist_blockers", {})
	for icon in _static_icons:
		if hidden.get(icon.category, false):
			continue
		var shown := icon.duplicate()
		shown.dim = icon.heist != "" and Objective._story_blocked(String(blockers.get(icon.heist, "")))
		out.append(shown)
	for source in _sources.duplicate():
		if not source.is_valid():
			_sources.erase(source)
			continue
		for c: Variant in source.call(view):
			if not (c is Dictionary and c.get("pos") is Vector3):
				continue
			var category := String(c.get("category", "city"))
			if hidden.get(category, false):
				continue
			out.append({pos = c.pos, glyph = String(c.get("glyph", "?")), colour = c.get("colour", CATEGORY_COLOURS.get(category, Color.WHITE)),
				category = category, label = String(c.get("label", "")), dim = false})
	return out


## Where the world point `at` lies on the texture, in pixels.
func to_texture(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z) - bounds.position) / PX


## The district `at` is in, or "" outside every zone.
func zone_at(at: Vector2) -> String:
	for id: String in zones:
		for r: Rect2 in zones[id]:
			if r.has_point(at):
				return id
	return ""


## The shade of a district by who holds it (view.territory[d] = {crew, rival} out of 100): the crew
## green, the rivals red, as strong as the stronger one's control; `strength` scales the alpha.
static func territory_colour(t: Dictionary, strength: float) -> Color:
	var crew := float(t.get("crew", 0))
	var rival := float(t.get("rival", 0))
	if crew <= 0.0 and rival <= 0.0:
		return Color(0, 0, 0, 0)
	var base := Color(0.25, 0.9, 0.35) if crew >= rival else Color(1.0, 0.25, 0.2)
	base.a = clampf(maxf(crew, rival) / 100.0, 0.0, 1.0) * strength
	return base


## Draws one icon at `at` on `canvas`: a dot in its colour with its glyph, faded when `dim`.
static func draw_icon(canvas: CanvasItem, font: Font, at: Vector2, icon: Dictionary, radius: float) -> void:
	var colour: Color = icon.colour
	if icon.get("dim", false):
		colour.a = 0.4
	canvas.draw_circle(at + Vector2(1, 1), radius + 1.5, Color(0, 0, 0, 0.6 * colour.a))
	canvas.draw_circle(at, radius, colour)
	var size := int(radius * 1.4)
	canvas.draw_string(font, at + Vector2(-radius, radius * 0.5), String(icon.glyph), HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0, size, Color(0.05, 0.05, 0.07, colour.a))


## Draws a pin (the player's custom mark) with its point at `at`.
static func draw_pin(canvas: CanvasItem, at: Vector2, size: float) -> void:
	var head := at - Vector2(0, size * 1.6)
	canvas.draw_colored_polygon(PackedVector2Array([at, head + Vector2(-size * 0.6, size * 0.4), head + Vector2(size * 0.6, size * 0.4)]), Color.WHITE)
	canvas.draw_circle(head, size * 0.75, Color.WHITE)
	canvas.draw_circle(head, size * 0.35, Color(0.85, 0.15, 0.2))


## Draws an arrow at `at` pointing along `dir` (screen space, normalised).
static func draw_arrow(canvas: CanvasItem, at: Vector2, dir: Vector2, size: float, colour: Color) -> void:
	var side := Vector2(-dir.y, dir.x)
	var points := PackedVector2Array([at + dir * size, at - dir * size * 0.7 + side * size * 0.7, at - dir * size * 0.3,
		at - dir * size * 0.7 - side * size * 0.7])
	var shadow := PackedVector2Array()
	for p in points:
		shadow.append(p + Vector2(1.5, 1.5))
	canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.6))
	canvas.draw_colored_polygon(points, colour)
