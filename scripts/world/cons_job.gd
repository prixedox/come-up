class_name ConsJob
extends WorldJob
## Street cons in the world (plans/18-full-game-pass.md, street-cons); the books are Cons'.
## - Pickpocketing: close behind a townsperson (PICK_REACH) and out of their sight, F starts a one-pin
##   LockPick sweep and F again lifts the wallet when the marker is in the window. A miss, or dithering
##   past PICK_S, and they feel it: they shout and run (or turn on you), and anyone watching calls it in.
##   Now and then a wallet has car keys in it: F at a parked junker or mid car's door uses them.
## - Mugging: a gun aimed at someone within MUG_REACH for MUG_S and they hand over their wallet.
## - Skimming: F at a cash machine fits a skimmer (INSTALL_S standing there, watched or not); after
##   Cons.SKIM_MINUTES F takes it off with the cards it read, and G at any machine cashes them.
## - Fake notes: F at a counter (the corner shop when you carry no product, a newsstand, the pharmacy)
##   pays with a stack of the printer's notes.
## Skimmers come from the fence, bought on the phone's Cons app while standing at him.

const PICK_REACH := 1.2
## Further than this from the mark and the pick is off: they walked on.
const PICK_CANCEL := 2.2
## The sweep takes too long after this and the mark feels the hand.
const PICK_S := 3.0
## A mark sees a hand coming within this reach and half-angle (radians, ~70°) of where they face.
const NOTICE_REACH := 2.5
const NOTICE_ANGLE := 1.22
## The sweep's window is this much wider than a level's lock window: a pocket is no lock.
const PICK_WINDOW_BONUS := 0.06
const MUG_REACH := 6.0
const MUG_S := 2.0
## How far off the crosshair's line (radians, ~12°) a mugging's mark may stand.
const MUG_AIM := 0.21
const INSTALL_S := 4.0
## Someone who sees a con: within this reach, facing it within this half-angle (radians, ~55°).
const WITNESS_M := 14.0
const WITNESS_ANGLE := 0.96
## A townsperson conned once is left alone this long (ms): they keep a hand on their wallet.
const AGAIN_MS := 120000
const SHOUT_S := 2.0
const ATM_SIZE := Vector3(0.8, 1.7, 0.5)

var _rng := RandomNumberGenerator.new()
## The pocket being picked and its sweep, or null.
var _sweep: LockPick
var _sweep_ped: Pedestrian
var _sweep_s := 0.0
## The townsperson held at gunpoint and for how long, or null.
var _mug_ped: Pedestrian
var _mug_s := 0.0
## A mugging was done or failed: the gun comes down before the next.
var _mug_over := false
## The cash machine a skimmer is going on and the seconds left, or "".
var _install_atm := ""
var _install_s := 0.0
## Townspeople conned lately: instance id -> Time.get_ticks_msec() when.
var _touched := {}
## Every mark in the world, where a pickpocket's F must not take the mark's own F.
var _marks: Array[Vector3] = []
## Host: the peer whose cons request is being applied, told of a star when a fake is caught.
var _last_peer := 1


func setup(game: Main) -> void:
	super(game)
	name = "ConsJob"
	_rng.seed = Time.get_ticks_usec()
	_marks = main.places.points()
	_dress()
	_add_app.call_deferred()


# --- where and what -------------------------------------------------------------------

func spot(at: Vector3) -> String:
	if main.view.is_empty() or main.seat.car != null:
		return ""
	if _sweep != null:
		return "pick"
	if _install_atm != "":
		return "atm:" + _install_atm
	if is_instance_valid(_mug_ped):
		return "mug"
	var atm := _atm_at(at)
	if atm != "" and _atm_has_use(atm):
		return "atm:" + atm
	var shop := _shop_at(at)
	if shop != "" and int(main.view.get("fake_cash", 0)) > 0:
		return "shop:" + shop
	if int(_cons().get("keys", 0)) > 0 and _keys_car() != null:
		return "keys"
	if _pocket_near(at) != null:
		return "pocket"
	return ""


func act(spot_id := "") -> void:
	if spot_id == "pick":
		_press_sweep()
	elif spot_id == "pocket":
		_start_sweep(_pocket_near(main.player.global_position))
	elif spot_id == "mug":
		main._say("Keep the gun on them.")
	elif spot_id == "keys":
		var car := _keys_car()
		if car != null:
			Net.request_op({op = "use_keys", car = String(car.name)})
	elif spot_id.begins_with("atm:"):
		_atm_act(spot_id.trim_prefix("atm:"))
	elif spot_id.begins_with("shop:"):
		Net.request_op({op = "pass_fake", shop = spot_id.trim_prefix("shop:")})


func second(spot_id := "") -> bool:
	if not spot_id.begins_with("atm:") or _install_atm != "":
		return false
	if int(_cons().get("cards", 0)) <= 0:
		main._say("No cloned cards to cash. A skimmer reads them (F to fit one).")
		return true
	Net.request_op({op = "skim_cashout", atm = spot_id.trim_prefix("atm:")})
	return true


func prompt(spot_id := "") -> String:
	var c := _cons()
	if spot_id == "pick" and _sweep != null:
		return "Lifting the wallet  %s  F when the marker is in the window" % PrintPanel.bar(_sweep.marker,
			Vector2(_sweep.window_start, _sweep.window_start + _sweep.window))
	if spot_id == "pocket":
		return "F  Lift their wallet (%d pockets left today)" % int(c.get("picks_left", 0))
	if spot_id == "mug":
		return "Gun on them: %.1f s and the wallet's yours" % maxf(0.0, MUG_S - _mug_s)
	if spot_id == "keys":
		return "F  Try the lifted keys in this door (%d)" % int(c.get("keys", 0))
	if spot_id.begins_with("shop:"):
		var shop := spot_id.trim_prefix("shop:")
		var again: String = "   (passed one here today: they'll look harder)" if c.get("passed_today", {}).has(shop) else ""
		return "F  Pay with a fake note ($%d of $%d face on you)%s" % [mini(Cons.STACK, int(main.view.get("fake_cash", 0))),
			int(main.view.get("fake_cash", 0)), again]
	if spot_id.begins_with("atm:"):
		return _atm_prompt(spot_id.trim_prefix("atm:"), c)
	return ""


func busy() -> bool:
	return _sweep != null or is_instance_valid(_mug_ped) or _install_atm != ""


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var c: Dictionary = view.get("ext", {}).get(Cons.KEY, {})
	for atm: String in c.get("fitted", {}):
		var ready := int(c.fitted[atm])
		lines.append("Skimmer on the cash machine in %s: %s." % [Districts.name_of(Cons.ATMS[atm]),
			"cards read, take it off (F)" if int(view.get("minute", 0)) >= ready else "reading cards till %s" % Main._clock(ready)])
	if int(c.get("cards", 0)) > 0:
		lines.append("%d cloned cards to cash: G at any cash machine, %d a machine a day." % [c.cards, Cons.CARDS_PER_ATM])
	if int(c.get("keys", 0)) > 0:
		lines.append("%d lifted car keys: F at a parked junker or mid car's door." % c.keys)
	return lines


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"pickpocketed":
			var keys: String = " There's a set of car keys in it: F at a parked junker or mid car's door." if e.get("keys", false) else ""
			return "Lifted a wallet: $%d.%s" % [e.pay, keys]
		"pickpocket_failed":
			return "Caught with your hand in a pocket. Heat +%d." % e.heat
		"cons_keys_used":
			main._emit({ev = "cons_unlocked", car = e.car})
			return "The lifted keys turn in the lock: E to get in."
		"mugged":
			return "They threw their wallet at your feet: $%d. Now walk away." % e.pay
		"skim_bought":
			return "Fence: one skimmer. It slips over a cash machine's card slot; give it six hours. (%d on you)" % e.skimmers
		"skim_fitted":
			return "Skimmer on. It reads every card that goes in: take it off after %s." % Main._clock(e.ready_at)
		"skim_spotted":
			return "Someone saw you fiddling with the cash machine and called it in. The skimmer's gone, and the heat's up."
		"skim_collected":
			return "Skimmer off: %d cards read, %d to cash (G at any cash machine, %d a machine a day)." % [e.cards, e.total, Cons.CARDS_PER_ATM]
		"skim_cashed":
			var camera: String = " The machine's camera got a good look at you: heat up." if int(e.caught) > 0 else ""
			return "Cashed %d cloned cards: $%d.%s" % [e.cards, e.pay, camera]
		"fake_passed":
			return "Passed $%d of fake notes at %s: $%d in real change." % [e.face, e.name, e.pay]
		"fake_caught":
			Net.tell(_last_peer, {ev = "cons_star"})
			return "The clerk at %s held the note up to the light, kept it and reached for the phone. Go." % e.name
	return ""


func on_net_event(e: Dictionary) -> bool:
	match e.get("ev", ""):
		"cons_unlocked":
			var car := main._find_car(str(e.get("car", "")))
			if car != null:
				car.set_meta("unlocked", true)
				car.set_meta("hacked", true)
			return true
		"cons_star":
			if main.wanted != null:
				main.wanted.report(Wanted.Crime.ASSAULT)
			Sfx.ui(&"sting_caught")
			return true
	return false


## Host: cons requests made away from their place are refused; a lifted key needs a parked car that
## isn't premium. Everything else is Cons'.
func host_op(op: Dictionary, peer: int) -> bool:
	var op_name: Variant = op.get("op")
	if not (op_name is String and SimModules.owner_of(op_name) is Cons):
		return false
	_last_peer = peer
	var at := _peer_at(peer)
	var why := ""
	match op_name:
		"use_keys":
			var car: Car = main._find_car(op.car) if op.get("car") is String else null
			if car == null or car.has_meta("stolen") or car.has_meta("traffic") or car.has_meta("armoured") \
					or HustlerOps.CAR_TIERS.get(car.kind, HustlerConfig.CarTier.PREMIUM) == HustlerConfig.CarTier.PREMIUM:
				why = "Those keys only fit a parked junker or mid car."
			elif Main._flat(at, car.global_position) > Places.REACH:
				why = "Stand at the car's door."
		"skim_buy":
			if Main._flat(at, main.places.fence) > Places.REACH * 2.0:
				why = "Skimmers come from the fence: ask him at his place."
		"skim_install", "skim_collect", "skim_cashout":
			var atm: Variant = op.get("atm")
			if not (atm is String and Cons.ATMS.has(atm) and near(at, main.places.extra_at(atm))):
				why = "Stand at the cash machine."
		"pass_fake":
			var shop: Variant = op.get("shop")
			if not (shop is String and Cons.SHOPS.has(shop) and near(at, _shop_pos(shop))):
				why = "Stand at the counter."
	if why == "":
		return false
	Net.tell(peer, {ev = "refused", reason = why, op = op})
	return true


# --- every frame ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	_tick_sweep(delta)
	_tick_install(delta)
	_tick_mug(delta)


func _tick_sweep(delta: float) -> void:
	if _sweep == null:
		return
	if not _usable(_sweep_ped) or main.seat.car != null \
			or Main._flat(main.player.global_position, _sweep_ped.global_position) > PICK_CANCEL:
		_sweep = null
		_sweep_ped = null
		main._say("They walked on before you got to the wallet.")
		return
	_sweep.tick(delta)
	_sweep_s += delta
	if _sweep_s > PICK_S:
		_pick_failed()


func _tick_install(delta: float) -> void:
	if _install_atm == "":
		return
	if main.seat.car != null or not near(main.player.global_position, main.places.extra_at(_install_atm)):
		_install_atm = ""
		main._say("Walked off the machine: the skimmer's still in your pocket.")
		return
	_install_s -= delta
	if _install_s > 0.0:
		return
	Net.request_op({op = "skim_install", atm = _install_atm, seen = _witnessed(null)})
	_install_atm = ""


## A gun aimed at someone close: MUG_S of it and they hand over their wallet. Lowering the gun or
## moving it off them calls it off.
func _tick_mug(delta: float) -> void:
	var arsenal := main.arsenal
	var aiming_gun: bool = arsenal.aiming and WeaponSpecs.get_spec(arsenal.current).kind == &"hitscan" and main.seat.car == null
	if _mug_over:
		_mug_over = aiming_gun
		return
	var target: Pedestrian = _aimed_ped() if aiming_gun else null
	if target != _mug_ped:
		_release_mug()
		_mug_ped = target
		_mug_s = 0.0
		if target != null:
			target.hold = true
			var to := main.player.global_position - target.global_position
			target.face(atan2(-to.x, -to.z))
			main._say("\"Whoa, whoa! Don't shoot!\"")
		return
	if _mug_ped == null:
		return
	_mug_s += delta
	if _mug_s < MUG_S:
		return
	var ped := _mug_ped
	var seen := _witnessed(ped)
	Net.request_op({op = "mug", seen = seen})
	if seen and main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
	_release_mug()
	ped.flee_from(main.player.global_position)
	_touch(ped)
	_mug_ped = null
	_mug_over = true


func _release_mug() -> void:
	if _usable(_mug_ped):
		_mug_ped.hold = false


# --- pickpocketing --------------------------------------------------------------------

func _start_sweep(ped: Pedestrian) -> void:
	if ped == null:
		return
	_sweep_ped = ped
	_sweep_s = 0.0
	_sweep = LockPick.new(HustlerConfig.CarTier.JUNKER, maxi(1, int(main.view.get("lockpick", 1))), _rng.randi())
	_sweep.pins = 1
	_sweep.window = minf(_sweep.window + PICK_WINDOW_BONUS, 0.5)
	_sweep._next_window()
	main._say("Two fingers into the pocket... F when the marker is in the window.")


func _press_sweep() -> void:
	if _sweep == null:
		return
	_sweep.press()
	if not _sweep.done():
		_pick_failed()
		return
	Sfx.ui(&"click")
	_touch(_sweep_ped)
	_sweep = null
	_sweep_ped = null
	Net.request_op({op = "pickpocket", success = true})


## The mark felt the hand: they shout, and run or (a tough one) turn on the player; anyone else
## watching calls the police.
func _pick_failed() -> void:
	var usable := _usable(_sweep_ped)
	var ped: Pedestrian = _sweep_ped if usable else null
	_sweep = null
	_sweep_ped = null
	if not usable:
		return
	_touch(ped)
	_shout(ped, "HEY! THIEF!")
	Sfx.ui(&"sting_caught")
	if ped.tough:
		ped.attack(main.player)
	else:
		ped.flee_from(main.player.global_position)
	if _witnessed(ped) and main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
		main._say("Someone saw it and is on the phone to the police.")
	Net.request_op({op = "pickpocket", success = false})


## A townsperson the player stands close behind, out of their sight, with a wallet still worth a try;
## null when there's none or the player stands at a mark (F there is the mark's).
func _pocket_near(at: Vector3) -> Pedestrian:
	if main.population == null or int(_cons().get("picks_left", 0)) <= 0 or main.arsenal.aiming:
		return null
	for mark in _marks:
		if Main._flat(at, mark) <= Places.REACH:
			return null
	if main._nearest_stolen(at) != null:
		return null
	var best: Pedestrian = null
	var best_d := PICK_REACH
	for ped: Pedestrian in main.population.pedestrians:
		if not _usable(ped) or ped.is_fighting() or ped.brain.is_fleeing() or _touched_lately(ped):
			continue
		var d := Main._flat(at, ped.global_position)
		if d <= best_d:
			best = ped
			best_d = d
	if best == null or best.can_see(main.player, NOTICE_REACH, NOTICE_ANGLE):
		return null
	return best


# --- mugging --------------------------------------------------------------------------

## The nearest townsperson within MUG_REACH on the crosshair's line, in clear sight; null for none,
## at the corner shop's till (that's a holdup) or once the day's muggings are used up.
func _aimed_ped() -> Pedestrian:
	if main.population == null or int(_cons().get("mugs_left", 0)) <= 0:
		return null
	var from := main.player.global_position
	if Main._flat(from, main.places.store) <= Places.REACH:
		return null
	var forward := -main.camera.camera.global_basis.z
	var ahead := Vector2(forward.x, forward.z)
	if ahead.length() < 0.01:
		return null
	var best: Pedestrian = null
	var best_d := MUG_REACH
	for ped: Pedestrian in main.population.pedestrians:
		if not _usable(ped) or ped.is_fighting() or _touched_lately(ped):
			continue
		var to := Vector2(ped.global_position.x - from.x, ped.global_position.z - from.z)
		var d := to.length()
		if d > best_d or d < 0.3 or absf(ahead.angle_to(to)) > MUG_AIM:
			continue
		if not Officer.clear_line(main.get_world_3d(), main.player.chest(), ped.global_position + Vector3.UP * 1.4):
			continue
		best = ped
		best_d = d
	# Whoever is already held stays held while the gun stays near them.
	if best == null and _usable(_mug_ped) and Main._flat(from, _mug_ped.global_position) <= MUG_REACH:
		var to := Vector2(_mug_ped.global_position.x - from.x, _mug_ped.global_position.z - from.z)
		if absf(ahead.angle_to(to)) <= MUG_AIM * 2.0:
			best = _mug_ped
	return best


# --- skimming -------------------------------------------------------------------------

## The cash machine within reach of `at`, or "".
func _atm_at(at: Vector3) -> String:
	for atm: String in Cons.ATMS:
		if near(at, main.places.extra_at(atm)):
			return atm
	return ""


## Whether F or G does anything at `atm` now: a skimmer to fit, one on it, or cards to cash there.
func _atm_has_use(atm: String) -> bool:
	var c := _cons()
	return c.get("fitted", {}).has(atm) or int(c.get("skimmers", 0)) > 0 \
		or (int(c.get("cards", 0)) > 0 and int(c.get("cash_left", {}).get(atm, 0)) > 0)


func _atm_act(atm: String) -> void:
	if _install_atm != "":
		main._say("Still fitting the skimmer: stay put.")
		return
	var c := _cons()
	var fitted: Dictionary = c.get("fitted", {})
	if fitted.has(atm):
		if int(main.view.minute) >= int(fitted[atm]):
			Net.request_op({op = "skim_collect", atm = atm})
		else:
			main._say("The skimmer's reading cards: take it off after %s." % Main._clock(int(fitted[atm])))
		return
	if int(c.get("skimmers", 0)) > 0:
		_install_atm = atm
		_install_s = INSTALL_S
		main._say("Fitting the skimmer over the card slot. Stay put, and hope nobody's looking.")
		return
	second("atm:" + atm)


func _atm_prompt(atm: String, c: Dictionary) -> String:
	if _install_atm == atm:
		return "Fitting the skimmer: %d s, stay put" % ceili(_install_s)
	var cash: String = ""
	if int(c.get("cards", 0)) > 0:
		cash = "   G  Cash %d cloned cards ($%d each)" % [mini(int(c.cards), int(c.get("cash_left", {}).get(atm, 0))), Cons.CARD_PAY]
	var fitted: Dictionary = c.get("fitted", {})
	if fitted.has(atm):
		if int(main.view.minute) >= int(fitted[atm]):
			return "F  Take the skimmer off (cards read)" + cash
		return "Cash machine: your skimmer reads cards till %s%s" % [Main._clock(int(fitted[atm])), cash]
	if int(c.get("skimmers", 0)) > 0:
		return "F  Fit a skimmer (%d on you)%s" % [c.skimmers, cash]
	return "Cash machine" + cash


# --- fake notes and lifted keys -------------------------------------------------------

## Where counter `shop` is in this world, or ZERO.
func _shop_pos(shop: String) -> Vector3:
	return main.places.store if shop == "store" else main.places.extra_at(shop)


## The counter within reach of `at` that takes a fake note now, or "". The corner shop's F mixes
## product while the player carries any, so it takes notes only from empty pockets.
func _shop_at(at: Vector3) -> String:
	for shop: String in Cons.SHOPS:
		if shop == "store" and not main.view.get("stock", {}).is_empty():
			continue
		if near(at, _shop_pos(shop)):
			return shop
	return ""


## The parked junker or mid car whose locked door the player stands at, or null.
func _keys_car() -> Car:
	var car := main._locked_car_at_door()
	if car == null or HustlerOps.CAR_TIERS.get(car.kind, HustlerConfig.CarTier.PREMIUM) == HustlerConfig.CarTier.PREMIUM:
		return null
	return car


# --- helpers --------------------------------------------------------------------------

## The cons block of the view ({} before the first view).
func _cons() -> Dictionary:
	return main.view.get("ext", {}).get(Cons.KEY, {})


## Where peer `peer` stands (the host's own player for peer 1).
func _peer_at(peer: int) -> Vector3:
	if main.puppets.has(peer):
		return (main.puppets[peer].body as Node3D).global_position
	return main.player.global_position


## `ped` (maybe freed: typed loosely so a freed one can be passed) is alive, on its feet and in the world.
func _usable(ped: Variant) -> bool:
	return is_instance_valid(ped) and ped.is_inside_tree() and not ped.is_dead() and not ped.is_down()


func _touch(ped: Variant) -> void:
	if not is_instance_valid(ped):
		return
	var now := Time.get_ticks_msec()
	for id: int in _touched.keys():
		if now - int(_touched[id]) >= AGAIN_MS:
			_touched.erase(id)
	_touched[ped.get_instance_id()] = now


func _touched_lately(ped: Pedestrian) -> bool:
	var when: int = _touched.get(ped.get_instance_id(), -AGAIN_MS)
	return Time.get_ticks_msec() - when < AGAIN_MS


## Whether a townsperson other than `except` is looking at the player from close enough to tell.
func _witnessed(except: Pedestrian) -> bool:
	if main.population == null:
		return false
	for ped: Pedestrian in main.population.pedestrians:
		if ped == except or not _usable(ped):
			continue
		if ped.global_position.distance_to(main.player.global_position) > WITNESS_M:
			continue
		if ped.can_see(main.player, WITNESS_M, WITNESS_ANGLE):
			return true
	return false


## A shout over `ped`'s head for SHOUT_S.
func _shout(ped: Pedestrian, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.modulate = Color("ef6b5b")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	main.add_child(label)
	label.global_position = ped.global_position + Vector3.UP * 2.3
	get_tree().create_timer(SHOUT_S).timeout.connect(label.queue_free)


## A cash machine's box, screen and sign at each ATM the world placed.
func _dress() -> void:
	var props := Node3D.new()
	props.name = "CashMachines"
	main.add_child(props)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("2f3a44")
	body.metallic = 0.4
	body.roughness = 0.5
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color("5fb0e6")
	screen.emission_enabled = true
	screen.emission = Color("5fb0e6")
	screen.emission_energy_multiplier = 0.8
	var ground: float = GroundBuilder.KERB_HEIGHT if main.city != null else 0.0
	for atm: String in Cons.ATMS:
		var at := main.places.extra_at(atm)
		if at == Vector3.ZERO:
			continue
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = ATM_SIZE
		mesh.material = body
		box.mesh = mesh
		box.position = Vector3(at.x, ground + ATM_SIZE.y / 2.0, at.z)
		props.add_child(box)
		var face := MeshInstance3D.new()
		var panel := BoxMesh.new()
		panel.size = Vector3(ATM_SIZE.x * 0.7, 0.35, 0.04)
		panel.material = screen
		face.mesh = panel
		face.position = box.position + Vector3(0, 0.35, ATM_SIZE.z / 2.0 + 0.02)
		props.add_child(face)
		var sign := Label3D.new()
		sign.text = "ATM"
		sign.font_size = 40
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = Vector3(at.x, ground + ATM_SIZE.y + 0.45, at.z)
		props.add_child(sign)


func _add_app() -> void:
	Phone.add_app("cons", "Cons", _app)


## The phone's Cons app: what's on hand, the skimmer to buy, every cash machine and every counter.
func _app(view: Dictionary) -> Array:
	var c: Dictionary = view.get("ext", {}).get(Cons.KEY, {})
	if c.is_empty():
		return [{text = "Nothing yet.", colour = Phone.COLOUR_DIM}]
	var rows: Array = [{text = "ON THE STREET", colour = Phone.COLOUR_HEAD},
		"Pockets: %d left today. F close behind someone who can't see you, then F on the mark." % int(c.picks_left),
		"Muggings: aim a gun at someone close for %d s. %d left today; witnesses call it in." % [roundi(MUG_S), int(c.mugs_left)]]
	if int(c.keys) > 0:
		rows.append("Lifted car keys: %d (F at a parked junker or mid car's door)." % c.keys)
	rows.append({text = "SKIMMING", colour = Phone.COLOUR_HEAD})
	rows.append("Skimmers on you: %d   Cloned cards: %d ($%d each, %d per machine a day)" % [c.skimmers, c.cards,
		Cons.CARD_PAY, Cons.CARDS_PER_ATM])
	rows.append({text = "A skimmer from the fence ($%d), standing at his place." % Cons.SKIMMER_PRICE, button = "Buy",
		op = {op = "skim_buy"}})
	rows.append({text = "The fence", track = main.places.fence})
	var minute := int(view.get("minute", 0))
	for atm: String in Cons.ATMS:
		var at := main.places.extra_at(atm)
		if at == Vector3.ZERO:
			continue
		var state := "free"
		if c.get("fitted", {}).has(atm):
			var ready := int(c.fitted[atm])
			state = "skimmer ready to take off" if minute >= ready else "skimmer on till %s" % Main._clock(ready)
		var colour: Color = Phone.COLOUR_WARN if c.get("fitted", {}).has(atm) else Phone.COLOUR_TEXT
		rows.append({text = "Cash machine, %s: %s, %d cards today" % [Districts.name_of(Cons.ATMS[atm]), state,
			int(c.get("cash_left", {}).get(atm, 0))], colour = colour, track = at})
	rows.append({text = "FAKE NOTES", colour = Phone.COLOUR_HEAD})
	rows.append("$%d face on you; a counter takes $%d at a time. Good notes pass, poor ones get you caught; a counter used twice in a day looks harder." % [
		int(view.get("fake_cash", 0)), Cons.STACK])
	for shop: String in Cons.SHOPS:
		var at := _shop_pos(shop)
		if at == Vector3.ZERO:
			continue
		var today: String = " (passed one today)" if c.get("passed_today", {}).has(shop) else ""
		rows.append({text = "%s%s" % [String(Cons.SHOPS[shop]).capitalize(), today], track = at})
	rows.append({text = "Passed %d, caught %d." % [int(c.get("passed", 0)), int(c.get("caught", 0))], colour = Phone.COLOUR_DIM})
	return rows
