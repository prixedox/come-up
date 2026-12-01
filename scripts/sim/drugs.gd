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
## What the corner shop sells to mix into a lot (one mix a lot). Per unit mixed it costs `cost` of the
## product's list price (dear product takes dear mixing); `stretch` multiplies the units (and the
## quality divides by it), `price` and `heat` multiply what each unit fetches and draws on the street.
const MIXES := {
	"soda": {name = "Baking soda", cost = 0.05, stretch = 1.5, price = 1.0, heat = 1.0,
		brief = "half as much again, weaker"},
	"rush": {name = "Energy drink", cost = 0.22, stretch = 1.0, price = 1.2, heat = 1.0,
		brief = "buyers pay a fifth more for the kick"},
	"syrup": {name = "Cough syrup", cost = 0.04, stretch = 1.0, price = 1.0, heat = 0.6,
		brief = "mellow: deals draw less attention"},
}


## Multiplier on what a unit of `lot` fetches, for its mix.
static func mix_price(lot: Dictionary) -> float:
	return MIXES[lot.mix].price if lot.has("mix") else 1.0


static func mix_heat(lot: Dictionary) -> float:
	return MIXES[lot.mix].heat if lot.has("mix") else 1.0


## What mixing `mix` into `units` of `product` costs.
static func mix_cost(product: String, mix: String, units: int) -> int:
	return maxi(1, roundi(PRODUCTS[product].price * MIXES[mix].cost * units))


static func name_of(product: String) -> String:
	return PRODUCTS[product].name


## What one unit fetches at `quality` (0..1).
static func unit_price(product: String, quality: float) -> int:
	return roundi(PRODUCTS[product].price * (0.5 + quality))
