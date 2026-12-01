class_name Inbox
extends RefCounted
## The phone's saved inbox (HustlerState.inbox): every simulation event the host put into words, as
## {minute, sender, text}, oldest first, the last CAP kept. Main fills it in _show_sim_events through
## Main._log; the view carries it to every player and the phone's Messages app shows it by sender.

## Messages kept in the save and the view.
const CAP := 60
## Who a message can be from; anything else is word on the street.
const SENDERS: Array[String] = ["Fixer", "Shark", "Ruth", "Kovac", "Dorn", "Tip", "Street"]
## Events whose sender the event itself names, by event name.
const EVENT_SENDERS := {
	"job_paid": "Fixer", "job_failed": "Fixer", "candidates": "Fixer", "investigation": "Fixer",
	"installment_soon": "Shark", "shark_collected": "Shark",
	"contraband_paid": "Dorn", "contraband_seized": "Dorn", "contraband_late": "Dorn",
}
## Events too small to keep (a part off a car comes every few seconds while stripping).
const SKIPPED: Array[String] = ["part_off"]


## Adds a message from `sender` at the state's minute, dropping the oldest past CAP.
static func add(state: HustlerState, sender: String, text: String) -> void:
	if text == "":
		return
	state.inbox.append({minute = state.minute, sender = sender if sender in SENDERS else "Street", text = text})
	while state.inbox.size() > CAP:
		state.inbox.pop_front()


## Whether the text event `e` became goes into the inbox.
static func keeps(e: Dictionary) -> bool:
	return not String(e.get("ev", "")) in SKIPPED


## Who event `e`, shown as `text`, is from: the story contact it names, its own sender, the name a
## "Fixer: ..." line starts with, else the street.
static func sender_of(e: Dictionary, text: String) -> String:
	if e.get("ev") == "story_done" and e.get("contact") is String and e.contact in Story.CONTACTS:
		return Story.name_of(e.contact)
	if EVENT_SENDERS.has(e.get("ev")):
		return EVENT_SENDERS[e.ev]
	var head := text.get_slice(":", 0) if text.contains(":") else ""
	return head if head in SENDERS else "Street"


## A save's inbox, keeping only well-formed messages (an old save has none: []).
static func read(saved: Variant) -> Array:
	var out := []
	if not saved is Array:
		return out
	for m: Variant in saved:
		if m is Dictionary and (m.get("minute") is float or m.get("minute") is int) and m.get("sender") is String \
				and m.get("text") is String:
			out.append({minute = int(m.minute), sender = m.sender if m.sender in SENDERS else "Street", text = m.text})
	return out.slice(maxi(0, out.size() - CAP))
