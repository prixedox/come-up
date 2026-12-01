class_name CaseFile
extends SimModule
## The task force's slow case against the crew, and the paper trail the tax office follows
## (plans/18-full-game-pass.md, case-file). Big crimes feed the case: a heist taking more than
## BIG_HEIST, a police raid, a player busted, a jailed worker who talked, and clean money spent that
## the books can't explain. Each step it passes costs something: a wiretap (some deals seized), a
## frozen business, a witness, and at 100 an indictment with a trial in TRIAL_DAYS days. A lawyer on
## retainer softens every gain; an accountant halves the paper trail's.
##
## Paper trail: what the fronts wash and the businesses take each day covers clean spending; clean
## spent on anything else (businesses, officials, upgrades: any request but this module's own that
## leaves less clean cash) is counted day by day. Once a week what was spent beyond what was covered
## grows the paper trail; at 100 the tax office audits.
##
## Block "case": {case: float 0..100, paper: float 0..100, covered: [7 ints, $ by day % 7],
## spent: [7 ints], lawyer_until, accountant_until (minute the retainer runs to), indictment_due
## (minute of the trial, -1 none), witness_due (minute the witness testifies, -1 none), step (how
## many of STEPS the case has passed and answered), frozen ("" or a business id or "front"),
## frozen_until (minute), last_clean (clean cash after the last request or minute, for the diff)}.

const KEY := "case"
## Case points where something happens: a wiretap, a frozen business, a witness, an indictment.
const STEPS: Array[int] = [25, 50, 75, 100]
## What feeds the case (points before the lawyer's share).
const GAIN_HEIST := 5.0
const BIG_HEIST := 10000
const GAIN_RAID := 10.0
const GAIN_BUSTED := 8.0
const GAIN_TALKED := 6.0
## Clean cash spent beyond what was covered, $ per case point.
const OVERFLOW_PER_CASE := 1000
## ...and per paper trail point.
const OVERFLOW_PER_PAPER := 500
## The case eases this much every DECAY_DAYS days.
const DECAY := 1.0
const DECAY_DAYS := 3
## Share of a sale the wire catches, in percent, from STEPS[0].
const WIRETAP_PERCENT := 10
## A frozen business (step 50) stays shut this many days; while it is, the fronts wash this share.
const FREEZE_DAYS := 3
const FROZEN_WASH := 0.7
## The witness (step 75) testifies after this many days unless silenced or paid, adding this much.
const WITNESS_DAYS := 4
const WITNESS_GAIN := 10.0
const WITNESS_PRICE := 5000
const WITNESS_PAID_OFF := 10.0
const WITNESS_SILENCED := 15.0
## The indictment (step 100): trial in TRIAL_DAYS days. Beating it: DEFENCE_PRICE clean to the lawyer
## (the case drops to DEFENDED_CASE), or the lose_evidence gig (EVIDENCE_LOST off). Losing it: half the
## dirty cash, every unit of product in hand and the garage sealed SEAL_DAYS, then the case at CONVICTED_CASE.
const TRIAL_DAYS := 5
const DEFENCE_PRICE := 25000
const DEFENDED_CASE := 60.0
const EVIDENCE_LOST := 40.0
const SEAL_DAYS := 2
const CONVICTED_CASE := 40.0
## Retainers, clean a week, and what they do: the lawyer cuts every case gain to LAWYER_MULT; the
## accountant halves the paper trail's gains.
const RETAINERS := {
	"lawyer": {name = "The lawyer", price = 1500},
	"accountant": {name = "The accountant", price = 1000},
}
const LAWYER_MULT := 0.7
const ACCOUNTANT_MULT := 0.5
## Audit at PAPER_AUDIT: a fine of AUDIT_FINE_PERCENT of the clean cash, or a business frozen
## AUDIT_FREEZE_DAYS; the paper trail then drops to PAPER_AFTER_AUDIT.
const PAPER_AUDIT := 100.0
const AUDIT_FINE_PERCENT := 20
const AUDIT_FREEZE_DAYS := 2
const PAPER_AFTER_AUDIT := 30.0
## The gigs this module opens (Gigs.LIST) and what finishing each takes off.
const GIG_WITNESS := "silence_witness"
const GIG_EVIDENCE := "lose_evidence"

## Per sim (instance id): {n, last}, how far sim.events has been read, so each event counts once.
## Not saved: events aren't either.
static var _read := {}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {case = 0.0, paper = 0.0, covered = [0, 0, 0, 0, 0, 0, 0], spent = [0, 0, 0, 0, 0, 0, 0],
		lawyer_until = 0, accountant_until = 0, indictment_due = -1, witness_due = -1, step = 0,
		frozen = "", frozen_until = 0, last_clean = -1}


func read(d: Dictionary) -> bool:
	var base := fresh()
	for field: String in base:
		if not d.has(field):
			d[field] = base[field]
	for field: String in ["case", "paper"]:
		if not _number(d[field]):
			return false
		d[field] = clampf(float(d[field]), 0.0, 100.0)
	for field: String in ["lawyer_until", "accountant_until", "indictment_due", "witness_due", "step", "frozen_until", "last_clean"]:
		if not _number(d[field]):
			return false
		d[field] = int(d[field])
	d.step = clampi(d.step, 0, STEPS.size())
	if not d.frozen is String:
		return false
	for field: String in ["covered", "spent"]:
		var days: Variant = d[field]
		if not (days is Array and days.size() == HustlerConfig.DAYS_PER_WEEK):
			return false
		var out: Array = []
		for v: Variant in days:
			if not _number(v):
				return false
			out.append(maxi(0, int(v)))
		d[field] = out
	return true


func ops() -> Array[String]:
	return ["case_retain", "case_defend", "case_pay_witness"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var c := block(sim)
	match name:
		"case_retain":
			var who: Variant = op.get("who")
			if not (who is String and RETAINERS.has(who)):
				return "case_retain needs who: one of %s, got %s" % [RETAINERS.keys(), str(who)]
			var price: int = RETAINERS[who].price
			if sim.state.clean_cash < price:
				return "%s wants $%d clean a week: you have $%d clean." % [RETAINERS[who].name, price, sim.state.clean_cash]
			sim.state.clean_cash -= price
			var field: String = "%s_until" % who
			c[field] = maxi(int(c[field]), sim.state.minute) + HustlerConfig.DAYS_PER_WEEK * HustlerConfig.MINUTES_PER_DAY
			sim.events.append({ev = "case_retained", who = who, who_name = RETAINERS[who].name, price = price,
				until_day = int(c[field]) / HustlerConfig.MINUTES_PER_DAY + 1})
			return ""
		"case_defend":
			if int(c.indictment_due) < 0:
				return "Nobody's charged you with anything. Yet."
			if sim.state.clean_cash < DEFENCE_PRICE:
				return "The defence is $%d clean: you have $%d clean." % [DEFENCE_PRICE, sim.state.clean_cash]
			sim.state.clean_cash -= DEFENCE_PRICE
			c.indictment_due = -1
			_lower(c, minf(float(c.case), DEFENDED_CASE))
			sim.events.append({ev = "case_defended", price = DEFENCE_PRICE, case = roundi(c.case)})
			return ""
		_:
			if int(c.witness_due) < 0:
				return "There's no witness to pay."
			if not sim._try_pay(WITNESS_PRICE):
				return "The witness wants $%d, dirty: you have $%d." % [WITNESS_PRICE, sim.state.dirty_cash]
			c.witness_due = -1
			_lower(c, float(c.case) - WITNESS_PAID_OFF)
			sim.events.append({ev = "case_witness_paid", paid = WITNESS_PRICE, case = roundi(c.case)})
			return ""


func on_op(sim: HustlerSim, op: Dictionary) -> void:
	var c := block(sim)
	_take_events(sim, c)
	var name: String = str(op.get("op", ""))
	if int(c.last_clean) >= 0 and sim.state.clean_cash < int(c.last_clean) and not name in ops():
		var day := _slot(sim.state.minute)
		c.spent[day] = int(c.spent[day]) + int(c.last_clean) - sim.state.clean_cash
	if name == "gig_finish":
		match op.get("gig"):
			GIG_WITNESS:
				c.witness_due = -1
				_lower(c, float(c.case) - WITNESS_SILENCED)
				sim.events.append({ev = "case_witness_silenced", case = roundi(c.case)})
			GIG_EVIDENCE:
				c.indictment_due = -1
				_lower(c, float(c.case) - EVIDENCE_LOST)
				sim.events.append({ev = "case_evidence_lost", case = roundi(c.case)})
	c.last_clean = sim.state.clean_cash


func minute(sim: HustlerSim) -> void:
	var c := block(sim)
	_take_events(sim, c)
	var now := sim.state.minute
	if int(c.witness_due) >= 0 and now >= int(c.witness_due):
		c.witness_due = -1
		var gain := _gain(sim, c, WITNESS_GAIN)
		sim.events.append({ev = "case_witness_spoke", gain = roundi(gain), case = roundi(c.case)})
	if int(c.indictment_due) >= 0 and now >= int(c.indictment_due):
		_convict(sim, c)
	if c.frozen != "" and now >= int(c.frozen_until):
		sim.events.append({ev = "case_unfrozen", business = c.frozen, name = _business_name(c.frozen)})
		c.frozen = ""
	c.last_clean = sim.state.clean_cash


func new_day(sim: HustlerSim) -> void:
	var c := block(sim)
	# The night's washing and takings are in the events by now: they cover the day just gone.
	_take_events(sim, c)
	var day := sim.state.day()
	for who: String in RETAINERS:
		var until := int(c["%s_until" % who])
		if until > sim.state.minute - HustlerConfig.MINUTES_PER_DAY and until <= sim.state.minute:
			sim.events.append({ev = "case_lapsed", who = who, who_name = RETAINERS[who].name})
	if day % HustlerConfig.DAYS_PER_WEEK == 0:
		_week(sim, c)
	if day % DECAY_DAYS == 0:
		_lower(c, float(c.case) - DECAY)
	var today := day % HustlerConfig.DAYS_PER_WEEK
	c.covered[today] = 0
	c.spent[today] = 0
	c.last_clean = sim.state.clean_cash


func view(sim: HustlerSim) -> Dictionary:
	var c := block(sim)
	var now := sim.state.minute
	return {case = roundi(c.case), paper = roundi(c.paper), step = int(c.step),
		wiretap = float(c.case) >= STEPS[0], lawyer_until = int(c.lawyer_until), accountant_until = int(c.accountant_until),
		lawyer = now < int(c.lawyer_until), accountant = now < int(c.accountant_until),
		indictment_due = int(c.indictment_due), witness_due = int(c.witness_due),
		frozen = c.frozen, frozen_name = _business_name(c.frozen) if c.frozen != "" else "", frozen_until = int(c.frozen_until),
		spent_week = _sum(c.spent), covered_week = _sum(c.covered),
		prices = {lawyer = RETAINERS.lawyer.price, accountant = RETAINERS.accountant.price, defence = DEFENCE_PRICE,
			witness = WITNESS_PRICE}}


## The module's block, normalised by read() on load.
static func block(sim: HustlerSim) -> Dictionary:
	return SimModule.data(sim, KEY)


## Hook in HustlerSim.sell_drug and _corner_sale, after the units left the lot and before the cash is
## earned: true when the wire caught this sale of `product` worth `value` (the caller then earns
## nothing). Clears an emptied lot.
static func seize(sim: HustlerSim, product: String, value: int) -> bool:
	if float(block(sim).case) < STEPS[0] or sim._roll(1, 100) > WIRETAP_PERCENT:
		return false
	if sim.state.stock.has(product) and int(sim.state.stock[product].units) <= 0:
		sim.state.stock.erase(product)
	sim.events.append({ev = "wiretap_seized", product = product, product_name = Drugs.name_of(product) if product in Drugs.PRODUCTS else product,
		value = value})
	return true


## Hook in HustlerSim.wash_capacity: the share of it the fronts wash while one is frozen.
static func wash_mult(sim: HustlerSim) -> float:
	var c := block(sim)
	return FROZEN_WASH if c.frozen != "" and sim.state.minute < int(c.frozen_until) else 1.0


## Gigs.LIST needs "case:<what>": "witness" while a witness is to be dealt with, "indicted" while a
## trial is coming.
static func needs(sim: HustlerSim, what: String) -> bool:
	var c := block(sim)
	match what:
		"witness":
			return int(c.witness_due) >= 0
		"indicted":
			return int(c.indictment_due) >= 0
	push_error("CaseFile: unknown need %s" % what)
	return false


## Adds `amount` to the case (cut by the lawyer on retainer) and answers each step it passes.
## Returns the points added.
static func _gain(sim: HustlerSim, c: Dictionary, amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	if sim.state.minute < int(c.lawyer_until):
		amount *= LAWYER_MULT
	var was := float(c.case)
	c.case = minf(100.0, was + amount)
	while int(c.step) < STEPS.size() and float(c.case) >= STEPS[int(c.step)]:
		c.step = int(c.step) + 1
		_step(sim, c, STEPS[int(c.step) - 1])
	return float(c.case) - was


## Sets the case to `value` (lower), stepping back below the steps it no longer reaches so they
## answer again if it climbs back.
static func _lower(c: Dictionary, value: float) -> void:
	c.case = clampf(value, 0.0, 100.0)
	while int(c.step) > 0 and float(c.case) < STEPS[int(c.step) - 1]:
		c.step = int(c.step) - 1


## The case reached `at` (one of STEPS).
static func _step(sim: HustlerSim, c: Dictionary, at: int) -> void:
	match at:
		25:
			sim.events.append({ev = "case_step", step = at, what = "they've a wire on your phones. Some deals will be seized."})
		50:
			var id := _freeze(sim, c, FREEZE_DAYS)
			sim.events.append({ev = "case_step", step = at, business = id, what = "they've frozen the %s's accounts for %d days: the fronts wash less." % [
				_business_name(id), FREEZE_DAYS] if id != "" else "they went through your affairs and found nothing to freeze. Yet."})
		75:
			c.witness_due = sim.state.minute + WITNESS_DAYS * HustlerConfig.MINUTES_PER_DAY
			sim.events.append({ev = "case_witness", step = at, due = int(c.witness_due),
				due_day = int(c.witness_due) / HustlerConfig.MINUTES_PER_DAY + 1, price = WITNESS_PRICE,
				what = "a witness is ready to talk."})
		100:
			if int(c.indictment_due) < 0:
				c.indictment_due = sim.state.minute + TRIAL_DAYS * HustlerConfig.MINUTES_PER_DAY
				sim.events.append({ev = "case_indictment", step = at, due = int(c.indictment_due),
					due_day = int(c.indictment_due) / HustlerConfig.MINUTES_PER_DAY + 1, price = DEFENCE_PRICE})


## Freezes a random business (the car wash when there's none) for `days`: "" when there's nothing to
## freeze. Where the business block (business-depth) keeps a damaged_until for it, that is set too.
static func _freeze(sim: HustlerSim, c: Dictionary, days: int) -> String:
	var id := ""
	if not sim.state.businesses.is_empty():
		id = sim.state.businesses[sim._roll(0, sim.state.businesses.size() - 1)]
	elif sim.state.has_front:
		id = "front"
	if id == "":
		return ""
	var until := sim.state.minute + days * HustlerConfig.MINUTES_PER_DAY
	c.frozen = id
	c.frozen_until = maxi(int(c.frozen_until), until)
	var biz: Variant = sim.state.ext.get("biz")
	if biz is Dictionary:
		for table: Variant in [biz, biz.get("businesses"), biz.get("owned")]:
			if table is Dictionary and table.get(id) is Dictionary and table[id].has("damaged_until"):
				table[id].damaged_until = maxi(int(table[id].damaged_until), until)
	return id


## The trial went against the crew.
static func _convict(sim: HustlerSim, c: Dictionary) -> void:
	c.indictment_due = -1
	var cash := sim.state.dirty_cash / 2
	sim.state.dirty_cash -= cash
	var units := 0
	for product: String in sim.state.stock:
		units += int(sim.state.stock[product].units)
	sim.state.stock.clear()
	sim.state.garage_sealed_until = maxi(sim.state.garage_sealed_until, sim.state.minute + SEAL_DAYS * HustlerConfig.MINUTES_PER_DAY)
	_lower(c, CONVICTED_CASE)
	sim.events.append({ev = "case_convicted", cash = cash, units = units, until = sim.state.garage_sealed_until,
		until_day = sim.state.garage_sealed_until / HustlerConfig.MINUTES_PER_DAY + 1, case = roundi(c.case)})


## The week's books: clean spent beyond what washing and takings covered feeds the paper trail and
## the case; a full paper trail is audited.
static func _week(sim: HustlerSim, c: Dictionary) -> void:
	var overflow := _sum(c.spent) - _sum(c.covered)
	if overflow > 0:
		var paper := float(overflow) / OVERFLOW_PER_PAPER
		if sim.state.minute < int(c.accountant_until):
			paper *= ACCOUNTANT_MULT
		c.paper = minf(100.0, float(c.paper) + paper)
		sim.events.append({ev = "case_paper", overflow = overflow, paper = roundi(c.paper)})
		_gain(sim, c, float(overflow / OVERFLOW_PER_CASE))
	if float(c.paper) < PAPER_AUDIT:
		return
	c.paper = PAPER_AFTER_AUDIT
	var has_business := not sim.state.businesses.is_empty() or sim.state.has_front
	if has_business and (sim.state.clean_cash <= 0 or sim._roll(0, 1) == 1):
		var id := _freeze(sim, c, AUDIT_FREEZE_DAYS)
		sim.events.append({ev = "case_audit", business = id, fine = 0,
			what = "They froze the %s for %d days." % [_business_name(id), AUDIT_FREEZE_DAYS]})
		return
	var fine := sim.state.clean_cash * AUDIT_FINE_PERCENT / 100
	sim.state.clean_cash -= fine
	sim.events.append({ev = "case_audit", business = "", fine = fine, what = "A fine of $%d, clean." % fine})


## Counts the events since the last look: what feeds the case, and the night's washing and takings
## that cover clean spending.
static func _take_events(sim: HustlerSim, c: Dictionary) -> void:
	var id := sim.get_instance_id()
	var mark: Dictionary = _read.get(id, {})
	var from := 0
	var n := int(mark.get("n", 0))
	if n > 0 and n <= sim.events.size() and is_same(sim.events[n - 1], mark.get("last")):
		from = n
	if from >= sim.events.size():
		_read[id] = {n = sim.events.size(), last = sim.events.back() if not sim.events.is_empty() else null}
		return
	var fresh_events := sim.events.slice(from)
	_read[id] = {n = sim.events.size(), last = sim.events.back()}
	# Washing happens at midnight: it covers the day that just ended.
	var day := _slot(sim.state.minute - 1)
	for e: Dictionary in fresh_events:
		match e.get("ev"):
			"heist_done":
				if int(e.get("take", 0)) > BIG_HEIST:
					_gain(sim, c, GAIN_HEIST)
			"raid":
				_gain(sim, c, GAIN_RAID)
			"busted":
				_gain(sim, c, GAIN_BUSTED)
			"crew_talked":
				_gain(sim, c, GAIN_TALKED)
			"laundered", "business_takings":
				c.covered[day] = int(c.covered[day]) + int(e.get("amount", 0))


## The covered/spent slot of the day `minute` is in.
static func _slot(minute: int) -> int:
	return maxi(0, minute) / HustlerConfig.MINUTES_PER_DAY % HustlerConfig.DAYS_PER_WEEK


static func _sum(days: Array) -> int:
	var total := 0
	for v: Variant in days:
		total += int(v)
	return total


static func _business_name(id: String) -> String:
	if id == "front":
		return "car wash"
	return Businesses.name_of(id) if id in Businesses.LIST else id


static func _number(v: Variant) -> bool:
	return v is int or v is float
