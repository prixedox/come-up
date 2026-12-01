class_name Heists
extends RefCounted
## Every heist as data (milestone 11). A heist is planned, its preps done one by one (each a job
## of its own in the world), then the finale pays a take rolled between take_min and take_max,
## scaled by how clean it went (0..1), and brings `heat`. A prep with a `price` is bought: the money
## goes when it's done. After it, `cooldown_days` before the
## same target can be hit again.
##   preps: ids into PREPS, in the order they're done
##   needs_gun: no finale with nothing better than fists
##   min_heat_free: refused while the heat is above this (the target is too well watched)
##   approaches: how it can go, approach name -> {take_mult, heat_mult, extra_preps (ids into PREPS,
##     done after `preps` on that approach), optional_preps (ids into PREPS, bought for their effect,
##     see OPTIONAL_EFFECTS)}. Missing means loud only (LOUD_ONLY). The plan, its rolled MODIFIERS and
##     the hardening of a target hit again and again live in HeistPlans.

const LIST := {
	"store": {name = "Corner shop holdup", preps = [], take_min = 300, take_max = 900, heat = 8,
		cooldown_days = 1, needs_gun = true, min_heat_free = 100},
	"van": {name = "Armoured van", preps = ["van_route", "getaway_car"], take_min = 6000, take_max = 12000,
		heat = 30, cooldown_days = 3, needs_gun = true, min_heat_free = 60},
	"jewels": {name = "Jeweller smash and grab", preps = ["casing", "getaway_car"], take_min = 3000, take_max = 7000,
		heat = 20, cooldown_days = 2, needs_gun = true, min_heat_free = 70,
		approaches = {
			quiet = {take_mult = 1.0, heat_mult = 0.5, extra_preps = ["photos"], optional_preps = ["guard_bribe", "long_timer"]},
			loud = {take_mult = 0.85, heat_mult = 1.0, extra_preps = [], optional_preps = ["getaway_tuned"]},
		}},
	"shipment": {name = "Warehouse shipment", preps = ["inside_info"], take_min = 4000, take_max = 9000,
		heat = 15, cooldown_days = 2, needs_gun = false, min_heat_free = 80},
	"club": {name = "Club counting room", preps = ["disguise", "keycard"], take_min = 5000, take_max = 11000,
		heat = 18, cooldown_days = 3, needs_gun = false, min_heat_free = 60,
		approaches = {
			quiet = {take_mult = 1.0, heat_mult = 0.6, extra_preps = [], optional_preps = ["guard_bribe", "long_timer"]},
			loud = {take_mult = 0.8, heat_mult = 1.3, extra_preps = [], optional_preps = ["getaway_tuned"]},
		}},
	"mall": {name = "Mall loading bay", preps = ["alarm_code", "box_van"], take_min = 4000, take_max = 8000,
		heat = 16, cooldown_days = 3, needs_gun = false, min_heat_free = 70},
	"gallery": {name = "Art gallery", preps = ["floor_plan"], take_min = 6000, take_max = 14000,
		heat = 18, cooldown_days = 3, needs_gun = false, min_heat_free = 60,
		approaches = {
			quiet = {take_mult = 1.0, heat_mult = 0.6, extra_preps = [], optional_preps = ["guard_bribe", "long_timer"]},
			loud = {take_mult = 0.6, heat_mult = 1.2, extra_preps = [], optional_preps = ["getaway_tuned"]},
		}},
	"bank": {name = "Bank vault", preps = ["inside_man", "thermal_drill", "getaway_car"], take_min = 20000,
		take_max = 40000, heat = 45, cooldown_days = 7, needs_gun = true, min_heat_free = 40,
		approaches = {
			quiet = {take_mult = 1.0, heat_mult = 0.6, extra_preps = ["back_door"], optional_preps = ["guard_bribe", "long_timer"]},
			loud = {take_mult = 0.9, heat_mult = 1.4, extra_preps = [], optional_preps = ["getaway_tuned", "guard_bribe"]},
			con = {take_mult = 1.1, heat_mult = 0.4, extra_preps = ["inspector_papers"], optional_preps = ["long_timer"]},
		}},
	# No cash in it: the shelves' precursors go to the stash (Precursors), clean = the share cleared.
	"pharmacy": {name = "Pharmacy back room", preps = ["back_door_key"], take_min = 0, take_max = 0, heat = 10,
		cooldown_days = 2, needs_gun = false, min_heat_free = 80},
}
const PREPS := {
	"van_route": {name = "Learn the van's route", brief = "Follow the van from a distance through its stops without being seen."},
	"casing": {name = "Case the jeweller", brief = "Hang around the jeweller's window a while, looking like a customer."},
	"inside_info": {name = "Inside info", price = 600,
		brief = "Buy the night schedule from a loader at the warehouse, by day ($600)."},
	"disguise": {name = "Bouncer's jacket", price = 400,
		brief = "Buy a spare bouncer's jacket at the club's door, by day ($400)."},
	"keycard": {name = "Manager's keycard", brief = "Steal the club manager's car outside at night: the keycard's in the glovebox."},
	"inside_man": {name = "Inside man", price = 3000,
		brief = "Pay a teller who owes the wrong people for the vault's times, at the bank by day ($3000)."},
	"thermal_drill": {name = "Thermal drill", price = 2500,
		brief = "The teller's cousin sells a drill that eats vault doors: at the bank by day ($2500)."},
	"alarm_code": {name = "Alarm code", price = 1500,
		brief = "Buy the loading bay's alarm code from the mall's night guard, at the bay by day ($1500)."},
	"floor_plan": {name = "Floor plan", price = 1000,
		brief = "Buy the gallery's floor plan and the guard's round from the attendant, by day ($1000)."},
	"box_van": {name = "Box van", brief = "Steal a van and leave it at the mall's loading bay."},
	"getaway_car": {name = "Getaway car", brief = "Steal a fast car and park it by the garage, unseen."},
	"photos": {name = "Photograph the camera, back door and safe",
		brief = "Snap the jeweller's camera, back door and safe with no gun out and nobody after you (G at the jeweller's)."},
	"back_door": {name = "The cleaner's key", price = 1500, by_day = true,
		brief = "Buy the cleaner's key to the bank's staff door, by day (G at the bank, $1500)."},
	"inspector_papers": {name = "Inspector's papers", price = 4000, by_day = true,
		brief = "Forged papers that walk you up to the vault as the safe inspector, by day (G at the bank, $4000)."},
	"back_door_key": {name = "Back door key", price = 500,
		brief = "Buy a copy of the back door key from the night cleaner, by day ($500)."},
	"getaway_tuned": {name = "Tuned getaway car", price = 700,
		brief = "A mechanic tunes the getaway: less heat sticks to you after (G at the job, $700, optional)."},
	"guard_bribe": {name = "Bribed guard", price = 1000,
		brief = "A guard who looks the other way: no extra guard on the night (G at the job, $1000, optional)."},
	"long_timer": {name = "Slow response", price = 800,
		brief = "A dispatcher who sits on the call: the clock runs 30% longer (G at the job, $800, optional)."},
}
## A heist with no `approaches`: it only goes loud, at the full take and heat.
const LOUD_ONLY := {loud = {take_mult = 1.0, heat_mult = 1.0, extra_preps = [], optional_preps = []}}
## Rolled when a run is first planned, 0..MAX_MODIFIERS of them: id -> {name, chance (percent),
## brief, and the effects it has: take_mult, timer_mult (the world's clock), stars (wanted stars at
## the start), slower_police, bolt (a crew member may run), guard (one more guard)}. The simulation
## plays the take and a bolting crew member; the world reads the rest (HeistPlans.timer_mult...).
const MODIFIERS := {
	"extra_guard": {name = "Extra guard", chance = 25, guard = true, brief = "One more guard on the night."},
	"short_timer": {name = "Short clock", chance = 20, timer_mult = 0.75, brief = "The response is quicker: the clock is 25% shorter."},
	"bonus_haul": {name = "Bonus haul", chance = 15, take_mult = 1.25, brief = "There's more in there than usual: the take x1.25."},
	"rain": {name = "Rain", chance = 15, slower_police = true, brief = "Rain on the night: the police are slower to come."},
	"patrol": {name = "Patrol nearby", chance = 15, stars = 1, brief = "A patrol is close: one wanted star from the start."},
	"jumpy_crew": {name = "Jumpy crew", chance = 10, bolt = true, brief = "Somebody's nervous: one of the crew may bolt."},
}
const MAX_MODIFIERS := 2
## What an optional prep does: heat_mult on the finale's heat, timer_mult on the world's clock,
## removes: a modifier it cancels (and keeps from being rolled later in the run).
const OPTIONAL_EFFECTS := {
	"getaway_tuned": {heat_mult = 0.8},
	"guard_bribe": {removes = "extra_guard"},
	"long_timer": {timer_mult = 1.3},
}


static func name_of(id: String) -> String:
	return LIST[id].name


## Heist `id`'s approaches, approach name -> {take_mult, heat_mult, extra_preps, optional_preps}.
static func approaches(id: String) -> Dictionary:
	return LIST[id].get("approaches", LOUD_ONLY)


## The approach a heist runs when nobody planned it: loud if it can go loud, else its first.
static func default_approach(id: String) -> String:
	var all := approaches(id)
	return "loud" if all.has("loud") else String(all.keys()[0])
