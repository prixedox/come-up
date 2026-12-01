class_name Rep
extends RefCounted
## Street rep (plans/18-full-game-pass.md, street-rep): one number, HustlerState.rep, that the whole
## crew builds by earning and by doing the jobs the street talks about, and loses by getting caught.
## It climbs a ladder of ten ranks; ranks unlock bigger guns, more crew, halo and the big scores.
## Static only: HustlerOps.apply calls on_op around every applied request, HustlerSim calls lose()
## for what goes wrong on the clock, and the gates ask allows()/needs().

## Rep needed -> the title the street knows the crew by, lowest first. Ranks are indices 0-9.
const RANKS := {
	0: "Nobody", 100: "Lookout", 300: "Runner", 700: "Hustler", 1500: "Earner",
	3000: "Fixer's pick", 6000: "Shot caller", 12000: "Underboss", 24000: "Boss", 50000: "Kingpin",
}
## Rank -> what it opens, checked through allows().
const UNLOCKS := {
	2: ["crew_slot_2"],
	3: ["weapons_tier_2"],
	4: ["crew_slot_3", "halo"],
	5: ["weapons_tier_3"],
	6: ["lmg", "crew_slot_4"],
	7: ["tier2_heists"],
}
## How a rank-up names each unlock.
const UNLOCK_NAMES := {
	"crew_slot_2": "room for a second worker at the fixer",
	"weapons_tier_2": "SMGs and shotguns at the gun dealer",
	"crew_slot_3": "room for a third worker",
	"halo": "halo at the bench",
	"weapons_tier_3": "rifles and the sniper at the gun dealer",
	"lmg": "the light machine gun",
	"crew_slot_4": "room for a fourth worker",
	"tier2_heists": "the big scores",
}
## Gun dealer ids that need an unlock; any other weapon is for anyone.
const WEAPON_UNLOCKS := {
	"shotgun": "weapons_tier_2", "pump_shotgun": "weapons_tier_2", "double_barrel": "weapons_tier_2",
	"vosa": "weapons_tier_2", "compact_smg": "weapons_tier_2", "grenade": "weapons_tier_2",
	"samopal": "weapons_tier_3", "carbine": "weapons_tier_3", "bolt_rifle": "weapons_tier_3", "sniper": "weapons_tier_3",
	"lmg": "lmg",
}

## Money earned (any racket, HustlerState.earned) per point of rep.
const PER_EARNED := 100
## A heist finale: a flat amount plus a point per this much of the take.
const HEIST_BASE := 40
const HEIST_PER_TAKE := 250
## A story mission: this times (the mission's index + 1).
const STORY_STEP := 25
## Applied requests the street hears about (negative: lost).
const OPS := {
	"shakedown": 30, "raid_beaten": 60, "contract_done": 50, "race_won": 20, "contraband_drop": 10,
	"busted": -50, "hospital": -20,
}
## What goes wrong, by event: lost.
const LOSSES := {"job_failed": -10, "contraband_seized": -10}


## The rank (0-9) `rep` points reach.
static func rank_at(rep: int) -> int:
	var out := 0
	var i := 0
	for at: int in RANKS:
		if rep >= at:
			out = i
		i += 1
	return out


static func rank(sim: HustlerSim) -> int:
	return rank_at(sim.state.rep)


static func title_of(r: int) -> String:
	return RANKS.values()[clampi(r, 0, RANKS.size() - 1)]


static func title(sim: HustlerSim) -> String:
	return title_of(rank(sim))


## Rep the next rank needs, or -1 at the top.
static func next_at(sim: HustlerSim) -> int:
	var r := rank(sim) + 1
	return RANKS.keys()[r] if r < RANKS.size() else -1


## The rank that opens `key`, or -1 when no rank does.
static func unlock_rank(key: String) -> int:
	for r: int in UNLOCKS:
		if key in UNLOCKS[r]:
			return r
	return -1


## Whether the crew's rank has opened `key` (an UNLOCKS entry). An unknown key is a bug: refused.
static func allows(sim: HustlerSim, key: String) -> bool:
	var r := unlock_rank(key)
	if r < 0:
		push_error("Rep.allows: no rank unlocks %s." % key)
		return false
	return rank(sim) >= r


## Why the crew can't yet do what needs rank `r`, or "".
static func needs(sim: HustlerSim, r: int) -> String:
	return "" if rank(sim) >= r else "You need to be known as %s first." % _with_article(title_of(r))


## needs() for the rank that opens `key`.
static func needs_key(sim: HustlerSim, key: String) -> String:
	return needs(sim, maxi(0, unlock_rank(key)))


## The rank the gun dealer sells weapon `id` at (0: to anyone).
static func weapon_rank(id: String) -> int:
	return maxi(0, unlock_rank(WEAPON_UNLOCKS.get(id, "")))


## How many workers the crew's rank lets it run.
static func crew_slots(sim: HustlerSim) -> int:
	var out := 1
	for r: int in UNLOCKS:
		if r > rank(sim):
			continue
		for key: String in UNLOCKS[r]:
			if key.begins_with("crew_slot_"):
				out = maxi(out, key.get_slice("_", 2).to_int())
	return out


## Why buy_crew_slot can't add the next worker yet (the crew's rank already caps it).
static func crew_slot_needs(sim: HustlerSim) -> String:
	var r := unlock_rank("crew_slot_%d" % (sim.state.crew_slots + 1))
	return "No name on the street runs that many people." if r < 0 else needs(sim, r)


## Taken by HustlerOps.apply before a request is applied, for on_op to compare against.
static func before(sim: HustlerSim) -> Dictionary:
	return {earned = _earned(sim), events = sim.events.size()}


## A request `op` was applied; `was` is what before() took. Adds what the street heard about it.
static func on_op(sim: HustlerSim, op: Dictionary, was: Dictionary) -> void:
	var gain := _earned(sim) / PER_EARNED - int(was.earned) / PER_EARNED
	var seized := false
	for i in range(mini(int(was.events), sim.events.size()), sim.events.size()):
		var e: Dictionary = sim.events[i]
		match e.ev:
			"heist_done":
				gain += HEIST_BASE + int(e.take) / HEIST_PER_TAKE
			"story_done":
				# story_event has already moved the contact past the mission just done.
				gain += STORY_STEP * maxi(1, sim.state.story.get(e.contact, {index = 1}).index)
			"contraband_seized":
				seized = true
				gain += LOSSES["contraband_seized"]
	var name: String = op.get("op", "")
	if not (seized and name == "contraband_drop"):
		gain += OPS.get(name, 0)
	add(sim, gain)


## Something went wrong away from any request (an LOSSES key): rep lost.
static func lose(sim: HustlerSim, what: String) -> void:
	add(sim, LOSSES.get(what, 0))


## `amount` rep (negative: lost, never below 0); a new rank tells the street.
static func add(sim: HustlerSim, amount: int) -> void:
	if amount == 0:
		return
	var was := rank(sim)
	sim.state.rep = maxi(0, sim.state.rep + amount)
	var now := rank(sim)
	if now > was:
		sim.events.append({ev = "rank_up", rank = now, title = title_of(now)})


## The message for a rank_up event: the new title and what it opened.
static func rank_up_text(e: Dictionary) -> String:
	var text := "Word on the street: you're %s now." % _with_article(e.title)
	var opened: Array = UNLOCKS.get(int(e.rank), []).map(func(key: String) -> String: return UNLOCK_NAMES[key])
	if not opened.is_empty():
		text += " Open to you: %s." % ", ".join(opened)
	return text


## The HUD's rep line from the view: "Runner 412/700", or just the rep at the top.
static func hud_line(view: Dictionary) -> String:
	var next := int(view.get("next_at", -1))
	return "%s %d%s" % [view.get("rank_title", title_of(0)), int(view.get("rep", 0)), "/%d" % next if next >= 0 else ""]


## The gun dealer's note on a weapon the crew isn't known enough for yet, or "".
static func dealer_note(id: String, view: Dictionary) -> String:
	var r := weapon_rank(id)
	return "" if int(view.get("rank", 0)) >= r else " He only sells that to %s." % _with_article(title_of(r))


static func _earned(sim: HustlerSim) -> int:
	var out := 0
	for racket: String in sim.state.earned:
		out += int(sim.state.earned[racket])
	return out


static func _with_article(t: String) -> String:
	return ("an %s" if t[0].to_lower() in "aeiou" else "a %s") % t
