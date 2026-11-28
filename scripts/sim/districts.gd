class_name Districts
extends RefCounted
## The parts of town as the sim sees them (milestone 13.4): street prices and how much a deal is
## noticed differ. Downtown pays most and is watched most; the docks pay least and look away.
##   price: share of a product's street price paid there
##   heat: share of a deal's heat it brings
##   undercover: share of the undercover chance
##   crowd: how busy its pavements are, 0..1 of the townspeople pool (Main._crowd)

const LIST := {
	"old_town": {name = "Old Town", price = 1.0, heat = 1.0, undercover = 1.0, crowd = 0.8},
	"downtown": {name = "Downtown", price = 1.4, heat = 1.5, undercover = 1.5, crowd = 1.0},
	"docks": {name = "The Docks", price = 0.85, heat = 0.6, undercover = 0.5, crowd = 0.3},
	# Quiet streets with money in them: good prices, and the neighbours call everything in.
	"suburbs": {name = "Suburbs", price = 1.2, heat = 1.3, undercover = 0.8, crowd = 0.4},
}


static func name_of(id: String) -> String:
	return LIST[id].name
