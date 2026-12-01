class_name RaidJob
extends Node
## A rival's raid in the world (milestone 15, plans/15-boss.md): while the host's view has one on its way,
## the raiders wait at the flat or garage for any player to come within ARRIVE, then fight. All of them down
## asks the host for raid_beaten; a raid nobody meets is lost when it's due (Empire.raid_clock).
## The host runs the raiders through HostEnemies (group "raid"), so every co-op player fights the same men;
## guests see them as puppets and need nothing from this node.

const RAIDERS := 3
const ARRIVE := 50.0
const GROUP := "raid"

var main: Main
## The raid (its due minute) the raiders are for, so a beaten one isn't asked for twice.
var _for_due := -1
var _reported := false


func setup(game: Main, _walk: WalkGraph) -> void:
	main = game
	name = "RaidJob"


## The raiders: Pedestrians on the host, puppets on a guest.
func raiders() -> Array:
	return main.enemies.group(GROUP) if main.enemies != null else []


## Where the raid on `target` happens: the flat, the garage or a safehouse's door (Properties).
func spot(target: String) -> Vector3:
	if Properties.is_target(target):
		return main.places.extra_at(target)
	return main.places.flat if target == "flat" else main.places.garage


func _physics_process(_delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty() or main.enemies == null or not Net.is_host_or_offline():
		return
	var raid: Dictionary = main.view.get("raid", {})
	if raid.is_empty() or raid.due != _for_due:
		_clear()
	if raid.is_empty():
		return
	var men := raiders()
	if men.is_empty() and _for_due == -1 and main.enemies.nearest_distance(spot(raid.target)) <= ARRIVE:
		_arrive(raid)
	if _for_due != -1 and not _reported and men.all(func(g: Variant) -> bool: return HostEnemies.is_out(g)):
		_reported = true
		Net.request_op({op = "raid_beaten"})


func _arrive(raid: Dictionary) -> void:
	_for_due = raid.due
	_reported = false
	var at := spot(raid.target)
	for i in RAIDERS:
		var g := main.enemies.spawn({id = "raid:%d:%d" % [raid.due, i], seed = raid.due % 1000 + i * 13,
			at = at + Vector3((i - 1) * 2.5, 0.05, 3.0), weapon = &"pistol", tough = true, health = 100.0, group = GROUP})
		if g != null:
			main.enemies.engage(g)
	main._emit({ev = "done", text = "%s are at your %s. Put them down." % [Empire.RIVALS[raid.rival].name.capitalize(), Properties.target_name(raid.target)]})


func _clear() -> void:
	if _for_due != -1 or not raiders().is_empty():
		main.enemies.clear(GROUP)
	_for_due = -1
