class_name CityCars
extends RefCounted
## Come Up's modern cars, registered with the engine's CarSpecs. Each starts from the engine's
## boxy hatchback, takes today's look (MODERN) and changes size, stats and style. HustlerOps.CAR_TIERS
## says what each is worth.

const BASE := &"hranatka"
const MODERN := {
	shape = {shoulder = 0.18},
	style = {bumper = &"body", head = &"slim", paint = &"car_paint_modern", rim_radius = 0.24, rim = Color("2a2c30")},
}
## kind -> what changes from BASE; shape and style keys are merged over the base's.
const CHANGES := {
	# Twenty-year-old hatchback, faded and rattly.
	&"beater": {
		name = "Beater", mass = 980.0, top_speed = 38.0, engine_force = 4400.0,
		body = Vector3(1.66, 0.78, 3.9), cabin = Vector3(1.52, 0.62, 2.1), cabin_offset = 0.3,
		wheelbase = 2.5, track = 1.42,
		shape = {nose_drop = 0.3, nose_len = 0.45, screen = 0.65, rear_screen = 0.15, shoulder = 0.14},
		style = {bumper = &"black", head = &"rect", rim_radius = 0.205, rim = Color("6e7072"), hub = Color("2a2a2a"), holes = 4},
	},
	# Long estate, the family hauler.
	&"estate": {
		name = "Estate", mass = 1350.0, top_speed = 44.0, engine_force = 5600.0,
		body = Vector3(1.78, 0.8, 4.7), cabin = Vector3(1.62, 0.64, 2.9), cabin_offset = 0.45,
		wheelbase = 2.8, track = 1.52,
		shape = {nose_drop = 0.3, nose_len = 1.0, tail_drop = 0.08, tail_len = 0.15, screen = 0.75, rear_screen = 0.1},
		style = {grille = &"bars", rim = Color("a8aaac"), hub = Color("3a3a3a"), holes = 5},
	},
	# Mid-size saloon with a proper boot.
	&"sedan": {
		name = "Sedan", mass = 1450.0, top_speed = 50.0, engine_force = 6400.0,
		body = Vector3(1.82, 0.78, 4.8), cabin = Vector3(1.62, 0.6, 2.4), cabin_offset = 0.1,
		wheelbase = 2.85, track = 1.56,
		shape = {nose_drop = 0.32, nose_len = 1.0, tail_drop = 0.2, tail_len = 0.7, screen = 0.85, rear_screen = 0.6},
		style = {grille = &"bars", rear_wiper = false, tail = Vector2(0.4, 0.1), rim = Color("c4c6c8"), hub = Color("c4c6c8"), holes = 5},
	},
	# Compact panel van, tall and slab-sided.
	&"van": {
		name = "Van", mass = 1800.0, top_speed = 40.0, engine_force = 6800.0,
		body = Vector3(1.9, 1.15, 4.6), cabin = Vector3(1.8, 0.7, 3.6), cabin_offset = 0.35,
		wheelbase = 2.9, track = 1.62,
		shape = {nose_drop = 0.35, nose_len = 0.5, tail_drop = 0.02, tail_len = 0.05, screen = 0.7, rear_screen = 0.02},
		style = {rear_doors = false, grille = &"bars", rear_wiper = false, rim = Color("3a3a3a"), hub = Color("8e9092")},
	},
	# Big high-riding SUV.
	&"suv": {
		name = "SUV", mass = 2300.0, top_speed = 52.0, engine_force = 9000.0,
		body = Vector3(1.96, 1.0, 4.85), cabin = Vector3(1.78, 0.68, 2.9), cabin_offset = 0.3,
		wheelbase = 2.95, track = 1.66,
		shape = {nose_drop = 0.25, nose_len = 0.9, tail_drop = 0.06, tail_len = 0.12, screen = 0.8, rear_screen = 0.2},
		style = {grille = &"bars", tail = Vector2(0.36, 0.1), rim = Color("2a2a2c"), hub = Color("c8cacc"), holes = 5},
	},
	# Low two-door sports coupe.
	&"coupe": {
		name = "Coupe", mass = 1500.0, top_speed = 68.0, engine_force = 11000.0, drive = &"rear",
		body = Vector3(1.88, 0.66, 4.5), cabin = Vector3(1.56, 0.5, 1.9), cabin_offset = -0.2,
		wheelbase = 2.65, track = 1.6,
		shape = {nose_drop = 0.4, nose_len = 1.0, tail_drop = 0.25, tail_len = 0.6, screen = 1.0, rear_screen = 0.9},
		style = {rear_doors = false, grille = &"badge", rear_wiper = false, tail = Vector2(0.45, 0.08),
			rim = Color("d8dadc"), hub = Color("b02020"), holes = 5},
	},
}


## Registers every car above; returns false (after CarSpecs pushed why) if one is malformed.
static func register_all() -> bool:
	var base := CarSpecs.get_spec(BASE)
	for kind: StringName in CHANGES:
		var spec := base.duplicate(true)
		for change: Dictionary in [MODERN, CHANGES[kind]]:
			for key: String in change:
				if spec[key] is Dictionary:
					spec[key].merge(change[key], true)
				else:
					spec[key] = change[key]
		if not CarSpecs.register(kind, spec):
			return false
	return true
