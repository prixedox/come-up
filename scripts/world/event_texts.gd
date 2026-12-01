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
	"lieutenant_marked": "Word's out at the payphone: the next contract is on {name}, a lieutenant of {rival_name}.",
	"lieutenant_contract": "The contract's on {name}, a lieutenant of {rival_name}, in {district_name}. Pays ${pay}.",
	"lieutenant_slipped": "{name} of {rival_name} slipped the contract. Mark another (Tab: Rivals).",
	"lieutenant_down": "{name} of {rival_name} is dead. {left} lieutenants left.",
	"boss_exposed": "With his lieutenants gone, {boss} of {rival_name} is holed up at {front}. Go in and finish it (F there).",
	"stash_hit": "The stash house of {rival_name} in {district_name} is cleaned out: {units} {product_name} at {quality}% quality are yours. They'll want it back.",
	"boss_down": "{boss} is dead, and ${take} from his pockets is yours.",
	"rival_broken": "It's over for {rival_name}: their corners empty, their men scatter. Someone will fill the gap by day {day}.",
	"rival_rises": "A new outfit has moved into {district_name}: {rival_name}, run by {boss}. Word is {style_text}.",
}
## ev name -> UI sound cue played with the line (Sfx.ui), for the events that want one.
const CUES := {
	"boss_down": "sting_won",
	"rival_broken": "sting_won",
	"stash_hit": "sting_won",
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
