class_name HustlerOps
extends RefCounted
## Turns a player's request (sent over the network by a guest, or made by the host) into a
## Hustler command. Requests from guests are untrusted, so every field is checked here.

## Car kinds parked in the greybox (CityCars) and the tier each one counts as.
const CAR_TIERS := {
	&"beater": HustlerConfig.CarTier.JUNKER,
	&"estate": HustlerConfig.CarTier.JUNKER,
	&"sedan": HustlerConfig.CarTier.MID,
	&"van": HustlerConfig.CarTier.MID,
	&"suv": HustlerConfig.CarTier.PREMIUM,
	&"coupe": HustlerConfig.CarTier.PREMIUM,
	&"hatch": HustlerConfig.CarTier.JUNKER,
	&"pickup": HustlerConfig.CarTier.MID,
	&"exec": HustlerConfig.CarTier.PREMIUM,
	&"sports": HustlerConfig.CarTier.PREMIUM,
	&"muscle": HustlerConfig.CarTier.MID,
	&"minivan": HustlerConfig.CarTier.JUNKER,
	&"roadster": HustlerConfig.CarTier.PREMIUM,
	&"box_truck": HustlerConfig.CarTier.MID,
	CarSpecs.BIKE: HustlerConfig.CarTier.MID,
	CarSpecs.BUS: HustlerConfig.CarTier.JUNKER,
}
const OPS: Array[String] = [
	"steal", "strip", "stop_work", "offer", "push", "sell", "rent_garage", "pay_debt", "buy_printer", "print",
	"take_job", "deliver", "rent_motel", "sleep", "buy_tool", "hack", "revin", "sell_car", "bribe", "busted", "hire", "assign", "buy_front", "launder", "buy_crew_slot", "bail", "give_raise", "buy_weapon", "buy_ammo", "hospital", "rent_flat", "plant", "water", "harvest", "cook", "sell_drug", "heist_prep", "heist_finish", "shakedown", "truce", "appoint", "bribe_official", "contraband_pickup", "contraband_drop", "contraband_shaken", "raid_beaten", "chop_car", "buy_armour", "race_bet", "race_won", "burgle", "buy_business", "contract_take", "contract_done", "mix_drug", "export_car",
]


## `car` is what the host found about the car the request names: {kind: StringName} for a car
## that can be stolen, {id: int, place: HustlerSim.Place} for a stolen car that can be worked on,
## or {} when there is no such car. Returns "" when applied, else why it was refused. An applied
## request that is the fixer's current job also completes it.
static func apply(sim: HustlerSim, op: Dictionary, car: Dictionary) -> String:
	var name: Variant = op.get("op")
	var module: SimModule = SimModules.owner_of(name) if name is String and not OPS.has(name) else null
	if not (name is String and (OPS.has(name) or module != null)):
		return "unknown request %s, expected one of %s" % [str(name), OPS + SimModules.ops()]
	var rep := Rep.before(sim)
	sim.op_district = op.district if op.get("district") is String and op.district in Districts.LIST else ""
	sim.op_player = op.player if Profile.valid_id(op.get("player")) else ""
	if Profile.valid_id(op.get("player")):
		sim.profile(op.player, str(op.get("player_name", "")))
	var err := _apply(sim, name, op, car) if module == null else module.apply(sim, name, op)
	if err == "":
		sim.job_event(name)
		sim.story_event(op)
		Empire.on_op(sim, op)
		SimModules.on_op(sim, op)
		Rep.on_op(sim, op, rep)
	return err


static func _apply(sim: HustlerSim, name: String, op: Dictionary, car: Dictionary) -> String:
	match name:
		"steal":
			if not CAR_TIERS.has(car.get("kind", &"")):
				return "no car to steal by the name %s" % str(op.get("car"))
			var district: String = car.get("district", "old_town")
			if not district in Districts.LIST:
				return "no part of town called %s" % district
			if car.get("carjack", false):
				return sim.carjack_car(CAR_TIERS[car.kind], district)
			# The stealing player's townspeople say whether anyone saw; a world without any leaves it to chance.
			# shortcut: the host trusts the player's word; fine among friends, not for strangers' games.
			if not op.has("seen"):
				return sim.steal_car(CAR_TIERS[car.kind], district)
			if not op.seen is bool:
				return "seen must be true or false, got %s" % str(op.seen)
			return sim.steal_car_witnessed(CAR_TIERS[car.kind], op.seen, district)
		"strip":
			if not car.has("id"):
				return "no stolen car to strip by the name %s" % str(op.get("car"))
			return sim.strip_part(car.id, car.place)
		"stop_work":
			if not car.has("id"):
				return "no stolen car by the name %s" % str(op.get("car"))
			return sim.stop_work(car.id)
		"revin":
			if not car.has("id"):
				return "no stolen car to re-VIN by the name %s" % str(op.get("car"))
			return sim.start_revin(car.id, car.place)
		"export_car":
			if not (car.has("id") and car.has("kind")):
				return "no stolen car at the export quay by the name %s" % str(op.get("car"))
			return sim.export_car(car.id, car.kind)
		"chop_car":
			if not car.has("id"):
				return "no stolen car in the chop shop's yard by the name %s" % str(op.get("car"))
			return sim.chop_car(car.id)
		"sell_car":
			if not car.has("id"):
				return "no stolen car at the dealer by the name %s" % str(op.get("car"))
			return sim.sell_car(car.id)
		"offer":
			return sim.fence_offer()
		"push":
			return sim.push_fence()
		"sell":
			var fence: Variant = op.get("fence", "old_town")
			if not (fence is String and HustlerSim.FENCES.has(fence)):
				return "sell's fence must be one of %s, got %s" % [HustlerSim.FENCES.keys(), str(fence)]
			return sim.sell_to_fence(fence)
		"pay_debt":
			# Everything in hand, up to what's owed: the amount is the host's to work out.
			if sim.state.debt_balance == 0:
				return "No debt left."
			if sim.state.dirty_cash == 0:
				return "No cash to pay with."
			return sim.pay_debt(mini(sim.state.dirty_cash, sim.state.debt_balance))
		"buy_printer":
			if not sim.state.has_garage:
				return "The printer needs a rented garage to stand in."
			return sim.buy_printer()
		"print":
			if not sim.state.has_garage:
				return "The printer is in the garage, and the garage isn't rented."
			# The quality the player's print minigame scored; from a guest, so checked here.
			var quality: Variant = op.get("quality")
			if not ((quality is float or quality is int) and quality >= 0.0 and quality <= 1.0):
				return "invalid print quality %s, expected 0..1" % str(quality)
			return sim.start_print_batch(float(quality))
		"take_job":
			return sim.take_job()
		"rent_motel":
			return sim.rent_motel()
		"buy_tool":
			return sim.buy_hacking_tool()
		"bribe":
			return sim.bribe()
		"busted":
			return sim.bust(car.get("id", -1))
		"buy_front":
			return sim.buy_front()
		"launder":
			if not (op.get("amount") is int or op.get("amount") is float):
				return "launder needs an amount, got %s" % str(op.get("amount"))
			return sim.launder(int(op.amount))
		"buy_crew_slot":
			return sim.buy_crew_slot()
		"buy_armour":
			return sim.buy_armour()
		"burgle":
			if not (op.get("house") is int or op.get("house") is float) or int(op.house) < 0:
				return "burgle needs a house number, got %s" % str(op.get("house"))
			return sim.burgle(int(op.house))
		"race_bet":
			return sim.race_bet()
		"race_won":
			return sim.race_won()
		"buy_weapon", "buy_ammo":
			if not op.get("weapon") is String:
				return "%s needs a weapon id, got %s" % [name, str(op.get("weapon"))]
			return sim.buy_weapon(op.weapon) if name == "buy_weapon" else sim.buy_ammo(op.weapon)
		"hospital":
			return sim.hospital()
		"mix_drug":
			return sim.mix_drug(str(op.get("product", "")), str(op.get("mix", "")))
		"contract_take":
			return sim.contract_take()
		"contract_done":
			return sim.contract_done()
		"buy_business":
			return sim.buy_business(str(op.get("business", "")))
		"contraband_pickup":
			return sim.contraband_pickup(op.get("truck", false) == true)
		"contraband_drop":
			return sim.contraband_drop()
		"contraband_shaken":
			return sim.contraband_shaken()
		"raid_beaten":
			return Empire.raid_beaten(sim)
		"shakedown", "truce":
			if not op.get("rival") is String:
				return "%s needs a rival, got %s" % [name, str(op.get("rival"))]
			return Empire.shakedown(sim, op.rival) if name == "shakedown" else Empire.truce(sim, op.rival)
		"appoint":
			if not ((op.get("crew") is int or op.get("crew") is float) and op.get("district") is String):
				return "appoint needs a crew id and a district, got %s / %s" % [str(op.get("crew")), str(op.get("district"))]
			return Empire.appoint(sim, int(op.crew), op.district)
		"bribe_official":
			if not op.get("official") is String:
				return "bribe_official needs an official, got %s" % str(op.get("official"))
			return Empire.bribe(sim, op.official)
		"heist_prep":
			if not (op.get("heist") is String and op.get("prep") is String):
				return "heist_prep needs a heist and a prep id"
			return sim.prep_done(op.heist, op.prep)
		"heist_finish":
			if not (op.get("heist") is String and (op.get("clean") is float or op.get("clean") is int) and op.clean >= 0.0 and op.clean <= 1.0):
				return "heist_finish needs a heist and how clean it went, 0..1"
			return sim.finish_heist(op.heist, float(op.clean))
		"rent_flat":
			return sim.rent_flat()
		"plant":
			return sim.plant()
		"water":
			return sim.water()
		"harvest":
			return sim.harvest()
		"cook":
			if not (op.get("product") is String and (op.get("quality") is float or op.get("quality") is int)
					and op.quality >= 0.0 and op.quality <= 1.0):
				return "cook needs a product and a quality 0..1, got %s / %s" % [str(op.get("product")), str(op.get("quality"))]
			return sim.start_cook(op.product, float(op.quality))
		"sell_drug":
			if not (op.get("product") is String and (op.get("units") is int or op.get("units") is float)):
				return "sell_drug needs a product and units, got %s / %s" % [str(op.get("product")), str(op.get("units"))]
			# shortcut: the host trusts the seller's word on where they stand, as with `seen`.
			var district: Variant = op.get("district", "old_town")
			if not district is String:
				return "sell_drug's district must be a name, got %s" % str(district)
			return sim.sell_drug(op.product, int(op.units), district)
		"bail", "give_raise":
			if not (op.get("crew") is int or op.get("crew") is float):
				return "%s needs a crew id, got %s" % [name, str(op.get("crew"))]
			return sim.bail(int(op.crew)) if name == "bail" else sim.give_raise(int(op.crew))
		"hire":
			if not (op.get("index") is int or op.get("index") is float):
				return "hire needs a candidate index, got %s" % str(op.get("index"))
			return sim.hire(int(op.index))
		"assign":
			if not ((op.get("crew") is int or op.get("crew") is float) and op.get("task") in Crew.TASKS):
				return "assign needs a crew id and one of %s, got %s / %s" % [Crew.TASKS, str(op.get("crew")), str(op.get("task"))]
			var district: Variant = op.get("district", "old_town")
			if not district is String:
				return "assign's district must be a part of town, got %s" % str(district)
			return sim.assign(int(op.crew), op.task, district)
		"hack":
			# The hacked lock lives in the world, not the simulation; this only checks it may be done.
			if CAR_TIERS.get(car.get("kind", &"")) != HustlerConfig.CarTier.PREMIUM:
				return "no premium car to hack by the name %s" % str(op.get("car"))
			if not sim.state.has_hacking_tool:
				return "You need a hacking tool. The fixer sells them."
			return ""
		"sleep":
			return sim.sleep()
		"deliver":
			return sim.deliver()
		_:
			return sim.rent_garage()
