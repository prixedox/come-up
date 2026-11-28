class_name Districts
extends RefCounted
## The parts of town as the sim sees them (milestone 13.4): street prices and how much a deal is
## noticed differ. Downtown pays most and is watched most; the docks pay least and look away.
##   price: share of a product's street price paid there
##   heat: share of a deal's heat it brings
##   undercover: share of the undercover chance

const LIST := {
	"old_town": {name = "Old Town", price = 1.0, heat = 1.0, undercover = 1.0},
	"downtown": {name = "Downtown", price = 1.4, heat = 1.5, undercover = 1.5},
	"docks": {name = "The Docks", price = 0.85, heat = 0.6, undercover = 0.5},
	# Quiet streets with money in them: good prices, and the neighbours call everything in.
	"suburbs": {name = "Suburbs", price = 1.2, heat = 1.3, undercover = 0.8},
}


static func name_of(id: String) -> String:
	return LIST[id].name
