class_name Recipes
extends SimModule
## The drug market's memory (plans/18-full-game-pass.md, drug-market): the crew's named recipes (a
## product and the stack of corner-shop mixes that makes it) and how flooded each part of town is with
## each product. State in block "recipes":
##   recipes: [{name: String, product: Drugs.PRODUCTS id, mixes: [Drugs.MIXES ids, 1..3]}], oldest first
##   sat: {district: {product: float 0..MAX_SAT}}: saturation; a unit there fetches x max(SAT_FLOOR, 1 - sat)
## Ops: name_recipe {product, name} saves the stack of the lot in hand under a name; mix_recipe
## {recipe} mixes a saved recipe's stack (what's left of it) into the lot of its product in one go.
## Every unit sold by hand (HustlerSim.sell_drug) or by a corner dealer (HustlerSim._corner_sale) goes
## through sale_mult, which prices the saturation and adds to it.

const KEY := "recipes"
## Saturation a unit sold adds in its district, what a day takes off, its ceiling, and the lowest
## share of the price a flooded street still pays.
const PER_UNIT := 0.015
const RECOVER_PER_DAY := 0.12
const MAX_SAT := 0.6
const SAT_FLOOR := 0.6
## Most recipes kept: naming one more forgets the oldest.
const MAX_RECIPES := 8
const MAX_NAME := 24
## A regular customer paying for a lot carrying their favourite trait pays this much more.
const FAVOURITE_MULT := 1.15
## The words a suggested recipe name is made of (see suggest_name).
const NAME_FIRST := ["Blue", "Velvet", "Static", "Copper", "Paper", "Midnight", "Glass", "Tin", "Lucky", "Quiet",
	"Hollow", "Neon", "Salt", "Sugar", "Rusty", "Silver"]
const NAME_LAST := ["Kite", "Hymn", "Lantern", "Comet", "Fox", "Ribbon", "Anchor", "Whistle", "Moth", "Harbour",
	"Engine", "Orchard", "Thimble", "Signal", "Ferry", "Static"]


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {recipes = [], sat = {}}


func read(d: Dictionary) -> bool:
	if not (d.get("recipes", []) is Array and d.get("sat", {}) is Dictionary):
		return false
	var recipes := []
	for r: Variant in d.get("recipes", []):
		if not (r is Dictionary and r.get("name") is String and r.get("product") is String and r.product in Drugs.PRODUCTS
				and r.get("mixes") is Array):
			continue
		var name := String(r.name).strip_edges().left(MAX_NAME)
		var mixes := _clean_mixes(r.mixes)
		if name != "" and not mixes.is_empty() and recipes.size() < MAX_RECIPES:
			recipes.append({name = name, product = String(r.product), mixes = mixes})
	var sat := {}
	for district: Variant in d.get("sat", {}):
		var by: Variant = d.sat[district]
		if not (district is String and district in Districts.LIST and by is Dictionary):
			continue
		sat[district] = {}
		for product: Variant in by:
			var v: Variant = by[product]
			if product is String and product in Drugs.PRODUCTS and (v is float or v is int):
				sat[district][product] = clampf(float(v), 0.0, MAX_SAT)
	d.recipes = recipes
	d.sat = sat
	return true


func ops() -> Array[String]:
	return ["name_recipe", "mix_recipe"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	match name:
		"name_recipe":
			return _name_recipe(sim, str(op.get("product", "")), str(op.get("name", "")))
		"mix_recipe":
			return _mix_recipe(sim, str(op.get("recipe", "")))
	return "nobody answers %s" % name


func new_day(sim: HustlerSim) -> void:
	var sat: Dictionary = SimModule.data(sim, KEY).sat
	for district: String in sat.keys():
		var by: Dictionary = sat[district]
		for product: String in by.keys():
			by[product] = by[product] - RECOVER_PER_DAY
			if by[product] <= 0.0:
				by.erase(product)
		if by.is_empty():
			sat.erase(district)


## The recipes, the saturation, and `mult`: {district: {product: what a unit fetches there against its
## street price}}, every market effect and the saturation in (Drugs.unit_price x Drugs.mix_price x
## mult is what a unit sells for there right now).
func view(sim: HustlerSim) -> Dictionary:
	var block := SimModule.data(sim, KEY)
	var mult := {}
	for district: String in Districts.LIST:
		mult[district] = {}
		for product: String in Drugs.PRODUCTS:
			mult[district][product] = snappedf(Districts.price_mult(district, product) * Empire.market_mult(sim, product)
				* Empire.street_mult(sim, district) * Director.price_mult(sim, product, district) * sat_mult(sim, district, product), 0.001)
	return {recipes = block.recipes.duplicate(true), sat = block.sat.duplicate(true), mult = mult}


## What saturation leaves of `product`'s price in `district`: x max(SAT_FLOOR, 1 - saturation).
static func sat_mult(sim: HustlerSim, district: String, product: String) -> float:
	var by: Dictionary = SimModule.data(sim, KEY).sat.get(district, {})
	return maxf(SAT_FLOOR, 1.0 - float(by.get(product, 0.0)))


## The price multiplier of a sale of `units` of `product` in `district` (its saturation now), and the
## sale saturates that street by PER_UNIT a unit. The one call the sales make.
static func sale_mult(sim: HustlerSim, district: String, product: String, units: int) -> float:
	if not (district in Districts.LIST and product in Drugs.PRODUCTS):
		return 1.0
	var mult := sat_mult(sim, district, product)
	var sat: Dictionary = SimModule.data(sim, KEY).sat
	if not sat.has(district):
		sat[district] = {}
	sat[district][product] = minf(MAX_SAT, float(sat[district].get(product, 0.0)) + PER_UNIT * maxi(units, 0))
	return mult


## The trait regular `customer` craves: their own `trait` when they have one, else one picked from
## their seed (so it stays the same for them).
static func favourite_trait(customer: Dictionary) -> String:
	if customer.get("trait") is String and customer.trait in Drugs.TRAITS:
		return customer.trait
	var seed := int(customer.get("seed", hash(str(customer.get("id", "")))))
	return Drugs.TRAITS.keys()[posmod(seed, Drugs.TRAITS.size())]


## A trait for a new customer, from `seed`: for the Customers module to store as their `trait`.
static func pick_trait(seed: int) -> String:
	return favourite_trait({seed = seed})


## What `customer` pays for a unit of `lot` (of `product`) against the street: FAVOURITE_MULT when the
## lot carries their favourite trait, else 1. Only while the Customers module is in the game.
static func customer_mult(customer: Dictionary, product: String, lot: Dictionary) -> float:
	if SimModules.by_key("customers") == null:
		return 1.0
	return FAVOURITE_MULT if favourite_trait(customer) in Drugs.traits_of(product, lot) else 1.0


## A name for stack `mixes` of `product`, the same every time for the same stack.
static func suggest_name(product: String, mixes: Array) -> String:
	var h := hash(product + ":" + ",".join(mixes))
	return "%s %s" % [NAME_FIRST[posmod(h, NAME_FIRST.size())], NAME_LAST[posmod(h / NAME_FIRST.size(), NAME_LAST.size())]]


## The saved recipe called `name`, or {}.
static func find(sim: HustlerSim, name: String) -> Dictionary:
	for r: Dictionary in SimModule.data(sim, KEY).recipes:
		if r.name == name:
			return r
	return {}


func _name_recipe(sim: HustlerSim, product: String, name: String) -> String:
	if not product in Drugs.PRODUCTS:
		return "Nothing by that name."
	var lot: Dictionary = sim.state.stock.get(product, {})
	var mixes := Drugs.mixes_of(lot)
	if mixes.is_empty():
		return "Mix something into your %s first: a recipe is a stack of mixes." % Drugs.name_of(product)
	name = name.strip_edges().left(MAX_NAME)
	if name == "":
		name = suggest_name(product, mixes)
	var stack: Array = []
	stack.append_array(mixes)
	var recipes: Array = SimModule.data(sim, KEY).recipes
	# One recipe a name, and one name a stack: naming it again renames it.
	for r: Dictionary in recipes.duplicate():
		if r.name == name or (r.product == product and Drugs.stack_text(r.mixes) == Drugs.stack_text(stack)):
			recipes.erase(r)
	recipes.append({name = name, product = product, mixes = stack})
	while recipes.size() > MAX_RECIPES:
		recipes.pop_front()
	var traits := Drugs.traits_of(product, lot)
	sim.events.append({ev = "recipe_named", name = name, product_name = Drugs.name_of(product),
		mixes_text = Drugs.stack_text(mixes), traits_text = Drugs.traits_text(traits)})
	return ""


func _mix_recipe(sim: HustlerSim, name: String) -> String:
	var r := find(sim, name)
	if r.is_empty():
		return "No recipe called %s." % name
	var product: String = r.product
	var lot: Dictionary = sim.state.stock.get(product, {})
	if lot.is_empty():
		return "%s takes %s: you've none on you." % [r.name, Drugs.name_of(product)]
	var left := Drugs.stack_left(lot, r.mixes)
	if left.is_empty():
		if Drugs.stack_text(Drugs.mixes_of(lot)) == Drugs.stack_text(r.mixes):
			return "Your %s is %s already." % [Drugs.name_of(product), r.name]
		return "Your %s is mixed already, and not to %s." % [Drugs.name_of(product), r.name]
	var cost := Drugs.stack_cost(product, lot, left)
	if not sim._try_pay(cost):
		return "%s for %d units is $%d." % [r.name, lot.units, cost]
	for m: String in left:
		Drugs.add_mix(product, lot, m)
	sim.events.append({ev = "recipe_mixed", name = r.name, product_name = Drugs.name_of(product), units = lot.units, cost = cost,
		traits_text = Drugs.traits_text(Drugs.traits_of(product, lot))})
	return ""


## `mixes` from a save as known MIXES ids, each once, at most Drugs.MAX_MIXES.
static func _clean_mixes(mixes: Array) -> Array:
	var out := []
	for m: Variant in mixes:
		if m is String and m in Drugs.MIXES and not m in out and out.size() < Drugs.MAX_MIXES:
			out.append(String(m))
	return out
