class_name MapData
extends RefCounted
## What the minimap and the city map draw, built once per world: the streets and buildings painted into
## one texture (1 px = 1 m, Vector2(x, z) with north up), each district's ground for territory shading,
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
## Every street and building painted in, 1 px = 1 m from bounds.position.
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
		_city = _from_layout(District.layout(), main.places)
	return _city


static func _from_layout(layout: EstateLayout, places: Places) -> MapData:
	var m := MapData.new()
	m.bounds = Rect2(Vector2.ZERO, layout.size)
	var west := Rect2(0, 0, District.EAST_X, District.SOUTH_Z)
	m.zones = {
		"old_town": [west],
		"downtown": [Rect2(District.EAST_X, 0, District.WIDTH - District.EAST_X, District.MAIN_Z)],
		"docks": [Rect2(District.EAST_X, District.MAIN_Z, District.WIDTH - District.EAST_X, District.SOUTH_Z - District.MAIN_Z)],
		"suburbs": [Rect2(0, District.SOUTH_Z, District.WIDTH, District.SIZE - District.SOUTH_Z)],
	}
	var image := m._blank()
	for area: Dictionary in layout.areas:
		m._fill(image, area.rect, AREA)
	for lot: Rect2 in layout.parking:
		m._fill(image, lot, LOT)
	for path: Dictionary in layout.paths:
		m._fill(image, EstateLayout.segment_rect(path), PATH)
	for footprint: Dictionary in layout.solid_footprints():
		m._fill(image, footprint.rect, BUILDING)
	for road: Dictionary in layout.roads:
		m._fill(image, EstateLayout.segment_rect(road), ROAD)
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


func _blank() -> Image:
	var image := Image.create_empty(maxi(1, ceili(bounds.size.x)), maxi(1, ceili(bounds.size.y)), false, Image.FORMAT_RGBA8)
	image.fill(GROUND)
	return image


func _fill(image: Image, r: Rect2, colour: Color) -> void:
	var px := Rect2i(Vector2i((r.position - bounds.position).floor()), Vector2i(r.size.ceil()))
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
	return Vector2(at.x, at.z) - bounds.position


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
