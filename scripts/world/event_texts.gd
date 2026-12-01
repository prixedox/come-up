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
	"arms_bought": "{name} in the van for ${price}. A buyer waits at a kerb in {district_name} till {by}: ${pay} if it gets there (T tracks him).",
	"arms_sold": "The buyer in {district_name} took the {what}: ${pay}.{rival_text}",
	"arms_expired": "Too late: the buyer in {district_name} stopped waiting. Nobody else wants a hot {what}: it's a loss.",
	"arms_lost": "The buyer in {district_name} is dead, and the deal with him. The {what} is a loss.",
}
## ev name -> UI sound cue played with the line (Sfx.ui), for the events that want one.
const CUES := {}


## The line for event `e`, or "" when no entry is listed for its ev.
static func text(e: Dictionary) -> String:
	var format: String = LIST.get(e.get("ev", ""), "")
	if format == "":
		return ""
	return format.format(e)


## The sound cue for event `e`, or "" for none.
static func cue(e: Dictionary) -> String:
	return CUES.get(e.get("ev", ""), "")
