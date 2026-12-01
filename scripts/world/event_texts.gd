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
	"recipe_named": "Recipe kept: {name}, {product_name} with {mixes_text} ({traits_text}).",
	"recipe_mixed": "{name}: {units} {product_name} mixed for ${cost}. It hits {traits_text}.",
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
