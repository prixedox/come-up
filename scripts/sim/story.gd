class_name Story
extends RefCounted
## Story contacts and their mission chains (milestone 16, plans/16-missions.md). A contact calls once
## `met` holds for the save; their missions come one at a time. A mission is done by requests the player
## makes anyway: `op` (a HustlerOps name) whose fields match `when`, `count` times (for sell_drug, units
## sold count). Done, it pays `pay` and the next one comes up. A mission with `heist` unlocks that heist:
## until the chain reaches it, the heist is shut (HustlerSim.heist_blocker).
##   met: "has_flat", "armed" or "docks" (Kovac's warehouse job done) (HustlerSim.story_met)
##   or "rank:N" (the crew has reached street rep rank N, Rep)

## Kovac's mission index of the warehouse job: once past it, Dorn calls.
const KOVAC_SHIPMENT := 2
## The contact whose last mission ends the story (the bank).
const FINALE := "kovac"

const CONTACTS := {
	"ruth": {name = "Ruth", met = "has_flat", missions = [
		{title = "Green fingers", op = "harvest", pay = 150,
			brief = "Grow something and cut it when it's ready. Water it, it's not a cactus."},
		{title = "Kitchen chemistry", op = "cook", pay = 250,
			brief = "Cook a batch at the bench. Watch the needle, not the clock."},
		{title = "Street level", op = "sell_drug", count = 10, pay = 400,
			brief = "Sell ten units hand to hand. Pick who you sell to; some of them carry badges."},
		{title = "A corner of your own", op = "assign", when = {task = "deal"}, pay = 500,
			brief = "Put one of your crew on a corner. They sell slower, but you can be somewhere else."},
		{title = "Neon", op = "cook", when = {product = "neon"}, pay = 1000,
			brief = "You've cooked enough to try neon. It's what the clubs downtown want."},
		{title = "Uptown", op = "sell_drug", when = {district = "downtown"}, count = 20, pay = 2000,
			brief = "Sell twenty units downtown. They pay more there, and they watch more."},
		{title = "Halo", op = "cook", when = {product = "halo"}, pay = 3000,
			brief = "Eight cooks in, you're ready for halo. It costs a fortune to make and the suburbs pay one for it."},
	]},
	"dorn": {name = "Dorn", met = "docks", missions = [
		{title = "First crate", op = "contraband_drop", pay = 500,
			brief = "Take a crate from my yard at the docks (F there) to the drop it's marked for. Don't stop to look."},
		{title = "Regular", op = "contraband_drop", count = 5, pay = 1500,
			brief = "Five more runs. Same yard, different drops. The clock's on the crate."},
		{title = "Trusted", op = "contraband_drop", count = 10, pay = 4000,
			brief = "Ten runs. After that you're family, and family gets the good crates."},
		{title = "Big box", op = "heist_finish", when = {heist = "mall"}, heist = "mall", pay = 3000,
			brief = "The mall in the suburbs takes deliveries at the back. I'll take a van of whatever's in boxes."},
		{title = "Fine art", op = "heist_finish", when = {heist = "gallery"}, heist = "gallery", pay = 4000,
			brief = "A buyer of mine wants pictures off the gallery's walls downtown. At night, and the guard mustn't see you."},
	]},
	"kovac": {name = "Kovac", met = "armed", missions = [
		{title = "Show me", op = "heist_finish", when = {heist = "store"}, heist = "store", pay = 300,
			brief = "Hold up the corner shop. Gun on the clerk till the till's open, then go."},
		{title = "Shine", op = "heist_finish", when = {heist = "jewels"}, heist = "jewels", pay = 1000,
			brief = "The jeweller on the main road. Case it first, have a car waiting, then smash and grab."},
		{title = "Night shift", op = "heist_finish", when = {heist = "shipment"}, heist = "shipment", pay = 1500,
			brief = "A truck's loaded at the docks every night. A loader sells the schedule by day."},
		{title = "Armoured", op = "heist_finish", when = {heist = "van"}, heist = "van", pay = 2500,
			brief = "The money van. Learn its route without being seen, stop it, crack the back."},
		{title = "Counting room", op = "heist_finish", when = {heist = "club"}, heist = "club", pay = 3000,
			brief = "The club on the south side street counts its takings at night. Jacket, keycard, drill."},
		{title = "The big one", op = "heist_finish", when = {heist = "bank"}, heist = "bank", pay = 10000,
			brief = "The bank downtown. An inside man, a drill, a car, and a crew that holds its nerve."},
	]},
}


static func name_of(id: String) -> String:
	return CONTACTS[id].name


## Mission `index` of contact `id`, or {} past the chain's end.
static func mission(id: String, index: int) -> Dictionary:
	var missions: Array = CONTACTS[id].missions
	return missions[index] if index < missions.size() else {}


## How much `op` counts toward `m`: 0 when it isn't the mission's request.
static func counts(m: Dictionary, op: Dictionary) -> int:
	if m.is_empty() or op.get("op") != m.op:
		return 0
	var when: Dictionary = m.get("when", {})
	for key: String in when:
		if op.get(key) != when[key]:
			return 0
	return int(op.get("units", 1)) if m.op == "sell_drug" else 1


## {contact, index} of the mission that unlocks `heist`, or {} when no mission does.
static func heist_mission(heist: String) -> Dictionary:
	for id: String in CONTACTS:
		var missions: Array = CONTACTS[id].missions
		for i in missions.size():
			if missions[i].get("heist", "") == heist:
				return {contact = id, index = i}
	return {}
