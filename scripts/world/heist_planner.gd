class_name HeistPlanner
extends RefCounted
## G at a heist's mark (plans/18-full-game-pass.md, heist-approaches): before any prep of the run is
## done it cycles how the job will go (heist_plan: quiet, loud, con, never the way it went last time);
## once the run is under way it does the approach's next extra prep (photos, the cleaner's key, the
## inspector's papers) and then buys the optional preps. Works from the view, so guests use it too.

## Main._spot names of the heists' marks; the gallery, the mall, the jeweller and the club are world jobs
## (heist_at).
const SPOTS := {"bank": "bank", "warehouse": "shipment", "van": "van"}


## The heist whose mark the player stands at, or "".
static func heist_at(main: Main) -> String:
	var where := main._spot()
	if where in SPOTS:
		return SPOTS[where]
	if where.begins_with("job:"):
		var job := main._job_of(where)
		if job is GalleryJob and Main._job_spot_id(where) == "door":
			return "gallery"
		if job is MallJob:
			return "mall"
		if job is JewelJob and Main._job_spot_id(where) == "window":
			return "jewels"
		if job is ClubJob and Main._job_spot_id(where) == "door":
			return "club"
	return ""


## What G does at heist `id` now: {label, approach} to plan it, {label, prep} for a prep, or {}.
static func g_action(view: Dictionary, id: String) -> Dictionary:
	var plan: Dictionary = view.get("heist_plans", {}).get(id, {})
	if plan.is_empty():
		return {}
	if not plan.get("started", false):
		var next := next_approach(plan)
		return {} if next == "" else {label = "G  Plan it %s" % next, approach = next}
	var prep: String = view.get("heist_next", {}).get(id, "")
	if prep in plan.get("extra_preps", []):
		return {label = "G  %s%s" % [Heists.PREPS[prep].name, _price(prep, view)], prep = prep}
	for option: String in plan.get("optional_preps", []):
		if not option in plan.get("done", []):
			return {label = "G  %s%s, optional" % [Heists.PREPS[option].name, _price(option, view)], prep = option}
	return {}


## The approach after the planned one, skipping the way it went last time when there's a choice
## (the sim refuses that), and the one planned now. "" when there's nothing else to pick.
static func next_approach(plan: Dictionary) -> String:
	var all: Array = plan.get("approaches", [])
	if all.size() < 2:
		return ""
	var current: String = plan.get("approach", "") if plan.get("planned", false) else ""
	var start := all.find(current)
	for step in range(1, all.size() + 1):
		var candidate: String = all[(start + step) % all.size()]
		if candidate != current and candidate != plan.get("last_approach", ""):
			return candidate
	return ""


## G: true when it was used for a heist's plan or prep here, false to leave G to Main.
static func second(main: Main) -> bool:
	var id := heist_at(main)
	if id == "":
		return false
	var action := g_action(main.view, id)
	if action.is_empty():
		return false
	if action.has("approach"):
		Net.request_op({op = "heist_plan", heist = id, approach = action.approach})
		return true
	var prep: String = action.prep
	if Heists.PREPS[prep].get("by_day", false) and ShipmentJob.is_night(main.view.minute):
		main._say("Nobody sells that at night. Come back by day.")
		return true
	if prep == "photos":
		# Taken inside, a hold of F at each subject (JewelJob).
		main._say("Go in by day (E) and, no weapon out, hold F by the camera, the staff door and the safe.")
		return true
	Net.request_op({op = "heist_prep", heist = id, prep = prep})
	return true


## The HUD's G line at a heist's mark, or "".
static func prompt(main: Main) -> String:
	if main.view.is_empty():
		return ""
	var id := heist_at(main)
	return "" if id == "" else String(g_action(main.view, id).get("label", ""))


## The phone's note on heist `id`'s plan: the approach, the rolled modifiers and the hardening.
static func phone_note(view: Dictionary, id: String) -> String:
	var plan: Dictionary = view.get("heist_plans", {}).get(id, {})
	if plan.is_empty():
		return ""
	var note := ""
	if plan.get("approaches", []).size() > 1 or plan.get("started", false):
		note += " Plan: %s%s." % [plan.approach, "" if plan.get("planned", false) or plan.get("started", false)
			else " (G at the job to pick: %s)" % ", ".join(PackedStringArray(plan.approaches))]
	var mods: Array = plan.get("mods", [])
	if not mods.is_empty():
		note += " Word on the night: %s." % ", ".join(PackedStringArray(mods.map(
			func(m: Variant) -> String: return String(Heists.MODIFIERS.get(m, {}).get("name", str(m))).to_lower())))
	if int(plan.get("hard", 0)) > 0:
		note += " They've tightened up (take to $%d, heat %d or less)." % [int(plan.take_max), int(plan.min_heat_free)]
	return note


## The prep's price as this player pays it (an outfit may lower it: Wardrobe).
static func _price(prep: String, view: Dictionary) -> String:
	var price := Wardrobe.shown_prep_price(view, Net.my_id, prep, Heists.PREPS[prep].get("price", 0))
	return " ($%d)" % price if price > 0 else ""
