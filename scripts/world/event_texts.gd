class_name EventTexts
extends RefCounted
## What a simulation event reads as on every player's screen, for systems with no world job of their
## own: one line per event name, a format string whose {key} placeholders are filled from the event
## (String.format). Main._show_sim_events asks the registered world jobs first, then this.

## ev name -> format string. Later systems add their lines here.
const LIST := {
	"heist_planned": "{heist_name}: planned {approach}.{mods_text}",
	"heist_hardened": "{heist_name}: word is they've tightened up after the last time. More to take, less heat they'll stand.",
	"heist_eased": "{heist_name}: they've let their guard down a little.",
	"crew_bolted": "{name} lost their nerve and ran before the job ({heist_name}). No cut for them.",
	"skill_up": "{name} got better at {skill_name}: level {level}, {perk}.",
	"customer_order": "{name}: can you bring {units} {product_name} to the drop by {by}? (Tab: Customers)",
	"customer_missed": "{name} waited at the drop for {units} {product_name} and gave up. Trust is slipping.",
	"customer_lost": "{name} has found someone else to buy from. A regular lost.",
	"customer_referral": "{by_name} put you onto {name}, who wants {fav_name}: they're at the Hangout in {district_name}.",
	"customer_assigned": "{name} buys from {crew_name} on the {district_name} corner now. The corner sells faster.",
	"customer_unassigned": "{name} has no dealer on the corner now: they'll call you when they want more.",
	# CaseFile: the task force and the tax office.
	"case_step": "Task force (case {step}/100): {what}",
	"case_witness": "Task force (case {step}/100): {what} They testify on day {due_day}: lean on them at their door in the Suburbs, or pay them off (${price}, phone: City).",
	"case_indictment": "INDICTED. The task force has enough on you: the trial is on day {due_day}. Pay the lawyer ${price} clean (phone: City), or break into the precinct's records room by night and lose the file.",
	"case_convicted": "The trial went against you: they took ${cash} dirty, {units} units of product, and sealed the garage till day {until_day}. The case drops to {case}.",
	"case_defended": "Your lawyer took the case apart in court: the indictment's gone. The task force keeps digging (case {case}).",
	"case_evidence_lost": "The records room is one file lighter. The indictment falls apart (case {case}).",
	"case_witness_paid": "The witness took ${paid} and left town (case {case}).",
	"case_witness_silenced": "The witness has forgotten everything they saw (case {case}).",
	"case_witness_spoke": "The witness talked to the task force: case +{gain} ({case}/100).",
	"case_paper": "The books don't add up: ${overflow} spent clean this week that no front explains. Paper trail {paper}/100.",
	"case_audit": "AUDIT: the tax office went through your books. {what} The paper trail drops to 30.",
	"case_unfrozen": "The {name}'s accounts are unfrozen: the fronts wash in full again.",
	"case_retained": "{who_name} is on retainer till day {until_day} (${price} clean).",
	"case_lapsed": "{who_name}'s retainer has run out (phone: City to renew).",
	"wiretap_seized": "The wire caught that deal: ${value} of {product_name} seized, nothing paid.",
	"lieutenant_marked": "Word's out at the payphone: the next contract is on {name}, a lieutenant of {rival_name}.",
	"lieutenant_contract": "The contract's on {name}, a lieutenant of {rival_name}, in {district_name}. Pays ${pay}.",
	"lieutenant_slipped": "{name} of {rival_name} slipped the contract. Mark another (Tab: Rivals).",
	"lieutenant_down": "{name} of {rival_name} is dead. {left} lieutenants left.",
	"boss_exposed": "With his lieutenants gone, {boss} of {rival_name} is holed up at {front}. Go in and finish it (F there).",
	"stash_hit": "The stash house of {rival_name} in {district_name} is cleaned out: {units} {product_name} at {quality}% quality are yours. They'll want it back.",
	"boss_down": "{boss} is dead, and ${take} from his pockets is yours.",
	"rival_broken": "It's over for {rival_name}: their corners empty, their men scatter. Someone will fill the gap by day {day}.",
	"rival_rises": "A new outfit has moved into {district_name}: {rival_name}, run by {boss}. Word is {style_text}.",
	"turf_contested": "{rival_name} are moving on your corner in {district_name}. Hold it: be at {dealer}'s corner by {by} (the red beacon).",
	"turf_war": "War with {rival_name} for {district_name}: their men are coming out of {front}. Stand your ground till {by}.",
	"turf_won": "{rival_name} are beaten back in {district_name}: {outcome}",
	"turf_lost": "{rival_name} won in {district_name}: {outcome}",
	"arms_bought": "{name} in the van for ${price}. A buyer waits at a kerb in {district_name} till {by}: ${pay} if it gets there (T tracks him).",
	"arms_sold": "The buyer in {district_name} took the {what}: ${pay}.{rival_text}",
	"arms_expired": "Too late: the buyer in {district_name} stopped waiting. Nobody else wants a hot {what}: it's a loss.",
	"arms_lost": "The buyer in {district_name} is dead, and the deal with him. The {what} is a loss.",
	"snitch_start": "Shark: my cop says someone close to you is talking to the task force. Three names keep coming up: {names}. They're out after dark, 20:00 to 23:00: tail one and see where they go (Tab: Jobs).",
	"snitch_clue": "Shark: the street says the rat {a}, and that the rat {b}. One of those is wrong.",
	"snitch_tail_rat": "{name} got into an unmarked car with a man in a cheap suit. That's your rat. F on them: silence, pay or frame (G).",
	"snitch_tail_clear": "{name} went about their night and met nobody. Not the rat.",
	"snitch_relapse": "Shark: {name} is talking again. Your money bought you a week.",
	"snitch_quiet": "Shark: the task force has gone quiet. Whoever was talking has nothing new to tell them, for now.",
	"snitch_gone": "{name} is gone from the crew, and whatever they told the task force went with them.",
	"scapegoat_taken": "Shark: {name} takes the fall. Heat -{heat} everywhere, and the crew won't forget whose name you gave.",
	# Protection (Protection, CollectJob).
	"protect_paid": "{payer} handed over ${amount} for the week. {left} shops in {district_name} still to see.",
	"protect_refused": "{payer} won't pay this week. Keep a gun on them to change their mind, or let it go (G).",
	"protect_forced": "{payer} paid ${amount} with a gun in their face. {district_name} noticed: goodwill there is {goodwill}.",
	"protect_forgiven": "You let {payer} off this week. {district_name} remembers it: goodwill there is {goodwill}.",
	"protect_slipped": "Nobody finished the protection round in {district_name}: {left} shops let it slide. Takings there are down a quarter till day {until_day}.",
	"protect_lt": "{lieutenant} did the protection round in {district_name} for you: ${take} after their cut.",
	# Loans (Protection, CollectJob).
	"loan_made": "Lent ${amount} to {name}. ${owed} back by day {due_day}.",
	"loan_paid": "{name} paid back the ${owed}, on time.",
	"loan_default": "{name} didn't pay the ${owed}. They're lying low in {district_name} till day {until_day}: find them (red beacon) and make them pay.",
	"loan_collected": "{name} found the ${owed} once they saw the gun.",
	"loan_written_off": "{name} skipped town with your ${amount}. Word gets round you can be stiffed.",
	"loan_dead": "{name} won't be paying anyone now. ${amount} gone, and the street says you're bad for business.",
	"recipe_named": "Recipe kept: {name}, {product_name} with {mixes_text} ({traits_text}).",
	"recipe_mixed": "{name}: {units} {product_name} mixed for ${cost}. It hits {traits_text}.",
}
## ev name -> UI sound cue played with the line (Sfx.ui), for the events that want one.
const CUES := {
	"case_indictment": "sting_caught",
	"case_convicted": "sting_caught",
	"case_audit": "sting_caught",
	"boss_down": "sting_won",
	"rival_broken": "sting_won",
	"stash_hit": "sting_won",
	"turf_contested": "sting_threat",
	"turf_war": "sting_threat",
	"turf_won": "sting_won",
	"turf_lost": "sting_caught",
}


## The line for event `e`, or "" when no entry is listed for its ev.
static func text(e: Dictionary) -> String:
	var format: String = LIST.get(e.get("ev", ""), "")
	if format == "":
		return ""
	return format.format(e)


## The sound cue for event `e`, or "" for none.
static func cue(e: Dictionary) -> String:
	return CUES.get(e.get("ev", ""), "")
