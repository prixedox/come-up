class_name HustlerSim
extends RefCounted
## Hustler layer rules. Presentation calls the commands; time moves only through advance().
## Runs on the host only. Each command returns "" when applied, else why it was refused:
## a refused command is normal gameplay. A caller passing an impossible value is a bug and
## also pushes an error.

var config: HustlerConfig
var state: HustlerState

var _rng := RandomNumberGenerator.new()


func _init(p_config: HustlerConfig, p_state: HustlerState) -> void:
	config = p_config
	state = p_state


static func new_game(p_config: HustlerConfig, seed: int) -> HustlerState:
	var s := HustlerState.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	s.rng_state = rng.state
	s.dirty_cash = p_config.starting_dirty_cash
	s.debt_balance = p_config.starting_debt
	s.lockpick_level = p_config.starting_lockpick_level
	return s


func advance(minutes: int) -> void:
	if minutes < 0:
		push_error("HustlerSim.advance: time can't run backwards (%d minutes)." % minutes)
		return
	for i in minutes:
		state.minute += 1
		if state.package_due >= 0 and state.minute > state.package_due:
			state.job_active = false
			state.package_due = -1
			state.jobs_failed += 1
		if not state.batch.is_empty() and state.minute >= state.batch.ready_at_minute:
			state.fake_cash.append({face_value = config.print_batch_face_value, quality = state.batch.quality})
			state.batch = {}
		if state.minute % HustlerConfig.MINUTES_PER_DAY == 0:
			_start_new_day()


func steal_car(tier: HustlerConfig.CarTier) -> String:
	var car: Dictionary = config.car_tiers[tier]
	if state.lockpick_level < car.lockpick_level:
		return "Needs lockpick level %d." % car.lockpick_level
	if car.needs_hacking_tool and not state.has_hacking_tool:
		return "Needs a hacking tool."
	state.stolen_cars.append(tier)
	state.thefts += 1
	while config.thefts_for_lockpick.has(state.lockpick_level + 1) \
			and state.thefts >= config.thefts_for_lockpick[state.lockpick_level + 1]:
		state.lockpick_level += 1
	return ""


func strip_car(tier: HustlerConfig.CarTier) -> String:
	var at := state.stolen_cars.find(tier)
	if at < 0:
		return "No stolen car of that kind to strip."
	state.stolen_cars.remove_at(at)
	var car: Dictionary = config.car_tiers[tier]
	var value := _roll(car.min_part_value, car.max_part_value)
	if not state.has_garage:
		value = value * config.alley_strip_yield_percent / 100
	state.parts_value += value
	return ""


## `haggle`: -1 (lost the haggle) .. 1 (won it), from the haggling minigame.
func sell_parts(haggle: float) -> String:
	if haggle < -1.0 or haggle > 1.0:
		push_error("HustlerSim.sell_parts: haggle %s is outside -1..1." % haggle)
		return "Invalid haggle."
	if state.parts_value == 0:
		return "No parts to sell."
	var rate := config.fence_payout_percent / 100.0 * (1.0 + haggle * config.haggle_range_percent / 100.0)
	state.dirty_cash += roundi(state.parts_value * rate)
	state.parts_value = 0
	return ""


## The first day is paid up front so renting just before midnight isn't a free day.
func rent_garage() -> String:
	if state.has_garage:
		return "Garage already rented."
	if not _try_pay(config.garage_rent_per_day):
		return "Garage rent is $%d." % config.garage_rent_per_day
	state.has_garage = true
	return ""


func buy_printer() -> String:
	if state.has_printer:
		return "Printer already owned."
	if not _try_pay(config.printer_price):
		return "Printer costs $%d." % config.printer_price
	state.has_printer = true
	return ""


## `quality`: 0..1, from the hand-done steps (paper, drying, aging).
func start_print_batch(quality: float) -> String:
	if quality < 0.0 or quality > 1.0:
		push_error("HustlerSim.start_print_batch: quality %s is outside 0..1." % quality)
		return "Invalid quality."
	if not state.has_printer:
		return "No printer."
	if not state.batch.is_empty():
		return "A batch is already printing."
	if not _try_pay(config.print_batch_supplies_cost):
		return "Paper and ink cost $%d." % config.print_batch_supplies_cost
	state.batch = {ready_at_minute = state.minute + config.print_batch_minutes, quality = quality}
	return ""


func sell_fake_cash() -> String:
	if state.fake_cash.is_empty():
		return "No fake cash to sell."
	for lot in state.fake_cash:
		var percent := lerpf(config.fake_cash_min_price_percent, config.fake_cash_max_price_percent, lot.quality)
		state.dirty_cash += roundi(lot.face_value * percent / 100.0)
	state.fake_cash.clear()
	return ""


func current_job() -> Dictionary:
	return Jobs.LIST[mini(state.jobs_done, Jobs.LIST.size() - 1)]


func take_job() -> String:
	if state.job_active:
		return "Finish the job you have first: %s." % current_job().title
	var job := current_job()
	if job.get("once_a_day", false) and state.job_taken_day == state.day():
		return "Nothing more today. Come back tomorrow."
	state.job_active = true
	state.job_taken_day = state.day()
	if job.goal == "deliver":
		state.package_due = state.minute + job.minutes
	elif job.has("done_if") and state.get(job.done_if):
		job_event(job.goal)
	return ""


func deliver() -> String:
	if not (state.job_active and current_job().goal == "deliver"):
		return "No package to deliver."
	return ""


## A request named `goal` was applied: if it is what the current job asks for, the fixer pays and
## the next job comes up. Returns what he paid, 0 when the request wasn't the job.
func job_event(goal: String) -> int:
	if not state.job_active or current_job().goal != goal:
		return 0
	var pay: int = current_job().pay
	state.dirty_cash += pay
	state.jobs_done += 1
	state.job_active = false
	state.package_due = -1
	return pay


func pay_debt(amount: int) -> String:
	if amount <= 0:
		push_error("HustlerSim.pay_debt: payment must be positive, got %d." % amount)
		return "Invalid amount."
	if state.debt_balance == 0:
		return "No debt left."
	if amount > state.debt_balance:
		return "Only $%d is owed." % state.debt_balance
	if not _try_pay(amount):
		return "Only $%d in hand." % state.dirty_cash
	state.debt_balance -= amount
	state.debt_paid_this_week += amount
	return ""


func _start_new_day() -> void:
	if state.has_motel_room:
		state.has_motel_room = _try_pay(config.motel_rent_per_day)
	if state.has_garage:
		state.has_garage = _try_pay(config.garage_rent_per_day)
	if state.day() % HustlerConfig.DAYS_PER_WEEK == 0:
		_collect_installment()


## Whatever the player paid this week counts; the loan shark takes the rest of the installment
## in one go or adds the penalty. Escalation beyond that (beating, car taken) is presentation's
## job, driven by missed_payments.
func _collect_installment() -> void:
	var due := mini(config.weekly_installment, state.debt_balance + state.debt_paid_this_week) - state.debt_paid_this_week
	state.debt_paid_this_week = 0
	if due <= 0:
		return
	if _try_pay(due):
		state.debt_balance -= due
		return
	state.debt_balance += state.debt_balance * config.missed_payment_penalty_percent / 100
	state.missed_payments += 1


func _try_pay(amount: int) -> bool:
	if state.dirty_cash < amount:
		return false
	state.dirty_cash -= amount
	return true


func _roll(from: int, to: int) -> int:
	_rng.state = state.rng_state
	var value := _rng.randi_range(from, to)
	state.rng_state = _rng.state
	return value
