class_name Informant
extends SimModule
## The informant hunt (plans/18-full-game-pass.md, informant-hunt). Once the investigation reaches its
## informant step, someone close to the crew is talking: a disloyal, greedy worker, or with none of
## those a buyer or a hanger-on. Three names come up, one of them the rat. The street gives one true and
## one false hint about the rat each day; at night (SnitchJob) the three walk the town and the rat
## goes to meet the task force, so a careful tail tells them apart. The crew deals with a suspect by
## silencing, paying or framing them (informant_handle), and can hand any worker to the shark's cop as a
## fall guy (scapegoat). Block "snitch":
## {hunt: {} or {source_kind: "crew"|"customer"|"outsider", source_id: suspect id of the rat,
##   suspects: [{id: "c<crew id>" or "s<n>", name, kind, crew: crew id or -1, seed, district, tells: [2 CLUES
##   indices], tailed: bool, cleared: bool, revealed: bool}], found: bool, started: minute, clues: [[a, b]]},
##  relapse: {} or {day, kind, crew, name, seed} (a paid-off rat who may talk again),
##  next_day: no new hunt before this day, found: rats dealt with so far}.

const KEY := "snitch"
## The investigation step at which an informant is talking (HustlerState.investigation).
const STEP := 3
## Below this step the task force has dropped it and the hunt closes.
const QUIET_BELOW := 2
## A worker under this loyalty can be the one talking, picked by greed.
const DISLOYAL := 0.5
const SUSPECTS := 3
## What the street notices about people; each suspect gets two of these.
const CLUES: Array[String] = [
	"was seen by the station at night",
	"bought a new car out of nowhere",
	"asked where the garage keys are kept",
	"pays for rounds with fresh notes",
	"carries a second phone",
	"stopped showing up at the card game",
	"has a cousin in uniform",
	"got out of a cell far too quickly",
	"asks a lot about who buys what",
	"moved flats last week",
	"takes calls outside, every time",
	"was seen in a parked car with a stranger",
]
## How the suspects other than crew read on the phone and in messages.
const KIND_NAMES := {"crew": "crew", "customer": "a regular buyer", "outsider": "a hanger-on"}
const HOWS: Array[String] = ["silence", "pay", "frame"]
## Silenced, the right one: heat off every district. The wrong one: the crew's trust and more heat.
const SILENCE_HEAT := 10
const WRONG_LOYALTY := 0.15
const WRONG_HEAT := 15
## Paying a rat off: what it costs (dirty), how soon they may talk again and how likely.
const PAY := 1500
const RELAPSE_DAYS := 7
const RELAPSE_PERCENT := 30
## Framing plants this much product on them, and the street rates it.
const FRAME_UNITS := 5
const FRAME_REP := 20
## A fall guy for the shark's cop: refused under this heat, heat off every district, the crew's trust.
const SCAPEGOAT_MIN_HEAT := 20
const SCAPEGOAT_HEAT := 30
const SCAPEGOAT_LOYALTY := 0.1
const SCAPEGOAT_LOYALTY_JUDGE := 0.05
## After a hunt closes, a new one waits this many days.
const REST_DAYS := 2
## Clues kept for the phone.
const CLUES_KEPT := 4


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {hunt = {}, relapse = {}, next_day = 0, found = 0}


func read(d: Dictionary) -> bool:
	if not (_num(d.get("next_day", 0)) and _num(d.get("found", 0))):
		return false
	d.next_day = int(d.get("next_day", 0))
	d.found = maxi(0, int(d.get("found", 0)))
	var hunt: Variant = d.get("hunt", {})
	if not hunt is Dictionary:
		return false
	if not hunt.is_empty():
		if not (hunt.get("source_kind") in KIND_NAMES and hunt.get("source_id") is String and hunt.get("suspects") is Array
				and _num(hunt.get("started", 0))):
			return false
		var suspects: Array = []
		for s: Variant in hunt.suspects:
			var clean := _read_suspect(s)
			if clean.is_empty():
				return false
			suspects.append(clean)
		var clues: Array = []
		for pair: Variant in hunt.get("clues", []):
			if pair is Array and pair.size() == 2 and _num(pair[0]) and _num(pair[1]) \
					and int(pair[0]) >= 0 and int(pair[0]) < CLUES.size() and int(pair[1]) >= 0 and int(pair[1]) < CLUES.size():
				clues.append([int(pair[0]), int(pair[1])])
		d.hunt = {source_kind = String(hunt.source_kind), source_id = String(hunt.source_id), suspects = suspects,
			found = hunt.get("found", false) == true, started = int(hunt.get("started", 0)), clues = clues}
	var relapse: Variant = d.get("relapse", {})
	if not relapse is Dictionary:
		return false
	if not relapse.is_empty():
		if not (_num(relapse.get("day")) and relapse.get("kind") in KIND_NAMES and _num(relapse.get("crew"))
				and relapse.get("name") is String and _num(relapse.get("seed"))):
			return false
		d.relapse = {day = int(relapse.day), kind = String(relapse.kind), crew = int(relapse.crew), name = String(relapse.name),
			seed = int(relapse.seed)}
	else:
		d.relapse = {}
	return true


func ops() -> Array[String]:
	return ["informant_handle", "informant_tail", "scapegoat"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	match name:
		"informant_handle":
			if not (op.get("suspect") is String and op.get("how") in HOWS):
				return "informant_handle needs a suspect and one of %s, got %s / %s" % [HOWS, str(op.get("suspect")), str(op.get("how"))]
			return handle(sim, op.suspect, op.how)
		"informant_tail":
			if not op.get("suspect") is String:
				return "informant_tail needs a suspect, got %s" % str(op.get("suspect"))
			return tail(sim, op.suspect)
		"scapegoat":
			if not (op.get("crew_id") is int or op.get("crew_id") is float):
				return "scapegoat needs a crew_id, got %s" % str(op.get("crew_id"))
			return scapegoat(sim, int(op.crew_id))
	return "nobody answers %s" % name


## Watches for the informant step, and for the rat or a suspect leaving the crew by other ways.
func minute(sim: HustlerSim) -> void:
	var block := _block(sim)
	var hunt: Dictionary = block.hunt
	if hunt.is_empty():
		if sim.state.investigation >= STEP and sim.state.day() >= int(block.next_day):
			start(sim)
		return
	if sim.state.investigation < QUIET_BELOW:
		_close(sim, false)
		sim.events.append({ev = "snitch_quiet"})
		return
	for s: Dictionary in hunt.suspects.duplicate():
		if s.kind == "crew" and sim.crew_member(int(s.crew)).is_empty():
			if s.id == hunt.source_id:
				_close(sim, false)
				sim.events.append({ev = "snitch_gone", name = s.name})
				return
			hunt.suspects.erase(s)


## The day's hint, and a paid-off rat who may start talking again.
func new_day(sim: HustlerSim) -> void:
	var block := _block(sim)
	if not block.hunt.is_empty():
		_clue(sim)
	var relapse: Dictionary = block.relapse
	if relapse.is_empty() or sim.state.day() < int(relapse.day):
		return
	block.relapse = {}
	if sim._roll(1, 100) > RELAPSE_PERCENT or not block.hunt.is_empty():
		return
	sim.events.append({ev = "snitch_relapse", name = relapse.name})
	sim.state.investigation = maxi(sim.state.investigation, STEP)
	start(sim, relapse)


func view(sim: HustlerSim) -> Dictionary:
	var block := _block(sim)
	var hunt: Dictionary = block.hunt
	var out := {active = not hunt.is_empty(), found = block.found, suspects = [], clues = [],
		relapse_day = int(block.relapse.get("day", -1))}
	if hunt.is_empty():
		return out
	for s: Dictionary in hunt.suspects:
		out.suspects.append({id = s.id, name = s.name, kind = s.kind, crew = s.crew, seed = s.seed, district = s.district,
			tells = s.tells.map(func(i: int) -> String: return CLUES[i]), tailed = s.tailed, cleared = s.cleared,
			revealed = s.revealed, meet = s.id == hunt.source_id})
	for pair: Array in hunt.clues:
		out.clues.append([CLUES[pair[0]], CLUES[pair[1]]])
	return out


# --- the hunt --------------------------------------------------------------------------

## Opens a hunt: the rat from `forced` ({kind, crew, name, seed}, a paid-off one talking again) or picked
## now, and two more names beside them, each in a part of town of their own.
static func start(sim: HustlerSim, forced := {}) -> void:
	var block := _block(sim)
	var rat := {}
	if not forced.is_empty():
		var again: Dictionary = sim.crew_member(int(forced.crew)) if forced.kind == "crew" else {}
		rat = _crew_suspect(again) if not again.is_empty() else _stand_in(sim, forced.kind if forced.kind != "crew" else "outsider",
			String(forced.name), int(forced.seed))
	else:
		var picked := _pick_source(sim)
		rat = _crew_suspect(picked) if not picked.is_empty() else _stand_in(sim, _stand_in_kind(sim))
	var suspects: Array = [rat]
	for worker in sim.state.crew:
		if suspects.size() >= SUSPECTS:
			break
		if "c%d" % worker.id != rat.id and worker.jailed_until < 0:
			suspects.append(_crew_suspect(worker))
	while suspects.size() < SUSPECTS:
		suspects.append(_stand_in(sim, _stand_in_kind(sim)))
	# Shuffled, so the rat isn't always first on the phone.
	for i in range(suspects.size() - 1, 0, -1):
		var j := sim._roll(0, i)
		var swap: Variant = suspects[i]
		suspects[i] = suspects[j]
		suspects[j] = swap
	var districts: Array = Districts.LIST.keys()
	for i in range(districts.size() - 1, 0, -1):
		var j := sim._roll(0, i)
		var swap: Variant = districts[i]
		districts[i] = districts[j]
		districts[j] = swap
	# A dealer stays round their own corner; the others take what's left.
	var dealer: Dictionary = sim.crew_member(int(rat.crew)) if rat.kind == "crew" else {}
	if not dealer.is_empty() and dealer.task == "deal":
		districts.erase(dealer.corner)
		districts.push_front(dealer.corner)
	rat.district = districts.pop_front()
	for s: Dictionary in suspects:
		if s.id != rat.id:
			s.district = districts.pop_front() if not districts.is_empty() else rat.district
	var tells := range(CLUES.size())
	for i in range(tells.size() - 1, 0, -1):
		var j := sim._roll(0, i)
		var swap: Variant = tells[i]
		tells[i] = tells[j]
		tells[j] = swap
	for i in suspects.size():
		suspects[i].tells = [tells[i * 2], tells[i * 2 + 1]]
	block.hunt = {source_kind = rat.kind, source_id = rat.id, suspects = suspects, found = false,
		started = sim.state.minute, clues = []}
	sim.events.append({ev = "snitch_start", names = names_of(suspects)})
	_clue(sim)


## The day's two hints: one of the rat's tells and one of another suspect's (one of them is wrong).
static func _clue(sim: HustlerSim) -> void:
	var hunt: Dictionary = _block(sim).hunt
	var rat := _suspect(hunt, hunt.source_id)
	if rat.is_empty():
		return
	var day := sim.state.day()
	var true_tell: int = rat.tells[day % 2]
	var others: Array = hunt.suspects.filter(func(s: Dictionary) -> bool: return s.id != rat.id)
	var false_tell := -1
	if others.is_empty():
		var used: Array = []
		for s: Dictionary in hunt.suspects:
			used.append_array(s.tells)
		var free := range(CLUES.size()).filter(func(i: int) -> bool: return not i in used)
		false_tell = free[sim._roll(0, free.size() - 1)] if not free.is_empty() else (true_tell + 1) % CLUES.size()
	else:
		var other: Dictionary = others[day % others.size()]
		false_tell = other.tells[sim._roll(0, 1)]
	var pair := [true_tell, false_tell] if sim._roll(0, 1) == 0 else [false_tell, true_tell]
	hunt.clues.append(pair)
	while hunt.clues.size() > CLUES_KEPT:
		hunt.clues.pop_front()
	sim.events.append({ev = "snitch_clue", a = CLUES[pair[0]], b = CLUES[pair[1]]})


## The crew tailed suspect `id` long enough to see where they went: the rat meets the task force.
static func tail(sim: HustlerSim, id: String) -> String:
	var hunt: Dictionary = _block(sim).hunt
	if hunt.is_empty():
		return "Nobody's talking to the police that you know of."
	var s := _suspect(hunt, id)
	if s.is_empty():
		return "That one's not a suspect any more."
	if s.tailed:
		return "You've seen where %s goes already." % s.name
	s.tailed = true
	if id == hunt.source_id:
		s.revealed = true
		sim.events.append({ev = "snitch_tail_rat", id = s.id, name = s.name})
	else:
		s.cleared = true
		sim.events.append({ev = "snitch_tail_clear", id = s.id, name = s.name})
	return ""


## Deals with suspect `id` in way `how` (one of HOWS).
static func handle(sim: HustlerSim, id: String, how: String) -> String:
	var block := _block(sim)
	var hunt: Dictionary = block.hunt
	if hunt.is_empty():
		return "Nobody's talking to the police that you know of."
	var s := _suspect(hunt, id)
	if s.is_empty():
		return "That one's not a suspect any more."
	var right: bool = id == hunt.source_id
	match how:
		"silence":
			_remove(sim, s)
			if right:
				_less_investigation(sim)
				DistrictHeat.lower_all(sim.state, SILENCE_HEAT)
				sim.events.append({ev = "snitch_silenced", id = s.id, name = s.name, right = true, heat = SILENCE_HEAT})
				_close(sim, true)
			else:
				_wrong(sim)
				sim.events.append({ev = "snitch_silenced", id = s.id, name = s.name, right = false})
		"pay":
			if not sim._try_pay(PAY):
				return "Keeping %s quiet takes $%d in hand." % [s.name, PAY]
			if right:
				_less_investigation(sim)
				block.relapse = {day = sim.state.day() + RELAPSE_DAYS, kind = s.kind, crew = s.crew, name = s.name, seed = s.seed}
				sim.events.append({ev = "snitch_paid", id = s.id, name = s.name, right = true, pay = PAY})
				_close(sim, true)
			else:
				s.cleared = true
				sim.events.append({ev = "snitch_paid", id = s.id, name = s.name, right = false, pay = PAY})
		"frame":
			var product := _frame_lot(sim)
			if product == "":
				return "A frame needs %d units of one product on you to plant." % FRAME_UNITS
			var lot: Dictionary = sim.state.stock[product]
			lot.units -= FRAME_UNITS
			if lot.units <= 0:
				sim.state.stock.erase(product)
			_remove(sim, s)
			if right:
				_less_investigation(sim)
				Rep.add(sim, FRAME_REP)
				sim.events.append({ev = "snitch_framed", id = s.id, name = s.name, right = true, product = Drugs.name_of(product)})
				_close(sim, true)
			else:
				_wrong(sim)
				sim.events.append({ev = "snitch_framed", id = s.id, name = s.name, right = false, product = Drugs.name_of(product)})
		_:
			return "No way to deal with them called %s." % how
	return ""


## Worker `crew_id` takes the fall with the shark's cop: heat off everywhere and one step off the
## investigation, at the rest of the crew's trust.
static func scapegoat(sim: HustlerSim, crew_id: int) -> String:
	var person := sim.crew_member(crew_id)
	if person.is_empty():
		return "Nobody in the crew by that id."
	if sim.state.heat < SCAPEGOAT_MIN_HEAT:
		return "His cop: you're not hot enough to need a fall guy. Come back when they're looking."
	sim.state.crew.erase(person)
	DistrictHeat.lower_all(sim.state, SCAPEGOAT_HEAT)
	_less_investigation(sim)
	var loyalty := SCAPEGOAT_LOYALTY_JUDGE if Empire.bought(sim, "judge") else SCAPEGOAT_LOYALTY
	for other in sim.state.crew:
		other.loyalty = maxf(0.0, other.loyalty - loyalty)
	var rat := false
	var hunt: Dictionary = _block(sim).hunt
	if not hunt.is_empty():
		var s := _suspect(hunt, "c%d" % crew_id)
		if not s.is_empty():
			hunt.suspects.erase(s)
			rat = s.id == hunt.source_id
	sim.events.append({ev = "scapegoat_taken", name = person.name, heat = SCAPEGOAT_HEAT, rat = rat})
	if rat:
		_close(sim, true)
	return ""


# --- helpers ---------------------------------------------------------------------------

static func _block(sim: HustlerSim) -> Dictionary:
	var block := SimModule.data(sim, KEY)
	if not block.get("hunt") is Dictionary:
		block.hunt = {}
	if not block.get("relapse") is Dictionary:
		block.relapse = {}
	if not block.has("next_day"):
		block.next_day = 0
	if not block.has("found"):
		block.found = 0
	return block


## Whether a hunt is open.
static func active(sim: HustlerSim) -> bool:
	return not _block(sim).hunt.is_empty()


static func _suspect(hunt: Dictionary, id: String) -> Dictionary:
	for s: Dictionary in hunt.get("suspects", []):
		if s.id == id:
			return s
	return {}


## "A, B and C" with what each one is.
static func names_of(suspects: Array) -> String:
	var parts: Array[String] = []
	for s: Dictionary in suspects:
		parts.append("%s (%s, %s)" % [s.name, KIND_NAMES.get(s.kind, s.kind), Districts.name_of(s.district)])
	if parts.size() <= 1:
		return "".join(parts)
	return "%s and %s" % [", ".join(parts.slice(0, parts.size() - 1)), parts[-1]]


## The worker most likely to be talking: loyalty under DISLOYAL, picked by greed, or {} with none.
static func _pick_source(sim: HustlerSim) -> Dictionary:
	var pool: Array[Dictionary] = []
	var total := 0
	for person in sim.state.crew:
		if person.loyalty < DISLOYAL and person.jailed_until < 0:
			pool.append(person)
			total += maxi(1, roundi(person.greed * 100.0))
	if pool.is_empty():
		return {}
	var roll := sim._roll(1, total)
	for person in pool:
		roll -= maxi(1, roundi(person.greed * 100.0))
		if roll <= 0:
			return person
	return pool[-1]


## Who stands in when no worker is talking: a buyer once the crew sells product, else a hanger-on.
static func _stand_in_kind(sim: HustlerSim) -> String:
	if sim.state.cooks_done > 0 or not sim.state.stock.is_empty() or sim.state.crew.any(func(p: Dictionary) -> bool: return p.task == "deal"):
		return "customer"
	return "outsider"


static func _crew_suspect(person: Dictionary) -> Dictionary:
	return {id = "c%d" % person.id, name = person.name, kind = "crew", crew = person.id, seed = person.seed, district = "old_town",
		tells = [], tailed = false, cleared = false, revealed = false}


## Someone from outside the crew: a new face, or `known_name`/`known_seed` when they are back.
static func _stand_in(sim: HustlerSim, kind: String, known_name := "", known_seed := -1) -> Dictionary:
	var seed := known_seed if known_seed >= 0 else sim._roll(1, 1 << 30)
	var shown := known_name if known_name != "" else String(Crew.generate(-1, seed, 0).name)
	return {id = "s%d" % seed, name = shown, kind = kind, crew = -1, seed = seed, district = "old_town",
		tells = [], tailed = false, cleared = false, revealed = false}


## Suspect `s` is gone (dead, inside, or run off): a worker leaves the crew with them.
static func _remove(sim: HustlerSim, s: Dictionary) -> void:
	_block(sim).hunt.suspects.erase(s)
	if s.kind == "crew":
		var person := sim.crew_member(int(s.crew))
		if not person.is_empty():
			sim.state.crew.erase(person)


## The wrong one dealt with: the crew trusts you less and the street is louder.
static func _wrong(sim: HustlerSim) -> void:
	for person in sim.state.crew:
		person.loyalty = maxf(0.0, person.loyalty - WRONG_LOYALTY)
	sim._add_heat(WRONG_HEAT)


static func _less_investigation(sim: HustlerSim) -> void:
	sim.state.investigation = maxi(0, sim.state.investigation - 1)


static func _close(sim: HustlerSim, found: bool) -> void:
	var block := _block(sim)
	if found:
		block.found = int(block.found) + 1
	block.hunt = {}
	block.next_day = sim.state.day() + (REST_DAYS if found else 1)


## The cheapest product with FRAME_UNITS on hand, or "".
static func _frame_lot(sim: HustlerSim) -> String:
	var best := ""
	for product: String in sim.state.stock:
		var lot: Dictionary = sim.state.stock[product]
		if lot.units < FRAME_UNITS:
			continue
		if best == "" or Drugs.unit_price(product, lot.quality) < Drugs.unit_price(best, sim.state.stock[best].quality):
			best = product
	return best


static func _read_suspect(s: Variant) -> Dictionary:
	if not (s is Dictionary and s.get("id") is String and s.get("name") is String and s.get("kind") in KIND_NAMES
			and _num(s.get("crew")) and _num(s.get("seed")) and s.get("district") in Districts.LIST and s.get("tells") is Array):
		return {}
	var tells: Array = []
	for t: Variant in s.tells:
		if not (_num(t) and int(t) >= 0 and int(t) < CLUES.size()):
			return {}
		tells.append(int(t))
	if tells.size() != 2:
		return {}
	return {id = String(s.id), name = String(s.name), kind = String(s.kind), crew = int(s.crew), seed = int(s.seed),
		district = String(s.district), tells = tells, tailed = s.get("tailed", false) == true,
		cleared = s.get("cleared", false) == true, revealed = s.get("revealed", false) == true}


static func _num(v: Variant) -> bool:
	return v is int or v is float
