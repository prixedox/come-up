class_name Rivals
extends SimModule
## The rival outfits as people (plans/18-full-game-pass.md, rival-bosses): each of Empire.RIVALS has a
## boss, three lieutenants and a strength. Shakedowns, beaten raids, stash-house hits and lieutenants
## killed on contract wear it down; with every lieutenant gone the boss has to show himself at the front,
## and putting him down ends them. A broken outfit holds no ground, makes no moves and feels nothing;
## RISE_DAYS later a new one takes the slot with a style of its own (cheap, violent or bent).
## Block "rivals": {
##   outfits: {rival id: {display_name, boss: {name, seed}, lieutenants: [{name, seed, alive: bool}] (3),
##     strength: 0..100, style: one of STYLES, broken_day: day broken or -1, gen: outfits in this slot
##     before this one, stash_ready: first day their stash house can be hit again}},
##   next_target: rival id whose lieutenant the next contract is on, or "",
##   contract: {rival, i (lieutenant index), seed (the contract's)} while the live contract is on one, or {}}.

const KEY := "rivals"
const STRENGTH := 100
const LIEUTENANTS := 3
## What each blow takes off an outfit's strength.
const HIT_SHAKEDOWN := 10
const HIT_RAID := 10
const HIT_LIEUTENANT := 25
const HIT_STASH := 20
const HIT_BOSS := 60
## Days from a rival broken to a new outfit in its place, and what the new one starts with.
const RISE_DAYS := 10
const RISE_STRENGTH := 80
const RISE_GROUND := 20
## How each kind of outfit differs: classic is the original two.
const STYLES: Array[String] = ["classic", "cheap", "violent", "bent"]
const STYLE_TEXT := {
	"classic": "old school",
	"cheap": "they undercut everyone on their ground",
	"violent": "they hit back at the first excuse",
	"bent": "they have police on the payroll: heat climbs in your districts",
}
## Their dealers' share of the street price on held ground, for a cheap outfit (Empire.RIVAL_GROUND_PRICE
## for the rest).
const CHEAP_PRICE := 0.75
## The anger at which an outfit may hit you: a violent one sooner (Empire._rival_turn).
const HIT_ANGER := 50
const VIOLENT_ANGER := 35
## A bent outfit's friends in uniform: this much heat a day in each district the crew holds.
const BENT_HEAT := 3
## A stash house: what's in it, what the hit costs them and how long they take to restock.
const STASH_UNITS := Vector2i(15, 30)
const STASH_QUALITY := Vector2i(40, 70)
const STASH_GROUND := 20
const STASH_ANGER := 30
const STASH_DAYS := 3
const STASH_HEAT := 6
## A contract on a lieutenant pays this much more than the payphone's usual.
const LIEUTENANT_PAY := 1.5
## The boss's own pockets, put down at the front.
const BOSS_TAKE := Vector2i(3000, 6000)
const BOSS_HEAT := 12
## Street rep a stash-house hit and a boss put down are worth.
const STASH_REP := 40
const BOSS_REP := 150

## Original name parts: first names and surnames from two syllables each, new outfits' names.
const FIRST_A: Array[String] = ["Ra", "Vel", "Dor", "Ka", "Mi", "Tes", "Lo", "Bran", "Ju", "Os", "Ne", "Zor", "Ar", "Fen"]
const FIRST_B: Array[String] = ["mir", "ko", "van", "dro", "ric", "sel", "to", "nis", "bek", "las", "en", "ul"]
const LAST_A: Array[String] = ["Hal", "Kres", "Mor", "Var", "Dun", "Sto", "Pel", "Gri", "Bel", "Tov", "Ash", "Rud"]
const LAST_B: Array[String] = ["ovic", "dane", "holt", "rek", "ski", "mont", "berg", "ley", "ari", "enko"]
const OUTFIT_A: Array[String] = ["Lowtide", "Ironside", "Red Lantern", "Saltmarsh", "Black Pier", "Northgate",
	"Copperline", "Glasshouse", "Eastyard", "Ninth Street", "Cinder", "Greyhound"]
const OUTFIT_B: Array[String] = ["Boys", "Crew", "Syndicate", "Brothers", "Firm", "Outfit"]


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	var outfits := {}
	for rival: String in Empire.RIVALS:
		outfits[rival] = _outfit(rival, 0, "classic", hash("%s:0" % rival))
	return {outfits = outfits, next_target = "", contract = {}}


func read(d: Dictionary) -> bool:
	var outfits: Variant = d.get("outfits", {})
	if not outfits is Dictionary:
		return false
	var out := {}
	for rival: String in Empire.RIVALS:
		var o: Variant = outfits.get(rival)
		if o == null:
			out[rival] = _outfit(rival, 0, "classic", hash("%s:0" % rival))
			continue
		if not o is Dictionary:
			return false
		var clean := _read_outfit(o)
		if clean.is_empty():
			return false
		out[rival] = clean
	d.outfits = out
	var marked: Variant = d.get("next_target", "")
	d.next_target = marked if marked is String and marked in Empire.RIVALS else ""
	var c: Variant = d.get("contract", {})
	if c is Dictionary and c.get("rival") in Empire.RIVALS and _number(c.get("i")) and _number(c.get("seed")) \
			and int(c.i) >= 0 and int(c.i) < LIEUTENANTS:
		d.contract = {rival = c.rival, i = int(c.i), seed = int(c.seed)}
	else:
		d.contract = {}
	return true


func ops() -> Array[String]:
	return ["rival_target", "stash_hit", "boss_down"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var rival: Variant = op.get("rival")
	if not (rival is String and rival in Empire.RIVALS):
		return "%s needs a rival, one of %s, got %s" % [name, Empire.RIVALS.keys(), str(rival)]
	if not sim.state.layer_won:
		return "Nobody knows you yet. Pay off the shark first."
	match name:
		"rival_target":
			return target(sim, rival)
		"stash_hit":
			return stash_hit(sim, rival)
	return boss_down(sim, rival)


## Every blow the rest of the game lands on an outfit: a shakedown at its front, its raid beaten, a
## contract that was on one of its lieutenants; a contract taken picks up a marked lieutenant.
func on_op(sim: HustlerSim, op: Dictionary) -> void:
	var b := block(sim)
	match op.get("op"):
		"shakedown":
			if op.get("rival") in Empire.RIVALS:
				weaken(sim, op.rival, HIT_SHAKEDOWN)
		"raid_beaten":
			for i in range(sim.events.size() - 1, -1, -1):
				if sim.events[i].get("ev") == "raid_beaten":
					weaken(sim, String(sim.events[i].rival), HIT_RAID)
					break
		"contract_take":
			_attach(sim, b)
		"contract_done":
			if not b.contract.is_empty():
				var c: Dictionary = b.contract
				b.contract = {}
				_lieutenant_down(sim, c.rival, c.i)
	# A broken outfit feels nothing: whatever was done at their old front doesn't anger them.
	for rival: String in Empire.RIVALS:
		if broken(sim, rival):
			sim.state.rivals[rival].anger = 0


## A contract on a lieutenant that ran out (or was replaced) is off them.
func minute(sim: HustlerSim) -> void:
	var b := block(sim)
	if b.contract.is_empty():
		return
	if sim.state.contract.is_empty() or int(sim.state.contract.get("seed", -1)) != int(b.contract.seed):
		var c: Dictionary = b.contract
		b.contract = {}
		var lt: Dictionary = outfit(sim, c.rival).lieutenants[c.i]
		sim.events.append({ev = "lieutenant_slipped", rival = c.rival, rival_name = name_of(sim, c.rival), name = lt.name})


## Midnight: a broken slot fills with a new outfit after RISE_DAYS; a bent outfit's police friends heat
## the crew's ground.
func new_day(sim: HustlerSim) -> void:
	if not sim.state.layer_won:
		return
	for rival: String in Empire.RIVALS:
		var o := outfit(sim, rival)
		if o.broken_day >= 0:
			sim.state.rivals[rival].anger = 0
			if sim.state.day() - int(o.broken_day) >= RISE_DAYS:
				_rise(sim, rival)
			continue
		if o.style == "bent":
			_bent_heat(sim)


func view(sim: HustlerSim) -> Dictionary:
	var b := block(sim)
	var out := {}
	var today := sim.state.day()
	for rival: String in Empire.RIVALS:
		var o := outfit(sim, rival)
		var lts := []
		for lt: Dictionary in o.lieutenants:
			lts.append({name = lt.name, seed = lt.seed, alive = lt.alive})
		var is_broken: bool = o.broken_day >= 0
		out[rival] = {display_name = o.display_name, boss_name = o.boss.name, boss_seed = o.boss.seed, lieutenants = lts,
			left = lieutenants_left(o), strength = o.strength, style = o.style, style_text = STYLE_TEXT.get(o.style, ""),
			broken = is_broken, rises_day = int(o.broken_day) + RISE_DAYS if is_broken else -1,
			stash_ready = o.stash_ready, stash_open = sim.state.layer_won and not is_broken and today >= int(o.stash_ready),
			boss_open = sim.state.layer_won and not is_broken and lieutenants_left(o) == 0, home = Empire.RIVALS[rival].home}
	var contract := {}
	if not b.contract.is_empty():
		var lt: Dictionary = outfit(sim, b.contract.rival).lieutenants[b.contract.i]
		contract = {rival = b.contract.rival, name = lt.name, seed = b.contract.seed}
	return {outfits = out, next_target = b.next_target, contract = contract, layer_won = sim.state.layer_won}


# --- the rules ----------------------------------------------------------------------------

## The block, made on first use.
static func block(sim: HustlerSim) -> Dictionary:
	var b := SimModule.data(sim, KEY)
	if not b.get("outfits") is Dictionary:
		b.outfits = {}
	if not b.get("contract") is Dictionary:
		b.contract = {}
	if not b.get("next_target") is String:
		b.next_target = ""
	return b


## `rival`'s outfit now.
static func outfit(sim: HustlerSim, rival: String) -> Dictionary:
	var outfits: Dictionary = block(sim).outfits
	if not outfits.has(rival):
		outfits[rival] = _outfit(rival, 0, "classic", hash("%s:0" % rival))
	return outfits[rival]


## Whether `rival`'s slot is empty: their outfit broken and no new one in yet.
static func broken(sim: HustlerSim, rival: String) -> bool:
	return rival in Empire.RIVALS and int(outfit(sim, rival).broken_day) >= 0


## The name `rival`'s outfit goes by now.
static func name_of(sim: HustlerSim, rival: String) -> String:
	return String(outfit(sim, rival).display_name)


## Their dealers' share of the street price where `rival` holds the ground (Empire.street_mult).
static func price_mult(sim: HustlerSim, rival: String) -> float:
	return CHEAP_PRICE if rival in Empire.RIVALS and outfit(sim, rival).style == "cheap" else Empire.RIVAL_GROUND_PRICE


## The anger from which `rival` may hit the crew (Empire._rival_turn).
static func hit_anger(sim: HustlerSim, rival: String) -> int:
	return VIOLENT_ANGER if rival in Empire.RIVALS and outfit(sim, rival).style == "violent" else HIT_ANGER


static func lieutenants_left(o: Dictionary) -> int:
	return o.lieutenants.filter(func(lt: Dictionary) -> bool: return lt.alive).size()


## Takes `amount` off `rival`'s strength; at 0 they are broken.
static func weaken(sim: HustlerSim, rival: String, amount: int) -> void:
	if not sim.state.layer_won or broken(sim, rival):
		return
	var o := outfit(sim, rival)
	o.strength = maxi(0, int(o.strength) - amount)
	if o.strength == 0:
		_break(sim, rival)


## rival_target: the payphone's next contract (or the live one, if it is on nobody yet) is on one of
## `rival`'s lieutenants.
static func target(sim: HustlerSim, rival: String) -> String:
	if broken(sim, rival):
		return "There's nobody left of %s to put a contract on." % name_of(sim, rival)
	var o := outfit(sim, rival)
	if lieutenants_left(o) == 0:
		return "%s has no lieutenants left. He's at %s: go in yourself." % [o.boss.name, Empire.RIVALS[rival].front]
	var b := block(sim)
	if not b.contract.is_empty():
		return "Your contract's on %s already. Finish it first." % outfit(sim, b.contract.rival).lieutenants[b.contract.i].name
	b.next_target = rival
	if not sim.state.contract.is_empty():
		_attach(sim, b)
		return ""
	var i := _next_lieutenant(o)
	sim.events.append({ev = "lieutenant_marked", rival = rival, rival_name = o.display_name, name = o.lieutenants[i].name})
	return ""


## stash_hit: `rival`'s stash house cleared out (the world checked its guards are down).
static func stash_hit(sim: HustlerSim, rival: String) -> String:
	if broken(sim, rival):
		return "The stash house is empty: %s are finished." % name_of(sim, rival)
	var o := outfit(sim, rival)
	if sim.state.day() < int(o.stash_ready):
		return "They haven't restocked yet. Try again on day %d." % (int(o.stash_ready) + 1)
	var products := Drugs.PRODUCTS.keys()
	var product: String = products[sim._roll(0, products.size() - 1)]
	var units := sim._roll(STASH_UNITS.x, STASH_UNITS.y)
	var quality := sim._roll(STASH_QUALITY.x, STASH_QUALITY.y) / 100.0
	sim._add_stock(product, units, quality)
	var home: String = Empire.RIVALS[rival].home
	var t: Dictionary = sim.state.territory[home]
	t.rival = maxi(0, int(t.rival) - STASH_GROUND)
	var r: Dictionary = sim.state.rivals[rival]
	r.anger = mini(100, int(r.anger) + STASH_ANGER)
	r.truce_until = -1
	o.stash_ready = sim.state.day() + STASH_DAYS
	sim._add_heat(STASH_HEAT, home)
	Rep.add(sim, STASH_REP)
	sim.events.append({ev = "stash_hit", rival = rival, rival_name = o.display_name, product = product,
		product_name = Drugs.name_of(product), units = units, quality = roundi(quality * 100),
		district = home, district_name = Districts.name_of(home)})
	weaken(sim, rival, HIT_STASH)
	return ""


## boss_down: `rival`'s boss put down at the front, his lieutenants gone already.
static func boss_down(sim: HustlerSim, rival: String) -> String:
	if broken(sim, rival):
		return "%s are finished already." % name_of(sim, rival)
	var o := outfit(sim, rival)
	if lieutenants_left(o) > 0:
		return "%s doesn't come out while he has lieutenants: %d left." % [o.boss.name, lieutenants_left(o)]
	var take := sim._roll(BOSS_TAKE.x, BOSS_TAKE.y)
	sim._earn("territory", take)
	sim._add_heat(BOSS_HEAT, Empire.RIVALS[rival].home)
	Rep.add(sim, BOSS_REP)
	sim.events.append({ev = "boss_down", rival = rival, rival_name = o.display_name, boss = o.boss.name, take = take})
	weaken(sim, rival, HIT_BOSS)
	return ""


# --- inside --------------------------------------------------------------------------------

## Puts the live contract on the marked rival's next lieutenant: their home district, their face, and
## better pay.
static func _attach(sim: HustlerSim, b: Dictionary) -> void:
	var rival: String = b.next_target
	if rival == "" or sim.state.contract.is_empty() or not b.contract.is_empty() or broken(sim, rival):
		return
	var o := outfit(sim, rival)
	if lieutenants_left(o) == 0:
		b.next_target = ""
		return
	var i := _next_lieutenant(o)
	var lt: Dictionary = o.lieutenants[i]
	var home: String = Empire.RIVALS[rival].home
	sim.state.contract.district = home
	sim.state.contract.seed = int(lt.seed)
	sim.state.contract.pay = roundi(int(sim.state.contract.pay) * LIEUTENANT_PAY)
	b.contract = {rival = rival, i = i, seed = int(lt.seed)}
	b.next_target = ""
	sim.events.append({ev = "lieutenant_contract", rival = rival, rival_name = o.display_name, name = lt.name,
		district = home, district_name = Districts.name_of(home), pay = sim.state.contract.pay})


static func _next_lieutenant(o: Dictionary) -> int:
	for i in o.lieutenants.size():
		if o.lieutenants[i].alive:
			return i
	return 0


static func _lieutenant_down(sim: HustlerSim, rival: String, i: int) -> void:
	var o := outfit(sim, rival)
	if broken(sim, rival) or not o.lieutenants[i].alive:
		return
	o.lieutenants[i].alive = false
	var left := lieutenants_left(o)
	sim.events.append({ev = "lieutenant_down", rival = rival, rival_name = o.display_name, name = o.lieutenants[i].name,
		left = left})
	weaken(sim, rival, HIT_LIEUTENANT)
	if left == 0 and not broken(sim, rival):
		sim.events.append({ev = "boss_exposed", rival = rival, rival_name = o.display_name, boss = o.boss.name,
			front = Empire.RIVALS[rival].front})


## Strength gone: the outfit is finished. Their ground empties, their raid and their offers are off.
static func _break(sim: HustlerSim, rival: String) -> void:
	var o := outfit(sim, rival)
	o.broken_day = sim.state.day()
	for district: String in Empire.DISTRICTS:
		if Empire.DISTRICTS[district].rival == rival:
			sim.state.territory[district].rival = 0
	var r: Dictionary = sim.state.rivals[rival]
	r.anger = 0
	r.truce_until = -1
	if sim.state.raid.get("rival", "") == rival:
		sim.state.raid = {}
	SimModule.data(sim, "rival_moves").get("offers", {}).erase(rival)
	var b := block(sim)
	if b.next_target == rival:
		b.next_target = ""
	sim.events.append({ev = "rival_broken", rival = rival, rival_name = o.display_name, boss = o.boss.name,
		day = sim.state.day() + RISE_DAYS + 1})


## A new outfit takes the broken slot: a new name and people, a style rolled, and a foothold.
static func _rise(sim: HustlerSim, rival: String) -> void:
	var old := outfit(sim, rival)
	var styles := STYLES.slice(1)
	var style: String = styles[sim._roll(0, styles.size() - 1)]
	var o := _outfit(rival, int(old.gen) + 1, style, sim._roll(1, 1 << 30))
	o.strength = RISE_STRENGTH
	block(sim).outfits[rival] = o
	for district: String in Empire.DISTRICTS:
		if Empire.DISTRICTS[district].rival == rival:
			var t: Dictionary = sim.state.territory[district]
			t.rival = maxi(int(t.rival), mini(RISE_GROUND, 100 - int(t.crew)))
	sim.state.rivals[rival] = {anger = 0, truce_until = -1}
	sim.events.append({ev = "rival_rises", rival = rival, rival_name = o.display_name, boss = o.boss.name,
		style = style, style_text = STYLE_TEXT[style], district_name = Districts.name_of(Empire.RIVALS[rival].home)})


## A bent outfit's police friends lean on every district the crew holds.
static func _bent_heat(sim: HustlerSim) -> void:
	var state := sim.state
	DistrictHeat.sync(state)
	for district: String in Empire.DISTRICTS:
		if Empire.holds(sim, district) and state.heat_by.has(district):
			state.heat_by[district] = mini(100, int(state.heat_by[district]) + BENT_HEAT)
	state.heat = DistrictHeat.top(state.heat_by)


## A whole outfit for `rival`'s slot, from `from_seed`: generation `gen` (0 keeps the slot's old name).
static func _outfit(rival: String, gen: int, style: String, from_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = from_seed
	var display: String = Empire.RIVALS[rival].name if gen == 0 else _outfit_name(rng)
	var boss := {name = _person_name(rng), seed = rng.randi_range(0, 1 << 20)}
	var lts := []
	for i in LIEUTENANTS:
		lts.append({name = _person_name(rng), seed = rng.randi_range(0, 1 << 20), alive = true})
	return {display_name = display, boss = boss, lieutenants = lts, strength = STRENGTH, style = style,
		broken_day = -1, gen = gen, stash_ready = 0}


static func _person_name(rng: RandomNumberGenerator) -> String:
	return "%s%s %s%s" % [FIRST_A[rng.randi() % FIRST_A.size()], FIRST_B[rng.randi() % FIRST_B.size()],
		LAST_A[rng.randi() % LAST_A.size()], LAST_B[rng.randi() % LAST_B.size()]]


static func _outfit_name(rng: RandomNumberGenerator) -> String:
	if rng.randi() % 2 == 0:
		return "the %s%s family" % [LAST_A[rng.randi() % LAST_A.size()], LAST_B[rng.randi() % LAST_B.size()]]
	return "the %s %s" % [OUTFIT_A[rng.randi() % OUTFIT_A.size()], OUTFIT_B[rng.randi() % OUTFIT_B.size()]]


## One outfit from a save, every field checked and typed, or {} when it can't be read.
static func _read_outfit(o: Dictionary) -> Dictionary:
	var boss: Variant = o.get("boss")
	var lts: Variant = o.get("lieutenants")
	if not (o.get("display_name") is String and boss is Dictionary and boss.get("name") is String and _number(boss.get("seed"))
			and lts is Array and lts.size() == LIEUTENANTS and _number(o.get("strength")) and o.get("style") in STYLES
			and _number(o.get("broken_day"))):
		return {}
	var people := []
	for lt: Variant in lts:
		if not (lt is Dictionary and lt.get("name") is String and _number(lt.get("seed")) and lt.get("alive") is bool):
			return {}
		people.append({name = lt.name, seed = int(lt.seed), alive = lt.alive})
	return {display_name = o.display_name, boss = {name = boss.name, seed = int(boss.seed)}, lieutenants = people,
		strength = clampi(int(o.strength), 0, STRENGTH), style = o.style, broken_day = int(o.broken_day),
		gen = maxi(0, int(o.get("gen", 0))) if _number(o.get("gen")) else 0,
		stash_ready = int(o.stash_ready) if _number(o.get("stash_ready")) else 0}


static func _number(v: Variant) -> bool:
	return v is int or v is float
