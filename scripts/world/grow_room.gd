class_name GrowRoom
extends WorldJob
## The flat's grow room and lab as every player sees it (plans/18-full-game-pass.md, lab-upgrades),
## built in Interiors' "flat" room from the view: each plant's leaves grow from a small sprout to a full
## bush on its pot and yellow when it wants water; the Lab kit bought shows (grow lamp over the plants,
## a rack with more pots, the extractor fan, the second bench, the pill press); a burning bench
## flickers orange. The supply shelf by the door sells the kit (F buy, G next), F at a burning bench
## puts it out, and Tabs are pressed on the print minigame instead of the needle.

const SHELF_SPOT := "shelf"
const FIRE_SPOT := "fire"
## Pots on the floor along the back wall; the rack holds Lab.RACK_SLOTS more above them.
const FLOOR_POTS := 6
const POT := Vector3(0.4, 0.35, 0.4)
const POT_COLOUR := Color("9a5a3a")
## A full-grown plant's leaves; a fresh one is LEAF_MIN of it.
const LEAF := Vector3(0.5, 0.6, 0.5)
const LEAF_MIN := 0.2
const LEAF_GREEN := Color("3e8a2a")
const LEAF_RIPE := Color("5cb83a")
const LEAF_THIRSTY := Color("8f9a32")
const LEAF_DRY := Color("c9b23a")
## Room-local floor centres (Interiors builds the room centred on the flat's mark).
const BENCH := Vector3(0, 0, -0.6)
const BENCH_SIZE := Vector3(2.0, 0.9, 0.7)
const BENCH2 := Vector3(-2.9, 0, -0.6)
const BENCH2_SIZE := Vector3(1.6, 0.9, 0.7)
const PRESS := Vector3(2.4, 0, -0.6)
const FAN := Vector3(4.2, 2.1, -2.4)
## The supply shelf, in the corner left of the door: Interiors furnishes it.
const SHELF := Vector3(-4.0, 0, 2.6)
const SHELF_SIZE := Vector3(0.8, 1.8, 1.0)
const SHELF_COLOUR := Color("5a4632")
const SHELF_REACH := 1.4
const FIRE_REACH := 2.5
## The rack's shelf board height.
const RACK_Y := 1.05
const LAMP_Y := 2.55
const LAMP_COLOUR := Color("ffb8f0")
const REFRESH_S := 0.25

var _room: Node3D
var _size: Vector2
var _leaves: Array[MeshInstance3D] = []
var _kit: Node3D
var _kit_key := ""
var _fan_blades: Node3D
var _fire: CPUParticles3D
var _fire_light: OmniLight3D
var _refresh_s := 0.0
var _shown := 0
var _panel: PrintPanel


func setup(game: Main) -> void:
	super(game)
	name = "GrowRoom"
	_room = main.interiors.room("flat")
	_size = Interiors.ROOMS.flat.size
	for i in FLOOR_POTS + Lab.RACK_SLOTS:
		var leaf := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = LEAF
		var mat := StandardMaterial3D.new()
		mat.albedo_color = LEAF_GREEN
		mat.roughness = 0.9
		mesh.material = mat
		leaf.mesh = mesh
		leaf.visible = false
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_room.add_child(leaf)
		_leaves.append(leaf)
	_kit = Node3D.new()
	_kit.name = "LabKit"
	_room.add_child(_kit)
	_build_fire()


## Where pot `i` stands in a flat room of floor `size` (room-local, the pot's base): the floor row,
## then the rack's.
static func pot_at(i: int, size: Vector2) -> Vector3:
	var back := -size.y / 2.0
	if i < FLOOR_POTS:
		return Vector3(-1.8 + i * 0.9, 0, back + 0.4)
	return Vector3(-1.35 + (i - FLOOR_POTS) * 0.9, RACK_Y + 0.03, back + 0.35)


func spot(at: Vector3) -> String:
	if main.interiors.room_at(at) != "flat":
		return ""
	if _fire_on() and Main._flat(at, _room.global_position + _bench(int(_lab().get("fire_bench", 1)))) <= FIRE_REACH:
		return FIRE_SPOT
	if Main._flat(at, _room.global_position + SHELF) <= SHELF_REACH:
		return SHELF_SPOT
	return ""


func act(spot_id := "") -> void:
	if spot_id == FIRE_SPOT:
		Net.request_op({op = "fire_out"})
		return
	var id: String = Lab.ORDER[_shown]
	if not main.view.get("has_flat", false):
		main._say("Rent the flat first (F at the bench): the kit goes in there.")
	elif _owned(id):
		main._say("The %s is in already. G: the next thing on the shelf." % String(Lab.UPGRADES[id].name).to_lower())
	else:
		Net.request_op({op = "lab_buy", what = id})


func second(spot_id := "") -> bool:
	if spot_id != SHELF_SPOT:
		return false
	_shown = (_shown + 1) % Lab.ORDER.size()
	var id: String = Lab.ORDER[_shown]
	main._say("%s, $%d: %s.%s" % [Lab.UPGRADES[id].name, Lab.UPGRADES[id].price, Lab.brief(id), "  (yours)" if _owned(id) else ""])
	return true


func prompt(spot_id := "") -> String:
	if spot_id == FIRE_SPOT:
		return "F  Put it out!  (%s)" % _left(int(_lab().get("fire_until", -1)))
	var id: String = Lab.ORDER[_shown]
	var item: String = String(Lab.UPGRADES[id].name).to_lower()
	if _owned(id):
		return "Supply shelf: the %s is yours   G  Next" % item
	return "F  Buy the %s ($%d: %s)   G  Next" % [item, Lab.UPGRADES[id].price, Lab.brief(id)]


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if not view.get("has_flat", false):
		return lines
	var lab: Dictionary = view.get("ext", {}).get("lab", {})
	var owned: Array = lab.get("owned", [])
	var kit: Array = owned.map(func(id: String) -> String: return String(Lab.UPGRADES[id].name).to_lower())
	var missing := Lab.ORDER.filter(func(id: String) -> bool: return not id in owned)
	var next: String = "" if missing.is_empty() else "  Next: the %s, $%d (supply shelf by the flat's door)." % [
		String(Lab.UPGRADES[missing[0]].name).to_lower(), Lab.UPGRADES[missing[0]].price]
	lines.append("Lab: %s.%s" % ["no kit yet" if kit.is_empty() else ", ".join(kit), next])
	if int(lab.get("fire_until", -1)) > int(view.get("minute", 0)):
		lines.append("FIRE on the flat's bench: put it out (F at it) by %s or the batch is lost." % Main._clock(lab.fire_until))
	var cook2: Dictionary = lab.get("cook2", {})
	if cook2.get("product", "") != "":
		lines.append("Second bench: %s till %s." % [Drugs.name_of(cook2.product), Main._clock(cook2.ready_at)])
	var cooks: Dictionary = lab.get("cooks", {})
	for worker: Dictionary in view.get("crew", []):
		var c: Dictionary = cooks.get(str(worker.id), {})
		if c.is_empty():
			continue
		var first := String(worker.name).get_slice(" ", 0)
		if c.get("stalled", false):
			lines.append("%s can't cook: give them a free bench and cash for the ingredients." % first)
		elif int(c.get("next", -1)) >= 0:
			lines.append("%s cooks the next batch at %s." % [first, Main._clock(c.next)])
	return lines


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"lab_bought":
			var what: String = {lamp = "Plants grow faster and better under it.", rack = "Room for %d more plants." % Lab.RACK_SLOTS,
				fan = "Fires are half as likely now.", pro_bench = "A second bench: two cooks at once, and better ones.",
				press = "Tabs can be pressed now (G at the bench, after %d cooks)." % int(Drugs.PRODUCTS.tabs.unlock_cooks)}.get(e.what, "")
			return "%s in at the flat ($%d). %s" % [e.name, e.price, what]
		"lab_fire_start":
			return "The %s caught: the bench is on fire! F at it to put it out before %s, or the batch is gone." % [
				Drugs.name_of(e.product), Main._clock(int(e.until))]
		"lab_fire_out":
			return "Fire's out. The %s cooks on, smelling of smoke." % Drugs.name_of(e.product)
		"lab_fire":
			var stock: String = " %d units of %s on the shelf went up with it." % [e.burned, Drugs.name_of(e.product)] if int(e.burned) > 0 else ""
			return "The bench burnt out: the %s batch is lost.%s The neighbours saw the smoke (heat +%d)." % [Drugs.name_of(e.product), stock, e.heat]
		"crew_cooking":
			return "%s put a batch of %s on the bench (%d%%)." % [String(e.name).get_slice(" ", 0), Drugs.name_of(e.product), roundi(float(e.quality) * 100)]
		"crew_cook_stalled":
			return "%s can't cook: %s" % [String(e.name).get_slice(" ", 0), e.why]
	return ""


## H at the flat with a pressed product shown: plays it on the print minigame instead of the needle.
## False when `product` is cooked the usual way.
func press_cook(product: String) -> bool:
	if not Drugs.PRODUCTS[product].get("press", false):
		return false
	if _panel != null:
		return true
	if not _owned(Drugs.PRODUCTS[product].get("needs", "")):
		main._say("%s needs the %s from the supply shelf (by the flat's door)." % [Drugs.name_of(product),
			String(Lab.UPGRADES[Drugs.PRODUCTS[product].needs].name).to_lower()])
		return true
	_panel = PrintPanel.open(main.overlay, randi())
	main._hold_still(true)
	_panel.finished.connect(func(quality: float) -> void:
		main._hold_still(false)
		_panel = null
		Net.request_op({op = "cook", product = product, quality = quality}))
	_panel.cancelled.connect(func() -> void:
		main._hold_still(false)
		_panel = null)
	return true


## The HUD's flat line ends with this: the second bench and a fire.
static func status(view: Dictionary) -> String:
	var lab: Dictionary = view.get("ext", {}).get("lab", {})
	var out := ""
	var cook2: Dictionary = lab.get("cook2", {})
	if cook2.get("product", "") != "":
		out += "   bench 2: %s till %s" % [Drugs.name_of(cook2.product), Main._clock(cook2.ready_at)]
	if int(lab.get("fire_until", -1)) > int(view.get("minute", 0)):
		out += "   FIRE AT THE BENCH!"
	return out


## Whether a cook can start on the second bench, as the view has it.
static func second_bench_free(view: Dictionary) -> bool:
	var lab: Dictionary = view.get("ext", {}).get("lab", {})
	return "pro_bench" in lab.get("owned", []) and lab.get("cook2", {}).get("product", "") == "" and int(lab.get("fire_bench", 0)) != 2


func _process(delta: float) -> void:
	var burning := _fire_on()
	if _fire.emitting != burning:
		_fire.emitting = burning
		_fire_light.visible = burning
		var at := _bench(int(_lab().get("fire_bench", 1))) + Vector3(0, BENCH_SIZE.y + 0.05, 0)
		_fire.position = at
		_fire_light.position = at + Vector3(0, 0.5, 0)
	if burning:
		_fire_light.light_energy = randf_range(1.4, 3.2)
	if _fan_blades != null:
		_fan_blades.rotate_object_local(Vector3.BACK, delta * 9.0)
	_refresh_s -= delta
	if _refresh_s > 0.0:
		return
	_refresh_s = REFRESH_S
	_show_plants()
	var owned: Array = _lab().get("owned", [])
	var key := ",".join(owned)
	if key != _kit_key:
		_kit_key = key
		_build_kit(owned)


func _show_plants() -> void:
	var flat: Dictionary = main.view.get("flat", {})
	var stages: Array = flat.get("plants_stage", [])
	var thirst: Array = flat.get("plants_thirst", [])
	var rack := _owned("rack")
	for i in _leaves.size():
		var leaf := _leaves[i]
		leaf.visible = i < stages.size() and (i < FLOOR_POTS or rack)
		if not leaf.visible:
			continue
		var stage := clampf(float(stages[i]), 0.0, 1.0)
		var grown := lerpf(LEAF_MIN, 1.0, stage)
		leaf.scale = Vector3.ONE * grown
		leaf.position = pot_at(i, _size) + Vector3(0, POT.y + LEAF.y * grown / 2.0, 0)
		var dry: int = int(thirst[i]) if i < thirst.size() else 0
		var mat := (leaf.mesh as BoxMesh).material as StandardMaterial3D
		mat.albedo_color = LEAF_DRY if dry >= 2 else LEAF_THIRSTY if dry == 1 else LEAF_RIPE if stage >= 1.0 else LEAF_GREEN


## Rebuilds the bought kit's furniture: the lamp, the rack and its pots, the fan, the second bench, the press.
func _build_kit(owned: Array) -> void:
	for child in _kit.get_children():
		child.queue_free()
	_fan_blades = null
	var back := -_size.y / 2.0
	if "lamp" in owned:
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = LAMP_COLOUR
		glow.emission_enabled = true
		glow.emission = LAMP_COLOUR
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		var quad := QuadMesh.new()
		quad.size = Vector2(5.0, 0.5)
		quad.orientation = PlaneMesh.FACE_Y
		quad.material = glow
		var panel := MeshInstance3D.new()
		panel.mesh = quad
		panel.position = Vector3(0.45, LAMP_Y, back + 0.6)
		_kit.add_child(panel)
		_box(Vector3(5.1, 0.06, 0.6), Vector3(0.45, LAMP_Y + 0.03, back + 0.6), Color("2a2a2e"), false)
		for x: float in [-1.8, 2.7]:
			_box(Vector3(0.02, Interiors.HEIGHT - LAMP_Y, 0.02), Vector3(x, LAMP_Y + 0.06, back + 0.6), Color("1a1a1a"), false)
		var light := OmniLight3D.new()
		light.light_color = LAMP_COLOUR
		light.light_energy = 1.2
		light.omni_range = 3.5
		light.position = Vector3(0.45, LAMP_Y - 0.3, back + 0.8)
		_kit.add_child(light)
	if "rack" in owned:
		_box(Vector3(4.2, 0.05, 0.5), Vector3(0, RACK_Y - 0.02, back + 0.35), Color("7a7e84"), true)
		for x: float in [-2.07, 2.07]:
			_box(Vector3(0.05, RACK_Y, 0.05), Vector3(x, 0, back + 0.35), Color("7a7e84"), false)
		for i in Lab.RACK_SLOTS:
			_box(POT, pot_at(FLOOR_POTS + i, _size), POT_COLOUR, false)
	if "fan" in owned:
		_box(Vector3(0.2, 0.7, 0.7), FAN - Vector3(0.05, 0.35, 0), Color("4a4e54"), false)
		_fan_blades = Node3D.new()
		_fan_blades.position = FAN + Vector3(-0.17, 0, 0)
		_fan_blades.rotation.y = PI / 2.0
		_kit.add_child(_fan_blades)
		for a in 3:
			var blade := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.08, 0.28, 0.02)
			mesh.material = MeshKit.flat(Color("c8ccd2"))
			blade.mesh = mesh
			blade.rotation.z = a * TAU / 3.0
			blade.position = Vector3(0, 0.14, 0).rotated(Vector3.FORWARD, -a * TAU / 3.0)
			_fan_blades.add_child(blade)
	if "pro_bench" in owned:
		_box(BENCH2_SIZE, BENCH2, Color("b4bac2"), true)
		_box(Vector3(0.5, 0.25, 0.35), BENCH2 + Vector3(0.3, BENCH2_SIZE.y, 0), Color("3a3c40"), false)
	if "press" in owned:
		_box(Vector3(0.8, 1.1, 0.7), PRESS, Color("5a6470"), true)
		_box(Vector3(0.35, 0.35, 0.35), PRESS + Vector3(0, 1.1, 0), Color("9aa4b0"), false)


## A box of `size` on the floor at room-local `at` (its base centre), solid when `solid`.
func _box(size: Vector3, at: Vector3, colour: Color, solid: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = MeshKit.flat(colour)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at + Vector3(0, size.y / 2.0, 0)
	_kit.add_child(mi)
	if not solid:
		return
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.position = mi.position
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_kit.add_child(body)


func _build_fire() -> void:
	_fire = CPUParticles3D.new()
	_fire.name = "BenchFire"
	_fire.emitting = false
	_fire.amount = 48
	_fire.lifetime = 0.7
	_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fire.emission_box_extents = Vector3(0.7, 0.05, 0.25)
	_fire.direction = Vector3.UP
	_fire.spread = 18.0
	_fire.initial_velocity_min = 0.8
	_fire.initial_velocity_max = 1.8
	_fire.gravity = Vector3(0, 1.2, 0)
	_fire.scale_amount_min = 0.6
	_fire.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.3, 0.95))
	ramp.set_color(1, Color(0.3, 0.05, 0.0, 0.0))
	ramp.add_point(0.45, Color(1.0, 0.4, 0.08, 0.8))
	_fire.color_ramp = ramp
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flame.vertex_color_use_as_albedo = true
	flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.3)
	quad.material = flame
	_fire.mesh = quad
	_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room.add_child(_fire)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color("ff8a30")
	_fire_light.omni_range = 4.0
	_fire_light.visible = false
	_room.add_child(_fire_light)


## Bench `n`'s room-local floor centre (1 the old bench at the mark, 2 the pro bench).
static func _bench(n: int) -> Vector3:
	return BENCH2 if n == 2 else BENCH


func _lab() -> Dictionary:
	return main.view.get("ext", {}).get("lab", {})


func _owned(id: String) -> bool:
	return id in _lab().get("owned", [])


func _fire_on() -> bool:
	return int(_lab().get("fire_until", -1)) > int(main.view.get("minute", 0))


## "20 s left" style time to an in-game minute (one game minute is a real second).
func _left(until: int) -> String:
	return "%d s left" % maxi(0, until - int(main.view.get("minute", 0)))
