class_name HustlerOps
extends RefCounted
## Turns a player's request (sent over the network by a guest, or made by the host) into a
## Hustler command. Requests from guests are untrusted, so every field is checked here.

## Car kinds parked in the greybox and the tier each one counts as.
const CAR_TIERS := {
	&"dvoutaktka": HustlerConfig.CarTier.JUNKER,
	&"lidovka": HustlerConfig.CarTier.JUNKER,
	&"hranatka": HustlerConfig.CarTier.MID,
}
const OPS: Array[String] = ["steal", "strip", "sell", "rent_garage", "pay_debt"]


## `car_kind` is the kind of the car the request names, looked up by the host, or &"" when
## that car doesn't exist. Returns "" when applied, else why it was refused.
static func apply(sim: HustlerSim, op: Dictionary, car_kind: StringName) -> String:
	var name: Variant = op.get("op")
	if not (name is String and OPS.has(name)):
		return "unknown request %s, expected one of %s" % [str(name), OPS]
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
			return sim.sell_parts(0.0)
		"pay_debt":
			# Everything in hand, up to what's owed: the amount is the host's to work out.
			if sim.state.debt_balance == 0:
				return "No debt left."
			if sim.state.dirty_cash == 0:
				return "No cash to pay with."
			return sim.pay_debt(mini(sim.state.dirty_cash, sim.state.debt_balance))
		_:
			return sim.rent_garage()
