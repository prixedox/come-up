class_name Gigs
extends SimModule
## Side jobs played out in the world: one gig at a time, started, then finished (paid by how
## clean it went) or failed. The world job that runs a gig sends gig_start, gig_finish and
## gig_fail; this keeps the books, the heat and each gig's cooldown. Block "gigs":
## {active: {gig, started} or {}, cooldown_until: {gig: minute}, done: {gig: count}}.

## Gig id -> {name, pay_min, pay_max, pay_clean: bool (pays clean cash, not dirty), heat (added
## when finished), cooldown_minutes (from finishing to the next start), rep (street rep it is
## worth, added and carried on gig_done), racket (the earnings it counts to: one of SAVED_RACKETS),
## needs (optional: a HustlerState bool field such as "has_flat", "business:<id>", "biz:<id>" (owned
## and not torched, Biz.working), "story:<contact>", "case:<what>" (CaseFile.needs),
## "<ClassName>.<static method>" (called with the sim) or a HustlerSim method name returning bool),
## needs_text (optional refusal), minutes (optional: how long it may run before it fails as late,
## default DEFAULT_MINUTES), bonus_clean (optional: clean cash paid on top, whatever the pay), max_mult
## (optional: the most a gig_finish's extra.mult may multiply the pay by, default 1.0),
## clean_pay_needs (optional: a need as in `needs`; while it is met, gig_finish with clean_pay true
## pays clean cash), pay_by (optional: the class_name of a script whose static pay(extra: Dictionary,
## clean: float) -> int pays the gig instead of the pay range; below 0 refuses the finish)}.
## Later systems add their gigs here.
const LIST := {
	# BizJob: the pizzeria's special orders, a box to a drop within 8 minutes of play.
	"pizza_drop": {name = "Pizza drop", pay_min = 250, pay_max = 600, pay_clean = false, bonus_clean = 120, heat = 2,
		cooldown_minutes = 120, rep = 5, racket = "jobs", needs = "biz:pizzeria", minutes = 480,
		needs_text = "Only the pizzeria's own drivers take its special orders, and it has to be open."},
	# CaseFile: the task force's witness, leaned on at their door (EvidenceJob).
	"silence_witness": {name = "Lean on the witness", pay_min = 0, pay_max = 0, pay_clean = false, heat = 3,
		cooldown_minutes = 0, rep = 2, racket = "jobs", needs = "case:witness",
		needs_text = "Nobody's talking to the task force about you. Yet.", minutes = 120},
	# CaseFile: break into the precinct's records room by night and lose the file (EvidenceJob).
	"lose_evidence": {name = "Lose the evidence", pay_min = 0, pay_max = 0, pay_clean = false, heat = 5,
		cooldown_minutes = 0, rep = 6, racket = "jobs", needs = "case:indicted",
		needs_text = "No indictment, no file worth losing.", minutes = 90},
	# Driving gigs (GetawayJob, FareJob). A game minute is a real second, so their minutes are generous.
	"getaway": {name = "Getaway job", pay_min = 1500, pay_max = 4000, pay_clean = false, heat = 10, cooldown_minutes = 360,
		rep = 30, racket = "jobs", needs = "layer_won", minutes = 600,
		needs_text = "Nobody trusts a nobody behind the wheel of a getaway. Get the shark off your back first."},
	"fare": {name = "Hot fare", pay_min = 80, pay_max = 400, pay_clean = false, heat = 0, cooldown_minutes = 20, rep = 0,
		racket = "jobs", minutes = 300, max_mult = 1.8, clean_pay_needs = "business:taxi"},
	# HijackJob: stop Kovac's tipped box truck, take it, sell the load to a buyer (Cargo pays).
	"hijack": {name = "Cargo truck hijack", pay_min = 0, pay_max = 0, pay_clean = false, heat = 14,
		cooldown_minutes = 720, rep = 50, racket = "heists", needs = "Cargo.offered", minutes = 300, pay_by = "Cargo",
		needs_text = "Nobody's tipped you off about a truck. Kovac knows drivers, once you've done his armoured van."},
}
## How long an active gig may run when its entry doesn't say: a gig left behind (a player gone, a
## save loaded mid-run) fails late instead of blocking every other gig.
const DEFAULT_MINUTES := 240
## The earnings keys a save can hold (HustlerState.from_dict refuses others); a gig with any other
## racket counts as "jobs".
const SAVED_RACKETS: Array[String] = ["cars", "fake_cash", "jobs", "drugs", "heists", "territory", "smuggling", "racing", "burglary"]

## Gigs used instead of LIST while not empty: tests put their own here (e.g. a "test_gig"), so
## no test data ships in LIST.
static var list_override := {}
## Scripts named by class_name (pay_by, "<Class>.<method>" needs), looked up once each.
static var _scripts := {}


## The gigs in play.
static func list() -> Dictionary:
	return list_override if not list_override.is_empty() else LIST


func key() -> String:
	return "gigs"


func fresh() -> Dictionary:
	return {active = {}, cooldown_until = {}, done = {}}


func read(d: Dictionary) -> bool:
	var active: Variant = d.get("active", {})
	var cooldowns: Variant = d.get("cooldown_until", {})
	var done: Variant = d.get("done", {})
	if not (active is Dictionary and cooldowns is Dictionary and done is Dictionary):
		return false
	if not active.is_empty():
		if not (active.get("gig") is String and (active.get("started") is float or active.get("started") is int)):
			return false
		active = {gig = active.gig, started = int(active.started)}
	for table: Dictionary in [cooldowns, done]:
		for id: Variant in table.keys():
			if not (id is String and (table[id] is float or table[id] is int)):
				return false
			table[id] = int(table[id])
	d.active = active
	d.cooldown_until = cooldowns
	d.done = done
	return true


func ops() -> Array[String]:
	return ["gig_start", "gig_finish", "gig_fail"]


func apply(sim: HustlerSim, name: String, op: Dictionary) -> String:
	var id: Variant = op.get("gig")
	if not (id is String and list().has(id)):
		return "no gig called %s" % str(id)
	var g: Dictionary = data(sim, key())
	match name:
		"gig_start":
			return _start(sim, g, id)
		"gig_finish":
			var clean: Variant = op.get("clean", 1.0)
			if not ((clean is float or clean is int) and clean >= 0.0 and clean <= 1.0):
				return "gig_finish needs how clean it went, 0..1, got %s" % str(clean)
			var extra: Variant = op.get("extra", {})
			if not extra is Dictionary:
				return "gig_finish's extra must be a dictionary, got %s" % str(extra)
			var mult: Variant = extra.get("mult", 1.0)
			if not ((mult is float or mult is int) and mult >= 0.0):
				return "gig_finish's extra.mult must be a number, got %s" % str(mult)
			var entry: Dictionary = list()[id]
			var clean_pay: bool = op.get("clean_pay", false) is bool and op.get("clean_pay", false) and entry.has("clean_pay_needs") \
				and _needs_met(sim, str(entry.clean_pay_needs))
			return _finish(sim, g, id, float(clean), clampf(float(mult), 1.0, maxf(1.0, float(entry.get("max_mult", 1.0)))), clean_pay,
				extra)
		_:
			if g.active.get("gig") != id:
				return "%s isn't under way." % list()[id].name
			g.active = {}
			sim.events.append({ev = "gig_failed", gig = id, name = list()[id].name})
			return ""


func minute(sim: HustlerSim) -> void:
	var g: Dictionary = data(sim, key())
	if g.active.is_empty():
		return
	var entry: Dictionary = list().get(g.active.gig, {})
	if sim.state.minute >= g.active.started + int(entry.get("minutes", DEFAULT_MINUTES)):
		sim.events.append({ev = "gig_failed", gig = g.active.gig, name = entry.get("name", g.active.gig), late = true})
		g.active = {}


func view(sim: HustlerSim) -> Dictionary:
	var g: Dictionary = data(sim, key())
	var gigs := {}
	for id: String in list():
		var entry: Dictionary = list()[id]
		gigs[id] = {name = entry.name, ready_at = int(g.cooldown_until.get(id, 0)), open = _blocker(sim, g, id) == "",
			pay_min = entry.pay_min, pay_max = entry.pay_max, done = int(g.done.get(id, 0))}
	var active := ""
	var due := -1
	if not g.active.is_empty():
		active = g.active.gig
		due = g.active.started + int(list().get(active, {}).get("minutes", DEFAULT_MINUTES))
	return {active = active, due = due, started = int(g.active.get("started", -1)), list = gigs}


## Why gig `id` can't start now, or "".
func _blocker(sim: HustlerSim, g: Dictionary, id: String) -> String:
	var entry: Dictionary = list()[id]
	if not g.active.is_empty():
		return "Finish the %s first." % list().get(g.active.gig, {}).get("name", "gig under way")
	if sim.state.minute < int(g.cooldown_until.get(id, 0)):
		return "Nothing on that front till %s." % _clock(int(g.cooldown_until[id]))
	if not _needs_met(sim, str(entry.get("needs", ""))):
		return str(entry.get("needs_text", "That work isn't offered to you yet."))
	return ""


func _start(sim: HustlerSim, g: Dictionary, id: String) -> String:
	var why := _blocker(sim, g, id)
	if why != "":
		return why
	g.active = {gig = id, started = sim.state.minute}
	sim.events.append({ev = "gig_started", gig = id, name = list()[id].name, started = sim.state.minute})
	return ""


## Pays gig `id`: its pay_by script's pay(extra, clean), or a roll between pay_min and pay_max, times
## `clean` and `mult` (a bonus up to the entry's max_mult); in clean cash when the entry pays clean or
## `clean_pay` (its clean_pay_needs met).
func _finish(sim: HustlerSim, g: Dictionary, id: String, clean: float, mult := 1.0, clean_pay := false,
		extra := {}) -> String:
	if g.active.get("gig") != id:
		return "%s isn't under way." % list()[id].name
	var entry: Dictionary = list()[id]
	var pay := 0
	var pay_by := script_of(str(entry.get("pay_by", "")))
	if pay_by != null:
		pay = int(pay_by.call("pay", extra, clean))
		if pay < 0:
			return "Nobody there buys that."
	else:
		pay = roundi(sim._roll(int(entry.pay_min), maxi(int(entry.pay_min), int(entry.pay_max))) * clean * mult)
	var paid_clean: bool = entry.get("pay_clean", false) or clean_pay
	var racket: String = entry.get("racket", "jobs")
	if not racket in SAVED_RACKETS:
		racket = "jobs"
	if paid_clean:
		sim.state.clean_cash += pay
		sim.state.earned[racket] = sim.state.earned.get(racket, 0) + pay
	else:
		sim._earn(racket, pay)
	var bonus := int(entry.get("bonus_clean", 0))
	sim.state.clean_cash += bonus
	if int(entry.get("heat", 0)) > 0:
		sim._add_heat(int(entry.heat))
	g.active = {}
	g.cooldown_until[id] = sim.state.minute + int(entry.get("cooldown_minutes", 0))
	g.done[id] = int(g.done.get(id, 0)) + 1
	Rep.add(sim, int(entry.get("rep", 0)))
	sim.events.append({ev = "gig_done", gig = id, name = entry.name, pay = pay, clean_cash = paid_clean,
		rep = int(entry.get("rep", 0)), bonus_clean = bonus, extra = extra.duplicate(true)})
	return ""


## Whether the state meets a gig's `needs` (see LIST).
static func _needs_met(sim: HustlerSim, needs: String) -> bool:
	if needs == "":
		return true
	if needs.begins_with("business:"):
		return needs.trim_prefix("business:") in sim.state.businesses
	if needs.begins_with("biz:"):
		return Biz.working(sim, needs.trim_prefix("biz:"))
	if needs.begins_with("story:"):
		return sim.story_met(needs.trim_prefix("story:"))
	if needs.begins_with("case:"):
		return CaseFile.needs(sim, needs.trim_prefix("case:"))
	if needs.contains("."):
		var by := script_of(needs.get_slice(".", 0))
		if by != null:
			return by.call(needs.get_slice(".", 1), sim) == true
	var field: Variant = sim.state.get(needs)
	if field is bool:
		return field
	if sim.has_method(needs):
		return sim.call(needs) == true
	push_error("Gigs: unknown need %s" % needs)
	return false


## The script whose class_name is `class_id`, or null ("" or no such class).
static func script_of(class_id: String) -> Script:
	if class_id == "":
		return null
	if not _scripts.has(class_id):
		_scripts[class_id] = null
		for c: Dictionary in ProjectSettings.get_global_class_list():
			if String(c["class"]) == class_id:
				_scripts[class_id] = load(String(c["path"]))
				break
		if _scripts[class_id] == null:
			push_error("Gigs: no class called %s" % class_id)
	return _scripts[class_id]


static func _clock(minute: int) -> String:
	var m := minute % HustlerConfig.MINUTES_PER_DAY
	return "day %d, %02d:%02d" % [minute / HustlerConfig.MINUTES_PER_DAY + 1, m / 60, m % 60]
