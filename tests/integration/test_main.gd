extends GutTest

var main: Main


const SAVE := "user://test_save.json"


func before_each() -> void:
	_remove_saves()
	main = await _boot()


func after_all() -> void:
	_remove_saves()


## A Main writing to the test save, never the player's.
func _boot() -> Main:
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	m.use_greybox = true
	add_child_autofree(m)
	await wait_physics_frames(2)
	return m


## Kovac's chain done, so every heist is open: the story's gating has its own test (test_story).
func _open_every_heist(m: Main) -> void:
	m.sim.state.story = {kovac = {index = Story.CONTACTS.kovac.missions.size(), progress = 0},
		dorn = {index = Story.CONTACTS.dorn.missions.size(), progress = 0}}


## Asserts the player stands at registered world job `script`'s spot `id` (Main's "job:<index>:<id>").
func _assert_job_spot(m: Main, script: Script, id: String) -> void:
	var where := m._spot()
	assert_true(where.begins_with("job:") and m._job_of(where).get_script() == script, "%s is %s's" % [where, script.get_global_name()])
	assert_eq(Main._job_spot_id(where) if where.begins_with("job:") else where, id)


func _remove_saves() -> void:
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with(SAVE.get_file().get_basename()):
			DirAccess.remove_absolute("user://" + file)


func test_offline_player_runs_the_simulation_and_parks_a_car_per_slot() -> void:
	assert_not_null(main.sim)
	assert_eq(main.cars.get_child_count(), main.places.slots.size())


## Takes the parts off `car` one by one, as the player standing by it does; returns how many
## came off before the car was gone.
func _strip(m: Main, car: Car) -> int:
	var parts := 0
	var car_name := String(car.name)
	while m._find_car(car_name) != null and parts < 10:
		m.host_op({op = "strip", car = car_name}, 1)
		var id: int = car.get_meta("sim_id")
		m.sim.advance(m.sim.stolen_car(id).working_until - m.sim.state.minute)
		await wait_physics_frames(2)
		parts += 1
	return parts


func test_steal_strip_sell_loop_pays_and_replaces_the_car() -> void:
	var car := _junker()
	main.host_op({op = "steal", car = String(car.name)}, 1)
	assert_true(car.has_meta("stolen"))
	main.host_op({op = "strip", car = String(car.name)}, 1)
	main.sim.advance(main.config.strip_part_minutes * 2)
	await wait_physics_frames(2)
	assert_eq(car.get_meta("parts_off"), 1, "the wheels came off")
	assert_false(car.wheels[0].get_node("Wheel").visible)
	assert_eq(await _strip(main, car), main.config.strip_parts.size() - 1)
	assert_false(is_instance_valid(car) and car.is_inside_tree(), "the stripped car is gone")
	assert_eq(main.cars.get_child_count(), main.places.slots.size(), "a new car took its slot")
	assert_gt(main.view.parts, 0)
	var cash: int = main.view.cash
	main.host_op({op = "offer"}, 1)
	assert_gt(main.view.offer, 0)
	main.host_op({op = "sell"}, 1)
	assert_gt(main.view.cash, cash)
	assert_eq(main.view.parts, 0)
	assert_eq(main.view.offer, -1)


func test_strip_refused_for_a_car_that_was_never_stolen() -> void:
	var car := _junker()
	main.host_op({op = "strip", car = String(car.name)}, 1)
	assert_true(car.is_inside_tree())
	assert_eq(main.sim.state.parts_value, 0)


func test_guest_snapshot_rebuilds_the_same_cars() -> void:
	var world := main.snapshot()
	var other: Main = await _boot()
	other.load_snapshot(world)
	await wait_physics_frames(1)
	var names := []
	for car in other.cars.get_children():
		names.append(String(car.name))
	assert_eq(names.size(), main.places.slots.size())
	for entry: Dictionary in world.cars:
		assert_has(names, entry.name)


func test_remote_driver_freezes_the_car_until_parked() -> void:
	var car := _junker()
	var moved := car.global_transform.translated(Vector3(5, 0, 0))
	main.on_peer_state(2, moved.origin, 0.0, String(car.name), moved)
	assert_eq(car.get_parent(), main.driven)
	assert_true(car.freeze)
	main.on_peer_parked(2, String(car.name), moved)
	assert_eq(car.get_parent(), main.cars)
	assert_false(car.freeze)
	main.on_peer_left(2)
	assert_false(main.puppets.has(2))


## A junker parked in a street slot. The street is random: with none there, slot 0's car is
## swapped for a beater.
func _junker() -> Car:
	for car: Car in main.cars.get_children():
		if HustlerOps.CAR_TIERS[car.kind] == HustlerConfig.CarTier.JUNKER and not car.has_meta("stolen"):
			return car
	var old: Car = main.cars.get_child(0)
	var entry := main._new_car(old.get_meta("slot"))
	entry.kind = &"beater"
	main.cars.remove_child(old)
	old.queue_free()
	main._spawn_car(entry)
	return main._find_car(entry.name)


func test_paying_the_shark_takes_the_cash_off_the_debt() -> void:
	main.host_op({op = "pay_debt"}, 1)
	assert_eq(main.view.cash, 0)
	assert_eq(main.view.debt, 5000 - 200)


func test_a_saved_game_comes_back_with_its_stolen_car() -> void:
	var car := _junker()
	main.host_op({op = "steal", car = String(car.name)}, 1)
	main.host_op({op = "pay_debt"}, 1)
	var saved: Dictionary = main.sim.state.to_dict()
	var again: Main = await _boot()
	assert_eq(again.sim.state.to_dict(), saved)
	var stolen := again.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("stolen"))
	assert_eq(stolen.size(), 1, "the unstripped car is parked by the garage")
	await _strip(again, stolen[0])
	assert_gt(again.view.parts, 0, "and can be stripped")
	assert_eq(again.cars.get_child_count(), again.places.slots.size(), "without filling a street slot")


func test_a_stolen_car_comes_back_where_it_was_left() -> void:
	var car := _junker()
	var slot: int = car.get_meta("slot")
	main.host_op({op = "steal", car = String(car.name)}, 1)
	var left := Transform3D(Basis(Vector3.UP, 0.7), Vector3(12, 0.6, -12))
	car.global_transform = left
	await wait_physics_frames(30)
	main.save()
	var kind := car.kind
	var seed: int = car.get_meta("seed")
	# Gone first, so its cars don't stand in the reloaded ones' way.
	main.free()
	var again: Main = await _boot()
	await wait_physics_frames(30)
	var stolen: Array = again.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("stolen"))
	assert_eq(stolen.size(), 1)
	var back: Car = stolen[0]
	assert_lt(Main._flat(back.global_position, left.origin), 0.5, "parked where it was left")
	assert_almost_eq(back.global_rotation.y, 0.7, 0.05, "facing the same way")
	assert_eq([back.kind, back.get_meta("seed")], [kind, seed], "the same car")
	assert_eq(again.cars.get_children().filter(func(c: Car) -> bool: return c.get_meta("slot") == slot).size(), 1,
		"its old slot holds a street car again")


func test_a_stolen_car_left_in_its_slot_takes_the_slot_over_on_loading() -> void:
	var car := _junker()
	var slot: int = car.get_meta("slot")
	main.host_op({op = "steal", car = String(car.name)}, 1)
	main.free()
	var again: Main = await _boot()
	var in_slot: Array = again.cars.get_children().filter(func(c: Car) -> bool: return c.get_meta("slot") == slot)
	assert_eq(in_slot.size(), 1, "one car in the slot, not two on top of each other")
	assert_true(in_slot[0].has_meta("stolen"), "and it is the stolen one")


func test_an_unreadable_save_is_kept_aside_and_a_new_game_starts() -> void:
	main.free()
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	var fresh: Main = await _boot()
	assert_eq(fresh.sim.state.debt_balance, 5000, "new game")
	var aside := Array(DirAccess.get_files_at("user://")).filter(func(f: String) -> bool: return f.contains(".unreadable-"))
	assert_eq(aside.size(), 1, "the broken save is kept, not overwritten")
	assert_push_error_count(2)


func test_a_printed_batch_sells_to_the_fence() -> void:
	main.sim.state.dirty_cash = 5000
	for op in [{op = "rent_garage"}, {op = "buy_printer"}, {op = "print", quality = 0.6}]:
		main.host_op(op, 1)
	assert_true(main.view.has_printer)
	assert_gt(main.view.printing_until, main.view.minute)
	var printer := main.get_node("Printer")
	assert_true(printer.get_node("Lamp").visible, "the lamp burns while it prints")
	main.sim.advance(main.config.print_batch_minutes)
	await wait_physics_frames(70)
	assert_eq(main.view.printing_until, -1, "the batch is done")
	assert_string_contains(main._message, "The printer is done")
	assert_false(printer.get_node("Lamp").visible)
	assert_eq(main.view.fake_cash, main.config.print_batch_face_value)
	var cash: int = main.view.cash
	main.host_op({op = "sell"}, 1)
	assert_gt(main.view.cash, cash)
	assert_eq(main.view.fake_cash, 0)


func test_a_car_driven_by_a_guest_keeps_finite_wheels_on_the_host() -> void:
	var car := _junker()
	await wait_physics_frames(300)
	var xform := car.global_transform
	for i in 60:
		xform = xform.translated(Vector3(0.2, 0, 0))
		main.on_peer_state(2, xform.origin, 0.0, String(car.name), xform)
		await wait_physics_frames(1)
	for wheel in car.find_children("*", "VehicleWheel3D", true, false):
		assert_true((wheel as Node3D).global_transform.is_finite(), "%s has a finite transform" % wheel.name)


func test_the_fixer_pays_when_the_job_is_done() -> void:
	main.host_op({op = "take_job"}, 1)
	assert_true(main.view.job_active)
	assert_eq(main.view.job_title, Jobs.LIST[0].title)
	var cash: int = main.view.cash
	main.host_op({op = "steal", car = String(_junker().name)}, 1)
	assert_eq(main.view.cash, cash + Jobs.LIST[0].pay)
	assert_false(main.view.job_active)
	assert_string_contains(main._message, "Fixer paid")


func test_a_package_delivered_in_time_pays_and_a_late_one_is_lost() -> void:
	var deliver_job := Jobs.LIST.find_custom(func(j: Dictionary) -> bool: return j.goal == "deliver")
	main.sim.state.jobs_done = deliver_job
	main.host_op({op = "take_job"}, 1)
	assert_gt(main.view.package_due, main.view.minute)
	var cash: int = main.view.cash
	main.host_op({op = "deliver"}, 1)
	assert_eq(main.view.cash, cash + Jobs.LIST[deliver_job].pay)
	main.sim.state.jobs_done = deliver_job
	main.host_op({op = "take_job"}, 1)
	main.sim.advance(main.sim.state.package_due - main.sim.state.minute + 1)
	await wait_physics_frames(2)
	assert_false(main.view.job_active)
	assert_string_contains(main._message, "too late")


func test_a_car_on_the_garage_floor_strips_as_in_the_garage() -> void:
	var car := _junker()
	main.sim.state.dirty_cash = 1000
	main.host_op({op = "rent_garage"}, 1)
	main.host_op({op = "steal", car = String(car.name)}, 1)
	car.global_position = _on_garage_floor(0.0)
	main.host_op({op = "strip", car = String(car.name)}, 1)
	var id: int = car.get_meta("sim_id")
	assert_eq(main.sim.stolen_car(id).working_until - main.sim.state.minute, main.config.strip_part_minutes)
	assert_eq(main.view.working[String(car.name)].part, "wheels")
	main.host_op({op = "stop_work", car = String(car.name)}, 1)
	assert_eq(main.sim.stolen_car(id).working_until, -1)


func test_the_sharks_men_take_a_stolen_car_on_the_second_miss() -> void:
	var car := _junker()
	main.host_op({op = "steal", car = String(car.name)}, 1)
	main.sim.state.missed_payments = 1
	main.sim.state.has_motel_room = false
	main.sim.advance(HustlerConfig.MINUTES_PER_DAY * 7 - main.sim.state.minute)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(car) and car.is_inside_tree(), "the car is gone")
	assert_eq(main.cars.get_child_count(), main.places.slots.size(), "and its slot refilled")
	assert_string_contains(main._message, "Missed payment 2")


func test_sleeping_needs_every_player_at_the_motel() -> void:
	main.sim.advance(13 * 60)
	main.player.teleport(main.places.motel + Vector3(0, 0.1, 1))
	main.on_peer_state(2, main.places.spawn, 0.0, "", Transform3D.IDENTITY)
	var minute: int = main.sim.state.minute
	main.host_op({op = "sleep"}, 1)
	assert_eq(main.sim.state.minute, minute, "the guest is elsewhere")
	main.on_peer_state(2, main.places.motel, 0.0, "", Transform3D.IDENTITY)
	main.host_op({op = "sleep"}, 1)
	assert_eq(main.sim.state.minute % HustlerConfig.MINUTES_PER_DAY, 7 * 60)
	await wait_physics_frames(2)
	assert_almost_eq(main.day_cycle.clock.minutes, 7 * 60.0, 2.0, "the sun follows the simulation's clock")


func _premium() -> Car:
	var car: Car = main.cars.get_child(0)
	var entry := {name = "Premium1", kind = &"suv", seed = 1, slot = -1, xform = car.global_transform.translated(Vector3(0, 0, 8)),
		stolen = false, sim_id = -1, parts_off = 0, hacked = false, revinned = false}
	main._spawn_car(entry)
	return main._find_car("Premium1")


func test_a_premium_car_needs_the_tool_and_a_hacked_lock() -> void:
	var car := _premium()
	main.sim.state.lockpick_level = 3
	main.host_op({op = "steal", car = "Premium1"}, 1)
	assert_false(car.has_meta("stolen"), "locked")
	main.host_op({op = "hack", car = "Premium1"}, 1)
	assert_false(car.has_meta("hacked"), "no tool")
	main.sim.state.has_hacking_tool = true
	main.host_op({op = "hack", car = "Premium1"}, 1)
	assert_true(car.has_meta("hacked"))
	assert_true(main.snapshot().cars.any(func(e: Dictionary) -> bool: return e.name == "Premium1" and e.hacked), "joiners see it")
	main.host_op({op = "steal", car = "Premium1"}, 1)
	assert_true(car.has_meta("stolen"))


func test_revin_in_the_garage_then_sell_whole_on_the_dealers_lot() -> void:
	var car := _junker()
	main.sim.state.dirty_cash = 1000
	main.host_op({op = "rent_garage"}, 1)
	main.host_op({op = "steal", car = String(car.name)}, 1)
	main.host_op({op = "revin", car = String(car.name)}, 1)
	assert_eq(main.sim.stolen_car(car.get_meta("sim_id")).working_until, -1, "not on the garage floor")
	car.global_position = _on_garage_floor(0.0)
	main.host_op({op = "revin", car = String(car.name)}, 1)
	main.sim.advance(main.config.revin_minutes)
	await wait_physics_frames(2)
	assert_true(car.has_meta("revinned"))
	main.host_op({op = "sell_car", car = String(car.name)}, 1)
	assert_true(car.is_inside_tree(), "not on the dealer's lot")
	car.global_position = main.places.dealer + Vector3(2, 0.6, 0)
	var cash: int = main.sim.state.dirty_cash
	main.host_op({op = "sell_car", car = String(car.name)}, 1)
	await wait_physics_frames(1)
	assert_gt(main.sim.state.dirty_cash, cash)
	assert_false(is_instance_valid(car) and car.is_inside_tree())


func test_the_garage_floor_holds_two_cars() -> void:
	main.sim.state.dirty_cash = 1000
	main.sim.state.lockpick_level = 3
	main.host_op({op = "rent_garage"}, 1)
	var stolen: Array[Car] = []
	for car: Car in main.cars.get_children():
		if stolen.size() < 3 and HustlerOps.CAR_TIERS[car.kind] != HustlerConfig.CarTier.PREMIUM:
			main.host_op({op = "steal", car = String(car.name)}, 1)
			car.global_position = _on_garage_floor(-2.5 + 2.5 * stolen.size())
			stolen.append(car)
	main.host_op({op = "strip", car = String(stolen[2].name)}, 1)
	assert_eq(stolen.size(), 3)
	assert_eq(main.sim.stolen_car(stolen[2].get_meta("sim_id")).working_until, -1, "a third car is refused")
	stolen[2].global_position = main.places.garage + Vector3(0, 0.6, 4)
	main.host_op({op = "strip", car = String(stolen[0].name)}, 1)
	assert_gt(main.sim.stolen_car(stolen[0].get_meta("sim_id")).working_until, -1, "two are fine")


func test_e_at_a_locked_car_picks_the_lock_before_the_seat_takes_it() -> void:
	var car := _junker()
	main.player.teleport(car.door_point(Car.LEFT) + Vector3.UP * 0.1)
	await wait_physics_frames(2)
	assert_eq(main._locked_car_at_door(), car)
	assert_true(main.seat.e_claimed.call(), "E is the lock's, not the seat's")
	main._pick(car)
	assert_not_null(main._picking)
	while not main._picking.done():
		main._picking.marker = main._picking.window_start + main._picking.window / 2.0
		main._pick(car)
		if main._picking == null:
			break
	assert_true(car.has_meta("unlocked"))
	assert_false(main.seat.e_claimed.call(), "open: E gets in")


func test_winning_the_layer_shows_the_summary() -> void:
	main.sim.state.dirty_cash = 10000
	main.host_op({op = "rent_garage"}, 1)
	main.host_op({op = "buy_printer"}, 1)
	main.host_op({op = "pay_debt"}, 1)
	assert_true(main.view.layer_won)
	var panels := main.overlay.get_children().filter(func(n: Node) -> bool: return n is SummaryPanel)
	assert_eq(panels.size(), 1)


func test_a_raid_takes_the_stolen_cars_and_seals_the_garage() -> void:
	main.sim.config.witness_percent = 0
	var car := _junker()
	main.host_op({op = "steal", car = String(car.name)}, 1)
	main.sim.state.heat = 80
	main.sim.state.dirty_cash = 2000
	main.host_op({op = "bribe"}, 1)
	assert_eq(main.sim.state.heat, 60, "bribed down")
	main.sim.state.heat = 99
	var other := _junker()
	main.host_op({op = "steal", car = String(other.name)}, 1)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(car) and car.is_inside_tree(), "the police took it")
	assert_false(is_instance_valid(other) and other.is_inside_tree(), "and the one stolen as they came")
	assert_eq(main.cars.get_child_count(), main.places.slots.size(), "slots refilled")
	assert_string_contains(main._message, "POLICE RAID")
	assert_gt(main.view.sealed_until, main.view.minute)
	assert_not_null(main.get_node_or_null("Unmarked"), "still watched after the raid (heat 50)")


## A spot on the garage floor, `across` metres from its middle.
func _on_garage_floor(across: float) -> Vector3:
	var middle := main.places.garage_floor.get_center()
	return Vector3(middle.x + across, 0.6, middle.y)


func test_the_game_starts_in_the_district_with_townspeople_walking() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	assert_not_null(m.get_node_or_null("District"))
	assert_eq(m.cars.get_children().filter(func(c: Car) -> bool: return not c.has_meta("carjack") and not c.has_meta("armoured")).size(), m.places.slots.size(),
		"a car at every kerb slot")
	assert_eq(m.population.traffic.size(), Main.TRAFFIC, "light traffic on the lanes")
	var start: Array = m.population.pedestrians.map(func(p: Node3D) -> Vector3: return p.global_position)
	await wait_physics_frames(300)
	# Walkers that wandered past Population.RECYCLE_FAR stand parked till the player comes near: only those about count.
	var about: Array = range(start.size()).filter(func(i: int) -> bool: return not m.population.is_parked(m.population.pedestrians[i]))
	var walked: Array = about.filter(func(i: int) -> bool:
		return m.population.pedestrians[i].global_position.distance_to(start[i]) > 1.0)
	assert_gt(walked.size(), about.size() / 2, "townspeople walk the pavements")


func test_a_theft_is_seen_only_by_townspeople_in_sight() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	for person: Pedestrian in m.population.pedestrians:
		person.process_mode = Node.PROCESS_MODE_DISABLED
		person.global_position = Vector3(5, 0, 5)
	var car: Car = m.cars.get_child(0)
	await wait_physics_frames(2)
	assert_false(m.witnessed(car), "everyone far away in the park")
	var witness: Pedestrian = m.population.pedestrians[0]
	witness.global_position = car.global_position + Vector3(6, 0, 0)
	await wait_physics_frames(2)
	assert_true(m.witnessed(car), "someone on the pavement beside it")
	# The workshop's wall stands between a person inside it and the street.
	var inside := Vector3(m.places.garage_floor.get_center().x, 0.2, m.places.garage_floor.get_center().y)
	witness.global_position = inside
	var parked := Transform3D(Basis.IDENTITY, Vector3(inside.x, 0.6, District.WORKSHOP.end.y + 6))
	car.global_transform = parked
	await wait_physics_frames(2)
	assert_false(m.witnessed(car), "a wall hides the car")


func test_traffic_drives_the_district_and_a_carjack_needs_no_lock_but_is_seen() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	var traffic: Array = m.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("carjack") and not c.has_meta("bus"))
	assert_eq(traffic.size(), Main.TRAFFIC)
	var start: Array = traffic.map(func(c: Car) -> Vector3: return c.global_position)
	await wait_physics_frames(600)
	var moved: Array = range(traffic.size()).filter(func(i: int) -> bool:
		return traffic[i].global_position.distance_to(start[i]) > 20.0)
	assert_gt(moved.size(), traffic.size() / 2, "the town's drivers get somewhere in ten seconds")
	# A premium car, whose lock would otherwise need hacking, taken from a driver who stopped.
	var car: Car = traffic[0]
	car.kind = &"coupe"
	car.get_node("TrafficDriver").process_mode = Node.PROCESS_MODE_DISABLED
	car.launch(Vector3.ZERO)
	await wait_physics_frames(2)
	m.player.global_position = car.door_point(Car.LEFT)
	m.seat.use()
	await wait_physics_frames(2)
	assert_eq(m.seat.car, car, "no lock between the player and the wheel")
	assert_false(car.has_meta("traffic"))
	assert_null(car.get_node_or_null("TrafficDriver"), "the driver is out")
	# What _on_entered asks for; Net hands it to the scene's Main, which in a test is not `m`.
	var district := District.district_at(car.global_position)
	# Only this theft's heat: the drive round town may already have drawn some.
	var heat_before := DistrictHeat.of(m.sim.state, district)
	m.host_op({op = "steal", car = String(car.name), seen = false}, 1)
	assert_true(car.has_meta("stolen"))
	# The district scales the theft's heat (Districts.LIST heat), the witness adds to it, and the
	# district's police scale what lands on its own heat (DistrictHeat.scaled): the car may stop in any.
	var base := roundi(m.config.heat_per_theft[HustlerConfig.CarTier.PREMIUM] * Districts.LIST[district].heat)
	var seen := DistrictHeat.scaled(base + base * m.config.witness_extra_percent / 100, district)
	assert_eq(DistrictHeat.of(m.sim.state, district) - heat_before, mini(seen, 100 - heat_before), "the driver saw")


## A guest's copies of the host's traffic follow the host's updates; nothing else does.
func test_traffic_updates_move_only_the_towns_cars() -> void:
	var traffic: Car = main.cars.get_child(0)
	var parked: Car = main.cars.get_child(1)
	traffic.set_meta("traffic", true)
	var to := Transform3D(Basis.IDENTITY, Vector3(3, 0.6, 3))
	var parked_at := parked.global_transform
	main.on_traffic([[String(traffic.name), to, Vector3(4, 0, 0)], [String(parked.name), to, Vector3.ZERO], ["Car9999", to, Vector3.ZERO], "junk", [1, 2]])
	assert_eq(traffic.global_transform, to)
	assert_eq(traffic.linear_velocity, Vector3(4, 0, 0))
	assert_eq(parked.global_transform, parked_at, "a parked car is not the town's to move")


func test_a_chase_sends_police_and_busted_costs_cash() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	m.apply_event({ev = "chase"})
	assert_eq(m.wanted.stars, 1)
	await wait_physics_frames(10)
	assert_eq(m.dispatch.active_units(), 1, "a police car comes for a one-star thief")
	assert_eq(m.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("police")).size(), 0,
		"police cars are not street cars to steal")
	m.sim.state.dirty_cash = 1000
	m.player.global_position = Vector3(5, 0.5, 5)
	m._on_busted()
	await wait_physics_frames(2)
	assert_eq(m.wanted.stars, 0)
	assert_lt(m.player.global_position.distance_to(m.places.let_go_at()), 2.0, "let go by the garage")
	# What _on_busted asks for; Net hands it to the scene's Main, which in a test is not `m`.
	m.host_op({op = "busted", car = ""}, 1)
	assert_eq(m.sim.state.dirty_cash, 1000 - 1000 * m.config.busted_fine_percent / 100)


func test_a_worker_hired_at_the_fixer_brings_stolen_cars_to_the_garage() -> void:
	main.sim.state.layer_won = true
	# Where the car turns up, not whether the worker gets caught (unit-tested on its own).
	main.config.caught_percent = 0
	main.config.caught_per_record = 0
	main.sim.state.dirty_cash = 5000
	main.sim._new_candidates()
	main._emit({ev = "view", view = main._sim_view()})
	main.player.global_position = main.places.fixer
	main.crew_action()
	assert_string_contains(main._message, main.sim.state.candidates[0].name)
	# What hire_action and crew_action ask for; Net hands ops to the scene's Main, which in a test is not `main`.
	main.host_op({op = "hire", index = main._shown_candidate}, 1)
	assert_eq(main.sim.state.crew.size(), 1)
	var worker: Dictionary = main.sim.state.crew[0]
	main.host_op({op = "assign", crew = worker.id, task = "steal"}, 1)
	var before := main.cars.get_child_count()
	main.sim.advance(ceili(main.config.player_steal_minutes / main.sim.pace(worker.steal)) + 1)
	main._show_sim_events()
	await wait_physics_frames(2)
	assert_eq(main.cars.get_child_count(), before + 1, "the worker's car stands by the garage")
	var car: Car = main.cars.get_child(main.cars.get_child_count() - 1)
	assert_true(car.has_meta("stolen"))
	assert_eq(car.get_meta("sim_id"), main.sim.state.stolen_cars[0].id)
	assert_string_contains(main._hud_text(), worker.name)


func test_the_car_wash_front_is_bought_and_fed_at_its_mark() -> void:
	main.sim.state.layer_won = true
	main.sim.state.dirty_cash = 6000
	main._emit({ev = "view", view = main._sim_view()})
	main.player.global_position = main.places.front
	main.host_op({op = "buy_front"}, 1)
	assert_true(main.view.has_front)
	main.host_op({op = "launder", amount = Main.LAUNDER_STEP}, 1)
	assert_eq(main.view.laundering, Main.LAUNDER_STEP)
	assert_string_contains(main._hud_text(), "Clean money")


func test_a_gun_bought_from_the_dealer_is_in_hand_with_rounds_and_death_costs_a_bill() -> void:
	main.sim.state.dirty_cash = 5000
	main.player.global_position = main.places.guns
	main.second_action()
	assert_string_contains(main._message, "Dealer:")
	var id: String = main.config.weapon_prices.keys()[main._shown_weapon]
	main.host_op({op = "buy_weapon", weapon = "pistol"}, 1)
	assert_true(main.arsenal.states.has(&"pistol"), "every player carries what the crew owns")
	var rounds: int = main.arsenal.states[&"pistol"].total()
	assert_gt(rounds, 0)
	main.host_op({op = "buy_ammo", weapon = "pistol"}, 1)
	# The host tells the buyer through Net, which in a test reaches the scene's Main, not `main`.
	main.apply_event({ev = "ammo", weapon = "pistol"})
	assert_eq(main.arsenal.states[&"pistol"].total(), rounds + WeaponSpecs.get_spec(&"pistol").pickup_ammo)
	main.arsenal.select(&"pistol")
	assert_string_contains(main._hud_text(), "Pistol")
	assert_ne(id, "")
	var cash := main.sim.state.dirty_cash
	main.player.take_damage(1000.0, null)
	await wait_physics_frames(2)
	assert_lt(main.player.global_position.distance_to(main.places.patched_up_at()), 2.0, "patched up at the motel")
	assert_false(main.player.health.is_dead())
	# What _on_died asks for; Net hands ops to the scene's Main, which in a test is not `main`.
	main.host_op({op = "hospital"}, 1)
	assert_eq(main.sim.state.dirty_cash, cash - cash * main.config.hospital_percent / 100)


func test_the_flat_grows_and_cooks_and_product_sells_to_a_townsperson() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	m.sim.state.dirty_cash = 5000
	m.player.global_position = m.places.flat
	# What _tend_flat and the cook ask for; Net hands ops to the scene's Main, which in a test is not `m`.
	m.host_op({op = "rent_flat"}, 1)
	m._tend_flat()
	m.host_op({op = "plant"}, 1)
	assert_eq(m.view.flat.plants, 1)
	m._start_cook()
	assert_not_null(m._cooking, "H at the flat starts the cook")
	while not m._cooking.done():
		m._cooking.marker = m._cooking.target
		m._cooking.press()
	m.host_op({op = "cook", product = "chalk", quality = m._cooking.quality()}, 1)
	m._cooking = null
	m.sim.advance(Drugs.PRODUCTS.chalk.cook_minutes)
	m._show_sim_events()
	m._emit({ev = "view", view = m._sim_view()})
	assert_eq(m.view.stock.chalk.units, Drugs.PRODUCTS.chalk.units)
	assert_string_contains(m._hud_text(), "Chalk")
	var buyer: Pedestrian = m.population.pedestrians[0]
	buyer.process_mode = Node.PROCESS_MODE_DISABLED
	buyer.global_position = m.player.global_position + Vector3(1.5, 0, 0)
	m.player.global_position = buyer.global_position + Vector3(-1.5, 0, 0)
	assert_eq(m._buyer_near(m.player.global_position), buyer)
	var cash := m.sim.state.dirty_cash
	m.host_op({op = "sell_drug", product = "chalk", units = Main.DEAL_UNITS}, 1)
	assert_gt(m.sim.state.dirty_cash, cash)


func test_holding_up_the_corner_shop_at_gunpoint_empties_the_till() -> void:
	main.sim.state.weapons.append("pistol")
	main._emit({ev = "view", view = main._sim_view()})
	main.arsenal.select(&"pistol")
	main.player.global_position = main.places.store
	main.arsenal.aiming = true
	main._tick_holdup(0.1)
	assert_almost_eq(main._holdup_s, Main.HOLDUP_S, 0.01, "the clerk opens up")
	main.arsenal.aiming = false
	main._tick_holdup(0.1)
	assert_eq(main._holdup_s, -1.0, "lowering the gun calls it off")
	main._tick_holdup(0.1)
	main.arsenal.aiming = true
	main._tick_holdup(0.1)
	for i in 60:
		main._tick_holdup(0.1)
	assert_true(main._holdup_over)
	# What the holdup asks for; Net hands ops to the scene's Main, which in a test is not `main`.
	_assert_clean_finish_pays("store")


func test_the_money_van_is_tailed_stopped_and_cracked() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	_open_every_heist(m)
	var van: Car = m.van_job.van()
	assert_not_null(van, "the van drives the district")
	assert_true(van.has_meta("traffic") and van.has_meta("armoured"))
	m.player.global_position = van.door_point(Car.LEFT)
	assert_true(m._armoured_at_door(), "no getting in")
	# Tailing: too close is spotted, at a distance it counts.
	m._emit({ev = "view", view = m._sim_view()})
	assert_eq(m.view.van_next_prep, "van_route")
	m.player.global_position = van.global_position + Vector3(VanJob.TAIL_NEAR + 10.0, 0, 0)
	# The job's own physics frames may already have counted a moment of tailing from the spawn spot.
	m.van_job.tail_s = 0.0
	m.van_job._tail(van, VanJob.TAIL_S / 2.0)
	assert_almost_eq(m.van_job.tail_s, VanJob.TAIL_S / 2.0, 0.01)
	m.player.global_position = van.global_position + Vector3(2.0, 0, 0)
	m.van_job._tail(van, VanJob.SPOTTED_S)
	assert_eq(m.van_job.tail_s, 0.0, "made")
	# Preps done (what the jobs ask for; Net hands ops to the scene's Main, which in a test is not `m`).
	m.sim.state.weapons.append("pistol")
	m.host_op({op = "heist_prep", heist = "van", prep = "van_route"}, 1)
	m.host_op({op = "heist_prep", heist = "van", prep = "getaway_car"}, 1)
	assert_eq(m.view.heist_blockers.van, "")
	van.damage.health = VanJob.STOP_HEALTH - 1.0
	await wait_physics_frames(2)
	assert_true(van.has_meta("stopped"))
	assert_false(van.has_meta("traffic"))
	m.player.global_position = VanJob._back_of(van)
	assert_true(m.van_job.at_back_doors())
	m.act()
	assert_eq(m.van_job.crack_s, VanJob.CRACK_S)
	var cash := m.sim.state.dirty_cash
	m.host_op({op = "heist_finish", heist = "van", clean = 1.0}, 1)
	assert_gte(m.sim.state.dirty_cash - cash, Heists.LIST.van.take_min)
	await wait_physics_frames(2)
	assert_null(m.van_job.van(), "the emptied van is gone")


func test_the_hud_says_what_the_keys_do_where_the_player_stands() -> void:
	for spot: String in ["fixer", "motel", "guns", "flat", "front", "fence", "shark"]:
		main.player.global_position = main.places.get(spot)
		if spot == "motel":
			# ClothesJob holds the motel's bed: F rents a room or sleeps there as before, G changes clothes.
			_assert_job_spot(main, ClothesJob, ClothesJob.AT_BED)
		else:
			assert_eq(main._spot(), spot)
		assert_string_contains(main._hud_text(), "F  ", spot)
	main.player.global_position = main.places.flat
	assert_string_contains(main._prompt(), "Rent the flat")
	main.player.global_position = Vector3(0, 0, 70)
	assert_eq(main._prompt(), "", "nothing out on the street")


func test_a_guest_takes_the_hosts_weather_from_the_view() -> void:
	var m := main
	var sent := m._sim_view()
	assert_has(sent, "sky")
	m.view = sent.merged({sky = {overcast = 1.0, rain = 0.6, kind = Weather.Kind.RAIN}}, true)
	m._sync_sky()
	assert_eq(m.weather.kind, Weather.Kind.RAIN)
	assert_almost_eq(m.weather.rain, 0.6, 0.001)
	assert_almost_eq(m.weather.overcast, 1.0, 0.001)


func test_the_menu_pauses_a_solo_game_and_applies_its_settings() -> void:
	var menu := main.pause_menu
	menu.open()
	assert_true(get_tree().paused, "solo: the menu pauses the town")
	menu._on_sensitivity(2.0)
	assert_almost_eq(main.camera.sensitivity, 2.0, 0.001)
	menu._on_quality(Settings.Quality.LOW)
	assert_eq(main.settings.quality, Settings.Quality.LOW)
	menu.close()
	assert_false(get_tree().paused)


func test_the_phone_keeps_messages_and_lists_the_work() -> void:
	main._emit({ev = "view", view = main._sim_view()})
	for i in Inbox.CAP + 3:
		main._log("Fixer", "message %d" % i)
	assert_eq(main.sim.state.inbox.size(), Inbox.CAP)
	assert_eq(main.sim.state.inbox[-1].text, "message %d" % (Inbox.CAP + 2), "oldest dropped, newest last")
	var jobs := main.phone_jobs()
	assert_string_starts_with(jobs[0], "Fixer:")
	var world_lines := 0
	for job: WorldJob in main.jobs:
		world_lines += job.phone_lines(main.view).size()
	assert_eq(jobs.size(), 1 + Heists.LIST.size() + world_lines)
	assert_true(jobs.any(func(l: String) -> bool: return l.contains(Heists.PREPS.van_route.brief)), "the van's next prep")


func test_the_jeweller_is_cased_then_smashed_case_by_case() -> void:
	_open_every_heist(main)
	var job := main.jewel_job
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(main.view.heist_next.jewels, "casing")
	main.player.global_position = main.places.jewels
	_assert_job_spot(main, JewelJob, "window")
	job._case(JewelJob.CASING_S / 2.0)
	assert_almost_eq(job.casing_s, JewelJob.CASING_S / 2.0, 0.01)
	main.arsenal.aiming = true
	job._case(1.0)
	assert_eq(job.casing_s, 0.0, "a gun out spoils the casing")
	main.arsenal.aiming = false
	# Preps done (what the jobs ask for; Net hands ops to the scene's Main, which in a test is not `main`).
	main.sim.state.weapons.append("pistol")
	main.host_op({op = "heist_prep", heist = "jewels", prep = "casing"}, 1)
	main.host_op({op = "heist_prep", heist = "jewels", prep = "getaway_car"}, 1)
	assert_eq(main.view.heist_blockers.jewels, "")
	# Each smash asks the host for the next case through Net, which in a test reaches the scene's Main,
	# not `main`: the asks are made here as the host gets them.
	var smash := {op = "jewel_case", i = -1, how = "smash"}
	job.act("window")
	assert_true(job.robbing())
	main.host_op(smash.duplicate(), 1)
	assert_eq(job.smashed(), 1)
	job._since_smash = JewelJob.SMASH_S / 2.0
	job.act("window")
	assert_eq(job._since_smash, JewelJob.SMASH_S / 2.0, "one case at a time: no smash before SMASH_S")
	for i in JewelJob.CASES - 1:
		job._since_smash = JewelJob.SMASH_S
		job._smash()
		main.host_op(smash.duplicate(), 1)
	assert_eq(job.smashed(), JewelJob.CASES)
	job._physics_process(0.0)
	assert_false(job.robbing(), "every case empty ends the grab")
	_assert_clean_finish_pays("jewels")
	assert_ne(main.view.heist_blockers.jewels, "", "cooling down")


func test_the_shipment_truck_comes_at_night_and_pays_at_the_garage() -> void:
	_open_every_heist(main)
	var job := main.shipment_job
	main.player.global_position = main.places.warehouse
	assert_eq(main._spot(), "warehouse")
	assert_false(ShipmentJob.is_night(12 * 60))
	assert_true(ShipmentJob.is_night(23 * 60 + 2 * HustlerConfig.MINUTES_PER_DAY))
	main.sim.state.dirty_cash = 1000
	main.host_op({op = "heist_prep", heist = "shipment", prep = "inside_info"}, 1)
	assert_eq(main.view.heist_blockers.shipment, "")
	main.sim.state.minute = (main.sim.state.day() + 1) * HustlerConfig.MINUTES_PER_DAY + 22 * 60
	job._check_s = 0.0
	job._physics_process(0.1)
	var truck := job.truck()
	assert_not_null(truck, "the truck stands in the yard at night")
	main.host_op({op = "steal", car = ShipmentJob.TRUCK}, 1)
	assert_true(truck.has_meta("stolen"))
	assert_eq(truck.get_meta("sim_id"), -1, "not one of the sim's stolen cars")
	truck.global_position = main.places.garage + Vector3(0, 0.6, 3)
	# Net hands ops to the scene's Main, which in a test is not `main`: finish as the job asks.
	_assert_clean_finish_pays("shipment")
	assert_null(main.cars.get_node_or_null(ShipmentJob.TRUCK), "the truck is gone")


func test_the_club_needs_a_jacket_and_the_managers_keycard_then_a_drill_at_night() -> void:
	_open_every_heist(main)
	var job := main.club_job
	main.player.global_position = main.places.club
	_assert_job_spot(main, ClubJob, "door")
	main.sim.state.dirty_cash = 1000
	main.host_op({op = "heist_prep", heist = "club", prep = "disguise"}, 1)
	assert_eq(main.sim.next_prep("club"), "keycard")
	main.sim.state.minute = (main.sim.state.day() + 1) * HustlerConfig.MINUTES_PER_DAY + 22 * 60
	job._check_s = 0.0
	job._host_tick(0.1)
	var car := job.manager_car()
	assert_not_null(car, "the manager parks at night")
	car.set_meta("hacked", true)
	# A premium car: what the late game brings by now.
	main.sim.state.lockpick_level = 3
	main.sim.state.has_hacking_tool = true
	main.host_op({op = "steal", car = ClubJob.MANAGER_CAR}, 1)
	assert_eq(main.sim.next_prep("club"), "", "the keycard came with the car")
	main._emit({ev = "view", view = main._sim_view()})
	# In through the door (E) to the counting room, at the safe against its back wall.
	main.player.global_position = job._world(ClubJob.DRILL_AT) + Vector3(0, 0.1, 0)
	_assert_job_spot(main, ClubJob, "safe")
	job.act("safe")
	assert_true(job.drilling())
	job._drill(ClubJob.DRILL_S / 2.0)
	assert_true(job.drilling())
	main.player.global_position = main.places.club + Vector3(20, 0, 0)
	job._drill(0.1)
	assert_false(job.drilling(), "walking off stops the drill")
	_assert_clean_finish_pays("club")


func test_the_bank_takes_three_preps_and_a_vault_held_in_opening_hours() -> void:
	_open_every_heist(main)
	var job := main.bank_job
	main.player.global_position = main.places.bank
	assert_eq(main._spot(), "bank")
	assert_false(BankJob.is_open(20 * 60))
	main.sim.state.dirty_cash = 10000
	main.sim.state.weapons.append("pistol")
	for prep: String in ["inside_man", "thermal_drill", "getaway_car"]:
		main.host_op({op = "heist_prep", heist = "bank", prep = prep}, 1)
	assert_eq(main.sim.state.dirty_cash, 10000 - Heists.PREPS.inside_man.price - Heists.PREPS.thermal_drill.price)
	main.sim.state.minute = (main.sim.state.day() + 1) * HustlerConfig.MINUTES_PER_DAY + 11 * 60
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(main.view.heist_blockers.bank, "")
	# Planned loud (the default): in the lobby by the vault, a gun drawn asks the host for the siege. The
	# ask goes through Net, which in a test reaches the scene's Main, not `main`: made here as the host gets it.
	main.player.global_position = job.vault_at() + Vector3(0, 0.1, 0)
	main.host_op({op = "bank", act = "loud"}, 1)
	assert_true(job.drilling())
	assert_eq(job.state.phase, "loud")
	assert_almost_eq(job.state.drill_total, BankJob.VAULT_S * BankJob.crew_timer_mult(main.view), 0.01, "opening hours: no time lock")
	job._tick_host(BankJob.VAULT_S / 4.0)
	assert_almost_eq(job.state.drill_left, job.state.drill_total - BankJob.VAULT_S / 4.0, 0.01, "one of us at the vault")
	main.player.global_position = main.places.bank + Vector3(30, 0, 0)
	job._tick_host(BankJob.LEFT_GRACE_S + 0.1)
	assert_false(job.drilling(), "leaving the vault loses it")
	var cash := main.sim.state.dirty_cash
	# A run's rolled modifiers can scale the take (HeistPlans.take_mult); with no crew there is no cut.
	assert_true(main.sim.heist_crew().is_empty())
	var least: float = Heists.LIST.bank.take_min * HeistPlans.take_mult(main.sim, "bank")
	main.host_op({op = "heist_finish", heist = "bank", clean = 1.0}, 1)
	assert_gte(main.sim.state.dirty_cash - cash, floori(least))


func test_a_met_contact_is_on_the_phone_and_calls_when_a_mission_is_done() -> void:
	main.sim.state.weapons.append("pistol")
	main._emit({ev = "view", view = main._sim_view()})
	assert_true(main.phone_jobs().any(func(l: String) -> bool: return l.begins_with("Kovac: Show me")))
	main.host_op({op = "heist_finish", heist = "store", clean = 1.0}, 1)
	assert_true(main.sim.state.inbox.any(func(m: Dictionary) -> bool: return m.text.contains("Kovac") and m.text.contains("Shine")), "the call names what's next")
	assert_true(main.phone_jobs().any(func(l: String) -> bool: return l.begins_with("Kovac: Shine")))


func test_a_front_is_shaken_down_at_gunpoint_and_city_hall_sells_officials() -> void:
	main.sim.state.layer_won = true
	main.sim.state.weapons.append("pistol")
	main._arm_from_view()
	main.player.global_position = main.places.fronts.varga
	assert_eq(main._spot(), "front:varga")
	var cash := main.sim.state.dirty_cash
	main.host_op({op = "shakedown", rival = "varga"}, 1)
	assert_gt(main.sim.state.dirty_cash, cash)
	assert_true(main.sim.state.inbox.any(func(m: Dictionary) -> bool: return m.text.contains("paid up")))
	main.player.global_position = main.places.city_hall
	assert_eq(main._spot(), "city_hall")
	assert_string_contains(main._prompt(), "police captain")
	main._emit({ev = "view", view = main._sim_view()})
	assert_true(main.boss_desk.city_lines().any(func(l: String) -> bool: return l.begins_with("The Docks")))


func test_the_printer_and_the_bench_are_heard_while_they_work() -> void:
	main.view = main._sim_view().merged({printing_until = 600, flat = {cooking = ""}}, true)
	main.work_sounds._process(0.1)
	assert_true(main.work_sounds.playing(WorkSounds.PRINTER))
	assert_false(main.work_sounds.playing(WorkSounds.COOK))
	main.view = main._sim_view().merged({printing_until = -1, flat = {cooking = "chalk"}}, true)
	main.work_sounds._process(0.1)
	assert_false(main.work_sounds.playing(WorkSounds.PRINTER))
	assert_true(main.work_sounds.playing(WorkSounds.COOK))
	assert_gt(SoundBank.stream(WorkSounds.COOK).data.size(), 0)


func test_the_rivals_guard_their_fronts_and_come_back_later() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	var guards: Array = m.front_guards.guards("varga")
	assert_eq(guards.size(), FrontGuards.PER_FRONT)
	assert_false(m.front_guards.clear("varga"))
	assert_true(guards.all(func(g: Pedestrian) -> bool: return g.is_armed()))
	# At the door: a provoked man goes for the nearest player within HostEnemies.ENGAGE_REACH.
	m.player.global_position = m.places.fronts.varga + Vector3(4, 0, 0)
	m.front_guards.provoke("varga")
	assert_true(guards.all(func(g: Pedestrian) -> bool: return g.is_fighting()), "a gun drawn at the door")
	for g: Pedestrian in guards:
		g.take_damage(1000.0, m.player)
	assert_true(m.front_guards.clear("varga"), "down, the door is open")
	m.player.global_position = m.places.fronts.varga + Vector3(FrontGuards.FAR + 50, 0, 0)
	m.front_guards._physics_process(FrontGuards.RETURN_S + 1.0)
	m.front_guards._physics_process(0.1)
	assert_false(m.front_guards.clear("varga"), "new men at the door once the player is long gone")


func test_dorn_hands_out_a_crate_at_the_docks_and_it_is_handed_over_at_its_drop() -> void:
	main.sim.state.story = {dorn = {index = 0, progress = 0}}
	main.player.global_position = main.places.dorn
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(main._spot(), "dorn")
	assert_string_contains(main._prompt(), "Take a crate")
	main.host_op({op = "contraband_pickup"}, 1)
	main._emit({ev = "view", view = main._sim_view()})
	assert_true(main.phone_jobs().any(func(l: String) -> bool: return l.begins_with("Dorn: crate for drop")))
	main.player.global_position = main._crate_drop()
	assert_eq(main._spot(), "crate")
	var cash := main.sim.state.dirty_cash
	main.host_op({op = "contraband_drop"}, 1)
	assert_gt(main.sim.state.dirty_cash, cash)
	assert_true(main.sim.state.inbox.any(func(m: Dictionary) -> bool: return m.text.contains("load handed over")))


func test_a_stolen_van_in_dorns_yard_takes_a_truckload_that_needs_the_van_at_the_drop() -> void:
	main.sim.state.story = {dorn = {index = 0, progress = 0}}
	var van := _junker()
	van.kind = &"van"
	van.set_meta("stolen", true)
	van.global_position = main.places.dorn + Vector3(6, 0.6, 0)
	main.player.global_position = main.places.dorn
	main._emit({ev = "view", view = main._sim_view()})
	assert_string_contains(main._prompt(), "truckload")
	main.act()
	main.host_op({op = "contraband_pickup", truck = main.stolen_van_near(main.places.dorn) != null}, 1)
	main._emit({ev = "view", view = main._sim_view()})
	assert_true(main.sim.state.contraband.get("truck", false))
	assert_true(main.phone_jobs().any(func(l: String) -> bool: return l.begins_with("Dorn: truckload")))
	main.player.global_position = main._crate_drop()
	main.act()
	assert_true(main._message.contains("bring the van"), "no van, no sale")
	van.global_position = main._crate_drop() + Vector3(6, 0.6, 0)
	var cash := main.sim.state.dirty_cash
	main.host_op({op = "contraband_drop"}, 1)
	assert_gte(main.sim.state.dirty_cash - cash, main.config.truck_min)


func test_raiders_wait_at_the_flat_and_beating_them_ends_the_raid() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	m.sim.state.has_flat = true
	m.sim.state.raid = {rival = "varga", target = "flat", due = m.sim.state.minute + Empire.RAID_MINUTES}
	m._emit({ev = "view", view = m._sim_view()})
	assert_true(m.phone_jobs().any(func(l: String) -> bool: return l.begins_with("Raid:")))
	m.player.global_position = m.places.flat
	m.raid_job._physics_process(0.1)
	var raiders := m.raid_job.raiders()
	assert_eq(raiders.size(), RaidJob.RAIDERS)
	assert_true(raiders.all(func(g: Pedestrian) -> bool: return g.is_armed() and g.is_fighting()))
	for g: Pedestrian in raiders:
		g.take_damage(1000.0, m.player)
	var cash := m.sim.state.dirty_cash
	m.host_op({op = "raid_beaten"}, 1)
	assert_gt(m.sim.state.dirty_cash, cash)
	m._emit({ev = "view", view = m._sim_view()})
	m.raid_job._physics_process(0.1)
	assert_true(m.raid_job.raiders().is_empty(), "the raid's over")


func test_a_parked_motorbike_stands_and_is_ridden_away() -> void:
	var entry := main._new_car(0)
	entry.kind = CarSpecs.BIKE
	entry.name = "Bike1"
	# Clear ground by the player, not slot 0 where a car is parked already.
	entry.slot = -1
	entry.xform = Transform3D(Basis.IDENTITY, main.player.global_position + Vector3(3, WorldBuilder.PARKED_DROP, 0))
	main._emit(entry)
	var bike: Car = main.cars.get_node("Bike1")
	await wait_physics_frames(60)
	assert_gt(bike.global_basis.y.y, 0.9, "upright on its stand")
	bike.set_meta("unlocked", true)
	main.player.global_position = bike.door_point(Car.LEFT)
	main.seat.use()
	await wait_physics_frames(2)
	assert_eq(main.seat.car, bike)
	var start := bike.global_position
	Input.action_press(&"move_forward")
	await wait_physics_frames(120)
	Input.action_release(&"move_forward")
	assert_gt(bike.global_position.distance_to(start), 5.0, "it rides")
	assert_gt(bike.global_basis.y.y, 0.7, "and stays up")


func test_the_bus_drives_its_round_and_waits_at_a_stop() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	var buses: Array = m.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("bus"))
	assert_eq(buses.size(), 1)
	var bus: Car = buses[0]
	assert_eq(bus.kind, CarSpecs.BUS)
	m.player.global_position = bus.global_position + Vector3(0, 0, 40)
	var start := bus.global_position
	var stopped := false
	var moved := 0.0
	# Traffic on the round (random cars, the junction locks) can hold the bus up: give it a minute to reach a
	# stop, and stop watching once it has moved off and waited at one.
	for i in 120:
		await wait_physics_frames(30)
		var driver: TrafficDriver = bus.get_node("TrafficDriver")
		stopped = stopped or driver._stop_wait_s > 0.0
		moved = maxf(moved, bus.global_position.distance_to(start))
		m.player.global_position = bus.global_position + Vector3(0, 0, 40)
		if stopped and moved > 40.0:
			break
	assert_gt(moved, 40.0, "the bus gets somewhere")
	assert_true(stopped, "and waits at a stop")


func test_the_world_stays_built_round_a_partner_far_away() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	var far := m.places.bank
	var cell := WorldCells.cell_of(Vector2(far.x, far.z))
	assert_false(m.streamer.is_loaded(cell), "the bank is beyond the host's cells")
	m.on_peer_state(2, far, 0.0, "", Transform3D.IDENTITY)
	for i in 30:
		await wait_physics_frames(10)
		if m.streamer.is_loaded(cell):
			break
	assert_true(m.streamer.is_loaded(cell), "built round the partner")
	m.on_peer_left(2)
	for i in 30:
		await wait_physics_frames(10)
		if not m.streamer.is_loaded(cell):
			break
	assert_false(m.streamer.is_loaded(cell), "and let go once they leave")


func test_a_driver_stopped_beside_a_parked_car_can_still_be_carjacked() -> void:
	var parked: Car = main.cars.get_children().filter(func(c: Car) -> bool: return not c.has_meta("carjack") and not c.has_meta("armoured"))[0]
	var entry := {ev = "spawn", name = "Jacked", seed = 3, slot = -1, kind = &"sedan",
		xform = parked.global_transform.translated(parked.global_basis.x * 3.2), stolen = false, sim_id = -1, parts_off = 0,
		hacked = false, revinned = false, traffic = true, driven_by_town = true}
	main._spawn_car(entry)
	var car: Car = main.cars.get_node("Jacked")
	car.set_meta("traffic", true)
	await wait_physics_frames(20)
	# A driver who has stopped.
	car.launch(Vector3.ZERO)
	await wait_physics_frames(2)
	# Between the two cars, at the driver's door: the parked car's door is in reach too, but farther.
	main.player.global_position = car.door_point(Car.LEFT) if _flat_d(car.door_point(Car.LEFT), parked) < _flat_d(car.door_point(Car.RIGHT), parked) else car.door_point(Car.RIGHT)
	assert_lt(_flat_d(main.player.global_position, parked), CarSeat.ENTER_REACH, "the parked car is in reach")
	assert_null(main._locked_car_at_door(), "the parked car's door is farther than the driver's")
	main.seat.use()
	await wait_physics_frames(2)
	assert_eq(main.seat.car, car)


func _flat_d(at: Vector3, car: Car) -> float:
	return minf(Main._flat(at, car.door_point(Car.LEFT)), Main._flat(at, car.door_point(Car.RIGHT)))


func test_a_stolen_car_left_in_the_chop_shops_yard_sells_whole() -> void:
	var car := _junker()
	main.host_op({op = "steal", car = String(car.name)}, 1)
	main.player.global_position = main.places.chop
	assert_eq(main._spot(), "chop")
	assert_null(main._stolen_in_chop_yard())
	car.global_position = main.places.chop + Vector3(4, 0.6, 0)
	assert_eq(main._stolen_in_chop_yard(), car)
	var cash: int = main.sim.state.dirty_cash
	main.host_op({op = "chop_car", car = String(car.name)}, 1)
	await wait_physics_frames(1)
	assert_gt(main.sim.state.dirty_cash, cash, "no re-VIN needed")
	assert_false(is_instance_valid(car) and car.is_inside_tree())


func test_e_at_the_flat_goes_in_and_the_flat_works_inside() -> void:
	main.player.global_position = main.places.flat + Vector3(0, 0.1, 0)
	await wait_physics_frames(2)
	assert_true(main._at_a_room_door())
	assert_string_contains(main._hud_text(), "E  Go in")
	main.interiors.use()
	await wait_physics_frames(4)
	assert_eq(main.interiors.room_at(main.player.global_position), "flat")
	await wait_physics_frames(30)
	assert_lt(main.player.global_position.y, main.places.flat.y - Interiors.DEPTH / 2.0, "stands on the room's floor")
	main.player.global_position = main.places.flat - Vector3(0, Interiors.DEPTH - 0.1, 0)
	assert_eq(main._spot(), "flat", "the flat's work is inside")
	main.interiors.use()
	await wait_physics_frames(4)
	assert_eq(main.interiors.room_at(main.player.global_position), "")
	assert_gt(main.player.global_position.y, main.places.flat.y - 1.0, "back on the street")


func test_a_wanted_player_cant_hide_indoors() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	m.wanted.report(Wanted.Crime.ASSAULT)
	m.player.global_position = m.places.motel + Vector3(0, 0.1, 0)
	m.interiors.use()
	await wait_physics_frames(4)
	assert_eq(m.interiors.room_at(m.player.global_position), "")
	m.wanted.clear()
	m.interiors.use()
	await wait_physics_frames(30)
	assert_eq(m.interiors.room_at(m.player.global_position), "motel", "in once the police have gone")


func test_a_heist_starts_indoors_but_a_wanted_player_is_put_out_once_it_is_over() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	for id: String in ["store", "jewels", "club"]:
		m.player.global_position = m.places.get(id) + Vector3(0, 0.1, 0)
		m.interiors.use()
		await wait_physics_frames(4)
		assert_eq(m.interiors.room_at(m.player.global_position), id, "%s has a room" % id)
		m.interiors.use()
		await wait_physics_frames(4)
	m.player.global_position = m.places.jewels + Vector3(0, 0.1, 0)
	m.interiors.use()
	await wait_physics_frames(4)
	m.jewel_job.grab_s = 30.0
	m.wanted.report(Wanted.Crime.ASSAULT)
	await wait_seconds(Interiors.EJECT_S + 0.5)
	assert_eq(m.interiors.room_at(m.player.global_position), "jewels", "the grab goes on inside")
	m.jewel_job.grab_s = -1.0
	await wait_seconds(Interiors.EJECT_S + 0.5)
	assert_eq(m.interiors.room_at(m.player.global_position), "", "out on the street with the police")
	assert_gt(m.player.global_position.y, m.places.jewels.y - 1.0)


func test_a_vest_from_the_gun_dealer_soaks_up_fire() -> void:
	main.sim.state.dirty_cash = 1000
	main.player.global_position = main.places.guns
	assert_string_contains(main._prompt(), "A vest")
	main.host_op({op = "buy_armour"}, 1)
	assert_eq(main.sim.state.dirty_cash, 1000 - main.config.armour_price)
	# The host tells the buyer through Net, which in a test reaches the scene's Main, not `main`.
	main.apply_event({ev = "armour"})
	assert_eq(main.player.health.armour, Health.MAX_ARMOUR)
	assert_string_contains(main._hud_text(), "Vest 100")
	var hp := main.player.health.hp
	main.player.take_damage(20.0, null)
	assert_gt(main.player.health.hp, hp - 20.0, "the vest took some of it")
	main.sim.state.dirty_cash = 0
	assert_ne(HustlerOps.apply(main.sim, {op = "buy_armour"}, {}), "", "no money, no vest")


func test_a_guests_shot_is_drawn_on_the_host_and_a_bad_one_is_dropped() -> void:
	var before := main.get_child_count()
	main.host_op({op = "shot", weapon = "pistol", from = main.player.chest(), to = main.player.chest() + Vector3(10, 0, 0)}, 2)
	assert_gt(main.get_child_count(), before, "tracer and flash for the guest's shot")
	before = main.get_child_count()
	main.host_op({op = "shot", weapon = "pistol", from = "here", to = Vector3.ZERO}, 2)
	assert_eq(main.get_child_count(), before, "nothing drawn for a malformed shot")
	main.host_op({op = "shot", weapon = "pistol", from = main.player.chest(), to = Vector3.ZERO}, 1)
	assert_eq(main.get_child_count(), before, "the host's own shot is already on screen")


func test_a_street_race_round_the_block_under_the_time_pays() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	m.sim.state.dirty_cash = 1000
	m.player.global_position = m.places.race
	_assert_job_spot(m, FareJob, FareJob.ORGANISER)
	m.host_op({op = "race_bet"}, 1)
	# The host tells the racer through Net, which in a test reaches the scene's Main, not `m`.
	m.apply_event({ev = "race_on"})
	assert_true(m.race_job.racing())
	var car := m.cars.get_children().filter(func(c: Car) -> bool: return not c.has_meta("carjack") and not c.has_meta("armoured"))[0] as Car
	car.set_meta("unlocked", true)
	m.player.global_position = car.door_point(Car.LEFT)
	m.seat.use()
	await wait_physics_frames(2)
	assert_eq(m.seat.car, car)
	for point: Vector2 in RaceJob.route():
		car.global_position = Vector3(point.x, 0.6, point.y)
		await wait_physics_frames(2)
	assert_false(m.race_job.racing(), "over at the finish")
	# race_won went to the scene's Main too: apply it here.
	m.host_op({op = "race_won"}, 1)
	assert_eq(m.sim.state.dirty_cash, 1000 + m.config.race_stake)


func test_a_suburban_front_door_is_broken_into_by_night() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	var door: Vector3 = District.house_doors()[3]
	m.player.global_position = door
	assert_eq(m._spot(), "house")
	assert_string_contains(m._prompt(), "Break in")
	m.sim.config.burglary_wake_percent = 0
	m.sim.state.minute = 2 * HustlerConfig.MINUTES_PER_DAY + 23 * 60
	var cash: int = m.sim.state.dirty_cash
	m.host_op({op = "burgle", house = m._house_at(door)}, 1)
	assert_gt(m.sim.state.dirty_cash, cash)


func test_the_mall_is_loaded_into_a_stolen_van_at_night() -> void:
	_open_every_heist(main)
	main.sim.state.dirty_cash = 5000
	main.sim.state.minute = HustlerConfig.MINUTES_PER_DAY + 13 * 60
	main._emit({ev = "view", view = main._sim_view()})
	main.player.global_position = main.places.mall
	assert_eq(main._spot(), "job:%d:bay" % main.jobs.find(main.mall_job))
	assert_string_contains(main._prompt(), "alarm code")
	main.host_op({op = "heist_prep", heist = "mall", prep = "alarm_code"}, 1)
	assert_eq(main.sim.state.dirty_cash, 5000 - Heists.PREPS.alarm_code.price)
	var van := _junker()
	van.kind = &"van"
	van.set_meta("stolen", true)
	van.global_position = main.places.mall + Vector3(5, 0.6, 0)
	main._emit({ev = "view", view = main._sim_view()})
	main.mall_job._physics_process(0.1)
	# The prep request went to the scene's Main: do it here.
	main.host_op({op = "heist_prep", heist = "mall", prep = "box_van"}, 1)
	main.sim.state.minute = 2 * HustlerConfig.MINUTES_PER_DAY + 23 * 60
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(main.view.heist_blockers.mall, "")
	main.mall_job.act()
	assert_true(main.mall_job.loading())
	# The F that opened the shutter loaded the first pallet.
	for i in MallJob.PALLETS - 1:
		main.mall_job._since_load = MallJob.LOAD_S
		main.mall_job.act()
	assert_false(main.mall_job.loading(), "every pallet in")
	_assert_clean_finish_pays("mall")


func test_the_property_office_sells_businesses_for_clean_cash() -> void:
	main.player.global_position = main.places.agent
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(main._spot(), "agent")
	assert_string_contains(main._prompt(), "Buy the Laundromat")
	main.second_action()
	assert_string_contains(main._prompt(), "Pizzeria")
	main.sim.state.clean_cash = Businesses.LIST.pizzeria.price
	main.host_op({op = "buy_business", business = "pizzeria"}, 1)
	main._emit({ev = "view", view = main._sim_view()})
	assert_string_contains(main._prompt(), "the Pizzeria is yours")
	assert_eq(main.view.wash, Businesses.LIST.pizzeria.capacity)


func test_a_contract_s_mark_waits_under_a_beacon_and_pays_when_dead() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	m.sim.state.layer_won = true
	m.sim.state.weapons.append("pistol")
	m.player.global_position = m.places.payphone
	m._emit({ev = "view", view = m._sim_view()})
	_assert_job_spot(m, GetawayJob, GetawayJob.PAYPHONE)
	m.host_op({op = "contract_take"}, 1)
	m._emit({ev = "view", view = m._sim_view()})
	await wait_physics_frames(2)
	var at := m.hit_job.spot(m.sim.state.contract)
	assert_eq(District.district_at(at), m.sim.state.contract.district)
	assert_true(m.phone_jobs().any(func(l: String) -> bool: return l.begins_with("Contract:")))
	m.player.teleport(at + Vector3(0, 0.1, 8))
	await wait_physics_frames(4)
	assert_not_null(m.hit_job.target, "the mark is there")
	var cash := m.sim.state.dirty_cash
	m.hit_job.target.take_damage(1000.0, m.player)
	await wait_physics_frames(4)
	assert_true(m.hit_job._reported, "the host is told the mark's dead")
	# What the job asks for; Net hands ops to the current scene, which in a test is the runner.
	m.host_op({op = "contract_done"}, 1)
	assert_gt(m.sim.state.dirty_cash, cash, "paid")
	m._emit({ev = "view", view = m._sim_view()})
	await wait_physics_frames(2)
	assert_null(m.hit_job.target, "the beacon and the people go with the job")


func test_the_gallery_is_lifted_at_night_out_of_the_guards_sight() -> void:
	_open_every_heist(main)
	var job := main.gallery_job
	main.player.global_position = main.places.gallery
	assert_eq(main._spot(), "job:%d:door" % main.jobs.find(job))
	main.sim.state.dirty_cash = 2000
	main.host_op({op = "heist_prep", heist = "gallery", prep = "floor_plan"}, 1)
	assert_eq(main.sim.next_prep("gallery"), "")
	main.sim.state.minute = (main.sim.state.day() + 1) * HustlerConfig.MINUTES_PER_DAY + 23 * 60
	main._emit({ev = "view", view = main._sim_view()})
	main.interiors.use()
	await wait_physics_frames(4)
	assert_eq(main.interiors.room_at(main.player.global_position), "gallery")
	# The guard at the far end, walking away: the back-left painting is out of his sight.
	job.guard.position.x = Interiors.ROOMS.gallery.size.x / 2.0 - 1.0
	job._dir = 1.0
	var art: Node3D = job._paintings[0]
	main.player.global_position = art.global_position + Vector3(0, -1.5, 0.6)
	assert_false(job.sees(main.player.global_position))
	assert_eq(main._spot(), "job:%d:painting" % main.jobs.find(job))
	assert_string_contains(main._prompt(), "Lift the painting")
	job.act()
	assert_eq(job.lifted, 1)
	assert_false(job.loud)
	job._dir = -1.0
	job.guard.position.x = art.position.x + 5.0
	assert_true(job.sees(main.player.global_position), "turned round, he sees the player")
	await wait_physics_frames(2)
	assert_true(job.loud, "the alarm goes")
	assert_gt(main.wanted.stars if main.wanted != null else 1, 0)
	main.interiors.use()
	await wait_physics_frames(3)
	assert_eq(job.lifted, 0, "out of the door: the take is asked for and the walls hung again")
	assert_true(job._paintings.all(func(a: Node3D) -> bool: return a.visible))


func test_the_corner_shop_mixes_into_the_product_in_hand() -> void:
	main.player.global_position = main.places.store
	main._emit({ev = "view", view = main._sim_view()})
	assert_ne(main._spot(), "store", "nothing to mix: the shop is only a shop")
	main.sim.state.stock = {neon = {units = 10, quality = 0.8}}
	main.sim.state.dirty_cash = 1000
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(main._spot(), "store")
	assert_string_contains(main._prompt(), "Mix baking soda into your Neon")
	main.second_action()
	assert_string_contains(main._prompt(), "energy drink")
	# What F at the counter asks the host for (through Net, which in a test reaches the scene's Main).
	main.host_op(MarketApp.shop_act(main.view, main._shown_mix).op, 1)
	main._emit({ev = "view", view = main._sim_view()})
	assert_eq(" + ".join(Drugs.mixes_of(main.sim.state.stock.neon)), "rush", "stacked on the lot, first of up to Drugs.MAX_MIXES")
	assert_string_contains(main._hud_text(), "Neon + energy drink")


func test_the_export_quay_ships_the_kind_the_buyer_wants() -> void:
	main.sim.state.story = {dorn = {index = 0, progress = 0}}
	main._emit({ev = "view", view = main._sim_view()})
	var want := main.sim.export_kind()
	main.player.global_position = main.places.export
	assert_eq(main._spot(), "export")
	assert_string_contains(main._prompt(), CarSpecs.get_spec(want).name.to_lower())
	var car := _junker()
	car.kind = want
	car.set_meta("hacked", true)
	main.sim.state.lockpick_level = 3
	main.sim.state.has_hacking_tool = true
	main.host_op({op = "steal", car = String(car.name)}, 1)
	assert_true(car.has_meta("stolen"))
	car.global_position = main.places.export + Vector3(6, 0.6, 0)
	assert_eq(main._stolen_in_yard(main.places.export), car)
	var cash := main.sim.state.dirty_cash
	main.host_op({op = "export_car", car = String(car.name)}, 1)
	assert_gt(main.sim.state.dirty_cash, cash)
	assert_false(is_instance_valid(car) and car.get_parent() == main.cars and not car.is_queued_for_deletion(), "shipped")


## Finishes heist `id` clean with no crew and checks it paid at least its least take, scaled by the
## run's rolled modifiers (HeistPlans.take_mult).
func _assert_clean_finish_pays(id: String) -> void:
	assert_true(main.sim.heist_crew().is_empty(), "no crew, no cut")
	var least: float = Heists.LIST[id].take_min * HeistPlans.take_mult(main.sim, id)
	var cash := main.sim.state.dirty_cash
	main.host_op({op = "heist_finish", heist = id, clean = 1.0}, 1)
	assert_gte(main.sim.state.dirty_cash - cash, floori(least), "%s pays its least take" % id)


func test_walking_into_a_bag_of_lost_cash_pays_the_crew_and_the_bag_goes() -> void:
	main.free()
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.save_path = SAVE
	add_child_autofree(m)
	await wait_physics_frames(2)
	var job: LostCashJob = m.jobs.filter(func(j: WorldJob) -> bool: return j is LostCashJob)[0]
	assert_eq(job._bags.size(), LostCash.COUNT, "every bag is out on a new game")
	var cash := m.sim.state.dirty_cash
	var spot := LostCashJob.spots()[0]
	m.player.global_position = Vector3(spot.x, District.layout().height_at(spot) + 0.5, spot.y)
	m.player.velocity = Vector3.ZERO
	await wait_seconds(0.4)
	assert_true(job._asked.has(0), "walking into it asks for it")
	# What the job asks for; Net hands it to the scene's Main, which in a test is not `m`.
	m.host_op({op = "lost_cash_found", id = 0}, 1)
	assert_eq(m.sim.state.dirty_cash, cash + LostCash.PAY, "the bag pays")
	await wait_seconds(1.5)
	assert_false(job._bags.has(0), "and is gone")
