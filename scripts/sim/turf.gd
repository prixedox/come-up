class_name Turf
extends SimModule
## Turf wars fought in person (plans/18-full-game-pass.md, turf-war). Two kinds:
## - defend: the director's "corner_contested" card sends an angry rival's men at one of the crew's
##   dealers. A player must get to that district's corner (Places.corners) before `due` and hold it
##   (TurfJob runs the waves). Held: control +HELD_GAIN and rep. Lost, or nobody came: the dealer is
##   robbed (RivalMoves.rob) and the crew loses LOST_CONTROL there.
## - attack: at a rival's front, with the crew's control in one of that rival's districts at least
##   ATTACK_FROM, turf_start opens a war for it (once per COOLDOWN_DAYS per district). Won: control
##   moves TAKEN from the rival to the crew and the rival's anger rises.
## Block "turf": {defend: war or {}, attack: war or {}, cooldowns: {district: first day it can start
## again}, won: int, lost: int}. A war: {district, rival, due (minute), fighting: bool, crew (the
## defended dealer's id, -1 for an attack)}.

const KEY := "turf"
## Game minutes from the card to the rival's men taking the corner.
const DEFEND_MINUTES := 180
## Game minutes an opened attack waits for its fight before it fizzles out as lost.
const ATTACK_MINUTES := 240
## Once a fight is under way, its war stands at least this many game minutes more.
const FIGHT_MINUTES := 300
## Rival anger that sends men at a corner (Director's RIVAL_ANGRY).
const ANGRY := 40
## A held corner wins this much control and this much rep.
const HELD_GAIN := 15
const HELD_REP := 40
## A lost corner costs this much control.
const LOST_CONTROL := 15
## Crew control needed in a district to open a war for it.
const ATTACK_FROM := 45
## Days between wars for one district.
const COOLDOWN_DAYS := 2
## A won war moves this much control, angers the rival this much and is worth this much rep.
const TAKEN := 25
const WAR_ANGER := 20
const WAR_REP := 60
## A lost war gives this much control back to the rival.
const WAR_LOST := 10
const KINDS: Array[String] = ["defend", "attack"]


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {defend = {}, attack = {}, cooldowns = {}, won = 0, lost = 0}


func read(d: Dictionary) -> bool:
	for kind in KINDS:
		var w: Variant = d.get(kind, {})
		if not w is Dictionary:
			return false
		d[kind] = _read_war(w)
	var cooldowns: Variant = d.get("cooldowns", {})
	if not cooldowns is Dictionary:
		return false
	var out := {}
	for district: Variant in cooldowns:
		if district is String and district in Empire.DISTRICTS and _number(cooldowns[district]):
			out[district] = int(cooldowns[district])
	d.cooldowns = out
	for field: String in ["won", "lost"]:
		d[field] = int(d.get(field, 0)) if _number(d.get(field, 0)) else 0
	return true


func ops() -> Array[String]:
	return ["turf_start", "turf_engage", "turf_done"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var district: Variant = op.get("district")
	if not (district is String and district in Empire.DISTRICTS):
		return "%s needs a district, got %s" % [name, str(district)]
	var t := _block(sim)
	match name:
		"turf_start":
			return _start(sim, t, district)
		"turf_engage":
			var w := _war(t, op, district)
			if w.is_empty():
				return "Nobody's fighting for %s." % Districts.name_of(district)
			w.fighting = true
			w.due = maxi(int(w.due), sim.state.minute + FIGHT_MINUTES)
			return ""
		_:
			if not op.get("won") is bool:
				return "turf_done needs won: true or false, got %s" % str(op.get("won"))
			var w := _war(t, op, district)
			if w.is_empty():
				return "Nobody's fighting for %s." % Districts.name_of(district)
			if op.won and not w.fighting:
				return "Nobody saw you fight for %s." % Districts.name_of(district)
			_end(sim, t, _kind_of(t, w), op.won)
			return ""


## A war nobody finished by its due is lost.
func minute(sim: HustlerSim) -> void:
	var t := _block(sim)
	for kind in KINDS:
		var w: Dictionary = t[kind]
		if not w.is_empty() and sim.state.minute >= int(w.due):
			_end(sim, t, kind, false, true)


func view(sim: HustlerSim) -> Dictionary:
	var t := _block(sim)
	var targets := {}
	for rival: String in Empire.RIVALS:
		targets[rival] = attack_target(sim, rival)
	return {defend = _war_view(t.defend), attack = _war_view(t.attack), targets = targets,
		cooldowns = t.cooldowns.duplicate(), won = t.won, lost = t.lost}


# --- the director's card ----------------------------------------------------------------

## Whether the "corner_contested" card can be dealt: no corner under attack yet, and a dealer working
## for the crew where an angry rival can reach them.
static func can_contest(sim: HustlerSim) -> bool:
	return sim.state.layer_won and _block(sim).defend.is_empty() and not _contested_dealers(sim).is_empty()


## The card played: an angry rival's men move on one of the crew's corners. Emits turf_contested.
static func contest(sim: HustlerSim) -> void:
	var t := _block(sim)
	var dealers := _contested_dealers(sim)
	if not t.defend.is_empty() or dealers.is_empty():
		return
	var person: Dictionary = dealers[sim._roll(0, dealers.size() - 1)]
	var district: String = person.corner
	var rival: String = Empire.DISTRICTS[district].rival
	t.defend = {district = district, rival = rival, due = sim.state.minute + DEFEND_MINUTES, fighting = false, crew = person.id}
	sim.events.append(_event("turf_contested", t.defend, {dealer = person.name, by = _clock(t.defend.due)}))


## Free, fit dealers on a corner whose rival is angry enough to move on it.
static func _contested_dealers(sim: HustlerSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for person: Dictionary in sim.state.crew:
		if person.task != "deal" or not person.corner in Empire.DISTRICTS:
			continue
		if person.jailed_until >= 0 or RivalMoves.benched(sim, person):
			continue
		var rival: String = Empire.DISTRICTS[person.corner].rival
		var r: Dictionary = sim.state.rivals.get(rival, {})
		if int(r.get("anger", 0)) >= ANGRY and int(r.get("truce_until", -1)) < sim.state.day():
			out.append(person)
	return out


# --- the police card ---------------------------------------------------------------------

## The district with the most heat (HustlerState.heat_by), for the director's police operation.
static func hottest(sim: HustlerSim) -> String:
	var best := "old_town"
	var most := -1
	for district: String in Districts.LIST:
		var heat := int(sim.state.heat_by.get(district, sim.state.heat))
		if heat > most:
			most = heat
			best = district
	return best


# --- attacks ------------------------------------------------------------------------------

## The district a war on `rival` would be for now (theirs, crew control ATTACK_FROM or more, off
## cooldown; the one the crew holds least), or "".
static func attack_target(sim: HustlerSim, rival: String) -> String:
	if not sim.state.layer_won or not rival in Empire.RIVALS:
		return ""
	var t := _block(sim)
	if not t.attack.is_empty():
		return ""
	var best := ""
	for district: String in Empire.DISTRICTS:
		if Empire.DISTRICTS[district].rival != rival or _start_blocker(sim, t, district) != "":
			continue
		if best == "" or sim.state.territory[district].crew < sim.state.territory[best].crew:
			best = district
	return best


static func _start(sim: HustlerSim, t: Dictionary, district: String) -> String:
	if not sim.state.layer_won:
		return "Nobody knows you yet. Pay off the shark first."
	if not t.attack.is_empty():
		return "You're already at war for %s." % Districts.name_of(t.attack.district)
	var why := _start_blocker(sim, t, district)
	if why != "":
		return why
	var rival: String = Empire.DISTRICTS[district].rival
	var r: Dictionary = sim.state.rivals[rival]
	r.truce_until = -1
	t.cooldowns[district] = sim.state.day() + COOLDOWN_DAYS
	t.attack = {district = district, rival = rival, due = sim.state.minute + ATTACK_MINUTES, fighting = false, crew = -1}
	sim._add_heat(4, district)
	sim.events.append(_event("turf_war", t.attack, {by = _clock(t.attack.due)}))
	return ""


static func _start_blocker(sim: HustlerSim, t: Dictionary, district: String) -> String:
	var crew := int(sim.state.territory[district].crew)
	if crew < ATTACK_FROM:
		return "Your crew's too thin in %s (%d/%d) to start a war there." % [Districts.name_of(district), crew, ATTACK_FROM]
	if int(sim.state.territory[district].rival) <= 0:
		return "Nobody's left to fight in %s." % Districts.name_of(district)
	if sim.state.day() < int(t.cooldowns.get(district, 0)):
		return "Your people need a breather after the last fight for %s." % Districts.name_of(district)
	return ""


# --- endings ------------------------------------------------------------------------------

static func _end(sim: HustlerSim, t: Dictionary, kind: String, won: bool, late := false) -> void:
	var w: Dictionary = t[kind]
	t[kind] = {}
	var district: String = w.district
	var rival: String = w.rival
	var territory: Dictionary = sim.state.territory[district]
	var r: Dictionary = sim.state.rivals[rival]
	if won:
		t.won += 1
		if kind == "defend":
			Empire.gain(sim, district, HELD_GAIN)
			r.anger = maxi(0, r.anger - 10)
			Rep.add(sim, HELD_REP)
			sim.events.append(_event("turf_won", w, {kind = kind,
				outcome = "your dealer is safe and the street saw it: control +%d (%d now)." % [HELD_GAIN, territory.crew]}))
		else:
			Empire.gain(sim, district, TAKEN)
			r.anger = mini(100, r.anger + WAR_ANGER)
			Rep.add(sim, WAR_REP)
			sim.events.append(_event("turf_won", w, {kind = kind,
				outcome = "the street's yours: control +%d (%d now). They won't forget it." % [TAKEN, territory.crew]}))
		return
	t.lost += 1
	var moved := mini(int(territory.crew), LOST_CONTROL if kind == "defend" else WAR_LOST)
	territory.crew -= moved
	territory.rival = mini(100 - territory.crew, territory.rival + moved)
	var outcome := ""
	if kind == "defend":
		var person := sim.crew_member(int(w.crew))
		if not person.is_empty():
			RivalMoves.rob(sim, person, sim._best_stock(), RivalMoves.ROB_CASH, rival)
		outcome = "%s the corner: control -%d (%d now)." % ["nobody came, so they took" if late else "they took", moved, territory.crew]
	else:
		outcome = "%s: control -%d (%d now)." % ["the war fizzled out" if late else "your people broke and ran", moved, territory.crew]
	sim.events.append(_event("turf_lost", w, {kind = kind, late = late, outcome = outcome}))


# --- helpers ------------------------------------------------------------------------------

static func _block(sim: HustlerSim) -> Dictionary:
	var t := SimModule.data(sim, KEY)
	for kind in KINDS:
		if not t.get(kind) is Dictionary:
			t[kind] = {}
	if not t.get("cooldowns") is Dictionary:
		t.cooldowns = {}
	for field: String in ["won", "lost"]:
		if not _number(t.get(field)):
			t[field] = 0
	return t


## The war a turf_engage/turf_done names: its `kind` if given, else the defence then the attack, for
## `district`; {} for none.
static func _war(t: Dictionary, op: Dictionary, district: String) -> Dictionary:
	var kinds: Array[String] = KINDS.duplicate()
	if op.get("kind") is String and op.kind in KINDS:
		kinds.assign([String(op.kind)])
	for kind in kinds:
		if not t[kind].is_empty() and t[kind].district == district:
			return t[kind]
	return {}


static func _kind_of(t: Dictionary, w: Dictionary) -> String:
	return "defend" if is_same(t.defend, w) else "attack"


static func _read_war(w: Dictionary) -> Dictionary:
	if w.is_empty():
		return {}
	if not (w.get("district") in Empire.DISTRICTS and _number(w.get("due"))):
		return {}
	var district: String = w.district
	return {district = district, rival = Empire.DISTRICTS[district].rival, due = int(w.due),
		fighting = w.get("fighting") is bool and w.fighting, crew = int(w.get("crew", -1)) if _number(w.get("crew", -1)) else -1}


static func _war_view(w: Dictionary) -> Dictionary:
	if w.is_empty():
		return {}
	return {district = w.district, rival = w.rival, due = w.due, fighting = w.fighting}


## Event `ev` about war `w`, with the names its texts need, plus `extra`.
static func _event(ev: String, w: Dictionary, extra: Dictionary) -> Dictionary:
	var e := {ev = ev, district = w.district, district_name = Districts.name_of(w.district), rival = w.rival,
		rival_name = String(Empire.RIVALS[w.rival].name).capitalize(), front = Empire.RIVALS[w.rival].front}
	e.merge(extra)
	return e


static func _clock(minute: int) -> String:
	var m := minute % HustlerConfig.MINUTES_PER_DAY
	return "%02d:%02d" % [m / 60, m % 60]


static func _number(v: Variant) -> bool:
	return v is float or v is int
