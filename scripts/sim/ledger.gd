class_name Ledger
extends SimModule
## The books: what came in and went out each day, for the morning report. At the start of a day it
## notes the earnings by racket, the cash (dirty, clean and handed to the fronts) and the heat; during
## the day it files every drop in cash under what caused it (a bribe, a fine, a purchase); at midnight,
## after the rent, the wages and the wash, it emits {ev = "day_report", day, income: {racket: $},
## costs: {category: $}, net, heat_delta, heat, dirty, clean, due: [lines]} and keeps it as the last
## report, shown as a card in the morning and in the phone's Bank app.
## Block "ledger": {start: {earned, total, heat} or {} before the first minute, seen: the cash total
## last looked at (-1 for none), spent: {category: $} today, last: the last day_report or {}}.

const KEY := "ledger"
## Racket names as the report shows them (HustlerState.earned keys, plus the report's own).
const RACKETS := {
	cars = "Cars", fake_cash = "Fake cash", jobs = "Jobs", drugs = "Product", heists = "Heists",
	territory = "Turf", smuggling = "Dorn's crates", racing = "Racing", burglary = "Burglary",
	contracts = "Contracts", businesses = "Businesses", other = "Other",
}
## Cost categories as the report shows them.
const COSTS := {
	rent = "Rent", wages = "Wages", fee = "The fronts' cut", bribes = "Bribes", fines = "Fines",
	doctor = "The doctor", shark = "The shark", crew = "Crew (fees, bail, raises)", purchases = "Bought",
	product = "Cooking and mixing", bets = "Bets", preps = "Heist preps", favours = "Favours",
	losses = "Taken from you", spending = "Spent", other = "Other",
}
## Request -> the cost category a drop in cash it causes is filed under. "buy_*" requests are
## purchases and "rent_*" rent; anything else unlisted is "spending".
const SPENDING := {
	bribe = "bribes", bribe_official = "bribes", truce = "bribes", busted = "fines", hospital = "doctor",
	pay_debt = "shark", hire = "crew", bail = "crew", give_raise = "crew", cook = "product", mix_drug = "product",
	race_bet = "bets", heist_prep = "preps", director_pay = "favours",
}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {start = {}, seen = -1, spent = {}, last = {}}


func read(d: Dictionary) -> bool:
	var start: Variant = d.get("start", {})
	var spent: Variant = d.get("spent", {})
	var report: Variant = d.get("last", {})
	var seen: Variant = d.get("seen", -1)
	if not (start is Dictionary and spent is Dictionary and report is Dictionary and (seen is int or seen is float)):
		return false
	if not start.is_empty():
		if not (start.get("earned") is Dictionary and _number(start.get("total")) and _number(start.get("heat"))):
			return false
		var earned := {}
		for racket: Variant in start.earned:
			if not (racket is String and _number(start.earned[racket])):
				return false
			earned[racket] = int(start.earned[racket])
		start = {earned = earned, total = int(start.total), heat = int(start.heat)}
	var costs := {}
	for category: Variant in spent:
		if not (category is String and _number(spent[category])):
			return false
		costs[category] = int(spent[category])
	if not report.is_empty() and not (_number(report.get("day")) and report.get("income") is Dictionary
			and report.get("costs") is Dictionary and report.get("due") is Array):
		return false
	d.start = start
	d.spent = costs
	d.seen = int(seen)
	d.last = report
	return true


func on_op(sim: HustlerSim, op: Dictionary) -> void:
	_watch(sim, category_of(String(op.get("op", ""))))


func minute(sim: HustlerSim) -> void:
	if (data(sim, KEY).start as Dictionary).is_empty():
		_snap(sim)
		return
	# Between requests cash only drops when someone takes it (a rival, the shark's men, a skimmer).
	_watch(sim, "losses")


func new_day(sim: HustlerSim) -> void:
	var b := data(sim, KEY)
	if not (b.start as Dictionary).is_empty():
		var report := report_of(sim, b)
		b.last = report.duplicate(true)
		sim.events.append(report)
	_snap(sim)


func view(sim: HustlerSim) -> Dictionary:
	return {last = data(sim, KEY).last}


## The cost category request `op_name` files a drop in cash under.
static func category_of(op_name: String) -> String:
	if SPENDING.has(op_name):
		return SPENDING[op_name]
	if op_name.begins_with("buy_"):
		return "purchases"
	if op_name.begins_with("rent_"):
		return "rent"
	return "spending"


## All the player's money: dirty, clean and what the fronts are washing (handing cash to the fronts
## isn't spending it; their cut at midnight is).
static func total(state: HustlerState) -> int:
	return state.dirty_cash + state.clean_cash + state.laundering


## The day's report from block `b` (its start, what was spent) and the state now, just after
## midnight's bills: income by racket, costs by category, and whatever the books can't name as
## "other" on either side, so income - costs is always the change in money.
static func report_of(sim: HustlerSim, b: Dictionary) -> Dictionary:
	var s := sim.state
	var start: Dictionary = b.start
	var income := {}
	for racket: String in s.earned:
		var got := int(s.earned[racket]) - int(start.earned.get(racket, 0))
		if got > 0:
			income[racket] = got
	var costs := {}
	for category: String in b.spent:
		if int(b.spent[category]) > 0:
			costs[category] = int(b.spent[category])
	# Midnight, just now: rent for what is still held (it was paid), the wages paid, the fronts' cut.
	var rent := 0
	if s.has_motel_room:
		rent += sim.config.motel_rent_per_day
	if s.has_flat:
		rent += sim.config.flat_rent_per_day
	if s.has_garage:
		rent += sim.config.garage_rent_per_day
	var unpaid: Array = []
	var fee := 0
	var takings := 0
	for e in sim.events:
		match e.get("ev"):
			"wage_unpaid":
				unpaid.append(e.crew)
			"laundered":
				fee += int(e.fee)
			"business_takings":
				takings += int(e.amount)
	var wages := 0
	for person: Dictionary in s.crew:
		if person.jailed_until < 0 and not person.id in unpaid:
			wages += int(person.wage)
	_add(costs, "rent", rent)
	_add(costs, "wages", wages)
	_add(costs, "fee", fee)
	_add(income, "businesses", takings)
	var net := total(s) - int(start.total)
	var named := _sum(income) - _sum(costs)
	if net > named:
		_add(income, "other", net - named)
	elif net < named:
		_add(costs, "other", named - net)
	return {ev = "day_report", day = s.day(), income = income, costs = costs, net = net,
		heat_delta = s.heat - int(start.heat), heat = s.heat, dirty = s.dirty_cash, clean = s.clean_cash,
		due = due_lines(sim)}


## What is coming up, as lines: the shark's installment, a rival's raid, the fixer's package, a
## contract, Dorn's crate, the director's tips, and tonight's bills.
static func due_lines(sim: HustlerSim) -> Array:
	var s := sim.state
	var out := []
	if s.debt_balance > 0:
		if s.day() % HustlerConfig.DAYS_PER_WEEK == 0:
			out.append("The shark's week ended at midnight: he wanted $%d of the $%d you owe." % [sim.installment_due(), s.debt_balance])
		elif sim.installment_due() > 0:
			var due_day := (s.day() / HustlerConfig.DAYS_PER_WEEK + 1) * HustlerConfig.DAYS_PER_WEEK + 1
			out.append("The shark: $%d by day %d ($%d owed in all)." % [sim.installment_due(), due_day, s.debt_balance])
	if not s.raid.is_empty() and Empire.RIVALS.has(s.raid.get("rival")):
		out.append("%s are coming for your %s by %s." % [String(Empire.RIVALS[s.raid.rival].name).capitalize(), s.raid.get("target", "place"),
			stamp(int(s.raid.get("due", 0)))])
	if s.job_active and s.package_due >= 0:
		out.append("The fixer's package: by %s." % stamp(s.package_due))
	if not s.contract.is_empty():
		out.append("Contract: $%d, by %s." % [int(s.contract.get("pay", 0)), stamp(int(s.contract.get("due", 0)))])
	if not s.contraband.is_empty():
		out.append("Dorn's crate: at the drop by %s." % stamp(int(s.contraband.get("due", 0))))
	for o: Dictionary in Director.opportunities(sim):
		var reward: String = " (%s)" % o.reward if o.reward != "" else ""
		out.append("Tip: %s%s by %s." % [o.name, reward, stamp(int(o.due))])
	var bills := 0
	if s.has_motel_room:
		bills += sim.config.motel_rent_per_day
	if s.has_flat:
		bills += sim.config.flat_rent_per_day
	if s.has_garage:
		bills += sim.config.garage_rent_per_day
	for person: Dictionary in s.crew:
		bills += int(person.wage)
	if bills > 0:
		var short := "  You're short." if bills > s.dirty_cash else ""
		out.append("Tonight's rent and wages: $%d.%s" % [bills, short])
	return out


## The last day_report in `world` (Main's view of the simulation), or {}.
static func last(world: Dictionary) -> Dictionary:
	var block: Variant = world.get("ext", {}).get(KEY, {})
	var report: Variant = block.get("last", {}) if block is Dictionary else {}
	return report if report is Dictionary else {}


## Report `r` as text lines, money lined up for a monospace font.
static func report_lines(r: Dictionary) -> Array[String]:
	var lines: Array[String] = ["CAME IN"]
	var income: Dictionary = r.get("income", {})
	if income.is_empty():
		lines.append("  Nothing.")
	for racket: String in _by_size(income):
		lines.append("  %-26s %10s" % [RACKETS.get(racket, racket.capitalize()), "+" + money(int(income[racket]))])
	lines.append("WENT OUT")
	var costs: Dictionary = r.get("costs", {})
	if costs.is_empty():
		lines.append("  Nothing.")
	for category: String in _by_size(costs):
		lines.append("  %-26s %10s" % [COSTS.get(category, category.capitalize()), money(-int(costs[category]))])
	var net := int(r.get("net", 0))
	lines.append("  %-26s %10s" % ["Net", ("+" if net >= 0 else "") + money(net)])
	lines.append("  In hand: %s dirty, %s clean" % [money(int(r.get("dirty", 0))), money(int(r.get("clean", 0)))])
	var heat_delta := int(r.get("heat_delta", 0))
	var heat_word := "cooled by %d" % -heat_delta if heat_delta < 0 else "up %d" % heat_delta if heat_delta > 0 else "no change"
	lines.append("HEAT: %s (now %d)" % [heat_word, int(r.get("heat", 0))])
	lines.append("COMING UP")
	var due: Array = r.get("due", [])
	if due.is_empty():
		lines.append("  Nothing due.")
	for line: Variant in due:
		lines.append("  %s" % str(line))
	return lines


## The last report as rows for the phone's Bank app (Phone rows), or [] before the first one.
static func bank_rows(world: Dictionary) -> Array:
	var r := last(world)
	if r.is_empty():
		return []
	var rows: Array = [{text = "LAST NIGHT'S BOOKS (day %d)" % int(r.get("day", 0)), colour = Color("7ee08a")}]
	for line in report_lines(r):
		rows.append(line)
	return rows


## "$12,400" (negative amounts "-$300").
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return "%s$%s%s" % ["-" if amount < 0 else "", digits, out]


## "day 3 14:05" for in-game minute `minute`.
static func stamp(minute: int) -> String:
	return "day %d %02d:%02d" % [minute / HustlerConfig.MINUTES_PER_DAY + 1, minute / 60 % 24, minute % 60]


func _snap(sim: HustlerSim) -> void:
	var b := data(sim, KEY)
	var earned := {}
	for racket: String in sim.state.earned:
		earned[racket] = int(sim.state.earned[racket])
	b.start = {earned = earned, total = total(sim.state), heat = sim.state.heat}
	b.seen = total(sim.state)
	b.spent = {}


## Files a drop in cash since it was last looked at under `category`.
func _watch(sim: HustlerSim, category: String) -> void:
	var b := data(sim, KEY)
	var now := total(sim.state)
	if int(b.seen) >= 0 and now < int(b.seen):
		_add(b.spent, category, int(b.seen) - now)
	b.seen = now


static func _add(table: Dictionary, k: String, amount: int) -> void:
	if amount > 0:
		table[k] = int(table.get(k, 0)) + amount


static func _sum(table: Dictionary) -> int:
	var out := 0
	for k: String in table:
		out += int(table[k])
	return out


## The keys of `table`, biggest amount first.
static func _by_size(table: Dictionary) -> Array:
	var keys := table.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(table[a]) > int(table[b]))
	return keys


static func _number(v: Variant) -> bool:
	return v is int or v is float
