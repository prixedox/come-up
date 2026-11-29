extends Node
## One side of the two-process co-op check (tools/coop_check.sh runs both). The host waits for two
## guests in turn; the first guest steals, drives, parks, strips and sells, then leaves; the second
## joins mid-game and checks it gets the same world. Prints "<role> OK" and exits 0, or names the
## failed check and exits 1.
## Started by tools/coop_probe_tree.gd, which loads this once the autoloads (Net) exist.

const TIMEOUT_S := 30.0
## The host's save, never the player's.
const SAVE := "user://coop_probe_save.json"

var net: Node
var main: Main
var role := ""
var port := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--port="):
			port = arg.trim_prefix("--port=").to_int()
	if not role in ["host", "guest", "rejoin"] or port <= 0:
		_fail("usage: -- --role=host|guest|rejoin --port=N, got role '%s' port %d" % [role, port])
		return
	net = get_tree().root.get_node("Net")
	multiplayer.peer_connected.connect(func(id: int) -> void: print("TRACE %s peer_connected %d" % [role, id]))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: print("TRACE %s peer_disconnected %d" % [role, id]))
	multiplayer.connection_failed.connect(func() -> void: print("TRACE %s connection_failed" % role))
	_run.call_deferred()


func _run() -> void:
	var err: Error = net.host(port) if role == "host" else net.join("127.0.0.1", port)
	if err != OK:
		_fail("could not open the connection: %s" % error_string(err))
		return
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = SAVE
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().physics_frame
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		"rejoin":
			await _rejoin()


func _host() -> void:
	_remove_save()
	main.sim.state.lockpick_level = 2
	# Parts come off in seconds, not the game's minutes: the check is about the network, not the pace.
	main.config.strip_part_minutes = 2
	var start_cash: int = main.sim.state.dirty_cash
	for guest in 2:
		if not await _until(func() -> bool: return multiplayer.get_peers().size() == 1, "guest %d to join" % (guest + 1)):
			return
		var peer: int = multiplayer.get_peers()[0]
		var moved := 0.0
		while peer in multiplayer.get_peers():
			for car: Car in main.driven.get_children():
				moved = maxf(moved, car.global_position.distance_to(main.places.slots[car.get_meta("slot")].origin))
			await get_tree().physics_frame
		await _frames(5)
		if guest == 0:
			if not _check(moved > 2.0, "the guest's driving moved the car on the host (%.1f m)" % moved): return
			var s := main.sim.state
			if not _check(s.thefts == 1, "one theft in the host's sim, got %d" % s.thefts): return
			if not _check(s.stolen_cars.is_empty() and s.parts_value == 0, "car stripped and parts sold"): return
			if not _check(s.dirty_cash > start_cash, "the sale paid: $%d > $%d" % [s.dirty_cash, start_cash]): return
		if not _check(main.puppets.is_empty(), "the guest's body is gone after they left"): return
		if not _check(main.driven.get_child_count() == 0, "no car left frozen by a guest"): return
	_remove_save()
	_pass()


func _guest() -> void:
	if not await _until(func() -> bool: return net.joined, "the host's world"):
		return
	var town: Array = main.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("carjack") and not c.has_meta("bus"))
	if not _check(main.cars.get_child_count() - town.size() - 2 == main.places.slots.size(), "a car per street slot, the money van and the bus"): return
	if not _check(town.size() == main.TRAFFIC, "the host's traffic (%d cars)" % town.size()): return
	var start: Array = town.map(func(c: Car) -> Vector3: return c.global_position)
	# Six seconds: a driver can wait three at a junction, and more than half must still get somewhere.
	await _frames(360)
	var moved := range(town.size()).filter(func(i: int) -> bool: return town[i].global_position.distance_to(start[i]) > 5.0).size()
	if not _check(moved > town.size() / 2, "the host's traffic drives on the guest (%d of %d moved)" % [moved, town.size()]): return
	# Traffic isn't for stealing here: the guest takes a parked car.
	var parked: Array = main.cars.get_children().filter(func(c: Car) -> bool: return not c.has_meta("carjack") and not c.has_meta("armoured"))
	# The car farthest from where the host stands: the two players at opposite ends of the world,
	# so nothing works only because both are near each other.
	var car: Car = null
	for c: Car in parked:
		if HustlerOps.CAR_TIERS[c.kind] != HustlerConfig.CarTier.PREMIUM and (car == null
				or c.global_position.distance_to(main.places.spawn) > car.global_position.distance_to(main.places.spawn)):
			car = c
	if not _check(car != null, "a car the host's lockpick level can open"): return
	print("guest steals %s, %.0f m from the host" % [car.name, car.global_position.distance_to(main.places.spawn)])
	main.player.teleport(car.door_point(Car.LEFT) + Vector3.UP * 0.1)
	await _frames(2)
	# The lockpick minigame is the player's hands; the check is about what follows over the network.
	car.set_meta("unlocked", true)
	main.seat.use()
	if not await _until(func() -> bool: return car.has_meta("stolen") and main.seat.car == car, "the host to accept the theft"):
		return
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	Input.action_press("handbrake")
	if not await _until(func() -> bool: return car.linear_velocity.length() < 0.5, "the car to stop"):
		return
	Input.action_release("handbrake")
	main.seat.use()
	if not _check(main.seat.car == null, "got out of the car"): return
	await _frames(10)
	main.player.teleport(car.global_position + car.global_basis.x * 2.5)
	await _frames(2)
	var car_name := String(car.name)
	main.act()
	# The player stays by the car; parts come off one after another in host time.
	if not await _until(func() -> bool: return main.view.parts > 0 and main._find_car(car_name) == null, "the strip"):
		return
	var cash: int = main.view.cash
	main.player.teleport(main.places.fence + Vector3(0, 0.1, 1))
	await _frames(2)
	main.act()
	if not await _until(func() -> bool: return main.view.offer > 0, "the fence's offer"):
		return
	main.act()
	if not await _until(func() -> bool: return main.view.parts == 0 and main.view.cash > cash, "the sale"):
		return
	_pass()


func _rejoin() -> void:
	if not await _until(func() -> bool: return net.joined, "the host's world"):
		return
	var town: Array = main.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("carjack") and not c.has_meta("bus"))
	if not _check(main.cars.get_child_count() - town.size() - 2 == main.places.slots.size(), "a car per street slot, the money van and the bus"): return
	if not _check(town.size() == main.TRAFFIC, "the host's traffic (%d cars)" % town.size()): return
	var start: Array = town.map(func(c: Car) -> Vector3: return c.global_position)
	# Six seconds: a driver can wait three at a junction, and more than half must still get somewhere.
	await _frames(360)
	var moved := range(town.size()).filter(func(i: int) -> bool: return town[i].global_position.distance_to(start[i]) > 5.0).size()
	if not _check(moved > town.size() / 2, "the host's traffic drives on the guest (%d of %d moved)" % [moved, town.size()]): return
	# Traffic isn't for stealing here: the guest takes a parked car.
	var parked: Array = main.cars.get_children().filter(func(c: Car) -> bool: return not c.has_meta("carjack") and not c.has_meta("armoured"))
	var stolen := main.cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("stolen"))
	if not _check(stolen.is_empty(), "the stripped car isn't in the late joiner's world"): return
	if not _check(main.view.lockpick == 2 and main.view.cash > 200, "the late joiner sees the host's money and skill"): return
	await _frames(30)
	_pass()


## Wall-clock: headless with --fixed-fps runs frames far faster than real time, and the other
## processes start in real time.
func _until(cond: Callable, what: String) -> bool:
	var deadline := Time.get_ticks_msec() + int(TIMEOUT_S * 1000)
	while not cond.call():
		await get_tree().physics_frame
		if Time.get_ticks_msec() > deadline:
			_fail("timed out waiting for %s" % what)
			return false
	return true


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(ok: bool, what: String) -> bool:
	if not ok:
		_fail("check failed: %s" % what)
	return ok


func _pass() -> void:
	print("%s OK" % role)
	get_tree().quit(0)


func _fail(why: String) -> void:
	printerr("%s FAILED: %s" % [role, why])
	_remove_save()
	get_tree().quit(1)


func _remove_save() -> void:
	if role != "host":
		return
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with(SAVE.get_file()):
			DirAccess.remove_absolute("user://" + file)

