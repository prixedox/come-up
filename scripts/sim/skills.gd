class_name Skills
extends SimModule
## Each player's own skills, grown by doing (plans/18-full-game-pass.md, player-skills). Every applied
## request a player made (op.player, stamped by the host) is practice for the skill it uses; enough
## practice is a level, 1..5, and each level above 1 is a small edge in that work. Block "skills":
## {profile id: {skill id: practice count}}, a skill never practised missing (count 0, level 1).
## The view carries every player's counts; each player reads their own through view_level.
##
## Where the levels act: HustlerSim.push_fence / offer / sell_parts (haggling) and sell_drug
## (dealing) through sim.op_player; Main's cook minigame (cooking), RaceJob's clock (driving),
## GalleryJob and StealthRun's sight (stealth) and the arsenal's spread (shooting) through SkillEffects.

## Skill id -> {name, perk: what each level above 1 gives, as a format string with %s for the amount}.
const LIST := {
	"driving": {name = "Driving", perk = "+%s s on the race clock"},
	"stealth": {name = "Stealth", perk = "guards see %s m less far"},
	"shooting": {name = "Shooting", perk = "%s%% tighter aim"},
	"cooking": {name = "Cooking", perk = "%s%% wider cook window"},
	"haggling": {name = "Haggling", perk = "fence walks off %s%% less, offers %s%% more"},
	"dealing": {name = "Dealing", perk = "%s%% fewer undercover buyers"},
}
## The order the phone lists them in.
const ORDER: Array[String] = ["driving", "stealth", "shooting", "cooking", "haggling", "dealing"]
const MAX_LEVEL := 5
## Practice needed for levels 1..5.
const THRESHOLDS: Array[int] = [0, 10, 30, 70, 150]
## Cooks are slow to come by, so cooking levels sooner.
const COOKING_THRESHOLDS: Array[int] = [0, 5, 15, 35, 70]
## Request name -> the skill it practises (heist_finish only counts when it went clean, see on_op).
const PRACTICE := {
	"cook": "cooking",
	"push": "haggling",
	"race_won": "driving", "contraband_drop": "driving", "export_car": "driving",
	"heist_finish": "stealth",
	"shakedown": "shooting", "raid_beaten": "shooting", "contract_done": "shooting",
	"sell_drug": "dealing",
}
## A finale this clean (0..1) or cleaner counts as stealth practice.
const CLEAN_FOR_STEALTH := 0.9

## Per level above 1:
const COOK_WINDOW_STEP := 0.06
const FENCE_WALK_STEP := 0.1
const FENCE_OFFER_STEP := 0.02
const RACE_SECONDS_STEP := 1.5
const SIGHT_METRES_STEP := 0.5
const UNDERCOVER_STEP := 0.08
const AIM_STEP := 0.08


func key() -> String:
	return "skills"


func fresh() -> Dictionary:
	return {}


func read(d: Dictionary) -> bool:
	for id: Variant in d.keys():
		var counts: Variant = d[id]
		if not (Profile.valid_id(id) and counts is Dictionary):
			return false
		var clean := {}
		for skill: Variant in counts:
			var n: Variant = counts[skill]
			if skill is String and skill in LIST and (n is int or n is float) and n > 0:
				clean[skill] = int(n)
		d[id] = clean
	return true


func on_op(sim: HustlerSim, op: Dictionary) -> void:
	var player: Variant = op.get("player")
	var skill: String = PRACTICE.get(op.get("op"), "")
	if skill == "" or not Profile.valid_id(player):
		return
	if op.op == "heist_finish" and float(op.get("clean", 0.0)) < CLEAN_FOR_STEALTH:
		return
	var block := data(sim, key())
	if not block.get(player) is Dictionary:
		block[player] = {}
	var counts: Dictionary = block[player]
	var before := level_for(skill, int(counts.get(skill, 0)))
	counts[skill] = int(counts.get(skill, 0)) + 1
	var after := level_for(skill, counts[skill])
	if after > before:
		sim.events.append({ev = "skill_up", player = player, name = str(sim.profile(player).get("name", "")),
			skill = skill, skill_name = LIST[skill].name, level = after, perk = perk(skill, after)})


func view(sim: HustlerSim) -> Dictionary:
	return data(sim, key()).duplicate(true)


## The level (1..MAX_LEVEL) `count` practice is in `skill`.
static func level_for(skill: String, count: int) -> int:
	var steps := thresholds(skill)
	var lvl := 1
	for i in steps.size():
		if count >= steps[i]:
			lvl = i + 1
	return lvl


## The practice each level of `skill` needs.
static func thresholds(skill: String) -> Array[int]:
	return COOKING_THRESHOLDS if skill == "cooking" else THRESHOLDS


## Practice player `player` has in `skill`.
static func count(sim: HustlerSim, player: String, skill: String) -> int:
	var counts: Variant = data(sim, "skills").get(player)
	return int(counts.get(skill, 0)) if counts is Dictionary else 0


## Player `player`'s level in `skill`: 1 for a player with no practice, or no player ("").
static func level(sim: HustlerSim, player: String, skill: String) -> int:
	return level_for(skill, count(sim, player, skill))


## The same from a view (Main.view, ext.skills), for presentation on any peer.
static func view_level(view: Dictionary, player: String, skill: String) -> int:
	var counts: Variant = view.get("ext", {}).get("skills", {}).get(player)
	return level_for(skill, int(counts.get(skill, 0)) if counts is Dictionary else 0)


## The practice count from a view.
static func view_count(view: Dictionary, player: String, skill: String) -> int:
	var counts: Variant = view.get("ext", {}).get("skills", {}).get(player)
	return int(counts.get(skill, 0)) if counts is Dictionary else 0


## What level `lvl` of `skill` gives, in words ("" at level 1).
static func perk(skill: String, lvl: int) -> String:
	var up := lvl - 1
	if up <= 0:
		return ""
	var format: String = LIST[skill].perk
	match skill:
		"driving":
			return format % num(RACE_SECONDS_STEP * up)
		"stealth":
			return format % num(SIGHT_METRES_STEP * up)
		"shooting":
			return format % num(AIM_STEP * up * 100.0)
		"cooking":
			return format % num(COOK_WINDOW_STEP * up * 100.0)
		"haggling":
			return format % [num(FENCE_WALK_STEP * up * 100.0), num(FENCE_OFFER_STEP * up * 100.0)]
		_:
			return format % num(UNDERCOVER_STEP * up * 100.0)


## --- Effects by level -------------------------------------------------------------------------

## How much wider the cook minigame's window is (CookMinigame's assist).
static func cook_assist(lvl: int) -> float:
	return COOK_WINDOW_STEP * (lvl - 1)


## Seconds added to the race's target time.
static func race_bonus_s(lvl: int) -> float:
	return RACE_SECONDS_STEP * (lvl - 1)


## Metres off a guard's sight.
static func sight_cut_m(lvl: int) -> float:
	return SIGHT_METRES_STEP * (lvl - 1)


## Multiplies a weapon's spread.
static func aim_mult(lvl: int) -> float:
	return 1.0 - AIM_STEP * (lvl - 1)


## Multiplies the fence's walk-off chance for the player making the request.
static func walk_mult(sim: HustlerSim) -> float:
	return 1.0 - FENCE_WALK_STEP * (level(sim, sim.op_player, "haggling") - 1)


## Multiplies what the fence pays the player making the request.
static func offer_mult(sim: HustlerSim) -> float:
	return 1.0 + FENCE_OFFER_STEP * (level(sim, sim.op_player, "haggling") - 1)


## Multiplies the undercover chance of a hand-to-hand sale by the player making the request.
static func undercover_mult(sim: HustlerSim) -> float:
	return 1.0 - UNDERCOVER_STEP * (level(sim, sim.op_player, "dealing") - 1)


## A number without a trailing ".0".
static func num(v: float) -> String:
	return str(snappedf(v, 0.1)).trim_suffix(".0")
