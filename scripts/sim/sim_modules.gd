class_name SimModules
extends RefCounted
## The registry of SimModules: the one list a new system is added to, and the calls HustlerSim,
## HustlerOps, HustlerState and Main make to reach every module.

static var _all: Array[SimModule] = []


## Every module, in a fixed order (it is the order their hooks run in). Add one entry per system.
static func all() -> Array[SimModule]:
	if _all.is_empty():
		_all.assign([
			Gigs.new(),
			RivalMoves.new(),
			Director.new(),
			HeistPlans.new(),
			Skills.new(),
			Customers.new(),
			Biz.new(),
			Lab.new(),
			Properties.new(),
			CaseFile.new(),
			Rivals.new(),
			Turf.new(),
			Arms.new(),
			Informant.new(),
			Protection.new(),
			Precursors.new(),
			Wardrobe.new(),
			HintsState.new(),
			FightRing.new(),
			Garage.new(),
			Cons.new(),
			Recipes.new(),
			Ledger.new(),
			LostCash.new(),
		])
	return _all


## The module whose block is `key`, or null.
static func by_key(key: String) -> SimModule:
	for module in all():
		if module.key() == key:
			return module
	return null


## Every request name the modules answer.
static func ops() -> Array[String]:
	var out: Array[String] = []
	for module in all():
		out.append_array(module.ops())
	return out


## The module that answers request `op_name`, or null.
static func owner_of(op_name: String) -> SimModule:
	for module in all():
		if op_name in module.ops():
			return module
	return null


static func new_day(sim: HustlerSim) -> void:
	for module in all():
		module.new_day(sim)


static func minute(sim: HustlerSim) -> void:
	for module in all():
		module.minute(sim)


static func on_op(sim: HustlerSim, op: Dictionary) -> void:
	for module in all():
		module.on_op(sim, op)


## {key: that module's view} for every module.
static func view(sim: HustlerSim) -> Dictionary:
	var out := {}
	for module in all():
		out[module.key()] = module.view(sim)
	return out


## The ext block of a save, checked: a block its module can't read is dropped (that module
## starts fresh) with a warning. A block no module claims is kept as it is, so a save opened by an
## older build doesn't lose a newer system's state.
static func read_ext(d: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in d:
		var block: Variant = d[key]
		var module := SimModules.by_key(str(key))
		if module == null:
			out[str(key)] = block
			continue
		if not (block is Dictionary and module.read(block)):
			push_warning("SimModules: save block %s is unreadable (%s), starting it fresh" % [str(key), str(block)])
			continue
		out[str(key)] = block
	return out
