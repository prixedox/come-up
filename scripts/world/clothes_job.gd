class_name ClothesJob
extends WorldJob
## Outfits in the world (Wardrobe): the clothes shop downtown (ExtraPlaces "clothes", marked CLOTHES)
## where G shows the next outfit and F buys it, and the motel (or a safehouse) where G changes into the
## next outfit the player owns. F at the motel still rents a room or sleeps. The host stamps where the
## asking player stands on buy_outfit (at_shop) and wear (at_bed), so a guest can't buy or change
## anywhere else. The HUD names the outfit worn and warns when the police have its description.
##
## Visual: the engine's Player builds its body once from a fixed seed and exposes no setter, so the
## outfit shows on the HUD only (request logged in docs/plans/8-engine-requests.md).

const SHOP := "clothes"
## Spots: the shop's counter, and a bed to change at.
const AT_SHOP := "shop"
const AT_BED := "bed"
## ExtraPlaces ids starting with this are safehouses, where a player may change too.
const SAFEHOUSE_PREFIX := "safehouse"

## The outfit the shop shows (an index into Wardrobe.OUTFITS, never street clothes).
var _shown := 1


func setup(game: Main) -> void:
	super(game)
	name = "ClothesJob"


func spot(at: Vector3) -> String:
	if near(at, main.places.extra_at(SHOP)):
		return AT_SHOP
	return AT_BED if _bed_near(at) else ""


func act(spot_id := "") -> void:
	if spot_id == AT_SHOP:
		Net.request_op({op = "buy_outfit", id = _shown_id()})
	elif _at_motel(main.player.global_position):
		# The motel's own F, as Main has it: a room first, then sleep.
		Net.request_op({op = "sleep" if main.view.get("has_motel_room", false) else "rent_motel"})
	else:
		_change()


func second(spot_id := "") -> bool:
	if spot_id == AT_SHOP:
		_shown = _shown % (Wardrobe.OUTFITS.size() - 1) + 1
		var id := _shown_id()
		var have := id in Wardrobe.owned_in(main.view, main.my_profile_id)
		main._say("Clothes: %s, %s. %s F: buy. G: next." % [Wardrobe.OUTFITS[id].name,
			"yours already" if have else "$%d" % Wardrobe.OUTFITS[id].price, Wardrobe.brief(id)])
		return true
	if spot_id == AT_BED:
		_change()
		return true
	return false


func prompt(spot_id := "") -> String:
	if main.view.is_empty():
		return ""
	if spot_id == AT_SHOP:
		var id := _shown_id()
		var have := id in Wardrobe.owned_in(main.view, main.my_profile_id)
		return "F  %s   G  Next outfit" % ("%s: yours already" % Wardrobe.OUTFITS[id].name if have
			else "Buy the %s ($%d)" % [String(Wardrobe.OUTFITS[id].name).to_lower(), Wardrobe.OUTFITS[id].price])
	var change := _change_line()
	if _at_motel(main.player.global_position):
		var motel := "Sleep" if main.view.get("has_motel_room", false) else "Rent a room ($%d a night)" % main.config.motel_rent_per_day
		return "F  %s   G  %s" % [motel, change]
	return "F  %s   G  %s" % [change, change]


## Host: where the asking player stands decides whether they may buy or change.
func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"buy_outfit":
			var at := _peer_at(peer)
			op.at_shop = at != Vector3.INF and near(at, main.places.extra_at(SHOP))
		"wear":
			var at := _peer_at(peer)
			op.at_bed = at != Vector3.INF and _bed_near(at)
	return false


func phone_lines(view: Dictionary) -> Array[String]:
	var me := main.my_profile_id
	var owned := Wardrobe.owned_in(view, me)
	var names := PackedStringArray(owned.map(func(id: String) -> String: return String(Wardrobe.OUTFITS[id].name).to_lower()))
	var line := "Wardrobe: wearing the %s. Yours: %s. Change at the motel (G); buy more downtown (CLOTHES)." % [
		String(Wardrobe.OUTFITS[Wardrobe.worn_in(view, me)].name).to_lower(), ", ".join(names)]
	if Wardrobe.known_in(view, me):
		line += " The police have a description of it."
	return [line]


func status_lines(view: Dictionary) -> Array[String]:
	var me := main.my_profile_id
	var worn := Wardrobe.worn_in(view, me)
	var line := "Wearing: %s" % Wardrobe.OUTFITS[worn].name
	if Wardrobe.known_in(view, me):
		line += "   RECOGNISABLE (change at the motel)"
	return [line]


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"outfit_bought":
			return "%s bought the %s ($%d). Change into it at the motel (G)." % [e.who, String(e.name).to_lower(), int(e.price)]
		"outfit_worn":
			var shook: String = " Whatever description the police had no longer fits." if e.get("shook", false) else ""
			return "%s changed into the %s.%s" % [e.who, String(e.name).to_lower(), shook]
		"outfit_noted":
			return "The witness will remember the %s %s wore. Change it before the next job." % [String(e.name).to_lower(),
				"you" if e.who == "You" else e.who]
		"outfit_recognised":
			return "Someone knew that %s from the last description: the heat sticks harder (x%.1f)." % [
				String(e.name).to_lower(), Wardrobe.KNOWN_HEAT]
	return ""


## --- Inside -----------------------------------------------------------------------------

func _shown_id() -> String:
	return Wardrobe.OUTFITS.keys()[_shown]


## G at a bed: into the next outfit the player owns after the one worn.
func _change() -> void:
	var next := _next_outfit()
	if next == "":
		main._say("Street clothes are all you have. The clothes shop downtown (CLOTHES) sells more.")
		return
	Net.request_op({op = "wear", id = next})


func _change_line() -> String:
	var next := _next_outfit()
	return "Change into the %s" % String(Wardrobe.OUTFITS[next].name).to_lower() if next != "" else "Change clothes (you only have these)"


## The owned outfit after the one worn, or "" with nothing else to wear.
func _next_outfit() -> String:
	var owned := Wardrobe.owned_in(main.view, main.my_profile_id)
	if owned.size() < 2:
		return ""
	var i := owned.find(Wardrobe.worn_in(main.view, main.my_profile_id))
	return owned[(i + 1) % owned.size()]


func _at_motel(at: Vector3) -> bool:
	return near(at, main.places.motel)


## The motel or a safehouse within reach of `at`.
func _bed_near(at: Vector3) -> bool:
	if _at_motel(at):
		return true
	for id: String in main.places.extra:
		if id.begins_with(SAFEHOUSE_PREFIX) and near(at, main.places.extra[id]):
			return true
	return false


## Where peer `peer` stands (the host is peer 1), or INF when the host doesn't know.
func _peer_at(peer: int) -> Vector3:
	if peer == 1:
		return main.player.global_position
	if main.puppets.has(peer):
		return (main.puppets[peer].body as Node3D).global_position
	return Vector3.INF
