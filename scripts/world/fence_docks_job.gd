class_name FenceDocksJob
extends WorldJob
## The second fence, in a docks yard (ExtraPlaces "fence_docks"). He buys parts and fake cash like the
## Old Town fence but pays the docks' parts price (Districts.LIST parts), names it flat with no haggling,
## never walks off, and selling him fake cash draws half the heat (HustlerSim.FENCES "docks"). F sells
## everything in hand ({op: "sell", fence: "docks"}).

const PLACE := "fence_docks"
const FENCE := "docks"
## The body standing at his mark.
const BODY_SEED := 83


func setup(game: Main) -> void:
	super(game)
	name = "FenceDocksJob"
	var at := main.places.extra_at(PLACE)
	if at != Vector3.ZERO:
		HustleDressing.stand(main, BODY_SEED, at + Vector3(0, 0, -1.5), at)


func spot(at: Vector3) -> String:
	return PLACE if near(at, main.places.extra_at(PLACE)) else ""


func act(_spot_id := "") -> void:
	if int(main.view.get("parts", 0)) == 0 and int(main.view.get("fake_cash", 0)) == 0:
		main._say("Docks fence: \"Parts, paper, whatever you've got. Come back when you've got something.\"")
		return
	Net.request_op({op = "sell", fence = FENCE})


## G: he doesn't haggle.
func second(_spot_id := "") -> bool:
	main._say("Docks fence: \"That's the price. I don't haggle, I don't sulk, and I don't remember faces.\"")
	return true


func prompt(_spot_id := "") -> String:
	var parts := int(main.view.get("parts", 0))
	var fake := int(main.view.get("fake_cash", 0))
	if parts == 0 and fake == 0:
		return "The docks fence: no haggling, no questions (nothing to sell)"
	var what := PackedStringArray()
	if parts > 0:
		what.append("the parts for $%d" % roundi(parts * HustlerSim.fence_rate(main.config, FENCE, 0.0)))
	if fake > 0:
		what.append("$%d of fake cash" % fake)
	return "F  Sell %s (flat price, half the heat)" % " and ".join(what)
