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
