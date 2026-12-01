class_name FrontGuards
extends Node
## Armed men at each rival front (milestone 15, rivals in the world). They stand at the door; a gun
## drawn near them, a shot fired near them, or a rival angry enough, turns them on the players. While any
## stands, a shakedown can't happen: BossDesk asks `clear()` first. The dead come back after RETURN_S once
## every player is far. The host runs them through HostEnemies (group "front:<rival>"), so every co-op
## player fights the same men; a guest sees puppets and asks the host to provoke them.

const PER_FRONT := 2
## A gun out (or a shot fired) this close starts the fight.
const PROVOKE_REACH := 18.0
## Rival anger at which they shoot on sight.
const ANGRY := 70
const RETURN_S := 180.0
const FAR := 120.0

var main: Main
var _gone_s := {}
## Fresh guards posted so far, so each lot gets ids of its own.
var _posted := 0


func setup(game: Main, _walk: WalkGraph) -> void:
	main = game
	name = "FrontGuards"
	if not Net.is_host_or_offline() or main.enemies == null:
		return
	main.enemies.shot_heard.connect(_on_shot)
	for rival: String in main.places.fronts:
		_post(rival)


static func group_of(rival: String) -> String:
	return "front:%s" % rival


## The men at `rival`'s door: Pedestrians on the host, puppets on a guest.
func guards(rival: String) -> Array:
	return main.enemies.group(group_of(rival)) if main.enemies != null else []


## Whether nobody at `rival`'s front can still fight.
func clear(rival: String) -> bool:
	return guards(rival).all(func(g: Variant) -> bool: return HostEnemies.is_out(g))


## Sends `rival`'s guards at the players (asks the host, on a guest).
func provoke(rival: String) -> void:
	if main.enemies != null:
		main.enemies.provoke(group_of(rival))


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.enemies == null or not Net.is_host_or_offline():
		return
	var at := main.player.global_position
	for rival: String in main.places.fronts:
		var front: Vector3 = main.places.fronts[rival]
		var d := main.enemies.nearest_distance(front)
		var angry: bool = main.view.get("rival_anger", {}).get(rival, 0) >= ANGRY
		var drawn: bool = main.arsenal.aiming and main.seat.car == null and Main._flat(at, front) <= PROVOKE_REACH
		if not clear(rival) and (drawn or (angry and d <= PROVOKE_REACH)):
			provoke(rival)
		if clear(rival) and d > FAR:
			_gone_s[rival] = _gone_s.get(rival, 0.0) + delta
			if _gone_s[rival] >= RETURN_S:
				_post(rival)
		else:
			_gone_s[rival] = 0.0


## A shot fired by any player near a front sets its men off.
func _on_shot(at: Vector3, _peer: int) -> void:
	for rival: String in main.places.fronts:
		if Main._flat(at, main.places.fronts[rival]) <= PROVOKE_REACH and not clear(rival):
			provoke(rival)


## Fresh guards at `rival`'s door, the old ones (dead or not) gone.
func _post(rival: String) -> void:
	main.enemies.clear(group_of(rival))
	_posted += 1
	var front: Vector3 = main.places.fronts[rival]
	for i in PER_FRONT:
		main.enemies.spawn({id = "front:%s:%d:%d" % [rival, _posted, i], seed = hash(rival) % 1000 + i * 7,
			at = front + Vector3((i - 0.5) * 2.5, 0.05, 0), weapon = &"pistol", tough = true, health = 100.0,
			group = group_of(rival), hold = true})
	_gone_s[rival] = 0.0
