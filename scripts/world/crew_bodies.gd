class_name CrewBodies
extends Node
## The crew as people in the world: each worker stands where their work is, built from the synced view
## (so every co-op player sees the same bodies). Thieves and strippers wait at the garage door, the
## printer's worker beside the printer, dealers on their district's corner (Places.corners) with the
## district's lieutenant beside them, and anyone without orders on the motel steps. Nobody shows while
## jailed, laid up after a beating, or away on a heist.
## Main asks index_at for its "crew_body" spot: F there hears the worker out (line) and C orders them.

## How close (m) the player must stand to a body to talk to it.
const REACH := 2.0
## Side by side this far apart (m) when several stand at one place.
const GAP := 1.5
## Where the row at the garage door and the motel starts, off to the side of the mark so F there still works.
const ROW_START := 4.5
## A lieutenant stands this far (m) from the corner's dealer.
const LIEUTENANT_GAP := 3.0
## The printer's worker stands this far to the printer's side.
const PRINTER_SIDE := 1.4
## Name tags show within this (m).
const TAG_RANGE := 15.0
## How often (s) the view is checked for a changed crew.
const CHECK_S := 0.5
## The idle sway: radians either way, and how fast.
const SWAY := 0.06
const SWAY_HZ := 0.15

var main: Main
## One per standing worker: {ped: Pedestrian, id: crew id, yaw: float, phase: float}.
var _bodies: Array[Dictionary] = []
var _hash := 0
var _check_s := 0.0
var _t := 0.0


func setup(game: Main) -> void:
	main = game
	name = "CrewBodies"


func _process(delta: float) -> void:
	if main == null:
		return
	_t += delta
	for b: Dictionary in _bodies:
		if not is_instance_valid(b.ped):
			continue
		var ped: Pedestrian = b.ped
		if not ped.is_dead() and not ped.is_down():
			ped.face(b.yaw + sin((_t * SWAY_HZ + b.phase) * TAU) * SWAY)
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	var h := _crew_hash(main.view)
	# A body gone (killed and cleared away) comes back with the next check.
	if h != _hash or _bodies.any(func(b: Dictionary) -> bool: return not is_instance_valid(b.ped)):
		_hash = h
		rebuild()


## What decides who stands where: ids, looks, tasks, corners, who's away and the lieutenants.
static func _crew_hash(view: Dictionary) -> int:
	var key := []
	for p: Dictionary in view.get("crew", []):
		key.append([p.id, p.get("seed", p.id), p.name, p.task, p.corner, p.jailed, p.get("benched", false)])
	var territory: Dictionary = view.get("territory", {})
	for d: String in territory:
		key.append([d, territory[d].get("lieutenant_name", "")])
	return hash(key)


## Every body taken down and stood up again from the view.
func rebuild() -> void:
	for b: Dictionary in _bodies:
		if is_instance_valid(b.ped):
			b.ped.queue_free()
	_bodies.clear()
	var spots := placements(main.view, main.places)
	if spots.is_empty():
		return
	# Each body is its own one-node walk graph: held in place, it never walks, and a fright has nowhere to send it.
	var walk := WalkGraph.new()
	for s: Dictionary in spots:
		var at: Vector3 = s.at
		walk.points.append(Vector2(at.x, at.z))
		walk.neighbours.append(PackedInt32Array([walk.points.size() - 1]))
	for i in spots.size():
		var s: Dictionary = spots[i]
		var worker: Dictionary = s.worker
		var ped := Pedestrian.spawn(walk, i, int(worker.get("seed", worker.id)))
		ped.name = "Crew_%d" % worker.id
		ped.hold = true
		ped.tough = false
		ped.onlooked = main.player
		ped.set_meta("crew", worker.id)
		add_child(ped)
		ped.global_position = s.at + Vector3(0, GroundBuilder.KERB_HEIGHT + 0.05, 0)
		var yaw := _yaw_to_street(s.at, main.places)
		ped.face(yaw)
		_tag(ped, String(worker.name).get_slice(" ", 0))
		_bodies.append({ped = ped, id = worker.id, yaw = yaw, phase = posmod(int(worker.get("seed", 0)), 100) / 100.0})


## Who stands where in `view` with the world's `places`: [{worker, at}], the hidden left out.
static func placements(view: Dictionary, places: Places) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var crew: Array = view.get("crew", [])
	var lieutenants := {}
	var territory: Dictionary = view.get("territory", {})
	for d: String in territory:
		var who: String = territory[d].get("lieutenant_name", "")
		if who != "":
			lieutenants[who] = d
	var at_garage := 0
	var at_motel := 0
	var at_printer := 0
	var at_flat := 0
	var on_corner := {}
	for worker: Dictionary in crew:
		if hidden(worker):
			continue
		var at := Vector3.ZERO
		if lieutenants.has(worker.name):
			var corner: Vector3 = places.corners.get(lieutenants[worker.name], Vector3.ZERO)
			if corner != Vector3.ZERO:
				at = corner + _side(corner, places) * -LIEUTENANT_GAP
		elif worker.task == "deal":
			var corner: Vector3 = places.corners.get(worker.corner, Vector3.ZERO)
			if corner != Vector3.ZERO:
				var n: int = on_corner.get(worker.corner, 0)
				on_corner[worker.corner] = n + 1
				at = corner + _side(corner, places) * GAP * n
		elif worker.task in ["steal", "strip"]:
			at = places.garage + _side(places.garage, places) * (ROW_START + GAP * at_garage)
			at_garage += 1
		elif worker.task == "print":
			at = places.printer.origin + places.printer.basis.x * (PRINTER_SIDE + GAP * at_printer)
			at_printer += 1
		elif worker.task == "cook":
			at = places.flat + _side(places.flat, places) * (ROW_START + GAP * at_flat)
			at_flat += 1
		else:
			at = places.motel + _side(places.motel, places) * (ROW_START + GAP * at_motel)
			at_motel += 1
		if at != Vector3.ZERO:
			out.append({worker = worker, at = Vector3(at.x, 0, at.z)})
	return out


## Not in the world: in a cell, laid up, or away on a heist.
static func hidden(worker: Dictionary) -> bool:
	return worker.get("jailed", false) or worker.get("benched", false) or String(worker.get("task", "")).begins_with("heist")


## The index in view.crew of the worker whose body stands within REACH of `at`, or `otherwise`.
func index_at(at: Vector3, otherwise := -1) -> int:
	var best := REACH
	var id := -1
	for b: Dictionary in _bodies:
		if not is_instance_valid(b.ped):
			continue
		var ped: Pedestrian = b.ped
		if ped.is_dead():
			continue
		var d := Main._flat(at, ped.global_position)
		if d <= best:
			best = d
			id = b.id
	if id < 0:
		return otherwise
	var crew: Array = main.view.get("crew", [])
	for i in crew.size():
		if crew[i].id == id:
			return i
	return otherwise


## What view.crew[`index`] says when F'd: how their work stands, in their words.
func line(index: int) -> String:
	var view := main.view
	var worker: Dictionary = view.crew[index]
	var first := String(worker.name).get_slice(" ", 0)
	var said := ""
	var held := ""
	var territory: Dictionary = view.get("territory", {})
	for d: String in territory:
		if territory[d].get("lieutenant_name", "") == worker.name:
			held = d
	if held != "":
		said = "I run %s for you. We hold %d%% of it, they hold %d%%." % [Districts.name_of(held),
			territory[held].crew, territory[held].rival]
	else:
		match worker.task:
			"deal":
				said = _dealer_line(view, worker)
			"steal":
				said = "Out for a junker, %d%% of the way to the next one." % roundi(worker.progress * 100)
			"strip":
				said = "Nothing to strip. Bring me a car." if view.get("stolen", 0) == 0 or not view.get("has_garage", false) \
					else "%d cars in, this part's %d%% off." % [view.stolen, roundi(worker.progress * 100)]
			"print":
				if not view.get("has_printer", false):
					said = "No printer to run. Buy one first."
				elif view.get("printing_until", -1) >= 0:
					said = "Batch is running, ready at %s." % Main._clock(view.printing_until)
				else:
					said = "Printer's idle, I'll load the next batch."
			"cook":
				var cook: Dictionary = view.get("ext", {}).get("lab", {}).get("cooks", {}).get(str(worker.id), {})
				if not view.get("has_flat", false):
					said = "No flat, no bench. Rent it and I'll cook."
				elif cook.get("stalled", false):
					said = "Can't cook: the bench is taken or there's no cash for the ingredients."
				elif int(cook.get("next", -1)) >= 0:
					said = "Next batch goes on at %s." % Main._clock(cook.next)
				else:
					said = "Getting the bench ready."
			_:
				said = "Waiting on you. C and I'll get to work."
	var raise := "  I want a raise (C)." if worker.get("raise_asked", false) else ""
	return "%s: %s $%d a day.%s" % [first, said, worker.wage, raise]


## A dealer's word: what's left to sell and what it's worth on their corner.
static func _dealer_line(view: Dictionary, worker: Dictionary) -> String:
	var stock: Dictionary = view.get("stock", {})
	if stock.is_empty():
		return "Nothing left to sell on the %s corner. Cook something." % Districts.name_of(worker.corner)
	var units := 0
	var worth := 0
	for product: String in stock:
		var lot: Dictionary = stock[product]
		units += int(lot.units)
		worth += roundi(Drugs.unit_price(product, lot.quality) * Districts.price_mult(worker.corner, product)) * int(lot.units)
	return "%d units left, $%d on me." % [units, worth]


## Along the street at `at`: right of the way the body faces, so a row stands side by side.
static func _side(at: Vector3, places: Places) -> Vector3:
	var yaw := _yaw_to_street(at, places)
	return Vector3(cos(yaw), 0, -sin(yaw))


## The yaw (0 faces -Z) that turns a body at `at` towards the street: its nearest parking slot, where
## the kerb is.
static func _yaw_to_street(at: Vector3, places: Places) -> float:
	var best := Vector3.ZERO
	var best_d := INF
	for slot: Transform3D in places.slots:
		var d := Main._flat(at, slot.origin)
		if d < best_d:
			best_d = d
			best = slot.origin
	if best_d == INF or best_d < 0.01:
		return 0.0
	return atan2(at.x - best.x, at.z - best.z)


## A name tag over the head, seen only within TAG_RANGE.
static func _tag(ped: Pedestrian, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 36
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.position = Vector3(0, Player.HEIGHT + 0.35, 0)
	label.visibility_range_end = TAG_RANGE
	ped.add_child(label)
