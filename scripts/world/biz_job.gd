class_name BizJob
extends WorldJob
## The businesses as places to walk into (Biz, plans/18-full-game-pass.md business-depth). Each one
## owned gets a mark at its ExtraPlaces address ("biz_<id>"), charred while torched. There F builds it
## up a level (or pays the builders when it is torched) and G uses its special: the laundromat washes by
## hand (WashMinigame), the pizzeria hands over a delivery (Gigs "pizza_drop": a box to a drop, F there
## before it goes cold), the taxi firm and the nightclub say what they do for you. At the car wash, once
## it is yours, F hands over dirty cash as before and G washes by hand. Phone lines, map icons and the
## tracked objective for the box come from here too.

## Gigs' block in the view's ext.
const GIGS_KEY := "gigs"
const FRONT := "front"
const DROP := "drop"
const PLACE_PREFIX := "biz_"
## The box goes to a drop or a front door at least this far (m) from the pizzeria, when there is one.
const DROP_MIN := 80.0
## The box pays in full in the first half of its time, falling to PIZZA_LATE at the end.
const PIZZA_LATE := 0.5
## How often (s) the marks are checked against what is owned and torched.
const MARK_CHECK_S := 0.5
const CHAR_COLOUR := Color("1d1a18")

var _wash: WashMinigame
var _marks: Node3D
## "<id>:<torched>" for each mark standing now, to rebuild them only when it changes.
var _marked: Array[String] = []
var _mark_s := 0.0


func setup(game: Main) -> void:
	super(game)
	name = "BizJob"
	_marks = Node3D.new()
	_marks.name = "BizMarks"
	add_child(_marks)
	Objective.add_source(_objectives)
	MapData.add_source(_icons)


func _process(delta: float) -> void:
	_mark_s -= delta
	if _mark_s > 0.0 or main == null or main.places == null:
		return
	_mark_s = MARK_CHECK_S
	var wanted: Array[String] = []
	for id: String in _owned():
		wanted.append("%s:%s" % [id, _torched(id)])
	if wanted == _marked:
		return
	_marked = wanted
	for child in _marks.get_children():
		child.queue_free()
	for id: String in _owned():
		var at := _place(id)
		if at == Vector3.ZERO:
			continue
		var torched := _torched(id)
		HustleDressing.mark(_marks, at, Businesses.name_of(id).to_upper() + (" (TORCHED)" if torched else ""))
		if torched:
			_char(at)


func spot(at: Vector3) -> String:
	if _pizza_active() and near(at, _drop_point()):
		return DROP
	for id: String in _owned():
		if near(at, _place(id)):
			return id
	if main.view.get("has_front", false) and near(at, main.places.front):
		return FRONT
	return ""


func act(spot_id := "") -> void:
	match spot_id:
		DROP:
			Net.request_op({op = "gig_finish", gig = Biz.PIZZA_GIG, clean = _pizza_clean()})
		FRONT:
			Net.request_op({op = "launder", amount = mini(Main.LAUNDER_STEP, int(main.view.get("cash", 0)))})
		_:
			var b := _biz(spot_id)
			if b.is_empty():
				return
			if _torched(spot_id):
				Net.request_op({op = "biz_repair", id = spot_id})
			elif int(b.upgrade_cost) > 0:
				Net.request_op({op = "biz_upgrade", id = spot_id})
			else:
				main._say("The %s is as big as it gets: $%d washed a night, $%d clean a day." % [b.name, b.capacity, b.income])


func second(spot_id := "") -> bool:
	match spot_id:
		DROP:
			return false
		FRONT, "laundromat":
			if spot_id == "laundromat" and _torched(spot_id):
				main._say("The machines are melted. Repair the laundromat first (F).")
			else:
				_start_wash()
			return true
		"pizzeria":
			_take_pizza()
			return true
	var b := _biz(spot_id)
	if b.is_empty():
		return false
	main._say("%s: %s." % [b.name, b.special] if not _torched(spot_id) else "%s: torched. Nothing runs till it's repaired." % b.name)
	return true


func prompt(spot_id := "") -> String:
	match spot_id:
		DROP:
			return "F  Hand over the pizza box (by %s)" % Main._clock(_pizza_due())
		FRONT:
			return "F  Hand over $%d to wash   G  Wash by hand (%s)" % [Main.LAUNDER_STEP, _hand_left()]
	var b := _biz(spot_id)
	if b.is_empty():
		return ""
	if _torched(spot_id):
		return "%s, torched: F  Repair ($%d)   (it mends by itself by %s)" % [b.name, b.repair_cost, Main._clock(int(b.damaged_until))]
	var up: String = "F  Build it up to level %d ($%d clean)" % [int(b.level) + 1, b.upgrade_cost] if int(b.upgrade_cost) > 0 \
		else "Top level"
	var special := ""
	match spot_id:
		"laundromat":
			special = "   G  Wash by hand (%s)" % _hand_left()
		"pizzeria":
			special = "   G  %s" % _pizza_offer()
		_:
			special = "   G  What it does for you"
	return "%s, level %d/%d: %s%s" % [b.name, b.level, b.max, up, special]


func busy() -> bool:
	return _wash != null


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var block: Dictionary = view.get("ext", {}).get(Biz.KEY, {})
	var owned: Dictionary = block.get("owned", {})
	for id: String in owned:
		var b: Dictionary = owned[id]
		if int(b.damaged_until) >= 0:
			lines.append("%s: torched. Repair it there ($%d) or it mends by itself by %s." % [b.name, b.repair_cost,
				Main._clock(int(b.damaged_until))])
			continue
		var up: String = " Next level $%d clean (F there)." % b.upgrade_cost if int(b.upgrade_cost) > 0 else ""
		lines.append("%s, level %d: washes $%d a night, takes $%d clean a day; %s.%s" % [b.name, b.level, b.capacity, b.income,
			b.special, up])
	if block.get("can_hand", false):
		lines.append("Washing by hand: %d/%d loads tonight, +$%d to the wash (G at the car wash or the laundromat)." % [
			block.hand, block.hand_max, block.hand_amount])
	var gigs: Dictionary = view.get("ext", {}).get(GIGS_KEY, {})
	if gigs.get("active", "") == Biz.PIZZA_GIG:
		lines.append("Pizzeria: a box to a drop by %s (the beacon)." % Main._clock(int(gigs.due)))
	return lines


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"biz_upgraded":
			return "The %s is built up to level %d ($%d clean): it washes $%d a night and takes $%d a day now." % [e.name, e.level,
				e.cost, e.capacity, e.income]
		"biz_repaired":
			if e.get("healed", false):
				return "The %s is open again: the insurance builders finally finished." % e.name
			return "Builders paid $%d %s: the %s is open again." % [e.cost, "dirty, no questions asked" if e.get("dirty", false) else "clean", e.name]
		"business_torched":
			return "Someone torched the %s in the night: word is it was %s. Nothing washed or taken there till it's repaired ($%d), or by %s." % [
				e.name, e.rival, e.repair, Main._clock(int(e.until))]
		"hand_washed":
			return "Washed by hand: +$%d to tonight's wash ($%d so far, %d more load%s tonight)." % [e.amount, e.total, e.left,
				"" if int(e.left) == 1 else "s"]
		"gig_started":
			if e.get("gig") == Biz.PIZZA_GIG:
				return "Pizzeria: a special order, box on the bike rack. Get it to the drop (the beacon) while it's hot."
		"gig_done":
			if e.get("gig") == Biz.PIZZA_GIG:
				return "Pizza delivered: $%d dirty from the box, and $%d clean on the pizzeria's books." % [e.pay, e.get("bonus_clean", 0)]
		"gig_failed":
			if e.get("gig") == Biz.PIZZA_GIG:
				return "The pizza went cold: the customer's not paying, and the pizzeria's not happy."
	return ""


## Opens the hand wash panel when tonight has room for another load.
func _start_wash() -> void:
	if _wash != null:
		return
	var block := _block()
	if int(block.get("hand", 0)) >= int(block.get("hand_max", Biz.HAND_MAX)):
		main._say("Enough washing for one night: %d loads. The bucket's dry till midnight." % Biz.HAND_MAX)
		return
	_wash = WashMinigame.open(main.overlay, randi())
	main._hold_still(true)
	_wash.finished.connect(func(score: float) -> void:
		_wash = null
		main._hold_still(false)
		Net.request_op({op = "hand_wash", score = score}))
	_wash.cancelled.connect(func() -> void:
		_wash = null
		main._hold_still(false))


func _take_pizza() -> void:
	if _pizza_active():
		main._say("The box is on you already: to the drop by %s (the beacon)." % Main._clock(_pizza_due()))
		return
	Net.request_op({op = "gig_start", gig = Biz.PIZZA_GIG})


## G's line at the pizzeria: take a delivery, or when the next one comes.
func _pizza_offer() -> String:
	if _pizza_active():
		return "The box is on you"
	var gig: Dictionary = main.view.get("ext", {}).get(GIGS_KEY, {}).get("list", {}).get(Biz.PIZZA_GIG, {})
	if int(gig.get("ready_at", 0)) > int(main.view.get("minute", 0)):
		return "Next order at %s" % Main._clock(int(gig.ready_at))
	return "Take a delivery ($%d-%d)" % [int(gig.get("pay_min", 0)), int(gig.get("pay_max", 0))]


func _pizza_active() -> bool:
	return main.view.get("ext", {}).get(GIGS_KEY, {}).get("active", "") == Biz.PIZZA_GIG


func _pizza_due() -> int:
	return int(main.view.get("ext", {}).get(GIGS_KEY, {}).get("due", -1))


## How hot the box is: 1 in the first half of its time, falling to PIZZA_LATE at the end.
func _pizza_clean() -> float:
	var minutes := int(Gigs.LIST[Biz.PIZZA_GIG].minutes)
	var started := _pizza_due() - minutes
	var spent := float(int(main.view.get("minute", started)) - started) / minutes
	if spent <= 0.5:
		return 1.0
	return clampf(lerpf(1.0, PIZZA_LATE, (spent - 0.5) / 0.5), PIZZA_LATE, 1.0)


## Where this box goes: picked from the due minute, so every player sees the same drop.
func _drop_point() -> Vector3:
	var points: Array[Vector3] = []
	points.append_array(main.places.drops)
	points.append_array(main._house_doors)
	if points.is_empty():
		return Vector3.ZERO
	var from := _place("pizzeria")
	var far := points.filter(func(at: Vector3) -> bool: return from == Vector3.ZERO or Main._flat(at, from) >= DROP_MIN)
	if not far.is_empty():
		points.assign(far)
	return points[posmod(_pizza_due() * 31 + 7, points.size())]


func _objectives(_main: Main, _view: Dictionary) -> Array:
	if not _pizza_active():
		return []
	return [{pos = _drop_point(), label = "Deliver the pizza", kind = "job", due = _pizza_due()}]


func _icons(_view: Dictionary) -> Array:
	var out := []
	if main == null or main.places == null:
		return out
	for id: String in _owned():
		out.append({pos = _place(id), glyph = Businesses.name_of(id).left(1), category = "rackets",
			label = Businesses.name_of(id) + (" (torched)" if _torched(id) else "")})
	if _pizza_active():
		out.append({pos = _drop_point(), glyph = "P", category = "rackets", label = "Pizza drop"})
	return out


## "2/4 tonight", or "done tonight".
func _hand_left() -> String:
	var block := _block()
	if int(block.get("hand", 0)) >= int(block.get("hand_max", Biz.HAND_MAX)):
		return "done for tonight"
	return "%d/%d tonight" % [int(block.get("hand", 0)), int(block.get("hand_max", Biz.HAND_MAX))]


## A heap of burnt beams and a scorch at a torched business's mark: no collision, dressing only.
func _char(at: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = CHAR_COLOUR
	mat.roughness = 1.0
	var scorch := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = Places.REACH * 1.3
	disc.bottom_radius = Places.REACH * 1.3
	disc.height = 0.03
	disc.material = mat
	scorch.mesh = disc
	scorch.position = at + Vector3(0, 0.01, 0)
	_marks.add_child(scorch)
	for beam: Array in [[Vector3(-0.6, 0.15, 1.4), Vector3(2.2, 0.25, 0.3), 0.4], [Vector3(0.5, 0.2, 1.7), Vector3(1.8, 0.3, 0.3), -0.7],
			[Vector3(0.0, 0.35, 1.5), Vector3(1.4, 0.25, 0.25), 1.2]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = beam[1]
		box.material = mat
		mesh.mesh = box
		mesh.position = at + beam[0]
		mesh.rotation.y = beam[2]
		_marks.add_child(mesh)


## The biz block of the view: {owned, hand, hand_amount, hand_max, can_hand, pizza}.
func _block() -> Dictionary:
	return main.view.get("ext", {}).get(Biz.KEY, {})


## Owned business `id` as the view shows it, or {}.
func _biz(id: String) -> Dictionary:
	return _block().get("owned", {}).get(id, {})


func _owned() -> Array:
	return main.view.get("businesses", []).filter(func(id: Variant) -> bool: return str(id) in Businesses.LIST)


func _torched(id: String) -> bool:
	return int(_biz(id).get("damaged_until", -1)) >= 0


func _place(id: String) -> Vector3:
	return main.places.extra_at(PLACE_PREFIX + id)
