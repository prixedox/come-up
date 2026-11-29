class_name JewelJob
extends Node
## The jeweller's smash and grab (milestone 11.4). Prep "casing": spend CASING_S near the window
## without a gun out or the police after you. Prep "getaway_car" is the van's (Main). Finale: F at
## the window sets off the alarm (police on the way) and each F smashes the next case, one per
## SMASH_S, until every case is empty, GRAB_S runs out or the player leaves; the take is the share
## of the cases emptied.

const CASES := 6
const CASING_S := 30.0
const CASING_REACH := 8.0
const SMASH_S := 1.2
const GRAB_S := 40.0
## The glass is back once nobody's been this near for a while.
const RESTOCK_AWAY := 60.0
const CASES_NODE := "JewelCases"

var main: Main
var casing_s := 0.0
## Seconds left before the police arrive, or -1 when no grab is on.
var grab_s := -1.0
var smashed := 0
var _since_smash := 0.0
var _case_root: Node3D


func setup(game: Main) -> void:
	main = game
	name = "JewelJob"


func at_window() -> bool:
	return _flat(main.player.global_position, main.places.jewels) <= Places.REACH


func robbing() -> bool:
	return grab_s >= 0.0


## F at the window: smash the next case, or start the grab when the job is ready.
func act() -> void:
	if robbing():
		_smash()
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("jewels", "")
	if blocker != "":
		main._say(blocker)
		return
	grab_s = GRAB_S
	smashed = 0
	_since_smash = SMASH_S
	Sfx.at(CrimeSounds.ALARM, main.player.global_position)
	if main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
	main._say("The alarm's screaming. Smash the cases (F, F, F): %d s till the police." % roundi(GRAB_S))
	_smash()


func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	if robbing():
		grab_s -= delta
		_since_smash += delta
		if not at_window() or grab_s <= 0.0:
			_finish()
		return
	if main.view.get("heist_next", {}).get("jewels", "") == "casing":
		_case(delta)
	if _flat(main.player.global_position, main.places.jewels) > RESTOCK_AWAY:
		_show_cases()


func _case(delta: float) -> void:
	if _flat(main.player.global_position, main.places.jewels) > CASING_REACH:
		return
	if main.arsenal.aiming or (main.wanted != null and main.wanted.stars > 0):
		if casing_s > 0.0:
			main._say("Not with a gun out and the street watching: the jeweller's staff look twice. Start over.")
		casing_s = 0.0
		return
	casing_s += delta
	if casing_s >= CASING_S:
		casing_s = 0.0
		main._say("Cased: two cameras, six cases, and the glass isn't the good kind.")
		Net.request_op({op = "heist_prep", heist = "jewels", prep = "casing"})


func _smash() -> void:
	if _since_smash < SMASH_S or smashed >= CASES:
		return
	_since_smash = 0.0
	smashed += 1
	Sfx.at(&"glass_break", main.player.global_position + Vector3(0, 1, 0))
	var cases := _cases()
	if cases != null and smashed <= cases.get_child_count():
		cases.get_child(smashed - 1).visible = false
	if smashed >= CASES:
		_finish()


func _finish() -> void:
	grab_s = -1.0
	if smashed == 0:
		main._say("You ran with nothing.")
		return
	Net.request_op({op = "heist_finish", heist = "jewels", clean = float(smashed) / CASES})


# shortcut: the glass is per player, so co-op partners don't see each other's smashed cases; send
# it in the view if that matters in playtests.
func _show_cases() -> void:
	var cases := _cases()
	if cases != null:
		for c: Node3D in cases.get_children():
			c.visible = true


func _cases() -> Node3D:
	if _case_root == null:
		_case_root = main.find_child(CASES_NODE, true, false) as Node3D
	return _case_root


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
