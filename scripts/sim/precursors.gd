class_name Precursors
extends SimModule
## Cook precursors lifted off the pharmacy's back-room shelves (Heists "pharmacy"): a stash of boxes,
## one set out on the bench at a time. A box set out (use_precursor) makes the next cook cost half its
## ingredients and come out cleaner; the cook spends it. Block "precursors": {units: boxes in the
## stash, armed: a box is on the bench for the next cook}.

const KEY := "precursors"
## The heist whose finale fills the stash, and the boxes a clean run (all its shelves) brings.
const HEIST := "pharmacy"
const FULL_HAUL := 6
## What a box on the bench does to the next cook.
const BONUS := {cost_mult = 0.5, quality_add = 0.15}
## What a cook gets with no box set out.
const NONE := {cost_mult = 1.0, quality_add = 0.0}


func key() -> String:
	return KEY


func fresh() -> Dictionary:
	return {units = 0, armed = false}


func read(d: Dictionary) -> bool:
	var units: Variant = d.get("units", 0)
	var armed: Variant = d.get("armed", false)
	if not ((units is int or units is float) and armed is bool):
		return false
	d.units = maxi(0, int(units))
	d.armed = armed
	return true


func ops() -> Array[String]:
	return ["use_precursor"]


## use_precursor {}: sets a box out on the bench for the next cook.
func apply(sim: HustlerSim, _name: String, _op: Dictionary) -> String:
	var d := SimModule.data(sim, KEY)
	if d.armed:
		return "There's a box of precursors on the bench already: cook with it first."
	if d.units <= 0:
		return "No precursors in the stash. The pharmacy's back room has them."
	d.units -= 1
	d.armed = true
	sim.events.append({ev = "precursor_armed", units = d.units})
	return ""


## The pharmacy's finale fills the stash by the share of shelves cleared.
func on_op(sim: HustlerSim, op: Dictionary) -> void:
	var d := SimModule.data(sim, KEY)
	match op.get("op"):
		"heist_finish":
			if op.get("heist") != HEIST:
				return
			var got := roundi(FULL_HAUL * clampf(float(op.get("clean", 0.0)), 0.0, 1.0))
			if got <= 0:
				return
			d.units += got
			sim.events.append({ev = "precursors_taken", units = got, total = d.units})


func view(sim: HustlerSim) -> Dictionary:
	var d := SimModule.data(sim, KEY)
	return {units = d.units, armed = d.armed}


## What the next cook gets from the bench: BONUS while a box is set out, else NONE. Spent (spend()) by
## HustlerSim.start_cook once the cook is paid for, so a cook refused for want of cash keeps the box out,
## and a crew cook (Lab) uses it up as the player's does.
static func cook_bonus(sim: HustlerSim) -> Dictionary:
	var block: Variant = sim.state.ext.get(KEY)
	return BONUS if block is Dictionary and block.get("armed", false) else NONE


## Uses up the box set out on the bench, if any: the cook that got cook_bonus has started.
static func spend(sim: HustlerSim) -> void:
	var block: Variant = sim.state.ext.get(KEY)
	if block is Dictionary and block.get("armed", false):
		block.armed = false
		sim.events.append({ev = "precursor_used"})
