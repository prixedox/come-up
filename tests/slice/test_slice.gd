extends GutTest
## The game's mechanics on the test map: the v5 island's City (SliceMap, `-- --slice`). One game boots for the
## whole file: the slice takes a while to build.
##   tools/test.sh res://tests/slice

const SAVE := "user://test_slice.json"
var main: Main


func before_all() -> void:
	_remove_saves()
	District.slice = true
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = SAVE
	add_child(main)
	await wait_physics_frames(2)


func after_all() -> void:
	main.free()
	District.slice = false
	_remove_saves()


func _remove_saves() -> void:
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with(SAVE.get_file().get_basename()):
			DirAccess.remove_absolute("user://" + file)


## Puts the player at `at` with the ground built round it (the world streams in by cell).
func _go(at: Vector3) -> void:
	main._load_around(at)
	main.player.teleport(at + Vector3(0, 0.5, 0))


func _in_slice(at: Vector3) -> bool:
	return SliceMap.rect().grow(1.0).has_point(Vector2(at.x, at.z))


func test_the_game_starts_on_the_slice_with_its_places_on_the_streets() -> void:
	assert_not_null(main.get_node_or_null("District"))
	assert_not_null(main.get_node_or_null("District/Kit"), "the kit's buildings stand")
	assert_true(_in_slice(main.player.global_position), "the player starts in the City")
	for at: Vector3 in [main.places.garage, main.places.fence, main.places.fixer, main.places.shark, main.places.motel,
			main.places.front, main.places.chop, main.places.dealer]:
		assert_true(_in_slice(at), "%s in the slice" % at)
	var layout := District.layout()
	for at: Vector3 in main.places.points():
		assert_lt(absf(layout.height_at(Vector2(at.x, at.z)) - at.y), 3.0, "%s on the ground" % at)
	for district: String in Districts.LIST:
		assert_false(SliceMap.extra_spots("shopfront", district).is_empty(), "pavements in %s" % district)
		assert_eq(District.district_at(main.places.corners[district]), district, "%s's corner is its own" % district)
	gut.p("slice: %d roads, %d lanes, %d slots, %d pedestrians, places at %s" % [layout.roads.size(), main.lanes.lanes.size(),
		main.places.slots.size(), main.population.pedestrians.size(), main.places.garage])


func test_townspeople_walk_and_traffic_drives() -> void:
	var traffic: Array = main.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("carjack") and not c.has_meta("bus"))
	assert_eq(traffic.size(), Main.TRAFFIC, "light traffic on the lanes")
	assert_eq(main.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("bus")).size(), 1, "the bus on its round")
	# Walkers far from the player stand parked (Population.is_parked) till the player comes near.
	var people: Array = main.population.pedestrians.filter(func(p: Pedestrian) -> bool: return not main.population.is_parked(p) and not p.is_dead())
	assert_gt(people.size(), 0)
	var cars_at: Array = traffic.map(func(c: Car) -> Vector3: return c.global_position)
	var people_at: Array = people.map(func(p: Node3D) -> Vector3: return p.global_position)
	await wait_physics_frames(600)
	var moved: Array = range(traffic.size()).filter(func(i: int) -> bool:
		return is_instance_valid(traffic[i]) and traffic[i].global_position.distance_to(cars_at[i]) > 20.0)
	var walked: Array = range(people.size()).filter(func(i: int) -> bool:
		return is_instance_valid(people[i]) and people[i].global_position.distance_to(people_at[i]) > 1.0)
	gut.p("traffic moved: %d/%d, people walked: %d/%d near the player" % [moved.size(), traffic.size(), walked.size(), people.size()])
	assert_gt(moved.size(), traffic.size() / 2, "the drivers get somewhere in ten seconds")
	# Those that wandered past Population.RECYCLE_FAR were parked on the way: only the ones still about count.
	var about: Array = range(people.size()).filter(func(i: int) -> bool:
		return is_instance_valid(people[i]) and not main.population.is_parked(people[i]))
	gut.p("still about: %d, walked of those: %d" % [about.size(), about.filter(func(i: int) -> bool: return i in walked).size()])
	assert_gt(about.filter(func(i: int) -> bool: return i in walked).size(), about.size() / 2, "townspeople walk the pavements")


func test_a_carjacked_car_drives_off_and_the_theft_heats_its_district() -> void:
	var traffic: Array = main.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("carjack") and not c.has_meta("stolen") and not c.has_meta("bus"))
	var car: Car = traffic[0]
	car.get_node("TrafficDriver").process_mode = Node.PROCESS_MODE_DISABLED
	car.launch(Vector3.ZERO)
	await wait_physics_frames(30)
	main.player.global_position = car.door_point(Car.LEFT)
	main.seat.use()
	await wait_physics_frames(2)
	assert_eq(main.seat.car, car, "in the driver's seat")
	var district := District.district_at(car.global_position)
	var heat := DistrictHeat.of(main.sim.state, district)
	main.host_op({op = "steal", car = String(car.name), seen = true}, 1)
	assert_gt(DistrictHeat.of(main.sim.state, district), heat, "%s is hotter" % district)
	var from := car.global_position
	Input.action_press("move_forward")
	await wait_physics_frames(300)
	Input.action_release("move_forward")
	gut.p("drove %.1f m in 5 s from %s, a %s at %.1f m/s, up %.1f m" % [car.global_position.distance_to(from), from, car.kind, car.linear_velocity.length(), car.global_position.y - from.y])
	assert_gt(car.global_position.distance_to(from), 10.0, "the car drives on the slice's road")
	main.seat.use()
	await wait_physics_frames(2)
	assert_null(main.seat.car)


func test_a_stolen_junker_is_stripped_and_its_parts_sold_to_the_fence() -> void:
	var car: Car = null
	for c: Car in main.cars.get_children():
		if not c.has_meta("carjack") and not c.has_meta("stolen") and HustlerOps.CAR_TIERS[c.kind] == HustlerConfig.CarTier.JUNKER:
			car = c
			break
	if car == null:
		car = main.cars.get_children().filter(func(c: Car) -> bool: return not c.has_meta("carjack"))[0]
		car.kind = &"beater"
	main.host_op({op = "steal", car = String(car.name)}, 1)
	assert_true(car.has_meta("stolen"))
	var parts := 0
	var name := String(car.name)
	while main._find_car(name) != null and parts < 10:
		main.host_op({op = "strip", car = name}, 1)
		main.sim.advance(main.sim.stolen_car(car.get_meta("sim_id")).working_until - main.sim.state.minute)
		await wait_physics_frames(2)
		parts += 1
	assert_eq(parts, main.config.strip_parts.size(), "every part came off")
	var cash: int = main.view.cash
	main.player.global_position = main.places.fence
	main.host_op({op = "offer"}, 1)
	main.host_op({op = "sell"}, 1)
	assert_gt(main.view.cash, cash, "the fence paid")


func test_product_cooked_at_the_flat_sells_to_a_townsperson_on_the_corner() -> void:
	main.sim.state.dirty_cash = 5000
	main.player.global_position = main.places.flat
	main.host_op({op = "rent_flat"}, 1)
	main._tend_flat()
	main._start_cook()
	while not main._cooking.done():
		main._cooking.marker = main._cooking.target
		main._cooking.press()
	main.host_op({op = "cook", product = "chalk", quality = main._cooking.quality()}, 1)
	main._cooking = null
	main.sim.advance(Drugs.PRODUCTS.chalk.cook_minutes)
	main._emit({ev = "view", view = main._sim_view()})
	assert_gt(main.view.stock.chalk.units, 0, "chalk in stock")
	var corner: Vector3 = main.places.corners.old_town
	_go(corner)
	var buyer: Pedestrian = main.population.pedestrians[0]
	buyer.process_mode = Node.PROCESS_MODE_DISABLED
	buyer.global_position = corner + Vector3(1.5, 0, 0)
	main.player.global_position = corner
	assert_eq(main._buyer_near(main.player.global_position), buyer)
	var cash := main.sim.state.dirty_cash
	main.host_op({op = "sell_drug", product = "chalk", units = Main.DEAL_UNITS}, 1)
	assert_gt(main.sim.state.dirty_cash, cash, "sold on the corner")
	buyer.process_mode = Node.PROCESS_MODE_INHERIT


func test_a_chase_sends_a_police_car_that_closes_in() -> void:
	_go(main.places.fixer)
	await wait_physics_frames(30)
	var stand := main.player.global_position
	main.apply_event({ev = "chase"})
	assert_gt(main.wanted.stars, 0)
	await wait_physics_frames(10)
	assert_gt(main.dispatch.active_units(), 0, "a police car comes")
	var unit: Dictionary = main.dispatch.units.filter(func(u: Dictionary) -> bool: return is_instance_valid(u.get("car")))[0]
	var car: Car = unit.car
	var far := car.global_position.distance_to(main.player.global_position)
	# Its route follows the streets, so it may swing wide first: the closest it gets in 40 s.
	var near := far
	for i in 40:
		await wait_physics_frames(60)
		if is_instance_valid(car):
			near = minf(near, car.global_position.distance_to(main.player.global_position))
	gut.p("police car %.0f m -> %.0f m; player %s -> %s" % [far, near, stand, main.player.global_position])
	assert_lt(near, far, "it drives the slice's roads towards the player")
	main._on_busted()
	await wait_physics_frames(2)
	assert_eq(main.wanted.stars, 0)


func test_the_rivals_hold_their_fronts_on_their_turf() -> void:
	assert_eq(District.district_at(main.places.fronts.varga), "docks", "the Vargas' bar in Canal Yards or the Docks")
	var guards: Array = main.front_guards.guards("varga")
	assert_eq(guards.size(), FrontGuards.PER_FRONT)
	assert_true(guards.all(func(g: Pedestrian) -> bool: return g.global_position.distance_to(main.places.fronts.varga) < 30.0), "at their door")
	main.player.global_position = main.places.fronts.varga + Vector3(4, 0, 0)
	main.front_guards.provoke("varga")
	assert_true(guards.all(func(g: Pedestrian) -> bool: return g.is_fighting()), "a gun drawn at the door")
	for g: Pedestrian in guards:
		g.take_damage(1000.0, main.player)
	assert_true(main.front_guards.clear("varga"), "down, the door is open")


## The hillside once ran through the workshop and buried the printer.
func test_the_garage_floor_is_level_with_its_mark() -> void:
	var p := SliceMap.places()
	var f := p.garage_floor
	for corner: Vector2 in [f.position, f.end, f.get_center(), Vector2(f.position.x, f.end.y), Vector2(f.end.x, f.position.y)]:
		assert_almost_eq(SliceMap.layout().height_at(corner), p.garage.y, 0.15, "the ground at %s" % corner)
