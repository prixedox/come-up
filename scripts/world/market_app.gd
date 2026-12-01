class_name MarketApp
extends RefCounted
## The drug market as players see it (plans/18-full-game-pass.md, drug-market): the phone's Market app
## (street prices per part of town and product, saturation in, the lots in hand with their mixes and
## traits, the saved recipes and a guide to the shop) and the corner shop's counter, where G goes through
## the mixes and then the saved recipes and F mixes the one shown. Works from the view (its ext.recipes
## block is Recipes.view), so guests use it too; every change goes through Net.request_op.

## Saturation shown as flooded from this much (a tenth off the price).
const FLOODED := 0.1


## The corner shop's counter: every mix, then every saved recipe, as {kind: "mix" | "recipe", id}.
static func shop_options(view: Dictionary) -> Array:
	var out := []
	for id: String in Drugs.MIXES:
		out.append({kind = "mix", id = id})
	for r: Dictionary in _recipes(view):
		out.append({kind = "recipe", id = r.name, recipe = r})
	return out


## The option shown at the counter, `index` wrapped around.
static func shop_option(view: Dictionary, index: int) -> Dictionary:
	var options := shop_options(view)
	return options[posmod(index, options.size())]


## The lot in hand that mix `mix` goes into: the one worth most a unit that can still take it, or "".
static func lot_for_mix(view: Dictionary, mix: String) -> String:
	var stock: Dictionary = view.get("stock", {})
	var best := ""
	for product: String in stock:
		if Drugs.mix_refusal(stock[product], mix) != "":
			continue
		if best == "" or _worth(product, stock[product]) > _worth(best, stock[best]):
			best = product
	return best


## F at the counter: {op} to send, or {say} when the shown option can't be mixed.
static func shop_act(view: Dictionary, index: int) -> Dictionary:
	var option := shop_option(view, index)
	var stock: Dictionary = view.get("stock", {})
	if option.kind == "mix":
		var product := lot_for_mix(view, option.id)
		if product == "":
			return {say = "Corner shop: none of your lots takes %s (one of each, %d at most)." % [
				String(Drugs.MIXES[option.id].name).to_lower(), Drugs.MAX_MIXES]}
		return {op = {op = "mix_drug", product = product, mix = option.id}}
	var r: Dictionary = option.recipe
	if not stock.has(r.product):
		return {say = "%s takes %s: you've none on you." % [r.name, Drugs.name_of(r.product)]}
	if Drugs.stack_left(stock[r.product], r.mixes).is_empty():
		return {say = "Your %s is mixed already, and not to %s." % [Drugs.name_of(r.product), r.name]}
	return {op = {op = "mix_recipe", recipe = r.name}}


## The counter's prompt for the option shown.
static func shop_prompt(view: Dictionary, index: int) -> String:
	var option := shop_option(view, index)
	var stock: Dictionary = view.get("stock", {})
	if option.kind == "mix":
		var mix: Dictionary = Drugs.MIXES[option.id]
		var product := lot_for_mix(view, option.id)
		if product == "":
			return "Corner shop: %s won't go into anything on you   G  Something else" % String(mix.name).to_lower()
		var after := Drugs.mixes_of(stock[product])
		after.append(option.id)
		return "F  Mix %s into your %s ($%d: %s, leaves it %s)   G  Something else" % [String(mix.name).to_lower(),
			Drugs.name_of(product), Drugs.mix_cost(product, option.id, int(stock[product].units)), mix.brief,
			Drugs.traits_text(Drugs.traits_for(product, after))]
	var r: Dictionary = option.recipe
	var lot: Dictionary = stock.get(r.product, {})
	var left: Array = Drugs.stack_left(lot, r.mixes) if not lot.is_empty() else []
	if left.is_empty():
		return "Recipe %s (%s: %s): no lot on you for it   G  Something else" % [r.name, Drugs.name_of(r.product), Drugs.stack_text(r.mixes)]
	return "F  Mix %s into your %s ($%d: %s, leaves it %s)   G  Something else" % [r.name, Drugs.name_of(r.product),
		Drugs.stack_cost(r.product, lot, left), Drugs.stack_text(left), Drugs.traits_text(Drugs.traits_for(r.product, r.mixes))]


## What G at the counter says about the option shown.
static func shop_line(view: Dictionary, index: int) -> String:
	var option := shop_option(view, index)
	if option.kind == "mix":
		var mix: Dictionary = Drugs.MIXES[option.id]
		return "Corner shop: %s, %d%% of the product's price a unit: %s. %s F: mix. G: next." % [mix.name,
			roundi(mix.cost * 100), mix.brief, _mix_effect(option.id)]
	var r: Dictionary = option.recipe
	return "Your recipe %s: %s with %s, %s. F: mix it in one go. G: next." % [r.name, Drugs.name_of(r.product),
		Drugs.stack_text(r.mixes), Drugs.traits_text(Drugs.traits_for(r.product, r.mixes))]


## The phone's Market app. `here` is the district the player stands in ("" for none): its line is lit.
static func rows(view: Dictionary, here := "") -> Array:
	var block: Dictionary = view.get("ext", {}).get(Recipes.KEY, {})
	var mult: Dictionary = block.get("mult", {})
	var sat: Dictionary = block.get("sat", {})
	var rows_out: Array = [{text = "STREET PRICES (a plain unit at full quality)", colour = Phone.COLOUR_HEAD}]
	for district: String in Districts.LIST:
		var prices := []
		for product: String in Drugs.PRODUCTS:
			var m := float(mult.get(district, {}).get(product, Districts.price_mult(district, product)))
			var flooded := "*" if float(sat.get(district, {}).get(product, 0.0)) >= FLOODED else ""
			prices.append("%s $%d%s" % [Drugs.name_of(product), roundi(Drugs.unit_price(product, 1.0) * m), flooded])
		var mark := "> " if district == here else ""
		rows_out.append({text = "%s%s: %s" % [mark, Districts.name_of(district), "  ".join(prices)],
			colour = Phone.COLOUR_TEXT if district == here else Phone.COLOUR_DIM if here != "" else Phone.COLOUR_TEXT})
	var floods := []
	for district: String in sat:
		for product: String in sat[district]:
			if float(sat[district][product]) >= FLOODED and district in Districts.LIST and product in Drugs.PRODUCTS:
				floods.append("%s in %s -%d%%" % [Drugs.name_of(product), Districts.name_of(district),
					roundi((1.0 - maxf(Recipes.SAT_FLOOR, 1.0 - float(sat[district][product]))) * 100)])
	if not floods.is_empty():
		rows_out.append({text = "* Flooded (eases %d%% a day): %s" % [roundi(Recipes.RECOVER_PER_DAY * 100), ", ".join(floods)],
			colour = Phone.COLOUR_WARN})
	rows_out.append_array(_lot_rows(view, mult))
	rows_out.append_array(_recipe_rows(view))
	rows_out.append({text = "THE CORNER SHOP (G there: next, F: mix; %d mixes a lot at most)" % Drugs.MAX_MIXES, colour = Phone.COLOUR_HEAD})
	for id: String in Drugs.MIXES:
		rows_out.append({text = "%s, %d%%: %s" % [Drugs.MIXES[id].name, roundi(Drugs.MIXES[id].cost * 100), _mix_effect(id)],
			colour = Phone.COLOUR_DIM})
	var traits := []
	for t: String in Drugs.TRAITS:
		traits.append("%s x%.2f" % [Drugs.TRAITS[t].name, Drugs.TRAITS[t].price_mult])
	rows_out.append({text = "Traits: " + ", ".join(traits), colour = Phone.COLOUR_DIM})
	return rows_out


## One row (and a Save button for a mixed lot not saved yet) per lot in hand, with where it sells best.
static func _lot_rows(view: Dictionary, mult: Dictionary) -> Array:
	var stock: Dictionary = view.get("stock", {})
	if stock.is_empty():
		return []
	var out: Array = [{text = "ON YOU", colour = Phone.COLOUR_HEAD}]
	var saved := _recipes(view).map(func(r: Dictionary) -> String: return r.product + ":" + Drugs.stack_text(r.mixes))
	for product: String in stock:
		var lot: Dictionary = stock[product]
		var mixes := Drugs.mixes_of(lot)
		var best := ""
		for district: String in Districts.LIST:
			if best == "" or float(mult.get(district, {}).get(product, 0.0)) > float(mult.get(best, {}).get(product, 0.0)):
				best = district
		var unit := roundi(_worth(product, lot) * float(mult.get(best, {}).get(product, 1.0)))
		out.append({text = "%d %s (%d%%), %s: %s, x%.2f. Best now: %s, $%d a unit" % [int(lot.units), Drugs.name_of(product),
			roundi(float(lot.quality) * 100), Drugs.stack_text(mixes), Drugs.traits_text(Drugs.traits_of(product, lot)),
			Drugs.mix_price(lot, product), Districts.name_of(best), unit]})
		if not mixes.is_empty() and not (product + ":" + Drugs.stack_text(mixes)) in saved:
			var name := Recipes.suggest_name(product, mixes)
			out.append({text = "  Keep this stack as the recipe \"%s\"." % name, button = "Save recipe",
				op = {op = "name_recipe", product = product, name = name}, colour = Phone.COLOUR_WARN})
	return out


static func _recipe_rows(view: Dictionary) -> Array:
	var recipes := _recipes(view)
	if recipes.is_empty():
		return []
	var out: Array = [{text = "RECIPES (mix one at the corner shop in one go)", colour = Phone.COLOUR_HEAD}]
	for r: Dictionary in recipes:
		var lot := {mixes = r.mixes}
		out.append({text = "%s: %s with %s: %s, x%.2f" % [r.name, Drugs.name_of(r.product), Drugs.stack_text(r.mixes),
			Drugs.traits_text(Drugs.traits_for(r.product, r.mixes)), Drugs.mix_price(lot, r.product)]})
	return out


## "adds Sharp; Dreamy turns Edgy" for mix `id`.
static func _mix_effect(id: String) -> String:
	var mix: Dictionary = Drugs.MIXES[id]
	var parts := []
	if mix.adds != "":
		parts.append("adds %s" % Drugs.TRAITS[mix.adds].name)
	for from: String in mix.turns:
		parts.append("%s turns %s" % [Drugs.TRAITS[from].name, Drugs.TRAITS[mix.turns[from]].name])
	if mix.stretch != 1.0:
		parts.append("x%.1f units" % mix.stretch)
	return "; ".join(parts) + "." if not parts.is_empty() else "no change to how it hits."


## The saved recipes in the view, each checked.
static func _recipes(view: Dictionary) -> Array:
	var out := []
	for r: Variant in view.get("ext", {}).get(Recipes.KEY, {}).get("recipes", []):
		if r is Dictionary and r.get("product") in Drugs.PRODUCTS and r.get("mixes") is Array and r.get("name") is String:
			out.append(r)
	return out


## What a unit of `lot` of `product` fetches against the street, before where it's sold.
static func _worth(product: String, lot: Dictionary) -> float:
	return Drugs.unit_price(product, float(lot.quality)) * Drugs.mix_price(lot, product)
