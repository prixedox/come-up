class_name Drugs
extends RefCounted
## The drug racket's products, as data. All fictional: Moss is grown in the flat, Chalk, Neon and
## Halo are cooked at the bench there. Each sells unit by unit to townspeople at `price` × (0.5 +
## quality), and every deal brings `heat`.
##   grown: from plants (HustlerConfig.grow_*), else cooked from `ingredients` ($) in `cook_minutes`
##   units: what one plant or one cook yields at full quality
##   unlock_cooks: cooks of any product done before this one can be made
##   needs: a Lab upgrade the flat must have to make it; press: made on the print minigame, not the needle

const PRODUCTS := {
	"moss": {name = "Moss", grown = true, units = 10, price = 35, heat = 1, unlock_cooks = 0},
	"chalk": {name = "Chalk", grown = false, units = 20, price = 60, heat = 1, ingredients = 400,
		cook_minutes = 10 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 0},
	"neon": {name = "Neon", grown = false, units = 20, price = 130, heat = 1, ingredients = 900,
		cook_minutes = 15 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 3},
	# The top shelf: dear to cook, slow, hot to sell, and only after a lot of practice.
	"halo": {name = "Halo", grown = false, units = 15, price = 320, heat = 2, ingredients = 2200,
		cook_minutes = 20 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 8},
	# Pressed, not cooked: a big cheap batch off the pill press (Lab), played on the print minigame.
	"tabs": {name = "Tabs", grown = false, units = 30, price = 90, heat = 1, ingredients = 700,
		cook_minutes = 12 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 5, needs = "press", press = true},
}
## Each product's own effect on a buyer before anything is mixed into it (a TRAITS id).
const BASE_TRAIT := {moss = "calm", chalk = "wired", neon = "euphoric", halo = "dreamy"}
## What a lot does to a buyer. A lot carries up to MAX_TRAITS of them; what a unit fetches is multiplied
## by each trait's `price_mult`, against what the plain product's own trait fetches (a plain lot is x1).
const TRAITS := {
	"calm": {name = "Calm", price_mult = 1.0},
	"wired": {name = "Wired", price_mult = 1.05},
	"euphoric": {name = "Euphoric", price_mult = 1.15},
	"edgy": {name = "Edgy", price_mult = 0.9},
	"hungry": {name = "Hungry", price_mult = 1.1},
	"dreamy": {name = "Dreamy", price_mult = 1.25},
	"sharp": {name = "Sharp", price_mult = 1.35},
}
## Most mixes stacked in one lot, and most traits one lot carries.
const MAX_MIXES := 3
const MAX_TRAITS := 4
## Most a lot's traits multiply its price by.
const TRAIT_CAP := 2.2
## What the corner shop sells to mix into a lot: up to MAX_MIXES different ones, stacked in order. Per
## unit mixed it costs `cost` of the product's list price (dear product takes dear mixing); `stretch`
## multiplies the units (and the quality divides by it), `price` and `heat` multiply what each unit
## fetches and draws on the street. Mixed in, it first `turns` the traits the lot has (from -> to), then
## `adds` its own trait ("" for none) when the lot has room for it.
const MIXES := {
	"soda": {name = "Baking soda", cost = 0.05, stretch = 1.5, price = 1.0, heat = 1.0, adds = "", turns = {},
		brief = "half as much again, weaker"},
	"rush": {name = "Energy drink", cost = 0.22, stretch = 1.0, price = 1.2, heat = 1.0, adds = "wired",
		turns = {calm = "edgy"}, brief = "buyers pay a fifth more for the kick; calm turns edgy"},
	"syrup": {name = "Cough syrup", cost = 0.04, stretch = 1.0, price = 1.0, heat = 0.6, adds = "calm",
		turns = {wired = "dreamy"}, brief = "mellow: deals draw less attention; wired turns dreamy"},
	"salt_tabs": {name = "Salt tablets", cost = 0.06, stretch = 1.0, price = 1.0, heat = 1.0, adds = "sharp",
		turns = {dreamy = "edgy"}, brief = "puts an edge on it; dreamy turns edgy"},
	"menthol": {name = "Menthol drops", cost = 0.08, stretch = 1.0, price = 1.0, heat = 1.0, adds = "hungry",
		turns = {euphoric = "sharp"}, brief = "leaves them hungry; euphoric turns sharp"},
	"cocoa": {name = "Cocoa powder", cost = 0.1, stretch = 1.0, price = 1.0, heat = 1.0, adds = "euphoric",
		turns = {edgy = "calm"}, brief = "a warm high; edgy turns calm"},
}


## The mixes in `lot`, in the order they went in. Lots saved before stacking held one `mix`.
static func mixes_of(lot: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if lot.get("mixes") is Array:
		for m: Variant in lot.mixes:
			if m is String and m in MIXES:
				out.append(m)
	elif lot.get("mix", "") is String and lot.get("mix", "") in MIXES:
		out.append(String(lot.mix))
	return out


## The traits that `mixes` (MIXES ids, in order) leave in `product`: its own trait, then each mix's
## turns and adds in turn.
static func traits_for(product: String, mixes: Array) -> Array[String]:
	var out: Array[String] = []
	if BASE_TRAIT.has(product):
		out.append(BASE_TRAIT[product])
	for m: Variant in mixes:
		var spec: Dictionary = MIXES[m]
		for from: String in spec.turns:
			var at := out.find(from)
			if at < 0:
				continue
			if spec.turns[from] in out:
				out.remove_at(at)
			else:
				out[at] = spec.turns[from]
		if spec.adds != "" and not spec.adds in out and out.size() < MAX_TRAITS:
			out.append(spec.adds)
	return out


## The traits `lot` of `product` carries.
static func traits_of(product: String, lot: Dictionary) -> Array[String]:
	return traits_for(product, mixes_of(lot))


## What `lot`'s traits multiply its price by against the plain product, capped at TRAIT_CAP.
static func trait_mult(product: String, lot: Dictionary) -> float:
	if not BASE_TRAIT.has(product):
		return 1.0
	var mult := 1.0
	for t in traits_of(product, lot):
		mult *= TRAITS[t].price_mult
	return minf(TRAIT_CAP, mult / TRAITS[BASE_TRAIT[product]].price_mult)


## Multiplier on what a unit of `lot` (of `product`) fetches, for its mixes and their traits. Without
## the product only the mixes count.
static func mix_price(lot: Dictionary, product := "") -> float:
	var mult := 1.0
	for m in mixes_of(lot):
		mult *= MIXES[m].price
	return mult * trait_mult(product, lot)


static func mix_heat(lot: Dictionary) -> float:
	var mult := 1.0
	for m in mixes_of(lot):
		mult *= MIXES[m].heat
	return mult


## What mixing `mix` into `units` of `product` costs.
static func mix_cost(product: String, mix: String, units: int) -> int:
	return maxi(1, roundi(PRODUCTS[product].price * MIXES[mix].cost * units))


## Why `mix` can't go into `lot`, or "".
static func mix_refusal(lot: Dictionary, mix: String) -> String:
	var mixes := mixes_of(lot)
	if mix in mixes:
		return "That lot has %s in it already." % MIXES[mix].name.to_lower()
	if mixes.size() >= MAX_MIXES:
		return "That lot won't hold together with more than %d mixes." % MAX_MIXES
	return ""


## Mixes `mix` into the whole of `lot` (of `product`): stretched, its quality thinned, its traits worked
## out again. The caller has checked mix_refusal and taken the money.
static func add_mix(product: String, lot: Dictionary, mix: String) -> void:
	var mixes := mixes_of(lot)
	var units := maxi(1, roundi(lot.units * MIXES[mix].stretch))
	lot.quality = lot.quality * lot.units / units
	lot.units = units
	mixes.append(mix)
	lot.erase("mix")
	lot.mixes = mixes
	lot.traits = traits_for(product, mixes)


## Turns `lot` back into plain product (a fresh batch dilutes the mixes away).
static func clear_mix(lot: Dictionary) -> void:
	lot.erase("mix")
	lot.erase("mixes")
	lot.erase("traits")


## Copies the mixes of saved lot `saved` into the checked lot `lot` (of `product`), dropping unknown,
## repeated or extra ones; an old single `mix` becomes a stack of one. The traits are worked out again.
static func read_lot(saved: Dictionary, lot: Dictionary, product: String) -> void:
	var mixes: Array[String] = []
	for m in mixes_of(saved):
		if not m in mixes and mixes.size() < MAX_MIXES:
			mixes.append(m)
	if not mixes.is_empty():
		lot.mixes = mixes
		lot.traits = traits_for(product, mixes)


## The part of stack `mixes` still to go into `lot`: all of it for a plain lot, the rest when the lot
## holds the start of it already. Empty when the lot holds anything else, or the whole stack.
static func stack_left(lot: Dictionary, mixes: Array) -> Array:
	var done := mixes_of(lot)
	if done.size() >= mixes.size():
		return []
	for i in done.size():
		if str(mixes[i]) != done[i]:
			return []
	return mixes.slice(done.size())


## What mixing each of `mixes` in turn into `lot` (of `product`) costs: each mix is paid on the units
## the ones before it left.
static func stack_cost(product: String, lot: Dictionary, mixes: Array) -> int:
	var units: int = lot.units
	var cost := 0
	for m: Variant in mixes:
		cost += mix_cost(product, m, units)
		units = maxi(1, roundi(units * MIXES[m].stretch))
	return cost


## "cough syrup + salt tablets" for a stack of MIXES ids, "plain" for none.
static func stack_text(mixes: Array) -> String:
	if mixes.is_empty():
		return "plain"
	return " + ".join(mixes.map(func(m: String) -> String: return String(MIXES[m].name).to_lower()))


## "Dreamy, Calm" for a list of TRAITS ids.
static func traits_text(traits: Array) -> String:
	return ", ".join(traits.map(func(t: String) -> String: return String(TRAITS[t].name)))


static func name_of(product: String) -> String:
	return PRODUCTS[product].name


## What one unit fetches at `quality` (0..1).
static func unit_price(product: String, quality: float) -> int:
	return roundi(PRODUCTS[product].price * (0.5 + quality))
