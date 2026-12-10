class_name ArmsJob
extends WorldJob
## Gun running in the world (Arms): with a stolen van or pickup at the gun dealer's door, his counter
## sells a crate out of the back (G: the next crate, F: buy it). The buyer then waits at a kerb in
## another part of town under a beacon, on the map and as an objective. Bring the van up to him and F
## hands the crate over. Some meets are a setup: the district rival's men open up from down the
## street, and the buyer won't trade until they are down. A dead buyer loses the crate.
## The host runs the buyer and the ambushers through HostEnemies (groups BUYER and AMBUSH), so every
## co-op player meets the same men; it also checks the van and the buyer and stamps what it saw on
## the requests (vehicle_ok, at_meet, buyer_down) before Arms reads them.

## A stolen car of these kinds carries a crate.
const CARRIERS: Array[StringName] = [&"van", &"pickup", &"box_truck"]
## The van must stand this near the gun dealer to buy, and this near the buyer to sell (m).
const BUY_REACH := 15.0
const SELL_REACH := 10.0
## The host stands the buyer at the meet once a player comes this near; the ambush opens at AMBUSH_AT.
const ARRIVE := 70.0
const AMBUSH_AT := 30.0
## Ambushers come from about this far down the street from the meet (m), between these bounds.
const AMBUSH_FROM := 20.0
const AMBUSH_NEAR := 12.0
const AMBUSH_FAR := 32.0
const BUYER := "arms_buyer"
const AMBUSH := "arms_ambush"
const MEET := "meet"
const COUNTER := "counter"

## The crate type the counter shows (an index into Arms.CRATES).
var _shown := 0
## Host: the crate (its bought minute) the buyer and the ambush were set up for, -1 for none.
var _for := -1
var _buyer_up := false
var _ambushed := false
var _reported := false
## district -> the kerbs a buyer may wait at, worked out once per world.
var _kerbs := {}
var _beacon: Beacon


func setup(game: Main) -> void:
	super(game)
	name = "ArmsJob"
	_beacon = Beacon.new()
	add_child(_beacon)
	Objective.add_source(_objectives)
	MapData.add_source(_icons)


# --- what the player meets -------------------------------------------------------------

func spot(at: Vector3) -> String:
	var crate := _crate()
	if not crate.is_empty():
		var buyer := _buyer_at(crate)
		if buyer != Vector3.ZERO and Main._flat(at, buyer) <= Places.REACH:
			return MEET
		return ""
	if int(_arms().get("rank", 0)) >= _lowest_rank() and near(at, main.places.guns) and carrier_near(main.places.guns, BUY_REACH) != null:
		return COUNTER
	return ""


func act(spot_id := "") -> void:
	if spot_id == COUNTER:
		Net.request_op({op = "arms_buy", crate = _shown_id()})
		return
	var crate := _crate()
	if crate.is_empty():
		return
	if _ambush_live():
		main._say("The buyer's flat on the ground behind a car: \"Not while they're shooting!\"")
		return
	if carrier_near(_buyer_at(crate), SELL_REACH) == null:
		main._say("Buyer: \"Where's the van? Bring it right up here, I'm not carrying it across town.\"")
		return
	Net.request_op({op = "arms_sell"})


func second(spot_id := "") -> bool:
	if spot_id != COUNTER:
		return false
	_shown = (_shown + 1) % Arms.CRATES.size()
	var id := _shown_id()
	var c: Dictionary = Arms.CRATES[id]
	var note := "" if int(_arms().get("rank", 0)) >= int(c.rank) else " He only sells those to %s." % _with_article(Rep.title_of(int(c.rank)))
	main._say("Dealer: %s, $%d. A buyer pays about $%d for it.%s F: buy. G: next." % [c.name.to_lower(), c.buy, c.sell, note])
	return true


func prompt(spot_id := "") -> String:
	if spot_id == COUNTER:
		var c: Dictionary = Arms.CRATES[_shown_id()]
		return "F  Load a %s into the van ($%d)   G  Next crate" % [String(c.name).to_lower(), c.buy]
	var crate := _crate()
	if crate.is_empty():
		return ""
	if _ambush_live():
		return "The buyer won't trade under fire: put them down"
	if carrier_near(_buyer_at(crate), SELL_REACH) == null:
		return "Buyer: bring the van within %d m" % roundi(SELL_REACH)
	return "F  Hand over the %s ($%d)" % [String(crate.name).to_lower(), int(crate.pay)]


func busy() -> bool:
	return _ambush_live()


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var arms: Dictionary = view.get("ext", {}).get(Arms.KEY, {})
	if arms.is_empty():
		return lines
	var crate: Dictionary = arms.get("crate", {})
	if not crate.is_empty():
		lines.append("Guns: the %s for a buyer in %s by %s, $%d. Get the van to his kerb (T tracks it)." % [
			String(crate.name).to_lower(), crate.district_name, Main._clock(int(crate.due)), int(crate.pay)])
	elif int(arms.get("rank", 0)) >= _lowest_rank():
		lines.append("Gun dealer: park a stolen van or pickup at his door and he sells crates out of the back, from $%d." % _cheapest())
	else:
		lines.append("Gun dealer: no crates for %s. He deals with %s and up." % [_with_article(Rep.title_of(int(arms.get("rank", 0)))),
			_with_article(Rep.title_of(_lowest_rank()))])
	return lines


## Host: what only the world can see, stamped on the gun running requests (never taken from a guest).
func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"arms_buy":
			var at := _peer_at(peer)
			op.vehicle_ok = at != null and Main._flat(at.global_position, main.places.guns) <= Places.REACH + 1.5 \
				and carrier_near(main.places.guns, BUY_REACH) != null
		"arms_sell":
			op.at_meet = _can_sell(peer)
		"arms_lost":
			op.buyer_down = _buyer_down()
	return false


# --- the host's meet ---------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if main == null or main.player == null or main.places == null:
		return
	var crate := _crate()
	_show_beacon(crate)
	if main.enemies == null or not Net.is_host_or_offline():
		return
	var key := int(crate.get("bought", -1)) if not crate.is_empty() else -1
	if key != _for:
		_clear()
		_for = key
	if crate.is_empty():
		return
	var meet := meet_at(crate)
	if meet == Vector3.ZERO:
		return
	var nearest := main.enemies.nearest_distance(meet)
	if not _buyer_up and nearest <= ARRIVE:
		_buyer_up = true
		main.enemies.spawn({id = "arms:%d:buyer" % key, seed = int(crate.meet) % 100000, at = meet + Vector3(0, 0.05, 0),
			weapon = &"", tough = true, health = 100.0, group = BUYER, hold = true})
	if crate.get("ambush", false) and _buyer_up and not _ambushed and nearest <= AMBUSH_AT:
		_ambush(crate, meet, key)
	if _buyer_up and not _reported and _buyer_down():
		_reported = true
		Net.request_op({op = "arms_lost"})


func _ambush(crate: Dictionary, meet: Vector3, key: int) -> void:
	_ambushed = true
	var spots := _ambush_spots(String(crate.buyer_district), meet, int(crate.meet))
	var count := 2 + int(crate.meet) % 2
	for i in count:
		var p := main.enemies.spawn({id = "arms:%d:%d" % [key, i], seed = (int(crate.meet) + i * 31) % 100000,
			at = spots[i % spots.size()] + Vector3(0, 0.05, 0), weapon = StringName(String(crate.get("guns", "pistol"))),
			tough = true, health = 100.0, group = AMBUSH})
		if p != null:
			main.enemies.engage(p)
	var rival: String = Empire.DISTRICTS.get(String(crate.buyer_district), {}).get("rival", "")
	var outfit: Dictionary = main.view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {}).get(rival, {})
	var who: String = String(outfit.get("display_name", Empire.RIVALS[rival].name)).capitalize() if rival in Empire.RIVALS else "Somebody"
	main._emit({ev = "done", text = "It's a setup: %s knew about the crate. Put their men down, then hand it over." % who})


func _clear() -> void:
	if main.enemies != null and (_buyer_up or _ambushed):
		main.enemies.clear(BUYER)
		main.enemies.clear(AMBUSH)
	_buyer_up = false
	_ambushed = false
	_reported = false


## Host: `peer` stands at a living buyer with a crate-carrying car by him and nobody shooting.
func _can_sell(peer: int) -> bool:
	var crate := _crate()
	var at := _peer_at(peer)
	if crate.is_empty() or at == null or _ambush_live():
		return false
	if main.enemies != null and _buyer_down():
		return false
	var buyer := _buyer_at(crate)
	return buyer != Vector3.ZERO and Main._flat(at.global_position, buyer) <= Places.REACH + 1.5 \
		and carrier_near(buyer, SELL_REACH) != null


## Host: the buyer was stood at the meet and is dead now.
func _buyer_down() -> bool:
	if main.enemies == null or not _buyer_up:
		return false
	var men := main.enemies.group(BUYER)
	return men.is_empty() or men.all(func(p: Variant) -> bool: return not is_instance_valid(p) or p.is_dead())


## The body that stands for `peer` on the host: the host's own player for 1, else the guest's puppet.
func _peer_at(peer: int) -> Node3D:
	if peer == 1:
		return main.player
	var puppet: Dictionary = main.puppets.get(peer, {})
	var body: Variant = puppet.get("body")
	return body if is_instance_valid(body) else null


# --- where things are ----------------------------------------------------------------------

## A stolen van, pickup or box truck standing empty within `reach` of `at`, or null.
func carrier_near(at: Vector3, reach: float) -> Car:
	if main.cars == null or at == Vector3.ZERO:
		return null
	for car: Car in main.cars.get_children():
		if car.kind in CARRIERS and car.has_meta("stolen") and car != main.seat.car and Main._flat(car.global_position, at) <= reach:
			return car
	return null


## The kerb the buyer of `crate` waits at: the same pick on the host and every guest, from its meet seed.
func meet_at(crate: Dictionary) -> Vector3:
	var kerbs := _kerbs_in(String(crate.get("buyer_district", "")))
	if kerbs.is_empty():
		return Vector3.ZERO
	return kerbs[int(crate.get("meet", 0)) % kerbs.size()]


## Where the buyer is now: his body once he's stood there, else the meet.
func _buyer_at(crate: Dictionary) -> Vector3:
	if main.enemies != null:
		for p: Variant in main.enemies.group(BUYER):
			if is_instance_valid(p) and not p.is_dead():
				return (p as Node3D).global_position
	return meet_at(crate)


## The kerbs of `district` clear of every place: in the greybox (one district), its rings.
func _kerbs_in(district: String) -> Array[Vector3]:
	if _kerbs.has(district):
		return _kerbs[district]
	var spots: Array[Vector3] = []
	if main.use_greybox:
		for radius in Greybox.RINGS:
			spots.append_array(Greybox._ring(radius))
	elif district in Districts.LIST:
		spots = District._extra_spots("kerb", district)
	var taken := main.places.points()
	var clear: Array[Vector3] = []
	for at in spots:
		if ExtraPlaces.clear(at, taken):
			clear.append(at)
	var out: Array[Vector3] = clear if not clear.is_empty() else spots
	_kerbs[district] = out
	return out


## Spots down the street from the meet for the ambushers: kerbs between AMBUSH_NEAR and AMBUSH_FAR
## from it, else points AMBUSH_FROM out round it.
func _ambush_spots(district: String, meet: Vector3, seed: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var spots: Array[Vector3] = []
	if not main.use_greybox and district in Districts.LIST:
		spots = District._extra_spots("kerb", district)
	for at in spots:
		var d := Main._flat(at, meet)
		if d >= AMBUSH_NEAR and d <= AMBUSH_FAR:
			out.append(at)
	if out.is_empty():
		for i in 3:
			var angle := TAU * (float(seed % 360) / 360.0 + i / 3.0)
			out.append(meet + Vector3(cos(angle), 0, sin(angle)) * AMBUSH_FROM)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Vector3 = out[i]
		out[i] = out[j]
		out[j] = swap
	return out


func _show_beacon(crate: Dictionary) -> void:
	var meet := meet_at(crate) if not crate.is_empty() else Vector3.ZERO
	if meet == Vector3.ZERO:
		_beacon.clear()
		return
	_beacon.show_at(_buyer_at(crate), "job", main.player.global_position)


func _ambush_live() -> bool:
	return main.enemies != null and main.enemies.alive(AMBUSH) > 0


# --- the view -----------------------------------------------------------------------------

func _arms() -> Dictionary:
	return main.view.get("ext", {}).get(Arms.KEY, {})


func _crate() -> Dictionary:
	return _arms().get("crate", {})


func _shown_id() -> String:
	return Arms.CRATES.keys()[_shown % Arms.CRATES.size()]


static func _lowest_rank() -> int:
	var out := 99
	for id: String in Arms.CRATES:
		out = mini(out, int(Arms.CRATES[id].rank))
	return out


static func _cheapest() -> int:
	var out := 1 << 30
	for id: String in Arms.CRATES:
		out = mini(out, int(Arms.CRATES[id].buy))
	return out


static func _with_article(t: String) -> String:
	return ("an %s" if t[0].to_lower() in "aeiou" else "a %s") % t


## Objective source: the buyer while a crate is on the way.
func _objectives(_main: Main, view: Dictionary) -> Array:
	var crate: Dictionary = view.get("ext", {}).get(Arms.KEY, {}).get("crate", {})
	if crate.is_empty():
		return []
	var at := _buyer_at(crate)
	if at == Vector3.ZERO:
		return []
	return [{pos = at, label = "Get the %s to the buyer in %s" % [String(crate.name).to_lower(), crate.district_name],
		kind = "job", due = int(crate.due)}]


## MapData source: the buyer's kerb on the minimap and the city map.
func _icons(view: Dictionary) -> Array:
	var crate: Dictionary = view.get("ext", {}).get(Arms.KEY, {}).get("crate", {})
	if crate.is_empty():
		return []
	var at := meet_at(crate)
	if at == Vector3.ZERO:
		return []
	return [{pos = at, glyph = "$", colour = MapData.RACKETS, category = "rackets", label = "Gun buyer"}]
