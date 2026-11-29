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

const LIST := {
	"store": {name = "Corner shop holdup", preps = [], take_min = 300, take_max = 900, heat = 8,
		cooldown_days = 1, needs_gun = true, min_heat_free = 100},
	"van": {name = "Armoured van", preps = ["van_route", "getaway_car"], take_min = 6000, take_max = 12000,
		heat = 30, cooldown_days = 3, needs_gun = true, min_heat_free = 60},
	"jewels": {name = "Jeweller smash and grab", preps = ["casing", "getaway_car"], take_min = 3000, take_max = 7000,
		heat = 20, cooldown_days = 2, needs_gun = true, min_heat_free = 70},
	"shipment": {name = "Warehouse shipment", preps = ["inside_info"], take_min = 4000, take_max = 9000,
		heat = 15, cooldown_days = 2, needs_gun = false, min_heat_free = 80},
	"club": {name = "Club counting room", preps = ["disguise", "keycard"], take_min = 5000, take_max = 11000,
		heat = 18, cooldown_days = 3, needs_gun = false, min_heat_free = 60},
	"mall": {name = "Mall loading bay", preps = ["alarm_code", "box_van"], take_min = 4000, take_max = 8000,
		heat = 16, cooldown_days = 3, needs_gun = false, min_heat_free = 70},
	"gallery": {name = "Art gallery", preps = ["floor_plan"], take_min = 6000, take_max = 14000,
		heat = 18, cooldown_days = 3, needs_gun = false, min_heat_free = 60},
	"bank": {name = "Bank vault", preps = ["inside_man", "thermal_drill", "getaway_car"], take_min = 20000,
		take_max = 40000, heat = 45, cooldown_days = 7, needs_gun = true, min_heat_free = 40},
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
}


static func name_of(id: String) -> String:
	return LIST[id].name
