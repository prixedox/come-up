class_name Districts
extends RefCounted
## The parts of town as the sim sees them (milestone 13.4): street prices and how much a deal is
## noticed differ. Downtown pays most and is watched most; the docks pay least and look away.
##   price: share of a product's street price paid there
##   heat: share of a deal's heat it brings
##   undercover: share of the undercover chance
##   police: how thick the police are there: a crime's heat in it (DistrictHeat), and how much slower
##     wanted stars fade there (DistrictWanted)
##   parts: share of the usual price a fence there pays for stolen parts (HustlerSim.FENCES)
##   crowd: how busy its pavements are, 0..1 of the townspeople pool (Main._crowd)
##   demand: product -> share of its price there (missing: 1.0): the clubs want neon, the docks' workers
##     chalk, the suburbs' kids moss and their parents halo

const LIST := {
	"old_town": {name = "Old Town", price = 1.0, heat = 1.0, undercover = 1.0, police = 1.0, parts = 1.0, crowd = 0.8, demand = {}},
	"downtown": {name = "Downtown", price = 1.4, heat = 1.5, undercover = 1.5, police = 1.4, parts = 1.1, crowd = 1.0, demand = {neon = 1.3, moss = 0.8}},
	"docks": {name = "The Docks", price = 0.85, heat = 0.6, undercover = 0.5, police = 0.6, parts = 0.8, crowd = 0.3, demand = {chalk = 1.3, neon = 0.6, halo = 0.5}},
	# Quiet streets with money in them: good prices, and the neighbours call everything in.
	"suburbs": {name = "Suburbs", price = 1.2, heat = 1.3, undercover = 0.8, police = 1.2, parts = 1.0, crowd = 0.4, demand = {moss = 1.3, chalk = 0.7, halo = 1.2}},
}


static func name_of(id: String) -> String:
	return LIST[id].name


## What `product` fetches in `district` against its street price: the district's prices times its demand.
static func price_mult(district: String, product: String) -> float:
	var where: Dictionary = LIST[district]
	return where.price * where.demand.get(product, 1.0)
