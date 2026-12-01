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
	"turf_contested": "{rival_name} are moving on your corner in {district_name}. Hold it: be at {dealer}'s corner by {by} (the red beacon).",
	"turf_war": "War with {rival_name} for {district_name}: their men are coming out of {front}. Stand your ground till {by}.",
	"turf_won": "{rival_name} are beaten back in {district_name}: {outcome}",
	"turf_lost": "{rival_name} won in {district_name}: {outcome}",
}
## ev name -> UI sound cue played with the line (Sfx.ui), for the events that want one.
const CUES := {"turf_contested": "sting_threat", "turf_war": "sting_threat", "turf_won": "sting_won", "turf_lost": "sting_caught"}


## The line for event `e`, or "" when no entry is listed for its ev.
static func text(e: Dictionary) -> String:
	var format: String = LIST.get(e.get("ev", ""), "")
	if format == "":
		return ""
	return format.format(e)


## The sound cue for event `e`, or "" for none.
static func cue(e: Dictionary) -> String:
	return CUES.get(e.get("ev", ""), "")
