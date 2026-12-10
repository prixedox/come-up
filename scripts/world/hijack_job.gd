class_name HijackJob
extends WorldJob
## The cargo truck hijack in the world (plans/18-full-game-pass.md, truck-hijack). While the "hijack"
## gig runs (started by H at Kovac's payphone once his armoured van job is done, or on its own when the
## director deals a cargo tip) the host keeps one loaded box truck driving the lanes like traffic, with a
## beacon over it. Stop it by shooting or ramming it below STOP_HEALTH, or box it in clean: standing
## (under BOX_SPEED) for BOX_S with a player's car within BOX_REACH. The driver runs, the truck is
## anyone's (E). Taken, its tracker gives TRACKER_S real seconds before the police get its position (one
## star) unless it is in a buyer's yard by then. Standing in a buyer's yard (Cargo.BUYERS: Dorn's, the
## fence, the chop yard) the load is sold: gig_finish, paid by Cargo.pay.

const TRUCK := "CargoTruck"
const KIND := &"box_truck"
const SEED := 4242
## Health (of 100) below which the driver gives up and runs.
const STOP_HEALTH := 70.0
## A box-in: the truck below this speed (m/s) for BOX_S seconds with a player's car this close (m).
const BOX_SPEED := 0.5
const BOX_S := 4.0
const BOX_REACH := 6.0
## How clean a boxed-in truck is against one shot or rammed to a stop (times what's left of it).
const BOXED_CLEAN := 1.0
const ROUGH_CLEAN := 0.8
## Real seconds from taking the truck till its tracker gives it away.
const TRACKER_S := 90.0
## Within this of a buyer's place (m), standing under DELIVER_SPEED (m/s), the load is sold.
const BUYER_REACH := 14.0
const DELIVER_SPEED := 1.0
## How near the truck (m) a player on foot gets its prompt, and a player must be for the tracker's star.
const TRUCK_REACH := 5.0
const TRACKER_REACH := 40.0
## How long the runaway driver stays in the world, and how far his flight goes (nodes, m apart).
const RUNNER_S := 20.0
const RUNNER_STEPS := 6
const RUNNER_STEP := 6.0
## The host looks for a truck to put on the road (or a tip to act on) this often.
const CHECK_S := 3.0
## A new truck starts at least this far from every player when a lane allows.
const SPAWN_CLEAR := 80.0
## Seconds before a refused sale is tried again from the same yard.
const RESEND_S := 5.0

var _beacon: Beacon
## Stopped by a box-in (this run): the clean bonus.
var _boxed := false
## Real seconds left on the tracker, or -1.
var _tracker_s := -1.0
var _resend_s := 0.0
var _check_s := 0.0
## Host: this run's truck was taken (the tracker started), the wreck reported, the tip acted on.
var _taken := false
var _fail_sent := false
var _wrecked := false
var _tip_due := -1
var _box_s := 0.0


func setup(game: Main) -> void:
	super(game)
	name = "HijackJob"
	_beacon = Beacon.new()
	add_child(_beacon)
	Objective.add_source(_objectives)
	MapData.add_source(_icons)


## The truck of this run, wherever it is (town-driven, parked or driven by a guest), or null.
func truck() -> Car:
	if main.cars == null:
		return null
	var t := main.cars.get_node_or_null(TRUCK) as Car
	if t == null and main.driven != null:
		t = main.driven.get_node_or_null(TRUCK) as Car
	return t


## Whether the hijack gig is under way, by the view.
func active() -> bool:
	return _gigs().get("active", "") == Cargo.GIG


## What this run's truck carries, or "" with no run.
func cargo() -> String:
	return Cargo.kind_for(int(_gigs().get("started", 0))) if active() else ""


## The buyer (Cargo.BUYERS id) whose yard `at` is in, or "".
func buyer_at(at: Vector3) -> String:
	for id: String in Cargo.BUYERS:
		var place: Variant = main.places.get(id)
		if place is Vector3 and place != Vector3.ZERO and Main._flat(at, place) <= BUYER_REACH:
			return id
	return ""


func spot(at: Vector3) -> String:
	var t := truck()
	if t != null and t.has_meta("stolen") and Main._flat(at, t.global_position) <= TRUCK_REACH:
		return "truck"
	return ""


func act(spot_id := "") -> void:
	match spot_id:
		"truck":
			var kind := cargo()
			main._say("A truck of %s. Drive it into a buyer's yard: Dorn's, the fence's or the chop yard. %s pays best for it." % [
				Cargo.name_of(kind), Cargo.BUYERS[Cargo.best_buyer(kind)].capitalize()])


func second(spot_id := "") -> bool:
	if spot_id == "truck":
		main._say("No time to re-VIN a hot load: get it to a buyer.")
		return true
	return false


## H at the payphone (GetawayJob owns that spot and hands H here): ask about a cargo truck.
func payphone_third() -> bool:
	if main.city == null or not _payphone_offers():
		return false
	var gig: Dictionary = _gigs().get("list", {}).get(Cargo.GIG, {})
	if gig.get("open", false):
		Net.request_op({op = "gig_start", gig = Cargo.GIG})
	else:
		main._say("Kovac's man: no trucks worth the trouble till %s." % Main._clock(int(gig.get("ready_at", 0))))
	return true


## The payphone prompt's cargo-truck part (GetawayJob shows it), or "".
func payphone_prompt() -> String:
	if main.city == null or not _payphone_offers():
		return ""
	var gig: Dictionary = _gigs().get("list", {}).get(Cargo.GIG, {})
	if gig.get("open", false):
		return "H  Ask about a cargo truck"
	return "(cargo trucks again at %s)" % Main._clock(int(gig.get("ready_at", 0)))


func prompt(spot_id := "") -> String:
	match spot_id:
		"truck":
			var kind := cargo()
			return "A truck of %s: drive it into a buyer's yard (%s pays best)" % [Cargo.name_of(kind), Cargo.BUYERS[Cargo.best_buyer(kind)]]
	return ""


func busy() -> bool:
	var t := truck()
	return _tracker_s >= 0.0 or (t != null and main.seat != null and main.seat.car == t)


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var gigs: Dictionary = view.get("ext", {}).get("gigs", {})
	var gig: Dictionary = gigs.get("list", {}).get(Cargo.GIG, {})
	if gig.is_empty():
		return lines
	if gigs.get("active", "") == Cargo.GIG:
		var kind := Cargo.kind_for(int(gigs.get("started", 0)))
		lines.append("Cargo truck: a box truck of %s on the road (the beacon). Shoot it up or box it in with your car (cleaner), take it to a buyer's yard: %s pays best. By %s." % [
			Cargo.name_of(kind), Cargo.BUYERS[Cargo.best_buyer(kind)], Main._clock(int(gigs.get("due", 0)))])
	elif gig.get("open", false):
		lines.append("Cargo truck: Kovac's payphone has one going (H there).")
	elif int(gig.get("ready_at", 0)) > int(view.get("minute", 0)) and int(gig.get("done", 0)) > 0:
		lines.append("Cargo truck: the next one after %s." % Main._clock(int(gig.ready_at)))
	return lines


func event_text(e: Dictionary) -> String:
	if e.get("gig", "") != Cargo.GIG:
		return ""
	match e.get("ev", ""):
		"gig_started":
			var kind := Cargo.kind_for(int(e.get("started", 0)))
			return "Cargo truck: a box truck of %s is on the road (the beacon). Shoot it up or box it in with your car, take it, sell the load in a buyer's yard: %s pays best." % [
				Cargo.name_of(kind), Cargo.BUYERS[Cargo.best_buyer(kind)]]
		"gig_done":
			var extra: Dictionary = e.get("extra", {}) if e.get("extra", {}) is Dictionary else {}
			return "Sold the %s at %s: $%d. The truck's theirs now." % [Cargo.name_of(str(extra.get("cargo", ""))),
				Cargo.BUYERS.get(str(extra.get("buyer", "")), "the buyer"), int(e.get("pay", 0))]
		"gig_failed":
			if _wrecked:
				return "The cargo truck's a wreck: the load's worthless now."
			if e.get("late", false):
				return "The cargo truck's gone: too slow, the load's been reported stolen and nobody will touch it."
			return "The cargo job's off."
	return ""


func on_net_event(e: Dictionary) -> bool:
	match e.get("ev", ""):
		"hijack_stopped":
			_stopped(bool(e.get("boxed", false)), e.get("from", Vector3.ZERO) if e.get("from") is Vector3 else Vector3.ZERO)
			return true
		"hijack_taken":
			_tracker_s = TRACKER_S
			main._say("The truck has a tracker: %d seconds to get it into a buyer's yard before the police get its position." % roundi(TRACKER_S))
			return true
	return false


## Host: taking the truck isn't a car for the sim's books (no stolen car to strip or sell), and selling
## the load needs the truck standing in that buyer's yard.
func host_op(op: Dictionary, peer: int) -> bool:
	match op.get("op"):
		"steal":
			if op.get("car") != TRUCK or truck() == null:
				return false
			var t := truck()
			if not t.has_meta("stopped"):
				_stop(false)
			if not _taken:
				_taken = true
				main._emit({ev = "stolen", car = TRUCK, id = -1})
				main._emit({ev = "hijack_taken"})
			return true
		"gig_finish":
			if op.get("gig") != Cargo.GIG:
				return false
			var t := truck()
			var extra: Variant = op.get("extra", {})
			if not extra is Dictionary:
				return false
			var buyer: String = str(extra.get("buyer", ""))
			if t == null or not Cargo.BUYERS.has(buyer) or Main._flat(t.global_position, main.places.get(buyer)) > BUYER_REACH * 1.5:
				Net.tell(peer, {ev = "refused", reason = "The truck has to stand in the buyer's yard.", op = op})
				return true
			# The host knows what's on the truck and how it was stopped; the driver knows the damage.
			extra.cargo = Cargo.kind_for(int(SimModule.data(main.sim, "gigs").active.get("started", 0)))
			var clean: Variant = op.get("clean", 1.0)
			if clean is float or clean is int:
				op.clean = clampf(minf(float(clean), BOXED_CLEAN if _boxed else ROUGH_CLEAN), 0.0, 1.0)
	return false


func _physics_process(delta: float) -> void:
	if main == null or main.lanes == null or main.population == null:
		return
	if Net.is_host_or_offline() and main.sim != null:
		_host_tick(delta)
	var t := truck()
	if t == null:
		_beacon.visible = false
		_tracker_s = -1.0
		_boxed = false
		return
	if active():
		t.set_meta("cargo", cargo())
	# A late joiner's copy of a stopped truck: the driver's gone, the door's open.
	if t.has_meta("stopped") and not t.has_meta("unlocked"):
		t.set_meta("unlocked", true)
	var driving := main.seat.car == t
	if driving:
		_beacon.visible = false
	else:
		_beacon.show_at(t.global_position, "job", main.player.global_position)
	_resend_s -= delta
	if driving and _resend_s <= 0.0 and t.linear_velocity.length() < DELIVER_SPEED and not t.is_wrecked():
		var buyer := buyer_at(t.global_position)
		if buyer != "":
			_resend_s = RESEND_S
			Net.request_op({op = "gig_finish", gig = Cargo.GIG, clean = _clean(t), extra = {cargo = cargo(), buyer = buyer}})
	if _tracker_s >= 0.0:
		_tracker_s -= delta
		if _tracker_s < 0.0:
			_tracker_end(t)


## How clean the job is now: the stop's bonus times what's left of the truck.
func _clean(t: Car) -> float:
	return (BOXED_CLEAN if _boxed else ROUGH_CLEAN) * clampf(t.damage.health / 100.0, 0.0, 1.0)


## The tracker ran out: a truck outside a buyer's yard gives its driver (or whoever is by it) a star.
func _tracker_end(t: Car) -> void:
	_tracker_s = -1.0
	if buyer_at(t.global_position) != "":
		return
	if main.seat.car != t and Main._flat(main.player.global_position, t.global_position) > TRACKER_REACH:
		return
	if main.wanted != null:
		main.wanted.report(Wanted.Crime.CARJACK)
	Sfx.at(CrimeSounds.ALARM, t.global_position)
	main._say("The truck's tracker pinged: the police know where it is.")


## Host: the run's truck on the road while the gig runs and gone when it ends; a cargo tip starts the
## gig; a hurt or boxed-in truck stops.
func _host_tick(delta: float) -> void:
	var t := truck()
	var running := active()
	if not running:
		if t != null:
			main._emit({ev = "removed", car = TRUCK})
		_check_s -= delta
		if _check_s <= 0.0:
			_check_s = CHECK_S
			_act_on_tip()
		return
	if t == null:
		_check_s -= delta
		if _check_s <= 0.0:
			_check_s = CHECK_S
			spawn()
		return
	if t.is_wrecked():
		if not _fail_sent:
			_fail_sent = true
			_wrecked = true
			Net.request_op({op = "gig_fail", gig = Cargo.GIG})
		return
	if not t.has_meta("traffic"):
		return
	if t.damage.health < STOP_HEALTH:
		_stop(false)
		return
	if t.linear_velocity.length() < BOX_SPEED and _player_car_near(t):
		_box_s += delta
		if _box_s >= BOX_S:
			_stop(true)
	else:
		_box_s = 0.0


## Host: a cargo tip dealt and the gig free to start: start it (once per tip).
func _act_on_tip() -> void:
	for o: Dictionary in main.view.get("opportunities", []):
		if o.get("card") != Cargo.TIP_CARD or int(o.get("due", -1)) == _tip_due:
			continue
		if _gigs().get("list", {}).get(Cargo.GIG, {}).get("open", false):
			_tip_due = int(o.due)
			Net.request_op({op = "gig_start", gig = Cargo.GIG})
		return


## Host: the run's truck on a lane in the city (not out on the island's country roads), well away from every
## player when one allows, driven like traffic.
func spawn() -> void:
	var lanes: Array = main.lanes.lanes
	if lanes.is_empty():
		return
	var city := District.city_lanes(lanes)
	if city.is_empty():
		city.assign(range(lanes.size()))
	var lane := city[main._rng.randi() % city.size()]
	for _attempt in 16:
		var candidate := city[main._rng.randi() % city.size()]
		var mid: Vector2 = lanes[candidate].points[lanes[candidate].points.size() / 2]
		if _players().all(func(p: Vector3) -> bool: return Vector2(p.x, p.z).distance_to(mid) >= SPAWN_CLEAR):
			lane = candidate
			break
	var info: Dictionary = lanes[lane]
	var at: Vector2 = info.points[info.points.size() / 2]
	_taken = false
	_fail_sent = false
	_wrecked = false
	_box_s = 0.0
	main._emit({ev = "spawn", name = TRUCK, kind = KIND, seed = SEED, slot = -1, stolen = false, sim_id = -1, parts_off = 0,
		hacked = false, revinned = false, traffic = true, driven_by_town = true,
		xform = Transform3D(Basis(Vector3.UP, atan2(-info.dir.x, -info.dir.y)), Vector3(at.x, WorldBuilder.PARKED_DROP, at.y))})
	var t := truck()
	if t == null:
		return
	t.set_meta("cargo", cargo())
	TrafficDriver.attach(t, main.lanes, lane, SEED, main.population.junction_locks, BodyMesh.build(SEED)).keep_clear_of = main.player


## Host: the truck stops; everyone sees its driver bail out and run from the nearest player.
func _stop(boxed: bool) -> void:
	var t := truck()
	if t == null or t.has_meta("stopped"):
		return
	var from := t.global_position
	var best := INF
	for p in _players():
		var d := Main._flat(p, t.global_position)
		if d < best:
			best = d
			from = p
	main._emit({ev = "hijack_stopped", boxed = boxed, from = from})


## Every player: the truck stands, unlocked, and its driver runs from `from`.
func _stopped(boxed: bool, from: Vector3) -> void:
	_boxed = boxed
	var t := truck()
	if t == null or t.has_meta("stopped"):
		return
	t.set_meta("stopped", true)
	t.set_meta("unlocked", true)
	main._take_from_town(t)
	t.freeze = false
	if main.seat.car != t:
		t.set_controls(0.0, 0.0, 0.0, true)
	# Pulled out by a carjacker or bailing on his own, the driver runs (Main's CarSeat spawns nobody).
	_runner(t, from)
	main._say("Boxed in clean: the driver's bailed out. The truck's yours (E)." if boxed
		else "The truck's stopped and its driver is running. Take it (E).")


## The truck's driver, out of the cab and running from `from` down a short line of his own.
func _runner(t: Car, from: Vector3) -> void:
	var door := t.door_point(Car.LEFT)
	var away := Vector2(door.x - from.x, door.z - from.z)
	if away.length() < 0.5:
		away = Vector2(-t.global_basis.x.x, -t.global_basis.x.z)
	away = away.normalized()
	var walk := WalkGraph.new()
	for i in RUNNER_STEPS:
		walk.points.append(Vector2(door.x, door.z) + away * RUNNER_STEP * i)
		walk.neighbours.append(PackedInt32Array())
	for i in RUNNER_STEPS - 1:
		walk.neighbours[i].append(i + 1)
		walk.neighbours[i + 1].append(i)
	var ped := Pedestrian.spawn(walk, 0, SEED)
	ped.name = "CargoDriver"
	ped.tough = false
	main.add_child(ped)
	ped.global_position = door + Vector3.UP * 0.05
	ped.flee_from(from)
	get_tree().create_timer(RUNNER_S).timeout.connect(ped.queue_free)


## Whether a car a player drives is within BOX_REACH of the truck's body.
func _player_car_near(t: Car) -> bool:
	var driven: Array[Car] = []
	if main.seat.car != null:
		driven.append(main.seat.car)
	if main.driven != null:
		for c: Node in main.driven.get_children():
			if c is Car:
				driven.append(c)
	var half := Vector2(t.spec.body.x / 2.0, t.spec.body.z / 2.0)
	for c in driven:
		if c == t:
			continue
		var local := t.global_transform.affine_inverse() * c.global_position
		var edge := Vector2(clampf(local.x, -half.x, half.x), clampf(local.z, -half.y, half.y))
		if Vector2(local.x, local.z).distance_to(edge) <= BOX_REACH:
			return true
	return false


## Where every player is: the host's and each guest's body.
func _players() -> Array[Vector3]:
	var out: Array[Vector3] = [main.player.global_position]
	for puppet: Dictionary in main.puppets.values():
		out.append((puppet.body as Node3D).global_position)
	return out


func _gigs() -> Dictionary:
	return main.view.get("ext", {}).get("gigs", {})


## Whether the payphone offers trucks now: the gig is open, or only waiting out its cooldown.
func _payphone_offers() -> bool:
	var gigs := _gigs()
	var gig: Dictionary = gigs.get("list", {}).get(Cargo.GIG, {})
	if gig.is_empty() or gigs.get("active", "") != "":
		return false
	return gig.get("open", false) or int(gig.get("ready_at", 0)) > int(main.view.get("minute", 0))


## Objective source: the truck to stop, or, behind its wheel, the buyer who pays best.
func _objectives(m: Main, view: Dictionary) -> Array:
	var gigs: Dictionary = view.get("ext", {}).get("gigs", {})
	if gigs.get("active", "") != Cargo.GIG:
		return []
	var t := truck()
	if t == null:
		return []
	var kind := Cargo.kind_for(int(gigs.get("started", 0)))
	if m.seat.car == t:
		var buyer := Cargo.best_buyer(kind)
		return [{pos = m.places.get(buyer), label = "Sell the %s at %s" % [Cargo.name_of(kind), Cargo.BUYERS[buyer]], kind = "job",
			due = -1}]
	return [{pos = t.global_position, label = "Hijack the truck of %s" % Cargo.name_of(kind), kind = "job", due = int(gigs.get("due", -1))}]


## Map source: the truck while a run is on.
func _icons(view: Dictionary) -> Array:
	if view.get("ext", {}).get("gigs", {}).get("active", "") != Cargo.GIG:
		return []
	var t := truck()
	if t == null:
		return []
	return [{pos = t.global_position, glyph = "T", category = "rackets", label = "Cargo truck"}]
