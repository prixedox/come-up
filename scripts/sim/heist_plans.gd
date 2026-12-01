class_name HeistPlans
extends SimModule
## How each heist is going to go (plans/18-full-game-pass.md, heist-approaches): the approach picked
## for the next run (Heists.approaches: quiet, loud, con), the modifiers rolled for it
## (Heists.MODIFIERS), the approach's extra preps and the optional preps bought, and the hardening of a
## target hit again and again. HustlerSim's heist functions call in here; the state lives in block
## "heist_plans": {plans: {heist id: {
##   approach: String (planned with heist_plan, "" = not planned: Heists.default_approach),
##   rolled: bool (the run's modifiers are rolled), mods: [modifier ids],
##   preps: [extra and optional prep ids done this run],
##   last_approach: String (how the last finale went, "" = never), hits: [day of each finale in the
##   last HIT_DAYS days], hard: int (hardening steps, 0..MAX_HARD), quiet_since: int (day of the last
##   finale or step back)}}}.
## A run is under way once any prep of it is done: from then on its approach is fixed.

## Finales within this many days of each other count as hitting the same target again.
const HIT_DAYS := 14
## Each repeat hardens the target one step, up to this many: the take_max rises by TAKE_STEP and the
## heat it stands (min_heat_free) falls by HEAT_STEP a step.
const MAX_HARD := 4
const TAKE_STEP := 0.15
const HEAT_STEP := 5
## A step comes off after this many days without a finale there.
const EASE_DAYS := 7
## With a jumpy crew, the chance in percent that one of the heist crew runs before the finale, and
## the loyalty they lose for it.
const BOLT_PERCENT := 50
const BOLT_LOYALTY := 0.1


func key() -> String:
	return "heist_plans"


func fresh() -> Dictionary:
	return {plans = {}}


func read(d: Dictionary) -> bool:
	var plans: Variant = d.get("plans", {})
	if not plans is Dictionary:
		return false
	var out := {}
	for id: Variant in plans:
		var p: Variant = plans[id]
		if not (id is String and id in Heists.LIST and p is Dictionary):
			return false
		var plan := _blank()
		var all := Heists.approaches(id)
		if p.get("approach") is String and (p.approach == "" or p.approach in all):
			plan.approach = p.approach
		if p.get("last_approach") is String and (p.last_approach == "" or p.last_approach in all):
			plan.last_approach = p.last_approach
		plan.rolled = p.get("rolled") is bool and p.rolled
		if p.get("mods") is Array:
			for m: Variant in p.mods:
				if m is String and m in Heists.MODIFIERS and not m in plan.mods:
					plan.mods.append(m)
		if p.get("preps") is Array:
			for prep: Variant in p.preps:
				if prep is String and prep in Heists.PREPS and not prep in Heists.LIST[id].preps and not prep in plan.preps:
					plan.preps.append(prep)
		if p.get("hits") is Array:
			for day: Variant in p.hits:
				if day is int or day is float:
					plan.hits.append(int(day))
		if p.get("hard") is int or p.get("hard") is float:
			plan.hard = clampi(int(p.hard), 0, MAX_HARD)
		if p.get("quiet_since") is int or p.get("quiet_since") is float:
			plan.quiet_since = int(p.quiet_since)
		out[id] = plan
	d.plans = out
	return true


func ops() -> Array[String]:
	return ["heist_plan"]


func apply(sim: HustlerSim, _name: String, op: Dictionary) -> String:
	if not (op.get("heist") is String and op.heist in Heists.LIST):
		return "heist_plan needs a heist, got %s" % str(op.get("heist"))
	if not op.get("approach") is String:
		return "heist_plan needs an approach, got %s" % str(op.get("approach"))
	return plan_approach(sim, op.heist, op.approach)


## A hardened target eases off a step after EASE_DAYS without a finale there.
func new_day(sim: HustlerSim) -> void:
	var day := sim.state.day()
	for id: String in _plans(sim):
		var plan: Dictionary = _plans(sim)[id]
		plan.hits = plan.hits.filter(func(d: int) -> bool: return d > day - HIT_DAYS)
		if plan.hard > 0 and day - plan.quiet_since >= EASE_DAYS:
			plan.hard -= 1
			plan.quiet_since = day
			sim.events.append({ev = "heist_eased", heist = id, heist_name = Heists.name_of(id), hard = plan.hard})


## --- Requests -------------------------------------------------------------------------

## Plans heist `id` to go `approach` on its next run, rolling the run's modifiers the first time.
static func plan_approach(sim: HustlerSim, id: String, approach: String) -> String:
	var all := Heists.approaches(id)
	if not approach in all:
		return "%s can't go %s. It goes %s." % [Heists.name_of(id), approach, " or ".join(PackedStringArray(all.keys()))]
	if under_way(sim, id):
		return "The preps are under way: this one goes %s now." % approach_of(sim, id)
	var plan := _plan(sim, id)
	if all.size() > 1 and approach == plan.last_approach:
		return "They'll expect that. Try it another way."
	if plan.approach == approach:
		return "It's planned %s already." % approach
	plan.approach = approach
	_roll_mods(sim, id)
	sim.events.append({ev = "heist_planned", heist = id, heist_name = Heists.name_of(id), approach = approach,
		mods = plan.mods.duplicate(), mods_text = mods_text(plan.mods)})
	return ""


## Whether `prep` is one of heist `id`'s approach preps (extra or optional, on any approach) rather than
## one of its own Heists.LIST preps.
static func is_plan_prep(id: String, prep: String) -> bool:
	if prep in Heists.LIST[id].preps:
		return false
	for a: Dictionary in Heists.approaches(id).values():
		if prep in a.extra_preps or prep in a.optional_preps:
			return true
	return false


## An approach prep done: an extra prep in its turn (after the heist's own), or an optional one bought.
static func prep_done(sim: HustlerSim, id: String, prep: String) -> String:
	var spec := approach_spec(sim, id)
	var plan := _plan(sim, id)
	if prep in plan.preps:
		return "That's done already."
	if prep in spec.extra_preps:
		var next := sim.next_prep(id)
		if prep != next:
			return "Not that one yet: %s first." % Heists.PREPS[next].name if next != "" else "Every prep is done."
	elif not prep in spec.optional_preps:
		return "Not on a %s job." % approach_of(sim, id)
	var price := Wardrobe.prep_price(sim, prep, Heists.PREPS[prep].get("price", 0))
	if not sim._try_pay(price):
		return "That's $%d." % price
	lock(sim, id)
	plan.preps.append(prep)
	var removes: String = Heists.OPTIONAL_EFFECTS.get(prep, {}).get("removes", "")
	if removes != "":
		plan.mods.erase(removes)
	return ""


## A prep of heist `id` was done: the run is under way, its approach fixed (the default if nobody
## planned one) and its modifiers rolled.
static func lock(sim: HustlerSim, id: String) -> void:
	var plan := _plan(sim, id)
	if plan.approach == "":
		plan.approach = Heists.default_approach(id)
	_roll_mods(sim, id)


## --- What HustlerSim asks -------------------------------------------------------------

## The approach heist `id`'s next run goes.
static func approach_of(sim: HustlerSim, id: String) -> String:
	var planned: String = _peek(sim, id).approach
	return planned if planned != "" else Heists.default_approach(id)


static func approach_spec(sim: HustlerSim, id: String) -> Dictionary:
	return Heists.approaches(id)[approach_of(sim, id)]


## Any prep of heist `id`'s run done, its own or an approach's.
static func under_way(sim: HustlerSim, id: String) -> bool:
	return not sim.state.heists.get(id, {preps = []}).preps.is_empty() or not _peek(sim, id).preps.is_empty()


## The approach's next extra prep, or "" when they're all done. Asked after the heist's own preps.
static func next_extra(sim: HustlerSim, id: String) -> String:
	var done: Array = _peek(sim, id).preps
	for prep: String in approach_spec(sim, id).extra_preps:
		if not prep in done:
			return prep
	return ""


## Why the finale can't go for the approach's sake, or "".
static func blocker(sim: HustlerSim, id: String) -> String:
	var prep := next_extra(sim, id)
	return "" if prep == "" else "Prep first: %s (%s)." % [Heists.PREPS[prep].name, approach_of(sim, id)]


## take_max after the hardening.
static func take_max(sim: HustlerSim, id: String) -> int:
	return roundi(Heists.LIST[id].take_max * (1.0 + TAKE_STEP * _peek(sim, id).hard))


## min_heat_free after the hardening.
static func min_heat_free(sim: HustlerSim, id: String) -> int:
	return Heists.LIST[id].min_heat_free - HEAT_STEP * int(_peek(sim, id).hard)


## The take multiplier of the run: the approach's times its modifiers'.
static func take_mult(sim: HustlerSim, id: String) -> float:
	var mult: float = approach_spec(sim, id).take_mult
	for m: String in _peek(sim, id).mods:
		mult *= Heists.MODIFIERS[m].get("take_mult", 1.0)
	return mult


## The heat multiplier of the run: the approach's times the optional preps'.
static func heat_mult(sim: HustlerSim, id: String) -> float:
	var mult: float = approach_spec(sim, id).heat_mult
	for prep: String in _peek(sim, id).preps:
		mult *= Heists.OPTIONAL_EFFECTS.get(prep, {}).get("heat_mult", 1.0)
	return mult


## The heist crew who actually turn up: with a jumpy crew, the least steady of them may run, losing
## loyalty and their cut.
static func crew_on_job(sim: HustlerSim, id: String, crew: Array[Dictionary]) -> Array[Dictionary]:
	if crew.is_empty() or not "jumpy_crew" in _peek(sim, id).mods or sim._roll(1, 100) > BOLT_PERCENT:
		return crew
	var bolter: Dictionary = crew[0]
	for person in crew:
		if person.nerve < bolter.nerve:
			bolter = person
	bolter.task = ""
	bolter.loyalty = maxf(0.0, snappedf(bolter.loyalty - BOLT_LOYALTY, 0.01))
	sim.events.append({ev = "crew_bolted", crew = bolter.id, name = bolter.name, heist = id, heist_name = Heists.name_of(id)})
	var out: Array[Dictionary] = []
	for person in crew:
		if person.id != bolter.id:
			out.append(person)
	return out


## The finale went down: the run is spent (approach, modifiers and approach preps), its approach is
## remembered, and a target hit again within HIT_DAYS hardens a step.
static func finished(sim: HustlerSim, id: String) -> void:
	var plan := _plan(sim, id)
	var day := sim.state.day()
	plan.last_approach = approach_of(sim, id)
	plan.hits = plan.hits.filter(func(d: int) -> bool: return d > day - HIT_DAYS)
	if not plan.hits.is_empty() and plan.hard < MAX_HARD:
		plan.hard += 1
		sim.events.append({ev = "heist_hardened", heist = id, heist_name = Heists.name_of(id), hard = plan.hard})
	plan.hits.append(day)
	plan.quiet_since = day
	plan.approach = ""
	plan.rolled = false
	plan.mods = []
	plan.preps = []


## --- View and the world -----------------------------------------------------------------

## For main._sim_view: heist id -> {approach, planned (picked, not defaulted), started, mods,
## last_approach, approaches (names), extra_preps, optional_preps, done (approach preps done),
## hard, take_min, take_max, min_heat_free}.
static func plans_view(sim: HustlerSim) -> Dictionary:
	var out := {}
	for id: String in Heists.LIST:
		var plan := _peek(sim, id)
		var spec := approach_spec(sim, id)
		out[id] = {approach = approach_of(sim, id), planned = plan.approach != "", started = under_way(sim, id),
			mods = plan.mods.duplicate(), last_approach = plan.last_approach, approaches = Heists.approaches(id).keys(),
			extra_preps = spec.extra_preps.duplicate(), optional_preps = spec.optional_preps.duplicate(),
			done = plan.preps.duplicate(), hard = plan.hard, take_min = Heists.LIST[id].take_min,
			take_max = take_max(sim, id), min_heat_free = min_heat_free(sim, id)}
	return out


## The modifiers as a line for the players (it reads as an ordinary night when there are none).
static func mods_text(mods: Array) -> String:
	if mods.is_empty():
		return " Nothing odd about it."
	return " " + " ".join(PackedStringArray(mods.map(func(m: String) -> String:
		return "%s: %s" % [Heists.MODIFIERS[m].name, Heists.MODIFIERS[m].brief])))


## The world's clock on heist `id` (from a view): the modifiers' and optional preps' timer_mult.
static func timer_mult(view: Dictionary, id: String) -> float:
	var plan: Dictionary = view.get("heist_plans", {}).get(id, {})
	var mult := 1.0
	for m: Variant in plan.get("mods", []):
		mult *= Heists.MODIFIERS.get(m, {}).get("timer_mult", 1.0)
	for prep: Variant in plan.get("done", []):
		mult *= Heists.OPTIONAL_EFFECTS.get(prep, {}).get("timer_mult", 1.0)
	return mult


## Wanted stars the finale of heist `id` starts with (a patrol nearby).
static func start_stars(view: Dictionary, id: String) -> int:
	var stars := 0
	for m: Variant in view.get("heist_plans", {}).get(id, {}).get("mods", []):
		stars += int(Heists.MODIFIERS.get(m, {}).get("stars", 0))
	return stars


## Extra guards on heist `id`'s finale.
static func extra_guards(view: Dictionary, id: String) -> int:
	return view.get("heist_plans", {}).get(id, {}).get("mods", []).filter(
		func(m: Variant) -> bool: return Heists.MODIFIERS.get(m, {}).get("guard", false)).size()


## Whether the police are slower on heist `id`'s finale (rain).
static func slower_police(view: Dictionary, id: String) -> bool:
	return view.get("heist_plans", {}).get(id, {}).get("mods", []).any(
		func(m: Variant) -> bool: return Heists.MODIFIERS.get(m, {}).get("slower_police", false))


## --- Inside -----------------------------------------------------------------------------

## Rolls the run's modifiers once: each of Heists.MODIFIERS in a shuffled order at its chance, at
## most MAX_MODIFIERS, none an optional prep bought already cancels.
static func _roll_mods(sim: HustlerSim, id: String) -> void:
	var plan := _plan(sim, id)
	if plan.rolled:
		return
	plan.rolled = true
	var order: Array = Heists.MODIFIERS.keys().duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := sim._roll(0, i)
		var swap: Variant = order[i]
		order[i] = order[j]
		order[j] = swap
	var cancelled: Array = plan.preps.map(func(p: String) -> String: return Heists.OPTIONAL_EFFECTS.get(p, {}).get("removes", ""))
	plan.mods = []
	for m: String in order:
		if plan.mods.size() >= Heists.MAX_MODIFIERS:
			break
		if not m in cancelled and sim._roll(1, 100) <= Heists.MODIFIERS[m].chance:
			plan.mods.append(m)


static func _blank() -> Dictionary:
	return {approach = "", rolled = false, mods = [], preps = [], last_approach = "", hits = [], hard = 0, quiet_since = 0}


static func _plans(sim: HustlerSim) -> Dictionary:
	var block := SimModule.data(sim, "heist_plans")
	if not block.get("plans") is Dictionary:
		block.plans = {}
	return block.plans


## Heist `id`'s plan, made blank in the state the first time it's needed.
static func _plan(sim: HustlerSim, id: String) -> Dictionary:
	var plans := _plans(sim)
	if not plans.has(id):
		plans[id] = _blank()
	return plans[id]


## Heist `id`'s plan, or a blank one without storing it (for questions only).
static func _peek(sim: HustlerSim, id: String) -> Dictionary:
	return _plans(sim).get(id, _blank())
