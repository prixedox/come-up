class_name Drugs
extends RefCounted
## The drug racket's products, as data. All fictional: Moss is grown in the flat, Chalk, Neon and
## Halo are cooked at the bench there. Each sells unit by unit to townspeople at `price` × (0.5 +
## quality), and every deal brings `heat`.
##   grown: from plants (HustlerConfig.grow_*), else cooked from `ingredients` ($) in `cook_minutes`
##   units: what one plant or one cook yields at full quality
##   unlock_cooks: cooks of any product done before this one can be made

const PRODUCTS := {
	"moss": {name = "Moss", grown = true, units = 10, price = 35, heat = 1, unlock_cooks = 0},
	"chalk": {name = "Chalk", grown = false, units = 20, price = 60, heat = 1, ingredients = 400,
		cook_minutes = 10 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 0},
	"neon": {name = "Neon", grown = false, units = 20, price = 130, heat = 1, ingredients = 900,
		cook_minutes = 15 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 3},
	# The top shelf: dear to cook, slow, hot to sell, and only after a lot of practice.
	"halo": {name = "Halo", grown = false, units = 15, price = 260, heat = 2, ingredients = 2200,
		cook_minutes = 20 * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE, unlock_cooks = 8},
}


static func name_of(product: String) -> String:
	return PRODUCTS[product].name


## What one unit fetches at `quality` (0..1).
static func unit_price(product: String, quality: float) -> int:
	return roundi(PRODUCTS[product].price * (0.5 + quality))
