class_name Objective
extends RefCounted
## Where the player could be heading next, read from the view only (presentation, no sim changes):
## the package, Dorn's crate, a contract, a raid, the director's opportunities, the next prep of each
## open heist, each contact's story mission and the player's own pin. WaypointMarker and the beacon
## show the one Main.tracked_index picks (T, or the pad's d-pad right), the first when it is unset.
## A candidate is {pos: Vector3, label: String, kind: "job"|"hit"|"heist"|"story"|"pin", due: minute or -1}.

## Which Places field each heist prep is done at.
const PREP_PLACES := {
	"van_route": "bank", "casing": "jewels", "inside_info": "warehouse", "disguise": "club", "keycard": "club",
	"alarm_code": "mall", "box_van": "mall", "floor_plan": "gallery", "getaway_car": "garage",
	"inside_man": "bank", "thermal_drill": "bank", "photos": "jewels", "back_door": "bank", "inspector_papers": "bank",
}
## Which Places field each contact's missions are done round (Story.CONTACTS ids).
const STORY_PLACES := {"ruth": "flat", "kovac": "payphone", "dorn": "dorn"}
## The label of the player's own pin (Main.custom_pin).
const PIN_LABEL := "Your pin"

## Later tasks' extra candidates: each is c(main, view) -> Array of candidates, listed before the pin.
static var _sources: Array[Callable] = []
## HitJob.spot walks every pavement node: kept per contract seed.
static var _hit_spots := {}


## Adds a source of candidates (see _sources).
static func add_source(c: Callable) -> void:
	if not c in _sources:
		_sources.append(c)


## Every objective there is now, most pressing first.
static func candidates(main: Main, view: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if view.is_empty() or main.places == null:
		return out
	var places := main.places
	if int(view.get("package_due", -1)) >= 0 and not places.drops.is_empty():
		_add(out, main._drop(), "Drop the package", "job", int(view.package_due))
	var crate: Dictionary = view.get("contraband", {})
	if not crate.is_empty() and not places.drops.is_empty():
		_add(out, main._crate_drop(), "Deliver Dorn's crate", "job", int(crate.get("due", -1)))
	var contract: Dictionary = view.get("contract", {})
	if not contract.is_empty() and main.hit_job != null:
		var seed := int(contract.seed)
		if not _hit_spots.has(seed):
			_hit_spots = {seed: main.hit_job.spot(contract)}
		_add(out, _hit_spots[seed], "Do the contract in %s" % Districts.name_of(contract.district), "hit", int(contract.get("due", -1)))
	var raid: Dictionary = view.get("raid", {})
	if not raid.is_empty() and main.raid_job != null:
		_add(out, main.raid_job.spot(raid.target), "Meet the raid on your %s" % Properties.target_name(raid.target), "hit", int(raid.get("due", -1)))
	for o: Variant in view.get("opportunities", []):
		if o is Dictionary and o.get("pos") is Vector3:
			_add(out, o.pos, String(o.get("name", o.get("brief", "Opportunity"))), "job", int(o.get("due", -1)))
	var blockers: Dictionary = view.get("heist_blockers", {})
	var next: Dictionary = view.get("heist_next", {})
	for id: String in next:
		var prep: String = next[id]
		if prep == "" or not prep in PREP_PLACES or _story_blocked(String(blockers.get(id, ""))):
			continue
		_add(out, places.get(PREP_PLACES[prep]), "%s: %s" % [Heists.LIST[id].name, Heists.PREPS[prep].name], "heist", -1)
	for m: Dictionary in view.get("story", []):
		var contact := _contact_id(String(m.get("contact", "")))
		if contact in STORY_PLACES:
			_add(out, places.get(STORY_PLACES[contact]), "%s: %s" % [m.contact, m.title], "story", -1)
	for source in _sources.duplicate():
		if not source.is_valid():
			_sources.erase(source)
			continue
		for c: Variant in source.call(main, view):
			if c is Dictionary and c.get("pos") is Vector3:
				_add(out, c.pos, String(c.get("label", "")), String(c.get("kind", "job")), int(c.get("due", -1)))
	var pin: Variant = main.get("custom_pin")
	if pin is Vector3 and pin != Vector3.ZERO:
		_add(out, pin, PIN_LABEL, "pin", -1)
	return out


## The objective `index` picks, the first when it is out of range; {} when there is none.
static func pick(list: Array[Dictionary], index: int) -> Dictionary:
	if list.is_empty():
		return {}
	return list[index] if index >= 0 and index < list.size() else list[0]


## The index after `index` in a list of `count`.
static func next_index(index: int, count: int) -> int:
	if count <= 0:
		return -1
	return (clampi(index, 0, count - 1) + 1) % count


## A compass point ("N", "NE"...) for the way from `from` to `to`: north is -z, east is +x.
static func compass(from: Vector3, to: Vector3) -> String:
	var d := Vector2(to.x - from.x, to.z - from.z)
	if d.length() < 0.5:
		return ""
	var bearing := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)
	return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(bearing / 45.0)) % 8]


## "Drop the package  230 m NE  by 14:00".
static func line(objective: Dictionary, from: Vector3) -> String:
	var parts: Array[String] = [objective.label, ("%d m %s" % [roundi(Main._flat(from, objective.pos)), compass(from, objective.pos)]).strip_edges()]
	if int(objective.due) >= 0:
		parts.append("by %s" % Main._clock(int(objective.due)))
	return "  ".join(parts)


static func _add(out: Array[Dictionary], pos: Variant, label: String, kind: String, due: int) -> void:
	# The greybox leaves city-only places (the payphone) at ZERO.
	if pos is Vector3 and pos != Vector3.ZERO:
		out.append({pos = pos, label = label, kind = kind, due = due})


## A heist the story hasn't opened yet shows no prep (Story's blocker texts, HustlerSim._story_blocker).
static func _story_blocked(blocker: String) -> bool:
	return blocker.begins_with("Nobody's put you onto") or blocker.contains("hasn't set this one up")


static func _contact_id(display: String) -> String:
	for id: String in Story.CONTACTS:
		if Story.name_of(id) == display:
			return id
	return ""
