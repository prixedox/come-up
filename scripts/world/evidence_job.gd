class_name EvidenceJob
extends WorldJob
## The task force's case file in the world (CaseFile): the precinct's back door, where an indicted
## crew breaks in by night to lose the file (gig lose_evidence), and the witness's door, where the
## witness is leaned on (gig silence_witness, F) or paid off (G). Also the case's rows in the phone's
## City app, with the lawyer, the accountant, the defence and the witness's price as buttons, and the
## tracker's pointers to both doors while they matter.
##
## lose_evidence is the host's to run: once the gig is under way it starts a StealthRun of two guards
## walking round the door (routes along the pavement, cut short where a wall stands) and counts the
## SEARCH_S seconds any player spends at the door, searching the records room. Done: gig_finish. The
## guards raise the alarm: gig_fail, and every player by the precinct gets two stars. Guests see the
## search clock through {ev = "evidence", left}.

const PRECINCT := "precinct_back"
const WITNESS := "witness_door"
## Seconds of searching at the door the file takes to find.
const SEARCH_S := 30.0
## How close (m, on the ground) to the door a player searches.
const SEARCH_REACH := 3.0
## The longest leg (m) of a guard's walk out from the door.
const PATROL := 10.0
## A guard's walk keeps this far (m) from a wall it would hit.
const WALL_GAP := 1.0
## Players this close (m) to the precinct when the alarm rings are wanted.
const WANTED_REACH := 40.0
## Seconds at the witness's door it takes to make them forget.
const LEAN_S := 12.0
## How often (s) the host tells guests the search clock.
const SEND_S := 0.5

var run: StealthRun
## Host: seconds searched this run.
var _search := 0.0
## Host: this run's end was asked for (finish or fail); the view still says the gig is on till it catches up.
var _done := false
## Every peer: search seconds left, -1 when nobody's in.
var _left := -1.0
var _send_s := 0.0
## This player: seconds leaning on the witness, and whether the finish was asked for.
var _lean_s := 0.0
var _lean_sent := false


func setup(game: Main) -> void:
	super(game)
	name = "EvidenceJob"
	run = StealthRun.make(main, "precinct")
	run.pick_guards = 2
	run.pick_cameras = 0
	run.alarm.connect(_on_alarm)
	Objective.add_source(_objectives)


func spot(at: Vector3) -> String:
	# The stealth run's own spots (a ringing radio) come first.
	if run.active and run.spot(at) != "":
		return ""
	if near(at, main.places.extra_at(PRECINCT)):
		return "precinct"
	if near(at, main.places.extra_at(WITNESS)) and (int(_case().get("witness_due", -1)) >= 0 or _gig() == CaseFile.GIG_WITNESS):
		return "witness"
	return ""


func act(spot_id := "") -> void:
	if spot_id == "witness":
		if _gig() == CaseFile.GIG_WITNESS:
			main._say("Stay at the door and keep talking: %d s." % ceili(LEAN_S - _lean_s))
			return
		_lean_s = 0.0
		_lean_sent = false
		Net.request_op({op = "gig_start", gig = CaseFile.GIG_WITNESS})
		return
	if _gig() == CaseFile.GIG_EVIDENCE:
		main._say("Find the file: stay by the door, out of the guards' sight. %d s to go." % ceili(_left if _left >= 0.0 else SEARCH_S))
		return
	if int(_case().get("indictment_due", -1)) < 0:
		main._say("The precinct's back door. Nothing in there you need to lose. Yet.")
		return
	if not ShipmentJob.is_night(int(main.view.get("minute", 0))):
		main._say("Too many uniforms about by day. Come back after %02d:00." % (ShipmentJob.NIGHT_FROM / 60))
		return
	Net.request_op({op = "gig_start", gig = CaseFile.GIG_EVIDENCE})
	main._say("In through the back. Find your file by the records room (%d s), out of the guards' sight. Melee puts one down quietly." % roundi(SEARCH_S))


func second(spot_id := "") -> bool:
	if spot_id != "witness":
		return false
	Net.request_op({op = "case_pay_witness"})
	return true


func prompt(spot_id := "") -> String:
	var price := int(_case().get("prices", {}).get("witness", CaseFile.WITNESS_PRICE))
	if spot_id == "witness":
		if _gig() == CaseFile.GIG_WITNESS:
			return "Leaning on the witness: %d s. Stay at the door." % ceili(maxf(0.0, LEAN_S - _lean_s))
		return "F  Lean on the witness   G  Pay them off ($%d dirty)" % price
	if _gig() == CaseFile.GIG_EVIDENCE:
		return "Searching the records room: %d s left. Stay by the door, out of sight." % ceili(_left if _left >= 0.0 else SEARCH_S)
	if int(_case().get("indictment_due", -1)) >= 0:
		return "F  Break in and lose your file (night, 2 guards)"
	return "Precinct, back door"


func busy() -> bool:
	return _gig() == CaseFile.GIG_EVIDENCE and (run.active or _left >= 0.0)


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var c: Dictionary = view.get("ext", {}).get(CaseFile.KEY, {})
	if int(c.get("indictment_due", -1)) >= 0:
		lines.append("Indicted: trial on %s. Lose the file at the precinct's back door (night), or pay the defence (City)." % _day(int(c.indictment_due)))
	if int(c.get("witness_due", -1)) >= 0:
		lines.append("A witness testifies on %s: lean on them at their door in the Suburbs, or pay them off." % _day(int(c.witness_due)))
	return lines


func event_text(e: Dictionary) -> String:
	if not e.get("gig") in [CaseFile.GIG_WITNESS, CaseFile.GIG_EVIDENCE]:
		return ""
	match e.get("ev", ""):
		"gig_started":
			if e.gig == CaseFile.GIG_WITNESS:
				return "The witness opens the door on the chain. Keep them talking (%d s)." % roundi(LEAN_S)
			return "You're in the precinct's back corridor. The records room is by the door: %d s, and don't be seen." % roundi(SEARCH_S)
		"gig_failed":
			if e.gig == CaseFile.GIG_WITNESS:
				return "The witness shut the door on you. They'll still talk."
			return "No file tonight: you're out of the precinct with nothing." if not e.get("late", false) \
				else "Too slow: the night shift's back in the records room."
	# gig_done: CaseFile's own event (case_witness_silenced, case_evidence_lost) says what it did.
	return ""


func on_net_event(e: Dictionary) -> bool:
	if e.get("ev") != "evidence":
		return false
	_left = float(e.get("left", -1.0))
	return true


## Every peer: the guards caught someone. Two stars for whoever is by the precinct; the host fails the gig.
func _on_alarm(_reason: String) -> void:
	var door := main.places.extra_at(PRECINCT)
	if main.player != null and main.wanted != null and Main._flat(main.player.global_position, door) <= WANTED_REACH:
		main.wanted.report(Wanted.Crime.ASSAULT_OFFICER)
	if not Net.is_host_or_offline() or _done:
		return
	_done = true
	Net.request_op({op = "gig_fail", gig = CaseFile.GIG_EVIDENCE})
	_set_left(-1.0)
	# Not from inside the run's own alarm call: it is still walking its guards.
	run.stop.call_deferred()


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	_lean(delta)
	if Net.is_host_or_offline():
		_host_tick(delta)


## This player at the witness's door while the gig is on: LEAN_S there makes them forget.
func _lean(delta: float) -> void:
	if _gig() != CaseFile.GIG_WITNESS:
		_lean_s = 0.0
		_lean_sent = false
		return
	if _lean_sent:
		return
	if main.player.is_driving() or not near(main.player.global_position, main.places.extra_at(WITNESS)):
		_lean_s = 0.0
		return
	_lean_s += delta
	if _lean_s < LEAN_S:
		return
	_lean_sent = true
	Net.request_op({op = "gig_finish", gig = CaseFile.GIG_WITNESS, clean = 1.0})
	if not ShipmentJob.is_night(int(main.view.get("minute", 0))) and main.wanted != null:
		main.wanted.report(Wanted.Crime.ASSAULT)
		main._say("A neighbour saw you lean on them, and called it in.")


## Host: the break-in, while the lose_evidence gig is under way.
func _host_tick(delta: float) -> void:
	if _gig() != CaseFile.GIG_EVIDENCE:
		_done = false
		_search = 0.0
		if run.active:
			run.stop()
		if _left >= 0.0:
			_set_left(-1.0)
		return
	if _done:
		return
	if not run.active:
		_search = 0.0
		run.candidates = _routes()
		run.start()
		_set_left(SEARCH_S)
		return
	if run.alarmed:
		return
	if _anyone_at_door():
		_search += delta
	if _search >= SEARCH_S:
		_done = true
		Net.request_op({op = "gig_finish", gig = CaseFile.GIG_EVIDENCE, clean = run.clean_score()})
		run.stop()
		_set_left(-1.0)
		return
	_left = maxf(0.0, SEARCH_S - _search)
	_send_s -= delta
	if _send_s <= 0.0:
		_send_s = SEND_S
		Net.broadcast({ev = "evidence", left = _left})


## Host: the search clock, told to every guest.
func _set_left(left: float) -> void:
	_left = left
	_send_s = SEND_S
	Net.broadcast({ev = "evidence", left = left})


## Host: a player on foot within SEARCH_REACH of the door.
func _anyone_at_door() -> bool:
	var door := main.places.extra_at(PRECINCT)
	if not main.player.health.is_dead() and not main.player.is_driving() and Main._flat(main.player.global_position, door) <= SEARCH_REACH:
		return true
	for peer: int in main.puppets:
		var body: Node3D = main.puppets[peer].body
		if body != null and body.visible and Main._flat(body.global_position, door) <= SEARCH_REACH:
			return true
	return false


## The guards' walks round the door: along the pavement each way (x and z), and two L-shaped rounds
## through the door; every leg stops short of a wall. StealthRun picks two of them.
func _routes() -> Array:
	var door := main.places.extra_at(PRECINCT)
	var space := main.get_world_3d().direct_space_state
	var ends := {}
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		ends[dir] = door + dir * _clear(space, door, dir)
	return [
		{kind = "guard", route = [ends[Vector3.LEFT], ends[Vector3.RIGHT]]},
		{kind = "guard", route = [ends[Vector3.FORWARD], ends[Vector3.BACK]]},
		{kind = "guard", route = [ends[Vector3.LEFT], door, ends[Vector3.BACK]]},
		{kind = "guard", route = [ends[Vector3.RIGHT], door, ends[Vector3.FORWARD]]},
	]


## How far (m) a guard can walk from `from` along `dir` before a wall, up to PATROL.
static func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3) -> float:
	var eye := from + Vector3.UP * StealthGuard.CHEST
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * PATROL))
	if hit.is_empty():
		return PATROL
	return clampf(eye.distance_to(hit.position) - WALL_GAP, 0.5, PATROL)


## Objective candidates: the precinct while indicted, the witness's door while they're a threat.
func _objectives(_main: Main, view: Dictionary) -> Array:
	var out: Array = []
	var c: Dictionary = view.get("ext", {}).get(CaseFile.KEY, {})
	if int(c.get("indictment_due", -1)) >= 0 and main.places.extra_at(PRECINCT) != Vector3.ZERO:
		out.append({pos = main.places.extra_at(PRECINCT), label = "Lose your file at the precinct (night)", kind = "job",
			due = int(c.indictment_due)})
	if int(c.get("witness_due", -1)) >= 0 and main.places.extra_at(WITNESS) != Vector3.ZERO:
		out.append({pos = main.places.extra_at(WITNESS), label = "Deal with the witness", kind = "hit", due = int(c.witness_due)})
	return out


## The case's rows in the phone's City app, from `view` (Phone rows: text, colour, button, op).
static func city_rows(view: Dictionary) -> Array:
	var c: Dictionary = view.get("ext", {}).get(CaseFile.KEY, {})
	if c.is_empty():
		return []
	var now := int(view.get("minute", 0))
	var case_n := int(c.get("case", 0))
	var prices: Dictionary = c.get("prices", {})
	var rows: Array = [{text = "TASK FORCE", colour = Phone.COLOUR_HEAD}]
	var colour := Phone.COLOUR_BAD if case_n >= CaseFile.STEPS[2] else Phone.COLOUR_WARN if case_n >= CaseFile.STEPS[0] else Phone.COLOUR_TEXT
	rows.append({text = "Case %d/100   Paper trail %d/100" % [case_n, int(c.get("paper", 0))], colour = colour})
	if c.get("wiretap", false):
		rows.append({text = "  Your phones are tapped: some deals get seized.", colour = Phone.COLOUR_WARN})
	if String(c.get("frozen", "")) != "" and now < int(c.get("frozen_until", 0)):
		rows.append({text = "  The %s's accounts are frozen till %s: the fronts wash less." % [c.frozen_name, _day(int(c.frozen_until))],
			colour = Phone.COLOUR_WARN})
	if int(c.get("indictment_due", -1)) >= 0:
		rows.append({text = "  INDICTED: trial on %s." % _day(int(c.indictment_due)), colour = Phone.COLOUR_BAD})
		rows.append({text = "  Pay the lawyer for a defence, or lose the file at the precinct by night.",
			button = "Defence $%d clean" % int(prices.get("defence", CaseFile.DEFENCE_PRICE)), op = {op = "case_defend"}, colour = Phone.COLOUR_BAD})
	if int(c.get("witness_due", -1)) >= 0:
		rows.append({text = "  A witness testifies on %s. Lean on them at their door, or pay them off." % _day(int(c.witness_due)),
			button = "Pay $%d dirty" % int(prices.get("witness", CaseFile.WITNESS_PRICE)), op = {op = "case_pay_witness"}, colour = Phone.COLOUR_WARN})
	for who: String in CaseFile.RETAINERS:
		var on := bool(c.get(who, false))
		var what: String = "cuts what the task force gets on you" if who == "lawyer" else "halves the paper trail"
		rows.append({text = "  %s %s: %s" % [CaseFile.RETAINERS[who].name, what,
			"retained till %s" % _day(int(c.get("%s_until" % who, 0))) if on else "not retained"],
			button = "%s $%d/week" % ["Extend" if on else "Retain", int(prices.get(who, CaseFile.RETAINERS[who].price))],
			op = {op = "case_retain", who = who}, colour = Phone.COLOUR_TEXT if on else Phone.COLOUR_DIM})
	rows.append({text = "  This week: $%d spent clean, $%d covered by washing and takings." % [int(c.get("spent_week", 0)), int(c.get("covered_week", 0))],
		colour = Phone.COLOUR_DIM})
	return rows


## The case's block in the view.
func _case() -> Dictionary:
	return main.view.get("ext", {}).get(CaseFile.KEY, {})


## The gig under way, "" for none.
func _gig() -> String:
	return String(main.view.get("ext", {}).get("gigs", {}).get("active", ""))


static func _day(minute: int) -> String:
	return "day %d, %s" % [minute / HustlerConfig.MINUTES_PER_DAY + 1, Main._clock(minute)]
