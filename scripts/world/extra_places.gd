class_name ExtraPlaces
extends RefCounted
## Addresses for activities added after the fixed Places fields: each entry names the district it is in,
## what kind of spot it needs and its mark's label. The world finds each one a spot of its own when it
## makes its Places (District._place_extras: a seeded pick on that district's pavements or lots; the
## greybox: the first clear spot on rings round the middle), always clear of every other place, and keeps
## it in Places.extra.
## HustleDressing marks the entries with `mark` set.

## The kinds of spot: on the pavement in front of a building ("shopfront", "door"), in an open yard or
## lot ("yard"), or at the kerb where a car can stand ("kerb").
const KINDS: Array[String] = ["shopfront", "yard", "kerb", "door"]
## A new place is put at least this far (m) from every place already there.
const CLEAR := 12.0
## id -> {district (a Districts.LIST key), kind (one of KINDS), label (the mark's text), mark: bool}.
## Later activities add their entries here.
const LIST := {
	# DirectorJob: crew family debts are wired from here.
	"wire": {district = "old_town", kind = "shopfront", label = "Money wire", mark = true},
	# CustomerJob: each district's next customer waits here to be met.
	"hangout_old_town": {district = "old_town", kind = "door", label = "Hangout", mark = true},
	"hangout_downtown": {district = "downtown", kind = "door", label = "Hangout", mark = true},
	"hangout_docks": {district = "docks", kind = "door", label = "Hangout", mark = true},
	"hangout_suburbs": {district = "suburbs", kind = "door", label = "Hangout", mark = true},
	# BizJob: the businesses bought at the property office, marked (by BizJob) once owned.
	"biz_laundromat": {district = "old_town", kind = "shopfront", label = "Laundromat", mark = false},
	"biz_pizzeria": {district = "suburbs", kind = "shopfront", label = "Pizzeria", mark = false},
	"biz_taxi": {district = "docks", kind = "yard", label = "Taxi firm", mark = false},
	"biz_nightclub": {district = "downtown", kind = "door", label = "Nightclub", mark = false},
	# SafehouseJob: the doors of Properties.LIST's safehouses (Properties.PLACE_PREFIX + id). It marks them
	# itself, for sale or owned.
	"safehouse_bedsit": {district = "old_town", kind = "door", label = "Bedsit", mark = false},
	"safehouse_container_loft": {district = "docks", kind = "door", label = "Container loft", mark = false},
	"safehouse_house": {district = "suburbs", kind = "door", label = "House", mark = false},
	"safehouse_apartment": {district = "downtown", kind = "door", label = "Apartment", mark = false},
	# EvidenceJob: the precinct's back door to its records room (lose_evidence, by night).
	"precinct_back": {district = "downtown", kind = "door", label = "Precinct, back door", mark = true},
	# EvidenceJob: the task force's witness lives here; no mark, the tracker points at it while they're a threat.
	"witness_door": {district = "suburbs", kind = "door", label = "Witness", mark = false},
	# StashJob: each rival's stash house, a yard in their home district (Empire.RIVALS home).
	"stash_varga": {district = "docks", kind = "yard", label = "Stash house", mark = true},
	"stash_kings": {district = "downtown", kind = "yard", label = "Stash house", mark = true},
	# SnitchJob: the shark's cop parks here and takes a fall guy; the rat meets the task force at their
	# district's meet spot, beside an unmarked car (no marks: nobody advertises those).
	"cop_meet": {district = "old_town", kind = "kerb", label = "Shark's cop", mark = true},
	"meet_old_town": {district = "old_town", kind = "kerb", label = "Meet", mark = false},
	"meet_downtown": {district = "downtown", kind = "kerb", label = "Meet", mark = false},
	"meet_docks": {district = "docks", kind = "kerb", label = "Meet", mark = false},
	"meet_suburbs": {district = "suburbs", kind = "kerb", label = "Meet", mark = false},
	# CollectJob: each held district's row of shops paying protection (marked only while it is held).
	"payers_old_town": {district = "old_town", kind = "shopfront", label = "Protection", mark = false},
	"payers_downtown": {district = "downtown", kind = "shopfront", label = "Protection", mark = false},
	"payers_docks": {district = "docks", kind = "shopfront", label = "Protection", mark = false},
	"payers_suburbs": {district = "suburbs", kind = "shopfront", label = "Protection", mark = false},
	# PharmacyJob: the back room is broken into at night for cook precursors (Heists "pharmacy").
	"pharmacy": {district = "suburbs", kind = "shopfront", label = "Pharmacy", mark = true},
	# FenceDocksJob: a second fence in a docks yard, among the chop shop's.
	"fence_docks": {district = "docks", kind = "yard", label = "FENCE", mark = true},
	# ClothesJob: outfits are bought here (Wardrobe).
	"clothes": {district = "downtown", kind = "shopfront", label = "CLOTHES", mark = true},
	# FightJob: the fight ring's basement door; its BASEMENT mark is FightJob's own, lit at night only.
	"ring_door": {district = "docks", kind = "door", label = "BASEMENT", mark = false},
	# ModShopJob: kept cars tuned, any car resprayed.
	"mod_shop": {district = "old_town", kind = "shopfront", label = "MODS", mark = true},
	# ConsJob: cash machines for skimmers (Cons.ATMS, same ids and districts) and newsstands that take a fake note.
	"atm_0": {district = "old_town", kind = "kerb", label = "ATM", mark = false},
	"atm_1": {district = "old_town", kind = "kerb", label = "ATM", mark = false},
	"atm_2": {district = "old_town", kind = "kerb", label = "ATM", mark = false},
	"atm_3": {district = "downtown", kind = "kerb", label = "ATM", mark = false},
	"atm_4": {district = "downtown", kind = "kerb", label = "ATM", mark = false},
	"atm_5": {district = "downtown", kind = "kerb", label = "ATM", mark = false},
	"atm_6": {district = "docks", kind = "kerb", label = "ATM", mark = false},
	"atm_7": {district = "docks", kind = "kerb", label = "ATM", mark = false},
	"atm_8": {district = "suburbs", kind = "kerb", label = "ATM", mark = false},
	"atm_9": {district = "suburbs", kind = "kerb", label = "ATM", mark = false},
	"kiosk_downtown": {district = "downtown", kind = "shopfront", label = "NEWSSTAND", mark = true},
	"kiosk_docks": {district = "docks", kind = "shopfront", label = "NEWSSTAND", mark = true},
	"kiosk_suburbs": {district = "suburbs", kind = "shopfront", label = "NEWSSTAND", mark = true},
}


## LIST's ids in a fixed order, so every world places them the same way each time.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST:
		if valid(id):
			out.append(id)
	out.sort()
	return out


## Entry `id` is listed, of a known kind and in a known district (a push_error otherwise).
static func valid(id: String) -> bool:
	var entry: Dictionary = LIST.get(id, {})
	if entry.is_empty():
		return false
	if not entry.get("kind", "") in KINDS or not Districts.LIST.has(entry.get("district", "")):
		push_error("ExtraPlaces: %s needs a kind in %s and a Districts.LIST district" % [id, KINDS])
		return false
	return true


## A spot for entry `id` among `candidates`, at least CLEAR from every point in `taken`: the same pick
## every time for the same id and candidates. ZERO when none is clear.
static func pick(id: String, candidates: Array[Vector3], taken: Array[Vector3]) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var order := candidates.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Vector3 = order[i]
		order[i] = order[j]
		order[j] = swap
	for at: Vector3 in order:
		if clear(at, taken):
			return at
	return Vector3.ZERO


## `at` is at least CLEAR from every point in `taken`, on the ground.
static func clear(at: Vector3, taken: Array[Vector3]) -> bool:
	for other in taken:
		if Vector2(at.x - other.x, at.z - other.z).length() < CLEAR:
			return false
	return true


## Puts entry `id` into `p.extra` at a pick among `spots`, clear of every place `p` has so far (the
## extras put before it too). Worlds call it for each of ids(), in order.
static func put(p: Places, id: String, spots: Array[Vector3]) -> void:
	var entry: Dictionary = LIST[id]
	var at := pick(id, spots, p.points())
	if at == Vector3.ZERO:
		push_error("ExtraPlaces: no clear %s in %s for %s" % [entry.kind, entry.district, id])
		return
	p.extra[id] = at


## The mark's text for entry `id`, or "" when it gets no mark.
static func mark_label(id: String) -> String:
	var entry: Dictionary = LIST.get(id, {})
	return String(entry.get("label", id)) if entry.get("mark", false) else ""
