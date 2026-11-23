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
}
const OPS: Array[String] = [
	"steal", "strip", "sell", "rent_garage", "pay_debt", "buy_printer", "print", "take_job", "deliver",
]
## shortcut: every batch is mid quality until the print minigame (paper, drying, aging) exists;
## then the request carries the quality it scored.
const PRINT_QUALITY := 0.5


## `car_kind` is the kind of the car the request names, looked up by the host, or &"" when
## that car doesn't exist. Returns "" when applied, else why it was refused. An applied request
## that is the fixer's current job also completes it.
static func apply(sim: HustlerSim, op: Dictionary, car_kind: StringName) -> String:
	var name: Variant = op.get("op")
	if not (name is String and OPS.has(name)):
		return "unknown request %s, expected one of %s" % [str(name), OPS]
	var err := _apply(sim, name, op, car_kind)
	if err == "":
		sim.job_event(name)
	return err


static func _apply(sim: HustlerSim, name: String, op: Dictionary, car_kind: StringName) -> String:
	match name:
		"steal":
			if not CAR_TIERS.has(car_kind):
				return "no car to steal by the name %s" % str(op.get("car"))
			return sim.steal_car(CAR_TIERS[car_kind])
		"strip":
			if not CAR_TIERS.has(car_kind):
				return "no stolen car to strip by the name %s" % str(op.get("car"))
			return sim.strip_car(CAR_TIERS[car_kind])
		"sell":
			# The fence takes whatever is in hand: parts and fake cash alike.
			if sim.state.parts_value == 0 and sim.state.fake_cash.is_empty():
				return "Nothing to sell."
			if sim.state.parts_value > 0:
				sim.sell_parts(0.0)
			if not sim.state.fake_cash.is_empty():
				sim.sell_fake_cash()
			return ""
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
			return sim.start_print_batch(PRINT_QUALITY)
		"take_job":
			return sim.take_job()
		"deliver":
			return sim.deliver()
		_:
			return sim.rent_garage()
