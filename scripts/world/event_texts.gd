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
