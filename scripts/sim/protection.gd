class_name Protection
extends SimModule
## Protection rounds and loan-sharking (plans/18-full-game-pass.md, protection-loans), run on the host.
##
## Protection: in every district the crew holds, PAYERS shopkeepers owe a weekly envelope on top of the
## nightly takings Empire already counts. A player collects each one in person (collect); a payer may
## refuse (more often where the rival is strong and the street's goodwill is low), and is then made to
## pay at gunpoint (collect_force how "aim") or let off (how "forgive"). A district whose round nobody
## finished by the week's end pays SLACK_MULT of its nightly protection the next week (Empire.new_day
## asks mult()), unless a lieutenant runs it: they do the round themselves for LIEUTENANT_SHARE.
##
## Loans: each week OFFERS people ask to borrow dirty cash (loan_make). On the due day a loan comes back
## with interest at a chance of 1 - risk; otherwise the borrower defaults and hides out in their district
## for DEFAULT_DAYS, where a gun on them settles it (loan_collect how "scare"). Not found in time, or
## found dead, the money is written off and the crew's rep takes the blow.
##
## Block "protect": {week (the week index the payers are for, -1 before the first), payers: {district:
## [state per payer: "due"|"paid"|"refused"|"forgiven"]}, goodwill: {district: 0..100}, slack_until:
## {district: last day the slack lasts}, offers: [borrower], loans: [loan], next_id, lent, collected}.
## A borrower is {id, name, who, seed, amount, rate, risk, district}; a loan adds {owed, due (day),
## state: "out"|"default", until (last day a defaulter is about)}.

const KEY := "protect"
## Shops paying in each held district.
const PAYERS := 4
## A payer's weekly envelope: this share of a week of the district's nightly protection, split PAYERS ways.
const SHARE := 0.35
## Refusal chance: this, plus the rival's control there / REFUSE_PER_RIVAL, scaled by goodwill.
const REFUSE_BASE := 0.10
const REFUSE_PER_RIVAL := 200.0
const GOODWILL_START := 50
const PAID_GOODWILL := 1
const AIM_MULT := 1.2
const AIM_HEAT := 4
const AIM_GOODWILL := -5
const FORGIVE_GOODWILL := 10
## Nightly protection's share for a week after a round left undone.
const SLACK_MULT := 0.75
## What a lieutenant's own round brings in, of the envelopes left.
const LIEUTENANT_SHARE := 0.7
## Borrowers asking each week, and the loans that can be out at once.
const OFFERS := 3
const MAX_LOANS := 3
const LOAN_MIN := 500
const LOAN_MAX := 5000
## Interest and default risk, in percent.
const RATE_MIN := 20
const RATE_MAX := 40
const RISK_MIN := 10
const RISK_MAX := 50
const LOAN_DAYS := 5
## Days a defaulter can be found in the world (the day they default and the next).
const DEFAULT_DAYS := 2
const WRITE_OFF_REP := -10
const SCARE_HEAT := 2
const PAYER_STATES: Array[String] = ["due", "paid", "refused", "forgiven"]

## Names of the people behind the shops and the borrowers (made up for Come Up).
const OWNERS: Array[String] = ["Halloran", "Mbeki", "Petrosyan", "Lindqvist", "Okafor", "Brennan", "Szabo", "Castellane",
	"Nakamura", "Ferreira", "Dobrev", "Achterberg", "Moreau", "Kowalczyk", "Yilmaz", "Quist"]
const SHOPS: Array[String] = ["bakery", "laundrette", "tailor", "pawn shop", "kebab house", "florist", "hardware store",
	"barber", "cafe", "off-licence", "phone repair", "butcher"]
const FIRST_NAMES: Array[String] = ["Danny", "Rosa", "Marek", "Leon", "Ines", "Toby", "Greta", "Sami", "Wendell", "Priya",
	"Otto", "Lucia", "Ferris", "Hana", "Abel", "Mona"]
const WHO: Array[String] = ["a cab driver behind on his plates", "a bar owner with a leaky roof", "a gambler on a bad run",
	"a mechanic buying a ramp", "a nurse with a sick mother", "a dealer between suppliers", "a shopkeeper with rent due",
	"a bookie who took a hit", "a builder waiting on a cheque", "a student with expensive habits"]


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	var payers := {}
	var goodwill := {}
	for d: String in Empire.DISTRICTS:
		payers[d] = _fresh_payers()
		goodwill[d] = GOODWILL_START
	return {week = -1, payers = payers, goodwill = goodwill, slack_until = {}, offers = [], loans = [], next_id = 1,
		lent = 0, collected = 0}


func read(d: Dictionary) -> bool:
	if not (_is_num(d.get("week")) and d.get("payers") is Dictionary and d.get("goodwill") is Dictionary \
			and d.get("slack_until", {}) is Dictionary and d.get("offers") is Array and d.get("loans") is Array \
			and _is_num(d.get("next_id"))):
		return false
	d.week = int(d.week)
	d.next_id = int(d.next_id)
	d.lent = int(d.get("lent", 0)) if _is_num(d.get("lent", 0)) else 0
	d.collected = int(d.get("collected", 0)) if _is_num(d.get("collected", 0)) else 0
	var payers := {}
	var goodwill := {}
	var slack := {}
	for district: String in Empire.DISTRICTS:
		var row: Variant = d.payers.get(district)
		var states := _fresh_payers()
		if row is Array:
			for i in mini(PAYERS, row.size()):
				if row[i] is String and row[i] in PAYER_STATES:
					states[i] = row[i]
		payers[district] = states
		var g: Variant = d.goodwill.get(district, GOODWILL_START)
		goodwill[district] = clampi(int(g), 0, 100) if _is_num(g) else GOODWILL_START
		var s: Variant = d.get("slack_until", {}).get(district)
		if _is_num(s):
			slack[district] = int(s)
	d.payers = payers
	d.goodwill = goodwill
	d.slack_until = slack
	var offers := []
	for b: Variant in d.offers:
		var borrower := _read_borrower(b)
		if not borrower.is_empty():
			offers.append(borrower)
	d.offers = offers
	var loans := []
	for l: Variant in d.loans:
		var loan := _read_borrower(l)
		if loan.is_empty() or not (_is_num(l.get("owed")) and _is_num(l.get("due")) and l.get("state") in ["out", "default"]):
			continue
		loan.owed = int(l.owed)
		loan.due = int(l.due)
		loan.state = l.state
		loan.until = int(l.get("until", -1)) if _is_num(l.get("until", -1)) else -1
		loans.append(loan)
	d.loans = loans
	return true


func ops() -> Array[String]:
	return ["collect", "collect_force", "loan_make", "loan_collect"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var g := data(sim, KEY)
	match name:
		"collect", "collect_force":
			var district: Variant = op.get("district")
			var i: Variant = op.get("i")
			if not (district is String and district in Empire.DISTRICTS):
				return "No such part of town."
			if not (_is_num(i) and int(i) >= 0 and int(i) < PAYERS):
				return "No such shop."
			if not Empire.holds(sim, district):
				return "You don't hold %s: nobody there pays you." % Districts.name_of(district)
			if name == "collect":
				return _collect(sim, g, district, int(i))
			return _force(sim, g, district, int(i), str(op.get("how", "")))
		"loan_make":
			return _lend(sim, g, op.get("borrower"))
		"loan_collect":
			return _collect_loan(sim, g, op.get("id"), str(op.get("how", "")))
	return "nobody answers %s" % name


func minute(sim: HustlerSim) -> void:
	var g := data(sim, KEY)
	if int(g.week) < 0:
		g.week = week_of(sim)
		_new_offers(sim, g)


func new_day(sim: HustlerSim) -> void:
	var g := data(sim, KEY)
	_loans_day(sim, g)
	var week := week_of(sim)
	if week == int(g.week):
		return
	if int(g.week) >= 0:
		_close_week(sim, g)
	g.week = week
	for d: String in Empire.DISTRICTS:
		g.payers[d] = _fresh_payers()
	_new_offers(sim, g)


func view(sim: HustlerSim) -> Dictionary:
	var g := data(sim, KEY)
	var payers := {}
	var refuse := {}
	for d: String in Empire.DISTRICTS:
		var row := []
		for i in PAYERS:
			row.append({name = payer_name(d, i), seed = payer_seed(d, i), state = g.payers[d][i], amount = weekly(d)})
		payers[d] = row
		refuse[d] = roundi(refuse_chance(sim, d) * 100.0)
	var week_end := (week_of(sim) + 1) * HustlerConfig.DAYS_PER_WEEK * HustlerConfig.MINUTES_PER_DAY
	return {week_end = week_end, payers = payers, goodwill = g.goodwill.duplicate(), refuse = refuse,
		slack_until = g.slack_until.duplicate(), offers = g.offers.duplicate(true), loans = g.loans.duplicate(true),
		lent = g.lent, collected = g.collected, open = sim.state.layer_won}


## Nightly protection's share in `district` (Empire.new_day): SLACK_MULT for the week after a round left undone.
static func mult(sim: HustlerSim, district: String) -> float:
	var g := data(sim, KEY)
	return SLACK_MULT if int(g.slack_until.get(district, -1)) >= sim.state.day() else 1.0


## A payer's weekly envelope in `district`.
static func weekly(district: String) -> int:
	return roundi(float(Empire.DISTRICTS[district].protection) * HustlerConfig.DAYS_PER_WEEK / PAYERS * SHARE)


## The chance (0..1) a payer in `district` refuses: the rival's grip there, softened by goodwill.
static func refuse_chance(sim: HustlerSim, district: String) -> float:
	var g := data(sim, KEY)
	var rival := float(sim.state.territory.get(district, {rival = 0}).rival)
	var goodwill := float(g.goodwill.get(district, GOODWILL_START))
	return clampf((REFUSE_BASE + rival / REFUSE_PER_RIVAL) * (1.5 - goodwill / 100.0), 0.0, 0.95)


static func week_of(sim: HustlerSim) -> int:
	return sim.state.day() / HustlerConfig.DAYS_PER_WEEK


## The shop behind payer `i` in `district`: the same name every game.
static func payer_name(district: String, i: int) -> String:
	var h := absi(hash("%s:%d" % [district, i]))
	return "%s's %s" % [OWNERS[(h + i * 5) % OWNERS.size()], SHOPS[(h / 7 + i * 3) % SHOPS.size()]]


static func payer_seed(district: String, i: int) -> int:
	return absi(hash("payer:%s:%d" % [district, i])) % 100000


func _collect(sim: HustlerSim, g: Dictionary, district: String, i: int) -> String:
	var state: String = g.payers[district][i]
	var payer := payer_name(district, i)
	match state:
		"paid":
			return "%s has paid this week." % payer
		"forgiven":
			return "You let %s off this week." % payer
		"refused":
			return "%s won't pay. Lean on them or let it go." % payer
	var base := {district = district, district_name = Districts.name_of(district), i = i, payer = payer}
	if sim._roll(1, 1000) <= roundi(refuse_chance(sim, district) * 1000.0):
		g.payers[district][i] = "refused"
		var e := base.duplicate()
		e.ev = "protect_refused"
		sim.events.append(e)
		return ""
	var amount := weekly(district)
	sim._earn("territory", amount)
	g.collected = int(g.collected) + amount
	g.payers[district][i] = "paid"
	g.goodwill[district] = mini(100, int(g.goodwill[district]) + PAID_GOODWILL)
	var e := base.duplicate()
	e.merge({ev = "protect_paid", amount = amount, left = _left(g, district)})
	sim.events.append(e)
	return ""


func _force(sim: HustlerSim, g: Dictionary, district: String, i: int, how: String) -> String:
	var payer := payer_name(district, i)
	if g.payers[district][i] != "refused":
		return "%s isn't refusing you." % payer
	var e := {district = district, district_name = Districts.name_of(district), i = i, payer = payer}
	match how:
		"aim":
			var amount := roundi(weekly(district) * AIM_MULT)
			sim._earn("territory", amount)
			g.collected = int(g.collected) + amount
			sim._add_heat(AIM_HEAT, district)
			g.goodwill[district] = clampi(int(g.goodwill[district]) + AIM_GOODWILL, 0, 100)
			g.payers[district][i] = "paid"
			e.merge({ev = "protect_forced", amount = amount, goodwill = g.goodwill[district]})
		"forgive":
			g.goodwill[district] = clampi(int(g.goodwill[district]) + FORGIVE_GOODWILL, 0, 100)
			g.payers[district][i] = "forgiven"
			e.merge({ev = "protect_forgiven", goodwill = g.goodwill[district]})
		_:
			return "Lean on them (aim) or let it go (forgive)."
	sim.events.append(e)
	return ""


## The week is over: a held district whose round wasn't finished slacks off, unless its lieutenant did it.
func _close_week(sim: HustlerSim, g: Dictionary) -> void:
	for d: String in Empire.DISTRICTS:
		if not Empire.holds(sim, d):
			continue
		var left := _left(g, d)
		if left == 0:
			continue
		var t: Dictionary = sim.state.territory[d]
		var lieutenant := sim.crew_member(int(t.lieutenant)) if int(t.lieutenant) >= 0 else {}
		if not lieutenant.is_empty():
			var take := roundi(weekly(d) * left * LIEUTENANT_SHARE)
			sim._earn("territory", take)
			g.collected = int(g.collected) + take
			sim.events.append({ev = "protect_lt", district = d, district_name = Districts.name_of(d), lieutenant = lieutenant.name,
				take = take, left = left})
			continue
		g.slack_until[d] = sim.state.day() + HustlerConfig.DAYS_PER_WEEK
		sim.events.append({ev = "protect_slipped", district = d, district_name = Districts.name_of(d), left = left,
			until_day = sim.state.day() + HustlerConfig.DAYS_PER_WEEK + 1})


## Payers in `district` not settled this week (still due, or refused and left).
static func _left(g: Dictionary, district: String) -> int:
	var out := 0
	for state: String in g.payers[district]:
		if state == "due" or state == "refused":
			out += 1
	return out


## This week's borrowers. Rolled on their own generator (seeded from the state), so asking for them
## doesn't move the simulation's shared rolls.
func _new_offers(sim: HustlerSim, g: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["loans", int(g.week), int(g.next_id), sim.state.rng_state])
	var offers := []
	var districts: Array = Empire.DISTRICTS.keys()
	for n in OFFERS:
		var id := int(g.next_id)
		g.next_id = id + 1
		offers.append({id = id, name = "%s %s" % [FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)],
			OWNERS[rng.randi_range(0, OWNERS.size() - 1)]],
			who = WHO[rng.randi_range(0, WHO.size() - 1)], seed = rng.randi_range(1, 1 << 30),
			amount = rng.randi_range(LOAN_MIN / 100, LOAN_MAX / 100) * 100,
			rate = rng.randi_range(RATE_MIN, RATE_MAX) / 100.0, risk = rng.randi_range(RISK_MIN, RISK_MAX) / 100.0,
			district = districts[rng.randi_range(0, districts.size() - 1)]})
	g.offers = offers


func _lend(sim: HustlerSim, g: Dictionary, borrower: Variant) -> String:
	if not sim.state.layer_won:
		return "Nobody borrows from someone still in debt to the shark."
	if not _is_num(borrower):
		return "Lend to whom?"
	var offer := {}
	for b: Dictionary in g.offers:
		if int(b.id) == int(borrower):
			offer = b
	if offer.is_empty():
		return "They found the money somewhere else."
	if g.loans.size() >= MAX_LOANS:
		return "You've %d loans out already: collect on one first." % MAX_LOANS
	if not sim._try_pay(int(offer.amount)):
		return "You need $%d of dirty cash to lend %s." % [offer.amount, offer.name]
	g.offers.erase(offer)
	var loan := offer.duplicate()
	loan.owed = roundi(int(offer.amount) * (1.0 + float(offer.rate)))
	loan.due = sim.state.day() + LOAN_DAYS
	loan.state = "out"
	loan.until = -1
	g.loans.append(loan)
	g.lent = int(g.lent) + int(offer.amount)
	sim.events.append({ev = "loan_made", id = loan.id, name = loan.name, amount = loan.amount, owed = loan.owed, due_day = loan.due + 1})
	return ""


func _collect_loan(sim: HustlerSim, g: Dictionary, id: Variant, how: String) -> String:
	if not _is_num(id):
		return "Collect from whom?"
	var loan := {}
	for l: Dictionary in g.loans:
		if int(l.id) == int(id):
			loan = l
	if loan.is_empty() or loan.state != "default":
		return "Nobody's dodging you by that name."
	var e := {id = loan.id, name = loan.name, amount = loan.amount, owed = loan.owed, district = loan.district,
		district_name = Districts.name_of(loan.district)}
	match how:
		"scare":
			sim._earn("territory", int(loan.owed))
			g.collected = int(g.collected) + int(loan.owed)
			sim._add_heat(SCARE_HEAT, loan.district)
			e.ev = "loan_collected"
		"dead":
			Rep.add(sim, WRITE_OFF_REP)
			e.ev = "loan_dead"
		_:
			return "Put a gun on them (scare)."
	g.loans.erase(loan)
	sim.events.append(e)
	return ""


## The day's loans: defaulters gone missing are written off, loans due come back or default.
func _loans_day(sim: HustlerSim, g: Dictionary) -> void:
	var today := sim.state.day()
	for loan: Dictionary in g.loans.duplicate():
		var e := {id = loan.id, name = loan.name, amount = loan.amount, owed = loan.owed, district = loan.district,
			district_name = Districts.name_of(loan.district)}
		if loan.state == "default":
			if today > int(loan.until):
				g.loans.erase(loan)
				Rep.add(sim, WRITE_OFF_REP)
				e.ev = "loan_written_off"
				sim.events.append(e)
			continue
		if today < int(loan.due):
			continue
		if sim._roll(1, 100) > roundi(float(loan.risk) * 100.0):
			g.loans.erase(loan)
			sim._earn("territory", int(loan.owed))
			g.collected = int(g.collected) + int(loan.owed)
			e.ev = "loan_paid"
		else:
			loan.state = "default"
			loan.until = today + DEFAULT_DAYS - 1
			e.ev = "loan_default"
			e.until_day = loan.until + 1
		sim.events.append(e)


static func _fresh_payers() -> Array:
	var out := []
	for i in PAYERS:
		out.append("due")
	return out


## A borrower (or the borrower part of a loan) from a save, normalised, or {} when it isn't one.
static func _read_borrower(b: Variant) -> Dictionary:
	if not (b is Dictionary and _is_num(b.get("id")) and b.get("name") is String and _is_num(b.get("amount")) \
			and _is_num(b.get("rate")) and _is_num(b.get("risk")) and b.get("district") in Empire.DISTRICTS):
		return {}
	return {id = int(b.id), name = b.name, who = str(b.get("who", "")), seed = int(b.get("seed", 0)) if _is_num(b.get("seed", 0)) else 0,
		amount = int(b.amount), rate = clampf(float(b.rate), 0.0, 1.0), risk = clampf(float(b.risk), 0.0, 1.0), district = b.district}


static func _is_num(v: Variant) -> bool:
	return v is int or v is float
