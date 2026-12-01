class_name SkillEffects
extends RefCounted
## The player skills (Skills) as presentation feels them, on every peer, read from the synced view:
## this player's level in a skill, the stealth of the crew on a quiet job, a steadier aim for a better
## shot, and the phone's Me app listing the skills with bars.

## Characters in a phone bar.
const BAR := 12

## The arsenal's spread was last set for this "<shooting level>:<weapons held>".
static var _aim_key := ""


## This player's level (1..Skills.MAX_LEVEL) in `skill`.
static func my_level(main: Main, skill: String) -> int:
	if main == null:
		return 1
	return Skills.view_level(main.view, main.my_profile_id, skill)


## Multiplies a stealth job's sight: a guard's reach less Skills.sight_cut_m for the least practised
## player in the game (one loud partner is enough to be seen), StealthGuard.SIGHT being the reach it cuts.
static func crew_sight_mult(main: Main) -> float:
	if main == null:
		return 1.0
	var lvl := my_level(main, "stealth")
	for id: Variant in main.view.get("players", {}):
		lvl = mini(lvl, Skills.view_level(main.view, str(id), "stealth"))
	return maxf(0.1, (StealthGuard.SIGHT - Skills.sight_cut_m(lvl)) / StealthGuard.SIGHT)


## Scales every held gun's spread by this player's shooting level (Skills.aim_mult), from each
## weapon's own spec, so it never compounds. Cheap to call on every view: it only acts on a change.
static func steady_aim(main: Main) -> void:
	if main == null or main.arsenal == null:
		return
	var lvl := my_level(main, "shooting")
	var key := "%d:%d" % [lvl, main.arsenal.states.size()]
	if key == _aim_key:
		return
	_aim_key = key
	var mult := Skills.aim_mult(lvl)
	for id: StringName in main.arsenal.states:
		var spec: Dictionary = main.arsenal.states[id].spec
		if not spec.has("spread_aim"):
			continue
		var base := WeaponSpecs.get_spec(id)
		spec.spread_aim = float(base.spread_aim) * mult
		spec.spread_move = float(base.spread_move) * mult


## The phone's Me app: this player's name and every skill with its level, a bar to the next level
## and what it gives now.
static func phone_rows(view: Dictionary) -> Array:
	var me := Net.my_id
	var rows: Array = [{text = "%s  (%s)" % [str(view.get("players", {}).get(me, "You")), str(view.get("rank_title", ""))],
		colour = Phone.COLOUR_HEAD}]
	for skill in Skills.ORDER:
		var n := Skills.view_count(view, me, skill)
		var lvl := Skills.level_for(skill, n)
		var steps := Skills.thresholds(skill)
		var line := "%-9s lvl %d  " % [Skills.LIST[skill].name, lvl]
		if lvl >= Skills.MAX_LEVEL:
			line += "[%s]  mastered" % "#".repeat(BAR)
		else:
			var from := steps[lvl - 1]
			var to := steps[lvl]
			line += "[%s]  %d/%d" % [bar(float(n - from) / float(to - from)), n, to]
		rows.append({text = line})
		var perk := Skills.perk(skill, lvl)
		rows.append({text = "    %s" % (perk if perk != "" else "Practice: " + practice_of(skill)), colour = Phone.COLOUR_DIM})
	return rows


## What practises `skill`, in words.
static func practice_of(skill: String) -> String:
	match skill:
		"driving":
			return "win races, drop Dorn's crates, export cars."
		"stealth":
			return "pull a heist off clean."
		"shooting":
			return "shake down rivals, beat raids, finish contracts."
		"cooking":
			return "cook at the flat."
		"haggling":
			return "push the fence for more."
		_:
			return "sell hand to hand."


## A text bar filled to `fill` (0..1).
static func bar(fill: float) -> String:
	var n := clampi(roundi(clampf(fill, 0.0, 1.0) * BAR), 0, BAR)
	return "#".repeat(n) + "-".repeat(BAR - n)
