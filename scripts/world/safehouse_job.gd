class_name SafehouseJob
extends WorldJob
## Properties' safehouses in the world: a door in each district (ExtraPlaces safehouse_<id>), marked for
## sale until the crew buys it, then as theirs, with a room behind it (Interiors' "safehouse" rooms).
## At the door, or inside: F buys it, then sleeps there (or does what G picked); G cycles the stash menu
## (stash or take each product, buy the cameras or the hidden compartment); H looks over the weapon
## locker. The map shows each one, for sale or owned. The host stamps a safehouse sleep with every
## other safehouse a player is sleeping in, so each of their districts lies low.

## Seconds between checks of the view for marks to change.
const REFRESH_S := 0.5
const SALE_COLOUR := Color("9aa4ae")

## Safehouse id -> {pad: MeshInstance3D, label: Label3D, camera: Node3D}
var _marks := {}
## The stash menu entry G picked ("sleep", "put:<product>", "take:<product>", "up:<upgrade>") and the
## safehouse it is for.
var _shown := ""
var _shown_for := ""
var _refresh_s := 0.0
## The last ownership the marks were drawn for: id -> [owned, cameras].
var _drawn := {}


func setup(game: Main) -> void:
	super(game)
	name = "SafehouseJob"
	for id: String in Properties.LIST:
		var at := _door(id)
		if at != Vector3.ZERO:
			_marks[id] = _make_mark(at)
	_redraw()
	MapData.add_source(_icons)


func _process(delta: float) -> void:
	_refresh_s -= delta
	if _refresh_s > 0.0:
		return
	_refresh_s = REFRESH_S
	_redraw()


func spot(at: Vector3) -> String:
	for id: String in _marks:
		if near(at, _door(id)):
			return id
	return ""


func act(id := "") -> void:
	if not Properties.LIST.has(id):
		return
	var place := _owned(id)
	if place.is_empty():
		Net.request_op({op = "buy_property", id = id})
		return
	var entry := _shown if _shown_for == id and _shown in _entries(id) else "sleep"
	if entry == "sleep":
		Net.request_op({op = "property_sleep", id = id})
	elif entry.begins_with("put:"):
		var product := entry.trim_prefix("put:")
		var room := int(place.cap) - int(place.stash_units)
		Net.request_op({op = "stash_put", id = id, product = product,
			units = maxi(1, mini(room, int(main.view.get("stock", {}).get(product, {units = 1}).units)))})
	elif entry.begins_with("take:"):
		var product := entry.trim_prefix("take:")
		Net.request_op({op = "stash_take", id = id, product = product, units = maxi(1, int(place.stash.get(product, {units = 1}).units))})
	elif entry.begins_with("up:"):
		Net.request_op({op = "property_upgrade", id = id, what = entry.trim_prefix("up:")})
	elif entry.begins_with("wear:"):
		Net.request_op({op = "wear", id = entry.trim_prefix("wear:")})


## G: the next entry of the stash menu.
func second(id := "") -> bool:
	if not Properties.LIST.has(id):
		return false
	if _owned(id).is_empty():
		var entry: Dictionary = Properties.LIST[id]
		main._say("%s in %s: a bed, a stash for %d units%s. F to buy it." % [entry.name, Districts.name_of(entry.district),
			entry.stash, _perks(entry)])
		return true
	var entries := _entries(id)
	var i := entries.find(_shown) if _shown_for == id else -1
	_shown = entries[(i + 1) % entries.size()]
	_shown_for = id
	main._say("%s: %s (F)." % [Properties.LIST[id].name, _entry_text(id, _shown)])
	return true


## H: the weapon locker of an owned safehouse.
func third(id := "") -> bool:
	if not Properties.LIST.has(id):
		return false
	if _owned(id).is_empty():
		main._say("Buy the %s first (F)." % String(Properties.LIST[id].name).to_lower())
		return true
	var guns: Array = main.view.get("weapons", [])
	if guns.is_empty():
		main._say("Weapon locker: empty racks. The gun dealer can fix that.")
	else:
		main._say("Weapon locker: %s on the rack, oiled and loaded. Everyone takes what they carry." % ", ".join(
			guns.map(func(w: String) -> String: return w.replace("_", " "))))
	return true


func prompt(id := "") -> String:
	if not Properties.LIST.has(id):
		return ""
	var entry: Dictionary = Properties.LIST[id]
	var place := _owned(id)
	if place.is_empty():
		return "F  Buy the %s ($%d %s)   G  What's it like" % [String(entry.name).to_lower(), entry.price, "clean" if entry.clean else "cash"]
	var shown := _shown if _shown_for == id and _shown in _entries(id) else "sleep"
	return "F  %s   G  Stash menu   H  Weapon locker   (stash %d/%d)" % [_entry_text(id, shown), place.stash_units, place.cap]


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var props: Dictionary = view.get("ext", {}).get("props", {})
	var owned: Dictionary = props.get("owned", {})
	for id: String in Properties.LIST:
		var entry: Dictionary = Properties.LIST[id]
		if not owned.has(id):
			lines.append("For sale: %s in %s, $%d %s. Stash %d%s." % [String(entry.name).to_lower(), Districts.name_of(entry.district),
				entry.price, "clean" if entry.clean else "cash", entry.stash, _perks(entry)])
			continue
		var place: Dictionary = owned[id]
		var held: Array[String] = []
		for product: String in place.stash:
			held.append("%d %s" % [place.stash[product].units, Drugs.name_of(product)])
		var extras: Array[String] = []
		if place.cameras:
			extras.append("cameras")
		if place.hidden:
			extras.append("hidden compartment")
		lines.append("Safehouse: %s (%s), stash %d/%d%s%s." % [entry.name, Districts.name_of(entry.district), place.stash_units, place.cap,
			": " + ", ".join(held) if not held.is_empty() else "", "; " + ", ".join(extras) if not extras.is_empty() else ""])
	for id: String in props.get("police", {}):
		lines.append("Police: a warrant for the %s, they come by %s. Move the stash." % [String(Properties.LIST[id].name).to_lower(),
			Main._clock(int(props.police[id]))])
	return lines


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"property_bought":
			return "The %s in %s is yours: a bed to sleep in, a stash the police and the rivals won't look for in your pockets. G there for the stash, E to go in." % [
				String(e.name).to_lower(), Districts.name_of(e.district)]
		"property_upgraded":
			return "%s in at the %s: %s." % [e.upgrade, String(e.name).to_lower(), e.brief]
		"stash_moved":
			if e.put:
				return "Stashed %d %s at the %s (%d/%d)." % [e.units, Drugs.name_of(e.product), String(e.name).to_lower(), e.stashed, e.cap]
			return "Took %d %s out of the %s's stash (%d/%d left)." % [e.units, Drugs.name_of(e.product), String(e.name).to_lower(), e.stashed, e.cap]
		"safehouse_slept":
			return "Slept at the %s till %02d:00. Lying low there cools %s off faster tonight." % [String(e.name).to_lower(),
				main.config.wake_hour, Districts.name_of(Properties.LIST[e.id].district)]
		"safehouse_tipoff":
			var how := "The cameras caught an unmarked car casing it" if e.get("cameras", false) else "A neighbour tipped you off"
			return "%s: the police are coming for the %s by %s. Empty the stash (G there) or lose it." % [how, String(e.name).to_lower(), Main._clock(e.due)]
		"safehouse_raided":
			if int(e.units) == 0:
				return "The police turned the %s over and found nothing." % String(e.name).to_lower()
			var kept := " The hidden compartment kept %d." % e.left if e.get("hidden", false) and int(e.left) > 0 else ""
			return "The police raided the %s: %d units seized.%s" % [String(e.name).to_lower(), e.units, kept]
	return ""


## Host: a safehouse sleep counts every safehouse a player sleeps in (the host's word, never a guest's).
func host_op(op: Dictionary, _peer: int) -> bool:
	if op.get("op") == "property_sleep":
		op.beds = beds_in_use()
	return false


## Host: owned safehouses with a player at the door or inside.
func beds_in_use() -> Array[String]:
	var out: Array[String] = []
	for id: String in _owned_ids():
		for at in _bodies():
			if Main._flat(at, _door(id)) <= Places.REACH * 2.0:
				out.append(id)
				break
	return out


## Host: whether every player stands at a bed: the motel or an owned safehouse, any one each.
func everyone_at_a_bed() -> bool:
	var beds: Array[Vector3] = [main.places.motel]
	for id: String in _owned_ids():
		beds.append(_door(id))
	for at in _bodies():
		if not beds.any(func(bed: Vector3) -> bool: return Main._flat(at, bed) <= Places.REACH * 2.0):
			return false
	return true


# --- helpers ---------------------------------------------------------------------------------

func _door(id: String) -> Vector3:
	return main.places.extra_at(Properties.PLACE_PREFIX + id)


## Owned safehouse `id` in the view, or {}.
func _owned(id: String) -> Dictionary:
	return main.view.get("ext", {}).get("props", {}).get("owned", {}).get(id, {})


func _owned_ids() -> Array:
	return main.view.get("ext", {}).get("props", {}).get("owned", {}).keys()


func _bodies() -> Array[Vector3]:
	var out: Array[Vector3] = [main.player.global_position]
	for puppet: Dictionary in main.puppets.values():
		out.append((puppet.body as Node3D).global_position)
	return out


## The stash menu of owned safehouse `id`: sleep, stash each product in hand, take each one stashed,
## the upgrades not bought yet, and a change into each other outfit the player owns (Wardrobe).
func _entries(id: String) -> Array[String]:
	var place := _owned(id)
	var out: Array[String] = ["sleep"]
	if place.is_empty():
		return out
	if int(place.stash_units) < int(place.cap):
		for product: String in main.view.get("stock", {}):
			out.append("put:" + product)
	for product: String in place.stash:
		out.append("take:" + product)
	for what: String in Properties.UPGRADES:
		if not place.get(what, false):
			out.append("up:" + what)
	var worn := Wardrobe.worn_in(main.view, main.my_profile_id)
	for outfit: String in Wardrobe.owned_in(main.view, main.my_profile_id):
		if outfit != worn:
			out.append("wear:" + outfit)
	return out


func _entry_text(id: String, entry: String) -> String:
	if entry == "sleep":
		return "Sleep here"
	if entry.begins_with("put:"):
		var product := entry.trim_prefix("put:")
		return "Stash your %s (%d in hand)" % [Drugs.name_of(product), int(main.view.get("stock", {}).get(product, {units = 0}).units)]
	if entry.begins_with("take:"):
		var product := entry.trim_prefix("take:")
		return "Take the %s (%d stashed)" % [Drugs.name_of(product), int(_owned(id).stash.get(product, {units = 0}).units)]
	if entry.begins_with("wear:"):
		return "Change into the %s" % String(Wardrobe.OUTFITS[entry.trim_prefix("wear:")].name).to_lower()
	var upgrade: Dictionary = Properties.UPGRADES.get(entry.trim_prefix("up:"), {})
	return "Put in %s, $%d: %s" % [String(upgrade.get("name", "?")).to_lower(), int(upgrade.get("price", 0)), upgrade.get("brief", "")]


static func _perks(entry: Dictionary) -> String:
	var out := ""
	if float(entry.get("lie_low", 1.0)) > 1.0:
		out += ", quiet enough to lie low there better than anywhere"
	if int(entry.get("garage", 0)) > 0:
		out += ", a garage for %d car" % entry.garage
	if int(entry.get("rep", 0)) > 0:
		out += ", an address the street respects (+%d rep a day)" % entry.rep
	return out


## Map icons: every safehouse, owned or for sale.
func _icons(view: Dictionary) -> Array:
	var out := []
	var owned: Dictionary = view.get("ext", {}).get("props", {}).get("owned", {})
	for id: String in _marks:
		var entry: Dictionary = Properties.LIST[id]
		if owned.has(id):
			out.append({pos = _door(id), glyph = "H", colour = MapData.RACKETS, category = "rackets",
				label = "Your %s (stash %d/%d)" % [String(entry.name).to_lower(), owned[id].stash_units, owned[id].cap]})
		else:
			out.append({pos = _door(id), glyph = "H", colour = MapData.SHOPS, category = "shops",
				label = "%s for sale, $%d" % [entry.name, entry.price]})
	return out


## A mark at a safehouse door: the pad, its label and a camera over the door (shown once bought).
func _make_mark(at: Vector3) -> Dictionary:
	var pad := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = Places.REACH
	disc.bottom_radius = Places.REACH
	disc.height = 0.02
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material = mat
	pad.mesh = disc
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	pad.position = Vector3(0, 0.02, 0)
	root.add_child(pad)
	var label := Label3D.new()
	label.font_size = 96
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 5.5, 0)
	root.add_child(label)
	var camera := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.25, 0.2, 0.45)
	box.material = MeshKit.flat(Color("2a2c30"))
	camera.mesh = box
	camera.position = Vector3(0.9, 3.2, 0)
	camera.rotation.x = -0.4
	camera.visible = false
	root.add_child(camera)
	return {pad = pad, label = label, camera = camera, material = mat}


## Brings each mark in line with the view: for sale or the crew's, cameras or not.
func _redraw() -> void:
	for id: String in _marks:
		var place := _owned(id)
		var now := [not place.is_empty(), place.get("cameras", false)]
		if _drawn.get(id, []) == now:
			continue
		_drawn[id] = now
		var m: Dictionary = _marks[id]
		var entry: Dictionary = Properties.LIST[id]
		if place.is_empty():
			(m.label as Label3D).text = "%s FOR SALE\n$%d" % [String(entry.name).to_upper(), entry.price]
			(m.material as StandardMaterial3D).albedo_color = Color(SALE_COLOUR, 0.25)
		else:
			(m.label as Label3D).text = "SAFEHOUSE\n%s" % String(entry.name).to_upper()
			(m.material as StandardMaterial3D).albedo_color = Color(HustleDressing.MARK_COLOUR, 0.35)
		(m.camera as Node3D).visible = place.get("cameras", false)
