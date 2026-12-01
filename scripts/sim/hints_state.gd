class_name HintsState
extends SimModule
## Which first-hour tips the crew has seen (plans/18-full-game-pass.md, onboarding), per save so co-op
## players share the progress: a tip one player was shown is never shown to another. Hints (the
## presentation side) watches the view for each tip's trigger and sends hint_seen {id} when it shows
## one; the host keeps it and puts the tip in the phone's inbox from "Tip".
## Block "hints": {seen: [tip ids, in the order they were seen]}.

## Each tip, by id, in the words the player reads. Hints.triggered says when each comes up.
const TEXTS := {
	"locked_car": "E picks a parked car's lock. Every car you take makes you quicker at it.",
	"stolen_car": "Strip it in the garage (F at the car, a part at a time) or give it a new VIN (G) and sell it whole at the dealer.",
	"part_off": "The fence buys your parts: F asks for an offer, G pushes for more, but push too hard and he shuts up shop.",
	"heat": "Heat fades by the day. Lie low, or bribe the shark's cop (G at the shark, once a day).",
	"wanted": "The police are after you. Get out of their sight and keep moving till the stars go.",
	"night": "Night falls. Rent a room at the motel and sleep there (F) to skip to the morning.",
	"fake_cash": "Fresh fake cash. The fence takes it with your parts; a better print sells for more.",
	"flat": "The flat grows and cooks: F tends the plants, G picks a cook, H cooks it. F by people in the street to deal.",
	"crew_hire": "Your crew works while you don't. C away from the fixer gives them their next task; Tab, Crew shows them all.",
	"heist_ready": "A heist is ready to go: Tab, Jobs says which. Bring a gun and a fast car.",
	"contract": "A contract: the mark is under the red beacon. Do it before the time runs out (Tab, Jobs).",
	"raid_coming": "Rivals are coming for one of your places. Be there, armed, before they arrive, or lose what's there.",
	"territory": "A district is yours. Rivals will push to take it back: keep your dealers there and the money coming.",
	"rank_up": "Your street rep went up. New ranks open more crew, better guns and bigger jobs (Tab, City).",
}


func key() -> String:
	return "hints"


func fresh() -> Dictionary:
	return {seen = []}


func read(d: Dictionary) -> bool:
	var saved: Variant = d.get("seen", [])
	if not saved is Array:
		return false
	var seen := []
	for id: Variant in saved:
		if id is String and id in TEXTS and not id in seen:
			seen.append(id)
	d.seen = seen
	return true


func ops() -> Array[String]:
	return ["hint_seen"]


func apply(sim: HustlerSim, _name: String, op: Dictionary) -> String:
	var id: Variant = op.get("id")
	if not (id is String and id in TEXTS):
		return "no tip called %s" % str(id)
	var seen: Array = SimModule.data(sim, key()).seen
	# Two players can meet the same trigger in the same second: the second one changes nothing.
	if id in seen:
		return ""
	seen.append(id)
	Inbox.add(sim.state, "Tip", TEXTS[id])
	return ""


func view(sim: HustlerSim) -> Dictionary:
	return {seen = (SimModule.data(sim, key()).seen as Array).duplicate()}


## Whether tip `id` was seen, by the view's ext block (every player has it).
static func seen_in(view: Dictionary, id: String) -> bool:
	var block: Variant = view.get("ext", {}).get("hints", {})
	return block is Dictionary and id in block.get("seen", [])
