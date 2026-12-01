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
	"snitch_start": "Shark: my cop says someone close to you is talking to the task force. Three names keep coming up: {names}. They're out after dark, 20:00 to 23:00: tail one and see where they go (Tab: Jobs).",
	"snitch_clue": "Shark: the street says the rat {a}, and that the rat {b}. One of those is wrong.",
	"snitch_tail_rat": "{name} got into an unmarked car with a man in a cheap suit. That's your rat. F on them: silence, pay or frame (G).",
	"snitch_tail_clear": "{name} went about their night and met nobody. Not the rat.",
	"snitch_relapse": "Shark: {name} is talking again. Your money bought you a week.",
	"snitch_quiet": "Shark: the task force has gone quiet. Whoever was talking has nothing new to tell them, for now.",
	"snitch_gone": "{name} is gone from the crew, and whatever they told the task force went with them.",
	"scapegoat_taken": "Shark: {name} takes the fall. Heat -{heat} everywhere, and the crew won't forget whose name you gave.",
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
