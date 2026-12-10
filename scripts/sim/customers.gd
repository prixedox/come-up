class_name Customers
extends SimModule
## Regular customers (plans/18-full-game-pass.md, customers): a pool of POOL townspeople, PER_DISTRICT in
## each part of town, who buy hand to hand. A first deal with one (at their district's hangout, an
## ExtraPlaces mark) makes them a regular. Regulars crave their favourite product, trust the player by the
## quality they get, phone in orders at a package drop, send their friends (referrals) and can be handed
## to a corner dealer, who then sells faster. A deal with a customer is never with an undercover cop.
## Block "customers": {customers: [customer], orders: [order]}.
## A customer: {id, name, seed (their look), district (Districts.LIST id), fav (Drugs.PRODUCTS id),
##  min_quality 0.2..0.7, budget (units a deal at most), craving 0..1, trust 0..1, known (the player has
##  heard of them: they show at their hangout till met), regular, lost, deals, referred (has sent a friend),
##  assigned (crew id of the dealer they buy from, -1 for the player), next_order_minute (-1: none due)}.
## An order: {customer, product, units, place (an index into Places.drops, taken modulo), due (minute)}.

const KEY := "customers"
const POOL := 24
const PER_DISTRICT := 6
## Customers of each district the player knows of from the start; the rest come by referral.
const KNOWN_AT_START := 2
## Original surnames, put after a Crew.FIRST_NAMES first name.
const SURNAMES: Array[String] = [
	"Vane", "Holloway", "Brask", "Quill", "Marsh", "Tolver", "Kade", "Renn", "Fenwick", "Oduya",
	"Lusk", "Pryor", "Stavik", "Corran", "Delmont", "Ashby", "Nyquist", "Ferro", "Gale", "Mercer",
]
## How often each product is someone's favourite (times the district's demand for it).
const FAV_WEIGHTS := {"moss": 4.0, "chalk": 4.0, "neon": 2.0, "halo": 1.0}
## Favourites of the customers known from the start: what a beginner can make.
const STARTER_FAVS: Array[String] = ["moss", "chalk"]
const MIN_QUALITY := Vector2(0.2, 0.7)
const BUDGET := Vector2i(3, 12)
## Suburban halo buyers buy big.
const HALO_SUBURB_BUDGET := Vector2i(6, 10)
const START_TRUST := 0.4
const START_CRAVING := Vector2(0.2, 0.45)
## Each deal: craving up by this; each day it fades by CRAVING_FADE.
const CRAVING_PER_DEAL := 0.25
const CRAVING_FADE := 0.08
## From this craving a regular phones in an order in the new day.
const ORDER_CRAVING := 0.5
## Orders come in between these hours, and must be met within ORDER_MINUTES.
const ORDER_HOURS := Vector2i(10, 20)
const ORDER_MINUTES := 120
## Trust: up for product at or above their min quality, down below it; an order met or missed.
const TRUST_GOOD := 0.1
const TRUST_BAD := -0.2
const TRUST_ORDER_MET := 0.1
const TRUST_ORDER_MISSED := -0.25
## Below this trust a customer is lost for good.
const TRUST_LOST := 0.1
## A regular pays the street price times (PAY_BASE + PAY_TRUST x trust) for their favourite; an order met
## on time pays ORDER_MULT on top.
const PAY_BASE := 1.1
const PAY_TRUST := 0.3
const ORDER_MULT := 1.3
## A referral: trust and deals needed.
const REFER_TRUST := 0.75
const REFER_DEALS := 5
## A corner dealer with a customer sells DEALER_BONUS more units (Customers.dealer_bonus).
const DEALER_BONUS := 0.2


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	# The pool is drawn from the game's own dice the first time the block is used (block()).
	return {customers = [], orders = []}


func read(d: Dictionary) -> bool:
	if not (d.get("customers", []) is Array and d.get("orders", []) is Array):
		return false
	var customers := []
	for c: Variant in d.get("customers", []):
		var person := _read_customer(c)
		if not person.is_empty():
			customers.append(person)
	var ids := customers.map(func(c: Dictionary) -> int: return c.id)
	var orders := []
	for o: Variant in d.get("orders", []):
		if o is Dictionary and _number(o.get("customer")) and int(o.customer) in ids and o.get("product") in Drugs.PRODUCTS \
				and _number(o.get("units")) and _number(o.get("place")) and _number(o.get("due")):
			orders.append({customer = int(o.customer), product = String(o.product), units = maxi(1, int(o.units)),
				place = int(o.place), due = int(o.due)})
	d.customers = customers
	d.orders = orders
	return true


func ops() -> Array[String]:
	return ["customer_deal", "customer_assign"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var b := block(sim)
	if not _number(op.get("customer")):
		return "%s needs a customer, got %s" % [name, str(op.get("customer"))]
	var c := _customer(b, int(op.customer))
	if c.is_empty() or not c.known:
		return "Nobody you know by that name."
	if c.lost:
		return "%s won't buy from you any more." % c.name
	if name == "customer_assign":
		if not _number(op.get("crew_id")):
			return "customer_assign needs a crew_id (-1 to take them back), got %s" % str(op.get("crew_id"))
		return _assign(sim, b, c, int(op.crew_id))
	if not (op.get("product") is String and _number(op.get("units"))):
		return "customer_deal needs a product and units, got %s / %s" % [str(op.get("product")), str(op.get("units"))]
	var district: String = op.district if op.get("district") is String and op.district in Districts.LIST else c.district
	return _deal(sim, b, c, op.product, int(op.units), district)


func minute(sim: HustlerSim) -> void:
	var b := block(sim)
	var now := sim.state.minute
	for c: Dictionary in b.customers:
		if c.next_order_minute >= 0 and now >= c.next_order_minute:
			c.next_order_minute = -1
			if c.regular and not c.lost and c.assigned < 0 and order_of(b, c.id).is_empty():
				_place_order(sim, b, c)
	for o: Dictionary in b.orders.duplicate():
		if now > o.due:
			b.orders.erase(o)
			var c := _customer(b, o.customer)
			if c.is_empty():
				continue
			c.trust = snappedf(clampf(c.trust + TRUST_ORDER_MISSED, 0.0, 1.0), 0.01)
			sim.events.append({ev = "customer_missed", customer = c.id, name = c.name, units = o.units,
				product_name = Drugs.name_of(o.product), trust = snappedf(c.trust, 0.01)})
			_check_lost(sim, b, c, "missed")


func new_day(sim: HustlerSim) -> void:
	var b := block(sim)
	var day_start := sim.state.minute - sim.state.minute % HustlerConfig.MINUTES_PER_DAY
	for c: Dictionary in b.customers:
		c.craving = snappedf(maxf(0.0, c.craving - CRAVING_FADE), 0.01)
		if c.assigned >= 0 and not _still_dealing(sim, c.assigned):
			c.assigned = -1
			sim.events.append({ev = "customer_unassigned", customer = c.id, name = c.name})
		if c.regular and not c.lost and c.assigned < 0 and c.craving >= ORDER_CRAVING and order_of(b, c.id).is_empty():
			c.next_order_minute = day_start + sim._roll(ORDER_HOURS.x, ORDER_HOURS.y) * 60 + sim._roll(0, 59)


func view(sim: HustlerSim) -> Dictionary:
	var b := block(sim)
	var shown := []
	for c: Dictionary in b.customers:
		if not c.known:
			continue
		var dealer := sim.crew_member(c.assigned) if c.assigned >= 0 else {}
		shown.append({id = c.id, name = c.name, seed = c.seed, district = c.district, fav = c.fav,
			min_quality = c.min_quality, budget = c.budget, craving = c.craving, trust = c.trust, regular = c.regular,
			lost = c.lost, deals = c.deals, assigned = c.assigned, dealer = String(dealer.get("name", ""))})
	var orders := []
	for o: Dictionary in b.orders:
		var c := _customer(b, o.customer)
		orders.append({customer = o.customer, name = c.get("name", ""), seed = c.get("seed", 0), product = o.product,
			units = o.units, place = o.place, due = o.due})
	var hangouts := {}
	for district: String in Districts.LIST:
		hangouts[district] = prospect(b, district)
	return {customers = shown, orders = orders, hangouts = hangouts}


## The block, its pool drawn on first use.
static func block(sim: HustlerSim) -> Dictionary:
	var b: Dictionary = data(sim, KEY)
	if b.customers.is_empty():
		b.customers = generate(sim._roll(1, 1 << 30))
	return b


## The whole pool from `seed`: the same people for the same seed.
static func generate(seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := []
	var districts: Array = Districts.LIST.keys()
	for i in POOL:
		var district: String = districts[mini(i / PER_DISTRICT, districts.size() - 1)]
		var starter := i % PER_DISTRICT < KNOWN_AT_START
		var fav := _pick_fav(rng, district, starter)
		var budget := rng.randi_range(BUDGET.x, BUDGET.y)
		if district == "suburbs" and fav == "halo":
			budget = rng.randi_range(HALO_SUBURB_BUDGET.x, HALO_SUBURB_BUDGET.y)
		out.append({id = i, seed = rng.randi_range(1, 99999),
			name = "%s %s" % [Crew.FIRST_NAMES[rng.randi() % Crew.FIRST_NAMES.size()], SURNAMES[rng.randi() % SURNAMES.size()]],
			district = district, fav = fav, min_quality = snappedf(rng.randf_range(MIN_QUALITY.x, MIN_QUALITY.y), 0.01),
			budget = budget, craving = snappedf(rng.randf_range(START_CRAVING.x, START_CRAVING.y), 0.01), trust = START_TRUST,
			known = starter, regular = false, lost = false, deals = 0, referred = false, assigned = -1, next_order_minute = -1})
	return out


## A corner dealer's sale was made (HustlerSim._corner_sale): the progress towards their next one it
## gives when a regular buys from them. A sale every 1 / (1 - 1/6) of the time is DEALER_BONUS more units.
static func dealer_bonus(sim: HustlerSim, person: Dictionary) -> float:
	for c: Dictionary in block(sim).customers:
		if c.assigned == person.id and not c.lost:
			return 1.0 - 1.0 / (1.0 + DEALER_BONUS)
	return 0.0


## The customer of `district` waiting at its hangout to be met (known, not yet a regular, not lost), or -1.
static func prospect(b: Dictionary, district: String) -> int:
	for c: Dictionary in b.customers:
		if c.district == district and c.known and not c.regular and not c.lost:
			return c.id
	return -1


## Customer `id`'s open order, or {}.
static func order_of(b: Dictionary, id: int) -> Dictionary:
	for o: Dictionary in b.orders:
		if o.customer == id:
			return o
	return {}


static func _customer(b: Dictionary, id: int) -> Dictionary:
	for c: Dictionary in b.customers:
		if c.id == id:
			return c
	return {}


func _deal(sim: HustlerSim, b: Dictionary, c: Dictionary, product: String, units: int, district: String) -> String:
	if not product in Drugs.PRODUCTS:
		return "Nothing by that name."
	var order := order_of(b, c.id)
	if c.regular and order.is_empty():
		return "%s isn't after anything right now. Wait for their call." % c.name
	if c.assigned >= 0:
		return "%s buys from your corner now." % c.name
	if not order.is_empty():
		if product != order.product:
			return "%s ordered %s, not %s." % [c.name, Drugs.name_of(order.product), Drugs.name_of(product)]
		if units < order.units:
			return "%s ordered %d %s." % [c.name, order.units, Drugs.name_of(order.product)]
		units = order.units
	if units <= 0 or units > c.budget:
		return "%s takes 1 to %d units at a time." % [c.name, c.budget]
	var lot: Dictionary = sim.state.stock.get(product, {})
	if lot.is_empty() or lot.units < units:
		return "You haven't %d %s on you." % [units, Drugs.name_of(product)]
	var quality: float = lot.quality
	var mult: float = PAY_BASE + PAY_TRUST * c.trust if product == c.fav else 1.0
	if not order.is_empty():
		mult *= ORDER_MULT
	var pay := roundi(Drugs.unit_price(product, quality) * Drugs.mix_price(lot, product) * Recipes.customer_mult(c, product, lot) * units * Districts.price_mult(district, product)
		* Empire.market_mult(sim, product) * Empire.street_mult(sim, district) * Director.price_mult(sim, product, district) * mult)
	var heat_mix := Drugs.mix_heat(lot)
	lot.units -= units
	if lot.units == 0:
		sim.state.stock.erase(product)
	sim._earn("drugs", pay)
	# Never an undercover cop: a regular is a known face. The street still sees a deal now and then.
	if sim._roll(1, 100) <= sim.config.drug_heat_percent:
		var held := 0.7 if Empire.holds(sim, district) else 1.0
		sim._add_heat(roundi(Drugs.PRODUCTS[product].heat * units * Districts.LIST[district].heat * held * heat_mix), district)
	var pleased: bool = quality >= c.min_quality
	var met: bool = not c.regular
	c.regular = true
	c.deals += 1
	c.craving = snappedf(minf(1.0, c.craving + CRAVING_PER_DEAL), 0.01)
	c.trust = clampf(c.trust + (TRUST_GOOD if pleased else TRUST_BAD) + (TRUST_ORDER_MET if not order.is_empty() else 0.0), 0.0, 1.0)
	c.trust = snappedf(c.trust, 0.01)
	if not order.is_empty():
		b.orders.erase(order)
	sim.events.append({ev = "customer_deal", customer = c.id, name = c.name, product = product, product_name = Drugs.name_of(product),
		units = units, pay = pay, order = not order.is_empty(), new_regular = met, pleased = pleased, fav = product == c.fav,
		fav_name = Drugs.name_of(c.fav), trust = c.trust})
	if not _check_lost(sim, b, c, "quality"):
		_check_referral(sim, b, c)
	return ""


func _assign(sim: HustlerSim, b: Dictionary, c: Dictionary, crew_id: int) -> String:
	if not c.regular:
		return "Deal with %s yourself first." % c.name
	if crew_id < 0:
		if c.assigned < 0:
			return "%s buys from you already." % c.name
		c.assigned = -1
		sim.events.append({ev = "customer_unassigned", customer = c.id, name = c.name})
		return ""
	var person := sim.crew_member(crew_id)
	if person.is_empty():
		return "Nobody in the crew by id %d." % crew_id
	if not _still_dealing(sim, crew_id):
		return "%s isn't working a corner." % person.name
	if c.assigned == crew_id:
		return "%s buys from %s already." % [c.name, person.name]
	c.assigned = crew_id
	c.next_order_minute = -1
	var order := order_of(b, c.id)
	if not order.is_empty():
		b.orders.erase(order)
	sim.events.append({ev = "customer_assigned", customer = c.id, name = c.name, crew = crew_id, crew_name = person.name,
		district_name = Districts.name_of(person.corner)})
	return ""


func _place_order(sim: HustlerSim, b: Dictionary, c: Dictionary) -> void:
	var units := sim._roll(maxi(1, ceili(c.budget / 2.0)), c.budget)
	var order := {customer = c.id, product = c.fav, units = units, place = sim._roll(0, 1 << 20),
		due = sim.state.minute + ORDER_MINUTES}
	b.orders.append(order)
	sim.events.append({ev = "customer_order", customer = c.id, name = c.name, product = c.fav, product_name = Drugs.name_of(c.fav),
		units = units, place = order.place, due = order.due, by = Gigs._clock(order.due)})


## Loses `c` when their trust is gone: true when lost.
func _check_lost(sim: HustlerSim, b: Dictionary, c: Dictionary, why: String) -> bool:
	if c.trust >= TRUST_LOST or c.lost:
		return c.lost
	c.lost = true
	c.assigned = -1
	c.next_order_minute = -1
	var order := order_of(b, c.id)
	if not order.is_empty():
		b.orders.erase(order)
	sim.events.append({ev = "customer_lost", customer = c.id, name = c.name, why = why})
	return true


## A trusting regular with enough deals sends a friend from another part of town, once.
func _check_referral(sim: HustlerSim, b: Dictionary, c: Dictionary) -> void:
	if c.referred or c.trust < REFER_TRUST or c.deals < REFER_DEALS:
		return
	var options: Array = b.customers.filter(func(o: Dictionary) -> bool: return not o.known and o.district != c.district)
	if options.is_empty():
		return
	var friend: Dictionary = options[sim._roll(0, options.size() - 1)]
	friend.known = true
	c.referred = true
	sim.events.append({ev = "customer_referral", customer = friend.id, name = friend.name, by_name = c.name,
		district = friend.district, district_name = Districts.name_of(friend.district), fav_name = Drugs.name_of(friend.fav)})


static func _still_dealing(sim: HustlerSim, crew_id: int) -> bool:
	var person := sim.crew_member(crew_id)
	return not person.is_empty() and person.task == "deal"


static func _pick_fav(rng: RandomNumberGenerator, district: String, starter: bool) -> String:
	var ids: Array[String] = []
	var weights := PackedFloat32Array()
	var demand: Dictionary = Districts.LIST[district].get("demand", {})
	for product: String in FAV_WEIGHTS:
		if starter and not product in STARTER_FAVS:
			continue
		ids.append(product)
		weights.append(FAV_WEIGHTS[product] * float(demand.get(product, 1.0)))
	return ids[rng.rand_weighted(weights)]


## `c` as a customer from a save, or {} when it isn't one.
static func _read_customer(c: Variant) -> Dictionary:
	if not (c is Dictionary and c.get("name") is String and c.get("district") in Districts.LIST and c.get("fav") in Drugs.PRODUCTS):
		return {}
	for field: String in ["id", "seed", "min_quality", "budget", "craving", "trust", "deals", "assigned", "next_order_minute"]:
		if not _number(c.get(field)):
			return {}
	for field: String in ["known", "regular", "lost", "referred"]:
		if not c.get(field) is bool:
			return {}
	return {id = int(c.id), seed = int(c.seed), name = String(c.name), district = String(c.district), fav = String(c.fav),
		min_quality = _hundredths(c.min_quality), budget = maxi(1, int(c.budget)),
		craving = _hundredths(c.craving), trust = _hundredths(c.trust), known = c.known,
		regular = c.regular, lost = c.lost, deals = maxi(0, int(c.deals)), referred = c.referred, assigned = int(c.assigned),
		next_order_minute = int(c.next_order_minute)}


static func _number(v: Variant) -> bool:
	return v is int or v is float


## A 0..1 share kept to hundredths, snapped as it was made, so it reads back the same after JSON.
static func _hundredths(v: Variant) -> float:
	return snappedf(clampf(float(v), 0.0, 1.0), 0.01)
