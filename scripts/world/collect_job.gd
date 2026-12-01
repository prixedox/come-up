class_name CollectJob
extends WorldJob
## Protection rounds and loan-sharking in the world (Protection is the sim side). In every district the
## crew holds, a row of Protection.PAYERS shopkeepers stands at its ExtraPlaces "payers_<district>"
## spot, each behind a small mark: F collects the week's envelope (collect). One who refuses is made to
## pay by keeping a gun on them for AIM_PAYER_S (collect_force "aim"), or let off with G ("forgive").
## A borrower who defaulted waits near their district's corner under a red beacon for a couple of days:
## a gun on them for AIM_DEBTOR_S collects (loan_collect "scare"); killing them writes the loan off.
## Everything is built from the synced view, so every co-op player sees the same shops and debtors, and
## every change goes through Net.request_op to the host. The phone's Loans app lends and lists.

## Metres between the shops of a row, along the street.
const PAYER_GAP := 5.0
## A shopkeeper stands this far behind their mark, in their doorway.
const PAYER_BACK := 1.5
## A defaulter hangs about this far along the street from their district's dealing corner.
const DEBTOR_FROM_CORNER := 7.0
const DEBTOR_GAP := 1.5
## Seconds a gun has to stay on a refusing shopkeeper, and on a defaulter.
const AIM_PAYER_S := 5.0
const AIM_DEBTOR_S := 3.0
## How often (s) the view is checked for held districts, payers' states and defaulters.
const CHECK_S := 0.5
const TAG_RANGE := 15.0
const MARK_COLOURS := {
	"due": Color(0.89, 0.73, 0.23, 0.35), "refused": Color(0.94, 0.42, 0.36, 0.4),
	"paid": Color(0.5, 0.88, 0.54, 0.2), "forgiven": Color(0.6, 0.65, 0.7, 0.2),
}
const STATE_TAGS := {"due": "", "refused": " (refusing)", "paid": " (paid)", "forgiven": " (let off)"}

## Payers standing now: {district, i, at: Vector3, ped: Pedestrian, label: Label3D, pad: StandardMaterial3D}.
var _payers: Array[Dictionary] = []
## Defaulters standing now: {id, at: Vector3, ped: Pedestrian, beacon: Beacon}.
var _debtors: Array[Dictionary] = []
var _root: Node3D
var _hash := 0
var _check_s := 0.0
## Seconds left with the gun on _aim_target, or -1 when nobody's being leaned on.
var _aim_s := -1.0
var _aim_target := ""
## Once a lean-on is over (done or called off), the gun has to come down before the next.
var _aim_over := false
## Loans whose dead debtor this player already reported.
var _dead_sent := {}


func setup(game: Main) -> void:
	super(game)
	name = "CollectJob"
	_root = Node3D.new()
	_root.name = "CollectWorld"
	add_child(_root)
	# After the phone's own apps (Main builds the phone after registering its jobs).
	_add_app.call_deferred()
	Objective.add_source(_objectives)
	MapData.add_source(_icons)


func _add_app() -> void:
	Phone.add_app("loans", "Loans", _app)


# --- reading the view ----------------------------------------------------------------

## Protection's block of `view`, or {}.
static func block(view: Dictionary) -> Dictionary:
	return view.get("ext", {}).get(Protection.KEY, {})


## Whether the crew holds `district` in `view` (only once the Boss layer is on).
static func held(view: Dictionary, district: String) -> bool:
	return view.get("layer_won", false) and int(view.get("territory", {}).get(district, {}).get("crew", 0)) >= Empire.HOLD


## Held districts in `view`, in Empire.DISTRICTS order.
static func held_districts(view: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for d: String in Empire.DISTRICTS:
		if held(view, d):
			out.append(d)
	return out


## Defaulted loans in `view`.
static func defaulters(view: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for loan: Variant in block(view).get("loans", []):
		if loan is Dictionary and loan.get("state") == "default":
			out.append(loan)
	return out


## Payer `i` of `district` from the view: {name, seed, state, amount}, or {}.
func _payer(district: String, i: int) -> Dictionary:
	var row: Array = block(main.view).get("payers", {}).get(district, [])
	return row[i] if i >= 0 and i < row.size() else {}


func _loan(id: int) -> Dictionary:
	for loan in defaulters(main.view):
		if int(loan.id) == id:
			return loan
	return {}


# --- where they stand ----------------------------------------------------------------

## Payer `i`'s mark in `district`: along the street from the row's spot; ZERO when the world has none.
func payer_at(district: String, i: int) -> Vector3:
	if main.places == null:
		return Vector3.ZERO
	var base := main.places.extra_at("payers_" + district)
	if base == Vector3.ZERO:
		return Vector3.ZERO
	return base + CrewBodies._side(base, main.places) * (i - (Protection.PAYERS - 1) / 2.0) * PAYER_GAP


## Where defaulter number `n` of `district` waits: down the street from its corner.
func debtor_at(district: String, n: int) -> Vector3:
	if main.places == null:
		return Vector3.ZERO
	var corner: Vector3 = main.places.corners.get(district, Vector3.ZERO)
	if corner == Vector3.ZERO:
		corner = main.places.extra_at("payers_" + district)
	if corner == Vector3.ZERO:
		corner = main.places.fixer
	return corner - CrewBodies._side(corner, main.places) * (DEBTOR_FROM_CORNER + DEBTOR_GAP * n)


## Each defaulter's spot by loan id, from the view.
func _debtor_spots(view: Dictionary) -> Dictionary:
	var out := {}
	var per := {}
	for loan in defaulters(view):
		var d := String(loan.district)
		var n: int = per.get(d, 0)
		per[d] = n + 1
		out[int(loan.id)] = debtor_at(d, n)
	return out


# --- the world -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if main == null or main.player == null or main.places == null:
		return
	for d: Dictionary in _debtors:
		if d.beacon != null:
			(d.beacon as Beacon).show_at(d.at, "hit", main.player.global_position)
	_tick_aim(delta)
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	var h := _hash_of(main.view)
	if h != _hash:
		_hash = h
		_rebuild()
	_refresh_payers()
	_report_dead()


## What decides who stands where: the held districts and the defaulters.
static func _hash_of(view: Dictionary) -> int:
	var key := [held_districts(view)]
	for loan in defaulters(view):
		key.append([loan.id, loan.district, loan.get("seed", 0)])
	return hash(key)


func _rebuild() -> void:
	for child in _root.get_children():
		child.queue_free()
	_payers.clear()
	_debtors.clear()
	var view := main.view
	var spots: Array[Dictionary] = []
	for d in held_districts(view):
		for i in Protection.PAYERS:
			var at := payer_at(d, i)
			if at == Vector3.ZERO:
				continue
			var yaw := CrewBodies._yaw_to_street(at, main.places)
			var stand := at + Vector3(sin(yaw), 0, cos(yaw)) * PAYER_BACK
			spots.append({kind = "payer", district = d, i = i, at = at, stand = stand, yaw = yaw,
				seed = int(_payer(d, i).get("seed", i + 1)), tag = String(_payer(d, i).get("name", "Shop"))})
	var debtor_spots := _debtor_spots(view)
	for loan in defaulters(view):
		var at: Vector3 = debtor_spots[int(loan.id)]
		spots.append({kind = "debtor", id = int(loan.id), at = at, stand = at, yaw = CrewBodies._yaw_to_street(at, main.places),
			seed = int(loan.get("seed", loan.id)), tag = "%s (owes $%d)" % [loan.name, int(loan.owed)]})
	if spots.is_empty():
		return
	# Each person is held on their own one-node walk graph: they never wander, and a fright has nowhere to send them.
	var walk := WalkGraph.new()
	for s: Dictionary in spots:
		walk.points.append(Vector2(s.stand.x, s.stand.z))
		walk.neighbours.append(PackedInt32Array([walk.points.size() - 1]))
	for n in spots.size():
		var s: Dictionary = spots[n]
		var ped := Pedestrian.spawn(walk, n, s.seed)
		ped.name = "Collect_%d" % n
		ped.hold = true
		ped.tough = false
		ped.onlooked = main.player
		ped.crime_log = main.crime_log
		_root.add_child(ped)
		ped.global_position = s.stand + Vector3(0, GroundBuilder.KERB_HEIGHT + 0.05, 0)
		ped.face(s.yaw)
		CrewBodies._tag(ped, s.tag)
		if s.kind == "payer":
			var pad := _pad(s.at)
			_payers.append({district = s.district, i = s.i, at = s.at, ped = ped, yaw = s.yaw, pad = pad,
				label = ped.get_child(ped.get_child_count() - 1) as Label3D})
		else:
			var beacon := Beacon.new()
			_root.add_child(beacon)
			_debtors.append({id = s.id, at = s.at, ped = ped, yaw = s.yaw, beacon = beacon})


## A flat disc at `at` the size of every mark's reach; its colour tells how the shop stands.
func _pad(at: Vector3) -> StandardMaterial3D:
	var disc := CylinderMesh.new()
	disc.top_radius = Places.REACH * 0.6
	disc.bottom_radius = Places.REACH * 0.6
	disc.height = 0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = MARK_COLOURS.due
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material = mat
	var pad := MeshInstance3D.new()
	pad.mesh = disc
	_root.add_child(pad)
	pad.global_position = at + Vector3(0, 0.03, 0)
	return mat


## Each shop's mark colour and name tag from its state this week; everyone back on their spot facing the street.
func _refresh_payers() -> void:
	for p: Dictionary in _payers:
		var payer := _payer(p.district, p.i)
		var state := String(payer.get("state", "due"))
		(p.pad as StandardMaterial3D).albedo_color = MARK_COLOURS.get(state, MARK_COLOURS.due)
		if is_instance_valid(p.label):
			(p.label as Label3D).text = String(payer.get("name", "Shop")) + String(STATE_TAGS.get(state, ""))
	for list: Array in [_payers, _debtors]:
		for p: Dictionary in list:
			var ped: Pedestrian = p.ped if is_instance_valid(p.ped) else null
			if ped != null and not ped.is_dead() and not ped.is_down() and not ped.is_fighting():
				ped.face(p.yaw)


## A defaulter this player killed: the loan is written off (once).
func _report_dead() -> void:
	for d: Dictionary in _debtors:
		if is_instance_valid(d.ped) and (d.ped as Pedestrian).is_dead() and not _dead_sent.has(d.id):
			_dead_sent[d.id] = true
			Net.request_op({op = "loan_collect", id = d.id, how = "dead"})


# --- leaning on people ---------------------------------------------------------------

## A gun up, on foot: what a lean-on needs.
func _aiming_gun() -> bool:
	return main.arsenal != null and main.arsenal.aiming and WeaponSpecs.get_spec(main.arsenal.current).kind == &"hitscan" \
		and main.seat.car == null


## The spot of a refusing shopkeeper or a defaulter in reach, alive, or "".
func _lean_target() -> String:
	var where := spot(main.player.global_position)
	if where.begins_with("payer:"):
		var p := _standing(where)
		if not p.is_empty() and String(_payer(p.district, p.i).get("state", "")) == "refused" and _alive(p):
			return where
	elif where.begins_with("debtor:"):
		var d := _standing(where)
		if not d.is_empty() and _alive(d):
			return where
	return ""


func _tick_aim(delta: float) -> void:
	var aiming := _aiming_gun()
	if _aim_over:
		_aim_over = aiming
		return
	var target := _lean_target() if aiming else ""
	if _aim_s < 0.0:
		if target == "":
			return
		_aim_target = target
		if target.begins_with("payer:"):
			_aim_s = AIM_PAYER_S
			main._say("\"All right, all right! Put that away!\" Keep the gun on them.")
		else:
			_aim_s = AIM_DEBTOR_S
			main._say("\"Wait! I've got it, I've got it!\" Keep the gun on them.")
		return
	if target != _aim_target:
		_aim_s = -1.0
		_aim_over = aiming
		main._say("They backed off and the moment's gone.")
		return
	_aim_s -= delta
	if _aim_s > 0.0:
		return
	_aim_s = -1.0
	_aim_over = true
	if target.begins_with("payer:"):
		var p := _standing(target)
		Net.request_op({op = "collect_force", district = p.district, i = p.i, how = "aim"})
	else:
		Net.request_op({op = "loan_collect", id = target.get_slice(":", 1).to_int(), how = "scare"})


## The standing payer or debtor entry a spot id names, or {}.
func _standing(spot_id: String) -> Dictionary:
	if spot_id.begins_with("payer:"):
		var d := spot_id.get_slice(":", 1)
		var i := spot_id.get_slice(":", 2).to_int()
		for p: Dictionary in _payers:
			if p.district == d and p.i == i:
				return p
	elif spot_id.begins_with("debtor:"):
		var id := spot_id.get_slice(":", 1).to_int()
		for d: Dictionary in _debtors:
			if d.id == id:
				return d
	return {}


static func _alive(entry: Dictionary) -> bool:
	return is_instance_valid(entry.ped) and not (entry.ped as Pedestrian).is_dead()


# --- WorldJob ----------------------------------------------------------------------------

func spot(at: Vector3) -> String:
	var best := Places.REACH
	var out := ""
	for p: Dictionary in _payers:
		var d := Main._flat(at, p.at)
		if d <= best:
			best = d
			out = "payer:%s:%d" % [p.district, p.i]
	for d: Dictionary in _debtors:
		var dist := Main._flat(at, d.at)
		if dist <= best and _alive(d):
			best = dist
			out = "debtor:%d" % d.id
	return out


func act(spot_id := "") -> void:
	if spot_id.begins_with("debtor:"):
		var loan := _loan(spot_id.get_slice(":", 1).to_int())
		if not loan.is_empty():
			main._say("%s: \"I'll have it next week, I swear!\" They owe you $%d. A gun on them will find it faster." % [loan.name, int(loan.owed)])
		return
	var p := _standing(spot_id)
	if p.is_empty():
		return
	var payer := _payer(p.district, p.i)
	match String(payer.get("state", "")):
		"due":
			Net.request_op({op = "collect", district = p.district, i = p.i})
		"refused":
			main._say("%s won't pay. Keep a gun on them for %d s, or G to let it go this week." % [payer.name, int(AIM_PAYER_S)])
		"paid":
			main._say("%s: \"I paid this week. Come back next week.\"" % payer.name)
		"forgiven":
			main._say("%s: \"Thank you. I won't forget it.\"" % payer.name)


func second(spot_id := "") -> bool:
	if not spot_id.begins_with("payer:"):
		return false
	var p := _standing(spot_id)
	if p.is_empty() or String(_payer(p.district, p.i).get("state", "")) != "refused":
		return false
	Net.request_op({op = "collect_force", district = p.district, i = p.i, how = "forgive"})
	return true


func prompt(spot_id := "") -> String:
	if _aim_s >= 0.0 and spot_id == _aim_target:
		return "Keep the gun on them: %.1f s" % _aim_s
	if spot_id.begins_with("debtor:"):
		var loan := _loan(spot_id.get_slice(":", 1).to_int())
		if loan.is_empty():
			return ""
		return "%s owes you $%d: aim a gun at them %d s to collect  ·  F  Talk" % [loan.name, int(loan.owed), int(AIM_DEBTOR_S)]
	var p := _standing(spot_id)
	if p.is_empty():
		return ""
	var payer := _payer(p.district, p.i)
	match String(payer.get("state", "")):
		"due":
			return "F  Collect $%d protection from %s" % [int(payer.amount), payer.name]
		"refused":
			return "%s refuses: aim a gun at them %d s to make them pay $%d  ·  G  Let it go" % [payer.name, int(AIM_PAYER_S),
				roundi(int(payer.amount) * Protection.AIM_MULT)]
		"paid":
			return "%s: paid up this week" % payer.name
		"forgiven":
			return "%s: let off this week" % payer.name
	return ""


func busy() -> bool:
	return _aim_s >= 0.0


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var b := block(view)
	if b.is_empty():
		return lines
	for d in held_districts(view):
		var left := _left(b, d)
		if left > 0:
			lines.append("Protection: %d of %d shops in %s still to pay, by %s." % [left, Protection.PAYERS, Districts.name_of(d),
				Main._clock(int(b.get("week_end", 0)))])
	for loan in defaulters(view):
		lines.append("Debtor: %s owes $%d, lying low in %s till the end of day %d (red beacon)." % [loan.name, int(loan.owed),
			Districts.name_of(loan.district), int(loan.until) + 1])
	return lines


## Shops in `district` not settled this week, from the view's block `b`.
static func _left(b: Dictionary, district: String) -> int:
	var out := 0
	for p: Variant in b.get("payers", {}).get(district, []):
		if p is Dictionary and p.get("state") in ["due", "refused"]:
			out += 1
	return out


# --- phone, objectives, map ----------------------------------------------------------

## The Loans app: protection rounds in held districts, defaulters, loans out and who wants to borrow.
func _app(view: Dictionary) -> Array:
	var rows := []
	var b := block(view)
	if b.is_empty():
		return [{text = "Nothing yet.", colour = Phone.COLOUR_DIM}]
	rows.append({text = "PROTECTION", colour = Phone.COLOUR_HEAD})
	var held_list := held_districts(view)
	if held_list.is_empty():
		rows.append({text = "Hold a district (60%) and its shops pay you a weekly envelope, collected in person.", colour = Phone.COLOUR_DIM})
	for d in held_list:
		var slack := int(b.get("slack_until", {}).get(d, -1))
		var row := {text = "%s: %d/%d to collect, $%d each. Goodwill %d, refusals ~%d%%." % [Districts.name_of(d), _left(b, d),
			Protection.PAYERS, Protection.weekly(d), int(b.get("goodwill", {}).get(d, 50)), int(b.get("refuse", {}).get(d, 0))]}
		if slack >= int(view.get("minute", 0)) / HustlerConfig.MINUTES_PER_DAY:
			row.text += " Takings down a quarter till day %d." % (slack + 1)
			row.colour = Phone.COLOUR_WARN
		var at := payer_at(d, 0) if main != null else Vector3.ZERO
		if at != Vector3.ZERO:
			row.track = at
		rows.append(row)
	rows.append({text = "LOANS (lent $%d, collected $%d all told)" % [int(b.get("lent", 0)), int(b.get("collected", 0))], colour = Phone.COLOUR_HEAD})
	var spots := _debtor_spots(view) if main != null else {}
	for loan: Variant in b.get("loans", []):
		if not loan is Dictionary:
			continue
		if loan.state == "default":
			var row := {text = "%s owes $%d and is dodging you in %s till the end of day %d." % [loan.name, int(loan.owed),
				Districts.name_of(loan.district), int(loan.until) + 1], colour = Phone.COLOUR_BAD}
			if spots.has(int(loan.id)):
				row.track = spots[int(loan.id)]
			rows.append(row)
		else:
			rows.append("%s: $%d out, $%d back on day %d." % [loan.name, int(loan.amount), int(loan.owed), int(loan.due) + 1])
	if not view.get("layer_won", false):
		rows.append({text = "Nobody borrows from someone still owing the shark.", colour = Phone.COLOUR_DIM})
		return rows
	var offers: Array = b.get("offers", [])
	if offers.is_empty():
		rows.append({text = "Nobody else is asking this week.", colour = Phone.COLOUR_DIM})
	for o: Variant in offers:
		if not o is Dictionary:
			continue
		rows.append({text = "%s, %s, wants $%d for %d days at %d%%. %s risk." % [o.name, o.get("who", "someone"), int(o.amount),
			Protection.LOAN_DAYS, roundi(float(o.rate) * 100.0), _risk_word(float(o.risk))],
			op = {op = "loan_make", borrower = int(o.id)}, button = "Lend $%d" % int(o.amount)})
	return rows


static func _risk_word(risk: float) -> String:
	return "Low" if risk < 0.2 else "Some" if risk < 0.35 else "High"


## Objective candidates: an unfinished protection round per held district, each defaulter.
func _objectives(_main: Main, view: Dictionary) -> Array:
	var out := []
	var b := block(view)
	if b.is_empty() or main == null or main.places == null:
		return out
	for d in held_districts(view):
		var row: Array = b.get("payers", {}).get(d, [])
		for i in row.size():
			if row[i] is Dictionary and row[i].get("state") in ["due", "refused"]:
				var at := payer_at(d, i)
				if at != Vector3.ZERO:
					out.append({pos = at, label = "Protection round in %s (%d left)" % [Districts.name_of(d), _left(b, d)],
						kind = "job", due = int(b.get("week_end", -1))})
				break
	var spots := _debtor_spots(view)
	for loan in defaulters(view):
		out.append({pos = spots[int(loan.id)], label = "Collect $%d from %s" % [int(loan.owed), loan.name], kind = "hit",
			due = (int(loan.until) + 1) * HustlerConfig.MINUTES_PER_DAY})
	return out


## Map icons: each held district's row of shops, each defaulter.
func _icons(view: Dictionary) -> Array:
	var out := []
	if main == null or main.places == null:
		return out
	for d in held_districts(view):
		var at := main.places.extra_at("payers_" + d)
		if at != Vector3.ZERO:
			out.append({pos = at, glyph = "P", category = "rackets", label = "Protection: %s" % Districts.name_of(d)})
	var spots := _debtor_spots(view)
	for loan in defaulters(view):
		out.append({pos = spots[int(loan.id)], glyph = "!", colour = Color(1.0, 0.3, 0.25), category = "rackets",
			label = "%s owes $%d" % [loan.name, int(loan.owed)]})
	return out
