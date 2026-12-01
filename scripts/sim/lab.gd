class_name Lab
extends SimModule
## The flat as a lab (plans/18-full-game-pass.md, lab-upgrades): kit bought with dirty cash at the
## flat's supply shelf (lab_buy), a second bench, fires from a botched cook (put out with fire_out),
## and crew told to cook (Crew.TASKS "cook"). HustlerSim's plant, harvest and start_cook ask in here.
## Block "lab": {
##   owned: [UPGRADES ids bought],
##   cook2: {product, ready_at, quality} on the second bench, or {},
##   fire: {until: minute it burns out, bench: 1 or 2, product, district, ready_at: the batch's own
##     ready_at before the fire held it} while the bench burns, or {},
##   last_bench: the bench the last cook went on (1 or 2),
##   crew_next: {crew id as String: minute their next cook is due},
##   stalled: {crew id as String: true} while a cook worker can't start (told once),
##   fires: int (fires so far)}

## Upgrade id -> {name, price ($ dirty), brief}.
const UPGRADES := {
	"lamp": {name = "Grow lamp", price = 600, brief = "plants grow a quarter faster and come out better"},
	"rack": {name = "Grow rack", price = 1200, brief = "room for %d more plants"},
	"fan": {name = "Extractor fan", price = 900, brief = "half the chance of a fire"},
	"pro_bench": {name = "Pro bench", price = 2500, brief = "a second bench, and every cook comes out better"},
	"press": {name = "Pill press", price = 3000, brief = "presses Tabs (after %d cooks)"},
}
## The order the shelf shows them in.
const ORDER: Array[String] = ["lamp", "rack", "fan", "pro_bench", "press"]
## The lamp: grow time multiplied, harvest quality added (up to 1.0).
const LAMP_GROW := 0.75
const LAMP_QUALITY := 0.1
## The rack's extra plant slots.
const RACK_SLOTS := 4
## The pro bench's lift to every cook's quality (up to 1.0).
const PRO_QUALITY := 0.1
## A cook scored below this may catch fire: FIRE_PERCENT of the time, halved with the fan.
const FIRE_BELOW := 0.25
const FIRE_PERCENT := 50
## How long a fire burns before the batch is lost, in game minutes.
const FIRE_MINUTES := 20
## What a fire that burns out costs: this share of the product's stock, and heat.
const FIRE_BURNS := 0.3
const FIRE_HEAT := 5
## A cook worker starts a cook every CREW_EVERY game minutes (when a bench is free and the
## ingredients are paid), at CREW_QUALITY + CREW_QUALITY_SPAN × their print skill.
const CREW_EVERY := 4 * 60
const CREW_QUALITY := 0.35
const CREW_QUALITY_SPAN := 0.4
## Cooks done before the crew moves from Chalk on to Neon.
const CREW_NEON_AFTER := 3


func key() -> String:
	return "lab"


func fresh() -> Dictionary:
	return {owned = [], cook2 = {}, fire = {}, last_bench = 1, crew_next = {}, stalled = {}, fires = 0}


func read(d: Dictionary) -> bool:
	var owned: Variant = d.get("owned", [])
	var cook2: Variant = d.get("cook2", {})
	var fire: Variant = d.get("fire", {})
	var crew_next: Variant = d.get("crew_next", {})
	var stalled: Variant = d.get("stalled", {})
	if not (owned is Array and cook2 is Dictionary and fire is Dictionary and crew_next is Dictionary and stalled is Dictionary):
		return false
	var kept: Array = []
	for id: Variant in owned:
		if id is String and id in UPGRADES and not id in kept:
			kept.append(id)
	d.owned = kept
	if not cook2.is_empty():
		if not (cook2.get("product") in Drugs.PRODUCTS and _number(cook2.get("ready_at")) and _number(cook2.get("quality"))):
			return false
		cook2 = {product = String(cook2.product), ready_at = int(cook2.ready_at), quality = clampf(float(cook2.quality), 0.0, 1.0)}
	d.cook2 = cook2
	if not fire.is_empty():
		if not (_number(fire.get("until")) and _number(fire.get("bench")) and fire.get("product") in Drugs.PRODUCTS
				and fire.get("district") in Districts.LIST and _number(fire.get("ready_at"))):
			return false
		fire = {until = int(fire.until), bench = clampi(int(fire.bench), 1, 2), product = String(fire.product),
			district = String(fire.district), ready_at = int(fire.ready_at)}
	d.fire = fire
	var next := {}
	for id: Variant in crew_next:
		if id is String and _number(crew_next[id]):
			next[id] = int(crew_next[id])
	d.crew_next = next
	var stuck := {}
	for id: Variant in stalled:
		if id is String:
			stuck[id] = true
	d.stalled = stuck
	d.last_bench = clampi(int(d.get("last_bench", 1)), 1, 2) if _number(d.get("last_bench")) else 1
	d.fires = int(d.get("fires", 0)) if _number(d.get("fires")) else 0
	return true


func ops() -> Array[String]:
	return ["lab_buy", "fire_out"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var lab := data(sim, key())
	match name:
		"lab_buy":
			var what: Variant = op.get("what")
			if not (what is String and what in UPGRADES):
				return "The shelf has no %s." % str(what)
			if not sim.state.has_flat:
				return "Rent the flat first: the kit goes in there."
			if what in lab.owned:
				return "The %s is in already." % String(UPGRADES[what].name).to_lower()
			var price: int = UPGRADES[what].price
			if not sim._try_pay(price):
				return "The %s is $%d." % [String(UPGRADES[what].name).to_lower(), price]
			lab.owned.append(what)
			sim.events.append({ev = "lab_bought", what = what, name = UPGRADES[what].name, price = price})
			return ""
		_:
			if lab.fire.is_empty():
				return "Nothing's burning."
			var fire: Dictionary = lab.fire
			lab.fire = {}
			var batch := _batch(sim, lab, fire.bench)
			if not batch.is_empty() and batch.product == fire.product:
				batch.ready_at = maxi(fire.ready_at, sim.state.minute)
			sim.events.append({ev = "lab_fire_out", product = fire.product})
			return ""


## A player's cook scored badly enough can set the bench alight.
func on_op(sim: HustlerSim, op: Dictionary) -> void:
	if op.get("op") != "cook":
		return
	var lab := data(sim, key())
	var quality: Variant = op.get("quality")
	if not lab.fire.is_empty() or not (quality is float or quality is int) or float(quality) >= FIRE_BELOW:
		return
	if sim._roll(1, 100) > fire_percent(sim):
		return
	var batch := _batch(sim, lab, lab.last_bench)
	if batch.is_empty():
		return
	var until: int = sim.state.minute + FIRE_MINUTES
	lab.fire = {until = until, bench = lab.last_bench, product = batch.product, district = DistrictHeat.where(sim),
		ready_at = batch.ready_at}
	# The batch waits on the fire: put out, it carries on; burnt out, it's gone.
	batch.ready_at = maxi(batch.ready_at, until + 1)
	lab.fires += 1
	sim.events.append({ev = "lab_fire_start", product = batch.product, until = until, bench = lab.last_bench})


func minute(sim: HustlerSim) -> void:
	var lab := data(sim, key())
	if not lab.fire.is_empty() and sim.state.minute >= lab.fire.until:
		_burn(sim, lab)
	if not lab.cook2.is_empty() and sim.state.minute >= lab.cook2.ready_at:
		_finish_second(sim, lab)
	_crew_cooks(sim, lab)


func new_day(sim: HustlerSim) -> void:
	if sim.state.has_flat:
		return
	# The flat's gone (rent unpaid): whatever was on the second bench went with it.
	var lab := data(sim, key())
	lab.cook2 = {}
	lab.fire = {}


func view(sim: HustlerSim) -> Dictionary:
	var lab := data(sim, key())
	var shelf := {}
	for id: String in ORDER:
		shelf[id] = {name = UPGRADES[id].name, price = UPGRADES[id].price, brief = brief(id), owned = id in lab.owned}
	var cooks := {}
	for person: Dictionary in sim.state.crew:
		if person.task == "cook":
			cooks[str(person.id)] = {next = int(lab.crew_next.get(str(person.id), -1)), stalled = lab.stalled.has(str(person.id))}
	return {owned = lab.owned.duplicate(), shelf = shelf,
		cook2 = {product = lab.cook2.get("product", ""), ready_at = int(lab.cook2.get("ready_at", -1))},
		fire_until = int(lab.fire.get("until", -1)), fire_bench = int(lab.fire.get("bench", 0)), fires = lab.fires,
		cooks = cooks}


## What upgrade `id` does, for the shelf.
static func brief(id: String) -> String:
	match id:
		"rack":
			return UPGRADES.rack.brief % RACK_SLOTS
		"press":
			return UPGRADES.press.brief % int(Drugs.PRODUCTS.tabs.unlock_cooks)
	return UPGRADES[id].brief


## Whether upgrade `what` is in the flat.
static func owns(sim: HustlerSim, what: String) -> bool:
	return what in data(sim, "lab").owned


## How many plants the flat holds.
static func slots(sim: HustlerSim) -> int:
	return sim.config.grow_slots + (RACK_SLOTS if owns(sim, "rack") else 0)


## Game minutes a plant takes to grow.
static func grow_minutes(sim: HustlerSim) -> int:
	return roundi(sim.config.grow_minutes * (LAMP_GROW if owns(sim, "lamp") else 1.0))


## What a plant of health `quality` is worth cut.
static func plant_quality(sim: HustlerSim, quality: float) -> float:
	return minf(1.0, quality + LAMP_QUALITY) if owns(sim, "lamp") else quality


## Percent chance a botched cook catches fire.
static func fire_percent(sim: HustlerSim) -> int:
	return FIRE_PERCENT / 2 if owns(sim, "fan") else FIRE_PERCENT


## Whether a cook can go on the second bench now (bought, empty, not burning).
static func bench_free(sim: HustlerSim) -> bool:
	var lab := data(sim, "lab")
	return owns(sim, "pro_bench") and lab.cook2.is_empty() and int(lab.fire.get("bench", 0)) != 2


## Why `product` can't be cooked for want of kit, or "".
static func kit_blocker(sim: HustlerSim, product: String) -> String:
	var needs: String = Drugs.PRODUCTS[product].get("needs", "")
	if needs == "" or owns(sim, needs):
		return ""
	return "%s needs a %s at the flat (the supply shelf)." % [Drugs.name_of(product), String(UPGRADES[needs].name).to_lower()]


## Puts a started cook on a free bench: the first if it's free, else the second (start_cook has
## checked one is). The pro bench lifts its quality.
static func place_batch(sim: HustlerSim, batch: Dictionary) -> void:
	var lab := data(sim, "lab")
	if owns(sim, "pro_bench"):
		batch.quality = minf(1.0, float(batch.quality) + PRO_QUALITY)
	if sim.state.cook.is_empty():
		sim.state.cook = batch
		lab.last_bench = 1
	else:
		lab.cook2 = batch
		lab.last_bench = 2


## How far each plant has grown, 0..1, in the order they were planted.
static func stages(sim: HustlerSim) -> Array:
	var grow := maxi(1, grow_minutes(sim))
	return sim.state.plants.map(func(p: Dictionary) -> float:
		return clampf(float(sim.state.minute - p.planted) / grow, 0.0, 1.0))


## How thirsty each plant is: 0 watered, 1 wants water soon, 2 drying out (losing quality).
static func thirst(sim: HustlerSim) -> Array:
	var half: int = sim.config.water_minutes / 2
	return sim.state.plants.map(func(p: Dictionary) -> int:
		return 2 if sim.state.minute > p.dry_at else 1 if p.dry_at - sim.state.minute < half else 0)


## The batch on bench `bench` (1 or 2), or {}.
static func _batch(sim: HustlerSim, lab: Dictionary, bench: int) -> Dictionary:
	return sim.state.cook if bench == 1 else lab.cook2


## A fire left to burn: the batch is lost, some of that product's stock burns, the smoke brings heat.
func _burn(sim: HustlerSim, lab: Dictionary) -> void:
	var fire: Dictionary = lab.fire
	lab.fire = {}
	var batch := _batch(sim, lab, fire.bench)
	if not batch.is_empty() and batch.product == fire.product:
		if fire.bench == 1:
			sim.state.cook = {}
		else:
			lab.cook2 = {}
	var burned := 0
	var lot: Dictionary = sim.state.stock.get(fire.product, {})
	if not lot.is_empty():
		burned = mini(lot.units, ceili(lot.units * FIRE_BURNS))
		lot.units -= burned
		if lot.units <= 0:
			sim.state.stock.erase(fire.product)
	sim._add_heat(FIRE_HEAT, fire.district)
	sim.events.append({ev = "lab_fire", product = fire.product, burned = burned, heat = FIRE_HEAT})


## The second bench's batch is done: the same as HustlerSim._finish_cook for the first.
func _finish_second(sim: HustlerSim, lab: Dictionary) -> void:
	var c: Dictionary = lab.cook2
	lab.cook2 = {}
	var units := maxi(1, roundi(Drugs.PRODUCTS[c.product].units * (0.5 + c.quality / 2.0)))
	sim._add_stock(c.product, units, c.quality)
	sim.state.cooks_done += 1
	sim.events.append({ev = "cooked", product = c.product, units = units, quality = c.quality, bench = 2})


## Every worker on the cook task starts a batch every CREW_EVERY minutes, when a bench is free and
## the ingredients can be paid; their progress shows how near the next one is.
func _crew_cooks(sim: HustlerSim, lab: Dictionary) -> void:
	var cooking := {}
	for person: Dictionary in sim.state.crew:
		if person.task != "cook":
			continue
		var id := str(person.id)
		cooking[id] = true
		if person.jailed_until >= 0 or RivalMoves.benched(sim, person):
			continue
		if not lab.crew_next.has(id):
			lab.crew_next[id] = sim.state.minute + CREW_EVERY
		var due: int = lab.crew_next[id]
		person.progress = clampf(1.0 - float(due - sim.state.minute) / CREW_EVERY, 0.0, 1.0)
		if sim.state.minute < due:
			continue
		var product := "neon" if sim.state.cooks_done >= maxi(CREW_NEON_AFTER, int(Drugs.PRODUCTS.neon.unlock_cooks)) else "chalk"
		var quality := clampf(CREW_QUALITY + CREW_QUALITY_SPAN * float(person.print), 0.0, 1.0)
		var why := "The flat's on fire." if not lab.fire.is_empty() else sim.start_cook(product, quality)
		if why == "":
			lab.crew_next[id] = sim.state.minute + CREW_EVERY
			lab.stalled.erase(id)
			person.progress = 0.0
			sim.events.append({ev = "crew_cooking", crew = person.id, name = person.name, product = product,
				quality = sim.state.cook.quality if lab.last_bench == 1 else lab.cook2.quality})
		elif not lab.stalled.has(id) and why != "The bench is busy.":
			lab.stalled[id] = true
			sim.events.append({ev = "crew_cook_stalled", crew = person.id, name = person.name, why = why})
	for id: String in lab.crew_next.keys():
		if not cooking.has(id):
			lab.crew_next.erase(id)
			lab.stalled.erase(id)


static func _number(v: Variant) -> bool:
	return v is float or v is int
