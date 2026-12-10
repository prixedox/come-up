class_name Minimap
extends Control
## The minimap in the bottom-left corner: RADIUS m round the player (or their car), turned with the
## camera so up is the way the view looks. It draws MapData's streets and the districts' territory, the
## places' icons, Gps's route (yellow), the tracked objective (held on the rim when it is further off), the player's pin,
## partners (cyan), police cars (blinking red) and stolen cars (orange), with the player's arrow in the
## middle. Presentation only: it reads Main and the view every player has.

const SIZE := 200.0
## Metres from the middle to the edge.
const RADIUS := 120.0
const MARGIN := 20.0
## Redraws per second.
const RATE := 15.0
const ICON_R := 7.0
## Pixels the rim keeps tracked objectives inside the edge.
const RIM := 10.0
const BACK := Color(0.04, 0.05, 0.06, 0.85)
const BORDER := Color(1, 1, 1, 0.35)
const PARTNER := Color(0.3, 0.95, 1.0)
const POLICE := Color(1.0, 0.2, 0.2)
const POLICE_OFF := Color(0.25, 0.35, 1.0)
const STOLEN := Color(1.0, 0.6, 0.15)
const PLAYER := Color(1, 1, 1)
## How strongly territory tints the minimap (the city map shades it more).
const TERRITORY := 0.2

var main: Main
var map: MapData
var _redraw_s := 0.0
var _time := 0.0
## The GPS route ahead (Gps), world (x, z) from the player on; empty for none.
var _route := PackedVector2Array()


func setup(game: Main) -> void:
	main = game
	map = MapData.of(game)
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = MARGIN
	offset_right = MARGIN + SIZE
	offset_top = -MARGIN - SIZE
	offset_bottom = -MARGIN


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_time += delta
	visible = main.city_map == null or not main.city_map.visible
	_redraw_s -= delta
	if visible and _redraw_s <= 0.0:
		_redraw_s = 1.0 / RATE
		queue_redraw()


## The GPS route to draw (Gps calls it), world (x, z).
func set_route(points: PackedVector2Array) -> void:
	_route = points


## Where the map is centred: the player's car while they drive.
func _from() -> Vector3:
	return main.seat.car.global_position if main.seat != null and main.seat.car != null else main.player.global_position


## The camera's turn: the map turns by it so the view's forward is up.
func _yaw() -> float:
	return main.camera.yaw_pivot.global_rotation.y if main.camera != null else 0.0


## Where world point `at` falls on the minimap.
func _to_screen(at: Vector3, from: Vector3, yaw: float) -> Vector2:
	return size / 2.0 + (Vector2(at.x - from.x, at.z - from.z) * (SIZE / 2.0 / RADIUS)).rotated(yaw)


func _draw() -> void:
	if main == null or map == null or main.player == null:
		return
	var from := _from()
	var yaw := _yaw()
	var scale_m := SIZE / 2.0 / RADIUS
	var centre := size / 2.0
	var here := Vector2(from.x, from.z)
	var box := Rect2(Vector2.ZERO, size)
	draw_rect(box, BACK)
	draw_set_transform(centre, yaw, Vector2(scale_m, scale_m))
	draw_texture_rect(map.texture, Rect2(map.bounds.position - here, map.bounds.size), false)
	var territory: Dictionary = main.view.get("territory", {})
	for id: String in map.zones:
		if territory.has(id):
			var colour := MapData.territory_colour(territory[id], TERRITORY)
			for r: Rect2 in map.zones[id]:
				draw_rect(Rect2(r.position - here, r.size), colour)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_route(from, yaw)
	var font := get_theme_default_font()
	var inside := box.grow(-ICON_R * 0.5)
	for icon in map.icons(main.view):
		var at := _to_screen(icon.pos, from, yaw)
		if inside.has_point(at):
			MapData.draw_icon(self, font, at, icon, ICON_R)
	_draw_cars(from, yaw, box)
	for puppet: Dictionary in main.puppets.values():
		var body: Variant = puppet.get("body")
		if is_instance_valid(body) and body is Node3D:
			var at := _to_screen((body as Node3D).global_position, from, yaw)
			if box.has_point(at):
				draw_circle(at, 5.5, Color(0, 0, 0, 0.6))
				draw_circle(at, 4.5, PARTNER)
	if main.custom_pin != Vector3.ZERO:
		var pin := _to_screen(main.custom_pin, from, yaw)
		if inside.has_point(pin):
			MapData.draw_pin(self, pin, 6.0)
	_draw_tracked(from, yaw)
	var facing := main.seat.car.global_basis * Vector3.FORWARD if main.seat != null and main.seat.car != null else main.player.facing()
	var dir := Vector2(facing.x, facing.z).rotated(yaw)
	MapData.draw_arrow(self, centre, dir.normalized() if dir.length() > 0.01 else Vector2.UP, 8.0, PLAYER)
	var north := centre + Vector2(0, -1).rotated(yaw) * (SIZE / 2.0 - 9.0)
	draw_circle(north, 8.0, Color(0, 0, 0, 0.6))
	draw_string(font, north + Vector2(-8, 5), "N", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 13, Color.WHITE)
	draw_rect(box, BORDER, false, 2.0)


## The GPS route as a 4 px yellow line over a dark edge (the minimap clips what runs off it).
func _draw_route(from: Vector3, yaw: float) -> void:
	if _route.size() < 2:
		return
	var line := PackedVector2Array()
	for p in _route:
		line.append(_to_screen(Vector3(p.x, 0, p.y), from, yaw))
	draw_polyline(line, Gps.SHADOW, 6.0, true)
	draw_polyline(line, Gps.COLOUR, 4.0, true)


## Police cars blink red and blue; stolen cars are orange.
func _draw_cars(from: Vector3, yaw: float, box: Rect2) -> void:
	var police := {}
	if main.dispatch != null:
		var lit := fmod(_time, 0.5) < 0.25
		for unit: Dictionary in main.dispatch.units:
			var car: Variant = unit.get("car")
			if not is_instance_valid(car) or not (car is Node3D) or unit.get("leaving", false):
				continue
			police[car] = true
			var at := _to_screen((car as Node3D).global_position, from, yaw)
			if box.has_point(at):
				draw_rect(Rect2(at - Vector2(4.5, 4.5), Vector2(9, 9)), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), POLICE if lit else POLICE_OFF)
	for car: Node in main.cars.get_children() + main.driven.get_children():
		if not (car is Car) or not car.has_meta("stolen") or car == main.seat.car or police.has(car):
			continue
		var at := _to_screen((car as Car).global_position, from, yaw)
		if box.has_point(at):
			draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), STOLEN)


## The tracked objective (WaypointMarker.target): a diamond in its kind's colour, held on the rim when
## it is beyond the minimap's reach.
func _draw_tracked(from: Vector3, yaw: float) -> void:
	if main.waypoint == null or main.waypoint.target.is_empty():
		return
	var target: Dictionary = main.waypoint.target
	var colour: Color = Beacon.COLOURS.get(target.get("kind", ""), Color.WHITE)
	var centre := size / 2.0
	var at := _to_screen(target.pos, from, yaw)
	var half := centre - Vector2(RIM, RIM)
	var d := at - centre
	var reach := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	if reach < 1.0:
		at = centre + d * reach
	var r := 7.0
	var diamond := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	var shadow := PackedVector2Array()
	for p in diamond:
		shadow.append(p + Vector2(1.5, 1.5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.6))
	draw_colored_polygon(diamond, colour)
	draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color(0, 0, 0, 0.8), 1.0)
