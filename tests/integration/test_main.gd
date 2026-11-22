extends GutTest

var main: Main


func before_each() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_physics_frames(2)


func test_offline_player_runs_the_simulation_and_parks_a_car_per_slot() -> void:
	assert_not_null(main.sim)
	assert_eq(main.cars.get_child_count(), Greybox.SLOTS.size())


func test_steal_strip_sell_loop_pays_and_replaces_the_car() -> void:
	var car := _junker()
	main.host_op({op = "steal", car = String(car.name)}, 1)
	assert_true(car.has_meta("stolen"))
	main.host_op({op = "strip", car = String(car.name)}, 1)
	await wait_physics_frames(1)
	assert_false(is_instance_valid(car) and car.is_inside_tree(), "the stripped car is gone")
	assert_eq(main.cars.get_child_count(), Greybox.SLOTS.size(), "a new car took its slot")
	assert_gt(main.view.parts, 0)
	var cash: int = main.view.cash
	main.host_op({op = "sell"}, 1)
	assert_gt(main.view.cash, cash)
	assert_eq(main.view.parts, 0)


func test_strip_refused_for_a_car_that_was_never_stolen() -> void:
	var car := _junker()
	main.host_op({op = "strip", car = String(car.name)}, 1)
	assert_true(car.is_inside_tree())
	assert_eq(main.sim.state.parts_value, 0)


func test_guest_snapshot_rebuilds_the_same_cars() -> void:
	var world := main.snapshot()
	var other: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(other)
	await wait_physics_frames(1)
	other.load_snapshot(world)
	await wait_physics_frames(1)
	var names := []
	for car in other.cars.get_children():
		names.append(String(car.name))
	assert_eq(names.size(), Greybox.SLOTS.size())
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


func _junker() -> Car:
	for car: Car in main.cars.get_children():
		if HustlerOps.CAR_TIERS[car.kind] == HustlerConfig.CarTier.JUNKER:
			return car
	var car: Car = main.cars.get_child(0)
	main.sim.state.lockpick_level = 3
	return car
