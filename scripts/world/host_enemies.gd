class_name HostEnemies
extends Node
## Shared enemies for co-op (9.5): the host runs every armed man (front guards, raiders, a contract's
## mark and bodyguards) as a Pedestrian, and every guest sees a puppet of each one. The host sends a
## new enemy's spec once (enemy_spawn) and where they all are 10 times a second (enemy_states); guests
## ease their puppets between those. A guest's shot that lands on a puppet asks the host for a 'hit',
## which the host checks and applies to the real man, so one fight is the same fight for everyone.
## Enemies go for the nearest player body: the host's player or a stand-in following a guest's puppet,
## whose hits the host passes on to that guest (enemy_hurt).
## Offline it is the same, minus the sending.

## A man was put down for good: `by_peer` landed the last hit (1 for the host or offline).
signal downed(id: String, group: String, by_peer: int)
## Someone fired a gun at `at` (a guest's shot relayed through the host, or the host's own).
signal shot_heard(at: Vector3, peer: int)

## enemy_states per second.
const STATES_RATE := 10.0
## A guest's puppet eases to the latest state over this long.
const LERP_S := 0.1
## A guest can only hit a man this near its own last reported spot.
const HIT_REACH := 120.0
## An engaged enemy picks the nearest player body within this, re-checked every RETARGET_S.
const ENGAGE_REACH := 60.0
const RETARGET_S := 0.5
## A hit this recent decides who gets the credit when a man dies.
const CREDIT_MS := 1500
## Seconds a guest's dead puppet lies before it goes (the host's Pedestrian lies as long).
const CORPSE_S := Pedestrian.CORPSE_TIME

var main: Main
var _walk: WalkGraph
## Host: id -> {node: Pedestrian, body: BodyMesh, spec, group, engaged: bool, foe: Node3D}.
var _enemies := {}
## Guest: id -> EnemyPuppet.
var _puppets := {}
## Host: guest peer -> PeerTarget, the stand-in enemies aim at.
var _targets := {}
## Host: id -> {peer, at (msec)} of the last guest hit.
var _last_hit := {}
var _states_s := 0.0
var _retarget_s := 0.0


func setup(game: Main, walk: WalkGraph) -> void:
	main = game
	_walk = walk
	name = "HostEnemies"


# --- the API every job uses -----------------------------------------------------------

## Host: a new enemy from `spec` {id, seed, at, weapon (&"" unarmed), tough, health, group, hold?}.
## Every guest gets a puppet. Returns the man, or null on a guest or without a walk graph.
func spawn(spec: Dictionary) -> Pedestrian:
	if not Net.is_host_or_offline() or _walk == null:
		return null
	var s := _clean_spec(spec)
	if _enemies.has(s.id):
		_remove(s.id)
	var p := Pedestrian.spawn(_walk, _walk.nearest(Vector2(s.at.x, s.at.z)), s.seed)
	p.name = "Enemy_%s" % s.id.replace(":", "_")
	p.tough = s.tough
	p.hold = s.hold
	p.health = Health.new(s.health)
	if s.weapon != "":
		p.arm(StringName(s.weapon))
	main.add_child(p)
	p.global_position = s.at
	_enemies[s.id] = {node = p, body = _body_of(p), spec = s, group = s.group, engaged = false, foe = null}
	p.died.connect(_on_died.bind(s.id))
	Net.broadcast({ev = "enemy_spawn", spec = s})
	return p


## The men of `name`: Pedestrians on the host, puppets on a guest. Freed ones are left out.
func group(group_name: String) -> Array:
	var out := []
	if Net.is_host_or_offline():
		for id: String in _enemies:
			var e: Dictionary = _enemies[id]
			if e.group == group_name and is_instance_valid(e.node):
				out.append(e.node)
	else:
		for id: String in _puppets:
			var pup: EnemyPuppet = _puppets[id]
			if is_instance_valid(pup) and pup.group == group_name:
				out.append(pup)
	return out


## Host: every man of `name` gone, dead or not, here and on every guest.
func clear(group_name: String) -> void:
	if not Net.is_host_or_offline():
		return
	for id: String in _enemies.keys():
		if _enemies[id].group == group_name:
			_remove(id)
	Net.broadcast({ev = "enemy_clear", group = group_name})


## How many of `name` still stand (or lie knocked down but alive).
func alive(group_name: String) -> int:
	return group(group_name).filter(func(n: Variant) -> bool: return not n.is_dead()).size()


## Whether `n` (a Pedestrian or a puppet) can't fight now: gone, dead, or knocked down.
static func is_out(n: Variant) -> bool:
	return not is_instance_valid(n) or n.is_dead() or n.is_down()


## Host: `p` goes for the nearest player body and keeps at it, switching to whoever is nearest.
func engage(p: Pedestrian) -> void:
	var id := _id_of(p)
	if id == "":
		return
	var e: Dictionary = _enemies[id]
	e.engaged = true
	p.hold = false
	_retarget(e)


## Every man of `name` turns on the players: on a guest this asks the host.
func provoke(group_name: String) -> void:
	if not Net.is_host_or_offline():
		Net.request_op({op = "enemy_provoke", group = group_name})
		return
	for p: Pedestrian in group(group_name):
		if not p.is_dead():
			engage(p)


## Host: every player body: the host's player and a stand-in for each guest. Without `driving`, only
## those on foot (the ones a man on foot can fight).
func bodies(driving := true) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if main.player != null and not main.player.health.is_dead() and (driving or not main.player.is_driving()):
		out.append(main.player)
	for peer: int in _targets:
		if driving or not _targets[peer].driving:
			out.append(_targets[peer])
	return out


## Host: the player body nearest `at`, or null; only those on foot without `driving`.
func nearest_body(at: Vector3, driving := true) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for b in bodies(driving):
		var d := Main._flat(at, b.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


## Host: how far the nearest player body is from `at` (INF for nobody).
func nearest_distance(at: Vector3) -> float:
	var b := nearest_body(at)
	return Main._flat(at, b.global_position) if b != null else INF


# --- hooks from Main ------------------------------------------------------------------

## Host: an op for enemies, before HustlerOps sees it; true when it was ours and is done with.
func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"hit":
			_apply_hit(op, peer)
			return true
		"enemy_provoke":
			var g: Variant = op.get("group")
			if g is String and _near_group(g, peer, ENGAGE_REACH):
				provoke(g)
			return true
		"shot":
			if op.get("from") is Vector3 and (op.from as Vector3).is_finite():
				shot_heard.emit(op.from, peer)
	return false


## Every player: an event from the host; true when it was ours.
func on_net_event(e: Dictionary) -> bool:
	match e.get("ev"):
		"enemy_spawn":
			if not Net.is_host_or_offline() and e.get("spec") is Dictionary:
				_add_puppet(e.spec)
			return true
		"enemy_states":
			if not Net.is_host_or_offline() and e.get("list") is Array:
				_take_states(e.list)
			return true
		"enemy_down":
			if not Net.is_host_or_offline():
				var pup: EnemyPuppet = _puppets.get(e.get("id", ""))
				if is_instance_valid(pup):
					pup.die()
				downed.emit(String(e.get("id", "")), String(e.get("group", "")), int(e.get("by_peer", 1)))
			return true
		"enemy_clear":
			if not Net.is_host_or_offline():
				for id: String in _puppets.keys():
					if not is_instance_valid(_puppets[id]) or _puppets[id].group == e.get("group"):
						_free_puppet(id)
			return true
		"enemy_hurt":
			_hurt_me(e)
			return true
	return false


## Host: the live enemies, for a guest who just joined (Main.snapshot).
func snapshot() -> Array:
	var out := []
	for id: String in _enemies:
		var e: Dictionary = _enemies[id]
		if not is_instance_valid(e.node) or e.node.is_dead():
			continue
		var p: Pedestrian = e.node
		var s: Dictionary = e.spec.duplicate()
		s.at = p.global_position
		s.yaw = e.body.rotation.y if e.body != null else 0.0
		s.hp = p.health.hp
		out.append(s)
	return out


## Guest: the host's live enemies on joining.
func load_snapshot(list: Variant) -> void:
	for id: String in _puppets.keys():
		_free_puppet(id)
	if not list is Array:
		return
	for s: Variant in list:
		if s is Dictionary:
			_add_puppet(s)


# --- host ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null:
		return
	if not Net.is_host_or_offline():
		return
	_sync_targets()
	for id: String in _enemies.keys():
		if not is_instance_valid(_enemies[id].node):
			_enemies.erase(id)
			_last_hit.erase(id)
	_retarget_s -= delta
	if _retarget_s <= 0.0:
		_retarget_s = RETARGET_S
		for e: Dictionary in _enemies.values():
			if e.engaged and not e.node.is_dead():
				_retarget(e)
	if Net.role != Net.Role.HOST:
		return
	_states_s -= delta
	if _states_s > 0.0:
		return
	_states_s = 1.0 / STATES_RATE
	var list := []
	for id: String in _enemies:
		var e: Dictionary = _enemies[id]
		var p: Pedestrian = e.node
		if p.is_dead():
			continue
		var body: BodyMesh = e.body
		list.append([id, p.global_position, body.rotation.y if body else 0.0, body.aim_pose if body else false,
			p.health.hp, p.is_down()])
	if not list.is_empty():
		Net.broadcast({ev = "enemy_states", list = list})


## A stand-in per guest puppet, following it; gone with the guest.
func _sync_targets() -> void:
	for peer: int in _targets.keys():
		if not main.puppets.has(peer):
			_targets[peer].queue_free()
			_targets.erase(peer)
	for peer: int in main.puppets:
		var puppet: Dictionary = main.puppets[peer]
		if not is_instance_valid(puppet.get("body")):
			continue
		if not _targets.has(peer):
			var t := PeerTarget.new()
			t.peer = peer
			t.enemies = self
			t.name = "PeerTarget_%d" % peer
			add_child(t)
			_targets[peer] = t
		var target: PeerTarget = _targets[peer]
		target.global_position = (puppet.body as Node3D).global_position
		target.driving = puppet.get("car", "") != ""


## Sends `e`'s man at the nearest body within ENGAGE_REACH, unless he's already on it.
func _retarget(e: Dictionary) -> void:
	var p: Pedestrian = e.node
	var foe := nearest_body(p.global_position, false)
	if foe == null or Main._flat(p.global_position, foe.global_position) > ENGAGE_REACH:
		return
	if foe != e.foe or not p.is_fighting():
		e.foe = foe
		p.attack(foe)


func _apply_hit(op: Dictionary, peer: int) -> void:
	var id: Variant = op.get("enemy")
	var damage: Variant = op.get("damage")
	var weapon: Variant = op.get("weapon", "fists")
	if not (id is String and _enemies.has(id) and (damage is float or damage is int) and weapon is String):
		push_warning("HostEnemies: a malformed hit from peer %d: %s" % [peer, op])
		return
	if not StringName(weapon) in WeaponSpecs.order() or not is_finite(float(damage)) or float(damage) <= 0.0:
		push_warning("HostEnemies: a malformed hit from peer %d: %s" % [peer, op])
		return
	var e: Dictionary = _enemies[id]
	if not is_instance_valid(e.node) or e.node.is_dead():
		return
	var p: Pedestrian = e.node
	var from := _peer_at(peer)
	if from == null or Main._flat(from.global_position, p.global_position) > HIT_REACH:
		return
	var spec := WeaponSpecs.get_spec(StringName(weapon))
	var most: float = float(spec.get("damage", 0.0)) * int(spec.get("pellets", 1))
	_last_hit[id] = {peer = peer, at = Time.get_ticks_msec()}
	p.take_damage(minf(float(damage), most), from)
	if p.tough and not p.is_dead():
		e.engaged = true


## Whether peer stands within `reach` of any living man of `group_name`.
func _near_group(group_name: String, peer: int, reach: float) -> bool:
	var at := _peer_at(peer)
	if at == null:
		return false
	for p: Pedestrian in group(group_name):
		if not p.is_dead() and Main._flat(at.global_position, p.global_position) <= reach:
			return true
	return false


## The body standing for `peer` here: the host's player for 1, else the guest's stand-in.
func _peer_at(peer: int) -> Node3D:
	if peer == 1:
		return main.player
	_sync_targets()
	return _targets.get(peer)


func _on_died(id: String) -> void:
	if not _enemies.has(id):
		return
	var hit: Dictionary = _last_hit.get(id, {})
	var by := 1
	if not hit.is_empty() and Time.get_ticks_msec() - int(hit.at) <= CREDIT_MS:
		by = hit.peer
	var g: String = _enemies[id].group
	_enemies[id].engaged = false
	Net.broadcast({ev = "enemy_down", id = id, group = g, by_peer = by})
	downed.emit(id, g, by)


func _remove(id: String) -> void:
	var p: Variant = _enemies[id].node
	if is_instance_valid(p):
		p.queue_free()
	_enemies.erase(id)
	_last_hit.erase(id)


func _id_of(p: Pedestrian) -> String:
	for id: String in _enemies:
		if _enemies[id].node == p:
			return id
	return ""


## A spec with every field present and typed, so both ends build the same man.
static func _clean_spec(spec: Dictionary) -> Dictionary:
	var at: Variant = spec.get("at", Vector3.ZERO)
	return {
		id = String(spec.get("id", "")),
		seed = int(spec.get("seed", 0)),
		at = at if at is Vector3 and (at as Vector3).is_finite() else Vector3.ZERO,
		weapon = String(spec.get("weapon", "")),
		tough = bool(spec.get("tough", true)),
		health = maxf(float(spec.get("health", 100.0)), 1.0),
		group = String(spec.get("group", "")),
		hold = bool(spec.get("hold", false)),
	}


static func _body_of(p: Node) -> BodyMesh:
	for c in p.get_children():
		if c is BodyMesh:
			return c
	return null


# --- guest -----------------------------------------------------------------------------

func _add_puppet(raw: Dictionary) -> void:
	var s := _clean_spec(raw)
	if s.id == "" or s.at.length() > Net.MAX_COORD:
		return
	if s.weapon != "" and not StringName(s.weapon) in WeaponSpecs.order():
		s.weapon = ""
	if _puppets.has(s.id):
		_free_puppet(s.id)
	var pup := EnemyPuppet.make(self, s)
	main.add_child(pup)
	pup.global_position = s.at
	pup.place(s.at, float(raw.get("yaw", 0.0)))
	pup.hp = float(raw.get("hp", s.health))
	_puppets[s.id] = pup


func _take_states(list: Array) -> void:
	for row: Variant in list:
		if not (row is Array and row.size() >= 5 and row[0] is String and row[1] is Vector3):
			continue
		var pup: EnemyPuppet = _puppets.get(row[0])
		if not is_instance_valid(pup) or not (row[1] as Vector3).is_finite() or (row[1] as Vector3).length() > Net.MAX_COORD:
			continue
		pup.state(row[1], float(row[2]), bool(row[3]), float(row[4]), row.size() > 5 and bool(row[5]))


func _free_puppet(id: String) -> void:
	var pup: Variant = _puppets.get(id)
	if is_instance_valid(pup):
		pup.queue_free()
	_puppets.erase(id)


## Guest: our shot or swing landed on `pup`; the host decides what it did.
func _request_hit(pup: EnemyPuppet, amount: float) -> void:
	var weapon := String(main.arsenal.current) if main.arsenal != null else "fists"
	Net.request_op({op = "hit", enemy = pup.id, damage = amount, weapon = weapon})


## A host enemy's round found this player (sent by the host to whoever it hit).
func _hurt_me(e: Dictionary) -> void:
	var damage: Variant = e.get("damage")
	if not (damage is float or damage is int) or not is_finite(float(damage)) or main.player == null:
		return
	var pup: EnemyPuppet = _puppets.get(e.get("id", ""))
	var from: Node3D = pup if is_instance_valid(pup) else null
	if from != null and pup.weapon != "":
		var muzzle := pup.global_position + Vector3.UP * 1.4
		WeaponMeshes.tracer(main, muzzle, main.player.chest(), Arsenal.TRACER_S)
		ImpactFx.muzzle(main, muzzle, main.player.chest() - muzzle)
		Sfx.at(StringName("shot_%s" % WeaponSpecs.sound_id(StringName(pup.weapon))), muzzle)
	main.player.take_damage(clampf(float(damage), 0.0, 100.0), from)


## Host: a guest's stand-in. Enemies chase, aim at and hit it; what hits it goes to that guest.
class PeerTarget extends Node3D:
	var peer := 0
	var driving := false
	var enemies: HostEnemies

	func chest() -> Vector3:
		return global_position + Vector3.UP * Combat.CHEST_HEIGHT

	func is_driving() -> bool:
		return driving

	func take_damage(amount: float, from: Node3D) -> void:
		var id := enemies._id_of(from as Pedestrian) if enemies != null and from is Pedestrian else ""
		Net.tell(peer, {ev = "enemy_hurt", id = id, damage = amount})


## Guest: what a host enemy looks like here. It can be shot and punched like anyone; the hit goes
## to the host as a 'hit' op and the host's states move, turn, aim and fell it.
class EnemyPuppet extends CharacterBody3D:
	var id := ""
	var group := ""
	var weapon := ""
	var hp := 100.0
	var enemies: HostEnemies
	var _body: BodyMesh
	var _gun: Node3D
	var _dead := false
	var _down := false
	var _from := Vector3.ZERO
	var _to := Vector3.ZERO
	var _yaw_from := 0.0
	var _yaw_to := 0.0
	var _t := 1.0

	static func make(owner_enemies: HostEnemies, s: Dictionary) -> EnemyPuppet:
		var pup := EnemyPuppet.new()
		pup.enemies = owner_enemies
		pup.id = s.id
		pup.group = s.group
		pup.weapon = s.weapon
		pup.hp = s.health
		pup.name = "EnemyPuppet_%s" % String(s.id).replace(":", "_")
		pup._body = BodyMesh.build(s.seed)
		pup._body.set_idle(BodyMesh.idle_for(s.seed))
		pup.add_child(pup._body)
		if pup.weapon != "":
			pup._body.held = StringName(pup.weapon)
			pup._gun = WeaponMeshes.held(StringName(pup.weapon))
			if pup._gun != null:
				pup._gun.position = Vector3(0, -0.07, 0)
				pup._gun.rotation.x = -PI / 2.0
				pup._gun.visible = false
				pup._body.right_hand().add_child(pup._gun)
		return pup

	func _init() -> void:
		collision_layer = Layers.BODIES
		collision_mask = 0
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.height = Player.HEIGHT
		capsule.radius = Player.RADIUS
		shape.shape = capsule
		shape.position.y = Player.HEIGHT / 2.0
		add_child(shape)

	func place(at: Vector3, yaw: float) -> void:
		_from = at
		_to = at
		_yaw_from = yaw
		_yaw_to = yaw
		_t = 1.0
		_body.rotation.y = yaw

	## The host's latest word on this man.
	func state(at: Vector3, yaw: float, aiming: bool, health: float, lying: bool) -> void:
		if _dead:
			return
		_from = global_position
		_to = at
		_yaw_from = _body.rotation.y
		_yaw_to = yaw
		_t = 0.0
		hp = health
		_body.aim_pose = aiming
		if _gun != null:
			_gun.visible = aiming
		if lying and not _down:
			_body.fall()
		elif not lying and _down:
			_body.get_up()
		_down = lying

	func _physics_process(delta: float) -> void:
		if _dead or _t >= 1.0:
			return
		var before := global_position
		_t = minf(_t + delta / HostEnemies.LERP_S, 1.0)
		global_position = _from.lerp(_to, _t)
		_body.rotation.y = lerp_angle(_yaw_from, _yaw_to, _t)
		_body.set_speed(Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001))

	func take_damage(amount: float, from: Node3D) -> void:
		if _dead:
			return
		_body.flinch(from.global_position if from else global_position - _body.global_basis.z)
		if enemies != null:
			enemies._request_hit(self, amount)

	func die() -> void:
		if _dead:
			return
		_dead = true
		hp = 0.0
		collision_layer = 0
		_body.aim_pose = false
		_body.set_speed(0.0)
		if _gun != null:
			_gun.visible = false
		_body.fall()
		get_tree().create_timer(HostEnemies.CORPSE_S, false, true).timeout.connect(func() -> void:
			if enemies != null and enemies._puppets.get(id) == self:
				enemies._free_puppet(id)
			else:
				queue_free())

	func is_dead() -> bool:
		return _dead

	func is_down() -> bool:
		return _down
