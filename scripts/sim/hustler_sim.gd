class_name HustlerSim
extends RefCounted
## Hustler layer rules. Presentation calls the commands; time moves only through advance().
## Runs on the host only. Each command returns "" when applied, else why it was refused:
## a refused command is normal gameplay. A caller passing an impossible value is a bug and
## also pushes an error.

## Where a car is stripped: the rented garage keeps every part and works faster.
enum Place { ALLEY, GARAGE }

var config: HustlerConfig
var state: HustlerState
## What happened since presentation last looked: {ev: "part_off", id, part, value},
## {ev: "stripped", id}, {ev: "job_paid", title, pay}, {ev: "job_failed", title},
## {ev: "fence_walked", until}, {ev: "crate_tailed"}, {ev: "tail_shaken"}, {ev: "crate_seized", to}, {ev: "batch_done", face_value, quality}, {ev: "rent_unpaid", what},
## {ev: "installment_soon", due, day}, {ev: "shark_collected", missed, cash, car_id, printer},
## {ev: "revinned", id}, {ev: "layer_won", day, earned}, {ev: "seen", heat},
## {ev: "candidates"} (the fixer has new people), {ev: "crew_stole", id, crew} (a worker brought a
## car in), {ev: "wage_unpaid", crew}, {ev: "laundered", amount, fee}, {ev: "crew_arrested", crew, bail},
## {ev: "crew_talked", crew}, {ev: "crew_skimmed", crew, what, amount}, {ev: "crew_raise", crew, amount},
## {ev: "crew_quit", crew}, {ev: "hospital", bill}, {ev: "cooked", product, units, quality},
## {ev: "undercover", units, fine} (a buyer was a cop), {ev: "heist_done", heist, take}, {ev: "dealer_robbed", crew, name, product, units, cash, rival, district}, {ev: "investigation", step}, {ev: "raid", car_ids, parts, until}, {ev: "chase"} (the thief
## is wanted), {ev: "busted", fine, car_id}. Presentation
## empties it; not saved.
var events: Array[Dictionary] = []
## The part of town the request being applied was made in (HustlerOps.apply sets it from op.district,
## "" without one): where a crime with no district of its own heats (DistrictHeat). Not saved.
var op_district := ""
## The profile id of the player whose request is being applied (HustlerOps.apply sets it, "" for
## none): their skills (Skills) shade the fence and the street, and per-player systems (Wardrobe) read it.
## Not saved.
var op_player := ""

var _rng := RandomNumberGenerator.new()


func _init(p_config: HustlerConfig, p_state: HustlerState) -> void:
	config = p_config
	state = p_state


static func new_game(p_config: HustlerConfig, seed: int) -> HustlerState:
	var s := HustlerState.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	s.rng_state = rng.state
	s.minute = p_config.start_minute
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
			events.append({ev = "job_failed", title = current_job().title})
			Rep.lose(self, "job_failed")
		_contraband_clock()
		_contract_clock()
		Empire.raid_clock(self)
		for person in state.crew:
			_work(person)
		if not state.cook.is_empty() and state.minute >= state.cook.ready_at:
			_finish_cook()
		for plant in state.plants:
			if state.minute > plant.dry_at:
				plant.quality = maxf(0.0, plant.quality - config.drought_per_minute)
		for car in state.stolen_cars.duplicate():
			if car.working_until >= 0 and state.minute >= car.working_until:
				if car.work == "revin":
					car.working_until = -1
					car.revinned = true
					events.append({ev = "revinned", id = car.id})
				else:
					_part_off(car)
		if not state.batch.is_empty() and state.minute >= state.batch.ready_at_minute:
			state.fake_cash.append({face_value = config.print_batch_face_value, quality = state.batch.quality})
			events.append({ev = "batch_done", face_value = config.print_batch_face_value, quality = state.batch.quality})
			state.batch = {}
		SimModules.minute(self)
		if state.minute % HustlerConfig.MINUTES_PER_DAY == 0:
			_start_new_day()


## Player `id`'s profile ({name, joined_day}), made on first use; a non-empty `display_name`
## renames it. Per-player systems keep their state under this id.
func profile(id: String, display_name := "") -> Dictionary:
	if not state.profiles.has(id):
		state.profiles[id] = {name = Profile.default_name(id), joined_day = state.day()}
	var shown := Profile.clean_name(display_name)
	if shown != "":
		state.profiles[id].name = shown
	return state.profiles[id]


## A theft where no townspeople could look (the greybox, balance runs): it is seen by chance,
## witness_percent of the time.
func steal_car(tier: HustlerConfig.CarTier, district := "old_town") -> String:
	var err := _cant_steal(tier)
	if err != "":
		return err
	_take_car(tier)
	_rng.state = state.rng_state
	var seen := _rng.randi_range(1, 100) <= config.witness_percent
	state.rng_state = _rng.state
	_after_theft(tier, seen, district)
	return ""


## A theft the stealing player's townspeople saw or didn't (`seen`): no dice.
func steal_car_witnessed(tier: HustlerConfig.CarTier, seen: bool, district := "old_town") -> String:
	var err := _cant_steal(tier)
	if err != "":
		return err
	_take_car(tier)
	_after_theft(tier, seen, district)
	return ""


## A stolen car sold whole at the docks' chop shop, old VIN and all: less than the dealer pays for a
## re-VINned one, but no garage work.
func chop_car(id: int) -> String:
	var car := stolen_car(id)
	if car.is_empty():
		return "No stolen car to chop."
	_earn("cars", car.value * config.chop_percent / 100)
	state.stolen_cars.erase(car)
	_add_heat(config.heat_chop)
	return ""


## The kinds Dorn's buyer asks for: anything on four wheels worth shipping (not the bus or a bike).
const EXPORT_KINDS: Array[StringName] = [&"sedan", &"van", &"suv", &"coupe", &"pickup", &"exec", &"sports",
	&"muscle", &"roadster", &"box_truck", &"estate", &"minivan"]


## Today's export order: the kind wanted, or "" once filled. The same for everyone on the same day.
func export_kind() -> StringName:
	if state.export_done_day == state.day():
		return &""
	return EXPORT_KINDS[posmod(hash([state.day(), "export"]), EXPORT_KINDS.size())]


## Stolen car `id`, of kind `kind`, left whole at the export quay (Main checks it's there).
func export_car(id: int, kind: StringName) -> String:
	if not story_met("dorn"):
		return "Nobody at the quay knows you yet."
	var car := stolen_car(id)
	if car.is_empty():
		return "No stolen car to export."
	if export_kind() == &"":
		return "The buyer's had his car today. Come back tomorrow."
	if kind != export_kind():
		return "The buyer wants a %s today, not that." % export_kind()
	_earn("cars", car.value * config.export_percent / 100)
	state.stolen_cars.erase(car)
	state.export_done_day = state.day()
	_add_heat(config.export_heat)
	return ""


## Pulling a driver out of a running car: the door is open and the engine on, so no lock to beat,
## but the driver saw it all.
func carjack_car(tier: HustlerConfig.CarTier, district := "old_town") -> String:
	_take_car(tier)
	_after_theft(tier, true, district)
	return ""


func _cant_steal(tier: HustlerConfig.CarTier) -> String:
	var car: Dictionary = config.car_tiers[tier]
	if state.lockpick_level < car.lockpick_level:
		return "Needs lockpick level %d." % car.lockpick_level
	if car.needs_hacking_tool and not state.has_hacking_tool:
		return "Needs a hacking tool."
	return ""


## The player's own theft: it counts toward their lockpick practice.
func _take_car(tier: HustlerConfig.CarTier) -> void:
	_add_stolen_car(tier)
	state.thefts += 1


func _add_stolen_car(tier: HustlerConfig.CarTier) -> int:
	var car: Dictionary = config.car_tiers[tier]
	var id := state.next_car_id
	state.stolen_cars.append({id = id, tier = tier, value = _roll(car.min_part_value, car.max_part_value),
		parts_off = 0, working_until = -1, place = Place.ALLEY, work = "strip", revinned = false, kind = "", seed = 0, at = []})
	state.next_car_id += 1
	return id


## `district` (a Districts.LIST id) scales the heat: downtown is watched, the docks look away.
## `by_crew`: a worker's theft, so no player's outfit is seen (Wardrobe).
func _after_theft(tier: HustlerConfig.CarTier, seen: bool, district: String, by_crew := false) -> void:
	var heat := roundi(config.heat_per_theft[tier] * Districts.LIST[district].heat)
	if seen:
		heat += heat * config.witness_extra_percent / 100
		if not by_crew:
			heat = roundi(heat * Wardrobe.witnessed(self, district))
		events.append({ev = "seen", heat = DistrictHeat.scaled(heat, district)})
	var hot := DistrictHeat.of(state, district) + DistrictHeat.scaled(heat, district) >= config.chase_heat
	_add_heat(heat, district)
	if seen and hot:
		events.append({ev = "chase"})
	while config.thefts_for_lockpick.has(state.lockpick_level + 1) \
			and state.thefts >= config.thefts_for_lockpick[state.lockpick_level + 1]:
		state.lockpick_level += 1


func stolen_car(id: int) -> Dictionary:
	for car in state.stolen_cars:
		if car.id == id:
			return car
	return {}


## Starts taking the next part off stolen car `id`; it comes off when advance() reaches
## working_until. Stripping in the garage needs it rented.
func strip_part(id: int, place: Place) -> String:
	var car := stolen_car(id)
	if car.is_empty():
		return "No stolen car to strip."
	if car.working_until >= 0:
		return "Someone is already taking the %s off." % config.strip_parts[car.parts_off].name
	if place == Place.GARAGE and not state.has_garage:
		return "The garage isn't rented."
	if place == Place.GARAGE and garage_sealed():
		return _sealed_reason()
	car.working_until = state.minute + _part_minutes(place)
	car.place = place
	car.work = "strip"
	return ""


## Starts giving stolen car `id` a new VIN, so a dealer will buy it whole. Only in the garage, and
## only on a car with every part still on.
func start_revin(id: int, place: Place) -> String:
	var car := stolen_car(id)
	if car.is_empty():
		return "No stolen car to re-VIN."
	if car.working_until >= 0:
		return "Someone is already working on that car."
	if car.revinned:
		return "It has a new VIN already: take it to the dealer."
	if car.parts_off > 0:
		return "Too late: it's half stripped."
	if place != Place.GARAGE or not state.has_garage:
		return "A new VIN needs the garage's tools: park it on the garage floor."
	if garage_sealed():
		return _sealed_reason()
	car.working_until = state.minute + config.revin_minutes
	car.work = "revin"
	return ""


## Sells re-VINned car `id` whole to the dealer.
func sell_car(id: int) -> String:
	var car := stolen_car(id)
	if car.is_empty():
		return "No stolen car to sell."
	if not car.revinned:
		return "The dealer won't touch it with its old VIN."
	_earn("cars", car.value * config.dealer_percent / 100)
	state.stolen_cars.erase(car)
	_add_heat(config.heat_whole_car_sale)
	return ""


## Stops work on car `id`: the part half off stays on, a half-done VIN has to start over.
func stop_work(id: int) -> String:
	var car := stolen_car(id)
	if car.is_empty() or car.working_until < 0:
		return "Nobody is working on that car."
	car.working_until = -1
	return ""


## A whole car, part after part.
func strip_minutes(place: Place) -> int:
	return _part_minutes(place) * config.strip_parts.size()


func _part_minutes(place: Place) -> int:
	if place == Place.ALLEY:
		return config.strip_part_minutes * config.alley_strip_time_percent / 100
	return config.strip_part_minutes


func _part_off(car: Dictionary) -> void:
	var part: Dictionary = config.strip_parts[car.parts_off]
	var value: int = car.value * part.share / 100
	if car.place == Place.ALLEY:
		value = value * config.alley_strip_yield_percent / 100
		_add_heat(config.heat_alley_part)
	state.parts_value += value
	car.parts_off += 1
	car.working_until = -1
	events.append({ev = "part_off", id = car.id, part = part.name, value = value, parts_off = car.parts_off})
	if car.parts_off == config.strip_parts.size():
		state.stolen_cars.erase(car)
		events.append({ev = "stripped", id = car.id})
		job_event("stripped")


## The fences that buy parts and fake cash, by id: the part of town each stands in (its Districts.LIST
## parts price applies), whether he haggles (an offer to ask for and push, at the risk of him walking
## off) or pays a flat price on the spot, and the share of the usual heat selling fake cash to him brings.
## Old Town's is the first fence; the docks' one pays less, never walks off and draws less notice.
const FENCES := {
	"old_town": {district = "old_town", haggles = true, heat = 1.0},
	"docks": {district = "docks", haggles = false, heat = 0.5},
}


## Share of the parts' value fence `fence` pays at `haggle` (-1..1; a fence who doesn't haggle pays 0).
static func fence_rate(cfg: HustlerConfig, fence: String, haggle: float) -> float:
	var where: String = FENCES[fence].district
	return cfg.fence_payout_percent / 100.0 * (1.0 + haggle * cfg.haggle_range_percent / 100.0) * float(Districts.LIST[where].parts)


## In-game minute fence `fence` deals again after walking off (Old Town's is fence_closed_until).
func fence_closed_until_of(fence: String) -> int:
	return state.fence_closed_until if fence == "old_town" else int(state.fences.get(fence, 0))


## The fence names a low price for the parts in hand; push_fence() haggles it up, sell_to_fence()
## takes it.
func fence_offer() -> String:
	if state.minute < state.fence_closed_until:
		return "The fence won't talk to you yet."
	if state.parts_value == 0:
		return "No parts to sell."
	if state.haggle_pushes >= 0:
		return "He's already made you an offer."
	state.haggle_pushes = 0
	return ""


## Asks for more: the offer goes up a step, or the fence walks off and the offer is gone.
func push_fence() -> String:
	if state.haggle_pushes < 0:
		return "No offer to push."
	if state.haggle_pushes == config.haggle_walk_percent.size():
		return "He won't go any higher."
	_rng.state = state.rng_state
	var walks := _rng.randi_range(1, 100) <= config.haggle_walk_percent[state.haggle_pushes] * Skills.walk_mult(self)
	state.rng_state = _rng.state
	if walks:
		state.haggle_pushes = -1
		state.fence_closed_until = state.minute + config.fence_sulk_minutes
		events.append({ev = "fence_walked", until = state.fence_closed_until})
	else:
		state.haggle_pushes += 1
	return ""


## -1 (his opening price) .. 1 (pushed all the way) for the open offer.
func haggle() -> float:
	return -1.0 + 2.0 * state.haggle_pushes / config.haggle_walk_percent.size()


## What the open offer pays for the parts in hand.
func offer() -> int:
	return roundi(state.parts_value * fence_rate(config, "old_town", haggle()) * Skills.offer_mult(self))


## Takes the open offer for the parts, and sells any fake cash with them. `fence` is a FENCES id: one
## who doesn't haggle takes every part at his flat price, no offer needed, and closes any open one.
func sell_to_fence(fence := "old_town") -> String:
	if not FENCES.has(fence):
		push_error("HustlerSim.sell_to_fence: no fence %s" % fence)
		return "No fence by that name."
	if state.minute < fence_closed_until_of(fence):
		return "The fence won't talk to you yet."
	var terms: Dictionary = FENCES[fence]
	if not terms.haggles:
		if state.parts_value == 0 and state.fake_cash.is_empty():
			return "Nothing to sell."
		if state.parts_value > 0:
			_earn("cars", roundi(state.parts_value * fence_rate(config, fence, 0.0)))
			state.parts_value = 0
			state.haggle_pushes = -1
		if not state.fake_cash.is_empty():
			sell_fake_cash(float(terms.heat))
		return ""
	if state.haggle_pushes < 0 and state.fake_cash.is_empty():
		return "Ask the fence for an offer first." if state.parts_value > 0 else "Nothing to sell."
	if state.haggle_pushes >= 0:
		sell_parts(haggle())
		state.haggle_pushes = -1
	if not state.fake_cash.is_empty():
		sell_fake_cash(float(terms.heat))
	return ""


## `haggle`: -1 (lost the haggle) .. 1 (won it).
func sell_parts(haggle: float) -> String:
	if haggle < -1.0 or haggle > 1.0:
		push_error("HustlerSim.sell_parts: haggle %s is outside -1..1." % haggle)
		return "Invalid haggle."
	if state.parts_value == 0:
		return "No parts to sell."
	_earn("cars", roundi(state.parts_value * fence_rate(config, "old_town", haggle) * Skills.offer_mult(self)))
	state.parts_value = 0
	return ""


## The first day is paid up front so renting just before midnight isn't a free day.
func rent_garage() -> String:
	if state.has_garage:
		return "Garage already rented."
	if not _try_pay(config.garage_rent_per_day):
		return "Garage rent is $%d." % config.garage_rent_per_day
	state.has_garage = true
	_check_won()
	return ""


func rent_motel() -> String:
	if state.has_motel_room:
		return "You have a room already."
	if not _try_pay(config.motel_rent_per_day):
		return "A room is $%d a night." % config.motel_rent_per_day
	state.has_motel_room = true
	return ""


## Sleeps through to the morning: time runs on (rent, the shark, the printer) while you sleep.
## `place` is "motel" (the rented room) or an owned safehouse's Properties id.
func sleep(place := "motel") -> String:
	if place == "motel" and not state.has_motel_room:
		return "No room: rent one first."
	if place != "motel" and not Properties.owns(self, place):
		return "That's no bed of yours."
	var hour := state.minute / 60 % 24
	if hour < config.sleep_from_hour and hour >= config.sleep_until_hour:
		return "Too early to sleep: come back after %02d:00." % config.sleep_from_hour
	var of_day := state.minute % HustlerConfig.MINUTES_PER_DAY
	advance(posmod(config.wake_hour * 60 - of_day, HustlerConfig.MINUTES_PER_DAY))
	return ""


func hacking_tool_for_sale() -> bool:
	return not state.has_hacking_tool and state.jobs_done >= config.hacking_tool_after_jobs


func buy_hacking_tool() -> String:
	if state.has_hacking_tool:
		return "You have a hacking tool."
	if state.jobs_done < config.hacking_tool_after_jobs:
		return "The fixer doesn't trust you with that yet."
	if not _try_pay(config.hacking_tool_price):
		return "The hacking tool is $%d." % config.hacking_tool_price
	state.has_hacking_tool = true
	return ""


func buy_printer() -> String:
	if state.has_printer:
		return "Printer already owned."
	if not _try_pay(config.printer_price):
		return "Printer costs $%d." % config.printer_price
	state.has_printer = true
	_check_won()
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
	if garage_sealed():
		return _sealed_reason()
	if not _try_pay(config.print_batch_supplies_cost):
		return "Paper and ink cost $%d." % config.print_batch_supplies_cost
	state.batch = {ready_at_minute = state.minute + config.print_batch_minutes, quality = quality}
	return ""


## `heat_mult`: share of the usual heat the sale brings (a quiet fence's is less).
func sell_fake_cash(heat_mult := 1.0) -> String:
	if state.fake_cash.is_empty():
		return "No fake cash to sell."
	for lot in state.fake_cash:
		var percent := lerpf(config.fake_cash_min_price_percent, config.fake_cash_max_price_percent, lot.quality)
		_earn("fake_cash", roundi(lot.face_value * percent / 100.0))
		_add_heat(roundi(config.heat_fake_batch * (1.0 - lot.quality) * heat_mult))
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


## --- Smuggling (milestone 16.5): Dorn's crates from the docks to a drop against the clock ---

## `truck`: a van's load (Main checks a stolen van stands in the yard) rather than a crate on foot.
func contraband_pickup(truck := false) -> String:
	if not story_met("dorn"):
		return "Nobody at the docks knows you yet."
	if not state.contraband.is_empty():
		return "You've a crate already: drop %d by %02d:%02d." % [state.contraband.to + 1,
			state.contraband.due / 60 % 24, state.contraband.due % 60]
	if truck:
		state.contraband = {to = _roll(0, config.contraband_drops - 1), due = state.minute + config.truck_minutes,
			value = _roll(config.truck_min, config.truck_max), truck = true}
	else:
		state.contraband = {to = _roll(0, config.contraband_drops - 1), due = state.minute + config.contraband_minutes,
			value = _roll(config.contraband_min, config.contraband_max)}
	# In a world with streets the police follow a crate out of a hot yard (TailJob) instead of a hidden
	# roll at the drop.
	if config.tail_in_world and maxi(DistrictHeat.of(state, "docks"), state.heat) >= config.contraband_stop_heat:
		state.contraband.tailed = true
		events.append({ev = "crate_tailed"})
	return ""


## The tail on the crate is lost (the world saw it left behind or wrecked).
func contraband_shaken() -> String:
	if not state.contraband.get("tailed", false):
		return "Nobody's on your tail."
	state.contraband.erase("tailed")
	events.append({ev = "tail_shaken"})
	return ""


## The crate handed over at its drop (Main checks the player is at it).
func contraband_drop() -> String:
	if state.contraband.is_empty():
		return "No crate to drop."
	var crate: Dictionary = state.contraband
	state.contraband = {}
	if crate.get("tailed", false):
		# Still followed: plain clothes take the crate at the drop.
		_add_heat(config.heat_busted)
		events.append({ev = "crate_seized", to = crate.to})
		return ""
	if not config.tail_in_world and DistrictHeat.of(state, DistrictHeat.where(self)) >= config.contraband_stop_heat \
			and _roll(1, 100) <= config.contraband_stop_percent:
		_add_heat(config.heat_busted)
		events.append({ev = "contraband_seized"})
		return ""
	_earn("smuggling", crate.value)
	_add_heat(config.truck_heat if crate.get("truck", false) else config.contraband_heat)
	events.append({ev = "contraband_paid", value = crate.value})
	return ""


## --- Contracts: a hit taken at the payphone, the target somewhere in a part of town ---

func contract_take() -> String:
	if not state.layer_won:
		return "The line clicks dead. Nobody hires a man who owes the shark."
	if not state.weapons.any(func(w: String) -> bool: return WeaponSpecs.get_spec(StringName(w)).kind == &"hitscan"):
		return "\"Call back when you've got a gun.\""
	if not state.contract.is_empty():
		return "You've a job already: in %s, by %02d:%02d." % [Districts.LIST[state.contract.district].name,
			state.contract.due / 60 % 24, state.contract.due % 60]
	var districts := Districts.LIST.keys()
	state.contract = {district = districts[_roll(0, districts.size() - 1)], due = state.minute + config.contract_minutes,
		pay = _roll(config.contract_min, config.contract_max), seed = _roll(0, 1 << 20)}
	return ""


## The target's down (the world saw it).
func contract_done() -> String:
	if state.contract.is_empty():
		return "No job on."
	var pay: int = state.contract.pay
	var district: String = state.contract.district
	state.contract = {}
	_earn("contracts", pay)
	_add_heat(config.contract_heat, district)
	events.append({ev = "contract_paid", pay = pay})
	return ""


func _contract_clock() -> void:
	if not state.contract.is_empty() and state.minute > state.contract.due:
		state.contract = {}
		events.append({ev = "contract_late"})


func _contraband_clock() -> void:
	if not state.contraband.is_empty() and state.minute > state.contraband.due:
		state.contraband = {}
		events.append({ev = "contraband_late"})


## --- Story (milestone 16) ---------------------------------------------------------------

## Whether contact `id` has met the crew: what they call about is in reach. Once they've counted
## anything, they stay met (selling the last gun doesn't lose Kovac's number).
func story_met(id: String) -> bool:
	if state.story.has(id):
		return true
	if Story.CONTACTS[id].met.begins_with("rank:"):
		return Rep.rank(self) >= Story.CONTACTS[id].met.get_slice(":", 1).to_int()
	match Story.CONTACTS[id].met:
		"has_flat":
			return state.has_flat
		"docks":
			return state.story.get("kovac", {index = 0}).index > Story.KOVAC_SHIPMENT
		"armed":
			return state.weapons.any(func(w: String) -> bool: return WeaponSpecs.get_spec(StringName(w)).kind == &"hitscan")
	push_error("HustlerSim.story_met: contact %s has an unknown condition %s" % [id, Story.CONTACTS[id].met])
	return false


## Contact `id`'s current mission, or {} before meeting them or after their last.
func story_mission(id: String) -> Dictionary:
	if not story_met(id):
		return {}
	return Story.mission(id, state.story.get(id, {index = 0}).index)


## An applied request: counts toward every met contact's current mission; a finished one pays.
func story_event(op: Dictionary) -> void:
	for id: String in Story.CONTACTS:
		var m := story_mission(id)
		var amount := Story.counts(m, op)
		if amount == 0:
			continue
		var at: Dictionary = state.story.get(id, {index = 0, progress = 0})
		at.progress += amount
		if at.progress >= m.get("count", 1):
			at.index += 1
			at.progress = 0
			_earn("jobs", m.pay)
			var next := Story.mission(id, at.index)
			events.append({ev = "story_done", contact = id, title = m.title, pay = m.pay, next = next.get("title", "")})
			if id == Story.FINALE and next.is_empty():
				events.append({ev = "story_end", day = state.day() + 1, earned = state.earned.duplicate()})
		state.story[id] = at


## Why `heist` isn't open in the story yet, or "".
func _story_blocker(heist: String) -> String:
	var where := Story.heist_mission(heist)
	if where.is_empty():
		return ""
	if not story_met(where.contact):
		return "Nobody's put you onto this one. Get a gun: people start calling."
	if state.story.get(where.contact, {index = 0}).index < where.index:
		return "%s hasn't set this one up yet: finish what he's given you first (Tab)." % Story.name_of(where.contact)
	return ""


## A request named `goal` was applied: if it is what the current job asks for, the fixer pays and
## the next job comes up. Returns what he paid, 0 when the request wasn't the job.
func job_event(goal: String) -> int:
	if not state.job_active or current_job().goal != goal:
		return 0
	var pay: int = current_job().pay
	events.append({ev = "job_paid", title = current_job().title, pay = pay})
	_earn("jobs", pay)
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
	_check_won()
	return ""


func _start_new_day() -> void:
	DistrictHeat.decay(self)
	_ease_investigation()
	state.crime_today = false
	_launder()
	_pay_crew()
	if state.has_motel_room:
		state.has_motel_room = _try_pay(config.motel_rent_per_day)
		if not state.has_motel_room:
			events.append({ev = "rent_unpaid", what = "motel room"})
	if state.has_flat:
		state.has_flat = _try_pay(config.flat_rent_per_day)
		if not state.has_flat:
			state.plants.clear()
			state.cook = {}
			events.append({ev = "rent_unpaid", what = "flat (the plants and the bench are gone)"})
	if state.has_garage:
		state.has_garage = _try_pay(config.garage_rent_per_day)
		if not state.has_garage:
			events.append({ev = "rent_unpaid", what = "garage"})
	Empire.new_day(self)
	SimModules.new_day(self)
	DistrictHeat.sync(state)
	if state.day() % HustlerConfig.DAYS_PER_WEEK == 0:
		_collect_installment()
		if state.layer_won:
			_new_candidates()
	elif (state.day() + 1) % HustlerConfig.DAYS_PER_WEEK == 0 and installment_due() > 0:
		events.append({ev = "installment_soon", due = installment_due(), day = state.day() + 2})


## What the shark will collect at the end of this week, after what was paid already.
func installment_due() -> int:
	return maxi(0, mini(config.weekly_installment, state.debt_balance + state.debt_paid_this_week) - state.debt_paid_this_week)


## Whatever the player paid this week counts; the loan shark takes the rest of the installment
## in one go, or adds the penalty and sends his men (_shark_collects).
func _collect_installment() -> void:
	var due := mini(config.weekly_installment, state.debt_balance + state.debt_paid_this_week) - state.debt_paid_this_week
	state.debt_paid_this_week = 0
	if due <= 0:
		return
	if _try_pay(due):
		state.debt_balance -= due
		_check_won()
		return
	state.debt_balance += state.debt_balance * config.missed_payment_penalty_percent / 100
	state.missed_payments += 1
	_shark_collects()


## The shark's men come for a missed payment, harder each time: the cash in hand (it doesn't
## count against the debt), from the second miss the newest stolen car too, from the third the
## printer. There is no game over: the debt can still be paid.
func _shark_collects() -> void:
	var taken := {ev = "shark_collected", missed = state.missed_payments, cash = state.dirty_cash, car_id = -1, printer = false}
	state.dirty_cash = 0
	if state.missed_payments >= 2 and not state.stolen_cars.is_empty():
		taken.car_id = state.stolen_cars.pop_back().id
	if state.missed_payments >= 3 and state.has_printer:
		state.has_printer = false
		state.batch = {}
		taken.printer = true
	events.append(taken)


func garage_sealed() -> bool:
	return state.minute < state.garage_sealed_until


func _sealed_reason() -> String:
	return "The police sealed the garage until day %d." % (state.garage_sealed_until / HustlerConfig.MINUTES_PER_DAY + 1)


## What a bribe costs now: it rises with the heat.
func bribe_price() -> int:
	return config.bribe_base + config.bribe_per_heat * state.heat


## Through the shark's cop: takes heat off, once a day.
func bribe() -> String:
	if state.heat == 0:
		return "Nobody's looking for you: nothing to pay for."
	if state.bribed_day == state.day():
		return "His cop has done enough for you today."
	if not _try_pay(bribe_price()):
		return "His cop wants $%d." % bribe_price()
	DistrictHeat.lower_all(state, config.bribe_heat)
	state.bribed_day = state.day()
	_ease_investigation()
	return ""


## A crime: heat goes up in `district` (DistrictHeat.where: "" is where the request was made), and
## the investigation with it, on the hottest district, as far as a raid.
func _add_heat(amount: int, district := "") -> void:
	state.crime_today = true
	DistrictHeat.add(self, amount, district)
	var steps := config.investigation_at
	while state.investigation < steps.size() and state.heat >= steps[state.investigation]:
		state.investigation += 1
		if state.investigation == steps.size():
			_raid()
			return
		events.append({ev = "investigation", step = state.investigation})


## The police come: every stolen car and the parts in hand are taken, the garage is sealed, and the
## heat drops back as they've got what they came for.
func _raid() -> void:
	var taken := {ev = "raid", car_ids = state.stolen_cars.map(func(c: Dictionary) -> int: return c.id),
		parts = state.parts_value, until = state.minute + config.raid_garage_days * HustlerConfig.MINUTES_PER_DAY,
		product = state.stock.values().reduce(func(sum: int, lot: Dictionary) -> int: return sum + lot.units, 0)}
	state.stock.clear()
	state.stolen_cars.clear()
	state.parts_value = 0
	state.haggle_pushes = -1
	state.garage_sealed_until = taken.until
	DistrictHeat.set_all(state, config.heat_after_raid)
	state.investigation = 0
	while state.heat >= config.investigation_at[state.investigation]:
		state.investigation += 1
	events.append(taken)


## As heat falls, the investigation steps back once heat is well below a step's threshold.
func _ease_investigation() -> void:
	while state.investigation > 0 and state.heat < config.investigation_at[state.investigation - 1] - config.investigation_ease:
		state.investigation -= 1


## Takes on the fixer's candidate `index` for the signing fee.
func hire(index: int) -> String:
	if not state.layer_won:
		return "The fixer finds crew only for someone who's made it: pay off the shark first."
	if index < 0 or index >= state.candidates.size():
		return "Nobody by that number: the fixer has %d people this week." % state.candidates.size()
	if state.crew.size() >= state.crew_slots:
		return "You can run %d worker(s) for now: more need clean money behind them (G at the fixer)." % state.crew_slots
	if not _try_pay(config.crew_signing_fee):
		return "Signing on costs $%d." % config.crew_signing_fee
	var person: Dictionary = state.candidates.pop_at(index)
	person.id = state.next_crew_id
	state.next_crew_id += 1
	state.crew.append(person)
	return ""


## Sets what crew member `id` does: one of Crew.TASKS.
## Gives crew member `id` work; a dealer works a corner in `district` (a Districts.LIST id).
func assign(id: int, task: String, district := "old_town") -> String:
	if not task in Crew.TASKS:
		push_error("HustlerSim.assign: task %s, expected one of %s" % [task, Crew.TASKS])
		return "No such work: %s." % task
	if not district in Districts.LIST:
		return "No part of town called %s." % district
	var person := crew_member(id)
	if person.is_empty():
		return "Nobody in the crew by id %d." % id
	person.task = task
	if task == "deal":
		person.corner = district
	return ""


func crew_member(id: int) -> Dictionary:
	for person in state.crew:
		if person.id == id:
			return person
	return {}


## One in-game minute of `person`'s task. Work moves at worker_pace × their skill of the player's
## pace; each finished piece starts the next.
func _work(person: Dictionary) -> void:
	if person.jailed_until >= 0:
		if state.minute >= person.jailed_until:
			_talk(person)
		return
	if RivalMoves.benched(self, person):
		return
	match person.task:
		"steal":
			person.progress += pace(person.steal) / config.player_steal_minutes
			if person.progress >= 1.0:
				person.progress = 0.0
				var seen := _roll(1, 100) <= config.witness_percent
				var caught_chance: float = config.caught_percent * (1.0 - person.nerve / 2.0) + config.caught_per_record * person.record
				if seen and _roll(1, 100) <= caught_chance:
					person.jailed_until = state.minute + config.bail_hours * 60
					person.record += 1
					_add_heat(config.heat_per_theft[HustlerConfig.CarTier.JUNKER], "old_town")
					events.append({ev = "crew_arrested", crew = person.id, bail = config.bail_price})
					return
				var id := _add_stolen_car(HustlerConfig.CarTier.JUNKER)
				_after_theft(HustlerConfig.CarTier.JUNKER, seen, "old_town", true)
				events.append({ev = "crew_stole", id = id, crew = person.id})
		"strip":
			var car := _car_for_worker()
			if car.is_empty():
				return
			person.progress += pace(person.strip) / _part_minutes(Place.GARAGE)
			if person.progress >= 1.0:
				person.progress = 0.0
				car.place = Place.GARAGE
				_part_off(car)
		"deal":
			var product := _best_stock()
			if product == "":
				return
			person.progress += pace(person.deal) / config.deal_minutes
			if person.progress >= 1.0:
				person.progress = 0.0
				_corner_sale(person, product)
		"print":
			if state.has_printer and state.batch.is_empty() and not garage_sealed():
				start_print_batch(config.worker_print_quality + config.worker_print_quality_span * person.print)


## A worker's share of the player's pace at a task they have `skill` in.
func pace(skill: float) -> float:
	return config.worker_pace * (0.5 + skill / 2.0)


## The oldest stolen car nobody is working on, unless it has a new VIN for the dealer; {} when there is
## none or the garage can't be used.
func _car_for_worker() -> Dictionary:
	if not state.has_garage or garage_sealed():
		return {}
	for car in state.stolen_cars:
		if car.working_until < 0 and not car.revinned:
			return car
	return {}


## Pays crew member `id`'s bail before they talk.
func bail(id: int) -> String:
	var person := crew_member(id)
	if person.is_empty() or person.jailed_until < 0:
		return "Nobody of yours is inside."
	if not Empire.bought(self, "judge") and not _try_pay(config.bail_price):
		return "Bail is $%d." % config.bail_price
	person.jailed_until = -1
	person.loyalty = minf(1.0, person.loyalty + config.unpaid_loyalty)
	return ""


## Gives crew member `id` the raise they asked for.
func give_raise(id: int) -> String:
	var person := crew_member(id)
	if person.is_empty() or not person.raise_asked:
		return "Nobody asked for a raise."
	person.wage += config.raise_amount
	person.raise_asked = false
	person.loyalty = minf(1.0, person.loyalty + config.unpaid_loyalty)
	return ""


## Not bailed in time: they give the police what they know, and they're gone.
func _talk(person: Dictionary) -> void:
	state.crew.erase(person)
	events.append({ev = "crew_talked", crew = person.id, name = person.name})
	_add_heat(config.talk_heat, person.get("corner", "old_town"))


## The crew's night: wages (oldest hire first; whoever isn't paid trusts you less), a raise asked
## or refused, skimming by the greedy, and the disloyal walking out.
func _pay_crew() -> void:
	for person in state.crew.duplicate():
		if person.jailed_until >= 0:
			continue
		person.days += 1
		CrewRoles.day_worked(self, person)
		if not _try_pay(person.wage):
			person.loyalty = maxf(0.0, person.loyalty - config.unpaid_loyalty)
			events.append({ev = "wage_unpaid", crew = person.id})
		if person.raise_asked:
			person.raise_asked = false
			person.loyalty = maxf(0.0, person.loyalty - config.refused_loyalty)
		elif person.days % config.raise_after_days == 0:
			person.raise_asked = true
			events.append({ev = "crew_raise", crew = person.id, amount = config.raise_amount})
		if _roll(1, 1000) <= roundi(10.0 * config.skim_percent * person.greed * (1.0 - person.loyalty)):
			_skim(person)
		if person.loyalty <= 0.0:
			state.crew.erase(person)
			events.append({ev = "crew_quit", crew = person.id, name = person.name})


func _skim(person: Dictionary) -> void:
	if state.parts_value > 0:
		var parts := clampi(state.parts_value * config.skim_share / 100, 1, config.skim_max)
		state.parts_value -= parts
		events.append({ev = "crew_skimmed", crew = person.id, what = "parts", amount = parts})
	elif state.dirty_cash > 0:
		var cash := clampi(state.dirty_cash * config.skim_share / 100, 1, config.skim_max)
		state.dirty_cash -= cash
		events.append({ev = "crew_skimmed", crew = person.id, what = "cash", amount = cash})


## --- Heists (milestone 11) ------------------------------------------------------------

## What stands between the crew and heist `id`'s finale now, or "" when it can go.
func heist_blocker(id: String) -> String:
	if not id in Heists.LIST:
		return "No such job."
	var h: Dictionary = Heists.LIST[id]
	var plan: Dictionary = state.heists.get(id, {preps = [], ready_day = 0})
	if state.day() < plan.ready_day:
		return "Too soon: they're still jumpy after the last time. Wait till day %d." % (plan.ready_day + 1)
	var story := _story_blocker(id)
	if story != "":
		return story
	if h.get("tier", 1) >= 2 and not Rep.allows(self, "tier2_heists"):
		return Rep.needs_key(self, "tier2_heists")
	if state.heat > HeistPlans.min_heat_free(self, id):
		return "Too much heat on you for this one (%d, needs %d or less)." % [state.heat, HeistPlans.min_heat_free(self, id)]
	if h.needs_gun and not state.weapons.any(func(w: String) -> bool: return WeaponSpecs.get_spec(StringName(w)).kind == &"hitscan"):
		return "You need a gun for this. The dealer has them."
	for prep: String in h.preps:
		if not prep in plan.preps and not CrewRoles.covers(self, prep) and not Garage.covers(self, prep):
			return "Prep first: %s." % Heists.PREPS[prep].name
	return HeistPlans.blocker(self, id)


## Free workers told to come on the next heist: role ("driver", "hacker", "gunman") -> worker.
func heist_crew() -> Dictionary:
	return CrewRoles.crew(self)


## The next prep heist `id` needs, or "" when it's ready.
func next_prep(id: String) -> String:
	var done: Array = state.heists.get(id, {preps = []}).preps
	for prep: String in Heists.LIST[id].preps:
		if not prep in done and not CrewRoles.covers(self, prep) and not Garage.covers(self, prep):
			return prep
	return HeistPlans.next_extra(self, id)


## A prep done in the world.
func prep_done(id: String, prep: String) -> String:
	if id in Heists.LIST and HeistPlans.is_plan_prep(id, prep):
		return HeistPlans.prep_done(self, id, prep)
	if not id in Heists.LIST or not prep in Heists.LIST[id].preps:
		return "No such prep."
	if prep != next_prep(id):
		return "Not that one yet: %s first." % Heists.PREPS[next_prep(id)].name if next_prep(id) != "" else "Every prep is done."
	var price := Wardrobe.prep_price(self, prep, Heists.PREPS[prep].get("price", 0))
	if not _try_pay(price):
		return "That's $%d." % price
	var plan: Dictionary = state.heists.get(id, {preps = [], ready_day = 0})
	plan.preps.append(prep)
	state.heists[id] = plan
	HeistPlans.lock(self, id)
	return ""


## The finale went down: `clean` (0..1) is how much of the take got away; `seen` adds witness heat.
## The preps are spent and the target is shut for its cooldown.
func finish_heist(id: String, clean: float) -> String:
	var blocker := heist_blocker(id)
	if blocker != "":
		return blocker
	if clean < 0.0 or clean > 1.0:
		push_error("HustlerSim.finish_heist: clean %s is outside 0..1." % clean)
		return "Invalid outcome."
	var h: Dictionary = Heists.LIST[id]
	var gross := _roll(h.take_min, HeistPlans.take_max(self, id)) * clean * HeistPlans.take_mult(self, id)
	var roles := CrewRoles.turn_up(self, id, heist_crew())
	var paid := CrewRoles.settle(self, id, roles, gross)
	var take: int = roundi(paid.gross) - paid.cut
	_earn("heists", take)
	state.heists[id] = {preps = [], ready_day = state.day() + h.cooldown_days}
	events.append({ev = "heist_done", heist = id, take = take, crew = roles.size(), cut = paid.cut, roles = paid.names, approach = HeistPlans.approach_of(self, id)})
	_add_heat(roundi(h.heat * HeistPlans.heat_mult(self, id) * paid.heat_mult))
	HeistPlans.finished(self, id)
	return ""


## --- Drugs (milestone 10) -------------------------------------------------------------

func rent_flat() -> String:
	if state.has_flat:
		return "The flat is already yours."
	if not _try_pay(config.flat_rent_per_day):
		return "The flat is $%d a day, the first up front." % config.flat_rent_per_day
	state.has_flat = true
	return ""


func plant() -> String:
	if not state.has_flat:
		return "Rent the flat first."
	if state.plants.size() >= Lab.slots(self):
		return "The flat holds %d plants." % Lab.slots(self)
	if not _try_pay(config.seed_price):
		return "Seeds are $%d." % config.seed_price
	state.plants.append({planted = state.minute, dry_at = state.minute + config.water_minutes, quality = 1.0})
	return ""


## Waters every plant: they stay healthy for water_minutes more.
func water() -> String:
	if state.plants.is_empty():
		return "Nothing planted."
	for p in state.plants:
		p.dry_at = state.minute + config.water_minutes
	return ""


## Cuts every grown plant: Moss in hand, as many units as the plant's health allows.
func harvest() -> String:
	var ripe := state.plants.filter(func(p: Dictionary) -> bool: return state.minute - p.planted >= Lab.grow_minutes(self))
	if ripe.is_empty():
		return "Nothing's ready to cut."
	for p in ripe:
		state.plants.erase(p)
		var quality := Lab.plant_quality(self, p.quality)
		_add_stock("moss", maxi(1, roundi(Drugs.PRODUCTS.moss.units * quality)), quality)
	return ""


## Starts cooking `product` at `quality` (0..1, from the bench's minigame).
func start_cook(product: String, quality: float) -> String:
	if not product in Drugs.PRODUCTS or Drugs.PRODUCTS[product].grown:
		return "Nothing to cook by that name."
	if quality < 0.0 or quality > 1.0:
		push_error("HustlerSim.start_cook: quality %s is outside 0..1." % quality)
		return "Invalid quality."
	var spec: Dictionary = Drugs.PRODUCTS[product]
	if state.cooks_done < spec.unlock_cooks:
		return "%s takes practice: %d more cooks first." % [spec.name, spec.unlock_cooks - state.cooks_done]
	if Lab.kit_blocker(self, product) != "":
		return Lab.kit_blocker(self, product)
	if product == "halo" and not Rep.allows(self, "halo"):
		return Rep.needs_key(self, "halo")
	if not state.has_flat:
		return "Rent the flat first."
	if not state.cook.is_empty() and not Lab.bench_free(self):
		return "The bench is busy."
	var bonus := Precursors.cook_bonus(self)
	var ingredients := roundi(spec.ingredients * Director.cost_mult(self, "ingredients") * float(bonus.cost_mult))
	if not _try_pay(ingredients):
		return "The ingredients cost $%d." % ingredients
	Precursors.spend(self)
	Lab.place_batch(self, {product = product, ready_at = state.minute + spec.cook_minutes, quality = minf(1.0, quality + float(bonus.quality_add))})
	return ""


func _finish_cook() -> void:
	var c := state.cook
	state.cook = {}
	var units := maxi(1, roundi(Drugs.PRODUCTS[c.product].units * (0.5 + c.quality / 2.0)))
	_add_stock(c.product, units, c.quality)
	state.cooks_done += 1
	events.append({ev = "cooked", product = c.product, units = units, quality = c.quality})


## Adds to what's in hand, the quality averaged by units.
## A fresh batch dilutes a mixed lot back to plain product.
func _add_stock(product: String, units: int, quality: float) -> void:
	var lot: Dictionary = state.stock.get(product, {units = 0, quality = 0.0})
	Drugs.clear_mix(lot)
	lot.quality = (lot.quality * lot.units + quality * units) / (lot.units + units)
	lot.units += units
	state.stock[product] = lot


## Stacks `mix` (a Drugs.MIXES id) into the whole lot of `product`, bought at the corner shop: up to
## Drugs.MAX_MIXES different ones a lot, each turning and adding traits (Drugs.add_mix).
func mix_drug(product: String, mix: String) -> String:
	if not mix in Drugs.MIXES:
		return "The shop has no %s." % mix
	var lot: Dictionary = state.stock.get(product, {})
	if lot.is_empty():
		return "You've no %s on you to mix." % Drugs.name_of(product) if product in Drugs.PRODUCTS else "Nothing by that name."
	if Drugs.mix_refusal(lot, mix) != "":
		return Drugs.mix_refusal(lot, mix)
	var spec: Dictionary = Drugs.MIXES[mix]
	var cost := Drugs.mix_cost(product, mix, lot.units)
	if not _try_pay(cost):
		return "%s for %d units is $%d." % [spec.name, lot.units, cost]
	Drugs.add_mix(product, lot, mix)
	return ""


## The product in hand that fetches the most a unit, or "".
func _best_stock() -> String:
	var best := ""
	for product: String in state.stock:
		if best == "" or Drugs.unit_price(product, state.stock[product].quality) * Drugs.mix_price(state.stock[product], product) \
				> Drugs.unit_price(best, state.stock[best].quality) * Drugs.mix_price(state.stock[best], best):
			best = product
	return best


## A corner dealer's sale: their cut kept, or robbed, or an undercover buyer and a cell.
func _corner_sale(person: Dictionary, product: String) -> void:
	var lot: Dictionary = state.stock[product]
	var where: Dictionary = Districts.LIST[person.corner]
	# On a rival's held ground their boys rob a corner twice as often.
	var robbed := config.robbed_percent * (2 if Empire.rival_holds(self, person.corner) else 1)
	if _roll(1, 100) <= robbed:
		RivalMoves.rob(self, person, product)
		return
	if DistrictHeat.of(state, person.corner) >= config.undercover_heat and _roll(1, 100) <= config.undercover_percent * where.undercover:
		person.jailed_until = state.minute + config.bail_hours * 60
		person.record += 1
		lot.units -= 1
		if lot.units == 0:
			state.stock.erase(product)
		_add_heat(Drugs.PRODUCTS[product].heat, person.corner)
		events.append({ev = "crew_arrested", crew = person.id, bail = config.bail_price})
		return
	lot.units -= 1
	var price := roundi(Drugs.unit_price(product, lot.quality) * Drugs.mix_price(lot, product) * Recipes.sale_mult(self, person.corner, product, 1) * Districts.price_mult(person.corner, product) * Empire.market_mult(self, product) * Empire.street_mult(self, person.corner) * Director.price_mult(self, product, person.corner))
	if lot.units == 0:
		state.stock.erase(product)
	if CaseFile.seize(self, product, price):
		return
	_earn("drugs", price - price * config.dealer_cut_percent / 100)
	var held := 0.7 if Empire.holds(self, person.corner) else 1.0
	_add_heat(roundi(Drugs.PRODUCTS[product].heat * where.heat * held * Drugs.mix_heat(lot) * Biz.dealer_heat(self)), person.corner)
	Empire.gain(self, person.corner, Empire.PER_UNIT)
	person.progress += Customers.dealer_bonus(self, person)


## Sells `units` of `product` to a townsperson. Past undercover_heat a buyer may be a cop: then the
## units are taken and it ends as a bust.
## Sells `units` of `product` hand to hand in `district` (a Districts.LIST id).
func sell_drug(product: String, units: int, district := "old_town") -> String:
	if not district in Districts.LIST:
		return "No part of town called %s." % district
	var where: Dictionary = Districts.LIST[district]
	var lot: Dictionary = state.stock.get(product, {})
	if lot.is_empty() or lot.units < units or units <= 0:
		return "You have no %s to sell." % Drugs.name_of(product) if product in Drugs.PRODUCTS else "Nothing by that name."
	lot.units -= units
	var value := roundi(Drugs.unit_price(product, lot.quality) * Drugs.mix_price(lot, product) * Recipes.sale_mult(self, district, product, units) * units * Districts.price_mult(district, product) * Empire.market_mult(self, product) * Empire.street_mult(self, district) * Director.price_mult(self, product, district))
	if DistrictHeat.of(state, district) >= config.undercover_heat and _roll(1, 100) <= config.undercover_percent * where.undercover * Skills.undercover_mult(self) * Wardrobe.undercover_mult(self):
		var fine := mini(_bust_fine(), value * config.undercover_fine_deals)
		state.dirty_cash -= fine
		_add_heat(config.heat_busted, district)
		if lot.units == 0:
			state.stock.erase(product)
		events.append({ev = "undercover", product = product, units = units, fine = fine})
		return ""
	if CaseFile.seize(self, product, value):
		return ""
	_earn("drugs", value)
	# Held ground looks after its own: deals there bring less heat.
	var held := 0.7 if Empire.holds(self, district) else 1.0
	if _roll(1, 100) <= config.drug_heat_percent:
		_add_heat(roundi(Drugs.PRODUCTS[product].heat * units * where.heat * held * Drugs.mix_heat(lot)), district)
	if lot.units == 0:
		state.stock.erase(product)
	return ""


## Buys weapon `id` from the gun dealer; every player carries what the crew owns.
func buy_weapon(id: String) -> String:
	if not config.weapon_prices.has(id):
		return "The dealer has no %s." % id
	if id in state.weapons:
		return "You have one already: buy rounds for it."
	if Rep.needs(self, Rep.weapon_rank(id)) != "":
		return Rep.needs(self, Rep.weapon_rank(id))
	if not _try_pay(config.weapon_prices[id]):
		return "That's $%d." % config.weapon_prices[id]
	state.weapons.append(id)
	return ""


## A box of rounds for an owned weapon.
## Stakes staked and not yet raced: a race_won must follow a race_bet. Not saved: a race doesn't
## outlive the session.
var _races_staked := 0


func race_bet() -> String:
	if not _try_pay(config.race_stake):
		return "The stake is $%d." % config.race_stake
	_races_staked += 1
	return ""


## The race won under the organiser's time: the stake back twice over.
func race_won() -> String:
	if _races_staked <= 0:
		return "No stake on a race."
	_races_staked -= 1
	_earn("racing", config.race_stake * 2)
	return ""


## Houses burgled tonight (door index -> the night's day), so each is done once a night. Not saved.
var _burgled := {}


## Door `house` burgled by night: its goods, sold on at once; maybe a neighbour wakes.
func burgle(house: int) -> String:
	var m := state.minute % HustlerConfig.MINUTES_PER_DAY
	if m >= config.burglary_until and m < config.burglary_from:
		return "Too many eyes by day. Come back after %02d:00." % (config.burglary_from / 60)
	# A night runs over midnight: count it from the evening it started.
	var night := floori(float(state.minute - config.burglary_until) / HustlerConfig.MINUTES_PER_DAY)
	if _burgled.get(house, -1) == night:
		return "This one's been done tonight."
	_burgled[house] = night
	_earn("burglary", _roll(config.burglary_min, config.burglary_max))
	if _roll(1, 100) <= config.burglary_wake_percent:
		_add_heat(config.burglary_heat)
		events.append({ev = "burglar_seen"})
	return ""


## A vest for the buyer (the world puts it on them); dirty cash like the rest of the dealer's stock.
func buy_armour() -> String:
	if not _try_pay(config.armour_price):
		return "A vest is $%d." % config.armour_price
	return ""


func buy_ammo(id: String) -> String:
	if not id in state.weapons:
		return "Buy the weapon first."
	if not _try_pay(config.ammo_price):
		return "Rounds are $%d a box." % config.ammo_price
	return ""


## Patched up after being killed: the bill comes out of the dirty cash.
func hospital() -> String:
	var bill := state.dirty_cash * config.hospital_percent / 100
	state.dirty_cash -= bill
	events.append({ev = "hospital", bill = bill})
	return ""


## Buys the car wash as a front, with dirty cash.
func buy_front() -> String:
	if not state.layer_won:
		return "The owner won't sell to a nobody: pay off the shark first."
	if state.has_front:
		return "The car wash is already yours."
	if not _try_pay(config.front_price):
		return "The car wash costs $%d." % config.front_price
	state.has_front = true
	return ""


## Buys business `id` with clean cash: more washed a night, and its own clean takings.
func buy_business(id: String) -> String:
	if not id in Businesses.LIST:
		return "No business called %s for sale." % id
	if id in state.businesses:
		return "The %s is yours already." % Businesses.name_of(id)
	var price: int = Businesses.LIST[id].price
	if state.clean_cash < price:
		return "The %s is $%d, clean: you have $%d clean." % [Businesses.name_of(id), price, state.clean_cash]
	state.clean_cash -= price
	state.businesses.append(id)
	return ""


## Dirty cash washed a night: the car wash's and every business's.
func wash_capacity() -> int:
	var total := config.front_capacity if state.has_front else 0
	for id: String in state.businesses:
		total += roundi(Businesses.LIST[id].capacity * Biz.mult(self, id))
	return roundi((total + Biz.hand_capacity(self)) * CaseFile.wash_mult(self))


## Hands `amount` of dirty cash to the front to wash at midnight.
func launder(amount: int) -> String:
	if wash_capacity() == 0:
		return "You need a front to wash money through."
	if amount <= 0:
		return "Nothing to wash."
	if not _try_pay(amount):
		return "You have $%d dirty." % state.dirty_cash
	state.laundering += amount
	return ""


## Room for another worker, bought with clean money.
func buy_crew_slot() -> String:
	if state.crew_slots >= config.max_crew_slots:
		return "You can't keep more than %d people busy yet." % config.max_crew_slots
	if state.crew_slots >= Rep.crew_slots(self):
		return Rep.crew_slot_needs(self)
	if state.clean_cash < config.crew_slot_price:
		return "Another worker needs $%d of clean money behind them." % config.crew_slot_price
	state.clean_cash -= config.crew_slot_price
	state.crew_slots += 1
	return ""


## At midnight the front washes up to its capacity; the rest waits for the next night.
func _launder() -> void:
	var takings := 0
	for id: String in state.businesses:
		takings += roundi(Businesses.LIST[id].income * Biz.mult(self, id, "income"))
	if takings > 0:
		state.clean_cash += takings
		events.append({ev = "business_takings", amount = takings})
	if wash_capacity() == 0 or state.laundering == 0:
		return
	var amount := mini(state.laundering, wash_capacity())
	var fee := amount * config.front_fee_percent / 100
	state.laundering -= amount
	state.clean_cash += amount - fee
	events.append({ev = "laundered", amount = amount - fee, fee = fee})


## A fresh set of people the fixer can vouch for, replacing last week's.
func _new_candidates() -> void:
	state.candidates.clear()
	for i in config.crew_candidates:
		state.candidates.append(Crew.generate(-1, _roll(1, 1 << 30), config.crew_wage))
	events.append({ev = "candidates"})


## Cash in from a racket, counted for the summary when the layer is won.
func _earn(racket: String, amount: int) -> void:
	state.dirty_cash += amount
	state.earned[racket] = state.earned.get(racket, 0) + amount


## The Hustler layer is won the first time the debt is paid with the garage rented and a printer
## owned (DESIGN.md: pay off the debt, rent a first garage).
func _check_won() -> void:
	if not state.layer_won and state.debt_balance == 0 and state.has_garage and state.has_printer:
		state.layer_won = true
		events.append({ev = "layer_won", day = state.day() + 1, earned = state.earned.duplicate()})
		_new_candidates()


func _bust_fine() -> int:
	return mini(state.dirty_cash * config.busted_fine_percent / 100, config.busted_fine_max)


## The police caught a player: a fine out of the dirty cash, the stolen car they had (`car_id`,
## or -1) taken, and more heat.
func bust(car_id: int) -> String:
	var fine := _bust_fine()
	state.dirty_cash -= fine
	var had := state.stolen_cars.filter(func(c: Dictionary) -> bool: return c.id == car_id)
	for car in had:
		state.stolen_cars.erase(car)
	events.append({ev = "busted", fine = fine, car_id = car_id if not had.is_empty() else -1})
	_add_heat(config.heat_busted)
	return ""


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
