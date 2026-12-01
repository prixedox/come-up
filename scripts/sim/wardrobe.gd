class_name Wardrobe
extends SimModule
## Outfits (plans/18-full-game-pass.md, wardrobe): each player buys clothes at the shop downtown and
## changes at the motel (or a safehouse). Some outfits are disguises or open doors on a job; all of them
## can be recognised: a witness who sees a crime remembers what the thief wore, and while that player
## still wears it, witness heat is higher and buyers are likelier to be cops. Changing clears it.
## Block "wardrobe": {owned: {player id: [outfit ids]}, wearing: {player id: outfit id},
## known: {player id: outfit id the police have a description of}}. "street" is everyone's and worn
## by default. A request with no valid player (tests, the greybox before profiles) is the "" player.

const KEY := "wardrobe"
## The outfit everyone owns and starts in.
const DEFAULT := "street"
## id -> {name, price (dirty cash at the shop, 0 = everyone has it), brief (what it does)}.
const OUTFITS := {
	"street": {name = "Street clothes", price = 0, brief = "Jeans and a jacket. Nobody looks twice, until they do."},
	"tracksuit": {name = "Tracksuit", price = 150, brief = "Comfortable, cheap, forgettable. A change from the last description."},
	"work_overalls": {name = "Work overalls", price = 250,
		brief = "Nobody stops a man in overalls moving a van: vans and box trucks are taken unseen (the mall's box van)."},
	"hi_vis": {name = "Hi-vis vest", price = 200, brief = "At the docks everyone wears one: witness heat x0.7 there."},
	"suit": {name = "Grey suit", price = 1200, brief = "Looks the part at the bank: the inspector's papers cost half."},
	"bouncer_jacket": {name = "Bouncer's jacket", price = 400, brief = "Your own: the club job's jacket prep is done for free."},
	"designer": {name = "Designer set", price = 3000, brief = "The street notices: +%d rep a day while you wear it."},
	"hoodie_dark": {name = "Dark hoodie", price = 120, brief = "Hood up after dark: witnesses notice you from 20% less far at night."},
}
## Witness heat on a player still wearing the outfit the police have a description of.
const KNOWN_HEAT := 1.5
## The undercover-buyer chance on that player.
const KNOWN_UNDERCOVER := 1.3
## The hi-vis vest's witness heat at the docks.
const HI_VIS_HEAT := 0.7
## The dark hoodie's witness range at night.
const HOODIE_RANGE := 0.8
## Rep a day for each player wearing the designer set at midnight.
const DESIGNER_REP := 2
## The car kinds work overalls take unseen.
const WORK_VANS: Array[StringName] = [&"van", &"box_truck"]
## Night for the hoodie: from NIGHT_FROM to NIGHT_TO, minutes of the day.
const NIGHT_FROM := 20 * 60
const NIGHT_TO := 5 * 60
## Heist prep -> {outfit worn, the price multiplier it gets}.
const PREP_DEALS := {
	"inspector_papers": {outfit = "suit", mult = 0.5},
	"disguise": {outfit = "bouncer_jacket", mult = 0.0},
}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {owned = {}, wearing = {}, known = {}}


func read(d: Dictionary) -> bool:
	var owned: Variant = d.get("owned", {})
	var wearing: Variant = d.get("wearing", {})
	var known: Variant = d.get("known", {})
	if not (owned is Dictionary and wearing is Dictionary and known is Dictionary):
		return false
	var out_owned := {}
	for player: Variant in owned:
		if not (player is String and owned[player] is Array):
			return false
		var ids: Array = []
		for id: Variant in owned[player]:
			if id is String and id in OUTFITS and id != DEFAULT and not id in ids:
				ids.append(id)
		out_owned[player] = ids
	var out_wearing := {}
	for player: Variant in wearing:
		if not player is String:
			return false
		if wearing[player] is String and wearing[player] in OUTFITS:
			out_wearing[player] = wearing[player]
	var out_known := {}
	for player: Variant in known:
		if not player is String:
			return false
		if known[player] is String and known[player] in OUTFITS:
			out_known[player] = known[player]
	d.owned = out_owned
	d.wearing = out_wearing
	d.known = out_known
	return true


func ops() -> Array[String]:
	return ["buy_outfit", "wear"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var id: Variant = op.get("id")
	if not (id is String and id in OUTFITS):
		return "%s needs an outfit, one of %s, got %s" % [name, OUTFITS.keys(), str(id)]
	var player := _player(op)
	var w: Dictionary = data(sim, KEY)
	if name == "buy_outfit":
		return _buy(sim, w, player, id, op.get("at_shop", false) == true)
	return _wear(sim, w, player, id, op.get("at_bed", false) == true)


## The designer set is seen about town: rep for each player wearing it.
func new_day(sim: HustlerSim) -> void:
	var w: Dictionary = data(sim, KEY)
	for player: String in w.wearing:
		if w.wearing[player] == "designer":
			Rep.add(sim, DESIGNER_REP)


func view(sim: HustlerSim) -> Dictionary:
	var w: Dictionary = data(sim, KEY)
	return {owned = w.owned.duplicate(true), wearing = w.wearing.duplicate(), known = w.known.duplicate()}


## --- Requests -------------------------------------------------------------------------

func _buy(sim: HustlerSim, w: Dictionary, player: String, id: String, at_shop: bool) -> String:
	if not at_shop:
		return "Clothes are bought at the shop downtown."
	var outfit: Dictionary = OUTFITS[id]
	if id == DEFAULT or id in w.owned.get(player, []):
		return "You have the %s already." % String(outfit.name).to_lower()
	if not sim._try_pay(int(outfit.price)):
		return "The %s is $%d." % [String(outfit.name).to_lower(), int(outfit.price)]
	if not w.owned.get(player) is Array:
		w.owned[player] = []
	w.owned[player].append(id)
	sim.events.append({ev = "outfit_bought", outfit = id, name = outfit.name, price = outfit.price, player = player,
		who = _who(sim, player)})
	return ""


func _wear(sim: HustlerSim, w: Dictionary, player: String, id: String, at_bed: bool) -> String:
	if not at_bed:
		return "Change at the motel or a safehouse, not on the street."
	if id != DEFAULT and not id in w.owned.get(player, []):
		return "You don't own the %s. The clothes shop downtown sells it." % String(OUTFITS[id].name).to_lower()
	if w.wearing.get(player, DEFAULT) == id:
		return "You have the %s on already." % String(OUTFITS[id].name).to_lower()
	var shook: bool = w.known.has(player)
	w.wearing[player] = id
	# A new look: whatever description the police have no longer fits.
	w.known.erase(player)
	sim.events.append({ev = "outfit_worn", outfit = id, name = OUTFITS[id].name, player = player, who = _who(sim, player),
		shook = shook})
	return ""


## --- What HustlerSim asks -------------------------------------------------------------

## A witness saw the requesting player's crime in `district`: the multiplier on its witness heat (a
## known outfit, the hi-vis vest at the docks), and the witness remembers what the player wore.
static func witnessed(sim: HustlerSim, district: String) -> float:
	var w: Dictionary = SimModule.data(sim, KEY)
	var player := sim.op_player
	var worn: String = w.wearing.get(player, DEFAULT)
	var mult := 1.0
	if w.known.get(player, "") == worn:
		mult *= KNOWN_HEAT
		sim.events.append({ev = "outfit_recognised", outfit = worn, name = OUTFITS[worn].name, player = player,
			who = _who(sim, player)})
	elif not w.known.has(player):
		sim.events.append({ev = "outfit_noted", outfit = worn, name = OUTFITS[worn].name, player = player,
			who = _who(sim, player)})
	if worn == "hi_vis" and district == "docks":
		mult *= HI_VIS_HEAT
	w.known[player] = worn
	return mult


## The undercover-buyer chance multiplier on the requesting player (a known outfit).
static func undercover_mult(sim: HustlerSim) -> float:
	var w: Dictionary = SimModule.data(sim, KEY)
	var player := sim.op_player
	return KNOWN_UNDERCOVER if w.known.has(player) and w.known[player] == w.wearing.get(player, DEFAULT) else 1.0


## What heist prep `prep` costs the requesting player, from its `price` (the suit halves the inspector's
## papers, an own bouncer's jacket makes the club's jacket prep free).
static func prep_price(sim: HustlerSim, prep: String, price: int) -> int:
	return deal_price(SimModule.data(sim, KEY).wearing.get(sim.op_player, DEFAULT), prep, price)


## `price` of heist prep `prep` for someone wearing `worn`.
static func deal_price(worn: String, prep: String, price: int) -> int:
	var deal: Dictionary = PREP_DEALS.get(prep, {})
	if deal.is_empty() or deal.outfit != worn:
		return price
	return roundi(price * float(deal.mult))


## --- View and the world -----------------------------------------------------------------

## What player `player` wears, from a view.
static func worn_in(view: Dictionary, player: String) -> String:
	return str(_block(view).get("wearing", {}).get(player, DEFAULT))


## Whether the police have a description of what player `player` wears now, from a view.
static func known_in(view: Dictionary, player: String) -> bool:
	return _block(view).get("known", {}).get(player, "") == worn_in(view, player)


## Player `player`'s outfits, street clothes first, from a view.
static func owned_in(view: Dictionary, player: String) -> Array[String]:
	var out: Array[String] = [DEFAULT]
	for id: Variant in _block(view).get("owned", {}).get(player, []):
		if id is String and id in OUTFITS and not id in out:
			out.append(id)
	return out


## The world's witness range multiplier on player `player` (the dark hoodie at night).
static func witness_range_mult(view: Dictionary, player: String) -> float:
	var m := int(view.get("minute", 0)) % HustlerConfig.MINUTES_PER_DAY
	var night := m >= NIGHT_FROM or m < NIGHT_TO
	return HOODIE_RANGE if night and worn_in(view, player) == "hoodie_dark" else 1.0


## Whether player `player` takes a car of `kind` without anyone thinking twice (overalls and a van).
static func blends_in(view: Dictionary, player: String, kind: StringName) -> bool:
	return worn_in(view, player) == "work_overalls" and kind in WORK_VANS


## The price a heist prep shows player `player`, from a view.
static func shown_prep_price(view: Dictionary, player: String, prep: String, price: int) -> int:
	return deal_price(worn_in(view, player), prep, price)


## What outfit `id` does, for the shop.
static func brief(id: String) -> String:
	var text: String = OUTFITS[id].brief
	return text % DESIGNER_REP if id == "designer" else text


## --- Inside -----------------------------------------------------------------------------

static func _block(view: Dictionary) -> Dictionary:
	var ext: Variant = view.get("ext", {})
	return ext.get(KEY, {}) if ext is Dictionary and ext.get(KEY) is Dictionary else {}


static func _player(op: Dictionary) -> String:
	return op.player if Profile.valid_id(op.get("player")) else ""


## How the event names player `player`: their profile name, or "You" without one.
static func _who(sim: HustlerSim, player: String) -> String:
	return str(sim.state.profiles.get(player, {}).get("name", "You"))
