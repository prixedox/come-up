class_name GalleryJob
extends WorldJob
## The art gallery, by stealth (milestone 11). Prep "floor_plan": bought from the attendant at the
## gallery's door by day. Finale, at night: inside the gallery a guard walks his round; F by a painting
## lifts it. If the guard sees the player (within SIGHT, inside his cone) the alarm goes, the police come
## and the take is cut to LOUD_CLEAN. Out of the room with at least one painting asks for the take:
## the share of PAINTINGS lifted.

const PAINTINGS := 3
const LIFT_REACH := 1.6
const SIGHT := 7.0
## Cosine of half the guard's view cone (55°).
const SIGHT_COS := 0.57
const LOUD_CLEAN := 0.6
## The guard's round: from -ROUND to +ROUND along the room's x, at this pace (m/s).
const ROUND := 4.5
const PACE := 1.3

var lifted := 0
var loud := false
var guard: Node3D
var _paintings: Array[Node3D] = []
## +1 or -1: which way the guard walks (and looks).
var _dir := 1.0
var _was_inside := false


func setup(game: Main) -> void:
	super(game)
	name = "GalleryJob"
	var room: Node3D = main.interiors.room("gallery")
	var size: Vector2 = Interiors.ROOMS.gallery.size
	# Two on the back wall, one on the left: each a frame round a canvas.
	var hangs := [Vector3(-3.0, 1.6, -size.y / 2.0 + 0.08), Vector3(3.0, 1.6, -size.y / 2.0 + 0.08),
		Vector3(-size.x / 2.0 + 0.08, 1.6, -1.0)]
	var canvases := [Color("b8452f"), Color("2f5fb8"), Color("d8b23a")]
	for i in PAINTINGS:
		var art := Node3D.new()
		art.name = "Painting_%d" % i
		room.add_child(art)
		art.position = hangs[i]
		if i == 2:
			art.rotation.y = PI / 2.0
		_box(art, Vector3(1.3, 1.0, 0.06), Color("6b4a22"))
		var canvas := _box(art, Vector3(1.1, 0.8, 0.07), canvases[i])
		canvas.position.z = 0.01
		_paintings.append(art)
	guard = BodyMesh.build(61)
	guard.name = "GalleryGuard"
	room.add_child(guard)
	guard.position = Vector3(0, 0, 0.8)


## The guard walks his round even when nobody's in; it costs nothing at 40 m down.
func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	guard.position.x += _dir * PACE * delta
	if absf(guard.position.x) >= ROUND:
		guard.position.x = clampf(guard.position.x, -ROUND, ROUND)
		_dir = -_dir
	guard.rotation.y = -_dir * PI / 2.0
	var inside := main.interiors.room_at(main.player.global_position) == "gallery"
	if lifted > 0 and not loud and inside and sees(main.player.global_position):
		_alarm()
	if _was_inside and not inside and lifted > 0:
		_finish()
	_was_inside = inside


## The guard sees `at`: near enough and inside his cone (an empty room hides nothing).
func sees(at: Vector3) -> bool:
	var to := at - guard.global_position
	to.y = 0.0
	if to.length() > SIGHT - Skills.sight_cut_m(SkillEffects.my_level(main, "stealth")):
		return false
	return to.normalized().dot(Vector3(_dir, 0, 0)) >= SIGHT_COS


func active() -> bool:
	return lifted > 0


## At the gallery's door outside, or by a painting inside.
func spot(at: Vector3) -> String:
	if near(at, main.places.gallery):
		return "door"
	return "painting" if painting_near(at) != null else ""


func busy() -> bool:
	return active()


## The painting within reach, or null.
func painting_near(at: Vector3) -> Node3D:
	for art in _paintings:
		if art.visible and Main._flat(at, art.global_position) <= LIFT_REACH:
			return art
	return null


func act(_spot_id := "") -> void:
	var next: String = main.view.get("heist_next", {}).get("gallery", "")
	var night := ShipmentJob.is_night(main.view.minute)
	if next == "floor_plan":
		if night:
			main._say("The gallery's shut. The attendant sells by day.")
		else:
			Net.request_op({op = "heist_prep", heist = "gallery", prep = "floor_plan"})
		return
	var art := painting_near(main.player.global_position)
	if art == null:
		main._say("The paintings are inside (E). Mind the guard's round.")
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("gallery", "")
	if lifted == 0 and blocker != "":
		main._say(blocker)
		return
	if lifted == 0 and not night:
		main._say("Not with visitors in. Come back after %02d:00." % (ShipmentJob.NIGHT_FROM / 60))
		return
	art.visible = false
	lifted += 1
	if sees(main.player.global_position):
		_alarm()
	main._say("Off the wall: %d of %d. Out the door when you've had enough." % [lifted, PAINTINGS])


func _alarm() -> void:
	loud = true
	Sfx.at(CrimeSounds.ALARM, main.player.global_position)
	if main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
	main._say("The guard's seen you! The alarm's going: grab what you can and run.")


func _finish() -> void:
	Net.request_op({op = "heist_finish", heist = "gallery", clean = float(lifted) / PAINTINGS * (LOUD_CLEAN if loud else 1.0)})
	lifted = 0
	loud = false
	for art in _paintings:
		art.visible = true


func prompt(_spot_id := "") -> String:
	if main.view.get("heist_next", {}).get("gallery", "") == "floor_plan":
		return "F  Buy the floor plan from the attendant ($%d, by day)" % Heists.PREPS.floor_plan.price
	if painting_near(main.player.global_position) != null:
		return "F  Lift the painting (night, out of the guard's sight)"
	return "The gallery (Tab: what the job needs)"


func _box(parent: Node3D, size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = MeshKit.flat(colour)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	return mi
