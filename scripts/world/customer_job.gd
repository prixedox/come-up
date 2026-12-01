class_name CustomerJob
extends WorldJob
## Regular customers in the world (Customers): the next customer of each district waits at its hangout
## (an ExtraPlaces mark) to be met, and a regular who phoned in an order waits beside the package drop
## it named till the order runs out. F by either sends customer_deal with what they want from the
## product in hand. Adds the Customers phone app (regulars, craving, trust, handing them to a corner
## dealer), the live orders as objectives, and the lines its deals read as. Built from the view, so every
## co-op player sees the same people and any of them can serve them.

## ExtraPlaces ids of each district's hangout.
const HANGOUTS := {"old_town": "hangout_old_town", "downtown": "hangout_downtown", "docks": "hangout_docks", "suburbs": "hangout_suburbs"}
## How close (m) the player must stand to a customer to deal.
const REACH := 2.0
## A waiting customer stands this far (m) along the street from their hangout's mark.
const HANGOUT_SIDE := 1.8
## An ordering customer stands this far (m) along the street from the drop, clear of the drop's own F,
## and ORDER_GAP further for each other order at the same drop.
const ORDER_SIDE := 6.5
const ORDER_GAP := 1.5
const CHECK_S := 0.5
const COLOUR_GOOD := Color("7ee08a")

## One per standing customer: {ped: Pedestrian, id: customer id, at: Vector3}.
var _bodies: Array[Dictionary] = []
var _hash := 0
var _check_s := 0.0


func setup(game: Main) -> void:
	super(game)
	name = "CustomerJob"
	Objective.add_source(_objectives)
	# After the phone's own apps, so its tab comes after theirs.
	_add_app.call_deferred()


func _add_app() -> void:
	Phone.add_app("customers", "Customers", _app)


func _process(delta: float) -> void:
	if main == null or main.places == null:
		return
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	var spots := placements(main.view, main.places)
	var h := hash(spots.map(func(s: Dictionary) -> Array: return [s.id, s.seed, s.at]))
	if h != _hash or _bodies.any(func(b: Dictionary) -> bool: return not is_instance_valid(b.ped)):
		_hash = h
		_rebuild(spots)


## Who stands where: [{id, seed, name, at}] for each district's waiting customer and each order.
static func placements(view: Dictionary, places: Places) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var block: Dictionary = view.get("ext", {}).get(Customers.KEY, {})
	if block.is_empty():
		return out
	var by_id := {}
	for c: Dictionary in block.get("customers", []):
		by_id[int(c.id)] = c
	var hangouts: Dictionary = block.get("hangouts", {})
	for district: String in hangouts:
		var id := int(hangouts[district])
		var at := places.extra_at(HANGOUTS.get(district, ""))
		if id < 0 or at == Vector3.ZERO or not by_id.has(id):
			continue
		var c: Dictionary = by_id[id]
		at += CrewBodies._side(at, places) * HANGOUT_SIDE
		out.append({id = id, seed = int(c.seed), name = String(c.name), at = Vector3(at.x, 0, at.z)})
	var at_drop := {}
	for o: Dictionary in block.get("orders", []):
		var at := order_spot(places, int(o.place), int(at_drop.get(_drop_index(places, int(o.place)), 0)))
		if at == Vector3.ZERO:
			continue
		var drop := _drop_index(places, int(o.place))
		at_drop[drop] = int(at_drop.get(drop, 0)) + 1
		out.append({id = int(o.customer), seed = int(o.get("seed", 0)), name = String(o.name), at = at})
	return out


## Where the `slot`-th customer waiting at drop `place` (Customers' order place) stands; ZERO with no drops.
static func order_spot(places: Places, place: int, slot := 0) -> Vector3:
	if places.drops.is_empty():
		return Vector3.ZERO
	var drop: Vector3 = places.drops[_drop_index(places, place)]
	var at := drop + CrewBodies._side(drop, places) * (ORDER_SIDE + ORDER_GAP * slot)
	return Vector3(at.x, 0, at.z)


static func _drop_index(places: Places, place: int) -> int:
	return posmod(place, maxi(1, places.drops.size()))


func _rebuild(spots: Array[Dictionary]) -> void:
	for b: Dictionary in _bodies:
		if is_instance_valid(b.ped):
			b.ped.queue_free()
	_bodies.clear()
	if spots.is_empty():
		return
	# Each body is its own one-node walk graph: held in place, it never walks off.
	var walk := WalkGraph.new()
	for s: Dictionary in spots:
		walk.points.append(Vector2(s.at.x, s.at.z))
		walk.neighbours.append(PackedInt32Array([walk.points.size() - 1]))
	for i in spots.size():
		var s: Dictionary = spots[i]
		var ped := Pedestrian.spawn(walk, i, maxi(1, int(s.seed)))
		ped.name = "Customer_%d" % s.id
		ped.hold = true
		ped.tough = false
		ped.onlooked = main.player
		ped.set_meta("customer", s.id)
		add_child(ped)
		ped.global_position = s.at + Vector3(0, GroundBuilder.KERB_HEIGHT + 0.05, 0)
		ped.face(CrewBodies._yaw_to_street(s.at, main.places))
		CrewBodies._tag(ped, String(s.name))
		_bodies.append({ped = ped, id = s.id, at = s.at})


func spot(at: Vector3) -> String:
	var best := REACH
	var id := -1
	for b: Dictionary in _bodies:
		if not is_instance_valid(b.ped) or (b.ped as Pedestrian).is_dead():
			continue
		var d := Main._flat(at, (b.ped as Pedestrian).global_position)
		if d <= best:
			best = d
			id = b.id
	return "c%d" % id if id >= 0 else ""


func act(spot_id := "") -> void:
	var c := _customer(main.view, spot_id.trim_prefix("c").to_int())
	if c.is_empty():
		return
	var deal := _offer(main.view, c)
	if deal.has("why"):
		main._say(deal.why)
		return
	Net.request_op({op = "customer_deal", customer = c.id, product = deal.product, units = deal.units,
		district = main.district_of(main.player.global_position)})


func prompt(spot_id := "") -> String:
	var c := _customer(main.view, spot_id.trim_prefix("c").to_int())
	if c.is_empty():
		return ""
	var deal := _offer(main.view, c)
	var first := String(c.name).get_slice(" ", 0)
	if deal.has("why"):
		return "%s: %s" % [first, deal.why]
	var what := "%d %s" % [deal.units, Drugs.name_of(deal.product)]
	if deal.order:
		return "F  Hand %s the order: %s (pays extra)" % [first, what]
	return "F  Sell %s %s: a new regular if it's good (wants %s)" % [first, what, Drugs.name_of(c.fav)]


## What a deal with customer `c` would be from the stock in `view`: {product, units, order: bool}, or
## {why} when there's nothing to deal.
static func _offer(view: Dictionary, c: Dictionary) -> Dictionary:
	var stock: Dictionary = view.get("stock", {})
	var order := _order(view, int(c.id))
	if not order.is_empty():
		var have := int(stock.get(order.product, {}).get("units", 0))
		if have < int(order.units):
			return {why = "wants %d %s by %s. You've %d on you." % [order.units, Drugs.name_of(order.product), Main._clock(order.due), have]}
		return {product = order.product, units = int(order.units), order = true}
	if stock.is_empty():
		return {why = "after %s (%d%% quality or better). You've nothing on you." % [Drugs.name_of(c.fav), roundi(c.min_quality * 100)]}
	var product: String = c.fav if stock.has(c.fav) else ""
	if product == "":
		for p: String in stock:
			if product == "" or Drugs.unit_price(p, stock[p].quality) > Drugs.unit_price(product, stock[product].quality):
				product = p
	return {product = product, units = mini(int(c.budget), int(stock[product].units)), order = false}


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	for o: Dictionary in view.get("ext", {}).get(Customers.KEY, {}).get("orders", []):
		lines.append("Order: %s wants %d %s at the drop, by %s." % [o.name, o.units, Drugs.name_of(o.product), Main._clock(o.due)])
	return lines


func event_text(e: Dictionary) -> String:
	if e.get("ev", "") != "customer_deal":
		return ""
	var text := "%s paid $%d for %d %s." % [e.name, e.pay, e.units, e.product_name]
	if e.order:
		text = "Order delivered: %s paid $%d for %d %s, extra for coming." % [e.name, e.pay, e.units, e.product_name]
	elif e.new_regular:
		text += " A new regular: they'll call when they want more (Tab: Customers)."
	if not e.fav:
		text += " Not their %s, so no extra." % e.fav_name
	text += " Good stuff: they trust you more." if e.pleased else " The quality let them down: trust is slipping."
	return text


## The live orders as objectives.
func _objectives(m: Main, view: Dictionary) -> Array:
	var out := []
	var at_drop := {}
	for o: Dictionary in view.get("ext", {}).get(Customers.KEY, {}).get("orders", []):
		var drop := _drop_index(m.places, int(o.place))
		var at := order_spot(m.places, int(o.place), int(at_drop.get(drop, 0)))
		at_drop[drop] = int(at_drop.get(drop, 0)) + 1
		out.append({pos = at, label = "%s: %d %s" % [String(o.name).get_slice(" ", 0), o.units, Drugs.name_of(o.product)],
			kind = "job", due = int(o.due)})
	return out


# --- the Customers app -------------------------------------------------------------------

func _app(view: Dictionary) -> Array:
	var block: Dictionary = view.get("ext", {}).get(Customers.KEY, {})
	var customers: Array = block.get("customers", [])
	var rows: Array = []
	var dealers: Array = view.get("crew", []).filter(func(p: Dictionary) -> bool: return p.task == "deal" and not p.jailed)
	var regulars := customers.filter(func(c: Dictionary) -> bool: return c.regular and not c.lost)
	rows.append({text = "REGULARS (%d)" % regulars.size(), colour = Phone.COLOUR_HEAD})
	if regulars.is_empty():
		rows.append({text = "None yet. Meet the people at the Hangout marks and sell them something good.", colour = Phone.COLOUR_DIM})
	for c: Dictionary in regulars:
		rows.append({text = "%s (%s): %s, %d%%+ quality, up to %d units" % [c.name, Districts.name_of(c.district),
			Drugs.name_of(c.fav), roundi(c.min_quality * 100), c.budget]})
		rows.append({text = "  Craving %s  Trust %s  %d deals" % [_bar(c.craving), _bar(c.trust), c.deals],
			colour = Phone.COLOUR_BAD if c.trust < 0.25 else COLOUR_GOOD if c.trust >= Customers.REFER_TRUST else Phone.COLOUR_TEXT})
		var order := _order(view, int(c.id))
		if not order.is_empty():
			rows.append({text = "  Wants %d %s at the drop by %s" % [order.units, Drugs.name_of(order.product), Main._clock(order.due)],
				colour = Phone.COLOUR_WARN, track = order_spot(main.places, int(order.place))})
		var next := _next_dealer(dealers, int(c.assigned))
		if c.assigned >= 0:
			rows.append({text = "  Buys from %s on the corner" % c.dealer, colour = Phone.COLOUR_DIM,
				button = "Give to %s" % String(next.name).get_slice(" ", 0) if not next.is_empty() else "Take back",
				op = {op = "customer_assign", customer = c.id, crew_id = int(next.id) if not next.is_empty() else -1}})
		elif not dealers.is_empty():
			rows.append({text = "  Hand them to a corner dealer (+%d%% sales)" % roundi(Customers.DEALER_BONUS * 100),
				button = "Assign to dealer", op = {op = "customer_assign", customer = c.id, crew_id = int(next.id)}})
	var waiting := customers.filter(func(c: Dictionary) -> bool: return not c.regular and not c.lost)
	if not waiting.is_empty():
		rows.append({text = "PEOPLE TO MEET", colour = Phone.COLOUR_HEAD})
		var hangouts: Dictionary = block.get("hangouts", {})
		for c: Dictionary in waiting:
			var there := int(hangouts.get(c.district, -1)) == int(c.id)
			var row := {text = "%s, %s: wants %s%s" % [c.name, Districts.name_of(c.district), Drugs.name_of(c.fav),
				"" if there else " (after the one there now)"]}
			var at := main.places.extra_at(HANGOUTS.get(c.district, ""))
			if there and at != Vector3.ZERO:
				row.track = at
			rows.append(row)
	var lost := customers.filter(func(c: Dictionary) -> bool: return c.lost)
	if not lost.is_empty():
		rows.append({text = "LOST: %s" % ", ".join(lost.map(func(c: Dictionary) -> String: return String(c.name))), colour = Phone.COLOUR_DIM})
	return rows


## The dealer after the one with id `current` (the first when none), or {} past the last.
static func _next_dealer(dealers: Array, current: int) -> Dictionary:
	if current < 0:
		return dealers[0] if not dealers.is_empty() else {}
	for i in dealers.size():
		if int(dealers[i].id) == current:
			return dealers[i + 1] if i + 1 < dealers.size() else {}
	return dealers[0] if not dealers.is_empty() else {}


## A 0..1 value as a ten-step bar.
static func _bar(value: float) -> String:
	var full := clampi(roundi(value * 10), 0, 10)
	return "[%s%s]" % ["#".repeat(full), "-".repeat(10 - full)]


static func _customer(view: Dictionary, id: int) -> Dictionary:
	for c: Dictionary in view.get("ext", {}).get(Customers.KEY, {}).get("customers", []):
		if int(c.id) == id:
			return c
	return {}


static func _order(view: Dictionary, id: int) -> Dictionary:
	for o: Dictionary in view.get("ext", {}).get(Customers.KEY, {}).get("orders", []):
		if int(o.customer) == id:
			return o
	return {}
