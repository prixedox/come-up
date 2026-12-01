class_name BankJob
extends WorldJob
## The bank (milestone 11.7, reworked in the full-game pass: bank-finale), the big one. Preps: "inside_man"
## and "thermal_drill", bought at the bank by day (F), a getaway car by the garage (Main), and the
## approach's own (HeistPlanner, G at the bank). The finale is played in the bank's lobby (Interiors
## 'bank', under the street mark) and goes the way view.heist_plans.bank.approach says:
## - quiet, by night (QUIET_FROM..QUIET_TO), with the cleaner's key: F at the bank picks the staff door
##   (LockPick, STAFF_PINS pins) and lets the crew in at the back of the office. Inside, a StealthRun:
##   QUIET_GUARDS guards and QUIET_CAMERAS cameras out of the candidates below. F at the vault starts the
##   quiet drill, QUIET_DRILL_S, which runs while someone stands within DRILL_REACH of the vault door. Get
##   spotted and it goes loud on the spot, the take capped at QUIET_CAP.
## - loud, any time (out of hours the time lock is on: the drill takes NIGHT_DRILL_MULT longer): walking
##   into the lobby with a gun in hand starts the drill (VAULT_S) and the siege: two wanted stars and
##   WAVES of armed responders through both doors, one wave every WAVE_EVERY_S, run by HostEnemies.
## - con, by day, with the inspector's papers: in unarmed, F at the counter, then INSPECT_S standing by the
##   vault and it opens with no drill. A gun drawn inside turns it loud.
## Once the vault is open everyone in the lobby carries the take; the first of them ESCAPE_M clear of the
## bank finishes the heist (heist_finish, clean: quiet and con 1.0, loud LOUD_BASE + LOUD_WAVES x waves
## cleared / WAVES, a gunman who bolted BOLT_COST off). Every player inside speeds the drill.
##
## Co-op: the host runs the finale (the clock, the waves, the take) and sends its state as
## {ev = "bank_state"} at SEND_HZ; players ask for the steps with {op = "bank", act}. The lock pick and
## the walk in are each player's own.

## The loud drill's seconds (before the hacker's timer mult).
const VAULT_S := 60.0
const QUIET_DRILL_S := 90.0
const INSPECT_S := 20.0
## Out of opening hours the vault's time lock is on: the loud drill takes this much longer.
const NIGHT_DRILL_MULT := 1.25
## Opening hours, game minutes of the day.
const OPENS := 9 * 60
const CLOSES := 17 * 60
## The quiet route's hours: the staff door is only worth picking when the bank's empty.
const QUIET_FROM := 22 * 60
const QUIET_TO := 4 * 60
const STAFF_PINS := 3
## How close (m, on the ground) to the vault door the drill or the inspection needs someone.
const DRILL_REACH := 3.0
## How close to the counter's middle F talks to the teller.
const COUNTER_REACH := 2.5
## Responders per wave, a wave every WAVE_EVERY_S (times the response clock), the first after WAVE_FIRST_S.
const WAVES: Array[int] = [3, 4, 5]
const WAVE_EVERY_S := 20.0
const WAVE_FIRST_S := 6.0
## What each wave carries.
const WAVE_WEAPONS: Array = [[&"pistol"], [&"pistol", &"shotgun"], [&"samopal", &"vosa", &"shotgun"]]
const QUIET_GUARDS := 2
const QUIET_CAMERAS := 2
## The take's share: the quiet run that went loud is capped; loud is LOUD_BASE plus LOUD_WAVES for every
## wave put down.
const QUIET_CAP := 0.75
const LOUD_BASE := 0.6
const LOUD_WAVES := 0.4
const BOLT_COST := 0.1
## A gunman with nerve under BOLT_NERVE may bolt at the start of a siege, BOLT_CHANCE of the time.
const BOLT_NERVE := 0.3
const BOLT_CHANCE := 0.2
## The first carrier this far (m, on the ground) from the bank's mark gets the take home.
const ESCAPE_M := 40.0
## Seconds with nobody in the lobby before a finale with the vault still shut is lost.
const LEFT_GRACE_S := 6.0
## Host state broadcasts per second.
const SEND_HZ := 2.0
## Crew roles (crew-roles): a static helper with timer_mult(view) and spawn_ally(main, view), used when present.
const ROLES_PATH := "res://scripts/world/heist_roles.gd"
## The StealthRun's candidates, in the lobby's room coordinates (see Interiors.BANK_*).
const GUARD_ROUTES: Array = [
	[Vector3(-8.0, 0, 4.5), Vector3(8.0, 0, 4.5), Vector3(8.0, 0, 1.0), Vector3(-8.0, 0, 1.0)],
	[Vector3(-8.5, 0, -2.5), Vector3(2.0, 0, -2.5), Vector3(2.0, 0, -5.4), Vector3(-5.0, 0, -5.4)],
	[Vector3(4.5, 0, -2.2), Vector3(9.0, 0, -2.2), Vector3(9.0, 0, -5.0), Vector3(4.5, 0, -5.0)],
]
## [floor spot, the way it looks (x, z)].
const CAMERA_SPOTS: Array = [
	[Vector3(-9.5, 0, 6.5), Vector2(1, -1)],
	[Vector3(9.5, 0, 6.5), Vector2(-1, -1)],
	[Vector3(2.5, 0, -6.6), Vector2(-1, 0.5)],
	[Vector3(9.5, 0, -1.6), Vector2(-1, -1)],
]

## The finale as the host has it (every peer's copy): see _blank.
var state := _blank()
## The quiet route's guards and cameras.
var run: StealthRun

## This player's pick at the staff door, or null.
var _pick: LockPick
## This player picked the door and waits for the host to let the crew in.
var _picked := false
var _ask_s := 0.0
## Said why the vault isn't ready to this player since they came in.
var _warned := false
## Host: seconds the lobby stood empty, and to the next state broadcast.
var _empty_s := 0.0
var _send_s := 0.0
var _rng := RandomNumberGenerator.new()


func setup(game: Main) -> void:
	super(game)
	name = "BankJob"
	_rng.randomize()
	run = StealthRun.make(main, "bank")
	run.alarm.connect(_on_alarm)
	if main.player != null:
		main.player.died.connect(_on_player_died)


static func is_open(minute: int) -> bool:
	var m := minute % HustlerConfig.MINUTES_PER_DAY
	return m >= OPENS and m < CLOSES


static func is_quiet_hours(minute: int) -> bool:
	var m := minute % HustlerConfig.MINUTES_PER_DAY
	return m >= QUIET_FROM or m < QUIET_TO


## The take's share for a finale that went `phase`: `capped` when a quiet run was found out, `cleared`
## waves of WAVES put down, `bolted` when the gunman ran.
static func clean_of(phase: String, capped: bool, cleared: int, bolted: bool) -> float:
	var clean := 1.0
	if phase == "loud":
		clean = LOUD_BASE + LOUD_WAVES * clampf(float(cleared) / WAVES.size(), 0.0, 1.0)
		if capped:
			clean = minf(clean, QUIET_CAP)
	if bolted:
		clean -= BOLT_COST
	return clampf(clean, 0.0, 1.0)


## The crew's timer mult on the drill (a hacker's skill), 1.0 without one.
static func crew_timer_mult(view: Dictionary) -> float:
	var roles := _roles()
	if roles != null:
		return float(roles.call("timer_mult", view))
	var hacker: Variant = view.get("heist_roles", {}).get("hacker", {})
	if hacker is Dictionary and not hacker.is_empty():
		return clampf(1.0 - 0.4 * float(hacker.get("skill", 0.0)), 0.4, 1.0)
	return 1.0


static func _roles() -> GDScript:
	if not ResourceLoader.exists(ROLES_PATH):
		return null
	var script := load(ROLES_PATH) as GDScript
	if script == null:
		return null
	for m: Dictionary in script.get_script_method_list():
		if m.name == "timer_mult":
			return script
	return null


static func _blank() -> Dictionary:
	return {phase = "", drill_left = -1.0, drill_total = 0.0, inspect_left = -1.0, vault_open = false,
		capped = false, bolted = false, wave_t = 0.0, waves_spawned = 0, cleared = [], carriers = []}


## --- Where things are --------------------------------------------------------------------

## At the bank's mark on the street (not in the lobby under it).
func at_bank() -> bool:
	var at := main.player.global_position
	return Main._flat(at, main.places.bank) <= Places.REACH and at.y > main.places.bank.y - Interiors.DEPTH / 2.0


func drilling() -> bool:
	return busy()


func busy() -> bool:
	return state.phase != ""


## A point of the lobby, from its room coordinates.
func lobby(local: Vector3) -> Vector3:
	return main.interiors.room("bank").global_position + local


func in_lobby(at: Vector3) -> bool:
	return main.interiors != null and main.interiors.room_at(at) == "bank"


func vault_at() -> Vector3:
	return lobby(Interiors.BANK_VAULT)


## Where a player who came in by the staff door stands.
func staff_door_in() -> Vector3:
	return lobby(Interiors.BANK_STAFF_DOOR + Vector3(0, 0.1, 1.0))


func _approach() -> String:
	return String(main.view.get("heist_plans", {}).get("bank", {}).get("approach", "loud"))


func _blocker() -> String:
	return String(main.view.get("heist_blockers", {}).get("bank", ""))


func _gun_in_hand() -> bool:
	return main.arsenal != null and WeaponSpecs.get_spec(main.arsenal.current).get("kind") == &"hitscan"


## Why the front door won't let a player in now, or "" (Interiors asks, at E).
func front_refusal() -> String:
	if busy() and state.phase != "quiet":
		return ""
	if state.phase == "quiet":
		return "The front's locked and alarmed. Your crew's in by the staff door: F here to slip round."
	if main.view.is_empty() or is_open(main.view.minute):
		return ""
	if _approach() == "loud" and _blocker() == "":
		return ""
	return "The bank's shut. It opens at 09:00."


## --- On the street: F at the bank's mark ---------------------------------------------------

func act(spot_id := "") -> void:
	if spot_id != "":
		_act_inside(spot_id)
		return
	if _pick != null:
		_pick.press()
		Sfx.ui(&"click")
		if _pick.done():
			_pick = null
			_picked = true
			main._say("Click. The staff door gives.")
			Net.request_op({op = "bank", act = "quiet"})
		return
	if state.phase == "quiet":
		main.player.teleport(staff_door_in())
		main._say("In by the staff door. Stay out of their sight; melee takes a guard down quietly.")
		return
	var next: String = main.view.get("heist_next", {}).get("bank", "")
	if next in ["inside_man", "thermal_drill"]:
		if not is_open(main.view.minute):
			main._say("The bank's shut. It opens at 09:00.")
			return
		Net.request_op({op = "heist_prep", heist = "bank", prep = next})
		return
	var blocker := _blocker()
	if blocker != "":
		main._say(blocker)
		return
	if busy():
		main._say("The job's on inside: E to go in.")
		return
	match _approach():
		"quiet":
			if not is_quiet_hours(main.view.minute):
				main._say("The staff door's for after 22:00, when the bank's empty. Come back then.")
				return
			_pick = LockPick.new(HustlerConfig.CarTier.JUNKER, maxi(1, int(main.view.get("lockpick", 1))), _rng.randi())
			_pick.pins = STAFF_PINS
			main._say("Round the back with the cleaner's key: the outer gate's open, the staff door's lock isn't. F to set each pin.")
		"con":
			main._say("By day, in unarmed (E), and F at the counter with the inspector's papers.")
		_:
			main._say("Go in (E) with a gun in your hand and the siege starts.%s" % (
				"" if is_open(main.view.minute) else " Out of hours the time lock's on: the drill's slower."))


func prompt(spot_id := "") -> String:
	if spot_id != "":
		return _prompt_inside(spot_id)
	if main.view.is_empty():
		return ""
	if _pick != null:
		return "Picking the staff door: pin %d/%d  %s  F when the marker is in the window" % [_pick.pins_set + 1,
			_pick.pins, PrintPanel.bar(_pick.marker, Vector2(_pick.window_start, _pick.window_start + _pick.window))]
	var next: String = main.view.get("heist_next", {}).get("bank", "")
	if next in ["inside_man", "thermal_drill"]:
		return "F  %s ($%d, by day)" % [Heists.PREPS[next].name, Heists.PREPS[next].price]
	if state.phase == "quiet":
		return "F  Slip in by the staff door"
	if busy():
		return "The bank job's on: E to go in"
	if _blocker() != "":
		return "The bank (Tab: what the job needs)"
	match _approach():
		"quiet":
			return "F  Pick the staff door (%d pins)" % STAFF_PINS if is_quiet_hours(main.view.minute) else "The bank: the staff door after 22:00"
		"con":
			return "E  Go in unarmed, F at the counter" if is_open(main.view.minute) else "The bank: the inspector calls by day"
	return "E  Go in with a gun out: hit the bank"


## --- In the lobby ---------------------------------------------------------------------------

func spot(at: Vector3) -> String:
	if main == null or main.view.is_empty() or not in_lobby(at):
		return ""
	# A guard's radio or a camera's wire comes first.
	if run != null and run.spot(at) != "":
		return ""
	if not state.vault_open and Main._flat(at, vault_at()) <= DRILL_REACH:
		return "vault"
	if state.phase == "" and Main._flat(at, lobby(Interiors.BANK_COUNTER)) <= COUNTER_REACH:
		return "counter"
	return "inside" if busy() else ""


func _act_inside(spot_id: String) -> void:
	match spot_id:
		"vault":
			if state.phase == "quiet" and state.drill_left < 0.0:
				Net.request_op({op = "bank", act = "drill"})
			elif state.phase == "":
				main._say(_blocker() if _blocker() != "" else "A door like that wants a drill, or the inspector's word.")
		"counter":
			if _approach() == "con" and _blocker() == "" and is_open(main.view.minute):
				if _gun_in_hand():
					main._say("Put the gun away first: inspectors don't carry.")
					return
				Net.request_op({op = "bank", act = "con"})
			else:
				main._say("\"Next, please.\"")


func _prompt_inside(spot_id: String) -> String:
	match spot_id:
		"counter":
			if _approach() == "con" and _blocker() == "" and is_open(main.view.minute):
				return "F  Show the inspector's papers"
			return "The counter"
		"vault":
			if state.phase == "quiet" and state.drill_left < 0.0:
				return "F  Set the quiet drill on the vault (%d s)" % ceili(QUIET_DRILL_S * crew_timer_mult(main.view))
	return _status()


## The HUD line while the finale is on.
func _status() -> String:
	if state.vault_open:
		return "The take's in the bag: get %d m clear of the bank (E at the front door to get out)" % roundi(ESCAPE_M)
	var waves := ""
	if state.phase == "loud":
		waves = "   Wave %d/%d, %d down" % [state.waves_spawned, WAVES.size(), state.cleared.size()]
	if state.phase == "con":
		return "Inspection: %d s. Stand by the vault, hands where they can see them" % ceili(state.inspect_left)
	if state.drill_left >= 0.0:
		return "Vault: %d s (someone within %d m of it; more of you, faster)%s" % [ceili(state.drill_left), roundi(DRILL_REACH), waves]
	if state.phase == "quiet":
		return "Quiet: F at the vault to drill it. Melee takes a guard down; cut the cameras' wires"
	return "The bank job's on%s" % waves


func phone_lines(_view: Dictionary) -> Array[String]:
	if not busy():
		return []
	return ["Bank (%s): %s." % [state.phase, _status()]]


## --- Every frame --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	_tick_pick(delta)
	_tick_local(delta)
	if Net.is_host_or_offline() and busy():
		_tick_host(delta)


func _tick_pick(delta: float) -> void:
	if _pick == null:
		return
	if not at_bank():
		_pick = null
		main._say("Stopped picking the staff door.")
		return
	_pick.tick(delta)


## This player: a gun drawn in the lobby starts the siege (or turns the con loud).
func _tick_local(delta: float) -> void:
	_ask_s -= delta
	if not in_lobby(main.player.global_position):
		_warned = false
		return
	if not _gun_in_hand() or not state.phase in ["", "con"] or _ask_s > 0.0:
		return
	if state.phase == "" and _blocker() != "":
		if not _warned:
			_warned = true
			main._say("Not yet: %s" % _blocker())
		return
	_ask_s = 1.0
	Net.request_op({op = "bank", act = "loud"})


func _on_player_died() -> void:
	if state.vault_open and multiplayer.get_unique_id() in state.carriers:
		Net.request_op({op = "bank", act = "dropped"})


## --- Host ---------------------------------------------------------------------------------

func host_op(op: Dictionary, peer: int) -> bool:
	if op.get("op") != "bank":
		return false
	match op.get("act"):
		"quiet":
			_start_quiet(peer)
		"drill":
			if state.phase == "quiet" and state.drill_left < 0.0 and not state.vault_open \
					and Main._flat(_peer_pos(peer), vault_at()) <= DRILL_REACH + 1.0:
				state.drill_total = QUIET_DRILL_S * crew_timer_mult(main.view)
				state.drill_left = state.drill_total
				main._emit({ev = "done", text = "The quiet drill bites. %d s: someone stay by it." % ceili(state.drill_left)})
				_send()
		"con":
			_start_con(peer)
		"loud":
			if not in_lobby(_peer_pos(peer)):
				return true
			if state.phase == "" and main.sim.heist_blocker("bank") != "":
				return true
			if state.phase in ["", "con"]:
				_go_loud("gun")
		"dropped":
			state.carriers.erase(peer)
			_send()
	return true


func _start_quiet(peer: int) -> void:
	var why := ""
	if busy():
		why = "The job's already on."
	elif not is_quiet_hours(main.sim.state.minute):
		why = "It's not late enough: the staff are still in."
	elif HeistPlans.approach_of(main.sim, "bank") != "quiet":
		why = "This run isn't planned quiet."
	else:
		why = main.sim.heist_blocker("bank")
	if why != "":
		Net.tell(peer, {ev = "done", text = why})
		return
	state = _blank()
	state.phase = "quiet"
	_empty_s = 0.0
	var candidates: Array = []
	for route: Array in GUARD_ROUTES:
		candidates.append({kind = "guard", route = route.map(func(p: Vector3) -> Vector3: return lobby(p))})
	for cam: Array in CAMERA_SPOTS:
		var look: Vector2 = cam[1]
		candidates.append({kind = "camera", at = lobby(cam[0]), yaw = atan2(-look.x, -look.y)})
	run.candidates = candidates
	run.pick_guards = mini(GUARD_ROUTES.size(), QUIET_GUARDS + HeistPlans.extra_guards(main.view, "bank"))
	run.pick_cameras = QUIET_CAMERAS
	# The office is dark by night; only the vault's lit rim shows anyone up close.
	run.concealed = func(target: Node3D) -> bool: return Main._flat(target.global_position, vault_at()) > DRILL_REACH + 1.0
	run.start()
	_send()
	Net.tell(peer, {ev = "bank_enter"})
	main._emit({ev = "done", text = "The staff door's open. Inside: %d guards on their rounds and cameras. Drill the vault quietly." % run.guards.size()})


func _start_con(peer: int) -> void:
	var why := ""
	if busy():
		why = "The job's already on."
	elif not is_open(main.sim.state.minute):
		why = "The bank's shut: inspectors call in opening hours."
	elif HeistPlans.approach_of(main.sim, "bank") != "con":
		why = "This run isn't planned as a con."
	elif Main._flat(_peer_pos(peer), lobby(Interiors.BANK_COUNTER)) > COUNTER_REACH + 1.0:
		why = "Talk to them at the counter."
	else:
		why = main.sim.heist_blocker("bank")
	if why != "":
		Net.tell(peer, {ev = "done", text = why})
		return
	state = _blank()
	state.phase = "con"
	state.inspect_left = INSPECT_S
	_empty_s = 0.0
	_send()
	main._emit({ev = "done", text = "\"The safe inspector? Of course, this way.\" Stand by the vault for the inspection: %d s. No guns." % roundi(INSPECT_S)})


## Host: the siege starts (a gun drawn, a con gone wrong, a quiet run found out).
func _go_loud(reason: String) -> void:
	if state.phase == "loud":
		return
	var was: String = state.phase
	if was == "":
		state = _blank()
		_empty_s = 0.0
	state.phase = "loud"
	state.capped = was == "quiet"
	state.inspect_left = -1.0
	state.wave_t = 0.0
	if not state.vault_open and state.drill_left < 0.0:
		var night := 1.0 if is_open(main.sim.state.minute) else NIGHT_DRILL_MULT
		state.drill_total = VAULT_S * crew_timer_mult(main.view) * night
		state.drill_left = state.drill_total
	var gunman := _gunman()
	if not gunman.is_empty():
		if float(gunman.get("nerve", 1.0)) < BOLT_NERVE and _rng.randf() < BOLT_CHANCE:
			state.bolted = true
		else:
			_spawn_ally()
	var text: String
	match reason:
		"alarm": text = "The alarm's on: they're coming. Finish the drill and hold the lobby."
		_: text = "Everybody down! The drill's on the vault: hold the lobby, they'll come through both doors."
	if state.bolted:
		text += " %s took one look and ran: you're a gun short." % String(gunman.get("name", "Your gunman"))
	main._emit({ev = "bank_loud", text = text})
	_send()


## The crew's gunman for this heist from the view (crew-roles), or {}.
func _gunman() -> Dictionary:
	var g: Variant = main.view.get("heist_roles", {}).get("gunman", {})
	return g if g is Dictionary else {}


func _spawn_ally() -> void:
	var roles := _roles()
	if roles == null:
		return
	for m: Dictionary in roles.get_script_method_list():
		if m.name == "spawn_ally":
			roles.call("spawn_ally", main, main.view)
			return


## Host: the quiet run's alarm rang.
func _on_alarm(_reason: String) -> void:
	if Net.is_host_or_offline() and state.phase == "quiet":
		_go_loud("alarm")


func _tick_host(delta: float) -> void:
	var inside := _peers_in_lobby()
	var at_vault := _peers_near(vault_at(), DRILL_REACH)
	if not state.vault_open:
		if inside.is_empty():
			_empty_s += delta
			if _empty_s >= LEFT_GRACE_S:
				_end("Everyone walked out with the vault still shut. Nothing.")
				return
		else:
			_empty_s = 0.0
		if state.phase == "con" and at_vault > 0:
			state.inspect_left -= delta
			if state.inspect_left <= 0.0:
				_open_vault(inside, "The inspector signs it off and the vault swings open. Bag it and walk out.")
		elif state.drill_left >= 0.0 and at_vault > 0:
			state.drill_left -= delta * maxi(1, inside.size())
			if state.drill_left <= 0.0:
				_open_vault(inside, "The drill's through: the vault's open. Bag it and get clear.")
	if state.phase == "loud":
		_tick_waves(delta)
	if state.vault_open:
		_tick_escape()
		if not busy():
			return
	_send_s -= delta
	if _send_s <= 0.0:
		_send()


func _open_vault(inside: Array, text: String) -> void:
	state.vault_open = true
	state.drill_left = -1.0
	state.inspect_left = -1.0
	state.carriers = inside.duplicate()
	Sfx.at(&"click", vault_at())
	main._emit({ev = "done", text = text})
	_send()


func _tick_waves(delta: float) -> void:
	state.wave_t += delta
	var every := WAVE_EVERY_S * HeistPlans.timer_mult(main.view, "bank") * (1.25 if HeistPlans.slower_police(main.view, "bank") else 1.0)
	if state.waves_spawned < WAVES.size() and state.wave_t >= WAVE_FIRST_S + every * state.waves_spawned:
		_spawn_wave(state.waves_spawned)
		state.waves_spawned += 1
		_send()
	for k in state.waves_spawned:
		if k in state.cleared:
			continue
		var men: Array = main.enemies.group(_group(k)) if main.enemies != null else []
		if men.all(func(n: Variant) -> bool: return HostEnemies.is_out(n)):
			state.cleared.append(k)
			main._emit({ev = "done", text = "Wave %d down." % (k + 1) + (" That's all of them." if state.cleared.size() == WAVES.size() else "")})
			_send()


func _spawn_wave(k: int) -> void:
	main._emit({ev = "done", text = "Wave %d: %d armed men at the doors." % [k + 1, WAVES[k]], cue = "sting_caught"})
	if main.enemies == null:
		return
	var doors: Array[Vector3] = [main.interiors.door_inside("bank") - Vector3(0, 0, 0.8) + Vector3(0, 0.1, 0), staff_door_in()]
	var guns: Array = WAVE_WEAPONS[k]
	for i in WAVES[k]:
		var door: Vector3 = doors[i % doors.size()]
		var at := door + Vector3((floorf(i / 2.0) - 0.5) * 1.4, 0, 0)
		var man := main.enemies.spawn({id = "bank:%d:%d:%d" % [main.sim.state.minute, k, i], seed = 400 + k * 17 + i * 5,
			at = at, weapon = guns[i % guns.size()], tough = true, health = 100.0 + 15.0 * k, group = _group(k), hold = true})
		if man != null:
			main.enemies.engage(man)


static func _group(k: int) -> String:
	return "bank_w%d" % k


func _tick_escape() -> void:
	for peer: int in state.carriers.duplicate():
		var at := _peer_pos(peer)
		if not at.is_finite():
			state.carriers.erase(peer)
		elif Main._flat(at, main.places.bank) > ESCAPE_M:
			_finish()
			return
	if state.carriers.is_empty():
		_end("Nobody got the take out. It's on the bank's floor.")


func _finish() -> void:
	var clean := clean_of(state.phase, state.capped, state.cleared.size(), state.bolted)
	Net.request_op({op = "heist_finish", heist = "bank", clean = clean})
	_end("")


## Host: the finale is over (`text` says why, "" for none): the guards, the cameras and the responders go.
func _end(text: String) -> void:
	if run.active:
		run.stop()
	if main.enemies != null:
		for k in WAVES.size():
			main.enemies.clear(_group(k))
	state = _blank()
	_empty_s = 0.0
	_send()
	if text != "":
		main._emit({ev = "done", text = text})


func _send() -> void:
	_send_s = 1.0 / SEND_HZ
	Net.broadcast({ev = "bank_state", state = state.duplicate(true)})


## Host: the peers (1 for the host) standing in the lobby.
func _peers_in_lobby() -> Array:
	var out := []
	for peer in _peers():
		if in_lobby(_peer_pos(peer)):
			out.append(peer)
	return out


func _peers_near(at: Vector3, reach: float) -> int:
	var count := 0
	for peer in _peers():
		var p := _peer_pos(peer)
		if in_lobby(p) and Main._flat(p, at) <= reach:
			count += 1
	return count


func _peers() -> Array[int]:
	var out: Array[int] = [1]
	for peer: int in main.puppets:
		out.append(peer)
	return out


## Host: where player `peer` is, INF when they're gone.
func _peer_pos(peer: int) -> Vector3:
	if peer == 1 or not Net.online():
		return main.player.global_position
	var puppet: Dictionary = main.puppets.get(peer, {})
	if puppet.is_empty() or not is_instance_valid(puppet.get("body")):
		return Vector3.INF
	return (puppet.body as Node3D).global_position


## --- Every peer: the host's word --------------------------------------------------------------

func on_net_event(e: Dictionary) -> bool:
	match e.get("ev"):
		"bank_state":
			if not Net.is_host_or_offline() and e.get("state") is Dictionary:
				var was_open: bool = state.vault_open
				state = _blank()
				state.merge(e.state, true)
				if not was_open and state.vault_open:
					Sfx.at(&"click", vault_at())
			if state.phase != "quiet":
				_picked = false
			return true
		"bank_enter":
			_picked = false
			_pick = null
			main.player.teleport(staff_door_in())
			return true
		"bank_loud":
			_say_loud(String(e.get("text", "")))
			return true
	return false


## Every player: the siege is on. Those in or by the bank get the stars.
func _say_loud(text: String) -> void:
	Sfx.at(CrimeSounds.ALARM, vault_at())
	var at := main.player.global_position
	if main.wanted != null and (in_lobby(at) or Main._flat(at, main.places.bank) <= ESCAPE_M):
		# Two stars: the most the engine's police have.
		main.wanted.report(Wanted.Crime.ASSAULT_OFFICER)
	if text != "":
		main._say(text)
