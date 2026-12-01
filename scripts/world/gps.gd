class_name Gps
extends Node
## The route to the tracked objective (WaypointMarker.target, the one Objective and Main.tracked_index
## pick), drawn as a line on the minimap and the city map. Driving in the city it follows the traffic
## lanes: LaneRoute.find from the lane under the car (the way it faces) to the road nearest the target,
## read-only, cached by (from lane, to lane) and redone every RECOMPUTE_S or when the car strays OFF_ROUTE
## m from the line. On foot or in the greybox (Main.lanes null) it is a straight segment. Within ARRIVE m
## of the player's pin the pin is lifted with a soft chime. Presentation only, each player their own.

## Seconds between fresh lane routes while driving.
const RECOMPUTE_S := 2.0
## Further than this (m) from the line, the route is redone at once.
const OFF_ROUTE := 20.0
## This near the pin (m) the player has reached it.
const ARRIVE := 15.0
## Lane routes kept; the cache is emptied past this.
const CACHE_MAX := 256
## The chime the pin's arrival plays (SoundBank, rendered at setup).
const CHIME := &"gps_chime"
const COLOUR := Color(1.0, 0.86, 0.2)
const SHADOW := Color(0, 0, 0, 0.55)

var main: Main
## The whole route from where it was last worked out, world (x, z); empty with nothing tracked.
var route := PackedVector2Array()
## The part still ahead: the player's position, then the route past the nearest segment.
var ahead := PackedVector2Array()
var _recompute_s := 0.0
var _target := Vector3.INF
var _driving := false
## Vector2i(from lane, to lane) -> PackedInt32Array of lanes.
var _cache := {}
## The pin last seen, and whether the player has been further than ARRIVE from it since it was dropped
## (a pin dropped at their feet waits till they leave and come back).
var _pin := Vector3.ZERO
var _armed := false


func setup(game: Main) -> void:
	main = game
	name = "Gps"
	# The city map pauses the game offline; the route still follows a pin dropped there.
	process_mode = Node.PROCESS_MODE_ALWAYS
	SoundBank.register(CHIME, _chime)
	SoundBank.stream(CHIME)


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	var from := _from()
	_check_pin(from)
	var target := _tracked()
	if target.is_empty() or not (target.get("pos") is Vector3):
		_clear()
		return
	var to: Vector3 = target.pos
	var here := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	var driving := main.lanes != null and main.seat != null and main.seat.car != null
	if not driving:
		_driving = false
		_target = to
		route = PackedVector2Array([here, goal])
		_publish(PackedVector2Array([here, goal]))
		return
	_recompute_s -= delta
	var stray := _distance_to(route, here)
	if not _driving or to != _target or _recompute_s <= 0.0 or stray > OFF_ROUTE or route.size() < 2:
		_driving = true
		_target = to
		_recompute_s = RECOMPUTE_S
		route = lane_route(here, goal, _heading())
	_publish(trim(route, here))


## The tracked objective: WaypointMarker's, or the pin as soon as it is picked (the marker rereads its
## list only while the game runs, and the city map pauses it offline).
func _tracked() -> Dictionary:
	if main.waypoint == null:
		return {}
	if main.waypoint._picked == Objective.PIN_LABEL and main.custom_pin != Vector3.ZERO:
		return {pos = main.custom_pin, label = Objective.PIN_LABEL, kind = "pin", due = -1}
	return main.waypoint.target


## Where the player is: their car's position while they drive.
func _from() -> Vector3:
	return main.seat.car.global_position if main.seat != null and main.seat.car != null else main.player.global_position


## The way the car faces on the map (x, z).
func _heading() -> Vector2:
	if main.seat == null or main.seat.car == null:
		return Vector2.ZERO
	var f := main.seat.car.global_basis * Vector3.FORWARD
	return Vector2(f.x, f.z)


## The polyline from `here` along the lanes to `goal`: the start lane is the nearer lane's own or its
## partner on the same road piece, whichever runs the way `heading` points.
func lane_route(here: Vector2, goal: Vector2, heading: Vector2) -> PackedVector2Array:
	var graph := main.lanes
	if graph == null or graph.lanes.is_empty():
		return PackedVector2Array([here, goal])
	var start := graph.nearest_lane(here)
	var partner := start ^ 1
	if partner < graph.lanes.size() and graph.lanes[partner].piece == graph.lanes[start].piece and heading.length() > 0.01:
		if (graph.lanes[partner].dir as Vector2).dot(heading) > (graph.lanes[start].dir as Vector2).dot(heading):
			start = partner
	var end := graph.nearest_lane(goal)
	var key := Vector2i(start, end)
	var lanes: PackedInt32Array
	if _cache.has(key):
		lanes = _cache[key]
	else:
		lanes = LaneRoute.find(graph, start, goal)
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		_cache[key] = lanes
	var out := PackedVector2Array([here])
	for k in lanes.size():
		var pts: PackedVector2Array = graph.lanes[lanes[k]].points
		var first := _nearest_index(pts, here) if k == 0 else 0
		var last := _nearest_index(pts, goal) if k == lanes.size() - 1 else pts.size() - 1
		for i in range(first, last + 1):
			out.append(pts[i])
	out.append(goal)
	return out


## `points` from `here` on: `here`, then every point after the segment nearest it.
static func trim(points: PackedVector2Array, here: Vector2) -> PackedVector2Array:
	if points.size() < 2:
		return points
	var best := 0
	var best_d := INF
	for k in points.size() - 1:
		var d := here.distance_squared_to(Geometry2D.get_closest_point_to_segment(here, points[k], points[k + 1]))
		if d < best_d:
			best_d = d
			best = k
	return PackedVector2Array([here]) + points.slice(best + 1)


## Metres from `at` to the nearest segment of `points`; INF for no line.
static func _distance_to(points: PackedVector2Array, at: Vector2) -> float:
	var best := INF
	for k in points.size() - 1:
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[k], points[k + 1])))
	return best


static func _nearest_index(points: PackedVector2Array, at: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in points.size():
		var d := points[i].distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = i
	return best


func _publish(points: PackedVector2Array) -> void:
	ahead = points
	if main.minimap != null:
		main.minimap.set_route(points)
	if main.city_map != null:
		main.city_map.set_route(points)


func _clear() -> void:
	_target = Vector3.INF
	_driving = false
	if not route.is_empty() or not ahead.is_empty():
		route = PackedVector2Array()
		_publish(PackedVector2Array())


## Lifts the pin with a chime once the player reaches it (not while the city map, where it is dropped,
## is open).
func _check_pin(from: Vector3) -> void:
	var pin := main.custom_pin
	if pin != _pin:
		_pin = pin
		_armed = false
	if pin == Vector3.ZERO or (main.city_map != null and main.city_map.visible):
		return
	var metres := Main._flat(from, pin)
	if metres > ARRIVE:
		_armed = true
	elif _armed:
		main.custom_pin = Vector3.ZERO
		_pin = Vector3.ZERO
		_armed = false
		Sfx.ui(CHIME)
		main._say("You're at your pin.")


## Two soft sine notes a fifth apart, each a bell's quick swell and slow fade.
static func _chime(_seed: int) -> PackedFloat32Array:
	var low := Synth.envelope(Synth.partials(0.9, [880.0, 1760.0], [1.0, 0.18]), 0.01, 0.2)
	var high := Synth.envelope(Synth.partials(0.9, [1318.5, 2637.0], [1.0, 0.15]), 0.01, 0.2)
	var out := Synth.mix(Synth.silence(1.1), low, 1.0, 0.0)
	out = Synth.mix(out, high, 0.9, 0.14)
	return Synth.normalize(out, 0.3)
