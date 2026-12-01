class_name Cargo
extends RefCounted
## What a hijacked cargo truck carries and who pays for it (plans/18-full-game-pass.md, truck-hijack).
## The "hijack" gig (Gigs.LIST) pays by this table, not by its own pay range: the cargo's value, times
## the premium when it goes to the buyer that wants that kind, times how clean the job went
## (Gigs.gig_finish calls Cargo.pay). The kind a run carries follows from the minute the gig started,
## so host, guests and a reloaded save all agree on it without keeping it anywhere.

## Kind -> {name (plural, as said), value (dollars at any buyer), buyer (the one who pays a premium:
## a BUYERS id), premium (that buyer's multiplier)}.
const CARGO := {
	"cigarettes": {name = "cigarettes", value = 4000, buyer = "dorn", premium = 1.25},
	"spirits": {name = "spirits", value = 3000, buyer = "fence", premium = 1.1},
	"electronics": {name = "electronics", value = 6000, buyer = "fence", premium = 1.2},
	"tyres": {name = "tyres", value = 2500, buyer = "chop", premium = 1.3},
}
## Buyer id (a Places field where the truck is handed over) -> who they are, as said.
const BUYERS := {"dorn": "Dorn's yard", "fence": "the fence", "chop": "the chop yard"}
## The gig in Gigs.LIST this cargo is the pay of.
const GIG := "hijack"
## The Director card that tips the crew off about a truck (Director.CARDS).
const TIP_CARD := "cargo_tip"


## The kind of cargo on the truck of a hijack gig started at game minute `started`.
static func kind_for(started: int) -> String:
	var kinds := CARGO.keys()
	return kinds[posmod(started, kinds.size())]


## What `kind` fetches at `buyer`, before how clean the job went: the value, with the premium when
## `buyer` is the one who wants it. -1 for an unknown kind or buyer.
static func value(kind: String, buyer: String) -> int:
	if not (CARGO.has(kind) and BUYERS.has(buyer)):
		return -1
	var entry: Dictionary = CARGO[kind]
	return roundi(int(entry.value) * (float(entry.premium) if entry.buyer == buyer else 1.0))


## Gigs' pay hook for the hijack: `extra` is {cargo, buyer}, `clean` 0..1 (how the truck was stopped
## times what's left of it). -1 when the cargo or the buyer isn't one there is.
static func pay(extra: Dictionary, clean: float) -> int:
	var worth := value(str(extra.get("cargo", "")), str(extra.get("buyer", "")))
	if worth < 0:
		return -1
	return roundi(worth * clampf(clean, 0.0, 1.0))


## Gigs' need of the hijack: Kovac's armoured van job is behind the crew (his payphone has trucks on
## offer from then on), or the director's cargo tip is open.
static func offered(sim: HustlerSim) -> bool:
	var van := Story.heist_mission("van")
	if not van.is_empty() and int(sim.state.story.get(van.contact, {index = 0}).get("index", 0)) > int(van.index):
		return true
	return tip_open(sim)


## Whether the director's cargo tip is among the open opportunities.
static func tip_open(sim: HustlerSim) -> bool:
	var block: Variant = sim.state.ext.get(Director.KEY)
	if not block is Dictionary:
		return false
	return (block.get("live", []) as Array).any(func(o: Variant) -> bool: return o is Dictionary and o.get("card") == TIP_CARD)


## The buyer who pays most for `kind`.
static func best_buyer(kind: String) -> String:
	return str(CARGO.get(kind, {}).get("buyer", "fence"))


## "a truck of electronics": what's on it, as said.
static func name_of(kind: String) -> String:
	return str(CARGO.get(kind, {}).get("name", kind))
