class_name LostCashJob
extends WorldJob
## The old gang's lost cash in the world (LostCash keeps the count): a duffel bag with a stack of notes
## on it at each of SPOTS, out where only the curious go (the Spire's summit, Starfall Crater's floor,
## Castle Hill, the Cape's tip, the Ship Graveyard beach...). Walking within REACH of one claims it; found
## ones vanish for every player. Only on the island map.

## Where each bundle lies (world XZ, on the ground), by id. LostCash.COUNT of them, all on the main island:
## nobody swims and the isles have no causeway or ferry yet (plans/20-island-v5 decision 4), so Fort Rook,
## Gull Isle, Seal Rocks and Ember Isle get theirs back when one reaches them.
const SPOTS: Array[Vector2] = [
	Vector2(2030, 797), Vector2(2900, 1630), Vector2(700, 1933), Vector2(1660, 1840), Vector2(1560, 4680),
	Vector2(2100, 300), Vector2(4550, 500), Vector2(4930, 260), Vector2(667, 3797), Vector2(2700, 960),
	Vector2(1240, 1390), Vector2(2600, 2600), Vector2(3760, 1130), Vector2(4700, 1850), Vector2(1400, 4590),
	Vector2(2440, 3120), Vector2(1367, 3883), Vector2(1104, 3800), Vector2(3333, 3000), Vector2(2167, 3000),
	Vector2(867, 3267), Vector2(300, 1647), Vector2(633, 550), Vector2(3433, 467), Vector2(3740, 2620),
]
const REACH := 1.8
const GROUND_FROM := 200.0
const CHECK_S := 0.2
## The bags show this far away: close enough that finding one takes looking.
const VISIBLE := 90.0
const BAG := Color("3f4a3a")
const NOTES := Color("7fbf6a")

var _root: Node3D
var _bags := {}
var _asked := {}
var _grounded := {}
var _s := 0.0


## SPOTS, or the test map's (SliceMap.cash_spots).
static func spots() -> Array[Vector2]:
	return SliceMap.cash_spots() if District.slice else SPOTS


func setup(game: Main) -> void:
	super.setup(game)
	if game.use_greybox or (WorldMap.terrain() == null and not District.slice):
		return
	_root = Node3D.new()
	_root.name = "LostCash"
	game.add_child(_root)
	for id in spots().size():
		var bag := bag_node()
		bag.name = "Bundle%d" % id
		var at := spots()[id]
		bag.position = Vector3(at.x, District.layout().height_at(at) if District.slice else WorldMap.ground_at(at), at.y)
		_root.add_child(bag)
		_bags[id] = bag


func _process(delta: float) -> void:
	if _bags.is_empty():
		return
	for bag: Node3D in _bags.values():
		var notes := bag.get_node("Notes") as Node3D
		notes.rotation.y += delta * 1.5
		notes.position.y = 0.55 + 0.08 * sin(Time.get_ticks_msec() / 400.0)
	_s -= delta
	if _s > 0.0:
		return
	_s = CHECK_S
	for id: Variant in LostCash.found_in(main.view):
		_take(int(id))
	if main.player == null:
		return
	var at := main.player.global_position
	for id: int in _bags:
		var spot: Vector3 = _bags[id].position
		# Placed at start by the bare ground (baking every cell would cost seconds); set on the
		# streamed surface once the player is near enough for its cell to be built.
		if not _grounded.has(id) and Vector2(at.x, at.z).distance_to(Vector2(spot.x, spot.z)) < GROUND_FROM:
			_grounded[id] = true
			spot.y = District.layout().height_at(spots()[id])
			_bags[id].position = spot
		if not _asked.has(id) and Vector2(at.x, at.z).distance_to(Vector2(spot.x, spot.z)) <= REACH and absf(at.y - spot.y) < 3.0:
			_asked[id] = true
			Sfx.ui(&"click")
			Net.request_op({op = "lost_cash_found", id = id})


func _take(id: int) -> void:
	if _bags.has(id):
		_bags[id].queue_free()
		_bags.erase(id)


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"lost_cash_found":
			return "Lost cash: a bag of the old gang's notes, $%d (%d of %d found)." % [e.pay, e.found, e.total]
		"lost_cash_all":
			return "That was the old gang's last bag: $%d more. The island has no money left to hide." % e.bonus
	return ""


func phone_lines(view: Dictionary) -> Array[String]:
	var found := LostCash.found_in(view).size()
	if found == 0:
		return []
	return ["Lost cash: %d of %d bags found round the island." % [found, LostCash.COUNT]]


## A duffel bag with a stack of notes floating and turning over it, lit a little so it shows in shade.
static func bag_node() -> Node3D:
	var node := Node3D.new()
	var bag := MeshKit.add_box(node, "Bag", Vector3(0.7, 0.35, 0.35), Vector3.ZERO, MeshKit.flat(BAG))
	bag.rotation.y = 0.4
	var glow := StandardMaterial3D.new()
	glow.albedo_color = NOTES
	glow.emission_enabled = true
	glow.emission = NOTES
	glow.emission_energy_multiplier = 0.8
	var notes := Node3D.new()
	notes.name = "Notes"
	notes.position.y = 0.55
	node.add_child(notes)
	MeshKit.add_box(notes, "Stack", Vector3(0.32, 0.14, 0.16), Vector3.ZERO, glow)
	for child in node.find_children("*", "GeometryInstance3D", true, false):
		var g := child as GeometryInstance3D
		g.visibility_range_end = VISIBLE
		g.visibility_range_end_margin = 10.0
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return node
