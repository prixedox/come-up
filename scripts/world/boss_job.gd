class_name BossJob
extends WorldJob
## A rival boss's last stand (plans/18-full-game-pass.md, rival-bosses): once every lieutenant of an
## outfit is dead (Rivals), F at their front starts it. WAVES waves of PER_WAVE of his men come out one
## after another, then the boss himself (BOSS_HEALTH); put down, the host asks for boss_down and the
## outfit is broken. Everyone walking away (ABANDON) calls it off. The host runs the men through
## HostEnemies (group "boss:<rival>") and tells every player how far the fight has got (boss_fight), so
## co-op players fight it together. A broken outfit's front stands boarded up: nothing to shake down and
## nobody to make peace with.
## Also the phone's Rivals app (each outfit, its people and a button that puts the payphone's next
## contract on a lieutenant) and the outfits' lines on the City app (city_lines).

const WAVES := 3
const PER_WAVE := 3
const WEAPONS: Array[StringName] = [&"pistol", &"vosa", &"shotgun"]
const BOSS_HEALTH := 300.0
const BOSS_WEAPON := &"vosa"
## Seconds between one wave down and the next coming out.
const WAVE_GAP_S := 3.0
## Everyone this far from the front calls the fight off; corpses go once everyone is FAR.
const ABANDON := 90.0
const FAR := 130.0
## A player starting the fight must be this near the front.
const HOST_REACH := 12.0

## Host: the fight under way: {rival, stage (1..WAVES a wave, WAVES + 1 the boss), gap (s till the next
## stage, < 0 while one is out), lot}, or {}.
var _fight := {}
## Host: the boss of the fight under way.
var _boss: Pedestrian
## Host: rivals whose boss this host saw die and hasn't reported yet (only these boss_downs pass).
var _killed := {}
## Host: rivals whose fight left men (or corpses) to clear once everyone is far.
var _leftover := {}
var _lots := 0
## Every player: the fight as the host tells it: {rival, stage, on}.
var _shown := {}


func setup(game: Main) -> void:
	super(game)
	name = "BossJob"
	# After Main's _ready has set the phone up, so the built-in apps keep the first tabs.
	(func() -> void: Phone.add_app("rivals", "Rivals", _rivals_app)).call_deferred()
	Objective.add_source(_objectives)


static func group_of(rival: String) -> String:
	return "boss:%s" % rival


func _outfit(rival: String) -> Dictionary:
	return main.view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {}).get(rival, {})


func _front(rival: String) -> Vector3:
	return main.places.fronts.get(rival, Vector3.ZERO) if main.places != null else Vector3.ZERO


func _fighting(rival: String) -> bool:
	return _shown.get("on", false) and _shown.get("rival", "") == rival


# --- WorldJob ------------------------------------------------------------------------------

func spot(at: Vector3) -> String:
	if not main.view.get("layer_won", false):
		return ""
	for rival: String in Empire.RIVALS:
		if not near(at, _front(rival)):
			continue
		var o := _outfit(rival)
		if o.get("broken", false) or o.get("boss_open", false) or _fighting(rival):
			return rival
	return ""


func act(spot_id := "") -> void:
	var rival := spot_id
	var o := _outfit(rival)
	if o.get("broken", false):
		main._say("Boarded up. There's nobody left here to shake down.")
		return
	if _fighting(rival):
		main._say(_stage_text())
		return
	Net.request_op({op = "boss_start", rival = rival})


## G at a broken outfit's front: nobody to make peace with. Otherwise Main's own G (BossDesk).
func second(spot_id := "") -> bool:
	if _outfit(spot_id).get("broken", false):
		main._say("Nobody's left here to make peace with.")
		return true
	return false


func prompt(spot_id := "") -> String:
	var rival := spot_id
	var o := _outfit(rival)
	var front: String = Empire.RIVALS[rival].front
	if o.get("broken", false):
		return "%s: boarded up. %s are finished (someone moves in by day %d)" % [_cap(front), _cap(String(o.display_name)),
			int(o.get("rises_day", 0)) + 1]
	if _fighting(rival):
		return _stage_text()
	return "F  Go in for %s (%d waves of his men, then him)   G  Peace" % [o.get("boss_name", "the boss"), WAVES]


func busy() -> bool:
	return _shown.get("on", false) and Main._flat(main.player.global_position, _front(String(_shown.rival))) <= ABANDON


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var r: Dictionary = view.get("ext", {}).get(Rivals.KEY, {})
	var c: Dictionary = r.get("contract", {})
	if not c.is_empty():
		lines.append("The contract is on %s, a lieutenant of %s." % [c.name, r.outfits[c.rival].display_name])
	elif r.get("next_target", "") in Empire.RIVALS:
		lines.append("The payphone's next contract goes on a lieutenant of %s." % r.outfits[r.next_target].display_name)
	for rival: String in r.get("outfits", {}):
		var o: Dictionary = r.outfits[rival]
		if o.get("boss_open", false):
			lines.append("%s is exposed at %s: go in for him (F there)." % [o.boss_name, Empire.RIVALS[rival].front])
	return lines


func on_net_event(e: Dictionary) -> bool:
	if e.get("ev") != "boss_fight":
		return false
	if e.get("rival") in Empire.RIVALS and (e.get("stage") is int or e.get("stage") is float):
		_shown = {rival = e.rival, stage = int(e.stage), on = bool(e.get("on", false))}
	return true


func host_op(op: Dictionary, peer: int) -> bool:
	var what: Variant = op.get("op")
	if not what in ["boss_start", "boss_down"]:
		return false
	var rival: Variant = op.get("rival")
	if not rival in Empire.RIVALS:
		Net.tell(peer, {ev = "refused", reason = "No such crew.", op = op})
		return true
	if what == "boss_down":
		if _killed.has(rival):
			_killed.erase(rival)
			return false
		Net.tell(peer, {ev = "refused", reason = "He's still breathing.", op = op})
		return true
	_start(rival, peer)
	return true


# --- host: the fight -----------------------------------------------------------------------

func _start(rival: String, peer: int) -> void:
	var o := _outfit(rival)
	if o.get("broken", false) or not o.get("boss_open", false):
		Net.tell(peer, {ev = "refused", reason = "He won't show himself while he has lieutenants: the payphone (Tab: Rivals).", op = {op = "boss_start"}})
		return
	if not _fight.is_empty():
		Net.tell(peer, {ev = "refused", reason = "There's a fight on already.", op = {op = "boss_start"}})
		return
	var body := _peer_body(peer)
	if body == null or Main._flat(body.global_position, _front(rival)) > HOST_REACH:
		Net.tell(peer, {ev = "refused", reason = "You have to be at the front.", op = {op = "boss_start"}})
		return
	if main.enemies == null:
		# A world without a walk graph (the greybox) has no men to send: straight to him.
		_killed[rival] = true
		Net.request_op({op = "boss_down", rival = rival})
		return
	main.enemies.clear(group_of(rival))
	_leftover.erase(rival)
	_lots += 1
	_fight = {rival = rival, stage = 0, gap = 0.5, lot = _lots}
	main._emit({ev = "done", cue = CrimeSounds.THREAT, text = "You're at %s's door. His men are coming out." % o.get("boss_name", "the boss")})
	_tell()


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.enemies == null or not Net.is_host_or_offline():
		return
	for rival: String in _leftover.keys():
		if main.enemies.nearest_distance(_front(rival)) > FAR:
			main.enemies.clear(group_of(rival))
			_leftover.erase(rival)
	if _fight.is_empty():
		return
	var rival: String = _fight.rival
	var front := _front(rival)
	if main.enemies.nearest_distance(front) > ABANDON:
		main._emit({ev = "done", text = "You walked away from %s. He'll be waiting." % _outfit(rival).get("boss_name", "the boss")})
		_end(rival)
		return
	if _fight.stage > WAVES:
		if not is_instance_valid(_boss) or _boss.is_dead():
			_killed[rival] = true
			_end(rival)
			Net.request_op({op = "boss_down", rival = rival})
		return
	if _fight.gap < 0.0:
		if main.enemies.group(group_of(rival)).all(func(g: Variant) -> bool: return HostEnemies.is_out(g)):
			_fight.gap = WAVE_GAP_S
		return
	_fight.gap -= delta
	if _fight.gap > 0.0:
		return
	_fight.stage += 1
	_fight.gap = -1.0
	if _fight.stage > WAVES:
		_send_boss(rival, front)
	else:
		_send_wave(rival, front)
	_tell()


func _send_wave(rival: String, front: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d" % [rival, _fight.lot, _fight.stage])
	for i in PER_WAVE:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := front + Vector3(side * rng.randf_range(1.5, 4.5), 0.05, rng.randf_range(1.5, 4.0))
		var g := main.enemies.spawn({id = "boss:%s:%d:%d:%d" % [rival, _fight.lot, _fight.stage, i], seed = rng.randi_range(0, 1 << 20),
			at = at, weapon = WEAPONS[rng.randi() % WEAPONS.size()], tough = true, health = 100.0, group = group_of(rival)})
		if g != null:
			main.enemies.engage(g)
	main._emit({ev = "done", text = "Wave %d of %d: %d of his men out of the door." % [_fight.stage, WAVES, PER_WAVE]})


func _send_boss(rival: String, front: Vector3) -> void:
	var o := _outfit(rival)
	_boss = main.enemies.spawn({id = "boss:%s:%d:boss" % [rival, _fight.lot], seed = int(o.get("boss_seed", 0)),
		at = front + Vector3(0, 0.05, 2.0), weapon = BOSS_WEAPON, tough = true, health = BOSS_HEALTH, group = group_of(rival)})
	if _boss != null:
		main.enemies.engage(_boss)
	main._emit({ev = "done", cue = CrimeSounds.THREAT, text = "%s comes out himself. Put him down." % o.get("boss_name", "The boss")})


func _end(rival: String) -> void:
	_fight = {}
	_boss = null
	_leftover[rival] = true
	main._emit({ev = "boss_fight", rival = rival, stage = 0, on = false})


## Every player: how far the fight has got.
func _tell() -> void:
	main._emit({ev = "boss_fight", rival = _fight.rival, stage = _fight.stage, on = true})


func _stage_text() -> String:
	var stage := int(_shown.get("stage", 0))
	if stage <= 0:
		return "They know you're here. Get ready"
	if stage > WAVES:
		return "%s is out. Put him down" % _outfit(String(_shown.rival)).get("boss_name", "The boss")
	return "Wave %d of %d: put them down" % [stage, WAVES]


func _peer_body(peer: int) -> Node3D:
	if peer == 1:
		return main.player
	var puppet: Dictionary = main.puppets.get(peer, {})
	return puppet.get("body") as Node3D if is_instance_valid(puppet.get("body")) else null


# --- phone, City and the tracker -----------------------------------------------------------

## The outfits' lines on the City app: "The Varga family: strength 55, 2 lieutenants left".
static func city_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if not view.get("layer_won", false):
		return lines
	var outfits: Dictionary = view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {})
	for rival: String in outfits:
		var o: Dictionary = outfits[rival]
		if o.get("broken", false):
			lines.append("%s: finished. Someone new moves in by day %d" % [_cap(String(o.display_name)), int(o.rises_day) + 1])
		else:
			lines.append("%s: strength %d, %d lieutenant%s left" % [_cap(String(o.display_name)), int(o.strength), int(o.left),
				"" if int(o.left) == 1 else "s"])
	return lines


func _rivals_app(view: Dictionary) -> Array:
	var rows: Array = []
	var r: Dictionary = view.get("ext", {}).get(Rivals.KEY, {})
	if not view.get("layer_won", false) or r.is_empty():
		return [{text = "Nobody worth knowing knows you yet. Pay off the shark first.", colour = Phone.COLOUR_DIM}]
	var contract: Dictionary = r.get("contract", {})
	for rival: String in r.get("outfits", {}):
		var o: Dictionary = r.outfits[rival]
		rows.append({text = _cap(String(o.display_name)).to_upper(), colour = Phone.COLOUR_HEAD})
		if o.get("broken", false):
			rows.append({text = "Finished. Their ground is empty till someone moves in, by day %d." % (int(o.rises_day) + 1),
				colour = Phone.COLOUR_DIM})
			continue
		var home := Districts.name_of(String(o.get("home", Empire.RIVALS[rival].home)))
		rows.append("Run by %s from %s (%s). Strength %d/100." % [o.boss_name, Empire.RIVALS[rival].front, home, int(o.strength)])
		if o.get("style", "classic") != "classic":
			rows.append({text = "Word is %s." % o.style_text, colour = Phone.COLOUR_WARN})
		for lt: Dictionary in o.lieutenants:
			var marked: bool = contract.get("rival", "") == rival and contract.get("name", "") == lt.name
			var state := "dead" if not lt.alive else "the contract's on him" if marked else "alive"
			rows.append({text = "  Lieutenant %s: %s" % [lt.name, state], colour = Phone.COLOUR_DIM if not lt.alive else Phone.COLOUR_TEXT})
		if o.get("boss_open", false):
			rows.append({text = "%s has nobody left to hide behind. Go in at %s." % [o.boss_name, Empire.RIVALS[rival].front],
				colour = Phone.COLOUR_WARN, track = _front(rival)})
		elif contract.is_empty() and r.get("next_target", "") != rival:
			rows.append({text = "Put the payphone's next contract on one of their lieutenants.", button = "Mark one",
				op = {op = "rival_target", rival = rival}})
		elif r.get("next_target", "") == rival:
			rows.append({text = "The payphone's next contract is on one of theirs. Answer it (F at the payphone).",
				colour = Phone.COLOUR_DIM})
		var stash := main.places.extra_at(StashJob.place_id(rival)) if main.places != null else Vector3.ZERO
		if stash != Vector3.ZERO:
			var stocked: String = "stocked and guarded" if o.get("stash_open", false) else "restocked by day %d" % (int(o.stash_ready) + 1)
			rows.append({text = "Stash house in %s: %s." % [home, stocked], track = stash})
	return rows


func _objectives(_main: Main, view: Dictionary) -> Array:
	var out := []
	if not view.get("layer_won", false) or main == null or main.places == null:
		return out
	var outfits: Dictionary = view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {})
	for rival: String in outfits:
		if outfits[rival].get("boss_open", false) and _front(rival) != Vector3.ZERO:
			out.append({pos = _front(rival), label = "Go in for %s" % outfits[rival].boss_name, kind = "hit"})
	return out


static func _cap(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1) if text != "" else text
