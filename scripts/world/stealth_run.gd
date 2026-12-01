class_name StealthRun
extends WorldJob
## One heist's quiet approach (stealth kit): its StealthGuards and StealthCameras, the alarm they share,
## the radio checks after a takedown, and the score of how clean it went. A WorldJob (so a Node), made
## on every peer by the heist that uses it (StealthRun.make), registered with Main like any job: Main
## asks it where the player stands (a ringing radio to answer, a camera's wire to cut), passes it the
## host's replicated events and the players' requests.
##
## The run itself is the host's. start() (from any peer: a guest's goes to the host as a request) rolls
## the layout from `candidates` (setup_random) unless given one, builds it, and tells the guests, who
## build puppets of the same guards and cameras. The host then broadcasts the meters, the guards' moves
## and the alarm as {ev = "stealth", run, meter, alarm, ...} at SEND_HZ; every player's DetectMeter shows
## them. The alarm (signal `alarm`, on every peer) is the heist's to answer: going loud, the police.
##
## A heist using it:
##   run = StealthRun.make(main, "bank")
##   run.candidates = [{kind = "guard", route = [a, b, c]}, {kind = "camera", at = p, yaw = y}, ...]
##   run.alarm.connect(_on_alarm)
##   run.start()            # at the door; run.stop() when out, then run.summary() for the score

signal alarm(reason: String)
signal started
signal stopped

## Seconds after a quiet takedown before the guard's radio asks him to check in.
const RADIO_DELAY_S := 20.0
## Seconds to answer it (F by him).
const RADIO_WINDOW_S := 6.0
## How close (m) a player must be to the downed guard to answer his radio.
const RADIO_REACH := 6.0
## How close (m, on the ground) to a camera to cut its wire.
const CUT_REACH := 2.5
## A hit from closer than this (m) with a melee weapon is a quiet takedown.
const MELEE_REACH := 3.0
## A shot fired within this (m) of a guard is heard by every guard.
const HEAR_SHOT := 40.0
## A camera that grows suspicious calls the nearest guard within this (m) to look.
const CALL_GUARD := 30.0
## Host broadcasts per second.
const SEND_HZ := 10.0
## Downed bodies other guards may notice: slowly (RISE_HIDDEN) unless they walk within CLOSE of one.
const BODIES_SEEN := true
const RADIO_CALLS: Array[String] = [
	"Post %d, check in.", "Post %d, you there? Over.", "Post %d, talk to me.", "Post %d, radio check.",
]
const ALARM_TEXTS := {
	"seen": "Spotted. The alarm's ringing: it's loud now.",
	"camera": "The camera caught you. The alarm's ringing: it's loud now.",
	"radio": "Nobody answered the radio. They know: the alarm's ringing.",
	"shot": "A shot inside: every guard heard it. The alarm's ringing.",
	"body": "They found a man down. The alarm's ringing.",
}

## The run's name, unique among runs: the heist's id.
var id := ""
## What setup_random picks from: {kind = "guard", route: Array of Vector3} or {kind = "camera", at:
## Vector3 (the floor under it), yaw: float (rad, 0 faces -Z)}.
var candidates: Array = []
## How many of each kind setup_random picks; -1 picks half the candidates of that kind, rounded up.
var pick_guards := -1
var pick_cameras := -1
## The layout this run is built from: {guards: [{seed, route}], cameras: [{at, yaw, phase}]}.
var layout := {}
## Lies the radio will still believe.
var radio_answers := 2
## Multiplies every guard's and camera's sight (modifiers). Set before start(). The players' stealth
## skill (SkillEffects.crew_sight_mult) shortens it further each tick.
var sight_mult := 1.0
## Host: (target: Node3D) -> bool, whether a player is crouched or in shadow. Unset: in shadow by night.
var concealed := Callable()
var active := false
var alarmed := false
var alarm_reason := ""
## Seconds of the run nobody was suspicious of anyone: for skills and the clean score.
var undetected_seconds := 0.0
var elapsed := 0.0
var takedowns := 0
## The highest meter of every guard and camera, every peer.
var meter := 0.0
var guards: Array[StealthGuard] = []
var cameras: Array[StealthCamera] = []

## Host: radio checks coming: [{guard: int, in_s: float (till it rings), window: float (-1 till then)}].
var _radios: Array[Dictionary] = []
## Every peer: the ringing radio, {guard, window}, or {}.
var _ringing := {}
var _send_s := 0.0
var _rng := RandomNumberGenerator.new()
var _sync_asked := false


## A run called `run_id`, registered with `game`. Call it on every peer, at the heist's setup.
static func make(game: Main, run_id: String) -> StealthRun:
	var run := StealthRun.new()
	run.id = run_id
	game.register_job(run)
	return run


func setup(game: Main) -> void:
	super(game)
	name = "StealthRun_%s" % id
	_rng.seed = hash([id, Time.get_ticks_usec()])


## Picks this run's layout among `pool` (see candidates): pick_guards guard routes and pick_cameras
## camera spots, shuffled with `rng`, so each run differs. Each guard gets a seed for his looks.
func setup_random(pool: Array, rng: RandomNumberGenerator) -> Dictionary:
	var routes: Array = []
	var spots: Array = []
	for c: Variant in pool:
		if not c is Dictionary:
			continue
		if c.get("kind") == "guard" and c.get("route") is Array and not (c.route as Array).is_empty():
			routes.append(c)
		elif c.get("kind") == "camera" and c.get("at") is Vector3:
			spots.append(c)
	_shuffle(routes, rng)
	_shuffle(spots, rng)
	var n_guards := pick_guards if pick_guards >= 0 else ceili(routes.size() / 2.0)
	var n_cameras := pick_cameras if pick_cameras >= 0 else ceili(spots.size() / 2.0)
	var out := {guards = [], cameras = []}
	for i in mini(n_guards, routes.size()):
		var route: Array = (routes[i].route as Array).duplicate()
		# Half the guards walk their round the other way.
		if rng.randf() < 0.5:
			route.reverse()
		out.guards.append({seed = rng.randi() % 100000, route = route})
	for i in mini(n_cameras, spots.size()):
		out.cameras.append({at = spots[i].at, yaw = float(spots[i].get("yaw", 0.0)), phase = rng.randf_range(0.0, StealthCamera.SWEEP_S * 2.0)})
	layout = out
	return out


## Starts the run: from a guest, asks the host. `given` is a layout to use instead of a random one.
func start(given := {}) -> void:
	if not Net.is_host_or_offline():
		Net.request_op({op = "stealth", run = id, act = "start"})
		return
	if active:
		return
	if not given.is_empty():
		layout = given
	elif not candidates.is_empty():
		setup_random(candidates, _rng)
	_reset()
	_build(layout, false)
	active = true
	if main.arsenal != null and not main.arsenal.noise.is_connected(_heard):
		main.arsenal.noise.connect(_heard)
	Net.broadcast(_start_event())
	_send()
	started.emit()


## Ends the run (out with the goods, or given up): from a guest, asks the host.
func stop() -> void:
	if not Net.is_host_or_offline():
		Net.request_op({op = "stealth", run = id, act = "stop"})
		return
	if not active:
		return
	var score := summary()
	_clear()
	if main.arsenal != null and main.arsenal.noise.is_connected(_heard):
		main.arsenal.noise.disconnect(_heard)
	Net.broadcast({ev = "stealth_stop", run = id, summary = score})
	stopped.emit()


## Host: rings the alarm for `reason` (a key of ALARM_TEXTS, or any text), once per run.
func raise_alarm(reason: String) -> void:
	if not active or alarmed or not Net.is_host_or_offline():
		return
	alarmed = true
	alarm_reason = reason
	_radios.clear()
	_ringing = {}
	for g in guards:
		g.raise_alarm()
	main._emit({ev = "done", text = ALARM_TEXTS.get(reason, reason), cue = "sting_caught"})
	_send()
	_ring_bell()
	alarm.emit(reason)


## Host: the camera `index` goes blind (a hack does this; a cut wire comes through act).
func disable_camera(index: int) -> void:
	if index >= 0 and index < cameras.size():
		cameras[index].disable()
		_send()


## How the run went: {undetected_s, elapsed_s, clean (0..1, 0 once the alarm rang), alarm, reason,
## takedowns, answers_left}.
func summary() -> Dictionary:
	return {undetected_s = undetected_seconds, elapsed_s = elapsed, clean = clean_score(), alarm = alarmed,
		reason = alarm_reason, takedowns = takedowns, answers_left = radio_answers}


## The share of the run nobody was suspicious, 0 once the alarm rang.
func clean_score() -> float:
	if alarmed:
		return 0.0
	return 1.0 if elapsed <= 0.0 else clampf(undetected_seconds / elapsed, 0.0, 1.0)


func busy() -> bool:
	return active


func spot(at: Vector3) -> String:
	if not active:
		return ""
	if not _ringing.is_empty() and _ringing.guard < guards.size() \
			and Main._flat(at, guards[_ringing.guard].global_position) <= RADIO_REACH:
		return "radio"
	if alarmed:
		return ""
	for i in cameras.size():
		if cameras[i].enabled and Main._flat(at, cameras[i].global_position) <= CUT_REACH:
			return "cam:%d" % i
	return ""


func act(spot_id := "") -> void:
	if spot_id == "radio":
		Net.request_op({op = "stealth", run = id, act = "answer"})
	elif spot_id.begins_with("cam:"):
		Net.request_op({op = "stealth", run = id, act = "cut", cam = spot_id.trim_prefix("cam:").to_int()})


func prompt(spot_id := "") -> String:
	if spot_id == "radio":
		return "F  Answer his radio: \"All quiet.\"   %d s   (%d they'll believe)" % [ceili(_ringing.get("window", 0.0)), radio_answers]
	if spot_id.begins_with("cam:"):
		return "F  Cut the camera's wire"
	return ""


func phone_lines(_view: Dictionary) -> Array[String]:
	if not active:
		return []
	var up := guards.filter(func(g: StealthGuard) -> bool: return not g.is_down()).size()
	var live := cameras.filter(func(c: StealthCamera) -> bool: return c.enabled).size()
	if alarmed:
		return ["Inside (%s): the alarm's ringing. Get out." % id]
	return ["Inside (%s): %d of %d guards up, %d camera%s live, %d radio lies left. Melee takes a guard down quietly." % [
		id, up, guards.size(), live, "" if live == 1 else "s", radio_answers]]


func host_op(op: Dictionary, peer: int) -> bool:
	if op.get("op") == "shot":
		if active and op.get("from") is Vector3:
			_heard(op.from, HEAR_SHOT)
		return false
	if op.get("op") != "stealth" or op.get("run") != id:
		return false
	match op.get("act"):
		"start":
			start()
		"stop":
			stop()
		"sync":
			if active:
				Net.tell(peer, _start_event())
		"answer":
			_answer(peer)
		"cut":
			if op.get("cam") is int or op.get("cam") is float:
				_cut(int(op.cam), peer)
		"hit":
			if (op.get("guard") is int or op.get("guard") is float) and (op.get("damage") is float or op.get("damage") is int):
				_hit(int(op.guard), clampf(float(op.damage), 0.0, StealthGuard.HEALTH), op.get("melee") == true, peer)
	return true


func on_net_event(e: Dictionary) -> bool:
	if e.get("run") != id:
		return false
	match e.get("ev"):
		"stealth_start":
			if Net.is_host_or_offline():
				return true
			_clear()
			_reset()
			layout = e.get("layout", {})
			_build(layout, true)
			active = true
			_sync_asked = false
			started.emit()
			_apply_state(e.get("state", {}))
		"stealth":
			if Net.is_host_or_offline():
				return true
			if not active:
				# Joined mid-run, or missed the start: ask once for the layout.
				if not _sync_asked:
					_sync_asked = true
					Net.request_op({op = "stealth", run = id, act = "sync"})
				return true
			_apply_state(e)
		"stealth_stop":
			if Net.is_host_or_offline():
				return true
			var score: Dictionary = e.get("summary", {})
			undetected_seconds = float(score.get("undetected_s", undetected_seconds))
			elapsed = float(score.get("elapsed_s", elapsed))
			_clear()
			stopped.emit()
		_:
			return false
	return true


func _physics_process(delta: float) -> void:
	if not active or main == null:
		return
	var ui := DetectMeter.on(main)
	if not Net.is_host_or_offline():
		if ui != null:
			ui.report(id, meter, alarmed, _ringing.get("window", -1.0))
		return
	elapsed += delta
	var space := main.get_world_3d().direct_space_state
	var people := _targets()
	var seen_by_guards := people.duplicate()
	if BODIES_SEEN and not alarmed:
		for g in guards:
			if g.is_down():
				seen_by_guards.append({pos = g.global_position, concealed = true, body = true})
	var sight := sight_mult * SkillEffects.crew_sight_mult(main)
	for g in guards:
		g.sight_mult = sight
		g.tick(delta, seen_by_guards, space)
	for c in cameras:
		c.sight_mult = sight
		c.tick(delta, people, space)
		if c.enabled and c.meter > StealthGuard.SUSPICIOUS_AT and not alarmed:
			var near := _nearest_guard(c.last_seen, CALL_GUARD)
			if near != null:
				near.alert(c.last_seen)
	meter = 0.0
	for g in guards:
		if not g.is_down():
			meter = maxf(meter, g.meter)
	for c in cameras:
		if c.enabled:
			meter = maxf(meter, c.meter)
	if not alarmed and meter < StealthGuard.SUSPICIOUS_AT:
		undetected_seconds += delta
	_tick_radios(delta)
	if ui != null:
		ui.report(id, meter, alarmed, _ringing.get("window", -1.0))
	_send_s -= delta
	if _send_s <= 0.0:
		_send()


## Host: everyone the guards and cameras could see, [{pos, concealed}]: this player and each partner on foot.
func _targets() -> Array:
	var out: Array = []
	if main.player != null and not main.player.health.is_dead() and not main.player.is_driving():
		out.append({pos = main.player.global_position, concealed = _concealed(main.player)})
	for peer: int in main.puppets:
		var body: BodyMesh = main.puppets[peer].body
		if body != null and body.visible:
			out.append({pos = body.global_position, concealed = _concealed(body)})
	return out


func _concealed(target: Node3D) -> bool:
	if concealed.is_valid():
		return bool(concealed.call(target))
	return ShipmentJob.is_night(int(main.view.get("minute", 12 * 60)))


func _nearest_guard(at: Vector3, within: float) -> StealthGuard:
	var best: StealthGuard = null
	var best_d := within
	for g in guards:
		if g.is_down():
			continue
		var d := Main._flat(g.global_position, at)
		if d <= best_d:
			best = g
			best_d = d
	return best


func _tick_radios(delta: float) -> void:
	if alarmed:
		return
	for r in _radios:
		if r.window < 0.0:
			r.in_s -= delta
			if r.in_s <= 0.0 and _ringing.is_empty():
				r.window = RADIO_WINDOW_S
				_ringing = {guard = r.guard, window = r.window}
				main._emit({ev = "done", cue = "click", text = "His radio crackles: \"%s\" Answer it, F by him, in %d s." % [
					RADIO_CALLS[r.guard % RADIO_CALLS.size()] % (r.guard + 1), roundi(RADIO_WINDOW_S)]})
		else:
			r.window -= delta
			_ringing.window = maxf(0.0, r.window)
			if r.window <= 0.0:
				raise_alarm("radio")
				return


## Host: player `peer` answers the ringing radio.
func _answer(peer: int) -> void:
	if _ringing.is_empty():
		Net.tell(peer, {ev = "done", text = "Nobody's calling."})
		return
	var at := _peer_pos(peer)
	if Main._flat(at, guards[_ringing.guard].global_position) > RADIO_REACH:
		Net.tell(peer, {ev = "done", text = "Too far from his radio."})
		return
	if radio_answers <= 0:
		Net.tell(peer, {ev = "done", text = "\"That's not him.\" They've heard that voice too often."})
		return
	radio_answers -= 1
	var guard: int = _ringing.guard
	_ringing = {}
	for i in range(_radios.size() - 1, -1, -1):
		if _radios[i].guard == guard:
			_radios.remove_at(i)
	main._emit({ev = "done", text = "\"All quiet.\" They bought it. (%d more they'll believe)" % radio_answers})
	_send()


## Host: player `peer` cuts camera `index`'s wire.
func _cut(index: int, peer: int) -> void:
	if alarmed or index < 0 or index >= cameras.size() or not cameras[index].enabled:
		return
	if Main._flat(_peer_pos(peer), cameras[index].global_position) > CUT_REACH + 1.0:
		Net.tell(peer, {ev = "done", text = "Too far from the camera."})
		return
	disable_camera(index)
	main._emit({ev = "done", text = "Wire cut: that camera's blind."})


## Host: guard `index` hit for `damage` by player `peer`, `melee` by their word, checked by distance.
func _hit(index: int, damage: float, melee: bool, peer: int) -> void:
	if not active or index < 0 or index >= guards.size():
		return
	var g := guards[index]
	if g.is_down():
		return
	var close := Main._flat(_peer_pos(peer), g.global_position) <= MELEE_REACH
	if melee and close and g.state != StealthGuard.State.ALARM:
		g.take_down()
		takedowns += 1
		if not alarmed:
			_radios.append({guard = index, in_s = RADIO_DELAY_S, window = -1.0})
			main._emit({ev = "done", text = "He's out cold. His radio will ask after him in %d s: be by him to answer." % roundi(RADIO_DELAY_S)})
		_send()
		return
	g.health -= damage
	if g.health <= 0.0:
		g.take_down()
		takedowns += 1
	if not melee:
		raise_alarm("shot")
	elif not alarmed:
		# A fight with a guard who saw it coming: he calls it in.
		raise_alarm("seen")
	_send()


## Host: a hit on one of our guards, from whoever's hand it came (the host's own swing or shot).
func _on_struck(amount: float, from: Node3D, guard: StealthGuard) -> void:
	var index := guards.find(guard)
	if index < 0:
		return
	if Net.is_host_or_offline():
		if from == main.player:
			_hit(index, amount, _melee_in_hand(), 1)
		elif from != null and not alarmed:
			# Someone else's doing (a pedestrian, a thrown thing): the guard still calls it in.
			raise_alarm("seen")
		return
	if from == main.player:
		Net.request_op({op = "stealth", run = id, act = "hit", guard = index, damage = amount, melee = _melee_in_hand()})


func _melee_in_hand() -> bool:
	return main.arsenal != null and WeaponSpecs.get_spec(main.arsenal.current).get("kind") == &"melee"


## Host: a gunshot at `at` heard `radius` m round.
func _heard(at: Vector3, radius: float) -> void:
	if not active or alarmed:
		return
	for g in guards:
		if not g.is_down() and g.global_position.distance_to(at) <= maxf(radius, HEAR_SHOT):
			raise_alarm("shot")
			return


func _on_guard_alarm(_at: Vector3, guard: StealthGuard) -> void:
	var saw_body := false
	for g in guards:
		if g != guard and g.is_down() and Main._flat(g.global_position, guard.last_seen) < 0.5:
			saw_body = true
	raise_alarm("body" if saw_body else "seen")


func _on_camera_alarm(_at: Vector3) -> void:
	raise_alarm("camera")


func _peer_pos(peer: int) -> Vector3:
	if peer == 1 or not Net.online():
		return main.player.global_position
	var puppet: Dictionary = main.puppets.get(peer, {})
	if puppet.is_empty() or puppet.body == null:
		return Vector3.INF
	return (puppet.body as Node3D).global_position


func _reset() -> void:
	alarmed = false
	alarm_reason = ""
	undetected_seconds = 0.0
	elapsed = 0.0
	takedowns = 0
	meter = 0.0
	radio_answers = 2
	_radios.clear()
	_ringing = {}
	_send_s = 0.0


func _build(from: Dictionary, as_puppets: bool) -> void:
	for spec: Variant in from.get("guards", []):
		if not (spec is Dictionary and spec.get("route") is Array):
			continue
		var g := StealthGuard.new()
		g.setup(int(spec.get("seed", 0)), spec.route, as_puppets)
		g.sight_mult = sight_mult
		add_child(g)
		g.struck.connect(_on_struck.bind(g))
		if not as_puppets:
			g.alarm.connect(_on_guard_alarm.bind(g))
		guards.append(g)
	for spec: Variant in from.get("cameras", []):
		if not (spec is Dictionary and spec.get("at") is Vector3):
			continue
		var c := StealthCamera.new()
		c.setup(spec.at, float(spec.get("yaw", 0.0)), float(spec.get("phase", 0.0)), as_puppets)
		c.sight_mult = sight_mult
		add_child(c)
		if not as_puppets:
			c.alarm.connect(_on_camera_alarm)
		cameras.append(c)


func _clear() -> void:
	active = false
	for g in guards:
		g.queue_free()
	for c in cameras:
		c.queue_free()
	guards.clear()
	cameras.clear()
	_radios.clear()
	_ringing = {}
	var ui := DetectMeter.on(main)
	if ui != null:
		ui.clear(id)


func _start_event() -> Dictionary:
	return {ev = "stealth_start", run = id, layout = layout, state = _state_event()}


## The host's word on the run now, as every guest applies it.
func _state_event() -> Dictionary:
	var gs: Array = []
	for g in guards:
		gs.append([g.global_position, g.yaw, int(g.state), g.meter])
	var cs: Array = []
	for c in cameras:
		cs.append([c.yaw, c.enabled, c.meter])
	return {ev = "stealth", run = id, meter = meter, alarm = alarmed, reason = alarm_reason, guards = gs, cams = cs,
		ringing = _ringing.duplicate(), answers = radio_answers, undetected_s = undetected_seconds, elapsed_s = elapsed}


func _send() -> void:
	_send_s = 1.0 / SEND_HZ
	Net.broadcast(_state_event())


## Guest: applies the host's state event `e`.
func _apply_state(e: Dictionary) -> void:
	if e.is_empty():
		return
	meter = float(e.get("meter", 0.0))
	radio_answers = int(e.get("answers", radio_answers))
	undetected_seconds = float(e.get("undetected_s", undetected_seconds))
	elapsed = float(e.get("elapsed_s", elapsed))
	var ringing: Variant = e.get("ringing", {})
	_ringing = ringing if ringing is Dictionary else {}
	var gs: Array = e.get("guards", [])
	for i in mini(gs.size(), guards.size()):
		var g: Array = gs[i]
		if g.size() == 4 and g[0] is Vector3:
			guards[i].follow(g[0], float(g[1]), int(g[2]), float(g[3]))
	var cs: Array = e.get("cams", [])
	for i in mini(cs.size(), cameras.size()):
		var c: Array = cs[i]
		if c.size() == 3:
			cameras[i].follow(float(c[0]), bool(c[1]), float(c[2]))
	if e.get("alarm", false) and not alarmed:
		alarmed = true
		alarm_reason = String(e.get("reason", ""))
		_ring_bell()
		alarm.emit(alarm_reason)


func _ring_bell() -> void:
	var at := main.player.global_position if main.player != null else Vector3.ZERO
	for g in guards:
		if not g.is_down():
			at = g.global_position
			break
	Sfx.at(CrimeSounds.ALARM, at)


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = list[i]
		list[i] = list[j]
		list[j] = swap
