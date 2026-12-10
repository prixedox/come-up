class_name LostCash
extends SimModule
## The old gang's lost cash (plans/19-island-map.md): COUNT bundles of notes hidden round the island
## where only the curious go (LostCashJob has the spots). Walking into one sends lost_cash_found {id};
## each pays PAY of dirty cash, and the last one BONUS more. Per save, so co-op players share the hunt.
## Block "lost_cash": {found: [bundle ids, in the order they were found]}.

const COUNT := 25
const PAY := 300
const BONUS := 7500


func key() -> String:
	return "lost_cash"


func fresh() -> Dictionary:
	return {found = []}


func read(d: Dictionary) -> bool:
	var saved: Variant = d.get("found", [])
	if not saved is Array:
		return false
	var found := []
	for id: Variant in saved:
		if (id is int or id is float) and int(id) >= 0 and int(id) < COUNT and not int(id) in found:
			found.append(int(id))
	d.found = found
	return true


func ops() -> Array[String]:
	return ["lost_cash_found"]


func apply(sim: HustlerSim, _name: String, op: Dictionary) -> String:
	var id: Variant = op.get("id")
	if not (id is int or id is float) or int(id) < 0 or int(id) >= COUNT:
		return "no bundle %s" % str(id)
	var found: Array = SimModule.data(sim, key()).found
	# Two players can walk into the same bundle in the same second: the second finds nothing.
	if int(id) in found:
		return ""
	found.append(int(id))
	sim._earn("lost_cash", PAY)
	sim.events.append({ev = "lost_cash_found", bag = int(id), pay = PAY, found = found.size(), total = COUNT})
	if found.size() == COUNT:
		sim._earn("lost_cash", BONUS)
		sim.events.append({ev = "lost_cash_all", bonus = BONUS})
	return ""


func view(sim: HustlerSim) -> Dictionary:
	return {found = (SimModule.data(sim, key()).found as Array).duplicate()}


## The bundle ids found so far, by the view's ext block (every player has it).
static func found_in(view: Dictionary) -> Array:
	var block: Variant = view.get("ext", {}).get("lost_cash", {})
	return block.get("found", []) if block is Dictionary else []
