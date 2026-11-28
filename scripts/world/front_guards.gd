class_name FrontGuards
extends Node
## Armed men at each rival front (milestone 15, rivals in the world). They stand at the door; a gun
## drawn near them, or a rival angry enough, turns them on the player. While any stands, a shakedown
## can't happen: BossDesk asks `clear()` first. The dead come back after RETURN_S once the player is far.
## shortcut: each player's guards are their own, like the townspeople; co-op partners don't see the
## same fight. Host-run guards come with co-op hits (9.5).

const PER_FRONT := 2
## A gun out this close starts the fight.
const PROVOKE_REACH := 18.0
## Rival anger at which they shoot on sight.
const ANGRY := 70
const RETURN_S := 180.0
const FAR := 120.0

var main: Main
var _walk: WalkGraph
## rival id -> Array of Pedestrian
var _guards := {}
var _gone_s := {}


func setup(game: Main, walk: WalkGraph) -> void:
	main = game
	_walk = walk
	name = "FrontGuards"
	for rival: String in main.places.fronts:
		_post(rival)


func guards(rival: String) -> Array:
	return _guards.get(rival, [])


## Whether nobody at `rival`'s front can still fight.
func clear(rival: String) -> bool:
	return guards(rival).all(func(g: Pedestrian) -> bool: return not is_instance_valid(g) or g.is_dead() or g.is_down())


## Sends `rival`'s guards at the player.
func provoke(rival: String) -> void:
	for g: Pedestrian in guards(rival):
		if is_instance_valid(g) and not g.is_dead() and not g.is_fighting():
			g.hold = false
			g.attack(main.player)


func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	var at := main.player.global_position
	for rival: String in main.places.fronts:
		var front: Vector3 = main.places.fronts[rival]
		var d := Main._flat(at, front)
		var angry: bool = main.view.get("rival_anger", {}).get(rival, 0) >= ANGRY
		if d <= PROVOKE_REACH and (angry or (main.arsenal.aiming and main.seat.car == null)):
			provoke(rival)
		if clear(rival) and d > FAR:
			_gone_s[rival] = _gone_s.get(rival, 0.0) + delta
			if _gone_s[rival] >= RETURN_S:
				_post(rival)
		else:
			_gone_s[rival] = 0.0


## Fresh guards at `rival`'s door, the old ones (dead or not) gone.
func _post(rival: String) -> void:
	for g: Pedestrian in guards(rival):
		if is_instance_valid(g):
			g.queue_free()
	var front: Vector3 = main.places.fronts[rival]
	var list := []
	for i in PER_FRONT:
		var g := Pedestrian.spawn(_walk, _walk.nearest(Vector2(front.x, front.z)), hash(rival) % 1000 + i * 7)
		g.name = "Guard_%s_%d" % [rival, i]
		g.hold = true
		g.tough = true
		g.arm(&"pistol")
		main.add_child(g)
		g.global_position = front + Vector3((i - 0.5) * 2.5, 0.05, 0)
		list.append(g)
	_guards[rival] = list
	_gone_s[rival] = 0.0
