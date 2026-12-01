class_name BankJob
extends Node
## The bank (milestone 11.7), the big one. Preps, in order: "inside_man" and "thermal_drill", both
## bought at the bank by day, then a getaway car by the garage (Main). Finale, in opening hours:
## F at the bank starts the vault drill. The police come at once (two stars) and keep coming;
## stay at the vault VAULT_S, faster with every player beside you (in co-op the crew splits the
## roles: one drills, the rest hold the door). Leaving before it's through gets nothing.

const VAULT_S := 60.0
## Opening hours, game minutes of the day.
const OPENS := 9 * 60
const CLOSES := 17 * 60

var main: Main
## Seconds of drilling left, or -1.
var vault_s := -1.0


func setup(game: Main) -> void:
	main = game
	name = "BankJob"


static func is_open(minute: int) -> bool:
	var m := minute % HustlerConfig.MINUTES_PER_DAY
	return m >= OPENS and m < CLOSES


func at_bank() -> bool:
	return Main._flat(main.player.global_position, main.places.bank) <= Places.REACH


func drilling() -> bool:
	return vault_s >= 0.0


func act() -> void:
	var next: String = main.view.get("heist_next", {}).get("bank", "")
	if not is_open(main.view.minute):
		main._say("The bank's shut. It opens at 09:00.")
		return
	if next in ["inside_man", "thermal_drill"]:
		Net.request_op({op = "heist_prep", heist = "bank", prep = next})
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("bank", "")
	if blocker != "":
		main._say(blocker)
		return
	if drilling():
		return
	vault_s = VAULT_S * HeistRoles.timer_mult(main.view)
	HeistRoles.spawn_ally(main, main.view, "bank")
	Sfx.at(CrimeSounds.ALARM, main.player.global_position)
	if main.wanted != null:
		# Two stars: the most the engine's police have.
		main.wanted.report(Wanted.Crime.ASSAULT_OFFICER)
	main._say("Everybody down! The drill's on the vault: hold the bank for %d s. More of you, faster." % roundi(vault_s))


func prompt() -> String:
	var next: String = main.view.get("heist_next", {}).get("bank", "")
	if next in ["inside_man", "thermal_drill"]:
		return "F  %s ($%d, by day)" % [Heists.PREPS[next].name, Heists.PREPS[next].price]
	return "Vault: %d s" % ceili(vault_s) if drilling() else "F  Hit the bank"


## How many players stand in the bank, this one included: each speeds the drill.
func crew_inside() -> int:
	var count := 1
	for peer: int in main.puppets:
		if Main._flat(main.puppets[peer].body.global_position, main.places.bank) <= Places.REACH * 3.0:
			count += 1
	return count


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or not drilling():
		return
	if not at_bank():
		vault_s = -1.0
		main._say("You left the vault with the drill still in it. Nothing.")
		return
	vault_s -= delta * crew_inside()
	if vault_s <= 0.0:
		vault_s = -1.0
		Net.request_op({op = "heist_finish", heist = "bank", clean = 1.0})
