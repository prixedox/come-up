class_name RaidJob
extends Node
## A rival's raid in the world (milestone 15, plans/15-boss.md): while the host's view has one on its way,
## the raiders wait at the flat or garage for the player to come within ARRIVE, then fight. All of them down
## asks the host for raid_beaten; a raid nobody meets is lost when it's due (Empire.raid_clock).
## shortcut: like FrontGuards, each player fights their own raiders; shared fights come with co-op hits (9.5).

const RAIDERS := 3
const ARRIVE := 50.0

var main: Main
var _walk: WalkGraph
var _raiders: Array[Pedestrian] = []
## The raid (its due minute) the raiders are for, so a beaten one isn't asked for twice.
var _for_due := -1
var _reported := false


func setup(game: Main, walk: WalkGraph) -> void:
	main = game
	_walk = walk
	name = "RaidJob"


func raiders() -> Array[Pedestrian]:
	return _raiders


## Where the raid on `target` happens.
func spot(target: String) -> Vector3:
	return main.places.flat if target == "flat" else main.places.garage


func _physics_process(_delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	var raid: Dictionary = main.view.get("raid", {})
	if raid.is_empty() or raid.due != _for_due:
		_clear()
	if raid.is_empty():
		return
	if _raiders.is_empty() and Main._flat(main.player.global_position, spot(raid.target)) <= ARRIVE:
		_arrive(raid)
	if not _raiders.is_empty() and not _reported and _raiders.all(_down):
		_reported = true
		Net.request_op({op = "raid_beaten"})


func _arrive(raid: Dictionary) -> void:
	_for_due = raid.due
	_reported = false
	var at := spot(raid.target)
	for i in RAIDERS:
		var g := Pedestrian.spawn(_walk, _walk.nearest(Vector2(at.x, at.z)), raid.due % 1000 + i * 13)
		g.name = "Raider_%d" % i
		g.tough = true
		g.arm(&"pistol")
		main.add_child(g)
		g.global_position = at + Vector3((i - 1) * 2.5, 0.05, 3.0)
		g.attack(main.player)
		_raiders.append(g)
	main._say("%s are at your %s. Put them down." % [Empire.RIVALS[raid.rival].name.capitalize(), raid.target])


func _clear() -> void:
	for g in _raiders:
		if is_instance_valid(g):
			g.queue_free()
	_raiders.clear()
	_for_due = -1


static func _down(g: Pedestrian) -> bool:
	return not is_instance_valid(g) or g.is_dead() or g.is_down()
