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
		name = "Beater", mass = 980.0, top_speed = 36.0, engine_force = 3300.0,
		body = Vector3(1.66, 0.78, 3.9), cabin = Vector3(1.52, 0.62, 2.1), cabin_offset = 0.3,
		wheelbase = 2.5, track = 1.42,
		shape = {nose_drop = 0.3, nose_len = 0.45, screen = 0.65, rear_screen = 0.15, shoulder = 0.14},
		style = {bumper = &"black", head = &"rect", rim_radius = 0.205, rim = Color("6e7072"), hub = Color("2a2a2a"), holes = 4},
	},
	# Long estate, the family hauler.
	&"estate": {
		name = "Estate", mass = 1350.0, top_speed = 42.0, engine_force = 4800.0,
		body = Vector3(1.78, 0.8, 4.7), cabin = Vector3(1.62, 0.64, 2.9), cabin_offset = 0.45,
		wheelbase = 2.8, track = 1.52,
		shape = {nose_drop = 0.3, nose_len = 1.0, tail_drop = 0.08, tail_len = 0.15, screen = 0.75, rear_screen = 0.1},
		style = {grille = &"bars", rim = Color("a8aaac"), hub = Color("3a3a3a"), holes = 5},
	},
	# Mid-size saloon with a proper boot.
	&"sedan": {
		name = "Sedan", mass = 1450.0, top_speed = 50.0, engine_force = 6100.0,
		body = Vector3(1.82, 0.78, 4.8), cabin = Vector3(1.62, 0.6, 2.4), cabin_offset = 0.1,
		wheelbase = 2.85, track = 1.56,
		shape = {nose_drop = 0.32, nose_len = 1.0, tail_drop = 0.2, tail_len = 0.7, screen = 0.85, rear_screen = 0.6},
		style = {grille = &"bars", rear_wiper = false, tail = Vector2(0.4, 0.1), rim = Color("c4c6c8"), hub = Color("c4c6c8"), holes = 5},
	},
	# Compact panel van, tall and slab-sided.
	&"van": {
		name = "Van", mass = 1800.0, top_speed = 36.0, engine_force = 5700.0,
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
		name = "Coupe", mass = 1500.0, top_speed = 64.0, engine_force = 9200.0, drive = &"rear",
		body = Vector3(1.88, 0.66, 4.5), cabin = Vector3(1.56, 0.5, 1.9), cabin_offset = -0.2,
		wheelbase = 2.65, track = 1.6,
		shape = {nose_drop = 0.4, nose_len = 1.0, tail_drop = 0.25, tail_len = 0.6, screen = 1.0, rear_screen = 0.9},
		style = {rear_doors = false, grille = &"badge", rear_wiper = false, tail = Vector2(0.45, 0.08),
			rim = Color("d8dadc"), hub = Color("b02020"), holes = 5},
	},
	# Small modern city hatchback: everyone's first new car.
	&"hatch": {
		name = "Hatch", mass = 1100.0, top_speed = 44.0, engine_force = 4300.0,
		body = Vector3(1.72, 0.8, 4.05), cabin = Vector3(1.56, 0.64, 2.2), cabin_offset = 0.15,
		wheelbase = 2.55, track = 1.48,
		shape = {nose_drop = 0.34, nose_len = 0.7, tail_drop = 0.05, tail_len = 0.1, screen = 0.9, rear_screen = 0.35},
		style = {grille = &"badge", rim = Color("9a9c9e"), hub = Color("4a4a4a"), holes = 4},
	},
	# Double-cab pickup with an open bed.
	&"pickup": {
		name = "Pickup", mass = 2100.0, top_speed = 46.0, engine_force = 8000.0,
		body = Vector3(1.92, 0.95, 5.2), cabin = Vector3(1.76, 0.7, 2.3), cabin_offset = 0.9,
		wheelbase = 3.1, track = 1.64,
		shape = {nose_drop = 0.22, nose_len = 1.1, tail_drop = 0.0, tail_len = 0.0, screen = 0.7, rear_screen = 0.05},
		style = {grille = &"bars", rear_wiper = false, rim = Color("3a3a3a"), hub = Color("b0b2b4"), holes = 6},
	},
	# Long executive saloon: tinted, quiet, expensive.
	&"exec": {
		name = "Executive", mass = 1950.0, top_speed = 60.0, engine_force = 9500.0, drive = &"rear",
		body = Vector3(1.92, 0.8, 5.1), cabin = Vector3(1.7, 0.6, 2.7), cabin_offset = 0.0,
		wheelbase = 3.1, track = 1.62,
		shape = {nose_drop = 0.3, nose_len = 1.15, tail_drop = 0.22, tail_len = 0.8, screen = 0.9, rear_screen = 0.7},
		style = {grille = &"bars", rear_wiper = false, tail = Vector2(0.5, 0.08), rim = Color("d0d2d4"), hub = Color("d0d2d4"), holes = 5},
	},
	# Mid-engined supercar: the most money on four wheels in the district.
	&"sports": {
		name = "Supercar", mass = 1400.0, top_speed = 78.0, engine_force = 12500.0, drive = &"rear",
		body = Vector3(1.98, 0.58, 4.45), cabin = Vector3(1.5, 0.46, 1.7), cabin_offset = -0.1,
		wheelbase = 2.7, track = 1.7,
		shape = {nose_drop = 0.45, nose_len = 1.2, tail_drop = 0.3, tail_len = 0.9, screen = 1.1, rear_screen = 1.0},
		style = {rear_doors = false, grille = &"badge", rear_wiper = false, tail = Vector2(0.55, 0.06),
			rim = Color("1e1e20"), hub = Color("e0b020"), holes = 5},
	},
	# Seventies muscle car: long bonnet, short boot, all engine and no brakes.
	&"muscle": {
		name = "Muscle", mass = 1650.0, top_speed = 62.0, engine_force = 10500.0, drive = &"rear",
		body = Vector3(1.9, 0.72, 5.0), cabin = Vector3(1.58, 0.56, 2.0), cabin_offset = -0.35,
		wheelbase = 2.9, track = 1.58,
		shape = {nose_drop = 0.18, nose_len = 1.5, tail_drop = 0.15, tail_len = 0.7, screen = 0.75, rear_screen = 0.8},
		style = {rear_doors = false, grille = &"bars", head = &"rect", bumper = &"black", rear_wiper = false,
			tail = Vector2(0.5, 0.1), rim = Color("c8cacc"), hub = Color("2a2a2a"), holes = 5},
	},
	# People carrier: a tall box on a hatch's wheels, sliding doors, the school run.
	&"minivan": {
		name = "Minivan", mass = 1750.0, top_speed = 42.0, engine_force = 5200.0,
		body = Vector3(1.86, 1.05, 4.75), cabin = Vector3(1.74, 0.72, 3.4), cabin_offset = 0.2,
		wheelbase = 2.95, track = 1.6,
		shape = {nose_drop = 0.4, nose_len = 0.75, tail_drop = 0.03, tail_len = 0.08, screen = 1.0, rear_screen = 0.15},
		style = {grille = &"badge", rim = Color("8e9092"), hub = Color("4a4a4a"), holes = 5},
	},
	# Small two-seat roadster, the top always down in the brochure.
	&"roadster": {
		name = "Roadster", mass = 1150.0, top_speed = 66.0, engine_force = 8200.0, drive = &"rear",
		body = Vector3(1.76, 0.6, 3.95), cabin = Vector3(1.4, 0.38, 1.4), cabin_offset = -0.35,
		wheelbase = 2.4, track = 1.5,
		shape = {nose_drop = 0.42, nose_len = 1.05, tail_drop = 0.22, tail_len = 0.55, screen = 1.2, rear_screen = 1.0},
		style = {rear_doors = false, grille = &"badge", rear_wiper = false, tail = Vector2(0.4, 0.07),
			rim = Color("b8babc"), hub = Color("1e1e20"), holes = 5},
	},
	# Box truck: a cab and a tall cargo box, the docks' and the shops' delivery.
	&"box_truck": {
		name = "Box truck", mass = 2500.0, top_speed = 32.0, engine_force = 7500.0,
		body = Vector3(1.98, 1.6, 6.4), cabin = Vector3(1.9, 0.8, 4.6), cabin_offset = 0.75,
		wheelbase = 3.8, track = 1.7,
		shape = {nose_drop = 0.45, nose_len = 0.45, tail_drop = 0.0, tail_len = 0.0, screen = 0.55, rear_screen = 0.0},
		style = {rear_doors = false, grille = &"bars", bumper = &"black", rear_wiper = false, rim = Color("4a4a4a"),
			hub = Color("9a9c9e"), holes = 6},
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
