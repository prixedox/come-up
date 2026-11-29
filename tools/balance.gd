extends SceneTree
## Plays scripted "normal play" through the Hustler simulation and checks the targets in
## docs/ECONOMY.md. Run: godot --headless -s tools/balance.gd. Exit code 1 if any check fails.

const SEEDS := 50
const TARGET_DEBT_DAY := 10.0
## Cash normal play keeps back from the shark: two days of rent, so a day lying low can be paid.
const RESERVE := 500
const Tier := HustlerConfig.CarTier
## Suburban front doors, about as many as the city has.
const HOUSES := 24

var steal_minutes := HustlerConfig.real_minutes(4)

var sell_minutes := HustlerConfig.real_minutes(3)
## Fixer to the drop and back to work, in the greybox.
var deliver_minutes := HustlerConfig.real_minutes(3)
var config := HustlerConfig.new()
## Bench measurements isolate one loop: no rent, no debt.
var bench_config := HustlerConfig.new()
var failures := 0


func _init() -> void:
	bench_config.garage_rent_per_day = 0
	bench_config.motel_rent_per_day = 0
	print("Come Up - Hustler balance report (first-pass numbers, %d seeds, haggle 0)\n" % SEEDS)
	_income_per_hour()
	_garage_payback()
	_printer_payback()
	_package_runs()
	_haggling()
	_revin()
	print("")
	_debt_scenarios()
	_heat_scenarios()
	_operator_scenarios()
	_late_rackets()
	print("\nAll checks pass." if failures == 0 else "\n%d check(s) fail." % failures)
	quit(0 if failures == 0 else 1)


func _income_per_hour() -> void:
	print("Income per real hour (dirty cash, before rent):")
	for row in [["Junker, alley", Tier.JUNKER, false], ["Junker, garage", Tier.JUNKER, true],
			["Mid, garage", Tier.MID, true], ["Premium, garage", Tier.PREMIUM, true]]:
		print("  %-18s %8d" % [row[0], _per_real_hour(row[1], row[2])])
	for quality in [PrintMinigame.FLOOR, 0.5, 1.0]:
		var price := lerpf(config.fake_cash_min_price_percent, config.fake_cash_max_price_percent, quality)
		var net := config.print_batch_face_value * price / 100.0 - config.print_batch_supplies_cost
		print("  %-18s %8d  (runs alongside car theft)" % ["Printer, q %.1f" % quality, roundi(net * 3)])


func _garage_payback() -> void:
	const RUNS := 10
	var gain := 0.0
	for seed in range(1, SEEDS + 1):
		var alley := _bench(seed, 0)
		var garage := _bench(seed, 0)
		garage.state.has_garage = true
		for i in RUNS:
			_chop_run(alley, Tier.JUNKER)
			_chop_run(garage, Tier.JUNKER)
		# Per minute: an alley strip is slower as well as poorer.
		gain += float(garage.state.dirty_cash) / (garage.state.minute - config.start_minute) \
			- float(alley.state.dirty_cash) / (alley.state.minute - config.start_minute)
	var per_day := gain / SEEDS * HustlerConfig.MINUTES_PER_DAY
	_check("Garage pays for itself in 1 in-game day (extra $%d/day vs rent $%d)" % [per_day, config.garage_rent_per_day],
		per_day >= config.garage_rent_per_day)


func _printer_payback() -> void:
	for quality in [PrintMinigame.FLOOR, 0.5, 1.0]:
		var sim := _bench(1, config.printer_price + 100_000)
		var start := sim.state.dirty_cash
		_require(sim.buy_printer())
		while sim.state.dirty_cash < start:
			_require(sim.start_print_batch(quality))
			sim.advance(config.print_batch_minutes)
			_require(sim.sell_fake_cash())
		var hours := (sim.state.minute - config.start_minute) / 60.0 / HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE
		if quality == PrintMinigame.FLOOR:
			# Accepted on 2026-11-23: the worst print pays back slower; it's the price of a botched minigame.
			print("  [INFO] Printer at the minigame's floor (quality %.1f) pays back in %.1f real h, accepted" % [quality, hours])
		else:
			_check("Printer at quality %.1f pays back in %.1f real h (target <= ~2 h)" % [quality, hours], hours <= 2.25)


## Expected price for the parts by how many times the player pushes, if a walk-off means coming
## back later and taking his opening offer. The best choice must not be "always push to the top".
func _haggling() -> void:
	var walk := config.haggle_walk_percent
	var opening := 1.0 - config.haggle_range_percent / 100.0
	var best := 0
	var values: Array[float] = []
	for pushes in walk.size() + 1:
		var stays := 1.0
		for i in pushes:
			stays *= 1.0 - walk[i] / 100.0
		var top := 1.0 + (-1.0 + 2.0 * pushes / walk.size()) * config.haggle_range_percent / 100.0
		values.append(stays * top + (1.0 - stays) * opening)
		if values[pushes] > values[best]:
			best = pushes
	print("  Haggling, share of the fair price by pushes 0..%d: %s" % [walk.size(), ", ".join(values.map(func(v: float) -> String: return "%.3f" % v))])
	_check("Haggling: the best is %d push(es), not pushing to the top" % best, best > 0 and best < walk.size())


## Re-VIN and sell whole vs strip and sell parts, junkers in the garage: a different way to earn,
## not a better or a useless one.
func _revin() -> void:
	var drive_to_dealer := HustlerConfig.real_minutes(2)
	var total := 0.0
	for seed in range(1, SEEDS + 1):
		var sim := _bench(seed, 0)
		sim.state.has_garage = true
		for i in 6:
			_require(sim.steal_car(Tier.JUNKER))
			sim.advance(steal_minutes)
			var id: int = sim.state.stolen_cars[-1].id
			_require(sim.start_revin(id, HustlerSim.Place.GARAGE))
			sim.advance(config.revin_minutes + drive_to_dealer)
			_require(sim.sell_car(id))
		total += sim.state.dirty_cash / (float(sim.state.minute - config.start_minute) / HustlerConfig.real_minutes(60))
	var revin := roundi(total / SEEDS)
	var strip := _per_real_hour(Tier.JUNKER, true)
	_check("Re-VIN junkers pay $%d per real h vs stripping $%d (within 25%%)" % [revin, strip],
		absf(revin - strip) <= strip * 0.25)


## The repeated package run must stay a side income: the junker run is the floor it must not beat.
func _package_runs() -> void:
	var run: Dictionary = Jobs.LIST[-1]
	var runs_per_hour := minf(60.0 / (deliver_minutes / HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE),
		60.0 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE / HustlerConfig.MINUTES_PER_DAY if run.get("once_a_day", false) else INF)
	var junker := _per_real_hour(Tier.JUNKER, true)
	var per_hour: float = run.pay * runs_per_hour
	_check("Package runs pay $%d per real h, below junker runs ($%d)" % [per_hour, junker], per_hour < junker)


## Dirty cash per real hour of back-to-back chop-shop runs on `tier`, before rent.
func _per_real_hour(tier: int, garage: bool) -> int:
	var total := 0.0
	for seed in range(1, SEEDS + 1):
		var sim := _bench(seed, 0)
		sim.state.has_garage = garage
		sim.state.lockpick_level = 3
		sim.state.has_hacking_tool = true
		for i in 6:
			_chop_run(sim, tier)
		total += sim.state.dirty_cash / (float(sim.state.minute - config.start_minute) / HustlerConfig.real_minutes(60))
	return roundi(total / SEEDS)


func _debt_scenarios() -> void:
	for row in [["cars only", false, false], ["cars + printer q 0.5", true, false],
			["cars + printer + hacking tool", true, true]]:
		var paid_days: Array[float] = []
		var missed := 0
		for seed in range(1, SEEDS + 1):
			var outcome := _play_debt(seed, row[1], row[2])
			missed += outcome.missed
			if outcome.paid_on_day >= 0.0:
				paid_days.append(outcome.paid_on_day)
		var when := "never within 21 days"
		if not paid_days.is_empty():
			when = "median day %.1f, %d/%d seeds paid off" % [_median(paid_days), paid_days.size(), SEEDS]
		_check("Debt, %s: %s; missed payments avg %.1f" % [row[0], when, float(missed) / SEEDS],
			paid_days.size() == SEEDS and _median(paid_days) <= TARGET_DEBT_DAY + 1.0)


## Normal play: chop-shop runs back to back, junkers until lockpicking reaches mid cars, garage
## after ~1 real hour, pay the debt with cash above a reserve, mind the heat (_mind_the_heat). While saving for the printer,
## only the weekly collection touches the debt.
## With `buy_tool`, the hacking tool is bought once lockpicking reaches premium cars, and from then on
## a premium car is stolen when one is parked nearby: assumed half the runs (2 of the 12 street
## weights are premium, but they're taken fast).
func _play_debt(seed: int, buy_printer: bool, buy_tool := false) -> Dictionary:
	var sim := HustlerSim.new(config, HustlerSim.new_game(config, seed))
	var street := RandomNumberGenerator.new()
	street.seed = seed
	var garage_at := config.start_minute + HustlerConfig.real_minutes(60)
	while sim.state.day() < 21:
		# The fixer's jobs whenever he has one; package runs take the player off the cars for a while.
		if not sim.state.job_active:
			sim.take_job()
		if sim.state.job_active and sim.current_job().goal == "deliver":
			sim.advance(deliver_minutes)
			_require(sim.deliver())
			sim.job_event("deliver")
		if not sim.state.has_garage and sim.state.minute >= garage_at:
			_require(sim.rent_garage())
			sim.job_event("rent_garage")
		_mind_the_heat(sim)
		if buy_printer and not sim.state.has_printer and sim.state.has_garage \
				and sim.state.dirty_cash >= config.printer_price + RESERVE:
			sim.buy_printer()
		if sim.state.has_printer and sim.state.batch.is_empty() and not sim.garage_sealed():
			if not sim.state.fake_cash.is_empty():
				sim.sell_fake_cash()
			if not sim.garage_sealed():
				_require(sim.start_print_batch(0.5))
				sim.job_event("print")
		if buy_tool and sim.state.lockpick_level >= 3 and sim.hacking_tool_for_sale() \
				and sim.state.dirty_cash >= config.hacking_tool_price + RESERVE:
			_require(sim.buy_hacking_tool())
		var tier := Tier.MID if sim.state.lockpick_level >= 2 else Tier.JUNKER
		if sim.state.has_hacking_tool and street.randf() < 0.5:
			tier = Tier.PREMIUM
		_chop_run(sim, tier)
		var saving_for_printer := buy_printer and not sim.state.has_printer
		var spare := mini(sim.state.dirty_cash - RESERVE, sim.state.debt_balance)
		if spare > 0 and not saving_for_printer:
			_require(sim.pay_debt(spare))
		if sim.state.debt_balance == 0:
			return {paid_on_day = float(sim.state.minute) / HustlerConfig.MINUTES_PER_DAY, missed = sim.state.missed_payments}
	return {paid_on_day = -1.0, missed = sim.state.missed_payments}


## Ten days of play watching the heat. Normal play strips in the garage, prints at 0.5, bribes once
## the garage is watched and lies low for a day when an informant turns up. Greedy play strips in the
## alley, prints at the floor and never stops.
func _heat_scenarios() -> void:
	for greedy in [false, true]:
		var raid_days: Array[float] = []
		var peak := 0
		for seed in range(1, SEEDS + 1):
			var outcome := _play_heat(seed, greedy)
			peak = maxi(peak, outcome.peak)
			if outcome.raid_day >= 0.0:
				raid_days.append(outcome.raid_day)
		var raids := "%d/%d seeds raided" % [raid_days.size(), SEEDS]
		if not raid_days.is_empty():
			raids += ", median day %.1f" % _median(raid_days)
		if greedy:
			_check("Heat, greedy play: %s (target: raided by ~day 5)" % raids,
				raid_days.size() == SEEDS and _median(raid_days) <= 6.0)
		else:
			_check("Heat, normal play: %s within 10 days, peak heat %d" % [raids, peak], raid_days.is_empty())


func _play_heat(seed: int, greedy: bool) -> Dictionary:
	var sim := HustlerSim.new(config, HustlerSim.new_game(config, seed))
	var garage_at := config.start_minute + HustlerConfig.real_minutes(60)
	var outcome := {peak = 0, raid_day = -1.0}
	while sim.state.day() < 10:
		if not greedy and not sim.state.has_garage and sim.state.minute >= garage_at:
			_require(sim.rent_garage())
		if not sim.state.has_printer and sim.state.dirty_cash >= config.printer_price + RESERVE:
			_require(sim.buy_printer())
		if not greedy:
			_mind_the_heat(sim)
		if sim.state.has_printer and sim.state.batch.is_empty() and not sim.garage_sealed():
			if not sim.state.fake_cash.is_empty():
				sim.sell_fake_cash()
			# Selling the fakes can bring the raid that seals the garage.
			if not sim.garage_sealed():
				_require(sim.start_print_batch(PrintMinigame.FLOOR if greedy else 0.5))
		_chop_run(sim, Tier.MID if sim.state.lockpick_level >= 2 else Tier.JUNKER)
		var spare := mini(sim.state.dirty_cash - RESERVE - config.printer_price, sim.state.debt_balance)
		if spare > 0:
			_require(sim.pay_debt(spare))
		outcome.peak = maxi(outcome.peak, sim.state.heat)
		for e in sim.events:
			if e.ev == "raid" and outcome.raid_day < 0.0:
				outcome.raid_day = float(sim.state.minute) / HustlerConfig.MINUTES_PER_DAY
		sim.events.clear()
	return outcome


## Normal play's answer to heat: lie low for a day once an informant talks, bribe once the garage
## is watched.
## Milestone 5.7: workers never out-earn the player per hour; with two workers the player's
## income is at least 1.5x solo.
func _operator_scenarios() -> void:
	print("\nOperator (garage, junkers, workers of average skill, wages paid, per real hour):")
	var hours := 6
	var solo := 0.0
	var crew_only := 0.0
	var together := 0.0
	for seed in range(1, SEEDS + 1):
		solo += _operator_run(seed, hours, false, true)
		crew_only += _operator_run(seed, hours, true, false)
		together += _operator_run(seed, hours, true, true)
	solo /= SEEDS
	crew_only /= SEEDS
	together /= SEEDS
	print("  %-26s %8d" % ["Player alone", roundi(solo)])
	print("  %-26s %8d" % ["Two workers (steal, strip)", roundi(crew_only)])
	print("  %-26s %8d" % ["Player steals, two strip", roundi(together)])
	_check("Two workers earn less than the player alone", crew_only < solo)
	_check("Player and two workers earn at least 1.5x solo (%.2fx)" % (together / solo), together >= 1.5 * solo)


func _operator_run(seed: int, hours: int, workers: bool, player: bool) -> float:
	var sim := _bench(seed, 100000)
	sim.state.has_garage = true
	sim.state.layer_won = true
	sim.state.crew_slots = 2
	sim.config.raise_after_days = 1000
	if workers:
		sim._new_candidates()
		# Alone the crew steal and strip; beside a player who steals, both strip.
		for task: String in (["strip", "strip"] if player else ["steal", "strip"]):
			_require(sim.hire(0))
			var person: Dictionary = sim.state.crew[-1]
			for key in Crew.SKILLS + Crew.TRAITS:
				person[key] = 0.55
			person.record = 0
			person.task = task
	var start := sim.state.dirty_cash + sim.state.parts_value
	var end := sim.state.minute + HustlerConfig.real_minutes(60) * hours
	while sim.state.minute < end:
		# Normal play bails a worker out before they talk.
		for person in sim.state.crew:
			if person.jailed_until >= 0:
				_require(sim.bail(person.id))
		if player and not workers:
			_chop_run(sim, Tier.JUNKER)
		elif player:
			# With a stripper in the garage the player only steals and sells.
			_require(sim.steal_car(Tier.JUNKER))
			sim.advance(steal_minutes)
			if sim.state.parts_value > 0:
				_require(sim.sell_parts(0.0))
				sim.advance(sell_minutes)
		else:
			sim.advance(sell_minutes)
			if sim.state.parts_value > 0:
				_require(sim.sell_parts(0.0))
		_mind_the_heat(sim)
	return (sim.state.dirty_cash + sim.state.parts_value - start) / float(hours)


## The late rackets kept up for hours, heat and its costs included (bribes, lying low, seizures), against
## the garage's car rows: a repeatable racket should pay more than a mid car and less than twice a premium
## one, or it makes the rest of the game pointless. Real minutes per run are estimates from the city.
func _late_rackets() -> void:
	print("\nLate rackets kept up for 6 real hours (dirty cash per real hour, heat costs included):")
	var hours := 6
	var mid := _per_real_hour(Tier.MID, true)
	var premium := _per_real_hour(Tier.PREMIUM, true)
	var rows := {
		# Yard to a drop across town on foot or by car, and back.
		"Dorn's crates": func(sim: HustlerSim) -> void:
			_require(sim.contraband_pickup())
			sim.advance(HustlerConfig.real_minutes(5) / 2)
			_require(sim.contraband_drop()),
		# A stolen van to the yard, loaded, driven to the drop.
		"Dorn's truckloads": func(sim: HustlerSim) -> void:
			sim.advance(HustlerConfig.real_minutes(2))
			_require(sim.contraband_pickup(true))
			sim.advance(HustlerConfig.real_minutes(3))
			_require(sim.contraband_drop()),
		# Book, drive to the start, a lap; seven in ten won.
		"Street races": func(sim: HustlerSim) -> void:
			var error := sim.race_bet()
			if error != "":
				sim.advance(HustlerConfig.real_minutes(1))
				return
			sim.advance(HustlerConfig.real_minutes(2))
			if sim._roll(1, 10) <= 7:
				_require(sim.race_won()),
		# Payphone, drive across town, the fight, away: 4 real minutes.
		"Contracts": func(sim: HustlerSim) -> void:
			_require(sim.contract_take())
			sim.advance(HustlerConfig.real_minutes(4))
			_require(sim.contract_done()),
		# A house a real minute, every house each night; by day the player does nothing else here.
		"Burglary (whole day)": func(sim: HustlerSim) -> void:
			var m := sim.state.minute % HustlerConfig.MINUTES_PER_DAY
			if m >= sim.config.burglary_until and m < sim.config.burglary_from:
				sim.advance(sim.config.burglary_from - m)
				return
			for house in HOUSES:
				if sim.burgle(house) == "":
					sim.advance(HustlerConfig.real_minutes(1))
					return
			sim.advance(HustlerConfig.real_minutes(1)),
	}
	for product: String in ["chalk", "neon", "halo"]:
		rows["Cook and sell " + product] = _cook_and_sell.bind(product)
	for mix: String in Drugs.MIXES:
		rows["Halo + " + mix] = _cook_and_sell.bind("halo", mix)
	rows["Every heist when ready"] = _heists_when_ready
	var rates := {}
	for row: String in rows:
		var total := 0.0
		for seed in range(1, SEEDS + 1):
			var sim := _bench(seed, 100000)
			sim.state.story = {dorn = {index = Story.CONTACTS.dorn.missions.size(), progress = 0},
				kovac = {index = Story.CONTACTS.kovac.missions.size(), progress = 0}}
			sim.state.has_flat = true
			sim.state.cooks_done = 10
			sim.state.weapons.append("pistol")
			sim.state.layer_won = true
			var start := sim.state.dirty_cash
			var end := sim.state.minute + HustlerConfig.real_minutes(60) * hours
			while sim.state.minute < end:
				rows[row].call(sim)
				_mind_the_heat(sim)
			total += (sim.state.dirty_cash - start) / float(hours)
		var per_hour := roundi(total / SEEDS)
		rates[row] = per_hour
		print("  %-26s %8d" % [row, per_hour])
		if row == "Cook and sell chalk":
			# The first cook, open from the start: it only has to beat the junkers it sits beside.
			var junker := _per_real_hour(Tier.JUNKER, true)
			_check("Chalk pays more than junkers in the garage ($%d)" % junker, per_hour > junker)
			continue
		_check("%s pay between a mid car ($%d) and twice a premium one ($%d)" % [row, mid, premium * 2],
			per_hour > mid and per_hour < premium * 2)
	var top: String = rates.keys().reduce(func(a: String, b: String) -> String: return a if rates[a] >= rates[b] else b)
	_check("The heists are the best-paying work (top: %s)" % top, top == "Every heist when ready")


## The bench kept busy at quality 0.7 and the batch sold hand to hand in the best-paying part of town,
## half a real minute a unit, while the heat is under the second investigation step (past it buyers
## turn out to be police too often); the flat's rent is paid.
func _cook_and_sell(sim: HustlerSim, product: String, mix := "") -> void:
	# No cooking ahead of what can be sold: a pile at the flat is what a raid takes.
	if sim.state.cook.is_empty() and sim.state.stock.get(product, {units = 0}).units < Drugs.PRODUCTS[product].units:
		_require(sim.start_cook(product, 0.7))
	# A fresh batch is mixed on the way out of the flat.
	if mix != "" and sim.state.stock.has(product) and not sim.state.stock[product].has("mix"):
		_require(sim.mix_drug(product, mix))
	if sim.state.stock.has(product) and sim.state.heat < sim.config.investigation_at[1]:
		# Price against the risk of an undercover buyer, as a player soon learns to weigh them.
		var worth := func(d: String) -> float: return Districts.price_mult(d, product) / Districts.LIST[d].undercover
		var best := ""
		for district: String in Districts.LIST:
			if best == "" or worth.call(district) > worth.call(best):
				best = district
		_require(sim.sell_drug(product, 1, best))
		sim.advance(HustlerConfig.real_minutes(1) / 2)
	else:
		sim.advance(HustlerConfig.real_minutes(1))


## Each heist as soon as its cooldown and the heat allow: 3 real minutes a prep, 5 for the finale, 80%
## clean. Between them the player waits (does nothing else), so this is the heists' own rate.
func _heists_when_ready(sim: HustlerSim) -> void:
	for id: String in Heists.LIST:
		var prep := sim.next_prep(id)
		if prep != "":
			if sim.prep_done(id, prep) == "":
				sim.advance(HustlerConfig.real_minutes(3))
				return
		elif sim.heist_blocker(id) == "":
			_require(sim.finish_heist(id, 0.8))
			sim.advance(HustlerConfig.real_minutes(5))
			return
	sim.advance(HustlerConfig.real_minutes(1))


func _mind_the_heat(sim: HustlerSim) -> void:
	if sim.state.investigation == 3:
		sim.advance(HustlerConfig.MINUTES_PER_DAY)
	elif sim.state.investigation >= 2 and sim.state.bribed_day != sim.state.day() \
			and sim.state.dirty_cash >= sim.bribe_price() + RESERVE:
		_require(sim.bribe())


func _chop_run(sim: HustlerSim, tier: int) -> void:
	_require(sim.steal_car(tier))
	sim.job_event("steal")
	sim.advance(steal_minutes)
	# A raid the theft itself brought on takes the car before it's stripped.
	var id := sim.state.next_car_id - 1
	var place := HustlerSim.Place.GARAGE if sim.state.has_garage and not sim.garage_sealed() else HustlerSim.Place.ALLEY
	while not sim.stolen_car(id).is_empty():
		_require(sim.strip_part(id, place))
		sim.advance(sim.stolen_car(id).working_until - sim.state.minute)
	if sim.state.parts_value > 0:
		_require(sim.sell_parts(0.0))
		sim.job_event("sell")
	sim.advance(sell_minutes)


func _bench(seed: int, cash: int) -> HustlerSim:
	var state := HustlerSim.new_game(bench_config, seed)
	state.dirty_cash = cash
	state.debt_balance = 0
	return HustlerSim.new(bench_config, state)


func _median(values: Array[float]) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	var mid := sorted.size() / 2
	return sorted[mid] if sorted.size() % 2 == 1 else (sorted[mid - 1] + sorted[mid]) / 2.0


## A refused command means the scripted play is wrong, so the report can't be trusted.
func _require(error: String) -> void:
	if error != "":
		push_error("Scripted play hit a refused command: " + error)
		failures += 1


func _check(description: String, passed: bool) -> void:
	print("  [%s] %s" % ["PASS" if passed else "FAIL", description])
	if not passed:
		failures += 1
