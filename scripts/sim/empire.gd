class_name Empire
extends RefCounted
## The Boss layer's rules (milestone 15, plans/15-boss.md): territory, rivals, lieutenants, politics and
## the director, kept out of HustlerSim but run on its state, rolls and events. Everything here starts
## once the Hustler layer is won.
## state.territory: {district id: {crew: 0..100, rival: 0..100, lieutenant: crew id or -1}}
## state.rivals: {rival id: {anger: 0..100, truce_until: day}}; their offers of peace are RivalMoves'.
## state.officials: {official id: paid until day}
## state.market: {product: {mult: float, until: day}}

## state.raid: {rival, target: "flat" or "garage", due: minute} while a rival's men are on their way.

## A raid comes within this many minutes of the morning it's sent; beaten, it calms the rival and pays what the
## raiders carried.
const RAID_MINUTES := 240
const RAID_BEATEN_CALM := 20
const RAID_POCKETS := Vector2i(200, 700)
## On a rival's held ground their own dealers undercut the crew's (this share of the price), and every
## deal there angers them a little.
const RIVAL_GROUND_PRICE := 0.85
const RIVAL_GROUND_ANGER := 1
## Control at which the crew holds a district.
const HOLD := 60
const RIVALS := {
	"varga": {name = "the Varga family", home = "docks", front = "the Varga bar"},
	"kings": {name = "the Kings", home = "downtown", front = "the Kings' club office"},
}
## Who contests each district, and how strong they start there.
const DISTRICTS := {
	"old_town": {rival = "varga", start = 25, protection = 300},
	"downtown": {rival = "kings", start = 75, protection = 900},
	"docks": {rival = "varga", start = 75, protection = 500},
	"suburbs": {rival = "kings", start = 30, protection = 600},
}
## Bought by the week with clean money at City Hall.
const OFFICIALS := {
	"captain": {name = "the police captain", price = 1500, brief = "heat falls faster"},
	"councillor": {name = "a councillor", price = 2500, brief = "protection pays half again"},
	"judge": {name = "a judge", price = 2000, brief = "bail is free"},
}
## Crew control lost a day in a district nobody of ours leads; what a shakedown moves; a unit sold.
const DECAY := 2
const SHAKEDOWN := 15
const PER_UNIT := 0.5
const RIVAL_EXPAND := 6
const LIEUTENANT_PAY := 1.25
const COUNCILLOR_PAY := 1.5
const CAPTAIN_HEAT := 5
const TRUCE_PRICE := 2000
const TRUCE_DAYS := 7
## A lieutenant's chance a night to sell their district, in percent, at greed 1 and loyalty 0.
const BETRAY_PERCENT := 6
const LIEUTENANT_LOYALTY := 0.6
const LIEUTENANT_DAYS := 10


static func fresh_territory() -> Dictionary:
	var out := {}
	for id: String in DISTRICTS:
		out[id] = {crew = 0, rival = DISTRICTS[id].start, lieutenant = -1}
	return out


static func holds(sim: HustlerSim, district: String) -> bool:
	return sim.state.territory.get(district, {crew = 0}).crew >= HOLD


## Whether a rival holds `district` (only once the Boss layer has started).
static func rival_holds(sim: HustlerSim, district: String) -> bool:
	return sim.state.layer_won and sim.state.territory.get(district, {rival = 0}).rival >= HOLD


static func bought(sim: HustlerSim, official: String) -> bool:
	return sim.state.officials.get(official, -1) >= sim.state.day()


## Moves `amount` of control in `district` to the crew, out of the rival's first.
static func gain(sim: HustlerSim, district: String, amount: float) -> void:
	if not sim.state.layer_won or not district in DISTRICTS:
		return
	var t: Dictionary = sim.state.territory[district]
	var before := holds(sim, district)
	var taken := mini(t.rival, ceili(amount))
	t.rival -= taken
	t.crew = mini(100 - t.rival, t.crew + ceili(amount))
	if holds(sim, district) and not before:
		sim.events.append({ev = "district_taken", district = district})


## An applied request: work done in a district wins it over.
static func on_op(sim: HustlerSim, op: Dictionary) -> void:
	if op.get("op") == "sell_drug":
		var district: String = op.get("district", "old_town")
		if rival_holds(sim, district):
			var r: Dictionary = sim.state.rivals[DISTRICTS[district].rival]
			r.anger = mini(100, r.anger + RIVAL_GROUND_ANGER)
		gain(sim, district, PER_UNIT * int(op.get("units", 1)))


## The street price's share in `district`: undercut where a rival holds it.
static func street_mult(sim: HustlerSim, district: String) -> float:
	return RIVAL_GROUND_PRICE if rival_holds(sim, district) else 1.0


## A gun on a rival front's manager: their cash, their ground, their anger.
static func shakedown(sim: HustlerSim, rival: String) -> String:
	if not sim.state.layer_won:
		return "Nobody knows you yet. Pay off the shark first."
	if not rival in RIVALS:
		return "No such crew."
	var take := sim._roll(400, 1200)
	sim._earn("territory", take)
	var home: String = RIVALS[rival].home
	gain(sim, home, SHAKEDOWN)
	var r: Dictionary = sim.state.rivals[rival]
	r.anger = mini(100, r.anger + 25)
	r.truce_until = -1
	sim._add_heat(10)
	sim.events.append({ev = "shaken_down", rival = rival, take = take})
	return ""


## Pays a rival for a week of peace.
static func truce(sim: HustlerSim, rival: String) -> String:
	if not rival in RIVALS:
		return "No such crew."
	if not sim._try_pay(TRUCE_PRICE):
		return "%s want $%d for a week's peace." % [RIVALS[rival].name.capitalize(), TRUCE_PRICE]
	sim.state.rivals[rival] = {anger = 0, truce_until = sim.state.day() + TRUCE_DAYS}
	return ""


## Puts crew member `id` in charge of held district `district`.
static func appoint(sim: HustlerSim, id: int, district: String) -> String:
	var person := sim.crew_member(id)
	if person.is_empty():
		return "Nobody of yours by that id."
	if not holds(sim, district):
		return "You don't hold %s: take it first." % Districts.name_of(district)
	if person.loyalty < LIEUTENANT_LOYALTY or person.days < LIEUTENANT_DAYS:
		return "%s isn't ready: loyal enough (%d/10) and %d days in, needs %d/10 and %d." % [person.name,
			roundi(person.loyalty * 10), person.days, roundi(LIEUTENANT_LOYALTY * 10), LIEUTENANT_DAYS]
	for d: String in sim.state.territory:
		if sim.state.territory[d].lieutenant == id:
			sim.state.territory[d].lieutenant = -1
	sim.state.territory[district].lieutenant = id
	person.task = ""
	return ""


## Buys `official` for a week with clean money.
static func bribe(sim: HustlerSim, official: String) -> String:
	if not official in OFFICIALS:
		return "Nobody at City Hall by that title."
	var price: int = OFFICIALS[official].price
	if sim.state.clean_cash < price:
		return "%s wants $%d clean a week." % [OFFICIALS[official].name.capitalize(), price]
	sim.state.clean_cash -= price
	sim.state.officials[official] = maxi(sim.state.officials.get(official, -1), sim.state.day()) + HustlerConfig.DAYS_PER_WEEK
	return ""


## The night's turn: protection, decay, lieutenants, rivals, the director.
static func new_day(sim: HustlerSim) -> void:
	if not sim.state.layer_won:
		return
	for district: String in DISTRICTS:
		var t: Dictionary = sim.state.territory[district]
		if t.lieutenant >= 0 and sim.crew_member(t.lieutenant).is_empty():
			t.lieutenant = -1
		if holds(sim, district):
			var pay: float = DISTRICTS[district].protection
			if t.lieutenant >= 0:
				pay *= LIEUTENANT_PAY
			if bought(sim, "councillor"):
				pay *= COUNCILLOR_PAY
			sim._earn("territory", roundi(pay))
			sim.events.append({ev = "protection", district = district, amount = roundi(pay)})
		if t.lieutenant < 0:
			t.crew = maxi(0, t.crew - DECAY)
		else:
			_lieutenant_night(sim, district, t)
	if bought(sim, "captain"):
		sim.state.heat = maxi(0, sim.state.heat - CAPTAIN_HEAT)
	for rival: String in RIVALS:
		_rival_turn(sim, rival)
	_director(sim)


static func _lieutenant_night(sim: HustlerSim, district: String, t: Dictionary) -> void:
	var person := sim.crew_member(t.lieutenant)
	var chance: float = person.greed * (1.0 - person.loyalty) * BETRAY_PERCENT
	if sim._roll(1, 1000) > roundi(chance * 10):
		return
	var rival: String = DISTRICTS[district].rival
	var moved := mini(t.crew, 40)
	t.crew -= moved
	t.rival = mini(100 - t.crew, t.rival + moved)
	t.lieutenant = -1
	sim.state.crew.erase(person)
	sim.events.append({ev = "betrayed", crew = person.name, district = district, rival = rival})


## Each rival, once a day: sue for peace when beaten back everywhere (RivalMoves), hit the crew when
## angry, else push: into held ground nobody of ours runs when sore, or into its weakest-held district.
static func _rival_turn(sim: HustlerSim, rival: String) -> void:
	var r: Dictionary = sim.state.rivals[rival]
	if r.truce_until >= sim.state.day():
		return
	if RivalMoves.offer_truce(sim, rival):
		return
	if r.anger >= 50 and sim._roll(1, 100) <= r.anger:
		r.anger = maxi(0, r.anger - 30)
		_hit(sim, rival)
		return
	r.anger = maxi(0, r.anger - 5)
	var held := RivalMoves.push_target(sim, rival)
	if held != "":
		RivalMoves.push(sim, rival, held)
		return
	var target := ""
	for district: String in DISTRICTS:
		if DISTRICTS[district].rival != rival:
			continue
		if target == "" or sim.state.territory[district].rival < sim.state.territory[target].rival:
			target = district
	var t: Dictionary = sim.state.territory[target]
	var push := mini(RIVAL_EXPAND, 100 - t.rival)
	var from_crew := maxi(0, push - (100 - t.rival - t.crew))
	t.crew -= mini(t.crew, from_crew)
	t.rival += push
	if from_crew > 0:
		r.anger = mini(100, r.anger + 5)


## A rival's hit, picked by RivalMoves.HIT_WEIGHTS: a corner dealer robbed, a worker beaten, a loot, or
## a raid: men sent to the flat (else the garage) for RAID_MINUTES; met and put down there they take
## nothing (raid_beaten), else, or with nowhere to raid, the loss lands at once.
static func _hit(sim: HustlerSim, rival: String) -> void:
	match RivalMoves.pick_hit(sim, rival):
		"rob":
			RivalMoves.rob_dealer(sim, rival)
			return
		"beat":
			RivalMoves.beat_worker(sim, rival)
			return
		"loot":
			_loot(sim, rival)
			return
	var target := "flat" if sim.state.has_flat else "garage" if sim.state.has_garage else ""
	if target == "" or not sim.state.raid.is_empty():
		_loot(sim, rival)
		return
	sim.state.raid = {rival = rival, target = target, due = sim.state.minute + RAID_MINUTES}
	sim.events.append({ev = "raid_coming", rival = rival, target = target, due = sim.state.raid.due})


## Called each minute: a raid nobody met takes its loot.
static func raid_clock(sim: HustlerSim) -> void:
	if not sim.state.raid.is_empty() and sim.state.minute > sim.state.raid.due:
		var rival: String = sim.state.raid.rival
		sim.state.raid = {}
		_loot(sim, rival)


## The raiders put down: their pockets, and their crew's nerve.
static func raid_beaten(sim: HustlerSim) -> String:
	if sim.state.raid.is_empty():
		return "Nobody's raiding you."
	var r: Dictionary = sim.state.rivals[sim.state.raid.rival]
	r.anger = maxi(0, r.anger - RAID_BEATEN_CALM)
	var take := sim._roll(RAID_POCKETS.x, RAID_POCKETS.y)
	sim._earn("territory", take)
	sim.events.append({ev = "raid_beaten", rival = sim.state.raid.rival, take = take})
	sim.state.raid = {}
	return ""


## Product burnt if there is any, else a cut of the dirty cash.
static func _loot(sim: HustlerSim, rival: String) -> void:
	if not sim.state.stock.is_empty():
		var product: String = sim.state.stock.keys()[0]
		var lot: Dictionary = sim.state.stock[product]
		var units := mini(lot.units, 6)
		lot.units -= units
		if lot.units == 0:
			sim.state.stock.erase(product)
		sim.events.append({ev = "rival_hit", rival = rival, what = "burnt %d %s" % [units, Drugs.name_of(product)]})
		return
	var taken := mini(sim.state.dirty_cash / 10, 1500)
	sim.state.dirty_cash -= taken
	sim.events.append({ev = "rival_hit", rival = rival, what = "robbed you of $%d" % taken})


## The director's daily card, after the Hustler layer: a market shift, a police operation or a quiet day.
static func _director(sim: HustlerSim) -> void:
	for product: String in sim.state.market.keys():
		if sim.state.market[product].until < sim.state.day():
			sim.state.market.erase(product)
	var card := sim._roll(1, 100)
	if card <= 20:
		var product: String = Drugs.PRODUCTS.keys()[sim._roll(0, Drugs.PRODUCTS.size() - 1)]
		var up := sim._roll(0, 1) == 1
		sim.state.market[product] = {mult = 1.5 if up else 0.6, until = sim.state.day() + 3}
		sim.events.append({ev = "market", product = product, up = up})
	elif card <= 32:
		sim._add_heat(8)
		sim.events.append({ev = "police_operation"})


## What `product` sells for today against its usual street price.
static func market_mult(sim: HustlerSim, product: String) -> float:
	var shift: Dictionary = sim.state.market.get(product, {})
	return shift.mult if not shift.is_empty() and shift.until >= sim.state.day() else 1.0
