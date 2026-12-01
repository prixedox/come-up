class_name Biz
extends SimModule
## The businesses bought at the property office as more than a number: each one owned has a level
## (1-3, bought up with clean cash: more washed a night and more takings a day), can be torched by an
## angry rival (nothing washed and nothing taken till it is repaired, or till it heals after HEAL_DAYS),
## and has a special: the taxi firm drives the corner dealers about (less heat), the nightclub sells
## neon downtown, the pizzeria offers its delivery gig (Gigs "pizza_drop") and the laundromat, like the
## car wash, lets a player wash by hand (WashMinigame) for more room tonight.
## HustlerSim.wash_capacity and its takings multiply each business by Biz.mult. Block "biz":
## {levels: {business id: 1..MAX_LEVEL}, damaged: {business id: minute it heals}, hand: washes tonight,
##  hand_amount: dirty cash the hand washes added to tonight's capacity}.

const KEY := "biz"
const MAX_LEVEL := 3
## Each level over the first: capacity x CAPACITY_STEP and income x INCOME_STEP.
const CAPACITY_STEP := 1.4
const INCOME_STEP := 1.3
## Level -> its price as a share of the business's price, clean.
const UPGRADE_COST := {2: 0.5, 3: 1.0}
## A repair costs this share of the business's price; left alone, a torched business heals in HEAL_DAYS.
const REPAIR_SHARE := 0.2
const HEAL_DAYS := 3
## One hand wash adds HAND_BASE + HAND_PER_SCORE x score (0..1) to tonight's capacity, HAND_MAX a night.
const HAND_BASE := 200
const HAND_PER_SCORE := 400
const HAND_MAX := 4
## Taxi firm: the corner dealers' heat. Nightclub: what neon fetches downtown.
const TAXI_HEAT := 0.8
const CLUB_DEMAND := 1.15
const CLUB_PRODUCT := "neon"
const CLUB_DISTRICT := "downtown"
## The pizzeria's gig (Gigs.LIST).
const PIZZA_GIG := "pizza_drop"
## Business id -> what it does besides washing, as the phone and the prompts tell it.
const SPECIALS := {
	"laundromat": "wash by hand in the back (G), up to 4 loads a night",
	"pizzeria": "its delivery drivers take special orders (G): a box to a drop, quick",
	"taxi": "its cabs run your corner dealers about: a fifth less heat on their corners",
	"nightclub": "the crowd wants neon: it sells for 15% more downtown",
}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {levels = {}, damaged = {}, hand = 0, hand_amount = 0}


func read(d: Dictionary) -> bool:
	var levels: Variant = d.get("levels", {})
	var damaged: Variant = d.get("damaged", {})
	if not (levels is Dictionary and damaged is Dictionary and _number(d.get("hand", 0)) and _number(d.get("hand_amount", 0))):
		return false
	var clean_levels := {}
	for id: Variant in levels:
		if id is String and id in Businesses.LIST and _number(levels[id]):
			clean_levels[id] = clampi(int(levels[id]), 1, MAX_LEVEL)
	var clean_damaged := {}
	for id: Variant in damaged:
		if id is String and id in Businesses.LIST and _number(damaged[id]):
			clean_damaged[id] = int(damaged[id])
	d.levels = clean_levels
	d.damaged = clean_damaged
	d.hand = clampi(int(d.get("hand", 0)), 0, HAND_MAX)
	d.hand_amount = maxi(0, int(d.get("hand_amount", 0)))
	return true


func ops() -> Array[String]:
	return ["biz_upgrade", "biz_repair", "hand_wash"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var b := SimModule.data(sim, KEY)
	if name == "hand_wash":
		var score: Variant = op.get("score")
		if not ((score is float or score is int) and score >= 0.0 and score <= 1.0):
			return "hand_wash needs a score 0..1, got %s" % str(score)
		return _hand_wash(sim, b, float(score))
	var id: Variant = op.get("id")
	if not (id is String and id in Businesses.LIST):
		return "No business called %s." % str(id)
	if not id in sim.state.businesses:
		return "The %s isn't yours: the property office sells it." % Businesses.name_of(id)
	if name == "biz_repair":
		return _repair(sim, b, id)
	return _upgrade(sim, b, id)


## Torched businesses heal on their own when their time is up.
func minute(sim: HustlerSim) -> void:
	var b := SimModule.data(sim, KEY)
	for id: String in b.damaged.keys():
		if sim.state.minute >= int(b.damaged[id]):
			b.damaged.erase(id)
			sim.events.append({ev = "biz_repaired", id = id, name = Businesses.name_of(id), cost = 0, healed = true})


## After midnight's wash (HustlerSim._launder, before the modules' day): the hand washes start over.
func new_day(sim: HustlerSim) -> void:
	var b := SimModule.data(sim, KEY)
	b.hand = 0
	b.hand_amount = 0


## {owned: {id: {name, level, max, damaged_until (-1 if whole), capacity, income (what it gives now),
## upgrade_cost (0 at the top), repair_cost, special}}, hand, hand_amount, hand_max, can_hand,
## pizza (the pizzeria takes orders)}.
func view(sim: HustlerSim) -> Dictionary:
	var b := SimModule.data(sim, KEY)
	var owned := {}
	for id: String in sim.state.businesses:
		var spec: Dictionary = Businesses.LIST[id]
		owned[id] = {name = spec.name, level = level(sim, id), max = MAX_LEVEL, damaged_until = int(b.damaged.get(id, -1)),
			capacity = roundi(spec.capacity * mult(sim, id)), income = roundi(spec.income * mult(sim, id, "income")),
			upgrade_cost = upgrade_cost(sim, id), repair_cost = repair_cost(id), special = SPECIALS.get(id, "")}
	return {owned = owned, hand = int(b.hand), hand_amount = int(b.hand_amount), hand_max = HAND_MAX,
		can_hand = hand_place(sim), pizza = working(sim, "pizzeria")}


## Business `id`'s level, 1 when it has never been built up.
static func level(sim: HustlerSim, id: String) -> int:
	return int(SimModule.data(sim, KEY).levels.get(id, 1))


## Whether business `id` is torched now.
static func damaged(sim: HustlerSim, id: String) -> bool:
	return SimModule.data(sim, KEY).damaged.has(id)


## Whether business `id` is owned and open (not torched).
static func working(sim: HustlerSim, id: String) -> bool:
	return id in sim.state.businesses and not damaged(sim, id)


## What business `id` gives against its listed capacity (`what` "capacity") or takings ("income"):
## 0 while torched, more for each level.
static func mult(sim: HustlerSim, id: String, what := "capacity") -> float:
	if damaged(sim, id):
		return 0.0
	return pow(CAPACITY_STEP if what == "capacity" else INCOME_STEP, level(sim, id) - 1)


## The dirty cash tonight's hand washes added to the wash.
static func hand_capacity(sim: HustlerSim) -> int:
	return int(SimModule.data(sim, KEY).hand_amount)


## Whether there is somewhere to wash by hand: the car wash or an open laundromat.
static func hand_place(sim: HustlerSim) -> bool:
	return sim.state.has_front or working(sim, "laundromat")


## The corner dealers' heat against usual: less with the taxi firm running them about.
static func dealer_heat(sim: HustlerSim) -> float:
	return TAXI_HEAT if working(sim, "taxi") else 1.0


## What `product` fetches in `district` against usual, by the businesses: the nightclub's neon downtown.
static func demand_mult(sim: HustlerSim, product: String, district: String) -> float:
	return CLUB_DEMAND if product == CLUB_PRODUCT and district == CLUB_DISTRICT and working(sim, "nightclub") else 1.0


## Clean cash the next level of business `id` costs, 0 when it is at the top.
static func upgrade_cost(sim: HustlerSim, id: String) -> int:
	var next := level(sim, id) + 1
	if next > MAX_LEVEL:
		return 0
	return roundi(Businesses.LIST[id].price * float(UPGRADE_COST[next]))


static func repair_cost(id: String) -> int:
	return roundi(Businesses.LIST[id].price * REPAIR_SHARE)


## Whether a rival is angry enough to torch something, and there is something open to torch (the
## director's "business_torched" card).
static func torch_target(sim: HustlerSim) -> bool:
	return _angriest(sim) != "" and sim.state.businesses.any(func(id: String) -> bool: return not damaged(sim, id))


## The angriest rival burns one open business: nothing washed or taken there till it is repaired or heals.
static func torch(sim: HustlerSim) -> void:
	var rival := _angriest(sim)
	var open: Array = sim.state.businesses.filter(func(id: String) -> bool: return not damaged(sim, id))
	if rival == "" or open.is_empty():
		return
	var id: String = open[sim._roll(0, open.size() - 1)]
	var until := sim.state.minute + HEAL_DAYS * HustlerConfig.MINUTES_PER_DAY
	SimModule.data(sim, KEY).damaged[id] = until
	sim.events.append({ev = "business_torched", id = id, name = Businesses.name_of(id), rival = Empire.RIVALS[rival].name,
		until = until, repair = repair_cost(id)})


func _upgrade(sim: HustlerSim, b: Dictionary, id: String) -> String:
	if damaged(sim, id):
		return "The %s is a burnt shell: repair it before you build on it." % Businesses.name_of(id)
	var cost := upgrade_cost(sim, id)
	if cost == 0:
		return "The %s is as big as it gets." % Businesses.name_of(id)
	if sim.state.clean_cash < cost:
		return "Building the %s up is $%d, clean: you have $%d clean." % [Businesses.name_of(id), cost, sim.state.clean_cash]
	sim.state.clean_cash -= cost
	b.levels[id] = level(sim, id) + 1
	var spec: Dictionary = Businesses.LIST[id]
	sim.events.append({ev = "biz_upgraded", id = id, name = spec.name, level = int(b.levels[id]), cost = cost,
		capacity = roundi(spec.capacity * mult(sim, id)), income = roundi(spec.income * mult(sim, id, "income"))})
	return ""


## Clean cash pays the builders if there is enough of it; else they take dirty, no questions asked.
func _repair(sim: HustlerSim, b: Dictionary, id: String) -> String:
	if not damaged(sim, id):
		return "The %s is in one piece." % Businesses.name_of(id)
	var cost := repair_cost(id)
	var dirty := false
	if sim.state.clean_cash >= cost:
		sim.state.clean_cash -= cost
	elif sim._try_pay(cost):
		dirty = true
	else:
		return "The builders want $%d for the %s, clean or dirty." % [cost, Businesses.name_of(id)]
	b.damaged.erase(id)
	sim.events.append({ev = "biz_repaired", id = id, name = Businesses.name_of(id), cost = cost, dirty = dirty, healed = false})
	return ""


func _hand_wash(sim: HustlerSim, b: Dictionary, score: float) -> String:
	if not hand_place(sim):
		return "You need the car wash or an open laundromat to wash anything by hand."
	if int(b.hand) >= HAND_MAX:
		return "Enough washing for one night: %d loads already." % HAND_MAX
	var amount := roundi(HAND_BASE + HAND_PER_SCORE * score)
	b.hand = int(b.hand) + 1
	b.hand_amount = int(b.hand_amount) + amount
	sim.events.append({ev = "hand_washed", amount = amount, total = int(b.hand_amount), count = int(b.hand), left = HAND_MAX - int(b.hand),
		score = score})
	return ""


## The rival (Empire.RIVALS id) angriest at the crew, at Director.RIVAL_ANGRY or more, or "".
static func _angriest(sim: HustlerSim) -> String:
	var best := ""
	for id: String in sim.state.rivals:
		var anger := int(sim.state.rivals[id].anger)
		if anger >= Director.RIVAL_ANGRY and id in Empire.RIVALS and (best == "" or anger > int(sim.state.rivals[best].anger)):
			best = id
	return best


static func _number(v: Variant) -> bool:
	return v is float or v is int
