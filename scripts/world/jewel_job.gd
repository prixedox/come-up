class_name JewelJob
extends WorldJob
## The jeweller (milestone 11.4, plans/18-full-game-pass.md jewel-club-finales), two ways in.
##
## Loud (the plan's "loud", or nobody planned it): prep "casing", spend CASING_S near the window without
## a gun out or the police after you; prep "getaway_car" is the van's (Main). Finale: F at the window sets
## off the alarm (police on the way) and each F smashes the next case, one per SMASH_S, until every case
## is empty, the grab clock runs out or the player leaves; the take is the share of the cases emptied.
##
## Quiet (planned with G): the extra prep "photos" is taken inside by day, a PHOTO_S hold of F within
## PHOTO_REACH of the camera, the back door and the safe, with no weapon out. Finale, between QUIET_FROM
## and QUIET_TO when the shop is shut: F at the window picks the staff door round the back (PICK_PINS
## pins) and puts the player inside by it. A StealthRun keeps a guard on his round out front and a camera
## on the cases; after PATROL_S the guard walks the case aisle. Each case is a EMPTY_S hold of F to empty
## quietly. Once every player is out of the room the host asks for the take: the share of the cases,
## times DETECTED_MULT if the alarm rang. The alarm makes it loud: glass, one star, and the rest smash.
##
## The cases are the host's: every case emptied or smashed, by anyone, goes through it (op jewel_case)
## and comes back to every player as {ev = "jewel_case", i}, so partners see the same glass.

const CASES := 6
const CASING_S := 30.0
const CASING_REACH := 8.0
const SMASH_S := 1.2
const GRAB_S := 40.0
## The glass is back once nobody's been this near for a while.
const RESTOCK_AWAY := 60.0
const CASES_NODE := "JewelCases"

## The quiet way in only works with the shop shut and the street asleep: from 23:00 to 04:00.
const QUIET_FROM := 23 * 60
const QUIET_TO := 4 * 60
## Pins in the staff door's lock.
const PICK_PINS := 2
## Seconds of F held to empty a case quietly, and to take each photo.
const EMPTY_S := 2.5
const PHOTO_S := 2.0
## How close (m, on the ground) to a case's middle to empty it, and to a photo's subject.
const CASE_REACH := 1.7
const PHOTO_REACH := 2.0
## Seconds into the quiet run before the guard leaves the shop front for the case aisle.
const PATROL_S := 80.0
## The take when the alarm rang on a quiet run.
const DETECTED_MULT := 0.7
## Host: seconds the room stands empty before the quiet run is over and the take asked for.
const EMPTY_ROOM_S := 3.0

## The jeweller's room (Interiors "jewels", 12 x 9 m, its street door on +Z), in the room's own
## coordinates (floor points, x across, z from the back wall at -4.5 to the street door).
## Six glass cases in two rows of three either side of the case aisle (z = AISLE_Z).
const CASE_AT: Array[Vector3] = [Vector3(-3, 0, 0.9), Vector3(0, 0, 0.9), Vector3(3, 0, 0.9),
	Vector3(-3, 0, -1.9), Vector3(0, 0, -1.9), Vector3(3, 0, -1.9)]
const CASE_SIZE := Vector3(1.4, 1.0, 0.6)
const AISLE_Z := -0.5
## A tall display wall between the shop front and the cases, open at both ends.
const DISPLAY_AT := Vector3(0, 0, 1.9)
const DISPLAY_SIZE := Vector3(8.0, 2.4, 0.3)
const DESK_AT := Vector3(1.6, 0, -3.95)
const SAFE_AT := Vector3(-3.5, 0, -4.0)
## The staff door in the back wall: inside it, where a picked lock lets the player in.
const BACK_DOOR_AT := Vector3(4.6, 0, -3.7)
## The camera over the safe's corner, looking out over the cases.
const CAMERA_AT := Vector3(-5.6, 0, -4.1)
const CAMERA_YAW := -2.356
## What the photos prep snaps: id -> {at (room floor point), name}.
const PHOTOS := {
	"camera": {at = Vector3(-5.0, 0, -3.5), name = "camera"},
	"back_door": {at = BACK_DOOR_AT, name = "back door"},
	"safe": {at = Vector3(-3.5, 0, -3.2), name = "safe"},
}
## The night guard's round: along the shop front, behind the display wall.
const GUARD_ROUND: Array[Vector3] = [Vector3(-5, 0, 3.0), Vector3(5, 0, 3.0)]
## His round after PATROL_S: round the display wall and down the case aisle.
const GUARD_AISLE: Array[Vector3] = [Vector3(5, 0, 3.0), Vector3(5, 0, AISLE_Z), Vector3(-5, 0, AISLE_Z), Vector3(-5, 0, 3.0)]
## A second guard (the "extra guard" modifier) keeps the back office.
const EXTRA_GUARD_ROUND: Array[Vector3] = [Vector3(-1.5, 0, -3.0), Vector3(3.0, 0, -3.0)]
const GUARD_SEED := 8101

var casing_s := 0.0
## Seconds left before the police arrive on a loud grab, or -1 when no grab is on.
var grab_s := -1.0
## Which cases are empty, every player's copy of the host's word.
var taken: Array[bool] = []
var _since_smash := 0.0
var _case_root: Node3D
var _run: StealthRun
## The staff door's lock being picked, or null.
var _pick: LockPick
## An F being held: {kind ("case" or "photo"), id, s (held so far), need}, or {}.
var _hold := {}
## The photos this player has taken towards the prep.
var _snapped: Array[String] = []
## The gold on each case in the room, hidden once it's taken.
var _loot: Array[Node3D] = []
## The camera on the wall by day; the quiet run's own camera stands in for it by night.
var _camera_prop: Node3D
var _rng := RandomNumberGenerator.new()
## Host: the quiet run's clock, whether the guard has gone to the aisle, and how long the room's been empty.
var _patrol_s := 0.0
var _rerouted := false
var _empty_s := 0.0


func setup(game: Main) -> void:
	super(game)
	name = "JewelJob"
	_rng.randomize()
	for i in CASES:
		taken.append(false)
	_furnish()
	_run = StealthRun.make(main, "jewels")
	_run.alarm.connect(_on_alarm)
	_run.started.connect(func() -> void: _camera_prop.visible = false)
	_run.stopped.connect(func() -> void: _camera_prop.visible = true)


## Whether the shop is shut for the night (the quiet hours): its street door is locked then.
static func quiet_hours(minute: int) -> bool:
	var m := minute % (24 * 60)
	return m >= QUIET_FROM or m < QUIET_TO


func front_shut() -> bool:
	return quiet_hours(HeistRoom.minute_of_day(main.view))


func at_window() -> bool:
	return near(main.player.global_position, main.places.jewels)


func robbing() -> bool:
	return grab_s >= 0.0


## Cases emptied so far, by anyone.
func smashed() -> int:
	return taken.count(true)


## A job going on in the jeweller's room: a grab, or the quiet run.
func heist_on() -> bool:
	return robbing() or _run.active


func busy() -> bool:
	return robbing() or _pick != null or not _hold.is_empty() or (_run.active and HeistRoom.me_in(main, "jewels"))


func spot(at: Vector3) -> String:
	if main.player == null or _run.spot(at) != "":
		return ""
	var inside := main.interiors.room_at(at) == "jewels"
	if inside and _run.active:
		var i := case_near(at)
		if i >= 0:
			return "case:%d" % i
	if inside and not _run.active and _next_prep() == "photos":
		var photo := photo_near(at)
		if photo != "":
			return "photo:" + photo
	if robbing() and near(at, main.places.jewels):
		return "window"
	# Inside on a quiet job there's no smashing at the counter: the cases are emptied one by one.
	if inside and _quiet():
		return ""
	return "window" if near(at, main.places.jewels) else ""


func act(spot_id := "") -> void:
	if spot_id.begins_with("case:"):
		_act_case(spot_id.trim_prefix("case:").to_int())
	elif spot_id.begins_with("photo:"):
		_act_photo(spot_id.trim_prefix("photo:"))
	elif spot_id == "window":
		_act_window()


func prompt(spot_id := "") -> String:
	if spot_id.begins_with("case:"):
		if _hold.get("kind") == "case":
			return "Emptying the case quietly: %.1f / %.1f s   (keep F held)" % [_hold.s, _hold.need]
		if _run.alarmed:
			return "F  Smash the case (%d/%d out)" % [smashed(), CASES]
		return "F (hold)  Empty the case quietly (%d/%d out)" % [smashed(), CASES]
	if spot_id.begins_with("photo:"):
		var what: String = PHOTOS[spot_id.trim_prefix("photo:")].name
		if _hold.get("kind") == "photo":
			return "Photographing the %s: %.1f / %.1f s   (keep F held)" % [what, _hold.s, _hold.need]
		return "F (hold)  Photograph the %s (%d/%d, no weapon out)" % [what, _snapped.size(), PHOTOS.size()]
	if spot_id != "window":
		return ""
	if _pick != null:
		return "Picking the staff door: pin %d/%d  %s  F when the marker is in the window" % [mini(_pick.pins_set + 1, _pick.pins),
			_pick.pins, PrintPanel.bar(_pick.marker, Vector2(_pick.window_start, _pick.window_start + _pick.window))]
	if robbing():
		return "F  Smash the next case (%d/%d)" % [smashed(), CASES]
	var blocked: bool = main.view.get("heist_blockers", {}).get("jewels", "") != ""
	if _quiet():
		if blocked:
			return "The jeweller's (Tab: what the job needs)"
		if front_shut():
			return "F  Round the back: pick the staff door (%d pins)" % PICK_PINS
		return "The jeweller's: the quiet way in is the staff door, %02d:00-%02d:00" % [QUIET_FROM / 60, QUIET_TO / 60]
	return "The jeweller's (Tab: what the job needs)" if blocked else "F  Smash and grab"


func phone_lines(view: Dictionary) -> Array[String]:
	if _run.active:
		return ["Jeweller: %d of %d cases out%s. Out of the room ends it." % [smashed(), CASES,
			", the alarm's ringing (take x%.1f)" % DETECTED_MULT if _run.alarmed else ""]]
	if HeistRoom.approach(view, "jewels") != "quiet":
		return []
	return ["Jeweller, quiet: in by the staff door %02d:00-%02d:00 (F at the window, %d pins). Hold F %.1f s at a case to empty it; the guard walks the case aisle after %d s." % [
		QUIET_FROM / 60, QUIET_TO / 60, PICK_PINS, EMPTY_S, roundi(PATROL_S * HeistPlans.timer_mult(view, "jewels"))]]


func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"jewel_case":
			_host_case(op, peer)
			return true
		"jewel_in":
			_host_in(peer)
			return true
	return false


func on_net_event(e: Dictionary) -> bool:
	match e.get("ev"):
		"jewel_case":
			var i: Variant = e.get("i")
			if (i is int or i is float) and int(i) >= 0 and int(i) < CASES:
				_take(int(i), String(e.get("how", "smash")))
			return true
		"jewel_restock":
			_restock()
			return true
		"jewel_enter":
			if main.player != null:
				main.player.teleport(_world(BACK_DOOR_AT) + Vector3(0, 0.1, 0))
				main._say("In by the staff door. A guard walks the shop front, a camera watches the cases: hold F at a case to empty it, quietly.")
			return true
	return false


# --- every player ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_since_smash += delta
	if robbing():
		grab_s -= delta
		if not at_window() or grab_s <= 0.0 or smashed() >= CASES:
			_finish()
	elif main.view.get("heist_next", {}).get("jewels", "") == "casing":
		_case(delta)
	if _pick != null:
		if not at_window():
			_pick = null
			main._say("Stopped picking the staff door.")
		else:
			_pick.tick(delta)
	if not _hold.is_empty():
		_tick_hold(delta)
	if _next_prep() != "photos" and not _snapped.is_empty():
		_snapped.clear()
	if Net.is_host_or_offline():
		_host_tick(delta)


func _case(delta: float) -> void:
	if _flat(main.player.global_position, main.places.jewels) > CASING_REACH:
		return
	if main.arsenal.aiming or (main.wanted != null and main.wanted.stars > 0):
		if casing_s > 0.0:
			main._say("Not with a gun out and the street watching: the jeweller's staff look twice. Start over.")
		casing_s = 0.0
		return
	casing_s += delta
	if casing_s >= CASING_S:
		casing_s = 0.0
		main._say("Cased: two cameras, six cases, and the glass isn't the good kind.")
		Net.request_op({op = "heist_prep", heist = "jewels", prep = "casing"})


## F at the window: smash the next case, press a pin of the staff door, or start the job.
func _act_window() -> void:
	if robbing():
		_smash()
		return
	if _pick != null:
		_pick.press()
		if _pick.done():
			_pick = null
			Sfx.ui(&"click")
			Net.request_op({op = "jewel_in"})
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("jewels", "")
	if blocker != "":
		main._say(blocker)
		return
	if _quiet():
		if not front_shut():
			main._say("A quiet job goes in by the staff door once the shop's shut: %02d:00 to %02d:00." % [QUIET_FROM / 60, QUIET_TO / 60])
		elif main.wanted != null and main.wanted.stars > 0:
			main._say("Not with the police on you: lose them first.")
		else:
			_pick = LockPick.new(HustlerConfig.CarTier.JUNKER, int(main.view.get("lockpick", 1)), _rng.randi())
			_pick.pins = PICK_PINS
			main._say("Round the back to the staff door: %d pins. F when the marker is in the window." % PICK_PINS)
		return
	grab_s = GRAB_S * HeistPlans.timer_mult(main.view, "jewels")
	_since_smash = SMASH_S
	Sfx.at(CrimeSounds.ALARM, main.player.global_position)
	if main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
	main._say("The alarm's screaming. Smash the cases (F, F, F): %d s till the police." % roundi(grab_s))
	_smash()


## A loud grab: the next case still full, the host picks which.
func _smash() -> void:
	if _since_smash < SMASH_S or smashed() >= CASES:
		return
	_since_smash = 0.0
	Net.request_op({op = "jewel_case", i = -1, how = "smash"})


func _finish() -> void:
	grab_s = -1.0
	var n := smashed()
	if n == 0:
		main._say("You ran with nothing.")
		return
	Net.request_op({op = "heist_finish", heist = "jewels", clean = float(n) / CASES})


## F at case `i` on the quiet run: hold to empty it, or one smash once the alarm's ringing.
func _act_case(i: int) -> void:
	if i < 0 or i >= CASES or taken[i]:
		return
	if _run.alarmed:
		if _since_smash < SMASH_S:
			return
		_since_smash = 0.0
		Net.request_op({op = "jewel_case", i = i, how = "smash"})
		return
	_hold = {kind = "case", id = str(i), s = 0.0, need = EMPTY_S}


func _act_photo(id: String) -> void:
	if not PHOTOS.has(id):
		return
	var why := _photo_refused()
	if why != "":
		main._say(why)
		return
	if id in _snapped:
		main._say("You've a photo of the %s already." % PHOTOS[id].name)
		return
	_hold = {kind = "photo", id = id, s = 0.0, need = PHOTO_S}


## Why a photo can't be taken now, or "".
func _photo_refused() -> String:
	if main.arsenal.current != &"fists" or main.arsenal.aiming:
		return "Put the weapon away: a customer with a gun out gets no time to take photos."
	if main.wanted != null and main.wanted.stars > 0:
		return "Not with the police after you."
	return ""


## The held F: it goes on while F stays down at the same spot, else it's let go and starts over.
func _tick_hold(delta: float) -> void:
	var here := "%s:%s" % [_hold.kind, _hold.id]
	if not Input.is_action_pressed(&"act") or spot(main.player.global_position) != here:
		_hold = {}
		return
	if _hold.kind == "photo" and _photo_refused() != "":
		main._say(_photo_refused())
		_hold = {}
		return
	_hold.s += delta
	if _hold.s < _hold.need:
		return
	var done := _hold
	_hold = {}
	if done.kind == "case":
		Net.request_op({op = "jewel_case", i = int(done.id), how = "quiet"})
		return
	Sfx.ui(&"click")
	_snapped.append(done.id)
	if _snapped.size() < PHOTOS.size():
		main._say("Snapped the %s (%d of %d)." % [PHOTOS[done.id].name, _snapped.size(), PHOTOS.size()])
		return
	main._say("Camera, staff door, safe: all on film. That's how the night goes in.")
	Net.request_op({op = "heist_prep", heist = "jewels", prep = "photos"})


## Every player: case `i` is empty now (`how`: "quiet" or "smash").
func _take(i: int, how: String) -> void:
	if taken[i]:
		return
	taken[i] = true
	if i < _loot.size():
		_loot[i].visible = false
	var cases := _cases()
	if cases != null and i < cases.get_child_count():
		(cases.get_child(i) as Node3D).visible = false
	if how == "smash":
		var at := _world(CASE_AT[i]) if _run.active else main.places.jewels
		Sfx.at(&"glass_break", at + Vector3(0, 1, 0))
	elif HeistRoom.me_in(main, "jewels"):
		main._say("Case emptied, not a sound: %d of %d." % [smashed(), CASES])


func _restock() -> void:
	for i in CASES:
		taken[i] = false
	for tray in _loot:
		tray.visible = true
	var cases := _cases()
	if cases != null:
		for c: Node3D in cases.get_children():
			c.visible = true


## The alarm on the quiet run (every player): it's loud now for whoever's inside.
func _on_alarm(_reason: String) -> void:
	_hold = {}
	if not HeistRoom.me_in(main, "jewels"):
		return
	Sfx.at(&"glass_break", main.player.global_position + Vector3(0, 1, 0))
	if main.wanted != null and main.wanted.stars == 0:
		main.wanted.report(Wanted.Crime.ASSAULT)
	main._say("Loud now: smash what's left (F at each case) and get out. The take's down to %d%%." % roundi(DETECTED_MULT * 100))


# --- host ----------------------------------------------------------------------------------

func _host_tick(delta: float) -> void:
	if _run.active:
		_patrol_s += delta
		if not _rerouted and _patrol_s >= PATROL_S * HeistPlans.timer_mult(main.view, "jewels"):
			_rerouted = true
			if not _run.guards.is_empty() and not _run.guards[0].is_down() and not _run.alarmed:
				_run.guards[0].reroute(_world_list(GUARD_AISLE))
				main._emit({ev = "done", text = "Footsteps behind the display wall: the guard's coming down the case aisle."})
		if HeistRoom.anyone_in(main, "jewels"):
			_empty_s = 0.0
		else:
			_empty_s += delta
			if _empty_s >= EMPTY_ROOM_S:
				_end_quiet()
		return
	if smashed() > 0 and not robbing() and not HeistRoom.anyone_near(main, main.places.jewels, RESTOCK_AWAY):
		main._emit({ev = "jewel_restock"})


## Host: player `peer` asks to empty or smash a case (`i` -1: the next full one).
func _host_case(op: Dictionary, peer: int) -> void:
	var how: Variant = op.get("how")
	var raw: Variant = op.get("i", -1)
	if not (how is String and how in ["quiet", "smash"] and (raw is int or raw is float)):
		return
	var i := int(raw)
	if i < 0 and how == "smash":
		i = taken.find(false)
	if i < 0 or i >= CASES or taken[i]:
		return
	var at := HeistRoom.peer_pos(main, peer)
	var inside := main.interiors.room_at(at) == "jewels"
	if how == "quiet":
		if not (_run.active and not _run.alarmed and inside and _flat(at, _world(CASE_AT[i])) <= CASE_REACH + 1.0):
			return
	elif not (inside or _flat(at, main.places.jewels) <= Places.REACH + 2.0):
		return
	main._emit({ev = "jewel_case", i = i, how = how})


## Host: player `peer` picked the staff door: the quiet run starts (once) and they're let in.
func _host_in(peer: int) -> void:
	var blocker: String = main.view.get("heist_blockers", {}).get("jewels", "")
	if not _quiet() or blocker != "" or not front_shut():
		Net.tell(peer, {ev = "done", text = blocker if blocker != "" else "The staff door's no use now: the quiet job's after %02d:00." % (QUIET_FROM / 60)})
		return
	if not _run.active:
		_start_quiet()
	Net.tell(peer, {ev = "jewel_enter"})


func _start_quiet() -> void:
	var guards: Array = [{seed = GUARD_SEED, route = _world_list(GUARD_ROUND)}]
	if HeistPlans.extra_guards(main.view, "jewels") > 0:
		guards.append({seed = GUARD_SEED + 1, route = _world_list(EXTRA_GUARD_ROUND)})
	_patrol_s = 0.0
	_rerouted = false
	_empty_s = 0.0
	if smashed() > 0:
		main._emit({ev = "jewel_restock"})
	_run.start({guards = guards, cameras = [{at = _world(CAMERA_AT), yaw = CAMERA_YAW, phase = 0.0}]})


## Host: everyone's out of the room: the run is over and the take is asked for.
func _end_quiet() -> void:
	var n := smashed()
	var detected := _run.alarmed
	_run.stop()
	if n == 0:
		main._emit({ev = "done", text = "Out of the jeweller's with nothing."})
		return
	Net.request_op({op = "heist_finish", heist = "jewels", clean = float(n) / CASES * (DETECTED_MULT if detected else 1.0)})


# --- the room ------------------------------------------------------------------------------

## The full case nearest `at` within CASE_REACH, or -1.
func case_near(at: Vector3) -> int:
	var best := -1
	var best_d := CASE_REACH
	for i in CASES:
		if taken[i]:
			continue
		var d := _flat(at, _world(CASE_AT[i]))
		if d <= best_d:
			best = i
			best_d = d
	return best


## The photo this player still needs within PHOTO_REACH of `at`, or "".
func photo_near(at: Vector3) -> String:
	for id: String in PHOTOS:
		if not id in _snapped and _flat(at, _world(PHOTOS[id].at)) <= PHOTO_REACH:
			return id
	return ""


func _quiet() -> bool:
	return HeistRoom.approach(main.view, "jewels") == "quiet"


func _next_prep() -> String:
	return String(main.view.get("heist_next", {}).get("jewels", ""))


## A point of the jeweller's room in the world.
func _world(local: Vector3) -> Vector3:
	return main.interiors.room("jewels").global_position + local


func _world_list(points: Array[Vector3]) -> Array:
	var out: Array = []
	for p in points:
		out.append(_world(p))
	return out


## The gold on each case and the camera on the wall, in the room Interiors built.
func _furnish() -> void:
	var room := main.interiors.room("jewels")
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("d9b44a")
	gold.metallic = 1.0
	gold.roughness = 0.25
	for i in CASES:
		var tray := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(CASE_SIZE.x - 0.3, 0.1, CASE_SIZE.z - 0.2)
		box.material = gold
		tray.mesh = box
		tray.name = "Loot_%d" % i
		tray.position = CASE_AT[i] + Vector3(0, CASE_SIZE.y + 0.05, 0)
		room.add_child(tray)
		_loot.append(tray)
	_camera_prop = Node3D.new()
	_camera_prop.name = "WallCamera"
	_camera_prop.position = CAMERA_AT + Vector3(0, StealthCamera.MOUNT, 0)
	_camera_prop.rotation.y = CAMERA_YAW
	room.add_child(_camera_prop)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2a2c30")
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.18, 0.16, 0.34)
	head_mesh.material = dark
	head.mesh = head_mesh
	head.rotation.x = -0.35
	_camera_prop.add_child(head)


func _cases() -> Node3D:
	if _case_root == null:
		_case_root = main.find_child(CASES_NODE, true, false) as Node3D
	return _case_root


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
