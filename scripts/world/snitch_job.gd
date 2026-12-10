class_name SnitchJob
extends WorldJob
## The informant hunt in the world (Informant). While a hunt is open, the three suspects are out from
## 20:00 to 23:00, each under a red beacon in a part of town of their own. Each walks the pavements
## (a WalkGraph route): the rat to their district's meet spot (ExtraPlaces meet_<district>), where an
## unmarked car waits, the others to somewhere of no interest. Keep TAIL_NEAR..TAIL_FAR behind one for
## TAIL_S without getting close for SPOTTED_S and the host is asked informant_tail, which says what they
## are. F on a suspect deals with them (informant_handle), G picks how: silence, pay or frame. A suspect
## shot dead is silenced too, and the police hear of a MURDER from whoever fired.
## The shark's cop parks at ExtraPlaces cop_meet: F there hands him a worker as a fall guy (scapegoat),
## G picks who. The host runs the suspects as HostEnemies (group GROUP), so every co-op player tails
## the same people; only in the city (the greybox has no walk graph).

const GROUP := "snitch"
## The hours (in-game minute of the day) the suspects are out.
const NIGHT_FROM := 20 * 60
const NIGHT_TO := 23 * 60
## How far (m) a suspect walks in an in-game minute (a real second): a stroll.
const WALK := 1.4
## A walk starts this far (m, straight) from where it ends.
const ROUTE_MIN := 120.0
const ROUTE_MAX := 200.0
## The host puts a suspect on the street once a player is this near where they'd be.
const SPAWN_REACH := 150.0
## The tail: further than TAIL_NEAR and within TAIL_FAR for TAIL_S; nearer than TAIL_NEAR for
## SPOTTED_S and they make you.
const TAIL_NEAR := 8.0
const TAIL_FAR := 40.0
const TAIL_S := 30.0
const SPOTTED_S := 3.0
## F on a suspect within this.
const REACH := 2.5
## The shark's cop's kerb, and where each district's rat meets the task force.
const COP := "cop_meet"
const MEET := "meet_"
const CAR_KIND := &"sedan"

var _walk: WalkGraph
## Walk node ids by district, built on first use.
var _nodes_in := {}
## "<suspect id>" -> Array[Vector3] for the night of _routes_day.
var _routes := {}
var _routes_day := -1
## Suspect id -> Beacon.
var _beacons := {}
## Host: suspect id -> Pedestrian put out tonight; ids put out and gone since (dead or freed).
var _bodies := {}
var _gone := {}
var _released := {}
## Host: suspects already dealt with, whose death asks nothing more.
var _handled := {}
## Every player, tonight: suspects who made a tail (and run), and this player's tail on each.
var _spooked := {}
var _tail := {}
var _close := {}
var _tail_sent := {}
var _tailing := false
## The night (in-game day) the lists above are for, or -1 by day.
var _night := -1
## Which way F deals with a suspect (an index into Informant.HOWS), and the worker F gives the cop.
var _how := 0
var _cop_pick := 0
var _cop_car: Car
var _meet_car: Car
var _meet_at := ""


func setup(game: Main) -> void:
	super(game)
	name = "SnitchJob"
	if not main.use_greybox:
		_walk = WalkGraph.from_layout(District.layout())
	if main.enemies != null:
		main.enemies.downed.connect(_on_downed)
	Objective.add_source(_objectives)
	_cop_car = _parked_car(main.places.extra_at(COP), 7331)


# --- the keys --------------------------------------------------------------------------

func spot(at: Vector3) -> String:
	if near(at, main.places.extra_at(COP)):
		return "cop"
	if not _is_night():
		return ""
	for s: Dictionary in _live():
		var body: Variant = _body_of(s.id)
		if body != null and not body.is_dead() and Main._flat(at, body.global_position) <= REACH:
			return "s:%s" % s.id
	return ""


func act(spot_id := "") -> void:
	if spot_id == "cop":
		var worker := _cop_worker()
		if worker.is_empty():
			main._say("Shark's cop: a fall guy has to be one of yours, and you've no crew.")
			return
		Net.request_op({op = "scapegoat", crew_id = int(worker.id)})
		return
	if spot_id.begins_with("s:"):
		Net.request_op({op = "informant_handle", suspect = spot_id.trim_prefix("s:"), how = Informant.HOWS[_how]})


func second(spot_id := "") -> bool:
	if spot_id == "cop":
		var crew: Array = main.view.get("crew", [])
		if crew.is_empty():
			main._say("Shark's cop: you've no crew to give him.")
			return true
		_cop_pick = (_cop_pick + 1) % crew.size()
		main._say("Shark's cop: %s would do as a fall guy. F: give them up." % _cop_worker().name)
		return true
	if spot_id.begins_with("s:"):
		_how = (_how + 1) % Informant.HOWS.size()
		main._say("%s. F: do it. G: another way." % _how_text(Informant.HOWS[_how]))
		return true
	return false


func prompt(spot_id := "") -> String:
	if spot_id == "cop":
		var worker := _cop_worker()
		if worker.is_empty():
			return "Shark's cop: he takes a fall guy, and you've no crew to give him"
		if int(main.view.get("heat", 0)) < Informant.SCAPEGOAT_MIN_HEAT:
			return "Shark's cop: you're not hot enough to need a fall guy (heat %d)" % int(main.view.get("heat", 0))
		return "F  Give him %s as the fall guy (heat -%d everywhere)   G  Someone else" % [worker.name, Informant.SCAPEGOAT_HEAT]
	if spot_id.begins_with("s:"):
		var s := _suspect(spot_id.trim_prefix("s:"))
		if s.is_empty():
			return ""
		var tag := " (the rat)" if s.get("revealed", false) else " (not the rat)" if s.get("cleared", false) else ""
		return "F  %s%s: %s   G  Another way" % [s.name, tag, _how_text(Informant.HOWS[_how]).to_lower()]
	return ""


func busy() -> bool:
	return _tailing


# --- phone and messages ----------------------------------------------------------------

func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var b: Dictionary = view.get("ext", {}).get(Informant.KEY, {})
	if b.get("active", false):
		lines.append("Rat hunt: someone close to you is talking to the task force. The suspects are out %s to %s (red beacons): tail one %d-%d m back for %d s to see where they go, F on them to deal with it." % [
			Main._clock(NIGHT_FROM), Main._clock(NIGHT_TO), int(TAIL_NEAR), int(TAIL_FAR), int(TAIL_S)])
		for s: Dictionary in b.get("suspects", []):
			var status := " Tailed: the rat." if s.get("revealed", false) else " Not the rat." if s.get("cleared", false) else ""
			lines.append("Suspect: %s (%s, %s): %s.%s" % [s.name, Informant.KIND_NAMES.get(s.kind, s.kind),
				Districts.name_of(s.district), "; ".join(s.tells), status])
		var clues: Array = b.get("clues", [])
		if not clues.is_empty():
			lines.append("Word on the rat: they %s, or they %s. One of those is wrong." % [clues[-1][0], clues[-1][1]])
	if int(b.get("relapse_day", -1)) >= 0:
		lines.append("The rat you paid off may start talking again from day %d." % (int(b.relapse_day) + 1))
	if int(view.get("heat", 0)) >= Informant.SCAPEGOAT_MIN_HEAT and not view.get("crew", []).is_empty():
		lines.append("Shark's cop (his car in Old Town): give him a worker as a fall guy for heat -%d everywhere and the investigation a step back." % Informant.SCAPEGOAT_HEAT)
	return lines


## Host: the lines for the ways a suspect is dealt with, and what that does to their body in the world.
func event_text(e: Dictionary) -> String:
	var id := String(e.get("id", ""))
	match e.get("ev", ""):
		"snitch_silenced":
			_handled[id] = true
			var body: Variant = _bodies.get(id)
			if is_instance_valid(body) and not (body as Pedestrian).is_dead():
				(body as Pedestrian).take_damage((body as Pedestrian).health.hp + 1000.0, null)
			if e.get("right", false):
				return "%s won't be talking to anyone again. The task force lost its source: heat -%d everywhere." % [e.name, int(e.get("heat", 0))]
			return "%s wasn't the rat. The crew saw what happened to one of their own, and the street heard about it." % e.name
		"snitch_paid":
			_handled[id] = true
			_release_id(id)
			if e.get("right", false):
				return "Shark: %s took $%d to forget what they know. Maybe they will." % [e.name, int(e.get("pay", 0))]
			return "%s pocketed your $%d and swore they've told nobody anything. They were telling the truth: not the rat." % [e.name, int(e.get("pay", 0))]
		"snitch_framed":
			_handled[id] = true
			_release_id(id)
			if e.get("right", false):
				return "%s was picked up holding your %s. The task force's source is their suspect now. The street is impressed." % [e.name, e.get("product", "product")]
			return "%s took the fall for something they didn't do, and the rat's still out there. The crew noticed." % e.name
	return ""


func host_op(op: Dictionary, _peer: int) -> bool:
	if op.get("op") != "snitch_spook":
		return false
	var id: Variant = op.get("suspect")
	if id is String and not _suspect(id).is_empty():
		_spooked[id] = true
		_release_id(id)
		Net.broadcast({ev = "snitch_spooked", suspect = id})
	return true


func on_net_event(e: Dictionary) -> bool:
	match e.get("ev", ""):
		"snitch_spooked":
			if e.get("suspect") is String:
				_spooked[e.suspect] = true
			return true
		"snitch_murder":
			_murder()
			return true
	return false


# --- every frame -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	var night := _is_night()
	var key := _day() if night else -1
	if key != _night:
		_night = key
		_spooked.clear()
		_tail.clear()
		_close.clear()
		_tail_sent.clear()
	var live := _live() if night else []
	_show_meet_car(live)
	_show_beacons(live)
	if Net.is_host_or_offline():
		_host_tick(live, night)
	_tail_tick(live, delta)


## Host: puts each suspect on the street once a player is near where they'd be, stops them where
## their walk ends, lets go of those dealt with, and clears them all away at the end of the night.
func _host_tick(live: Array, night: bool) -> void:
	if main.enemies == null or _walk == null:
		return
	if not night:
		if not _bodies.is_empty() or not _gone.is_empty():
			main.enemies.clear(GROUP)
			_bodies.clear()
			_gone.clear()
			_released.clear()
			_handled.clear()
		return
	var ids := live.map(func(s: Dictionary) -> String: return s.id)
	for id: String in _bodies.keys():
		if not is_instance_valid(_bodies[id]):
			_bodies.erase(id)
			_gone[id] = true
			continue
		var p: Pedestrian = _bodies[id]
		if p.is_dead() or _released.has(id):
			continue
		if not id in ids or _spooked.has(id):
			_release(id, p)
		elif not p.beat.is_empty() and Main._flat(p.global_position, p.beat[p.beat.size() - 1]) < 1.5:
			p.beat = PackedVector3Array()
			p.hold = true
	var minutes := _minutes_out()
	for s: Dictionary in live:
		if _bodies.has(s.id) or _gone.has(s.id):
			continue
		var route := _route(s)
		if route.is_empty():
			continue
		var at := _along(route, minutes * WALK)
		if main.enemies.nearest_distance(at) > SPAWN_REACH:
			continue
		var p := main.enemies.spawn({id = "%s:%s" % [GROUP, s.id], seed = int(s.seed), at = at + Vector3(0, 0.05, 0),
			weapon = "", tough = false, health = 100.0, group = GROUP})
		if p == null:
			continue
		_bodies[s.id] = p
		p.beat = _rest(route, minutes * WALK)
		p.hold = p.beat.is_empty()
		if _spooked.has(s.id):
			_release(s.id, p)


## This player's tail on each suspect out tonight.
func _tail_tick(live: Array, delta: float) -> void:
	_tailing = false
	var at := main.player.global_position
	for s: Dictionary in live:
		var id: String = s.id
		if s.get("tailed", false) or _tail_sent.has(id) or _spooked.has(id):
			continue
		var body: Variant = _body_of(id)
		if body == null or body.is_dead():
			continue
		var d := Main._flat(at, body.global_position as Vector3)
		if d < TAIL_NEAR:
			_close[id] = float(_close.get(id, 0.0)) + delta
			if _close[id] >= SPOTTED_S:
				_close[id] = 0.0
				_tail[id] = 0.0
				_spooked[id] = true
				main._say("%s made you. They're spooked for tonight." % s.name)
				Net.request_op({op = "snitch_spook", suspect = id})
			continue
		_close[id] = 0.0
		if d > TAIL_FAR:
			continue
		_tailing = true
		var was := float(_tail.get(id, 0.0))
		_tail[id] = was + delta
		if was == 0.0:
			main._say("You're on %s. Stay %d-%d m back." % [s.name, int(TAIL_NEAR), int(TAIL_FAR)])
		elif was < TAIL_S / 2.0 and _tail[id] >= TAIL_S / 2.0:
			main._say("Still on %s. Halfway there." % s.name)
		if _tail[id] >= TAIL_S:
			_tail_sent[id] = true
			Net.request_op({op = "informant_tail", suspect = id})


## Host: a suspect went down. Shot (or run over) by a player, it's murder to the police; one still
## under suspicion is silenced.
func _on_downed(id: String, group_name: String, by_peer: int) -> void:
	if group_name != GROUP or not Net.is_host_or_offline():
		return
	var sid := id.trim_prefix(GROUP + ":")
	if _handled.has(sid):
		return
	_handled[sid] = true
	if by_peer == 1:
		_murder()
	else:
		Net.tell(by_peer, {ev = "snitch_murder"})
	if _suspect(sid).is_empty():
		return
	var op := {op = "informant_handle", suspect = sid, how = "silence"}
	var body: Variant = _bodies.get(sid)
	if is_instance_valid(body) and main.city != null:
		op.district = District.district_at((body as Pedestrian).global_position)
	Net.request_op(op)


func _murder() -> void:
	if main.wanted != null:
		main.wanted.report(Wanted.Crime.MURDER)
	main._say("Shots in the street and a body on the pavement: someone's called it in.")


# --- the world -------------------------------------------------------------------------

func _show_beacons(live: Array) -> void:
	var shown := {}
	var minutes := _minutes_out()
	for s: Dictionary in live:
		var body: Variant = _body_of(s.id)
		var at := Vector3.ZERO
		if body != null and not body.is_dead():
			at = body.global_position as Vector3
		elif body == null:
			var route := _route(s)
			if not route.is_empty():
				at = _along(route, minutes * WALK)
		if at == Vector3.ZERO:
			continue
		if not _beacons.has(s.id):
			var beacon := Beacon.new()
			add_child(beacon)
			_beacons[s.id] = beacon
		(_beacons[s.id] as Beacon).show_at(at, "hit", main.player.global_position)
		shown[s.id] = true
	for id: String in _beacons.keys():
		if not shown.has(id):
			_beacons[id].queue_free()
			_beacons.erase(id)


## The task force's unmarked car at the rat's meet spot, while the rat is out.
func _show_meet_car(live: Array) -> void:
	var meet := ""
	for s: Dictionary in live:
		if s.get("meet", false):
			meet = MEET + String(s.district)
	if meet == _meet_at:
		return
	if _meet_car != null:
		_meet_car.queue_free()
		_meet_car = null
	_meet_at = meet
	if meet != "":
		_meet_car = _parked_car(main.places.extra_at(meet), 9113)


## A frozen sedan nobody can take (it isn't in Main.cars) at the kerb by `at`, lined up with the
## nearest parking slot and between the cars parked there; null when `at` is nowhere.
func _parked_car(at: Vector3, seed: int) -> Car:
	if at == Vector3.ZERO:
		return null
	var slot := Transform3D(Basis.IDENTITY, Vector3(at.x, 0.6, at.z))
	var best := INF
	for t: Transform3D in main.places.slots:
		var d := Main._flat(t.origin, at)
		if d < best:
			best = d
			slot = t
	var along := Vector3(slot.basis.z.x, 0, slot.basis.z.z).normalized()
	var base := slot.origin
	if best < 30.0 and along != Vector3.ZERO:
		base = slot.origin + along * along.dot(Vector3(at.x, slot.origin.y, at.z) - slot.origin)
	else:
		base = Vector3(at.x, slot.origin.y, at.z)
	var pos := base
	var widest := -1.0
	for step in [0, 2, -2, 4, -4, 6, -6, 8, -8]:
		var p := base + along * float(step)
		var gap := INF
		for t: Transform3D in main.places.slots:
			gap = minf(gap, Main._flat(t.origin, p))
		if gap >= 5.5:
			pos = p
			break
		if gap > widest:
			widest = gap
			pos = p
	var car := CarBuilder.build(CAR_KIND, seed)
	if car == null:
		return null
	car.name = "SnitchCar%d" % seed
	car.freeze = true
	add_child(car)
	car.global_transform = Transform3D(slot.basis, pos)
	return car


## The body of suspect `id` here: the host's Pedestrian, or the guest's puppet of it; null if none.
func _body_of(id: String) -> Variant:
	if Net.is_host_or_offline():
		var p: Variant = _bodies.get(id)
		return p if is_instance_valid(p) else null
	if main.enemies == null:
		return null
	for n: Variant in main.enemies.group(GROUP):
		if is_instance_valid(n) and String(n.id) == "%s:%s" % [GROUP, id]:
			return n
	return null


## Host: stops walking a set route and goes off about their business, away from the nearest player.
func _release(id: String, p: Pedestrian) -> void:
	_released[id] = true
	p.beat = PackedVector3Array()
	p.hold = false
	var near_body := main.enemies.nearest_body(p.global_position)
	p.flee_from(near_body.global_position if near_body != null else p.global_position + Vector3(1, 0, 0))


func _release_id(id: String) -> void:
	var p: Variant = _bodies.get(id)
	if is_instance_valid(p) and not (p as Pedestrian).is_dead() and not _released.has(id):
		_release(id, p as Pedestrian)


# --- routes ----------------------------------------------------------------------------

## Suspect `s`'s walk tonight, start to end; [] without a walk graph. Made once a night per suspect.
func _route(s: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _walk == null or _walk.points.is_empty():
		return out
	if _routes_day != _day():
		_routes_day = _day()
		_routes.clear()
	if _routes.has(s.id):
		return _routes[s.id]
	var nodes := _nodes(String(s.district))
	if nodes.is_empty():
		_routes[s.id] = out
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([String(s.id), int(s.seed), _day()])
	var end := _walk.points[nodes[rng.randi() % nodes.size()]]
	var meet := Vector3.ZERO
	if s.get("meet", false):
		meet = main.places.extra_at(MEET + String(s.district))
		if meet != Vector3.ZERO:
			end = Vector2(meet.x, meet.z)
	var starts: Array[int] = []
	for i in nodes:
		var d := _walk.points[i].distance_to(end)
		if d >= ROUTE_MIN and d <= ROUTE_MAX:
			starts.append(i)
	if starts.is_empty():
		starts = nodes
	var start := _walk.points[starts[rng.randi() % starts.size()]]
	for p in _walk.path(start, end):
		out.append(Vector3(p.x, _walk.height_at(p), p.y))
	if meet != Vector3.ZERO:
		out.append(Vector3(meet.x, _walk.height_at(end), meet.z))
	_routes[s.id] = out
	return out


## The walk graph's nodes in `district` (in the City, not the county that district_at folds into it).
func _nodes(district: String) -> Array[int]:
	if _nodes_in.is_empty():
		for id: String in Districts.LIST:
			var list: Array[int] = []
			_nodes_in[id] = list
		var city := District.RECT.grow(District.CITY_FRINGE)
		for i in _walk.points.size():
			var p := _walk.points[i]
			if not city.has_point(p):
				continue
			var d := District.district_at(Vector3(p.x, 0, p.y))
			if _nodes_in.has(d):
				_nodes_in[d].append(i)
	var out: Array[int] = []
	out.assign(_nodes_in.get(district, []))
	return out


## Where on `route` someone is after walking `dist` metres (its end once walked).
static func _along(route: Array[Vector3], dist: float) -> Vector3:
	if route.is_empty():
		return Vector3.ZERO
	var left := dist
	for i in range(1, route.size()):
		var leg := Main._flat(route[i - 1], route[i])
		if left <= leg:
			return route[i - 1].lerp(route[i], left / leg if leg > 0.0 else 1.0)
		left -= leg
	return route[route.size() - 1]


## The points of `route` still ahead after walking `dist` metres.
static func _rest(route: Array[Vector3], dist: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var left := dist
	for i in range(1, route.size()):
		var leg := Main._flat(route[i - 1], route[i])
		if left < leg:
			out.append(route[i])
		left -= leg
	return out


# --- the view --------------------------------------------------------------------------

func _block() -> Dictionary:
	return main.view.get("ext", {}).get(Informant.KEY, {})


## The suspects of the open hunt, or [].
func _live() -> Array:
	var b := _block()
	return b.get("suspects", []) if b.get("active", false) else []


func _suspect(id: String) -> Dictionary:
	for s: Dictionary in _live():
		if s.id == id:
			return s
	return {}


func _day() -> int:
	return int(main.view.get("minute", 0)) / HustlerConfig.MINUTES_PER_DAY


func _is_night() -> bool:
	var m := int(main.view.get("minute", 0)) % HustlerConfig.MINUTES_PER_DAY
	return m >= NIGHT_FROM and m < NIGHT_TO


## In-game minutes since the suspects came out tonight.
func _minutes_out() -> float:
	return float(int(main.view.get("minute", 0)) % HustlerConfig.MINUTES_PER_DAY - NIGHT_FROM)


static func _how_text(how: String) -> String:
	match how:
		"pay":
			return "Pay them off ($%d)" % Informant.PAY
		"frame":
			return "Frame them (plant %d units)" % Informant.FRAME_UNITS
	return "Silence them"


func _cop_worker() -> Dictionary:
	var crew: Array = main.view.get("crew", [])
	if crew.is_empty():
		return {}
	return crew[_cop_pick % crew.size()]


## The suspects out tonight as Objective candidates, so T can track one.
func _objectives(_main: Main, view: Dictionary) -> Array:
	var out := []
	if not _is_night():
		return out
	var day_start := int(view.get("minute", 0)) / HustlerConfig.MINUTES_PER_DAY * HustlerConfig.MINUTES_PER_DAY
	for s: Dictionary in _live():
		var beacon: Beacon = _beacons.get(s.id)
		if beacon != null and beacon.visible:
			out.append({pos = beacon.global_position, label = "Tail %s" % s.name, kind = "hit", due = day_start + NIGHT_TO})
	return out
