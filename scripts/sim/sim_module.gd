class_name SimModule
extends RefCounted
## One self-contained simulation system that keeps its state in its own block of the save
## (HustlerState.ext[key()]) and takes its own requests. A new system is a new file extending
## this, plus one entry in SimModules.all(): no edits to HustlerSim, HustlerOps or HustlerState.
## Every method has an empty default; override what the system needs. Runs on the host only.


## The block's name in HustlerState.ext and in the view's ext. Unique, never changed once saved.
func key() -> String:
	return ""


## The block a new game, or a save from before this module, starts with. JSON-safe data only.
func fresh() -> Dictionary:
	return {}


## Checks a block loaded from a save (outside data: check every field). It may normalise `d` in
## place (JSON numbers come back as floats). False drops the block, so the module starts fresh.
func read(_d: Dictionary) -> bool:
	return true


## The request names this module answers. They must not clash with HustlerOps.OPS or another
## module's.
func ops() -> Array[String]:
	return []


## Applies request `name` (one of ops()). Returns "" when applied, else why it was refused. The op
## comes from a player, maybe a guest: every field is checked here.
func apply(_sim: HustlerSim, _name: String, _op: Dictionary) -> String:
	return "nobody answers %s" % _name


## After any request was applied, this module's or not.
func on_op(_sim: HustlerSim, _op: Dictionary) -> void:
	pass


## Once per in-game minute, before a new day starts at midnight.
func minute(_sim: HustlerSim) -> void:
	pass


## At the start of each in-game day, after the Boss layer's day.
func new_day(_sim: HustlerSim) -> void:
	pass


## What presentation (and guests, through the view) may see of this module. JSON-safe.
func view(_sim: HustlerSim) -> Dictionary:
	return {}


## Module `key`'s block in the state, made from its fresh() when the state has none yet.
static func data(sim: HustlerSim, key: String) -> Dictionary:
	if not sim.state.ext.get(key) is Dictionary:
		var module := SimModules.by_key(key)
		sim.state.ext[key] = module.fresh() if module != null else {}
	return sim.state.ext[key]
