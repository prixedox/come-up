class_name Cons
extends SimModule
## Street cons (plans/18-full-game-pass.md, street-cons): small money off the street, no crew, no
## garage. Picking pockets (now and then a set of car keys with the wallet), mugging at gunpoint, fitting
## skimmers to cash machines and cashing the cloned cards, and passing the printer's fake notes over shop
## counters. ConsJob plays each one out in the world and sends the requests; this keeps the books.
## Block "cons": {
##   keys: int (car keys lifted, each opens one parked junker or mid car: use_keys),
##   skimmers: int (bought, not fitted), cards: int (cloned cards not yet cashed),
##   fitted: {atm id: minute fitted}, cashed: {atm id: cards cashed there today},
##   shops: {shop id: day a fake was last passed there}, picks: int, mugs: int (today's),
##   day: int (the day picks, mugs and cashed count for), passed: int, caught: int (all time)}.

const KEY := "cons"
## A lifted wallet's cash, and how many pockets a day the street has in it.
const PICK_MIN := 10
const PICK_MAX := 80
const PICKS_PER_DAY := 15
## Chance in percent a wallet comes with car keys.
const KEYS_PERCENT := 5
## Heat for a hand caught in a pocket.
const PICK_FAIL_HEAT := 3
## A mugging's take, its heat (more when someone saw it) and how many a day.
const MUG_MIN := 20
const MUG_MAX := 150
const MUG_HEAT := 2
const MUG_SEEN_HEAT := 5
const MUGS_PER_DAY := 10
## A skimmer at the fence, how many can be carried, and its heat when someone saw it go on.
const SKIMMER_PRICE := 150
const SKIMMERS_MAX := 5
const SKIM_SEEN_HEAT := 6
## Game minutes a skimmer must sit on a machine before it's worth taking off.
const SKIM_MINUTES := 360
## Cards a skimmer reads: CARDS_MIN, up to CARDS_MIN + CARDS_CROWD in the busiest district.
const CARDS_MIN := 3
const CARDS_CROWD := 5
## What each card cashes for, how many cards one machine pays out a day, and the chance in percent
## per card that the machine's camera catches the face (heat in that district).
const CARD_PAY := 120
const CARDS_PER_ATM := 3
const CAMERA_PERCENT := 15
const CAMERA_HEAT := 4
## A note stack's face value, and what passing one pays against the fence's bulk price.
const STACK := 500
const PASS_MULT := 1.6
## The cash machines (ExtraPlaces ids, kept in step with ExtraPlaces.LIST) and their districts.
const ATMS := {
	"atm_0": "old_town", "atm_1": "old_town", "atm_2": "old_town",
	"atm_3": "downtown", "atm_4": "downtown", "atm_5": "downtown",
	"atm_6": "docks", "atm_7": "docks",
	"atm_8": "suburbs", "atm_9": "suburbs",
}
## Counters a fake note can go over: the corner shop (Places.store), the newsstands (ExtraPlaces) and
## the pharmacy when the city has one. Id -> the name the messages use.
const SHOPS := {
	"store": "the corner shop",
	"kiosk_downtown": "the downtown newsstand",
	"kiosk_docks": "the docks newsstand",
	"kiosk_suburbs": "the suburbs newsstand",
	"pharmacy": "the pharmacy",
}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {keys = 0, skimmers = 0, cards = 0, fitted = {}, cashed = {}, shops = {}, picks = 0, mugs = 0, day = 0,
		passed = 0, caught = 0}


func read(d: Dictionary) -> bool:
	for field: String in ["keys", "skimmers", "cards", "picks", "mugs", "day", "passed", "caught"]:
		var value: Variant = d.get(field, 0)
		if not (value is int or value is float):
			return false
		d[field] = maxi(0, int(value))
	d.skimmers = mini(d.skimmers, SKIMMERS_MAX)
	for table: String in ["fitted", "cashed", "shops"]:
		var t: Variant = d.get(table, {})
		if not t is Dictionary:
			return false
		var known: Dictionary = ATMS if table != "shops" else SHOPS
		var out := {}
		for id: Variant in t:
			if id is String and known.has(id) and (t[id] is int or t[id] is float):
				out[id] = int(t[id])
		d[table] = out
	return true


func ops() -> Array[String]:
	return ["pickpocket", "use_keys", "mug", "skim_buy", "skim_install", "skim_collect", "skim_cashout", "pass_fake"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var c := block(sim)
	match name:
		"pickpocket":
			if not op.get("success") is bool:
				return "pickpocket needs success true or false, got %s" % str(op.get("success"))
			return _pickpocket(sim, c, op.success)
		"use_keys":
			if not op.get("car") is String:
				return "use_keys needs a car, got %s" % str(op.get("car"))
			if c.keys <= 0:
				return "No car keys on you. Wallets have them now and then."
			c.keys -= 1
			sim.events.append({ev = "cons_keys_used", car = op.car, left = c.keys})
			return ""
		"mug":
			if not op.get("seen", false) is bool:
				return "mug's seen must be true or false, got %s" % str(op.get("seen"))
			if c.mugs >= MUGS_PER_DAY:
				return "Word's out about a mugger round here: nobody's carrying today."
			c.mugs += 1
			var pay := sim._roll(MUG_MIN, MUG_MAX)
			sim._earn("jobs", pay)
			sim._add_heat(MUG_SEEN_HEAT if op.get("seen", false) else MUG_HEAT)
			sim.events.append({ev = "mugged", pay = pay})
			return ""
		"skim_buy":
			if c.skimmers >= SKIMMERS_MAX:
				return "Fence: you've %d skimmers on you already. Fit them first." % c.skimmers
			if not sim._try_pay(SKIMMER_PRICE):
				return "Fence: a skimmer's $%d." % SKIMMER_PRICE
			c.skimmers += 1
			sim.events.append({ev = "skim_bought", skimmers = c.skimmers})
			return ""
		"skim_install":
			var atm := _atm(op)
			if atm == "":
				return "no cash machine called %s" % str(op.get("atm"))
			if not op.get("seen", false) is bool:
				return "skim_install's seen must be true or false, got %s" % str(op.get("seen"))
			if c.fitted.has(atm):
				return "There's a skimmer on this machine already."
			if c.skimmers <= 0:
				return "No skimmer on you: the fence sells them ($%d)." % SKIMMER_PRICE
			c.skimmers -= 1
			if op.get("seen", false):
				sim._add_heat(SKIM_SEEN_HEAT, ATMS[atm])
				sim.events.append({ev = "skim_spotted", atm = atm})
				return ""
			c.fitted[atm] = sim.state.minute
			sim.events.append({ev = "skim_fitted", atm = atm, ready_at = sim.state.minute + SKIM_MINUTES})
			return ""
		"skim_collect":
			var atm := _atm(op)
			if atm == "":
				return "no cash machine called %s" % str(op.get("atm"))
			if not c.fitted.has(atm):
				return "No skimmer of yours on this machine."
			if sim.state.minute < int(c.fitted[atm]) + SKIM_MINUTES:
				return "Leave it longer: it reads its cards by %s." % Gigs._clock(int(c.fitted[atm]) + SKIM_MINUTES)
			c.fitted.erase(atm)
			var crowd: float = Districts.LIST[ATMS[atm]].crowd
			var cards := sim._roll(CARDS_MIN, CARDS_MIN + roundi(CARDS_CROWD * crowd))
			c.cards += cards
			c.skimmers = mini(c.skimmers + 1, SKIMMERS_MAX)
			sim.events.append({ev = "skim_collected", atm = atm, cards = cards, total = c.cards})
			return ""
		"skim_cashout":
			var atm := _atm(op)
			if atm == "":
				return "no cash machine called %s" % str(op.get("atm"))
			return _cashout(sim, c, atm)
		_:
			var shop: Variant = op.get("shop")
			if not (shop is String and SHOPS.has(shop)):
				return "no shop called %s" % str(shop)
			return _pass_fake(sim, c, shop)


func new_day(sim: HustlerSim) -> void:
	_roll_day(sim, block(sim))


func view(sim: HustlerSim) -> Dictionary:
	var c := block(sim)
	var ready := {}
	for atm: String in c.fitted:
		ready[atm] = int(c.fitted[atm]) + SKIM_MINUTES
	var cash_left := {}
	for atm: String in ATMS:
		cash_left[atm] = CARDS_PER_ATM - int(c.cashed.get(atm, 0))
	var today := {}
	for shop: String in c.shops:
		if int(c.shops[shop]) == sim.state.day():
			today[shop] = true
	return {keys = c.keys, skimmers = c.skimmers, cards = c.cards, fitted = ready, cash_left = cash_left,
		picks_left = PICKS_PER_DAY - c.picks, mugs_left = MUGS_PER_DAY - c.mugs, passed_today = today,
		passed = c.passed, caught = c.caught}


## The block, its daily counts reset if a new day has begun since they were last kept.
static func block(sim: HustlerSim) -> Dictionary:
	var c: Dictionary = data(sim, KEY)
	if int(c.get("day", 0)) != sim.state.day():
		_roll_day(sim, c)
	return c


static func _roll_day(sim: HustlerSim, c: Dictionary) -> void:
	c.day = sim.state.day()
	c.picks = 0
	c.mugs = 0
	c.cashed = {}


## The op's atm field when it names a cash machine, else "".
static func _atm(op: Dictionary) -> String:
	var atm: Variant = op.get("atm")
	return atm if atm is String and ATMS.has(atm) else ""


func _pickpocket(sim: HustlerSim, c: Dictionary, success: bool) -> String:
	if c.picks >= PICKS_PER_DAY:
		return "The street's wise to you today: pockets are buttoned. Try tomorrow."
	c.picks += 1
	if not success:
		sim._add_heat(PICK_FAIL_HEAT)
		sim.events.append({ev = "pickpocket_failed", heat = PICK_FAIL_HEAT})
		return ""
	var pay := sim._roll(PICK_MIN, PICK_MAX)
	sim._earn("jobs", pay)
	var keys := sim._roll(1, 100) <= KEYS_PERCENT
	if keys:
		c.keys += 1
	sim.events.append({ev = "pickpocketed", pay = pay, keys = keys, left = PICKS_PER_DAY - c.picks})
	return ""


func _cashout(sim: HustlerSim, c: Dictionary, atm: String) -> String:
	if c.cards <= 0:
		return "No cloned cards to cash. A skimmer on a machine reads them."
	var used := int(c.cashed.get(atm, 0))
	if used >= CARDS_PER_ATM:
		return "This machine's paid out %d cards today: the bank will notice. Use another." % CARDS_PER_ATM
	var count := mini(c.cards, CARDS_PER_ATM - used)
	var caught := 0
	for i in count:
		if sim._roll(1, 100) <= CAMERA_PERCENT:
			caught += 1
	c.cards -= count
	c.cashed[atm] = used + count
	var pay := count * CARD_PAY
	sim._earn("jobs", pay)
	if caught > 0:
		sim._add_heat(CAMERA_HEAT * caught, ATMS[atm])
	sim.events.append({ev = "skim_cashed", atm = atm, cards = count, pay = pay, caught = caught, left = c.cards})
	return ""


func _pass_fake(sim: HustlerSim, c: Dictionary, shop: String) -> String:
	if sim.state.fake_cash.is_empty():
		return "No fake notes on you. The printer in the garage makes them."
	var best: Dictionary = sim.state.fake_cash[0]
	for lot: Dictionary in sim.state.fake_cash:
		if float(lot.quality) > float(best.quality):
			best = lot
	var face := mini(STACK, int(best.face_value))
	var quality := clampf(float(best.quality), 0.0, 1.0)
	best.face_value = int(best.face_value) - face
	if best.face_value <= 0:
		sim.state.fake_cash.erase(best)
	var district := DistrictHeat.where(sim)
	var chance := (1.0 - quality) * float(Districts.LIST[district].police)
	var again: bool = int(c.shops.get(shop, -1)) == sim.state.day()
	if again:
		chance *= 2.0
	c.shops[shop] = sim.state.day()
	if sim._roll(1, 1000) <= roundi(clampf(chance, 0.0, 1.0) * 1000.0):
		c.caught += 1
		sim.state.crime_today = true
		sim.events.append({ev = "fake_caught", shop = shop, name = SHOPS[shop], face = face, again = again})
		return ""
	var percent := lerpf(sim.config.fake_cash_min_price_percent, sim.config.fake_cash_max_price_percent, quality)
	var pay := roundi(face * percent / 100.0 * PASS_MULT)
	sim._earn("fake_cash", pay)
	c.passed += 1
	sim.events.append({ev = "fake_passed", shop = shop, name = SHOPS[shop], pay = pay, face = face})
	return ""
