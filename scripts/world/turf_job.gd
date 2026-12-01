class_name TurfJob
extends WorldJob
## Turf wars in the world (plans/18-full-game-pass.md, turf-war; the rules are Turf's).
## Defend: when the view has a corner under attack, a red beacon stands on that district's corner
## (Places.corners). The first player within ARRIVE starts the fight: DEFEND_WAVES of the rival's men
## come from two directions SPAWN_OUT metres out, a wave every WAVE_S or sooner once the last is down.
## Holding on for FIGHT_S or putting every wave down wins; every player more than FIGHT_REACH away for
## LEAVE_S loses it.
## Attack: at a rival's front, F with no gun out opens a war for the district Turf.attack_target names
## (turf_start). The front's guards (FrontGuards) come first, then ATTACK_WAVES the same way.
## The host runs the fight and its men (HostEnemies, group GROUP) and reports turf_engage on arrival and
## turf_done at the end; every player sees the beacon from the view and the fight's state from the
## host's turf_fight events.

const GROUP := "turf"
## A player this near the war's spot starts the fight.
const ARRIVE := 30.0
## Everyone further than this from the spot for LEAVE_S, and it is lost.
const FIGHT_REACH := 60.0
const LEAVE_S := 3.0
## Seconds to hold on; a new wave comes at least this often.
const FIGHT_S := 180.0
const WAVE_S := 60.0
const DEFEND_WAVES: Array[int] = [2, 3, 4]
const ATTACK_WAVES: Array[int] = [3, 4, 5]
## How far out the rival's men come from, in metres.
const SPAWN_OUT := 25.0
## The guns they bring, by wave (the last wave's list for later waves).
const WAVE_GUNS: Array[Array] = [[&"pistol"], [&"pistol", &"pistol", &"shotgun"], [&"pistol", &"vosa", &"shotgun"]]
## A war is only opened at a front from this near (host check of a turf_start).
const FRONT_REACH := 15.0
## How often (s) the host tells the guests how the fight goes.
const SYNC_S := 0.5
const SEED_BASE := 7300

var _beacon: Beacon
## Host: the fight under way, {} for none: {kind, district, rival, at: Vector3, waves: Array[int],
## wave: waves spawned, t: s held, wave_t: s since the last wave, guards: bool (an attack's front
## guards still up), out_s: s with everyone away, dir: radians the next wave comes from}.
var _fight := {}
## Every player: the fight as shown, {} for none: {kind, district, rival, at, wave, waves, left, standing,
## guards}. The host's own copy of what it sends.
var _shown := {}
var _sync_s := 0.0
## Host: seconds after a fight ends before another may start, while the view catches up.
var _rest_s := 0.0
## Fights run so far, so each one's men get ids of their own.
var _runs := 0
var _rng := RandomNumberGenerator.new()


func setup(game: Main) -> void:
	super(game)
	name = "TurfJob"
	_rng.randomize()
	_beacon = Beacon.new()
	add_child(_beacon)
	Objective.add_source(_objectives)
	MapData.add_source(_icons)


# --- WorldJob ------------------------------------------------------------------------------

func spot(at: Vector3) -> String:
	if not _shown.is_empty() and Main._flat(at, _shown.at) <= FIGHT_REACH:
		return "war"
	for rival: String in main.places.fronts:
		if _target_of(rival) != "" and near(at, main.places.fronts[rival]):
			return "front:" + rival
	return ""


func act(spot_id := "") -> void:
	if spot_id == "war":
		main._say(_status())
		return
	var rival := spot_id.trim_prefix("front:")
	if main.arsenal.aiming and WeaponSpecs.get_spec(main.arsenal.current).kind == &"hitscan":
		main.boss_desk.act(spot_id)
		return
	var district := _target_of(rival)
	if district != "":
		Net.request_op({op = "turf_start", district = district})


func prompt(spot_id := "") -> String:
	if spot_id == "war":
		return _status()
	var rival := spot_id.trim_prefix("front:")
	var district := _target_of(rival)
	var crew := int(main.view.get("territory", {}).get(district, {}).get("crew", 0))
	return "%s   F (no gun out)  Start a war for %s (your crew %d/100)" % [main.boss_desk.prompt(spot_id),
		Districts.name_of(district), crew]


func busy() -> bool:
	return not _shown.is_empty() and main.player != null and Main._flat(main.player.global_position, _shown.at) <= FIGHT_REACH


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var turf: Dictionary = view.get("ext", {}).get(Turf.KEY, {})
	var defend: Dictionary = turf.get("defend", {})
	if not defend.is_empty():
		lines.append("Turf: %s are moving on your corner in %s. Hold it by %s (red beacon)%s." % [_rival_name(defend.rival),
			Districts.name_of(defend.district), Main._clock(defend.due), ", the fight's on" if defend.fighting else ""])
	var attack: Dictionary = turf.get("attack", {})
	if not attack.is_empty():
		lines.append("Turf: war with %s for %s at %s, till %s." % [_rival_name(attack.rival), Districts.name_of(attack.district),
			Empire.RIVALS[attack.rival].front, Main._clock(attack.due)])
	elif view.get("layer_won", false):
		for rival: String in turf.get("targets", {}):
			var district: String = turf.targets[rival]
			if district != "":
				lines.append("Turf: your crew could take %s from %s: F at %s with no gun out." % [Districts.name_of(district),
					_rival_name(rival), Empire.RIVALS[rival].front])
	return lines


func on_net_event(e: Dictionary) -> bool:
	if e.get("ev") != "turf_fight":
		return false
	if not Net.is_host_or_offline():
		var state: Variant = e.get("state", {})
		_shown = state if state is Dictionary and (state.is_empty() or state.get("at") is Vector3) else {}
	return true


func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"turf_engage", "turf_done":
			# Only the host's own fight reports these.
			return peer != 1
		"turf_start":
			var district: Variant = op.get("district")
			if not (district is String and district in Empire.DISTRICTS):
				return false
			var front: Vector3 = main.places.fronts.get(Empire.DISTRICTS[district].rival, Vector3.ZERO)
			var body: Variant = main.player if peer == 1 else main.puppets.get(peer, {}).get("body")
			if front == Vector3.ZERO or not (body is Node3D and is_instance_valid(body)) \
					or Main._flat((body as Node3D).global_position, front) > FRONT_REACH:
				Net.tell(peer, {ev = "refused", reason = "A war is started at their front, face to face.", op = op})
				return true
	return false


# --- every frame -----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	var targets := _war_targets()
	var shown: Dictionary = _shown if not _shown.is_empty() else targets[0] if not targets.is_empty() else {}
	if shown.is_empty():
		_beacon.clear()
	else:
		_beacon.show_at(shown.at, "hit", main.player.global_position)
	if not Net.is_host_or_offline():
		return
	_rest_s = maxf(0.0, _rest_s - delta)
	if _fight.is_empty():
		if _rest_s > 0.0:
			return
		for target in targets:
			if _nearest(target.at) <= ARRIVE:
				_begin(target)
				return
		return
	if not targets.any(func(t: Dictionary) -> bool: return t.kind == _fight.kind and t.district == _fight.district):
		# The war ended without us (it ran out, or a load): the men go home.
		_stop()
		return
	_tick(delta)


## The wars the view has waiting for a fight, the corner first (it is on a clock): each {kind,
## district, rival, at, due}.
func _war_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var turf: Dictionary = main.view.get("ext", {}).get(Turf.KEY, {})
	for kind: String in ["defend", "attack"]:
		var w: Dictionary = turf.get(kind, {})
		if w.is_empty():
			continue
		var at: Vector3 = main.places.fronts.get(w.rival, Vector3.ZERO) if kind == "attack" \
			else main.places.corners.get(w.district, Vector3.ZERO)
		if at != Vector3.ZERO:
			out.append({kind = kind, district = w.district, rival = w.rival, at = at, due = int(w.due)})
	return out


# --- host: the fight ---------------------------------------------------------------------------

func _begin(target: Dictionary) -> void:
	_runs += 1
	var waves: Array[int] = ATTACK_WAVES.duplicate() if target.kind == "attack" else DEFEND_WAVES.duplicate()
	var guards: bool = target.kind == "attack" and main.front_guards != null and not main.front_guards.clear(target.rival)
	_fight = {kind = target.kind, district = target.district, rival = target.rival, at = target.at, waves = waves, wave = 0,
		t = 0.0, wave_t = 0.0, guards = guards, out_s = 0.0, dir = _rng.randf() * TAU}
	if guards:
		main.front_guards.provoke(target.rival)
	Net.request_op({op = "turf_engage", district = target.district, kind = target.kind})
	var who := _rival_name(target.rival)
	if target.kind == "attack":
		main._emit({ev = "done", cue = CrimeSounds.THREAT, text = "War for %s: %s. Hold on for %d s, or put every wave down." % [
			Districts.name_of(target.district), "their door men first" if guards else "here they come", roundi(FIGHT_S)]})
	else:
		main._emit({ev = "done", cue = CrimeSounds.THREAT, text = "%s are here for the corner in %s. Hold it for %d s, or put them all down. Don't walk away." % [
			who, Districts.name_of(target.district), roundi(FIGHT_S)]})
	_sync(true)


func _tick(delta: float) -> void:
	if _nearest(_fight.at) > FIGHT_REACH:
		_fight.out_s += delta
		if _fight.out_s >= LEAVE_S:
			_finish(false)
			return
	else:
		_fight.out_s = 0.0
	if _fight.guards:
		if main.front_guards == null or main.front_guards.clear(_fight.rival):
			_fight.guards = false
			main._emit({ev = "done", text = "The door's clear. Now their crew comes: hold on %d s." % roundi(FIGHT_S)})
		_sync()
		return
	_fight.t += delta
	_fight.wave_t += delta
	var standing := _standing()
	var waves: Array = _fight.waves
	if _fight.wave < waves.size() and (_fight.wave == 0 or _fight.wave_t >= WAVE_S or (main.enemies != null and standing == 0)):
		_spawn_wave()
		standing = _standing()
	var cleared: bool = main.enemies != null and _fight.wave >= waves.size() and standing == 0
	if _fight.t >= FIGHT_S or cleared:
		_finish(true)
		return
	_sync()


## The next wave: half from one direction, half from another, SPAWN_OUT out, on the pavement.
func _spawn_wave() -> void:
	var i: int = _fight.wave
	_fight.wave = i + 1
	_fight.wave_t = 0.0
	if main.enemies == null:
		return
	var count: int = _fight.waves[i]
	var guns: Array = WAVE_GUNS[mini(i, WAVE_GUNS.size() - 1)]
	var first: float = _fight.dir
	var second_dir := first + PI * _rng.randf_range(0.5, 1.1)
	_fight.dir = second_dir + PI * _rng.randf_range(0.4, 0.9)
	for n in count:
		var side := first if n % 2 == 0 else second_dir
		var at := _ground(_fight.at + Vector3(cos(side), 0.0, sin(side)) * SPAWN_OUT + Vector3(_rng.randf_range(-2.0, 2.0), 0.0, _rng.randf_range(-2.0, 2.0)))
		var man := main.enemies.spawn({id = "turf:%d:%d:%d" % [_runs, i, n], seed = SEED_BASE + _runs * 37 + i * 11 + n,
			at = at, weapon = guns[n % guns.size()], tough = true, health = 100.0 + 15.0 * i, group = GROUP})
		if man != null:
			main.enemies.engage(man)
	main._emit({ev = "done", text = "%s: %d more coming (wave %d/%d)." % [_rival_name(_fight.rival), count, i + 1, _fight.waves.size()]})


func _finish(won: bool) -> void:
	var done := {op = "turf_done", district = _fight.district, kind = _fight.kind, won = won}
	_stop()
	_rest_s = 5.0
	Net.request_op(done)


func _stop() -> void:
	if main.enemies != null:
		main.enemies.clear(GROUP)
	_fight = {}
	_sync(true)


## Tells every player how the fight goes (each SYNC_S, or now with `now`).
func _sync(now := false) -> void:
	_sync_s -= get_physics_process_delta_time()
	if not now and _sync_s > 0.0:
		return
	_sync_s = SYNC_S
	_shown = {} if _fight.is_empty() else {kind = _fight.kind, district = _fight.district, rival = _fight.rival, at = _fight.at,
		wave = _fight.wave, waves = (_fight.waves as Array).size(), left = maxf(0.0, FIGHT_S - _fight.t), standing = _standing(),
		guards = _fight.guards}
	Net.broadcast({ev = "turf_fight", state = _shown})


## The rival's men still on their feet.
func _standing() -> int:
	if main.enemies == null:
		return 0
	return main.enemies.group(GROUP).filter(func(n: Variant) -> bool: return not HostEnemies.is_out(n)).size()


## How far the nearest player is from `at` (the host's player alone without HostEnemies).
func _nearest(at: Vector3) -> float:
	if main.enemies != null:
		return main.enemies.nearest_distance(at)
	if main.player.health.is_dead():
		return INF
	return Main._flat(main.player.global_position, at)


## `at` moved to the nearest pavement node, standing on it.
func _ground(at: Vector3) -> Vector3:
	var walk: WalkGraph = main.enemies._walk if main.enemies != null else null
	if walk == null or walk.points.is_empty():
		return at + Vector3.UP * 0.05
	var p := walk.points[walk.nearest(Vector2(at.x, at.z))]
	return Vector3(p.x, walk.height_at(p) + GroundBuilder.KERB_HEIGHT + 0.05, p.y)


# --- words, the objective and the map -------------------------------------------------------------

## The HUD's line for the fight shown.
func _status() -> String:
	if _shown.is_empty():
		return ""
	var head := "TURF WAR, %s" % Districts.name_of(_shown.district)
	if _shown.get("guards", false):
		return "%s: put down the men at %s's door first" % [head, _rival_name(_shown.rival)]
	return "%s: wave %d/%d, %d standing, hold on %d s   (walk %d m away and it's lost)" % [head, int(_shown.wave), int(_shown.waves),
		int(_shown.standing), ceili(float(_shown.left)), roundi(FIGHT_REACH)]


## The district a war with `rival` would be for now, from the view, or "" (none, or a war already on).
func _target_of(rival: String) -> String:
	var turf: Dictionary = main.view.get("ext", {}).get(Turf.KEY, {})
	if not turf.get("attack", {}).is_empty():
		return ""
	return String(turf.get("targets", {}).get(rival, ""))


## Objective source: the wars waiting for the players.
func _objectives(_main: Main, _view: Dictionary) -> Array:
	var out := []
	for target in _war_targets():
		var label := "Hold your corner in %s" % Districts.name_of(target.district) if target.kind == "defend" \
			else "War with %s for %s" % [_rival_name(target.rival), Districts.name_of(target.district)]
		out.append({pos = target.at, label = label, kind = "hit", due = target.due})
	return out


## Map source: the wars waiting for the players.
func _icons(_view: Dictionary) -> Array:
	var out := []
	for target in _war_targets():
		out.append({pos = target.at, glyph = "!", colour = Color(1.0, 0.25, 0.2), category = "city",
			label = "Turf war: %s" % Districts.name_of(target.district)})
	return out


static func _rival_name(rival: String) -> String:
	return String(Empire.RIVALS.get(rival, {name = "they"}).name).capitalize()
