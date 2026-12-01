class_name FightRing
extends SimModule
## The underground fight ring in a basement at the docks (plans/18-full-game-pass.md, fight-ring): a
## ladder of LADDER.size() fighters the crew climbs one bare-knuckle fight at a time, one fight a night
## between NIGHT_FROM and NIGHT_UNTIL. The fighter puts a stake in escrow with fight_start; the other
## players may back them with fight_bet; FightJob, on the fighter's machine, reports fight_result. A win
## pays the stake twice over plus the opponent's purse, moves the crew a rung up, and is worth rep (and a
## little heat); a loss takes the stake and the bets. Nobody dies in the ring: a beaten fighter is
## stopped and patched up. Block "fights": {rank: 0..LADDER.size() (rungs beaten), wins, losses,
## last_night: the night (night_of) of the last fight, -1 for never, active: {} or {fighter: profile id,
## name, stake, started: minute, bets: [{player, name, stake}]}}.

## The ladder, lowest first: original fighters, each tougher than the last. health_mult and damage_mult
## scale an opponent's Pedestrian (FightJob); seed picks the body; purse is paid on top of the stake.
const LADDER: Array[Dictionary] = [
	{name = "Lenny 'Doorstop' Varga", seed = 911, health_mult = 0.8, damage_mult = 0.8, purse = 200},
	{name = "Milo the Mule", seed = 1423, health_mult = 1.0, damage_mult = 0.95, purse = 400},
	{name = "Quickhands Sasha", seed = 2087, health_mult = 1.2, damage_mult = 1.05, purse = 700},
	{name = "Big Dobro", seed = 3319, health_mult = 1.45, damage_mult = 1.15, purse = 1100},
	{name = "Iron Kastor", seed = 4561, health_mult = 1.7, damage_mult = 1.3, purse = 1700},
	{name = "Vala the Knot", seed = 5737, health_mult = 1.95, damage_mult = 1.45, purse = 2500},
	{name = "The Ferryman", seed = 6823, health_mult = 2.2, damage_mult = 1.6, purse = 3800},
	{name = "Old Grom", seed = 7951, health_mult = 2.4, damage_mult = 1.8, purse = 6000},
]
const KEY := "fights"
## The stake a fighter may put up, in dollars; a bet is at most as much.
const MAX_STAKE := 2000
## Night hours the basement runs (hour of the day): from NIGHT_FROM to NIGHT_UNTIL, over midnight.
const NIGHT_FROM := 21
const NIGHT_UNTIL := 4
## A win: the stake back times this, plus the purse.
const STAKE_PAYS := 2
## A backer's bet on the winner pays the stake times this (in tenths, so it stays an int).
const BET_PAYS_TENTHS := 18
## A win's rep: REP_BASE plus REP_PER_RANK for each rung climbed (the new rank).
const REP_BASE := 15
const REP_PER_RANK := 5
## Heat a win adds at the docks: people talk about a fighter on the up.
const WIN_HEAT := 1
## A fight still open this many minutes after it started (the fighter gone, the game reloaded) is
## called off as forfeit: the stake stays with the house, the bets are handed back.
const FORFEIT_MINUTES := 120
## The district the ring is in, for the heat.
const DISTRICT := "docks"


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {rank = 0, wins = 0, losses = 0, last_night = -1, active = {}}


func read(d: Dictionary) -> bool:
	for field: String in ["rank", "wins", "losses", "last_night"]:
		var v: Variant = d.get(field, fresh()[field])
		if not (v is int or v is float):
			return false
		d[field] = int(v)
	d.rank = clampi(d.rank, 0, LADDER.size())
	d.wins = maxi(0, d.wins)
	d.losses = maxi(0, d.losses)
	var active: Variant = d.get("active", {})
	if not active is Dictionary:
		return false
	if not active.is_empty():
		if not (active.get("fighter") is String and _number(active.get("stake")) and _number(active.get("started"))
				and active.get("bets", []) is Array):
			return false
		var bets: Array = []
		for b: Variant in active.get("bets", []):
			if not (b is Dictionary and b.get("player") is String and _number(b.get("stake"))):
				return false
			bets.append({player = b.player, name = str(b.get("name", "")), stake = int(b.stake)})
		active = {fighter = active.fighter, name = str(active.get("name", "")), stake = int(active.stake),
			started = int(active.started), bets = bets}
	d.active = active
	return true


func ops() -> Array[String]:
	return ["fight_start", "fight_bet", "fight_result"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var f: Dictionary = data(sim, KEY)
	var who: String = op.player if op.get("player") is String else ""
	var who_name: String = str(op.get("player_name", "")) if str(op.get("player_name", "")) != "" else "Your fighter"
	match name:
		"fight_start":
			var stake: Variant = op.get("stake", 0)
			if not (stake is int or stake is float) or int(stake) != stake or stake < 0 or stake > MAX_STAKE:
				return "A stake is $0 to $%d, got %s." % [MAX_STAKE, str(stake)]
			var why := blocker(sim)
			if why != "":
				return why
			if sim.state.dirty_cash < int(stake):
				return "You don't have $%d to put up." % int(stake)
			sim.state.dirty_cash -= int(stake)
			f.last_night = night_of(sim.state.minute)
			f.active = {fighter = who, name = who_name, stake = int(stake), started = sim.state.minute, bets = []}
			var opp := opponent(f.rank)
			sim.events.append({ev = "fight_started", fighter = who, name = who_name, stake = int(stake),
				opponent = opp.name, purse = opp.purse, rung = mini(f.rank, LADDER.size() - 1) + 1})
			return ""
		"fight_bet":
			if f.active.is_empty():
				return "There's no fight on to bet on."
			if op.get("on") != f.active.fighter:
				return "That's not who's in the ring."
			if who != "" and who == f.active.fighter:
				return "The fighter's money is already on the fight."
			for b: Dictionary in f.active.bets:
				if b.player == who:
					return "You've already got $%d on this fight." % b.stake
			var stake: Variant = op.get("stake", 0)
			if not (stake is int or stake is float) or int(stake) != stake or stake <= 0 or stake > MAX_STAKE:
				return "A bet is $1 to $%d, got %s." % [MAX_STAKE, str(stake)]
			if sim.state.dirty_cash < int(stake):
				return "You don't have $%d to bet." % int(stake)
			sim.state.dirty_cash -= int(stake)
			f.active.bets.append({player = who, name = who_name, stake = int(stake)})
			sim.events.append({ev = "fight_bet", name = who_name, fighter = f.active.name, stake = int(stake)})
			return ""
		_:
			if f.active.is_empty():
				return "There's no fight on."
			if f.active.fighter != "" and who != f.active.fighter:
				return "Only the fighter in the ring can call the fight."
			if not op.get("won") is bool:
				return "fight_result needs won: true or false, got %s." % str(op.get("won"))
			_settle(sim, f, op.won)
			return ""


func minute(sim: HustlerSim) -> void:
	var f: Dictionary = data(sim, KEY)
	if f.active.is_empty() or sim.state.minute < int(f.active.started) + FORFEIT_MINUTES:
		return
	var refunded := 0
	for b: Dictionary in f.active.bets:
		sim.state.dirty_cash += int(b.stake)
		refunded += int(b.stake)
	sim.events.append({ev = "fight_forfeit", name = f.active.name, stake = f.active.stake, refunded = refunded})
	f.losses += 1
	f.active = {}


func view(sim: HustlerSim) -> Dictionary:
	var f: Dictionary = data(sim, KEY)
	var opp := opponent(f.rank)
	var active := {}
	if not f.active.is_empty():
		var backed := 0
		for b: Dictionary in f.active.bets:
			backed += int(b.stake)
		active = {fighter = f.active.fighter, name = f.active.name, stake = f.active.stake, started = f.active.started,
			bettors = f.active.bets.map(func(b: Dictionary) -> String: return b.player), backed = backed}
	return {rank = f.rank, rungs = LADDER.size(), wins = f.wins, losses = f.losses, open = is_night(sim.state.minute),
		fought_tonight = f.last_night == night_of(sim.state.minute), blocker = blocker(sim), active = active,
		next = {name = opp.name, seed = opp.seed, health_mult = opp.health_mult, damage_mult = opp.damage_mult,
			purse = opp.purse, rung = mini(f.rank, LADDER.size() - 1) + 1}, champion = f.rank >= LADDER.size()}


## Why a fight can't start now, or "".
func blocker(sim: HustlerSim) -> String:
	var f: Dictionary = data(sim, KEY)
	if not is_night(sim.state.minute):
		return "The basement only fights at night, %02d:00 to %02d:00." % [NIGHT_FROM, NIGHT_UNTIL]
	if not f.active.is_empty():
		return "%s is in the ring already." % f.active.name
	if f.last_night == night_of(sim.state.minute):
		return "One fight a night: the crowd's had its blood. Come back tomorrow night."
	return ""


## The fighter the crew meets after `rank` rungs: the next on the ladder, or the champion again once
## every rung is beaten.
static func opponent(rank: int) -> Dictionary:
	return LADDER[clampi(rank, 0, LADDER.size() - 1)]


## Whether game minute `minute` falls in the ring's night.
static func is_night(minute: int) -> bool:
	var hour := (minute % HustlerConfig.MINUTES_PER_DAY) / 60
	return hour >= NIGHT_FROM or hour < NIGHT_UNTIL


## The night `minute` belongs to: an evening and the small hours after it share one number (0 for the
## small hours of the first day), so "once a night" doesn't reset at midnight.
static func night_of(minute: int) -> int:
	return (minute + (24 - NIGHT_FROM) * 60) / HustlerConfig.MINUTES_PER_DAY


## Pays out or takes the fight just called, and closes it.
func _settle(sim: HustlerSim, f: Dictionary, won: bool) -> void:
	var a: Dictionary = f.active
	var opp := opponent(f.rank)
	var bets_paid := 0
	if won:
		var stake: int = a.stake
		# The stake back is the crew's own money; only what's on top counts as earned.
		sim.state.dirty_cash += stake
		sim._earn("jobs", stake * (STAKE_PAYS - 1) + int(opp.purse))
		for b: Dictionary in a.bets:
			var pay: int = int(b.stake) * BET_PAYS_TENTHS / 10
			sim.state.dirty_cash += int(b.stake)
			sim._earn("jobs", pay - int(b.stake))
			bets_paid += pay
		var was: int = f.rank
		f.rank = mini(f.rank + 1, LADDER.size())
		f.wins += 1
		var rep: int = REP_BASE + REP_PER_RANK * f.rank
		Rep.add(sim, rep)
		sim._add_heat(WIN_HEAT, DISTRICT)
		sim.events.append({ev = "fight_won", name = a.name, opponent = opp.name, pay = stake * STAKE_PAYS + int(opp.purse),
			purse = opp.purse, bets_paid = bets_paid, rep = rep, rank = f.rank, rungs = LADDER.size(),
			climbed = f.rank > was, champion = f.rank >= LADDER.size()})
	else:
		var lost := 0
		for b: Dictionary in a.bets:
			lost += int(b.stake)
		f.losses += 1
		sim.events.append({ev = "fight_lost", name = a.name, opponent = opp.name, stake = a.stake, bets_lost = lost})
	f.active = {}


static func _number(v: Variant) -> bool:
	return v is int or v is float
