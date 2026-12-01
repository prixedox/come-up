class_name ModShopJob
extends WorldJob
## Kept cars (Garage) in the world, and the mod shop in Old Town (ExtraPlaces "mod_shop", mark MODS).
##
## At the garage: F by a re-VINned stolen car on the floor keeps it (G strips it as before); G by a
## kept car parked there puts it back on the books, to sell at the dealer. Kept cars are the crew's
## own: unlocked, never stolen again, parked by the garage when the game loads, and tuned on every
## player's copy (CarMods) from the view.
## At the mod shop, on foot or sat in the car in its bay: G cycles the mod, F fits it to the kept car
## in the bay (clean cash), H resprays whatever car is in the bay (dirty cash): no police car within
## POLICE_SEEN and the wanted stars go with the old paint.

const SHOP := "mod_shop"
## How far from the shop's mark a car counts as in its bay, and a player on foot as in the shop.
const BAY := 9.0
## A police car this close sees the car go in, and the stars stay.
const POLICE_SEEN := 60.0
## A kept getaway car counts as used when it stands this close to the player finishing a heist.
const GETAWAY_USED := 60.0
## Seconds between matching the world's cars to the kept ones.
const TAG_S := 0.5
## A parking spot by the garage counts as free with no car this close.
const SPOT_CLEAR := 2.5

## Which of Garage.MODS the shop's G has picked.
var _choice := 0
var _tag_s := 0.0
var _parked := false
## Host: the player who asked for a respray, by the car's name, so their stars can be cleared.
var _respray_peers := {}
## The bay the local player's car was last in, so the shop's keys are said once per visit.
var _in_bay := false


func setup(game: Main) -> void:
	super(game)
	name = "ModShopJob"


func _process(delta: float) -> void:
	if not _parked and main.sim != null:
		_parked = true
		_park_kept()
	_tag_s -= delta
	if _tag_s <= 0.0:
		_tag_s = TAG_S
		_tag_kept()
	var in_bay := main.seat.car != null and _car_in_bay(main.seat.car)
	if in_bay and not _in_bay:
		main._say("Mod shop: G picks a mod, F fits it to a kept car, H resprays ($%d dirty)." % Garage.RESPRAY_PRICE)
	_in_bay = in_bay


## Sat in a car in the bay, F, G and H are the shop's (Main only takes them on foot); on foot in the
## shop, H is the respray (Main's own H would hire).
func _unhandled_input(event: InputEvent) -> void:
	if main == null or main.view.is_empty():
		return
	var in_car := main.seat.car != null and _car_in_bay(main.seat.car)
	var on_foot := main.seat.car == null and _at_shop(main.player.global_position)
	if not (in_car or on_foot):
		return
	if event.is_action_pressed("hire"):
		_respray()
	elif in_car and event.is_action_pressed("act"):
		_fit()
	elif in_car and event.is_action_pressed("second"):
		_cycle()
		main._say(_shop_line())
	else:
		return
	get_viewport().set_input_as_handled()


func spot(at: Vector3) -> String:
	if _at_shop(at):
		return "shop"
	var stolen := _revinned_near(at)
	if stolen != null:
		return "keep:%s" % stolen.name
	# Right at the garage's mark F stays the printer's.
	var kept: Car = _kept_near(at) if Main._flat(at, main.places.garage) > Places.REACH else null
	if kept != null:
		return "kept:%s" % kept.name
	return ""


func act(spot_id := "") -> void:
	if spot_id == "shop":
		_fit()
	elif spot_id.begins_with("keep:"):
		Net.request_op({op = "keep_car", car = spot_id.trim_prefix("keep:")})
	elif spot_id.begins_with("kept:"):
		var car := main._find_car(spot_id.trim_prefix("kept:"))
		main._say("Your %s. The mod shop in Old Town (MODS) tunes it; G here puts it back on the books to sell." % _name(car))


func second(spot_id := "") -> bool:
	if spot_id == "shop":
		_cycle()
		return true
	if spot_id.begins_with("keep:"):
		# The car's G as Main has it without the shop: strip the next part.
		main._working_car = spot_id.trim_prefix("keep:")
		Net.request_op({op = "strip", car = main._working_car})
		return true
	if spot_id.begins_with("kept:"):
		var car := main._find_car(spot_id.trim_prefix("kept:"))
		if car != null and car.has_meta("kept"):
			Net.request_op({op = "unkeep", i = int(car.get_meta("kept"))})
		return true
	return false


func prompt(spot_id := "") -> String:
	if spot_id == "shop":
		return _shop_line()
	var g := _view()
	if spot_id.begins_with("keep:"):
		return "F  Keep it (%d/%d kept)   G  Strip the next part" % [g.get("cars", []).size(), int(g.get("slots", 0))]
	if spot_id.begins_with("kept:"):
		var car := main._find_car(spot_id.trim_prefix("kept:"))
		return "Your %s%s   G  Back on the books, to sell" % [_name(car), _mods_text(_mods_of(car))]
	return ""


func phone_lines(view: Dictionary) -> Array[String]:
	var g: Dictionary = view.get("ext", {}).get(Garage.KEY, {})
	var lines: Array[String] = []
	var cars: Array = g.get("cars", [])
	if cars.is_empty() and int(g.get("slots", 0)) == 0:
		return lines
	var list := ", ".join(cars.map(func(c: Dictionary) -> String: return "%s%s" % [c.name, _mods_text(c.mods)]))
	lines.append("Garage: %d/%d kept cars%s. F by a re-VINned car on the floor keeps it." % [cars.size(), int(g.get("slots", 0)),
		": " + list if list != "" else ""])
	if g.get("getaway", false):
		lines.append("A kept car with a hot engine is your getaway: heists don't need one stolen, and take 10% more with it waiting nearby.")
	lines.append("Mod shop (MODS, Old Town): engine stages $%d/$%d/$%d, armour $%d, tyres $%d, paint $%d clean. Respray $%d dirty loses the stars." % [
		Garage.ENGINE_PRICES[1], Garage.ENGINE_PRICES[2], Garage.ENGINE_PRICES[3], Garage.ARMOUR_PRICE, Garage.TYRES_PRICE,
		Garage.PAINT_PRICE, Garage.RESPRAY_PRICE])
	return lines


## Host: the shop's and the garage's events. Their world side (a car changing hands, new paint,
## stars cleared) goes out to every player from here.
func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"car_kept":
			main._emit({ev = "car_now_kept", car = e.car})
			return "The %s is yours now (%d/%d kept). Get it tuned at the mod shop in Old Town (MODS)." % [e.name, e.kept, e.slots]
		"car_unkept":
			main._emit({ev = "car_now_stolen", car = e.car, id = e.id})
			return "The %s is back on the books with its clean VIN: the dealer will buy it." % e.name
		"mod_fitted":
			return "Mod shop: %s on the %s, $%d clean." % [String(e.mod_name).to_lower(), e.name, e.price]
		"resprayed":
			main._emit({ev = "car_paint", car = e.car, colour = e.colour})
			var peer: int = _respray_peers.get(e.car, 0)
			_respray_peers.erase(e.car)
			if e.cleared and peer != 0:
				Net.tell(peer, {ev = "respray_clean"})
			var heat: String = " Heat -%d here." % e.heat_off if int(e.heat_off) > 0 else ""
			if e.cleared:
				return "Resprayed: new colour, and the police are looking for some other car now.%s" % heat
			return "Resprayed, but a squad car watched it go in: the stars stay.%s" % heat
		"getaway_bonus":
			return "The tuned getaway car got you clear first: +$%d on the take." % e.bonus
	return ""


func on_net_event(e: Dictionary) -> bool:
	match e.get("ev", ""):
		"car_now_kept":
			var car := main._find_car(e.car)
			if car != null:
				for meta: StringName in [&"stolen", &"revinned", &"hacked"]:
					if car.has_meta(meta):
						car.remove_meta(meta)
				car.set_meta("sim_id", -1)
				car.set_meta("unlocked", true)
				if main._working_car == e.car:
					main._working_car = ""
			return true
		"car_now_stolen":
			var car := main._find_car(e.car)
			if car != null:
				for meta: StringName in [&"kept", &"unlocked"]:
					if car.has_meta(meta):
						car.remove_meta(meta)
				car.set_meta("stolen", true)
				car.set_meta("revinned", true)
				car.set_meta("sim_id", e.id)
				CarMods.reset(car)
			return true
		"car_paint":
			var car := main._find_car(e.car)
			if car != null:
				# A kept car's paint is in its mods too: the view brings it, and the next match keeps it.
				CarBuilder.repaint(car, int(e.colour))
			return true
		"respray_clean":
			if main.wanted != null:
				main.wanted.clear()
			Sfx.ui(&"click")
			return true
	return false


## Host: a request about a kept car or the shop gets what the world says about it stamped on (a
## guest's own word for these fields is overwritten), and a theft of a kept car is no theft.
func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"steal", "hack":
			var car := main._find_car(str(op.get("car", "")))
			if car != null and not car.has_meta("stolen") and _kept_index(car) >= 0:
				if op.op == "hack":
					Net.tell(peer, {ev = "done", text = "It's yours: get in (E)."})
				return true
		"keep_car":
			op.keep = {}
			var car := main._find_car(str(op.get("car", "")))
			if car != null and car.get_parent() == main.cars and car != main.seat.car and car.has_meta("revinned") \
					and int(car.get_meta("sim_id", -1)) >= 0 and _by_garage(car.global_position):
				op.keep = {id = int(car.get_meta("sim_id")), kind = String(car.kind), seed = int(car.get_meta("seed", 0))}
		"unkeep":
			op.at_garage = false
			op.car = ""
			var car := _world_car(int(op.get("i", -1)) if (op.get("i") is int or op.get("i") is float) else -1)
			if car != null and car.get_parent() == main.cars and _by_garage(car.global_position):
				op.at_garage = true
				op.car = String(car.name)
		"buy_mod":
			var car := _world_car(int(op.get("i", -1)) if (op.get("i") is int or op.get("i") is float) else -1)
			op.at_shop = car != null and _car_in_bay(car)
		"respray":
			var car := main._find_car(str(op.get("car", "")))
			op.at_shop = car != null and _car_in_bay(car)
			op.kept_i = _kept_index(car) if car != null else -1
			if peer == 1:
				op.unseen = _unseen(main.player.global_position)
			else:
				# shortcut: police cars are each player's own (PoliceDispatch runs per player), so the host
				# takes the guest's word that none saw, as it does for a theft's `seen`.
				op.unseen = op.get("unseen") == true
			if op.at_shop:
				_respray_peers[String(car.name)] = peer
		"heist_finish":
			op.kept_getaway = _getaway_near(_where(peer))
	return false


## F at the shop: the picked mod for the kept car in the bay.
func _fit() -> void:
	var car := _kept_in_bay()
	if car == null:
		main._say("Mod shop: drive one of your kept cars into the bay. Keep a re-VINned car at the garage first.")
		return
	var mod: String = Garage.MODS[_choice]
	var mods := _mods_of(car)
	var level := 1
	if mod == "engine":
		level = int(mods.get("engine", 0)) + 1
		if level >= Garage.ENGINE_PRICES.size():
			main._say("Mod shop: that engine is as hot as it gets. G for something else.")
			return
	elif mod in ["armour", "tyres"] and mods.get(mod, false):
		main._say("Mod shop: it has that already. G for something else.")
		return
	Net.request_op({op = "buy_mod", i = int(car.get_meta("kept")), mod = mod, level = level})


func _cycle() -> void:
	_choice = (_choice + 1) % Garage.MODS.size()


## H at the shop: a respray for the car in the bay (the one sat in first).
func _respray() -> void:
	var car := main.seat.car if main.seat.car != null and _car_in_bay(main.seat.car) else _car_in_bay_any()
	if car == null:
		main._say("Mod shop: drive the car you want resprayed into the bay.")
		return
	Net.request_op({op = "respray", car = String(car.name), unseen = _unseen(main.player.global_position)})


## The shop's key line: the picked mod and its price for the kept car in the bay.
func _shop_line() -> String:
	var car := _kept_in_bay()
	var mod: String = Garage.MODS[_choice]
	var respray := "H  Respray ($%d dirty)" % Garage.RESPRAY_PRICE
	if car == null:
		return "Mod shop: bring a kept car into the bay   G  %s   %s" % [Garage.MOD_NAMES[mod], respray]
	var mods := _mods_of(car)
	var what: String = Garage.MOD_NAMES[mod]
	var price := Garage.price_of(mod, 1)
	if mod == "engine":
		var next := int(mods.get("engine", 0)) + 1
		if next >= Garage.ENGINE_PRICES.size():
			return "G  Engine: maxed out   %s" % respray
		what = "Engine stage %d" % next
		price = Garage.price_of(mod, next)
	elif mod in ["armour", "tyres"] and mods.get(mod, false):
		return "G  %s: fitted   %s" % [what, respray]
	return "G  %s   F  Fit it to the %s ($%d clean)   %s" % [what, _name(car), price, respray]


## The kept cars, from the state on the host and from the view elsewhere.
func _kept() -> Array:
	if main.sim != null:
		return Garage.data(main.sim, Garage.KEY).cars
	return _view().get("cars", [])


func _view() -> Dictionary:
	return main.view.get("ext", {}).get(Garage.KEY, {})


## The kept car `car` is, by kind and paint seed, or -1 (a stolen car never is).
func _kept_index(car: Car) -> int:
	if car == null or car.has_meta("stolen"):
		return -1
	var kept := _kept()
	for i in kept.size():
		if String(kept[i].kind) == String(car.kind) and int(kept[i].seed) == int(car.get_meta("seed", -1)):
			return i
	return -1


## Matches the world's cars to the kept ones: they are the crew's own (unlocked, never stolen), and
## wear their mods. A car no longer kept loses them.
func _tag_kept() -> void:
	if main.view.is_empty() and main.sim == null:
		return
	var taken := {}
	for car: Car in main.cars.get_children() + main.driven.get_children():
		var i := _kept_index(car)
		if i >= 0 and not taken.has(i):
			taken[i] = true
			car.set_meta("kept", i)
			car.set_meta("unlocked", true)
			car.set_meta("hacked", true)
			CarMods.apply(car, _kept()[i].mods)
		elif car.has_meta("kept"):
			car.remove_meta("kept")
			CarMods.reset(car)


## The world car of kept car `i`, or null.
func _world_car(i: int) -> Car:
	if i < 0:
		return null
	for car: Car in main.cars.get_children() + main.driven.get_children():
		if _kept_index(car) == i:
			return car
	return null


## Host, on load: every kept car on a free spot by the garage.
func _park_kept() -> void:
	var spots: Array[Transform3D] = main.places.stolen_parking.duplicate()
	spots.reverse()
	var used: Array[Vector3] = []
	for c: Dictionary in Garage.data(main.sim, Garage.KEY).cars:
		var spot := _free_spot(spots, used)
		used.append(spot.origin)
		main._next_car += 1
		main._emit({ev = "spawn", name = "Car%d" % main._next_car, kind = StringName(c.kind), seed = int(c.seed), slot = -1,
			xform = spot, stolen = false, sim_id = -1, parts_off = 0, hacked = true, revinned = false})


func _free_spot(spots: Array[Transform3D], used: Array[Vector3]) -> Transform3D:
	for spot in spots:
		var clear := used.all(func(at: Vector3) -> bool: return Main._flat(at, spot.origin) > SPOT_CLEAR)
		if clear and main.cars.get_children().all(func(car: Car) -> bool: return Main._flat(car.global_position, spot.origin) > SPOT_CLEAR):
			return spot
	# Every spot taken: line them up behind the last one.
	var last: Transform3D = spots[-1] if not spots.is_empty() else Transform3D(Basis.IDENTITY, main.places.garage)
	return last.translated(Vector3(0, 0, 6.0 * (used.size() + 1)))


func _at_shop(at: Vector3) -> bool:
	var shop := main.places.extra_at(SHOP)
	return shop != Vector3.ZERO and Main._flat(at, shop) <= BAY


func _car_in_bay(car: Car) -> bool:
	return car != null and _at_shop(car.global_position)


## A kept car in the bay: the one sat in first, else the nearest standing there.
func _kept_in_bay() -> Car:
	if main.seat.car != null and main.seat.car.has_meta("kept") and _car_in_bay(main.seat.car):
		return main.seat.car
	var best: Car = null
	var best_d := BAY
	for car: Car in main.cars.get_children():
		var d := Main._flat(car.global_position, main.places.extra_at(SHOP))
		if car.has_meta("kept") and d <= best_d:
			best = car
			best_d = d
	return best


## Any car standing in the bay, nearest the player first.
func _car_in_bay_any() -> Car:
	var best: Car = null
	var best_d := INF
	for car: Car in main.cars.get_children():
		if not _car_in_bay(car) or car.has_meta("traffic") or car.has_meta("armoured"):
			continue
		var d := Main._flat(car.global_position, main.player.global_position)
		if d < best_d:
			best = car
			best_d = d
	return best


func _by_garage(at: Vector3) -> bool:
	return main.places.in_garage(at) or Main._flat(at, main.places.garage) <= Main.GETAWAY_REACH


## A re-VINned stolen car standing empty by the garage, within the player's reach.
func _revinned_near(at: Vector3) -> Car:
	for car: Car in main.cars.get_children():
		if car.has_meta("stolen") and car.has_meta("revinned") and int(car.get_meta("sim_id", -1)) >= 0 \
				and Main._flat(at, car.global_position) <= Main.STRIP_REACH and _by_garage(car.global_position):
			return car
	return null


## A kept car standing by the garage, within the player's reach.
func _kept_near(at: Vector3) -> Car:
	for car: Car in main.cars.get_children():
		if car.has_meta("kept") and Main._flat(at, car.global_position) <= Main.STRIP_REACH and _by_garage(car.global_position):
			return car
	return null


## Whether no police car is within POLICE_SEEN of `at` (this player's police).
func _unseen(at: Vector3) -> bool:
	var police := main.get_node_or_null("PoliceCars")
	if police == null:
		return true
	for unit: Node in police.get_children():
		if unit is Node3D and Main._flat((unit as Node3D).global_position, at) <= POLICE_SEEN:
			return false
	return true


## Host: where player `peer` is.
func _where(peer: int) -> Vector3:
	if main.puppets.has(peer):
		return (main.puppets[peer].body as Node3D).global_position
	return main.player.global_position


## Host: a kept car tuned for a getaway (Garage.GETAWAY_ENGINE) within GETAWAY_USED of `at`.
func _getaway_near(at: Vector3) -> bool:
	var kept := _kept()
	for car: Car in main.cars.get_children() + main.driven.get_children():
		var i := _kept_index(car)
		if i >= 0 and int(kept[i].mods.engine) >= Garage.GETAWAY_ENGINE and Main._flat(car.global_position, at) <= GETAWAY_USED:
			return true
	return false


func _mods_of(car: Car) -> Dictionary:
	if car == null or not car.has_meta("kept"):
		return {}
	var kept := _kept()
	var i := int(car.get_meta("kept"))
	return kept[i].mods if i < kept.size() else {}


func _name(car: Car) -> String:
	return Garage.name_of(String(car.kind)) if car != null else "car"


## A kept car's mods in a few words, " (engine 2, armour)", or "" when stock.
static func _mods_text(mods: Dictionary) -> String:
	var parts: Array[String] = []
	if int(mods.get("engine", 0)) > 0:
		parts.append("engine %d" % int(mods.engine))
	if mods.get("armour", false):
		parts.append("armour")
	if mods.get("tyres", false):
		parts.append("sport tyres")
	if int(mods.get("colour", 0)) > 0:
		parts.append("own paint")
	return " (%s)" % ", ".join(parts) if not parts.is_empty() else ""
