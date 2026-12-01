class_name FightJob
extends WorldJob
## The fight ring as the players meet it (plans/18-full-game-pass.md, fight-ring): a steel door at the
## docks (ExtraPlaces DOOR) whose BASEMENT mark lights up at night, the basement under it (Interiors
## ROOM) with a rope ring, a standing crowd and a bookie's table. F at the door goes down; F in the ring
## puts the stake (G picks it) on the next fighter of FightRing's ladder; F at the bookie backs whoever
## is in the ring. The fight itself runs on the fighter's machine: the opponent is a tough Pedestrian
## with fists, his health and punches scaled by his rung, and the result goes to the host as
## fight_result. Fists only (a gun drawn ends it), and nobody dies: a fighter below LOSE_SHARE of their
## health is stopped and patched up to PATCH_SHARE. Co-op players in the basement see the opponent as a
## puppet the fighter's machine moves (fight_pose, relayed by the host).

const DOOR := "ring_door"
const ROOM := "basement"
## The ring in the room (room-local, on the floor) and half its side; the ropes are this high, low
## enough to step over.
const RING_CENTRE := Vector3(0, 0, -0.8)
const RING_HALF := 3.0
const ROPE_HEIGHT := 0.3
## Where the bookie's table stands (room-local) and how near it F bets.
const BOOKIE := Vector3(-4.8, 0, 4.6)
const BOOKIE_REACH := 1.8
## What G cycles the stake through; a bet skips the $0.
const STAKES: Array[int] = [0, 250, 500, 1000, 2000]
## An opponent's health before his rung's health_mult.
const BASE_HEALTH := 100.0
## The opponent is down, and the fight won, at this share of his health.
const KO_SHARE := 0.12
## The fighter is beaten below this share of their health, then patched up to PATCH_SHARE.
const LOSE_SHARE := 0.2
const PATCH_SHARE := 0.3
## Seconds between the fighter's machine sending the opponent's pose to the others.
const POSE_S := 0.2
## Seconds a beaten opponent (or a spectator's puppet of him) lies there before he's taken away.
const CLEAR_S := 4.0
## The crowd: where each stands (room-local) and who they are (BodyMesh seeds).
const CROWD: Array[Vector3] = [Vector3(-4.6, 0, -3.0), Vector3(-4.6, 0, 0.6), Vector3(4.6, 0, -3.0),
	Vector3(4.6, 0, 0.6), Vector3(-1.6, 0, -5.0), Vector3(1.8, 0, -5.0)]
const CROWD_SEEDS: Array[int] = [131, 277, 389, 503, 641, 757]
const CHEER := &"crowd_cheer"

## The street's BASEMENT mark, shown at night.
var _mark: Node3D
var _crowd: Array[Pedestrian] = []
var _stake_i := 1
## This machine's fight: the opponent while it runs (null otherwise) and what it is.
var _opponent: Pedestrian
var _fight := {}
var _last_hp := 0.0
var _pose_s := 0.0
## The started minute of the last fight this machine called (so a stale view doesn't restart it).
var _done_started := -1
## Spectators: the opponent as the fighter's machine last sent him.
var _puppet: Pedestrian
var _pose := {}
var _puppet_idle_s := 0.0
## The started minute of the fight the crowd last cheered on (-1 for none on).
var _seen_started := -1
var _cheer_s := 0.0
var _rng := RandomNumberGenerator.new()


## Before SoundBank.warm (Main, beside CrimeSounds.register): the crowd's roar.
static func register_sounds() -> void:
	SoundBank.register(CHEER, _cheer, 3)
	Sfx.register(CHEER, {range = 30.0, unit = 6.0, db = -2.0, limit = 2})


func setup(game: Main) -> void:
	super(game)
	name = "FightJob"
	_rng.randomize()
	var door := main.places.extra_at(DOOR)
	if door != Vector3.ZERO:
		_mark = Node3D.new()
		_mark.name = "FightMark"
		_mark.visible = false
		add_child(_mark)
		HustleDressing.mark(_mark, door, ExtraPlaces.LIST[DOOR].label)
	_build_crowd()


func spot(at: Vector3) -> String:
	var door := main.places.extra_at(DOOR)
	if door != Vector3.ZERO and at.y > door.y - Interiors.DEPTH / 2.0 and near(at, door):
		return "door"
	var room := main.interiors.room(ROOM)
	if room == null or main.interiors.room_at(at) != ROOM:
		return ""
	var local := at - room.global_position
	if absf(local.x - RING_CENTRE.x) <= RING_HALF and absf(local.z - RING_CENTRE.z) <= RING_HALF:
		return "ring"
	if Vector2(local.x - BOOKIE.x, local.z - BOOKIE.z).length() <= BOOKIE_REACH:
		return "bookie"
	return ""


func act(spot_id := "") -> void:
	var fights := _fights()
	var active: Dictionary = fights.get("active", {})
	match spot_id:
		"door":
			if not fights.get("open", false):
				main._say("A steel door, bolted. Somebody laughs behind it. The basement opens at %02d:00." % FightRing.NIGHT_FROM)
			elif main.wanted != null and main.wanted.stars > 0:
				main._say("The doorman shakes his head: not with the police on you.")
			else:
				Sfx.at(&"door_open", main.player.global_position)
				main.player.teleport(main.interiors.door_inside(ROOM) - Vector3(0, 0, 0.8))
				main._say("The noise hits you on the stairs. Ring in the middle, the bookie by the door.")
		"ring":
			if _opponent != null:
				main._say("Hands up! %s is coming." % _fight.name)
			elif _gun_out():
				main._say("Put the gun away. Fists only in the ring.")
			elif fights.get("blocker", "") != "":
				main._say(fights.blocker)
			elif int(main.view.get("cash", 0)) < STAKES[_stake_i]:
				main._say("You don't have $%d for the stake. G for less." % STAKES[_stake_i])
			else:
				Net.request_op({op = "fight_start", stake = STAKES[_stake_i]})
		"bookie":
			if active.is_empty():
				main._say("Bookie: nobody's in the ring. Come back when there's blood to bet on.")
			elif active.fighter == Net.my_id:
				main._say("Bookie: your money's in the ring already. Go fight.")
			elif Net.my_id in active.get("bettors", []):
				main._say("Bookie: you've got your bet on. Watch.")
			else:
				Net.request_op({op = "fight_bet", stake = _bet_stake(), on = active.fighter})


func second(spot_id := "") -> bool:
	if not spot_id in ["ring", "bookie"]:
		return false
	_stake_i = (_stake_i + 1) % STAKES.size()
	if spot_id == "bookie" and STAKES[_stake_i] == 0:
		_stake_i = 1
	main._say("Stake: $%d" % STAKES[_stake_i])
	return true


func prompt(spot_id := "") -> String:
	var fights := _fights()
	var active: Dictionary = fights.get("active", {})
	var next: Dictionary = fights.get("next", {})
	match spot_id:
		"door":
			if fights.get("open", false):
				return "F  Go down to the fights"
			return "Basement door: shut till %02d:00" % FightRing.NIGHT_FROM
		"ring":
			if _opponent != null:
				return "%s %d%%   You %d%%" % [_fight.name, _share(_opponent.health), _share(main.player.health)]
			if not active.is_empty():
				return "%s is in the ring%s" % [active.name, " with %s %d%%" % [next.get("name", ""), roundi(_pose.get("hp", 1.0) * 100.0)] if not _pose.is_empty() else ""]
			if fights.get("blocker", "") != "":
				return fights.blocker
			return "F  Fight %s (rung %d/%d) for $%d + $%d purse   G  Stake" % [next.get("name", ""), int(next.get("rung", 1)),
				int(fights.get("rungs", FightRing.LADDER.size())), STAKES[_stake_i], int(next.get("purse", 0))]
		"bookie":
			if not active.is_empty() and active.fighter != Net.my_id and not Net.my_id in active.get("bettors", []):
				return "F  Bet $%d on %s (pays %.1fx)   G  Stake" % [_bet_stake(), active.name,
					FightRing.BET_PAYS_TENTHS / 10.0]
			return "Bookie: rung %d/%d, %d won, %d lost. Next up: %s, $%d purse" % [int(fights.get("rank", 0)),
				int(fights.get("rungs", FightRing.LADDER.size())), int(fights.get("wins", 0)), int(fights.get("losses", 0)),
				next.get("name", ""), int(next.get("purse", 0))]
	return ""


func busy() -> bool:
	return _opponent != null


func phone_lines(view: Dictionary) -> Array[String]:
	var fights: Dictionary = view.get("ext", {}).get(FightRing.KEY, {})
	if fights.is_empty():
		return []
	var active: Dictionary = fights.get("active", {})
	if not active.is_empty():
		return ["Fight ring: %s is in the ring now, $%d backed at the bookie." % [active.name, int(active.get("backed", 0))]]
	var next: Dictionary = fights.get("next", {})
	var when := " Fought tonight already." if fights.get("fought_tonight", false) else ""
	if fights.get("champion", false):
		return ["Fight ring (docks basement, %02d:00-%02d:00): you're the champion. %s wants his rematch, $%d purse.%s" % [
			FightRing.NIGHT_FROM, FightRing.NIGHT_UNTIL, next.get("name", ""), int(next.get("purse", 0)), when]]
	return ["Fight ring (docks basement, %02d:00-%02d:00): rung %d/%d. Next: %s, $%d purse.%s" % [FightRing.NIGHT_FROM,
		FightRing.NIGHT_UNTIL, int(fights.get("rank", 0)), int(fights.get("rungs", FightRing.LADDER.size())),
		next.get("name", ""), int(next.get("purse", 0)), when]]


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"fight_started":
			return "%s steps into the ring with %s (rung %d). $%d staked, $%d purse. Bets at the bookie." % [e.name,
				e.opponent, e.rung, e.stake, e.purse]
		"fight_bet":
			return "%s puts $%d on %s." % [e.name, e.stake, e.fighter]
		"fight_won":
			var text := "%s puts %s down! $%d paid, rep +%d." % [e.name, e.opponent, e.pay, e.rep]
			if int(e.get("bets_paid", 0)) > 0:
				text += " The backers collect $%d." % e.bets_paid
			if e.get("champion", false) and e.get("climbed", false):
				text += " Champion of the basement: nobody left on the ladder."
			elif e.get("climbed", false):
				text += " Rung %d of %d." % [e.rank, e.rungs]
			return text
		"fight_lost":
			var lost := " and $%d of bets with it" % e.bets_lost if int(e.get("bets_lost", 0)) > 0 else ""
			return "%s is beaten by %s. The $%d stake is gone%s." % [e.name, e.opponent, e.stake, lost]
		"fight_forfeit":
			var back := " The bets ($%d) are handed back." % e.refunded if int(e.get("refunded", 0)) > 0 else ""
			return "The fight was called off: %s never finished it. The house keeps the $%d stake.%s" % [e.name, e.stake, back]
	return ""


## Host: the fighter's pose for the others, relayed (and shown here when the host only watches).
func host_op(op: Dictionary, peer: int) -> bool:
	if op.get("op") != "fight_pose":
		return false
	if not (op.get("at") is Vector3 and (op.at as Vector3).is_finite() and (op.get("yaw") is float or op.get("yaw") is int)
			and (op.get("hp") is float or op.get("hp") is int) and op.get("down") is bool and op.get("seed") is int):
		push_warning("FightJob: a malformed fight_pose from peer %d: %s" % [peer, op])
		return true
	var event := {ev = "fight_pose", at = op.at, yaw = float(op.yaw), hp = clampf(float(op.hp), 0.0, 1.0), down = op.down,
		seed = op.seed}
	if peer != 1:
		on_net_event(event)
	Net.broadcast(event)
	return true


func on_net_event(e: Dictionary) -> bool:
	if e.get("ev") != "fight_pose":
		return false
	# The fighter's own machine runs the real opponent.
	if _opponent == null:
		_pose = e
	return true


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	var fights := _fights()
	var active: Dictionary = fights.get("active", {})
	if _mark != null:
		_mark.visible = fights.get("open", false)
	_crowd_noise(active, delta)
	if _opponent != null:
		_tick_fight(delta)
	elif not active.is_empty() and active.fighter == Net.my_id and int(active.started) != _done_started:
		if _in_basement():
			_begin(fights)
		else:
			_call(false, int(active.started), "You weren't in the ring when your fight was called. The stake's gone.")
	_tick_puppet(active, delta)


## The fight ring's block of the view, or {}.
func _fights() -> Dictionary:
	return main.view.get("ext", {}).get(FightRing.KEY, {})


func _in_basement() -> bool:
	return main.interiors.room_at(main.player.global_position) == ROOM


## A gun (not fists or a blade) in this player's hands.
func _gun_out() -> bool:
	return WeaponSpecs.get_spec(main.arsenal.current).get("kind", &"melee") != &"melee"


## This machine's player is the fighter of the fight just started: out comes the opponent.
func _begin(fights: Dictionary) -> void:
	var room := main.interiors.room(ROOM)
	var next: Dictionary = fights.get("next", {})
	_fight = {name = next.get("name", "Him"), damage_mult = float(next.get("damage_mult", 1.0)),
		started = int(fights.active.started)}
	var at := room.global_position + RING_CENTRE + Vector3(0, 0.05, -RING_HALF + 0.9)
	_opponent = _person(room, at, int(next.get("seed", 1)), main.player.global_position)
	_opponent.tough = true
	_opponent.hold = true
	_opponent.health = Health.new(BASE_HEALTH * float(next.get("health_mult", 1.0)))
	_opponent.attack(main.player)
	# The corner man tapes you up before the bell.
	main.player.health.hp = main.player.health.max_hp
	_last_hp = main.player.health.hp
	_pose_s = 0.0
	Sfx.at(CHEER, room.global_position + RING_CENTRE, 3.0)
	main._say("%s climbs through the ropes. Fists only: put him down before he puts you down." % _fight.name)


func _tick_fight(delta: float) -> void:
	var opp := _opponent
	var health := main.player.health
	if not is_instance_valid(opp):
		_end(true, "")
		return
	if not _in_basement():
		_end(false, "You walked out of the ring: the fight's called against you.")
		return
	if _gun_out():
		_end(false, "A gun in the ring? The crowd drags you out of it, and the money stays.")
		return
	# His punches land at his rung's weight (the engine's are all one size); never the last of your health.
	var lost := _last_hp - health.hp
	if lost > 0.0 and not health.is_dead():
		var mult: float = _fight.damage_mult
		if mult > 1.0:
			health.hp -= minf(lost * (mult - 1.0), maxf(health.hp - 1.0, 0.0))
		else:
			health.heal(lost * (1.0 - mult))
	_last_hp = health.hp
	if health.is_dead() or health.hp < health.max_hp * LOSE_SHARE:
		_end(false, "")
		return
	if opp.is_dead() or opp.is_down() or opp.health.hp <= opp.health.max_hp * KO_SHARE:
		_end(true, "")
		return
	# A Pedestrian gives a fight up after a while; this one doesn't.
	if not opp.is_fighting():
		opp.attack(main.player)
	_pose_s -= delta
	if _pose_s <= 0.0 and Net.online():
		_pose_s = POSE_S
		_send_pose(opp)


func _end(won: bool, text: String) -> void:
	var opp := _opponent
	_opponent = null
	var health := main.player.health
	if is_instance_valid(opp):
		opp.attack(null)
		if Net.online():
			_send_pose(opp, won)
		if won and not opp.is_dead():
			opp.knock_down()
		_clear_later(opp)
	if not won and not health.is_dead():
		health.hp = maxf(health.hp, health.max_hp * PATCH_SHARE)
	var room := main.interiors.room(ROOM)
	if room != null:
		Sfx.at(CHEER, room.global_position + RING_CENTRE, 4.0)
	if text == "":
		text = "%s hits the floor. The basement goes wild." % _fight.name if won \
			else "The ref steps in: you're done. Somebody pours water on you and props you up in the corner."
	_call(won, int(_fight.started), text)
	_fight = {}


## Tells the host how the fight started at minute `started` went.
func _call(won: bool, started: int, text: String) -> void:
	_done_started = started
	main._say(text)
	Net.request_op({op = "fight_result", won = won})


func _send_pose(opp: Pedestrian, down := false) -> void:
	var to := main.player.global_position - opp.global_position
	Net.request_op({op = "fight_pose", at = opp.global_position, yaw = atan2(-to.x, -to.z),
		hp = clampf(opp.health.hp / opp.health.max_hp, 0.0, 1.0), down = down or opp.is_down() or opp.is_dead(),
		seed = opp.get_meta("seed", 1)})


## Spectators: moves the opponent's puppet to the pose last sent, and takes him away after the fight.
func _tick_puppet(active: Dictionary, delta: float) -> void:
	if _opponent != null or (not active.is_empty() and active.fighter == Net.my_id):
		_drop_puppet()
		return
	if active.is_empty() or _pose.is_empty():
		if _puppet != null:
			_puppet_idle_s += delta
			if _puppet_idle_s >= CLEAR_S:
				_drop_puppet()
		if active.is_empty() and _puppet == null:
			_pose = {}
		return
	_puppet_idle_s = 0.0
	var room := main.interiors.room(ROOM)
	if room == null:
		return
	var at: Vector3 = _pose.at
	if _puppet == null:
		_puppet = _person(room, at, int(_pose.seed), main.player.global_position)
		_puppet.tough = false
		_puppet.hold = true
	_puppet.global_position = _puppet.global_position.lerp(at, 1.0 - exp(-12.0 * delta))
	_puppet.face(float(_pose.yaw))
	if _pose.get("down", false) and not _puppet.is_down():
		_puppet.knock_down()


func _drop_puppet() -> void:
	if _puppet != null and is_instance_valid(_puppet):
		_puppet.queue_free()
	_puppet = null
	_puppet_idle_s = 0.0


## The crowd roars when a fight starts and ends, and now and then while it runs.
func _crowd_noise(active: Dictionary, delta: float) -> void:
	var room := main.interiors.room(ROOM)
	if room == null:
		return
	var centre := room.global_position + RING_CENTRE
	var started := int(active.get("started", -1)) if not active.is_empty() else -1
	if started != _seen_started:
		if _seen_started >= 0 or started >= 0:
			Sfx.at(CHEER, centre, 2.0)
		_seen_started = started
		_cheer_s = _rng.randf_range(2.0, 4.0)
	if started < 0 or not _in_basement():
		return
	_cheer_s -= delta
	if _cheer_s <= 0.0:
		_cheer_s = _rng.randf_range(2.5, 5.5)
		Sfx.at(CHEER, centre, _rng.randf_range(-8.0, -2.0))


func _build_crowd() -> void:
	var room := main.interiors.room(ROOM)
	if room == null:
		return
	for i in CROWD.size():
		var ped := _person(room, room.global_position + CROWD[i] + Vector3(0, 0.05, 0), CROWD_SEEDS[i],
			room.global_position + RING_CENTRE)
		ped.name = "Crowd_%d" % i
		ped.hold = true
		ped.tough = false
		ped.onlooked = main.player
		_crowd.append(ped)


## A Pedestrian of `seed` standing at `at` in `room`, facing `toward`: its own one-node walk graph
## holds it in place.
func _person(room: Node3D, at: Vector3, seed: int, toward: Vector3) -> Pedestrian:
	var walk := WalkGraph.new()
	walk.points.append(Vector2(at.x, at.z))
	walk.neighbours.append(PackedInt32Array([0]))
	var ped := Pedestrian.spawn(walk, 0, seed)
	ped.set_meta("seed", seed)
	room.add_child(ped)
	ped.global_position = at
	var to := toward - at
	ped.face(atan2(-to.x, -to.z))
	return ped


## Takes a beaten opponent away after CLEAR_S (a dead one frees himself).
func _clear_later(opp: Pedestrian) -> void:
	get_tree().create_timer(CLEAR_S, false).timeout.connect(func() -> void:
		if is_instance_valid(opp) and not opp.is_dead():
			opp.queue_free())


## The stake a bet puts down: the one picked, never $0.
func _bet_stake() -> int:
	return maxi(STAKES[_stake_i], STAKES[1])


static func _share(health: Health) -> int:
	return roundi(100.0 * health.hp / maxf(health.max_hp, 1.0))


## The crowd's roar: a wash of voices (band-passed noise) swelling and falling, with a few shouts on top.
static func _cheer(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var length := 2.4
	var out := Synth.bell(Synth.bandpass(Synth.noise(length, rng), 400.0, 1100.0, 700.0, 0.8))
	out = Synth.mix(out, Synth.bell(Synth.lowpass(Synth.noise(length, rng), 500.0)), 0.6)
	for k in 4:
		var from := rng.randf_range(180.0, 320.0)
		var shout := Synth.lowpass(Synth.saw(Synth.glide(0.5, from, from * rng.randf_range(1.2, 1.5), 0.25)), 1400.0)
		out = Synth.mix(out, Synth.envelope(shout, 0.04, 0.2), 0.25, rng.randf_range(0.1, length - 0.6))
	return Synth.normalize(Synth.echo(out, 0.09, 0.25, 0.3), 0.6)
