class_name PharmacyJob
extends WorldJob
## The pharmacy's back room, broken into at night for cook precursors (Heists "pharmacy", the stash in
## Precursors). Prep "back_door_key": a copy bought from the night cleaner at the shopfront (ExtraPlaces
## "pharmacy") by day. Finale: F at the shopfront by night lets the player in through the back into Interiors
## "pharmacy" and starts the silent alarm's clock (CLOCK_S, the run's modifiers apply). F at a shelf sweeps
## its stock into a bag (TAKE_S, standing at it). Going out (E) or the clock running out ends it: heist_finish
## with clean = the share of SHELVES cleared, and the clock running out brings a wanted star as well.
## H at the flat's bench sets a box of precursors out for the cook (arm_cook).

const PLACE := "pharmacy"
const HEIST := "pharmacy"
## Seconds before the silent alarm brings the police.
const CLOCK_S := 35.0
## Seconds standing at a shelf to sweep it.
const TAKE_S := 1.2
## How close (m) to a shelf's front the player must stand.
const SHELF_REACH := 1.4
## The back room's stock shelves: [floor centre (room-local), size]. Interiors builds them; the job puts the
## stock on their fronts.
const SHELVES := [
	[Vector3(-1.6, 0, -2.65), Vector3(2.0, 1.8, 0.5)],
	[Vector3(1.6, 0, -2.65), Vector3(2.0, 1.8, 0.5)],
	[Vector3(-3.65, 0, -1.2), Vector3(0.5, 1.8, 1.6)],
	[Vector3(-3.65, 0, 1.0), Vector3(0.5, 1.8, 1.6)],
	[Vector3(3.65, 0, -1.2), Vector3(0.5, 1.8, 1.6)],
	[Vector3(3.65, 0, 1.0), Vector3(0.5, 1.8, 1.6)],
]
const STOCK_COLOURS: Array[Color] = [Color("f2f4f6"), Color("7fc6a4"), Color("e8a0a0"), Color("9ab8e8")]

## Seconds left before the police come, or -1 when no run is on.
var clock_s := -1.0
## Which shelves are swept this run.
var taken: Array[bool] = []
## The shelf being swept, or -1, and the seconds it still takes.
var _taking := -1
var _take_s := 0.0
## Each shelf's stock on show, hidden once swept.
var _stock: Array[Node3D] = []


func setup(game: Main) -> void:
	super(game)
	name = "PharmacyJob"
	taken.resize(SHELVES.size())
	taken.fill(false)
	_dress_shelves()
	MapData.add_source(_map_icons)
	Objective.add_source(_objectives)


## A run is on: the player is in the back room with the clock going.
func robbing() -> bool:
	return clock_s >= 0.0


func busy() -> bool:
	return robbing()


## The shopfront's mark on the street.
func mark() -> Vector3:
	return main.places.extra_at(PLACE)


func spot(at: Vector3) -> String:
	if main.interiors.room_at(at) == PLACE:
		if not robbing():
			return ""
		var shelf := _shelf_at(at)
		return "shelf:%d" % shelf if shelf >= 0 else "inside"
	if at.y > mark().y - Interiors.DEPTH / 2.0 and near(at, mark()):
		return "door"
	return ""


func act(spot_id := "") -> void:
	if spot_id == "door":
		_at_door()
	elif spot_id.begins_with("shelf:") and robbing() and _taking < 0:
		var i := int(spot_id.trim_prefix("shelf:"))
		if i >= 0 and i < taken.size() and not taken[i]:
			_taking = i
			_take_s = TAKE_S


func prompt(spot_id := "") -> String:
	if spot_id == "door":
		if _next_prep() == "back_door_key":
			return "F  Buy a copy of the back door key from the night cleaner ($%d, by day)" % Heists.PREPS.back_door_key.price
		return "F  Break in through the back (night)" if _blocker() == "" else "The pharmacy (Tab: what the job needs)"
	if not robbing():
		return ""
	var clock := "%d s till the alarm brings the police" % ceili(clock_s)
	if spot_id.begins_with("shelf:"):
		if _taking >= 0:
			return "Sweeping the shelf... %.1f s   %s" % [maxf(_take_s, 0.0), clock]
		return "F  Sweep the shelf into the bag (%d/%d)   %s" % [_swept(), SHELVES.size(), clock]
	return "Shelves swept %d/%d   %s" % [_swept(), SHELVES.size(), clock]


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var stash: Dictionary = view.get("ext", {}).get(Precursors.KEY, {})
	var units := int(stash.get("units", 0))
	if stash.get("armed", false):
		lines.append("Precursors: a box is on the bench for the next cook (half the ingredients, a cleaner batch). %d more in the stash." % units)
	elif units > 0:
		lines.append("Precursors: %d boxes in the stash. H at the flat's bench sets one out for the cook." % units)
	return lines


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"precursors_taken":
			return "Precursors: %d boxes into the stash (%d in it). H at the bench sets one out: half the ingredients, a cleaner cook." % [
				e.units, e.total]
		"precursor_armed":
			return "A box of precursors on the bench: the next cook costs half and comes out cleaner (%d left)." % e.units
		"precursor_used":
			return "The precursors went into the cook."
	return ""


## H at the flat's bench, as a cook starts: sets a box of precursors out when the stash has one and none
## is out yet (the host checks it again).
static func arm_cook(game: Main) -> void:
	var stash: Dictionary = game.view.get("ext", {}).get(Precursors.KEY, {})
	if int(stash.get("units", 0)) > 0 and not stash.get("armed", false):
		Net.request_op({op = "use_precursor"})


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or not robbing():
		return
	clock_s -= delta
	if _taking >= 0:
		if _shelf_distance(main.player.global_position, _taking) > SHELF_REACH:
			_taking = -1
		else:
			_take_s -= delta
			if _take_s <= 0.0:
				taken[_taking] = true
				_stock[_taking].visible = false
				_taking = -1
				if _swept() >= SHELVES.size():
					main._say("Every shelf's in the bag. Out the way you came (E).")
	if main.interiors.room_at(main.player.global_position) != PLACE:
		_finish(false)
	elif clock_s <= 0.0:
		_finish(true)


## F at the shopfront: buy the key by day, or break in by night.
func _at_door() -> void:
	if robbing():
		return
	if _next_prep() == "back_door_key":
		if ShipmentJob.is_night(main.view.minute):
			main._say("The cleaner only deals between shifts, by day. Come back after %02d:00." % (ShipmentJob.NIGHT_TO / 60))
		else:
			Net.request_op({op = "heist_prep", heist = HEIST, prep = "back_door_key"})
		return
	var blocker := _blocker()
	if blocker != "":
		main._say(blocker)
		return
	if not ShipmentJob.is_night(main.view.minute):
		main._say("The pharmacy's open and full of customers. The back room waits till after %02d:00." % (ShipmentJob.NIGHT_FROM / 60))
		return
	if main.wanted != null and main.wanted.stars > 0:
		main._say("Not with the police on you: lose them first.")
		return
	_start()


func _start() -> void:
	taken.fill(false)
	for box in _stock:
		box.visible = true
	_taking = -1
	clock_s = CLOCK_S * HeistPlans.timer_mult(main.view, HEIST)
	main.player.teleport(main.interiors.door_inside(PLACE) - Vector3(0, 0, 0.8))
	if HeistPlans.start_stars(main.view, HEIST) > 0 and main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
	main._say("The copied key turns. Sweep the shelves (F at each): the silent alarm brings the police in %d s." % ceili(clock_s))


## The run ends: out of the room (`late` false) or out of time (`late`: an alarm and a wanted star).
func _finish(late: bool) -> void:
	clock_s = -1.0
	_taking = -1
	if late:
		Sfx.at(CrimeSounds.ALARM, main.player.global_position)
		if main.wanted != null:
			main.wanted.report(Wanted.Crime.ASSAULT)
	var swept := _swept()
	if swept == 0:
		main._say("You came out with nothing." if not late else "Sirens outside, and nothing in the bag. Run.")
		return
	if late:
		main._say("Sirens outside: the alarm got through. Get the bag away.")
	Net.request_op({op = "heist_finish", heist = HEIST, clean = float(swept) / SHELVES.size()})


func _swept() -> int:
	return taken.count(true)


## The unswept shelf whose front the player at `at` stands nearest, within SHELF_REACH, or -1.
func _shelf_at(at: Vector3) -> int:
	var best := -1
	var best_d := SHELF_REACH
	for i in SHELVES.size():
		if taken[i]:
			continue
		var d := _shelf_distance(at, i)
		if d <= best_d:
			best_d = d
			best = i
	return best


## How far (m, on the floor) `at` is from shelf `i`'s front.
func _shelf_distance(at: Vector3, i: int) -> float:
	var local := at - main.interiors.room(PLACE).global_position
	return Vector2(local.x, local.z).distance_to(_front(i))


## Shelf `i`'s front face centre on the floor (room-local x, z).
static func _front(i: int) -> Vector2:
	var centre: Vector3 = SHELVES[i][0]
	var size: Vector3 = SHELVES[i][1]
	if absf(centre.x) > 3.0:
		return Vector2(centre.x - signf(centre.x) * size.x / 2.0, centre.z)
	return Vector2(centre.x, centre.z + size.z / 2.0)


## The direction shelf `i`'s front faces, into the room.
static func _facing(i: int) -> Vector3:
	var centre: Vector3 = SHELVES[i][0]
	return Vector3(-signf(centre.x), 0, 0) if absf(centre.x) > 3.0 else Vector3(0, 0, 1)


## Puts rows of boxed stock on each shelf's front, one Node3D per shelf.
func _dress_shelves() -> void:
	var room := main.interiors.room(PLACE)
	for i in SHELVES.size():
		var stock := Node3D.new()
		stock.name = "Stock%d" % i
		room.add_child(stock)
		var facing := _facing(i)
		var along := Vector3(facing.z, 0, -facing.x).abs()
		var front := _front(i)
		var width: float = (SHELVES[i][1] as Vector3).dot(along)
		for row in 3:
			for col in 4:
				var mesh := BoxMesh.new()
				mesh.size = Vector3(0.3, 0.22, 0.3)
				mesh.material = MeshKit.flat(STOCK_COLOURS[(i + row + col) % STOCK_COLOURS.size()])
				var box := MeshInstance3D.new()
				box.mesh = mesh
				var offset := (col - 1.5) * width / 4.0
				box.position = Vector3(front.x, 0.5 + row * 0.45, front.y) + along * offset + facing * 0.15
				stock.add_child(box)
		_stock.append(stock)


func _next_prep() -> String:
	return main.view.get("heist_next", {}).get(HEIST, "")


func _blocker() -> String:
	return main.view.get("heist_blockers", {}).get(HEIST, "No such job.")


func _map_icons(_view: Dictionary) -> Array:
	if mark() == Vector3.ZERO:
		return []
	return [{pos = mark(), glyph = "+", colour = MapData.HEISTS, category = "heists", label = "Pharmacy"}]


## Objective candidates: the key to buy, and the break-in a pharmacy tip is waiting on.
func _objectives(_game: Main, view: Dictionary) -> Array:
	if mark() == Vector3.ZERO:
		return []
	var out := []
	if view.get("heist_next", {}).get(HEIST, "") == "back_door_key":
		out.append({pos = mark(), label = "%s: %s" % [Heists.name_of(HEIST), Heists.PREPS.back_door_key.name], kind = "heist", due = -1})
	for o: Variant in view.get("opportunities", []):
		if o is Dictionary and o.get("card") == "pharmacy_tip" and view.get("heist_blockers", {}).get(HEIST, "") == "":
			out.append({pos = mark(), label = "Pharmacy tip: break in by night", kind = "job", due = int(o.get("due", -1))})
	return out
