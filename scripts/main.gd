class_name Main
extends Node3D
## The Phase 1 prototype: steal a parked car, strip it, sell the parts to the fence, with
## up to four players in one block. The host (or a lone player) runs the Hustler simulation;
## a guest sees what the host sends and asks it for every change.

## How close (m) a player must be to a stolen car to strip it.
const STRIP_REACH := 3.5
## Seconds a refusal or result stays on screen.
const MESSAGE_S := 4.0
## Which parked kind stands in for each tier when a save's stolen cars are parked again.
const KIND_OF_TIER := {
	HustlerConfig.CarTier.JUNKER: &"beater", HustlerConfig.CarTier.MID: &"sedan", HustlerConfig.CarTier.PREMIUM: &"suv",
}
## Everyone is one of these MakeHuman people (assets/people/specs, made with the engine's
## tools/people/make_person.py) instead of the engine's built-in low-poly bodies.
const PEOPLE: Array[PackedScene] = [
	preload("res://assets/people/man_jacket.gltf"), preload("res://assets/people/man_worker.gltf"),
	preload("res://assets/people/man_sweater.gltf"), preload("res://assets/people/man_old.gltf"),
	preload("res://assets/people/woman_casual.gltf"), preload("res://assets/people/woman_coat.gltf"),
	preload("res://assets/people/man_suit.gltf"),
	preload("res://assets/people/man_young.gltf"),
	preload("res://assets/people/man_heavy.gltf"),
	preload("res://assets/people/man_asian.gltf"),
	preload("res://assets/people/man_worker2.gltf"),
	preload("res://assets/people/man_elder.gltf"),
	preload("res://assets/people/woman_suit.gltf"),
	preload("res://assets/people/woman_sport.gltf"),
	preload("res://assets/people/woman_young.gltf"),
	preload("res://assets/people/woman_old.gltf"),
]

## Come Up's own keys beside the engine's: act (F) does what the place offers, second (G) its
## other offer (push the fence, buy from the fixer).
## A van counts as at a yard or a bay this near it.
const VAN_REACH := 14.0
const GAME_KEYS := {&"act": KEY_F, &"second": KEY_G, &"quality": KEY_F8, &"crew": KEY_C, &"hire": KEY_H, &"phone": KEY_TAB, &"track": KEY_T, &"map": KEY_M}
## The car radio's dial, the same in every car; &"" is off.
const STATIONS: Array[StringName] = [&"radio_pop", &"radio_brass", &""]
const STATION_NAMES := {&"radio_pop": "Radio: Pop 101", &"radio_brass": "Radio: Brass FM", &"": "Radio off"}
## A getaway car counts when left this close to the garage.
const GETAWAY_REACH := 15.0
## Holding up the corner shop: aim a gun at the till this long, within reach of the clerk.
const HOLDUP_S := 5.0
## How close a townsperson must be to buy, and how many units they take.
const DEAL_REACH := 2.5
const DEAL_UNITS := 2
## Dirty cash handed to the car wash per F.
const LAUNDER_STEP := 500
## What each crew task reads as on the HUD.
const TASK_NAMES := {"": "waiting for orders", "steal": "stealing junkers", "strip": "stripping in the garage",
	"print": "running the printer", "deal": "dealing on the corner", "cook": "cooking at the flat",
	"heist_driver": "driving on the next heist",
	"heist_hacker": "on the locks and alarms for the next heist", "heist_gunman": "the gun on the next heist"}
## The player's settings (graphics quality for now), kept between games.
const SETTINGS_PATH := "user://settings.cfg"
## Seconds of fiddling with a premium car's lock before it opens.
const HACK_S := 8.0
## Water deeper than this over the feet (m) is past wading (_tick_shore).
const DEEP_WATER := 1.3
## How far a townsperson notices a car being broken into, and where their eyes are.
const WITNESS_RANGE := 30.0
const EYE_HEIGHT := 1.6
## Cars parked again from a save are put down this high and settle onto their wheels.
const PUT_DOWN_Y := 0.6
const DEFAULT_SAVE := "user://save.json"
## Light traffic: this many cars driven by townspeople, started this far apart.
const TRAFFIC := 8
## Townspeople in the pool; how many are out round the player is each district's CROWD share of it.
const PEDESTRIANS := 40
## A front door is this near to break in at (the doors are 14 m apart at most).
const HOUSE_REACH := 2.5
const TRAFFIC_GAP := 30.0
const INVESTIGATION := ["no investigation", "rumours", "surveillance", "an informant"]

var config := HustlerConfig.new()
## Where everything is in the world this game is played in.
var places: Places
## The district's townspeople; null in the greybox. Each player has their own: nothing about
## them is sent between players yet.
var population: Population
## What townspeople saw: thefts they witness will land here (milestone 3's witnesses).
var crime_log := CrimeLog.new()
## The district's traffic lanes, which traffic and police drive; null in the greybox.
var lanes: LaneGraph
## How badly the police want this player, and the engine's dispatch that sends them: each player
## has their own, like the townspeople (shortcut: other players don't see your police; host-run
## chases come with milestone 9's combat sync). Null in the greybox.
var wanted: Wanted
var dispatch: PoliceDispatch
## The armoured van heist's van and its jobs; null in the greybox.
var van_job: VanJob
var jewel_job: JewelJob
var shipment_job: ShipmentJob
var club_job: ClubJob
var gallery_job: GalleryJob
var bank_job: BankJob
var boss_desk: BossDesk
## The crew standing at their work (CrewBodies), on every player.
var crew_bodies: CrewBodies
## Armed men at the rivals' fronts; null in the greybox (no walk graph).
var sleeper: CarSleeper
var front_guards: FrontGuards
var raid_job: RaidJob
## Contracts' targets and bodyguards; null in the greybox (no walk graph).
var hit_job: HitJob
## Host-run enemies every co-op player fights (9.5); null in the greybox (no walk graph).
var enemies: HostEnemies
var interiors: Interiors
var race_job: RaceJob
var mall_job: MallJob
## The flat's plants, lab kit and fires as they look (GrowRoom).
var grow_room: GrowRoom
var safehouse_job: SafehouseJob
var pharmacy_job: PharmacyJob
## Activities registered with register_job, asked in this order before Main's own places.
var jobs: Array[WorldJob] = []
## District.house_doors(), or none in the greybox.
var _house_doors: Array[Vector3] = []
var work_sounds: WorkSounds
## Play in the small greybox block instead of the district: the tests' quick world.
var use_greybox := false
## Host and offline: the Hustler state is written here after every change and each in-game hour.
var save_path := DEFAULT_SAVE
## Host and offline only; null on a guest.
var sim: HustlerSim
## What the HUD shows, kept on every player: the host fills it from the simulation.
var view := {}
## This player's lasting profile id (Profile, through Net): per-player views pick their part by it.
var my_profile_id: String:
	get:
		return Net.my_id
var cars: Node3D
## Cars another player is driving: out of `cars` so our CarSeat can't take them, and frozen
## so only that player's updates move them.
var driven: Node3D
var player: Player
var camera: FollowCamera
## ArtStyle's banknote print over the frame.
var print_pass: ArtStyle.Print
var seat: CarSeat
var arsenal: Arsenal
## Which of the gun dealer's goods G last showed (F buys it), or -1.
var _shown_weapon := -1
## The product G last showed at the flat (H cooks it), and the cook being played, or null.
var _shown_product := "chalk"
var _cooking: CookMinigame
## Seconds left aiming at the clerk before they empty the till, or -1 when no holdup is on.
var _holdup_s := -1.0
## The business the property office shows (an index into Businesses.LIST).
var _shown_business := 0
## What the corner shop shows (an index into MarketApp.shop_options: the mixes, then the recipes).
var _shown_mix := 0
var _holdup_over := false
var hud: Hud
var sfx: Sfx
## peer id -> {body: BodyMesh, car: String}
var puppets := {}
var _rng := RandomNumberGenerator.new()
var _next_car := 0
var _minute_s := 0.0
var _saved_hour := -1
## The stolen car this player is stripping, part after part, or "".
var _working_car := ""
var _print_panel: PrintPanel
## The premium car whose lock this player is hacking: {car: name, left: seconds}, or empty.
var _hacking := {}
## The lock this player is picking, and the car's name, or null.
var _picking: LockPick
var _picking_car := ""
## Sun, sky and night lights, set from the simulation's clock.
var day_cycle: DayCycle
## The streamed city and what fills its cells near the player; null in the greybox.
var city: Node3D
var streamer: WorldStreamer
## Where the player last stood on dry land, and when the water is next checked (_tick_shore).
var _last_dry := Vector3.ZERO
var _shore_s := 0.0
## The host's weather; guests copy it from the view each second.
var weather := Weather.new()
var music: Music
var pause_menu: PauseMenu
var phone: Phone
## The player's own pin on the map (the phone's Track buttons or a click on the city map set it), Vector3.ZERO for none.
var custom_pin := Vector3.ZERO
## Host: the simulation event _show_sim_events is putting into words; its "done" texts go to the inbox.
var _inbox_event := {}
var _station := 0
var settings := Settings.new()
## Host and offline: the playtest log of this session (milestone 6.3).
var session_log := SessionLog.new()
var environment: Environment
var sun: DirectionalLight3D
var overlay: CanvasLayer
var _view_s := 0.0
## Which of the fixer's candidates C last showed (H signs them), or -1.
## Which worker C orders, an index into the crew (H away from the fixer steps it).
var _shown_worker := 0
## The save the title menu picked for the next Main, "" for the default or the command line's.
static var chosen_save := ""
var _shown_candidate := -1
var _message := ""
var _message_s := 0.0
## Which of Objective.candidates the waypoint and beacon show (T cycles it); -1 for the first.
var tracked_index := -1
var waypoint: WaypointMarker
var minimap: Minimap
var city_map: CityMap
## The opening card and first-hour tips (onboarding).
var hints := Hints.new()
## Host: _load_or_new_game started a new game, so the opening card shows.
var _fresh_game := false
## The route to the tracked objective on the minimap and the city map, and the pin's arrival.
var gps: Gps
## HOSPITALISED / BUSTED: holds the keys until the player goes on (DownScreen).
var down_screen: DownScreen


func _ready() -> void:
	if chosen_save != "":
		save_path = chosen_save
		chosen_save = ""
	# `-- --save=user://other.json` plays from another save: smoke tests and testers' second games.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			save_path = arg.trim_prefix("--save=")
		# `-- --slice`: the test map, the v5 island's City (SliceMap), in place of the district grid.
		elif arg == "--slice":
			District.slice = true
	BodyMesh.use_people(PEOPLE)
	CityCars.register_all()
	CityWeapons.register_all()
	AudioBuses.ensure()
	# The engine's sounds synthesise on a worker while the world builds; nothing plays before the wait.
	WorkSounds.register()
	CrimeSounds.register()
	FightJob.register_sounds()
	IslandSounds.register()
	var sounds := WorkerThreadPool.add_task(SoundBank.warm)
	var score := WorkerThreadPool.add_task(SoundBank.warm_music)
	ArtStyle.install()
	_add_environment()
	ArtStyle.watch(get_tree(), self)
	if use_greybox:
		places = Greybox.places()
		add_child(Greybox.build())
	else:
		places = District.places()
		city = District.build()
		add_child(city)
	WorkerThreadPool.wait_for_task_completion(sounds)
	WorkerThreadPool.wait_for_task_completion(score)
	music = Music.new()
	add_child(music)
	music.choose = func() -> StringName: return Music.cue_for(false, _tense(), STATIONS[_station] if seat != null and seat.car != null else &"")
	sfx = Sfx.new()
	add_child(sfx)
	var ground: EstateLayout = null if use_greybox else District.layout()
	sfx.setup(func(pos: Vector3) -> StringName: return GroundBuilder.footing(ground, pos) if ground != null else &"pavement")
	if ground != null:
		var ambience := Ambience.new()
		add_child(ambience)
		ambience.setup(day_cycle.clock, weather, ground)
	if ground != null and not District.slice:
		var island_sounds := IslandSounds.new()
		add_child(island_sounds)
		island_sounds.setup(self)
	cars = Node3D.new()
	cars.name = "Cars"
	add_child(cars)
	driven = Node3D.new()
	driven.name = "Driven"
	add_child(driven)
	camera = FollowCamera.new()
	add_child(camera)
	player = Player.new()
	player.camera_yaw_source = camera.yaw_pivot
	add_child(player)
	player.global_position = places.spawn
	camera.follow(player)
	# Parked cars stand frozen till traffic or a player comes near: their wheel rays cost ~70 µs a tick each.
	sleeper = CarSleeper.new()
	add_child(sleeper)
	sleeper.setup(cars, player)
	if city != null:
		streamer = WorldStreamer.new()
		add_child(streamer)
		streamer.setup(District.layout(), city.get_node("Cells"), player)
		GroundDetail.bare = SliceMap.paved_at if District.slice and ArtStyle.REALISTIC else Callable()
		if not District.slice:
			IslandLook.add(city, District.layout(), streamer)
			if not get_tree().node_added.is_connected(IslandLook.dress):
				get_tree().node_added.connect(IslandLook.dress)
			IslandLook.dress_tree(city)
		elif ArtStyle.REALISTIC:
			if not get_tree().node_added.is_connected(RealGround.dress):
				get_tree().node_added.connect(RealGround.dress)
			RealGround.dress_tree(city)
			RealGround.restyle_engine()
			DayCycle.day_ambient = 1.7
			DayCycle.night_ambient = 2.6
			DayCycle.night_fill = Color("6c7890")
			RealGround.set_zones(SliceMap.paving_image(), SliceMap.zone_world_rect())
		_load_around(places.spawn)
	camera.camera.make_current()
	seat = CarSeat.new()
	add_child(seat)
	seat.setup(player, camera, cars)
	seat.entered.connect(_on_entered)
	# E at a locked car picks the lock first; the seat only takes E once it's open.
	seat.e_claimed = func() -> bool: return _locked_car_at_door() != null or _armoured_at_door() or _at_a_room_door()
	seat.exited.connect(func(car: Car) -> void: Net.send_parked(car.name, car.global_transform))
	seat.exited.connect(_check_getaway_car)
	arsenal = Arsenal.new()
	player.add_child(arsenal)
	arsenal.setup(player, camera, crime_log)
	arsenal.fired.connect(_on_fired)
	player.died.connect(_on_died)
	if not use_greybox:
		var layout := District.layout()
		_house_doors = District.house_doors()
		var walk := WalkGraph.from_layout(layout)
		lanes = LaneGraph.from_layout(layout)
		# An empty lane graph: Come Up drives its own traffic (_add_traffic), in its own kinds.
		population = Population.spawn(layout, walk, LaneGraph.new(), 2026, cars, player, crime_log, PEDESTRIANS, 0, _crowd)
		add_child(population)
		arsenal.noise.connect(population.hear)
		_add_police(walk)
		van_job = VanJob.new()
		van_job.setup(self)
		add_child(van_job)
		enemies = HostEnemies.new()
		add_child(enemies)
		enemies.setup(self, walk)
		front_guards = FrontGuards.new()
		add_child(front_guards)
		front_guards.setup(self, walk)
		raid_job = RaidJob.new()
		add_child(raid_job)
		raid_job.setup(self, walk)
		hit_job = HitJob.new()
		add_child(hit_job)
		hit_job.setup(self, walk)
	interiors = Interiors.new()
	add_child(interiors)
	interiors.setup(self)
	gallery_job = register_job(GalleryJob.new()) as GalleryJob
	race_job = RaceJob.new()
	add_child(race_job)
	race_job.setup(self)
	mall_job = register_job(MallJob.new()) as MallJob
	register_job(DirectorJob.new())
	register_job(FightJob.new())
	register_job(HeistRoles.new())
	register_job(CustomerJob.new())
	register_job(BizJob.new())
	grow_room = register_job(GrowRoom.new()) as GrowRoom
	safehouse_job = register_job(SafehouseJob.new()) as SafehouseJob
	register_job(EvidenceJob.new())
	register_job(StashJob.new())
	register_job(BossJob.new())
	register_job(GetawayJob.new())
	register_job(FareJob.new())
	register_job(TurfJob.new())
	register_job(ArmsJob.new())
	register_job(SnitchJob.new())
	register_job(CollectJob.new())
	pharmacy_job = register_job(PharmacyJob.new()) as PharmacyJob
	register_job(TailJob.new())
	register_job(FenceDocksJob.new())
	register_job(HijackJob.new())
	register_job(ClothesJob.new())
	# A world with streets follows hot crates with a tail car (TailJob); the greybox keeps the hidden roll.
	config.tail_in_world = lanes != null
	jewel_job = register_job(JewelJob.new()) as JewelJob
	register_job(ModShopJob.new())
	register_job(ConsJob.new())
	register_job(LostCashJob.new())
	shipment_job = ShipmentJob.new()
	shipment_job.setup(self)
	add_child(shipment_job)
	club_job = register_job(ClubJob.new()) as ClubJob
	bank_job = register_job(BankJob.new()) as BankJob
	boss_desk = BossDesk.new()
	boss_desk.setup(self)
	add_child(boss_desk)
	crew_bodies = CrewBodies.new()
	add_child(crew_bodies)
	crew_bodies.setup(self)
	work_sounds = WorkSounds.new()
	add_child(work_sounds)
	work_sounds.setup(self)
	overlay = CanvasLayer.new()
	add_child(overlay)
	hud = Hud.new()
	overlay.add_child(hud)
	minimap = Minimap.new()
	overlay.add_child(minimap)
	minimap.setup(self)
	waypoint = WaypointMarker.new()
	overlay.add_child(waypoint)
	waypoint.setup(self)
	phone = Phone.new()
	overlay.add_child(phone)
	phone.setup(self)
	Phone.add_app("me", "Me", SkillEffects.phone_rows)
	hints.setup(self)
	Phone.add_app("market", "Market", func(v: Dictionary) -> Array: return MarketApp.rows(v, District.district_at(player.global_position) if city != null else ""))
	city_map = CityMap.new()
	overlay.add_child(city_map)
	city_map.setup(self)
	gps = Gps.new()
	add_child(gps)
	gps.setup(self)
	pause_menu = PauseMenu.new()
	overlay.add_child(pause_menu)
	pause_menu.setup(settings, _settings_path(), camera, _set_quality, _save_and_quit)
	down_screen = DownScreen.new()
	overlay.add_child(down_screen)
	down_screen.setup(self)
	hud.watch_phone(phone)
	var morning := MorningReport.new()
	add_child(morning)
	morning.setup(self)
	PauseMenu.apply_all(settings, camera)
	for action: StringName in GAME_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = GAME_KEYS[action]
			InputMap.action_add_event(action, key)
	for action in Pad.bind():
		push_warning("Main: no action %s to give the controller" % action)
	if Net.is_host_or_offline():
		_rng.seed = Time.get_ticks_usec()
		sim = HustlerSim.new(config, _load_or_new_game())
		# Only the player's own game is logged: tests, smoke runs and probes play from other saves.
		if save_path in Title.SLOTS:
			session_log.open()
		session_log.write(sim.state.minute, {ev = "session_start", cash = sim.state.dirty_cash, debt = sim.state.debt_balance})
		_park_loaded_stolen_cars()
		for slot in places.slots.size():
			_fill_slot(slot)
		if population != null:
			_add_traffic(lanes)
			_add_bus(lanes)
			van_job.spawn()
		view = _sim_view()
		_sync_sky()
		if _fresh_game and save_path in Title.SLOTS:
			hints.intro()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("act") and _cooking != null:
		_cooking.press()
		if _cooking.done():
			Net.request_op({op = "cook", product = _shown_product, quality = _cooking.quality()})
			_cooking = null
	elif event.is_action_pressed("act") and seat.car == null:
		act()
	elif event.is_action_pressed("quality"):
		cycle_quality()
	elif event.is_action_pressed("phone"):
		phone.toggle()
	elif event.is_action_pressed("radio") and seat.car != null:
		_station = (_station + 1) % STATIONS.size()
		_say(STATION_NAMES[STATIONS[_station]])
	elif waypoint.takes(event):
		waypoint.track_next()
	elif event.is_action_pressed("crew") and seat.car == null:
		crew_action()
	elif event.is_action_pressed("hire") and seat.car == null and _flat(player.global_position, places.flat) <= Places.REACH:
		_start_cook()
	elif event.is_action_pressed("hire") and seat.car == null and _spot() == "guns":
		Net.request_op({op = "buy_armour"})
	elif event.is_action_pressed("hire") and seat.car == null and _job_third():
		pass
	elif event.is_action_pressed("hire") and seat.car == null:
		hire_action()
	elif event.is_action_pressed("second") and seat.car == null:
		second_action()
	elif event.is_action_pressed("use") and seat.car == null and _locked_car_at_door() != null:
		_pick(_locked_car_at_door())
	elif event.is_action_pressed("use") and seat.car == null and _at_a_room_door():
		interiors.use()


func _physics_process(delta: float) -> void:
	if sim != null:
		_minute_s += delta * HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE / 60.0
		if _minute_s >= 1.0:
			sim.advance(int(_minute_s))
			_minute_s -= int(_minute_s)
		if not sim.events.is_empty():
			_show_sim_events()
			_emit({ev = "view", view = _sim_view()})
			save()
		if sim.state.minute / 60 != _saved_hour:
			session_log.write(sim.state.minute, {ev = "hour", cash = sim.state.dirty_cash, clean = sim.state.clean_cash,
				debt = sim.state.debt_balance, parts = sim.state.parts_value, heat = sim.state.heat, crew = sim.state.crew.size()})
			save()
		_view_s -= delta
		if _view_s <= 0.0:
			_view_s = 1.0
			_emit({ev = "view", view = _sim_view()})
	_tick_holdup(delta)
	_tick_shore(delta)
	if _cooking != null:
		if _flat(player.global_position, places.flat) > Places.REACH:
			_cooking = null
			_say("Walked off the bench: the cook's off.")
		else:
			_cooking.tick(delta)
	if _picking != null:
		var picked := _find_car(_picking_car)
		if picked == null or _flat(player.global_position, picked.global_position) > STRIP_REACH:
			_picking = null
			_say("Stopped picking the lock.")
		else:
			_picking.tick(delta)
	if not _hacking.is_empty():
		var locked := _find_car(_hacking.car)
		if locked == null or seat.car != null or _flat(player.global_position, locked.global_position) > STRIP_REACH:
			_hacking = {}
			_say("Stopped hacking: stay by the car.")
		else:
			_hacking.left -= delta
			if _hacking.left <= 0.0:
				Net.request_op({op = "hack", car = _hacking.car})
				_hacking = {}
	if _working_car != "":
		var working := _find_car(_working_car)
		if working == null or seat.car != null or _flat(player.global_position, working.global_position) > STRIP_REACH:
			Net.request_op({op = "stop_work", car = _working_car})
			_working_car = ""
			_say("Stopped stripping: stay by the car to keep working.")
	if population != null:
		Net.send_traffic(delta, _traffic_moves())
	var driving := seat.car
	var facing := player.facing()
	Net.send_state(delta, player.global_position, atan2(-facing.x, -facing.z),
		driving.name if driving else "", driving.global_transform if driving else Transform3D.IDENTITY)
	_message_s -= delta
	hints.tick(delta)
	hud.refresh(_hud_sections())


## Where the player stands, as the thing F would do there, checked in order (the first that fits wins):
## "van" (the stopped money van's back doors: it stops anywhere in town, so it comes before the place it stopped by),
## a registered world job's "job:<index>:<id>" (see register_job: the jeweller and the club are jobs), "warehouse", "bank", "crew_body", "agent", "store", "fixer", "race", "payphone", "chop", "export", "dorn", "crate", "drop", "dealer", "motel", "guns", "flat", "buyer", "front", "fence", "shark",
## "rent_garage", "working" (someone's on the nearest stolen car), "strip", "hack", "printer", or "".
func _spot() -> String:
	var at := player.global_position
	if van_job != null and van_job.at_back_doors():
		return "van"
	var job_spot := _job_spot(at)
	if job_spot != "":
		return job_spot
	if shipment_job.at_warehouse():
		return "warehouse"
	if bank_job.at_bank():
		return "bank"
	# Below the heist marks: a worker standing near one must not hide F there or HeistPlanner's G.
	if crew_bodies.index_at(at) >= 0:
		return "crew_body"
	var boss := boss_desk.spot()
	if boss != "":
		return boss
	if _flat(at, places.agent) <= Places.REACH:
		return "agent"
	if _flat(at, places.store) <= Places.REACH and not view.get("stock", {}).is_empty():
		return "store"
	if _flat(at, places.fixer) <= Places.REACH:
		return "fixer"
	if city != null and _flat(at, places.race) <= Places.REACH:
		return "race"
	if city != null and _flat(at, places.payphone) <= Places.REACH:
		return "payphone"
	if _house_at(at) >= 0:
		return "house"
	if _flat(at, places.chop) <= Places.REACH:
		return "chop"
	if _flat(at, places.export) <= Places.REACH:
		return "export"
	if _flat(at, places.dorn) <= Places.REACH:
		return "dorn"
	if not view.get("contraband", {}).is_empty() and _flat(at, _crate_drop()) <= Places.REACH:
		return "crate"
	if view.get("package_due", -1) >= 0 and _flat(at, _drop()) <= Places.REACH:
		return "drop"
	for spot: String in ["dealer", "motel", "guns", "flat"]:
		if _flat(at, places.get(spot)) <= Places.REACH:
			return spot
	if _buyer_near(at) != null and not view.get("stock", {}).is_empty():
		return "buyer"
	for spot: String in ["front", "fence", "shark"]:
		if _flat(at, places.get(spot)) <= Places.REACH:
			return spot
	if _flat(at, places.garage) <= Places.REACH and not view.get("has_garage", false):
		return "rent_garage"
	var car := _nearest_stolen(at)
	if car:
		return "working" if view.get("working", {}).has(String(car.name)) else "strip"
	if _nearest_locked(at) != null:
		return "hack"
	if _flat(at, places.garage) <= Places.REACH:
		return "printer"
	return ""


## F on foot: what the place the player stands at offers (see _spot).
func act() -> void:
	var at := player.global_position
	var where := _spot()
	if where.begins_with("job:"):
		_job_of(where).act(_job_spot_id(where))
		return
	if where.begins_with("front:") or where == "city_hall":
		boss_desk.act(where)
		return
	match where:
		"crew_body":
			_shown_worker = crew_bodies.index_at(at)
			_say(crew_bodies.line(_shown_worker))
		"van":
			van_job.act()
		"warehouse":
			shipment_job.act()
		"bank":
			bank_job.act()
		"fixer":
			if view.get("job_active", false):
				_say("Fixer: %s" % view.job_brief)
			else:
				Net.request_op({op = "take_job"})
		"house":
			Net.request_op({op = "burgle", house = _house_at(at)})
		"race":
			if race_job.racing():
				_say("You're in a race already: the ring.")
			else:
				Net.request_op({op = "race_bet"})
		"chop":
			var stolen := _stolen_in_chop_yard()
			if stolen == null:
				_say("Chop shop: drive a stolen car into the yard, get out, then F. VIN or no VIN.")
			else:
				Net.request_op({op = "chop_car", car = String(stolen.name)})
		"export":
			var ship := _stolen_in_yard(places.export)
			if ship == null:
				_say("Export quay: drive the stolen car the buyer wants into the yard, get out, then F.")
			else:
				Net.request_op({op = "export_car", car = String(ship.name)})
		"payphone":
			Net.request_op({op = "contract_take"})
		"store":
			var shop := MarketApp.shop_act(view, _shown_mix)
			if shop.has("op"):
				Net.request_op(shop.op)
			else:
				_say(shop.say)
		"agent":
			Net.request_op({op = "buy_business", business = Businesses.LIST.keys()[_shown_business]})
		"dorn":
			Net.request_op({op = "contraband_pickup", truck = stolen_van_near(places.dorn) != null})
		"crate":
			if view.contraband.get("truck", false) and stolen_van_near(_crate_drop()) == null:
				_say("The buyer wants the whole load: bring the van to the drop.")
			else:
				Net.request_op({op = "contraband_drop"})
		"drop":
			Net.request_op({op = "deliver"})
		"dealer":
			var car := _revinned_on_lot()
			if car == null:
				_say("Dealer: bring me a car with a clean VIN, parked on the lot.")
			else:
				Net.request_op({op = "sell_car", car = String(car.name)})
		"motel":
			Net.request_op({op = "sleep" if view.has_motel_room else "rent_motel"})
		"guns":
			_buy_shown_weapon()
		"flat":
			_tend_flat()
		"buyer":
			_deal()
		"front":
			if view.get("has_front", false):
				Net.request_op({op = "launder", amount = mini(LAUNDER_STEP, view.cash)})
			else:
				Net.request_op({op = "buy_front"})
		"fence":
			if view.fence_closed_until > view.minute:
				_say("The fence won't deal with you until %s." % _clock(view.fence_closed_until))
			elif view.offer < 0 and view.parts > 0:
				Net.request_op({op = "offer"})
			else:
				Net.request_op({op = "sell"})
		"shark":
			Net.request_op({op = "pay_debt"})
		"rent_garage":
			Net.request_op({op = "rent_garage"})
		"working":
			_say("Someone is already working on that car.")
		"strip":
			_working_car = String(_nearest_stolen(at).name)
			Net.request_op({op = "strip", car = _working_car})
		"hack":
			_start_hack(_nearest_locked(at))
		"printer":
			_work_printer()
		_:
			_say("Nothing to do here. The fixer has work (F). Pick a car's lock (E), strip it (F) or re-VIN it in "
				+ "the garage (G), sell at the fence (F, G to haggle), print in the garage (F), pay the shark (F).")


## What the keys do where the player stands, for the HUD: the same _spot as F.
func _prompt() -> String:
	var where := _spot()
	if where.begins_with("job:"):
		return _job_of(where).prompt(_job_spot_id(where))
	if where.begins_with("front:") or where == "city_hall":
		return boss_desk.prompt(where)
	match where:
		"crew_body": return "F  Talk to %s   C  Next order" % String(view.crew[crew_bodies.index_at(player.global_position)].name).get_slice(" ", 0)
		"van": return "F  Crack the van's back doors"
		"warehouse": return shipment_job.prompt()
		"bank": return bank_job.prompt()
		"fixer": return "F  %s   G  %s   C  Crew" % ["Hear the job again" if view.get("job_active", false) else "Take a job",
			"Buy the hacking tool" if view.tool_for_sale else "Room for more crew ($%d clean)" % config.crew_slot_price]
		"house": return "F  Break in and clear the place out (after %02d:00)" % (config.burglary_from / 60)
		"race": return race_job.prompt()
		"chop": return "F  Sell the stolen car in the yard whole (%d%% of its parts)" % config.chop_percent
		"store": return MarketApp.shop_prompt(view, _shown_mix)
		"export":
			var wanted_kind: String = view.get("export", "")
			if wanted_kind == "":
				return "Export quay: the buyer's had his car today"
			return "F  Ship a stolen %s (the buyer's order today)" % CarSpecs.get_spec(StringName(wanted_kind)).name.to_lower()
		"payphone":
			return "F  Answer the payphone (a contract)" if view.get("contract", {}).is_empty() else "The payphone: you've a job on (Tab: where)"
		"agent":
			var id: String = Businesses.LIST.keys()[_shown_business]
			if id in view.get("businesses", []):
				return "Property: the %s is yours   G  Next" % Businesses.name_of(id)
			return "F  Buy the %s ($%d clean)   G  Next" % [Businesses.name_of(id), Businesses.LIST[id].price]
		"dorn":
			if not view.get("contraband", {}).is_empty():
				return "Dorn's yard: the load's on you (Tab: where)"
			return "F  Load the van with a truckload" if stolen_van_near(places.dorn) != null \
				else "F  Take a crate (a stolen van in the yard takes a truckload)"
		"crate": return "F  Hand over Dorn's load"
		"drop": return "F  Drop the package"
		"dealer": return "F  Sell the re-VINned car on the lot"
		"motel": return "F  %s" % ("Sleep" if view.has_motel_room else "Rent a room ($%d a night)" % config.motel_rent_per_day)
		"guns": return "G  See the next weapon   F  Buy it   H  A vest ($%d)" % config.armour_price
		"flat": return "F  %s   G  Pick a cook   H  Cook it" % ("Rent the flat ($%d a day)" % config.flat_rent_per_day
			if not view.get("has_flat", false) else "Tend the plants")
		"buyer": return "F  Deal"
		"front": return "F  %s" % ("Hand over $%d to wash" % LAUNDER_STEP if view.get("has_front", false) else "Buy the car wash ($%d)" % config.front_price)
		"fence": return "F  %s   G  Push for more" % ("Ask for an offer" if view.offer < 0 and view.parts > 0 else "Sell")
		"shark": return "F  Pay the shark   G  Bribe his cop"
		"rent_garage": return "F  Rent the garage ($%d a day)" % config.garage_rent_per_day
		"strip": return "F  Strip the next part   G  Re-VIN it"
		"hack": return "F  Hack the lock"
		"printer": return "F  Work the printer"
	return ""


## G: at the fence push his offer up, at the risk of him walking off; at the fixer buy the
## hacking tool.
func second_action() -> void:
	var at := player.global_position
	var job_spot := _job_spot(at)
	if job_spot != "" and _job_of(job_spot).second(_job_spot_id(job_spot)):
		return
	if HeistPlanner.second(self):
		return
	var boss := boss_desk.spot()
	if boss != "":
		boss_desk.second(boss)
	elif _flat(at, places.store) <= Places.REACH and not view.get("stock", {}).is_empty():
		_shown_mix = (_shown_mix + 1) % MarketApp.shop_options(view).size()
		_say(MarketApp.shop_line(view, _shown_mix))
	elif _flat(at, places.agent) <= Places.REACH:
		_shown_business = (_shown_business + 1) % Businesses.LIST.size()
		var b: Dictionary = Businesses.LIST.values()[_shown_business]
		_say("Property: %s, $%d clean. Washes $%d more a night and takes $%d clean a day. F: buy. G: next." % [
			b.name, b.price, b.capacity, b.income])
	elif _flat(at, places.fence) <= Places.REACH:
		if view.offer < 0:
			_say("Ask the fence for an offer first (F).")
		else:
			Net.request_op({op = "push"})
	elif _flat(at, places.flat) <= Places.REACH:
		var cookable: Array = Drugs.PRODUCTS.keys().filter(func(p: String) -> bool: return not Drugs.PRODUCTS[p].grown)
		_shown_product = cookable[(cookable.find(_shown_product) + 1) % cookable.size()]
		var spec: Dictionary = Drugs.PRODUCTS[_shown_product]
		_say("Bench: %s, ingredients $%d, %d min. H: cook it. G: next." % [spec.name, spec.ingredients,
			spec.cook_minutes / HustlerConfig.GAME_MINUTES_PER_REAL_MINUTE])
	elif _flat(at, places.guns) <= Places.REACH:
		var goods: Array = config.weapon_prices.keys()
		_shown_weapon = (_shown_weapon + 1) % goods.size()
		var id: String = goods[_shown_weapon]
		var owned: bool = id in view.get("weapons", [])
		_say("Dealer: %s, %s.%s F: buy. G: next." % [CityWeapons.name_of(StringName(id)),
			"a box of rounds $%d" % config.ammo_price if owned else "$%d" % config.weapon_prices[id], Rep.dealer_note(id, view)])
	elif _flat(at, places.fixer) <= Places.REACH:
		Net.request_op({op = "buy_tool" if view.tool_for_sale or not view.get("layer_won", false) else "buy_crew_slot"})
	elif _flat(at, places.shark) <= Places.REACH:
		Net.request_op({op = "bribe"})
	elif _nearest_stolen(at) != null:
		var car := _nearest_stolen(at)
		if view.get("working", {}).has(String(car.name)):
			_say("Someone is already working on that car.")
		else:
			_working_car = String(car.name)
			Net.request_op({op = "revin", car = _working_car})
	elif not view.get("crew", []).is_empty() and view.get("layer_won", false):
		boss_desk.appoint_here(view.crew[_shown_worker % view.crew.size()])


## C: at the fixer, the next person he can vouch for; anywhere else, the next job for our worker.
func crew_action() -> void:
	if _flat(player.global_position, places.fixer) <= Places.REACH:
		var people: Array = view.get("candidates", [])
		if not view.get("layer_won", false):
			_say("Fixer: crew? Pay off the shark first, then we talk.")
		elif people.is_empty():
			_say("Fixer: nobody new this week.")
		else:
			_shown_candidate = (_shown_candidate + 1) % people.size()
			_say("Fixer: %s. H: sign them for $%d. C: next." % [_describe(people[_shown_candidate]), view.signing_fee])
		return
	var crew: Array = view.get("crew", [])
	if crew.is_empty():
		_say("No crew yet. The fixer finds people once you've made it (C at the fixer).")
		return
	_shown_worker = crew_bodies.index_at(player.global_position, _shown_worker)
	var worker: Dictionary = crew[_shown_worker % crew.size()]
	if worker.jailed:
		Net.request_op({op = "bail", crew = worker.id})
		return
	if worker.raise_asked:
		Net.request_op({op = "give_raise", crew = worker.id})
		return
	var next: String = Crew.TASKS[(Crew.TASKS.find(worker.task) + 1) % Crew.TASKS.size()]
	var district := District.district_at(player.global_position) if city != null else "old_town"
	Net.request_op({op = "assign", crew = worker.id, task = next, district = district})
	var corner: String = " in %s" % Districts.name_of(district) if next == "deal" else ""
	_say("%s: %s%s." % [worker.name, TASK_NAMES[next], corner])


## H at the fixer: sign the person C showed.
func hire_action() -> void:
	var crew: Array = view.get("crew", [])
	if _flat(player.global_position, places.fixer) > Places.REACH and not crew.is_empty():
		# Away from the fixer H picks which worker C gives orders to.
		_shown_worker = (_shown_worker + 1) % crew.size()
		var worker: Dictionary = crew[_shown_worker]
		_say("%s, %s. C: give them the next order." % [worker.name, TASK_NAMES[worker.task]])
		return
	if _flat(player.global_position, places.fixer) > Places.REACH or _shown_candidate < 0:
		_say("Hire at the fixer: C to hear who's looking for work, H to sign them.")
		return
	Net.request_op({op = "hire", index = _shown_candidate})
	_shown_candidate = -1


func holding_up() -> bool:
	return _holdup_s >= 0.0


## Aiming a gun at the shop's clerk starts a holdup; keep at it HOLDUP_S and the till is yours,
## with the alarm going off. Walking off or lowering the gun calls it off. Once over (done, refused
## or called off), the gun has to come down before the next try.
func _tick_holdup(delta: float) -> void:
	var aiming_gun: bool = arsenal.aiming and WeaponSpecs.get_spec(arsenal.current).kind == &"hitscan" and seat.car == null
	var at_till := _flat(player.global_position, places.store) <= Places.REACH
	if _holdup_over:
		_holdup_over = aiming_gun
		return
	if _holdup_s < 0.0:
		if not (aiming_gun and at_till):
			return
		var blocker: String = view.get("heist_blockers", {}).get("store", "")
		if blocker != "":
			_say("Clerk: %s" % blocker)
			_holdup_over = true
			return
		_holdup_s = HOLDUP_S
		_say("\"Easy! Easy, I'm opening it!\" Keep the gun on them.")
		return
	if not (aiming_gun and at_till):
		_holdup_s = -1.0
		_holdup_over = aiming_gun
		_say("The clerk hit the floor and the moment's gone.")
		return
	_holdup_s -= delta
	if _holdup_s <= 0.0:
		_holdup_s = -1.0
		_holdup_over = true
		Net.request_op({op = "heist_finish", heist = "store", clean = 1.0})
		if wanted != null:
			wanted.report(Wanted.Crime.ASSAULT)


## F at the flat: rent it, cut what's grown, water what's thirsty, or plant another.
func _tend_flat() -> void:
	var flat: Dictionary = view.get("flat", {})
	if not view.get("has_flat", false):
		Net.request_op({op = "rent_flat"})
	elif flat.ripe > 0:
		Net.request_op({op = "harvest"})
	elif flat.thirsty > 0 or flat.plants >= flat.get("slots", config.grow_slots):
		Net.request_op({op = "water"})
	else:
		Net.request_op({op = "plant"})


## H at the flat: cook what G showed, if the bench is free.
func _start_cook() -> void:
	if not view.get("has_flat", false):
		_say("Rent the flat first (F).")
	elif view.flat.cooking != "" and not GrowRoom.second_bench_free(view):
		_say("The bench is busy.")
	else:
		PharmacyJob.arm_cook(self)
		if not grow_room.press_cook(_shown_product):
			_cooking = CookMinigame.new(_rng.randi(), Skills.cook_assist(SkillEffects.my_level(self, "cooking")))


## Whether the player stands at the money van's door: E there does nothing but say so.
func _armoured_at_door() -> bool:
	var v := van_job.van() if van_job != null else null
	if v == null:
		return false
	for side: int in [Car.LEFT, Car.RIGHT]:
		if _flat(player.global_position, v.door_point(side)) <= CarSeat.ENTER_REACH:
			_say("Armoured doors, locked from inside. Stop it, then crack the back (F).")
			return true
	return false


## Prep "getaway_car": a stolen car left by the garage while the van job wants one.
func _check_getaway_car(car: Car) -> void:
	if not (car.has_meta("stolen") and _flat(car.global_position, places.garage) <= GETAWAY_REACH):
		return
	for id: String in view.get("heist_next", {}):
		if view.heist_next[id] == "getaway_car":
			Net.request_op({op = "heist_prep", heist = id, prep = "getaway_car"})


## A townsperson close enough to deal with, or null.
func _buyer_near(at: Vector3) -> Pedestrian:
	if population == null:
		return null
	for person: Pedestrian in population.pedestrians:
		if not person.is_dead() and _flat(at, person.global_position) <= DEAL_REACH:
			return person
	return null


## F by a townsperson with product in hand: they take a couple of units of the best we have.
func _deal() -> void:
	var stock: Dictionary = view.stock
	var best: String = stock.keys().reduce(func(a: String, b: String) -> String:
		return b if Drugs.unit_price(b, stock[b].quality) * Drugs.mix_price(stock[b], b) > Drugs.unit_price(a, stock[a].quality) * Drugs.mix_price(stock[a], a) else a)
	Net.request_op({op = "sell_drug", product = best, units = mini(DEAL_UNITS, stock[best].units),
		district = "old_town" if city == null else District.district_at(player.global_position)})


## F at the gun dealer: what R showed, or rounds for it once it's ours.
func _buy_shown_weapon() -> void:
	if _shown_weapon < 0:
		_say("Dealer: G to see what I've got.")
		return
	var id: String = config.weapon_prices.keys()[_shown_weapon]
	Net.request_op({op = "buy_ammo" if id in view.get("weapons", []) else "buy_weapon", weapon = id})


## Every weapon the crew owns, in this player's hands too (with a full first load).
func _arm_from_view() -> void:
	for id: String in view.get("weapons", []):
		if not arsenal.states.has(StringName(id)):
			var spec := WeaponSpecs.get_spec(StringName(id))
			arsenal.give(StringName(id), spec.get("mag", 0) + spec.get("pickup_ammo", 0))
	SkillEffects.steady_aim(self)


## Killed: patched up (at the motel, or the map's hospital) with a hospital bill, no longer wanted.
func _on_died() -> void:
	Sfx.ui(&"sting_killed")
	if seat.car != null:
		seat.force_exit(seat.car.door_point(Car.LEFT))
	Net.request_op({op = "hospital"})
	if wanted != null:
		wanted.clear()
	_load_around(places.patched_up_at())
	player.respawn_at(places.patched_up_at())
	down_screen.start(DownScreen.HOSPITAL)


## One line on a crew member: their best and worst sides and their record.
static func _describe(p: Dictionary) -> String:
	var skills := Crew.SKILLS.map(func(k: String) -> String: return "%s %d" % [k, roundi(p[k] * 10)])
	var traits := Crew.TRAITS.map(func(k: String) -> String: return "%s %d" % [k, roundi(p[k] * 10)])
	return "%s (%s; %s; %d arrests)" % [p.name, ", ".join(skills), ", ".join(traits), p.record]


## The part of town at `at` (a Districts.LIST id); the greybox is all Old Town.
func district_of(at: Vector3) -> String:
	return District.district_at(at) if city != null else "old_town"


## The car whose door the player stands at, when it is still locked to them: not stolen, not yet
## picked by this player, and (premium) not hacked. null when E can just open a door.
## How busy the streets at `xz` are (Population's density): downtown crowds, quiet docks and suburbs.
static func _crowd(xz: Vector2) -> float:
	return Districts.LIST[District.district_at(Vector3(xz.x, 0, xz.y))].crowd


## A shot fired here, for the other players to see and hear (9.5). Only what it looked like travels:
## each player's townspeople and police are their own, so those hits stay on the shooter's machine. A hit
## on a host enemy's puppet asks the host for a 'hit' from the puppet's take_damage (HostEnemies).
func _on_fired(weapon: StringName, result: Dictionary) -> void:
	if Net.role == Net.Role.OFFLINE or not result.has("point"):
		return
	Net.request_op({op = "shot", weapon = String(weapon), from = player.chest(), to = result.point})


## Host: draws a guest's shot here and passes it to every other guest.
func _relay_shot(op: Dictionary, peer: int) -> void:
	if not (op.get("from") is Vector3 and op.get("to") is Vector3 and op.get("weapon") is String
			and StringName(op.weapon) in WeaponSpecs.order() and (op.from as Vector3).is_finite() and (op.to as Vector3).is_finite()):
		push_warning("Main: a malformed shot from peer %d: %s" % [peer, op])
		return
	var event := {ev = "shot", peer = peer, weapon = op.weapon, from = op.from, to = op.to}
	if peer != 1:
		_draw_shot(event)
	Net.broadcast(event)


func _draw_shot(event: Dictionary) -> void:
	var from: Vector3 = event.from
	var to: Vector3 = event.to
	ImpactFx.muzzle(self, from, to - from)
	Sfx.at(StringName("shot_%s" % WeaponSpecs.sound_id(StringName(event.weapon))), from)
	WeaponMeshes.tracer(self, from, to, Arsenal.TRACER_S)


## Whether E here goes through a room's door (in or out) rather than to a car.
func _at_a_room_door() -> bool:
	var at := player.global_position
	return interiors.room_at(at) != "" or (interiors.door_outside(at) != "" and _nearest_car_door(at) > CarSeat.ENTER_REACH)


## How far the nearest car door is from `at`.
func _nearest_car_door(at: Vector3) -> float:
	var best := INF
	for car: Car in cars.get_children():
		for side: int in [Car.LEFT, Car.RIGHT]:
			best = minf(best, _flat(at, car.door_point(side)))
	return best


## The car whose door is nearest the player, as CarSeat would pick it, if it is a locked one (to pick first).
func _locked_car_at_door() -> Car:
	var nearest: Car = null
	var best := CarSeat.ENTER_REACH
	for car: Car in cars.get_children():
		if car.is_wrecked() or car.linear_velocity.length() > CarSeat.MAX_ENTER_SPEED:
			continue
		for side: int in [Car.LEFT, Car.RIGHT]:
			var d := _flat(player.global_position, car.door_point(side))
			if d <= best:
				nearest = car
				best = d
	# A car in traffic has its driver's door open to a carjacker; the money van is no car to take.
	if nearest == null or nearest.has_meta("stolen") or nearest.has_meta("unlocked") or nearest.has_meta("traffic") or nearest.has_meta("armoured"):
		return null
	var premium: bool = HustlerOps.CAR_TIERS.get(nearest.kind) == HustlerConfig.CarTier.PREMIUM
	return null if premium and nearest.has_meta("hacked") else nearest


## E at a locked car: start picking, set the next pin, or say why this lock is beyond you.
func _pick(car: Car) -> void:
	var tier: int = HustlerOps.CAR_TIERS.get(car.kind, -1)
	if tier == HustlerConfig.CarTier.PREMIUM:
		_say("A lock like this needs hacking, not picking (F by the car, with a hacking tool).")
		return
	var level: int = config.car_tiers[tier].lockpick_level
	if view.lockpick < level:
		_say("This lock needs lockpick level %d. Practise on beaters and estates." % level)
		return
	if _picking == null or _picking_car != String(car.name):
		_picking = LockPick.new(tier, view.lockpick, _rng.randi())
		_picking_car = String(car.name)
		return
	_picking.press()
	Sfx.ui(&"click")
	if _picking.done():
		car.set_meta("unlocked", true)
		_picking = null
		_say("Click. It's open: E to get in.")


## A premium car nobody has stolen or hacked yet, within reach.
func _nearest_locked(at: Vector3) -> Car:
	for car: Car in cars.get_children():
		if HustlerOps.CAR_TIERS.get(car.kind) == HustlerConfig.CarTier.PREMIUM and not car.has_meta("stolen") \
				and not car.has_meta("hacked") and not car.has_meta("traffic") and _flat(at, car.global_position) <= STRIP_REACH:
			return car
	return null


func _start_hack(car: Car) -> void:
	if not view.has_hacking_tool:
		_say("This lock needs a hacking tool. The fixer sells one (G at the fixer, after a few jobs).")
		return
	_hacking = {car = String(car.name), left = HACK_S}
	_say("Hacking the lock: stay by the car.")


## A stolen van (or box truck), empty, standing within `reach` of `at`: Dorn's truckloads and the mall's
## stock ride in one.
func stolen_van_near(at: Vector3, reach := VAN_REACH) -> Car:
	for car: Car in cars.get_children():
		if car.kind in [&"van", &"box_truck"] and car.has_meta("stolen") and car != seat.car and _flat(car.global_position, at) <= reach:
			return car
	return null


## Where Dorn's crate on the way goes.
func _crate_drop() -> Vector3:
	return places.drops[view.contraband.to % places.drops.size()]


## Where the current package goes.
func _drop() -> Vector3:
	return places.drops[int(view.get("jobs_done", 0)) % places.drops.size()]


func _work_printer() -> void:
	if not view.get("has_printer", false):
		Net.request_op({op = "buy_printer"})
	elif view.get("printing_until", -1) >= 0:
		_say("Still printing: ready at %s." % _clock(view.printing_until))
	elif _print_panel == null:
		_print_panel = PrintPanel.open(overlay, _rng.randi())
		_hold_still(true)
		_print_panel.finished.connect(func(quality: float) -> void:
			_hold_still(false)
			Net.request_op({op = "print", quality = quality}))
		_print_panel.cancelled.connect(func() -> void: _hold_still(false))


## Keeps the player from walking or taking a car while a panel has the keys.
func _hold_still(on: bool) -> void:
	player.set_input_enabled(not on)
	seat.set_physics_process(not on)


func _on_entered(car: Car) -> void:
	# A guest's copy of a traffic car stood frozen while the host moved it.
	car.freeze = false
	if car.has_meta("stolen"):
		return
	var op := {op = "steal", car = String(car.name)}
	if population != null:
		op.seen = witnessed(car)
	Net.request_op(op)


## Whether any of this player's townspeople can see `car`: within WITNESS_RANGE, with nothing of
## the world (walls, buildings) between their eyes and the car.
func witnessed(car: Car) -> bool:
	if Wardrobe.blends_in(view, my_profile_id, car.kind):
		return false
	var reach := WITNESS_RANGE * Wardrobe.witness_range_mult(view, my_profile_id)
	var space := get_world_3d().direct_space_state
	var target := car.global_position + Vector3.UP
	for person: Pedestrian in population.pedestrians:
		var eyes := person.global_position + Vector3.UP * EYE_HEIGHT
		if eyes.distance_to(target) > reach:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, target, Layers.WORLD)).is_empty():
			return true
	return false


# --- host ---------------------------------------------------------------------------

## Host: a player (peer 1 is the host) asks for a change.
func host_op(op: Dictionary, peer: int) -> void:
	Net.stamp(op, peer)
	if jobs.any(func(job: WorldJob) -> bool: return job.host_op(op, peer)):
		return
	if enemies != null and enemies.host_op(op, peer):
		return
	if op.get("op") == "shot":
		_relay_shot(op, peer)
		return
	var car_name: Variant = op.get("car", "")
	var car: Car = _find_car(car_name) if car_name is String else null
	var target := {}
	if car != null and op.get("op") in ["steal", "hack"] and not car.has_meta("stolen"):
		target = {kind = car.kind, carjack = car.has_meta("carjack"),
			district = District.district_at(car.global_position) if city != null else "old_town"}
	if op.get("op") == "steal" and target.has("kind") and HustlerOps.CAR_TIERS[car.kind] == HustlerConfig.CarTier.PREMIUM \
			and not car.has_meta("hacked") and not car.has_meta("carjack"):
		Net.tell(peer, {ev = "refused", reason = "The lock needs hacking first (F by the car).", op = op})
		return
	# Stripping needs the car stolen, parked and nobody in it.
	if car != null and op.get("op") in ["strip", "stop_work", "revin"] and car.get_meta("sim_id", -1) >= 0 \
			and car.get_parent() == cars and car != seat.car:
		target = {id = car.get_meta("sim_id"), place = _place_of(car)}
		if op.op != "stop_work" and target.place == HustlerSim.Place.GARAGE and _cars_in_garage() > Places.GARAGE_CARS:
			Net.tell(peer, {ev = "refused", reason = "The garage holds %d cars: move one out." % Places.GARAGE_CARS, op = op})
			return
	if car != null and op.get("op") == "sell_car" and car.get_meta("sim_id", -1) >= 0 and car.get_parent() == cars \
			and car != seat.car and _flat(car.global_position, places.dealer) <= places.dealer_lot:
		target = {id = car.get_meta("sim_id")}
	if car != null and op.get("op") == "chop_car" and car.get_meta("sim_id", -1) >= 0 and car.get_parent() == cars \
			and car != seat.car and _flat(car.global_position, places.chop) <= Places.CHOP_YARD:
		target = {id = car.get_meta("sim_id")}
	if car != null and op.get("op") == "export_car" and car.get_meta("sim_id", -1) >= 0 and car.get_parent() == cars \
			and car != seat.car and _flat(car.global_position, places.export) <= Places.CHOP_YARD:
		target = {id = car.get_meta("sim_id"), kind = car.kind}
	if car != null and op.get("op") == "busted" and car.get_meta("sim_id", -1) >= 0:
		target = {id = car.get_meta("sim_id")}
	# The shipment truck is the heist's, not a car for the sim's books: taking it rings the yard's alarm.
	if op.get("op") == "steal" and car != null and car.has_meta("shipment") and not car.has_meta("stolen"):
		_emit({ev = "stolen", car = String(car.name), id = -1})
		Net.tell(peer, {ev = "chase"})
		Net.tell(peer, {ev = "done", text = "The yard's alarm is ringing. Get the truck to your garage and leave it there."})
		return
	if op.get("op") in ["sleep", "property_sleep"] and not safehouse_job.everyone_at_a_bed():
		Net.tell(peer, {ev = "refused", reason = "Everyone has to be at a bed to sleep: the motel or a safehouse of yours.", op = op})
		return
	if not op.get("district") is String:
		op.district = district_of((puppets[peer].body as Node3D).global_position if puppets.has(peer) else player.global_position)
	var cash_before := sim.state.dirty_cash
	var heat_before := int(sim.state.heat_by.get(op.district, sim.state.heat))
	var job_before := sim.current_job()
	var err := HustlerOps.apply(sim, op, target)
	if err != "":
		Net.tell(peer, {ev = "refused", reason = err, op = op})
		return
	session_log.write(sim.state.minute, {ev = "op", op = op.op, peer = peer, cash = sim.state.dirty_cash})
	var job_pay := 0
	for e in sim.events:
		if e.ev == "job_paid":
			job_pay += e.pay
	match op.op:
		"steal":
			var id := sim.state.next_car_id - 1
			if sim.stolen_car(id).is_empty():
				# The theft's own heat brought the raid: the police take this car too, there and then.
				var slot: int = car.get_meta("slot")
				_emit({ev = "removed", car = String(car.name)})
				if slot >= 0:
					_emit(_new_car(slot))
			else:
				_emit({ev = "stolen", car = String(car.name), id = id})
				if car.has_meta("manager") and sim.next_prep("club") == "keycard":
					sim.prep_done("club", "keycard")
					Net.tell(peer, {ev = "done", text = "The manager's keycard is in the glovebox. The club's counting room is open to you: its back door, at night."})
			if sim.events.any(func(e: Dictionary) -> bool: return e.ev == "chase"):
				Net.tell(peer, {ev = "chase"})
		"strip":
			var stolen := sim.stolen_car(target.id)
			var where := "in the garage" if target.place == HustlerSim.Place.GARAGE else "in the alley: slow, and parts get damaged"
			Net.tell(peer, {ev = "done", text = "Taking the %s off %s." % [config.strip_parts[stolen.parts_off].name, where]})
		"offer":
			Net.tell(peer, {ev = "done", text = "Fence: $%d for the lot. F: deal. G: push for more, if you dare." % sim.offer()})
		"push":
			if sim.state.haggle_pushes > 0:
				var more := "G: push again." if sim.state.haggle_pushes < config.haggle_walk_percent.size() else "That's his last word."
				Net.tell(peer, {ev = "done", text = "Fence: fine, $%d. F: deal. %s" % [sim.offer(), more]})
		"sell":
			Net.tell(peer, {ev = "done", text = "The fence paid $%d." % (sim.state.dirty_cash - cash_before - job_pay)})
		"buy_printer":
			Net.tell(peer, {ev = "done", text = "Printer bought. F at the garage prints a batch of fake cash."})
		"print":
			Net.tell(peer, {ev = "done", text = "Printing at %d%% quality: ready at %s." % [roundi(sim.state.batch.quality * 100), _clock(sim.state.batch.ready_at_minute)]})
		"rent_garage":
			Net.tell(peer, {ev = "done", text = "Garage rented: full value when stripping."})
		"revin":
			Net.tell(peer, {ev = "done", text = "Grinding off the old VIN and stamping a new one: %d s. Stay with it." % config.revin_minutes})
		"sell_car", "chop_car", "export_car":
			var slot: int = car.get_meta("slot")
			_emit({ev = "removed", car = String(car.name)})
			if slot >= 0:
				_emit(_new_car(slot))
			Net.tell(peer, {ev = "done", text = {sell_car = "The dealer paid $%d for the car, no questions asked.",
				chop_car = "The chop shop paid $%d. It'll be in pieces by morning.",
				export_car = "The buyer paid $%d. It's in a container by tonight."}[op.op] % (sim.state.dirty_cash - cash_before)})
		"busted":
			if car != null and target.has("id"):
				var slot: int = car.get_meta("slot")
				_emit({ev = "removed", car = String(car.name)})
				if slot >= 0:
					_emit(_new_car(slot))
			var fine: int = cash_before - sim.state.dirty_cash
			Net.tell(peer, {ev = "done", text = "BUSTED. A night in the cells, a $%d fine%s." % [fine,
				" and the car impounded" if target.has("id") else ""]})
			Net.tell(peer, DownScreen.result(DownScreen.BUSTED, fine, CarSpecs.get_spec(StringName(car.kind)).name if car != null and target.has("id") else "",
				int(sim.state.heat_by.get(op.district, sim.state.heat)) - heat_before, op.district))
		"bribe":
			Net.tell(peer, {ev = "done", text = "Shark: my cop will lose some paperwork. Cost you $%d." % (cash_before - sim.state.dirty_cash)})
		"buy_front":
			Net.tell(peer, {ev = "done", text = "The car wash is yours. F here hands it dirty cash to wash: up to $%d a night comes out clean, less %d%%." % [config.front_capacity, config.front_fee_percent]})
		"launder":
			Net.tell(peer, {ev = "done", text = "Handed over $%d to wash tonight." % int(op.amount)})
		"heist_prep":
			var next := sim.next_prep(op.heist)
			_emit({ev = "done", text = "Prep done: %s. %s" % [Heists.PREPS[op.prep].name,
				"Next: %s." % Heists.PREPS[next].name if next != "" else "%s is ready: go when you are." % Heists.name_of(op.heist)]})
		"heist_finish":
			if op.heist == "van" and van_job != null and van_job.van() != null:
				_emit({ev = "removed", car = VanJob.VAN})
			if op.heist == "shipment" and shipment_job.truck() != null:
				_emit({ev = "removed", car = ShipmentJob.TRUCK})
		"rent_flat":
			Net.tell(peer, {ev = "done", text = "The flat is yours at $%d a day. F: plant, water, cut. G: what the bench can cook, H: cook it." % config.flat_rent_per_day})
		"sell_drug":
			if not sim.events.any(func(e: Dictionary) -> bool: return e.ev == "undercover"):
				Net.tell(peer, {ev = "done", text = "Sold %d %s." % [int(op.units), Drugs.name_of(op.product)]})
		"harvest":
			Net.tell(peer, {ev = "done", text = "Cut and dried: %d Moss in hand." % sim.state.stock.get("moss", {units = 0}).units})
		"buy_weapon":
			Net.tell(peer, {ev = "done", text = "Dealer: the %s's yours. Keep it out of sight. (Number keys or the wheel to pick it.)" % CityWeapons.name_of(StringName(op.weapon))})
		"buy_ammo":
			Net.tell(peer, {ev = "ammo", weapon = op.weapon})
		"buy_armour":
			Net.tell(peer, {ev = "armour"})
		"race_bet":
			Net.tell(peer, {ev = "race_on"})
		"burgle":
			Net.tell(peer, {ev = "done", text = "In and out: $%d of goods, sold on before morning." % (sim.state.dirty_cash - cash_before)})
			if sim.events.any(func(e: Dictionary) -> bool: return e.ev == "burglar_seen"):
				Net.tell(peer, {ev = "chase"})
		"race_won":
			Net.tell(peer, {ev = "done", text = "Under the time: the organiser pays $%d." % (config.race_stake * 2)})
		"hospital":
			var bill: int = cash_before - sim.state.dirty_cash
			Net.tell(peer, {ev = "done", text = "You wake up at the motel. The doctor who doesn't ask questions took $%d." % bill})
			Net.tell(peer, DownScreen.result(DownScreen.HOSPITAL, bill, "", 0, op.district))
		"bail":
			Net.tell(peer, {ev = "done", text = "Bail paid: %s is out, and owes you." % sim.crew_member(int(op.crew)).name})
		"give_raise":
			Net.tell(peer, {ev = "done", text = "%s now gets $%d a day." % [sim.crew_member(int(op.crew)).name, sim.crew_member(int(op.crew)).wage]})
		"buy_crew_slot":
			Net.tell(peer, {ev = "done", text = "Fixer: with a business behind you, you can run %d people now." % sim.state.crew_slots})
		"buy_tool":
			Net.tell(peer, {ev = "done", text = "Fixer: here, a hacking tool. Premium cars open with it: F by one to hack the lock."})
		"hack":
			_emit({ev = "hacked", car = String(car.name)})
			Net.tell(peer, {ev = "done", text = "The lock's open. Get in (E) before someone notices."})
		"rent_motel":
			Net.tell(peer, {ev = "done", text = "Room rented: $%d a night. Sleep here from %02d:00." % [config.motel_rent_per_day, config.sleep_from_hour]})
		"sleep":
			_emit({ev = "done", text = "Slept till %02d:00. Day %d." % [config.wake_hour, sim.state.day() + 1]})
		"take_job":
			if sim.state.job_active:
				var due := " Be there by %s." % _clock(sim.state.package_due) if sim.state.package_due >= 0 else ""
				_emit({ev = "done", text = "Fixer: %s%s" % [job_before.brief, due]})
		"pay_debt":
			var left := "Debt cleared!" if sim.state.debt_balance == 0 else "$%d still owed." % sim.state.debt_balance
			Net.tell(peer, {ev = "done", text = "Paid the shark $%d. %s" % [cash_before - sim.state.dirty_cash, left]})
	_show_sim_events()
	_emit({ev = "view", view = _sim_view()})
	save()


## Host: what the simulation did on its own (a part off, a car stripped, a job paid or lost),
## shown to every player.
func _show_sim_events() -> void:
	# Copied first: showing a part off can start the next part on the host, which shows events too.
	var batch := sim.events.duplicate()
	sim.events.clear()
	for e in batch:
		session_log.write(sim.state.minute, e)
	var outer := _inbox_event
	for e in batch:
		_inbox_event = e if Inbox.keeps(e) else {}
		match e.ev:
			"part_off":
				var car := _car_of_sim(e.id)
				if car != null:
					Sfx.at(&"impact_metal", car.global_position)
					_emit({ev = "part_off", car = String(car.name), parts_off = e.parts_off})
				_emit({ev = "done", kind = "tick", text = "Off: the %s, $%d of parts." % [e.part, e.value]})
			"layer_won":
				_emit({ev = "layer_won", day = e.day, earned = e.earned})
			"story_end":
				_emit({ev = "story_end", day = e.day, earned = e.earned})
			"rank_up":
				_emit({ev = "done", cue = "sting_won", text = Rep.rank_up_text(e)})
			"seen":
				_emit({ev = "done", text = "Someone saw that. Heat +%d." % e.heat})
			"investigation":
				_emit({ev = "done", text = [
					"",
					"Fixer: word is the cops are asking about stolen cars round here. Keep it down.",
					"There's an unmarked car watching the garage. Lie low, or pay the shark's cop (G at the shark).",
					"Fixer: someone's talking to the police. One more push and they'll raid you.",
				][e.step]})
			"raid":
				for id: int in e.car_ids:
					var car := _car_of_sim(id)
					if car != null:
						var slot: int = car.get_meta("slot")
						_emit({ev = "removed", car = String(car.name)})
						if slot >= 0:
							_emit(_new_car(slot))
				_emit({ev = "done", cue = "sting_caught", text = "POLICE RAID! They took %d stolen car(s), $%d of parts and %d units of product. The garage is sealed until day %d." % [
					e.car_ids.size(), e.parts, e.product, e.until / HustlerConfig.MINUTES_PER_DAY + 1]})
			"revinned":
				var car := _car_of_sim(e.id)
				if car != null:
					_emit({ev = "revinned", car = String(car.name)})
				_emit({ev = "done", text = "New VIN done. The dealer will buy it whole: park it on his lot."})
			"stripped":
				var car := _car_of_sim(e.id)
				if car != null:
					var slot: int = car.get_meta("slot")
					_emit({ev = "removed", car = String(car.name)})
					# Cars parked again from a save have no street slot to refill.
					if slot >= 0:
						_emit(_new_car(slot))
				_emit({ev = "done", text = "Stripped to the shell: $%d of parts in hand." % sim.state.parts_value})
			"laundered":
				_emit({ev = "done", text = "Washed overnight: $%d clean (the fronts kept $%d)." % [e.amount, e.fee]})
			"contract_paid":
				_emit({ev = "done", cue = "sting_won", text = "Contract done: $%d. Now get clear." % e.pay})
			"contract_late":
				_emit({ev = "done", text = "The payphone rang and rang: the mark's gone, and the job with him."})
			"business_takings":
				_emit({ev = "done", text = "Your businesses took $%d clean today." % e.amount})
			"protection", "district_taken", "market", "police_operation", "truce_offer", "truce_accepted", "truce_lapsed":
				_emit({ev = "done", text = boss_desk.news(e)})
			"shaken_down", "betrayed", "rival_hit", "dealer_robbed", "worker_beaten", "rival_push":
				_emit({ev = "done", cue = CrimeSounds.THREAT, text = boss_desk.news(e)})
			"raid_coming":
				_emit({ev = "done", cue = CrimeSounds.THREAT, text = "Word is %s are sending men to your %s. Be there before %s, or they take what they find." % [
					Empire.RIVALS[e.rival].name, Properties.target_name(e.target), _clock(e.due)]})
			"raid_beaten":
				_emit({ev = "done", cue = "sting_won", text = "The raid's broken: $%d off them, and %s think twice now." % [e.take, Empire.RIVALS[e.rival].name]})
			"burglar_seen":
				_emit({ev = "done", text = "A light went on next door: someone's calling it in. Go."})
			"contraband_paid":
				_emit({ev = "done", text = "Dorn's load handed over: $%d." % e.value})
			"contraband_seized":
				_emit({ev = "done", cue = "sting_caught", text = "Plain clothes were waiting at the drop: the crate's gone and they've got your face. Heat up."})
			"contraband_late":
				_emit({ev = "done", text = "Dorn: the crate was due and it never came. That's on you."})
			"story_done":
				var next: String = " Next: %s (Tab)." % e.next if e.next != "" else " That's all I've got. For now."
				_emit({ev = "done", text = "%s: \"%s\" done. $%d.%s" % [Story.name_of(e.contact), e.title, e.pay, next]})
			"heist_done":
				var crew_part: String = " The crew (%d) took $%d." % [e.crew, e.cut] if e.crew > 0 else ""
				_emit({ev = "done", text = ("%s: $%d.%s The alarm's going: get away." if e.heist in ["store", "jewels", "bank"] and e.get("approach", "loud") == "loud"
					else "%s done: $%d.%s") % [Heists.name_of(e.heist), e.take, crew_part]})
			"cooked":
				_emit({ev = "done", text = "The cook's done: %d %s at %d%% quality." % [e.units, Drugs.name_of(e.product), roundi(e.quality * 100)]})
			"undercover":
				_emit({ev = "done", text = "The buyer flashed a badge. They took the %s and a $%d fine." % [Drugs.name_of(e.product), e.fine]})
			"crew_stole":
				_park_crew_car(e.id)
				_emit({ev = "done", text = "%s brought in a car: it's by the garage." % sim.crew_member(e.crew).get("name", "Your worker")})
			"candidates":
				_emit({ev = "done", text = "Fixer: I know some people looking for work. Come by (C)."})
			"crew_arrested":
				_emit({ev = "done", text = "%s got picked up stealing a car. C: pay the $%d bail before they talk." % [sim.crew_member(e.crew).get("name", "A worker"), e.bail]})
			"crew_talked":
				_emit({ev = "done", text = "%s talked to the police and is gone. Heat is up." % e.name})
			"crew_skimmed":
				_emit({ev = "done", text = "Some %s went missing overnight ($%d). %s was the last one there." % [e.what, e.amount, sim.crew_member(e.crew).get("name", "A worker")]})
			"crew_raise":
				_emit({ev = "done", text = "%s wants $%d a day more. C: give it, or they'll sulk." % [sim.crew_member(e.crew).get("name", "A worker"), e.amount]})
			"crew_quit":
				_emit({ev = "done", text = "%s has had enough of you and walked." % e.name})
			"wage_unpaid":
				_emit({ev = "done", text = "%s wasn't paid tonight. They won't forget it." % sim.crew_member(e.crew).get("name", "Your worker")})
			"job_paid":
				_emit({ev = "done", text = "Fixer paid $%d: \"%s\" done. Come see me for more." % [e.pay, e.title]})
			"batch_done":
				_emit({ev = "done", text = "The printer is done: $%d of fake cash at %d%% quality. Sell it at the fence." % [e.face_value, roundi(e.quality * 100)]})
			"rent_unpaid":
				_emit({ev = "done", text = "Couldn't pay the %s's rent at midnight: it's gone." % e.what})
			"installment_soon":
				_emit({ev = "done", text = "Shark: $%d by day %d, or my boys come round." % [e.due, e.day]})
			"shark_collected":
				var what := ["$%d in cash" % e.cash]
				var car := _car_of_sim(e.car_id) if e.car_id >= 0 else null
				if car != null:
					what.append("a stolen car")
					var slot: int = car.get_meta("slot")
					_emit({ev = "removed", car = String(car.name)})
					if slot >= 0:
						_emit(_new_car(slot))
				if e.printer:
					what.append("the printer")
				_emit({ev = "done", text = "Missed payment %d: the shark's men took %s. The debt grew by %d%%." % [e.missed, ", ".join(what), config.missed_payment_penalty_percent]})
			"fence_walked":
				_emit({ev = "done", text = "The fence has had enough of you and walks off. He deals again at %s." % _clock(e.until)})
			"job_failed":
				_emit({ev = "done", text = "Fixer: too late, the package is gone. Come back when you can keep time."})
			_:
				_show_job_event(e)
	_inbox_event = outer


func _car_of_sim(id: int) -> Car:
	for car: Car in cars.get_children() + driven.get_children():
		if car.get_meta("sim_id", -1) == id:
			return car
	return null


func _place_of(car: Car) -> HustlerSim.Place:
	var garage := sim.state.has_garage and places.in_garage(car.global_position)
	return HustlerSim.Place.GARAGE if garage else HustlerSim.Place.ALLEY


## Host: writes the Hustler state to save_path, through a temporary file so a crash mid-write
## leaves the last good save.
func save() -> void:
	_saved_hour = sim.state.minute / 60
	_note_where_stolen_cars_are()
	var temp := save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("Main: can't write the save %s: %s" % [temp, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(sim.state.to_dict(), "\t"))
	file.close()
	var err := DirAccess.rename_absolute(temp, save_path)
	if err != OK:
		push_error("Main: can't move %s over %s: %s" % [temp, save_path, error_string(err)])


## The saved game, or a new one when there is none. A save this build can't read is moved
## aside (never overwritten) and a new game starts, said on screen.
func _load_or_new_game() -> HustlerState:
	if FileAccess.file_exists(save_path):
		var json := JSON.new()
		var state: HustlerState = null
		if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
			push_error("Main: the save %s is not JSON: %s at line %d" % [save_path, json.get_error_message(), json.get_error_line()])
		elif not json.data is Dictionary:
			push_error("Main: the save %s holds %s, not a saved game" % [save_path, type_string(typeof(json.data))])
		else:
			state = HustlerState.from_dict(json.data)
		if state != null:
			_say("Welcome back: day %d." % (state.day() + 1))
			return state
		var aside := "%s.unreadable-%d" % [save_path, Time.get_unix_time_from_system()]
		push_error("Main: moved the unreadable save to %s, starting a new game." % aside)
		DirAccess.rename_absolute(save_path, aside)
		_say("The save couldn't be read (kept as %s). New game." % aside.get_file())
	_fresh_game = true
	return HustlerSim.new_game(config, _rng.randi())


## Cars stolen but not yet stripped when the game was saved, where they were left; a save from
## before cars were tracked parks them by the garage.
func _park_loaded_stolen_cars() -> void:
	for i in sim.state.stolen_cars.size():
		var stolen: Dictionary = sim.state.stolen_cars[i]
		# Work in progress stops with the game: the player has to be back at the car.
		stolen.working_until = -1
		_next_car += 1
		var at: Array = stolen.at
		# shortcut: past the last spot by the garage cars stack on the first ones again; fine for old saves.
		var xform := places.stolen_parking[i % places.stolen_parking.size()] if at.is_empty() \
			else Transform3D(Basis(Vector3.UP, at[2]), Vector3(at[0], PUT_DOWN_Y, at[1]))
		_spawn_car({name = "Car%d" % _next_car, kind = StringName(stolen.kind) if stolen.kind != "" else KIND_OF_TIER[stolen.tier],
			seed = stolen.seed if stolen.kind != "" else _rng.randi() % 100000, slot = -1, xform = xform, stolen = true,
			sim_id = stolen.id, parts_off = stolen.parts_off, hacked = false, revinned = stolen.revinned})


## Host: a car a worker stole, on the first free spot by the garage (the last one if all are taken).
func _park_crew_car(id: int) -> void:
	var spot: Transform3D = places.stolen_parking[-1]
	for xform in places.stolen_parking:
		if cars.get_children().all(func(c: Car) -> bool: return _flat(c.global_position, xform.origin) > 2.0):
			spot = xform
			break
	_next_car += 1
	var kind: StringName = [&"beater", &"estate"][_rng.randi() % 2]
	_emit({ev = "spawn", name = "Car%d" % _next_car, kind = kind, seed = _rng.randi() % 100000, slot = -1, xform = spot,
		stolen = true, sim_id = id, parts_off = 0, hacked = false, revinned = false})


## A street car for `slot`, unless a stolen car was left standing in it: that car takes the slot
## over, so stripping it refills the slot as it would have.
func _fill_slot(slot: int) -> void:
	var spot := places.slots[slot].origin
	for car: Car in cars.get_children():
		if car.has_meta("stolen") and car.get_meta("slot") < 0 and _flat(car.global_position, spot) < EstateLayout.PARKED_MIN_GAP / 2.0:
			car.set_meta("slot", slot)
			return
	_spawn_car(_new_car(slot))


## Host: copies where every stolen car stands into the simulation, so the save keeps it.
func _note_where_stolen_cars_are() -> void:
	for car: Car in cars.get_children() + driven.get_children():
		var stolen := sim.stolen_car(car.get_meta("sim_id", -1))
		if stolen.is_empty():
			continue
		var at := car.global_position
		# Snapped so the numbers survive the save's short JSON floats unchanged.
		stolen.merge({kind = String(car.kind), seed = car.get_meta("seed"),
			at = [snappedf(at.x, 0.01), snappedf(at.z, 0.01), snappedf(car.global_rotation.y, 0.001)]}, true)


## Host: the world as it is now, for a guest who just joined.
func snapshot() -> Dictionary:
	var list := []
	for car: Car in cars.get_children() + driven.get_children():
		list.append({name = String(car.name), kind = car.kind, seed = car.get_meta("seed"), slot = car.get_meta("slot"),
			xform = car.global_transform, stolen = car.has_meta("stolen"), sim_id = car.get_meta("sim_id", -1),
			parts_off = car.get_meta("parts_off"), hacked = car.has_meta("hacked"), revinned = car.has_meta("revinned"),
			traffic = car.has_meta("carjack"), driven_by_town = car.has_meta("traffic"), armoured = car.has_meta("armoured"),
			shipment = car.has_meta("shipment"), manager = car.has_meta("manager"), stopped = car.has_meta("stopped"), bus = car.has_meta("bus")})
	return {cars = list, view = _sim_view(), enemies = enemies.snapshot() if enemies != null else []}


func on_peer_left(peer: int) -> void:
	var puppet: Dictionary = puppets.get(peer, {})
	if puppet.is_empty():
		return
	var car := _find_car(puppet.car)
	if car != null:
		_release(car, car.global_transform)
	sleeper.remove_target(puppet.body)
	if streamer != null:
		streamer.remove_target(puppet.body)
	puppet.body.queue_free()
	puppets.erase(peer)


func _emit(event: Dictionary) -> void:
	if event.ev == "done" and not _inbox_event.is_empty():
		_log(Inbox.sender_of(_inbox_event, event.text), event.text)
		ToastFeed.stamp(event, _inbox_event)
	apply_event(event)
	Net.broadcast(event)


func _new_car(slot: int) -> Dictionary:
	_next_car += 1
	return {ev = "spawn", name = "Car%d" % _next_car, kind = Places.STREET_KINDS[_rng.rand_weighted(places.slot_mix[slot])],
		seed = _rng.randi() % 100000, slot = slot,
		xform = places.slots[slot], stolen = false, sim_id = -1, parts_off = 0, hacked = false, revinned = false}


## The engine's police for this player. Their cars stand in a node of their own, out of `cars`,
## so nobody steals one (police cars aren't Hustler loot). Crimes the engine sees (an officer hit,
## gunfire) raise the stars; a theft seen at high heat does too (the "chase" event).
func _add_police(walk: WalkGraph) -> void:
	var police := Node3D.new()
	police.name = "PoliceCars"
	add_child(police)
	var stars := DistrictWanted.new()
	stars.where = func() -> String: return district_of(player.global_position)
	wanted = stars
	population.wanted = wanted
	crime_log.crime.connect(func(kind: Wanted.Crime, _at: Vector3) -> void: wanted.report(kind))
	dispatch = PoliceDispatch.new()
	add_child(dispatch)
	dispatch.setup(police, lanes, player, wanted, crime_log, walk)
	dispatch.busted.connect(_on_busted)


## Caught: the police take the stolen car we sat in, fine us, and let us go (by the garage, or at the map's
## police station).
func _on_busted() -> void:
	Sfx.ui(&"sting_caught")
	var car := seat.car
	if car != null:
		seat.force_exit(car.door_point(Car.LEFT))
	Net.request_op({op = "busted", car = String(car.name) if car != null else ""})
	wanted.clear()
	_load_around(places.let_go_at())
	player.teleport(places.let_go_at())
	down_screen.start(DownScreen.BUSTED)


## Host: TRAFFIC cars in the main road's mix on the district's lanes, each driven by the engine's
## TrafficDriver. They are street cars like the parked ones, marked `carjack`: stealing one pulls
## its driver out.
func _add_traffic(lanes: LaneGraph) -> void:
	var order := range(lanes.lanes.size())
	_shuffle(order)
	# Lanes round the spawn first: traffic beyond the streamed cells sleeps (CarSleeper) until Population
	# recycles it, so a whole-city spread leaves the player's streets empty.
	var home := Vector2(places.spawn.x, places.spawn.z)
	var near := func(lane: int) -> bool:
		return (lanes.lanes[lane].points[lanes.lanes[lane].points.size() / 2] as Vector2).distance_to(home) <= Population.TRAFFIC_TO.y
	order = order.filter(near) + order.filter(func(lane: int) -> bool: return not near.call(lane))
	var placed: Array[Vector2] = []
	for lane: int in order:
		if placed.size() == TRAFFIC:
			break
		var info: Dictionary = lanes.lanes[lane]
		var at: Vector2 = info.points[info.points.size() / 2]
		if placed.any(func(q: Vector2) -> bool: return q.distance_to(at) < TRAFFIC_GAP):
			continue
		placed.append(at)
		_next_car += 1
		var entry := {ev = "spawn", name = "Traffic%d" % _next_car, seed = _rng.randi() % 100000, slot = -1,
			kind = Places.STREET_KINDS[_rng.rand_weighted(PackedFloat32Array(District.MAIN_MIX))],
			xform = Transform3D(Basis(Vector3.UP, atan2(-info.dir.x, -info.dir.y)), Vector3(at.x, lanes.height_at(at) + WorldBuilder.PARKED_DROP, at.y)),
			stolen = false, sim_id = -1, parts_off = 0, hacked = false, revinned = false, traffic = true, driven_by_town = true}
		_spawn_car(entry)
		var car: Car = cars.get_node(entry.name)
		TrafficDriver.attach(car, lanes, lane, entry.seed, population.junction_locks, BodyMesh.build(entry.seed)).keep_clear_of = player
		population.traffic.append(car)


## Host: the bus round Old Town, east along the main road past its stops, back along the north side
## street. A town car like traffic (synced, carjacked), driven by the engine's bus driver.
func _add_bus(lanes: LaneGraph) -> void:
	_next_car += 1
	var entry := {ev = "spawn", name = "Bus%d" % _next_car, seed = _rng.randi() % 100000, slot = -1, kind = CarSpecs.BUS,
		xform = Transform3D(Basis.IDENTITY, places.spawn + Vector3(0, WorldBuilder.PARKED_DROP, 0)), stolen = false, sim_id = -1,
		parts_off = 0, hacked = false, revinned = false, traffic = true, driven_by_town = true, bus = true}
	_spawn_car(entry)
	var bus: Car = cars.get_node(entry.name)
	var stops := PackedVector2Array()
	var route := PackedVector2Array()
	if District.slice:
		var round := SliceMap.bus_round()
		route = round[0]
		stops = round[1]
	else:
		for x in District.BUS_STOPS_X:
			stops.append(Vector2(x, District.MAIN_Z + District.MAIN_WIDTH / 2.0))
		route = PackedVector2Array([Vector2(District.OX + 60, District.MAIN_Z), Vector2(District.OX + 390, District.MAIN_Z),
			Vector2(District.X_STREETS[2], District.OZ + 140), Vector2(District.AVENUE_X, District.SIDE_STREETS[0]),
			Vector2(District.X_STREETS[0], District.OZ + 140)])
	var driver := TrafficDriver.attach_bus(bus, lanes, route, stops, entry.seed, population.junction_locks)
	if driver == null:
		push_error("Main: the bus has no round through %s; check District's streets" % route)
		bus.queue_free()
		return
	driver.keep_clear_of = player
	# Not in population.traffic: Population's recycling would lift it off its round.


func _shuffle(list: Array) -> void:
	for i in list.size():
		var j := _rng.randi_range(i, list.size() - 1)
		var t: Variant = list[i]
		list[i] = list[j]
		list[j] = t


## Host: [name, transform, velocity] of every car a townsperson still drives.
func _traffic_moves() -> Array:
	var moves := []
	for car: Car in cars.get_children():
		if car.has_meta("traffic"):
			moves.append([String(car.name), car.global_transform, car.linear_velocity])
	return moves


func _sim_view() -> Dictionary:
	var s := sim.state
	var next_level: Variant = config.thefts_for_lockpick.get(s.lockpick_level + 1)
	var week_end := (s.day() / HustlerConfig.DAYS_PER_WEEK + 1) * HustlerConfig.DAYS_PER_WEEK
	return {minute = s.minute, cash = s.dirty_cash, debt = s.debt_balance, parts = s.parts_value,
		stolen = s.stolen_cars.size(), has_garage = s.has_garage, lockpick = s.lockpick_level,
		thefts_to_next = next_level - s.thefts if next_level != null else 0,
		due = sim.installment_due(),
		due_day = week_end + 1, has_printer = s.has_printer, has_motel_room = s.has_motel_room,
		has_hacking_tool = s.has_hacking_tool, tool_for_sale = sim.hacking_tool_for_sale(), layer_won = s.layer_won,
		rep = s.rep, rank = Rep.rank(sim), rank_title = Rep.title(sim), next_at = Rep.next_at(sim),
		heat = s.heat, investigation = s.investigation, sealed_until = s.garage_sealed_until, bribe_price = sim.bribe_price(),
		printing_until = s.batch.ready_at_minute if not s.batch.is_empty() else -1,
		fake_cash = s.fake_cash.reduce(func(sum: int, lot: Dictionary) -> int: return sum + lot.face_value, 0),
		jobs_done = s.jobs_done, job_active = s.job_active, package_due = s.package_due,
		job_title = sim.current_job().title, job_brief = sim.current_job().brief, working = _working_view(),
		offer = sim.offer() if s.haggle_pushes >= 0 else -1, fence_closed_until = s.fence_closed_until,
		crew = s.crew.map(func(p: Dictionary) -> Dictionary: return {id = p.id, seed = p.seed, name = p.name, task = p.task, corner = p.corner, progress = p.progress,
			jailed = p.jailed_until >= 0, raise_asked = p.raise_asked, wage = p.wage, benched = RivalMoves.benched(sim, p)}),
		candidates = s.candidates.duplicate(true), signing_fee = config.crew_signing_fee,
		clean = s.clean_cash, has_front = s.has_front, laundering = s.laundering, weapons = s.weapons.duplicate(), businesses = s.businesses.duplicate(), wash = sim.wash_capacity(), contract = s.contract.duplicate(), export = String(sim.export_kind()) if sim.story_met("dorn") else "",
		sky = {overcast = weather.overcast, rain = weather.rain, kind = weather.kind},
		heist_blockers = Heists.LIST.keys().reduce(func(out: Dictionary, id: String) -> Dictionary:
			out[id] = sim.heist_blocker(id)
			return out, {}),
		van_next_prep = sim.next_prep("van"),
		territory = s.territory.keys().reduce(func(out: Dictionary, d: String) -> Dictionary:
			var t: Dictionary = s.territory[d]
			out[d] = {crew = t.crew, rival = t.rival, lieutenant_name = sim.crew_member(t.lieutenant).get("name", "") if t.lieutenant >= 0 else ""}
			return out, {}),
		officials = s.officials.duplicate(), contraband = s.contraband.duplicate(), raid = s.raid.duplicate(),
		rival_anger = s.rivals.keys().reduce(func(out: Dictionary, r: String) -> Dictionary:
			out[r] = s.rivals[r].anger
			return out, {}),
		story = Story.CONTACTS.keys().filter(func(id: String) -> bool: return not sim.story_mission(id).is_empty()).map(
			func(id: String) -> Dictionary:
				var m := sim.story_mission(id)
				return {contact = Story.name_of(id), title = m.title, brief = m.brief, count = m.get("count", 1),
					progress = s.story.get(id, {progress = 0}).progress}),
		heist_plans = HeistPlans.plans_view(sim), heist_roles = CrewRoles.view(sim),
		heist_next = Heists.LIST.keys().reduce(func(out: Dictionary, id: String) -> Dictionary:
			out[id] = sim.next_prep(id)
			return out, {}),
		has_flat = s.has_flat, stock = s.stock.duplicate(true), flat = {plants = s.plants.size(),
			ripe = s.plants.filter(func(p: Dictionary) -> bool: return s.minute - p.planted >= Lab.grow_minutes(sim)).size(),
			slots = Lab.slots(sim), plants_stage = Lab.stages(sim), plants_thirst = Lab.thirst(sim),
			thirsty = s.plants.filter(func(p: Dictionary) -> bool: return p.dry_at - s.minute < config.water_minutes / 2).size(),
			cooking = s.cook.get("product", ""), ready_at = s.cook.get("ready_at", -1)},
		players = Net.players(),
		opportunities = Director.opportunities(sim),
		inbox = s.inbox.duplicate(true), ext = SimModules.view(sim), heat_by = s.heat_by.duplicate()}


## Stolen cars someone is taking a part off: car name -> {part, until (in-game minute)}.
func _working_view() -> Dictionary:
	var out := {}
	for stolen in sim.state.stolen_cars:
		var car := _car_of_sim(stolen.id)
		if stolen.working_until >= 0 and car != null:
			var what: String = "new VIN" if stolen.work == "revin" else config.strip_parts[stolen.parts_off].name
			out[String(car.name)] = {part = what, until = stolen.working_until}
	return out


# --- every player -------------------------------------------------------------------

## Guest: the host's world arrives on joining.
func load_snapshot(world: Dictionary) -> void:
	for car in cars.get_children() + driven.get_children():
		# Detached first: a car only queued for freeing still holds its name, and the
		# snapshot's car of that name would be renamed.
		car.get_parent().remove_child(car)
		car.queue_free()
	for entry: Dictionary in world.cars:
		_spawn_car(entry)
	view = world.view
	if enemies != null:
		enemies.load_snapshot(world.get("enemies", []))
	_arm_from_view()
	_show_printer()
	_show_watchers()
	_sync_sky()


## A change the host made (or a message only for us).
func apply_event(event: Dictionary) -> void:
	match event.ev:
		"shot":
			if event.peer != multiplayer.get_unique_id():
				_draw_shot(event)
		"spawn":
			_spawn_car(event)
		"stolen":
			var car := _find_car(event.car)
			if car != null:
				car.set_meta("stolen", true)
				car.set_meta("sim_id", event.id)
		"story_end":
			Sfx.ui(&"sting_won")
			var made: Dictionary = event.earned
			SummaryPanel.open(overlay, "\n".join([
				"THE BIG ONE", "",
				"Day %d: the bank's vault is empty and the city knows your name." % event.day, "",
				"Cars:      $%d" % made.get("cars", 0), "Fake cash: $%d" % made.get("fake_cash", 0),
				"Jobs:      $%d" % made.get("jobs", 0), "Product:   $%d" % made.get("drugs", 0),
				"Heists:    $%d" % made.get("heists", 0), "",
				"The story's done; the city isn't. Every racket and heist stays open.",
			]))
		"layer_won":
			Sfx.ui(&"sting_won")
			var earned: Dictionary = event.earned
			SummaryPanel.open(overlay, "\n".join([
				"YOU MADE IT", "",
				"Day %d: the shark is paid off, the garage is yours, the printer runs." % event.day, "",
				"Earned from cars:      $%d" % earned.get("cars", 0),
				"Earned from fake cash: $%d" % earned.get("fake_cash", 0),
				"Paid by the fixer:     $%d" % earned.get("jobs", 0), "",
				"Now the Operator layer: workers do the routine, you handle what they can't.",
				"The fixer knows people looking for work (C there, H to sign one).",
				"The car wash by the garage is for sale: a front to wash your dirty cash clean (F there).",
			]))
		"hacked":
			var car := _find_car(event.car)
			if car != null:
				car.set_meta("hacked", true)
		"revinned":
			var car := _find_car(event.car)
			if car != null:
				car.set_meta("revinned", true)
			if event.car == _working_car:
				_working_car = ""
		"part_off":
			var car := _find_car(event.car)
			if car != null:
				car.set_meta("parts_off", event.parts_off)
				_show_parts_off(car)
			# Keep going while we're still at the car: the next part starts on its own.
			if event.car == _working_car and event.parts_off < config.strip_parts.size():
				Net.request_op({op = "strip", car = _working_car})
		"removed":
			var car := _find_car(event.car)
			if car == null:
				return
			if car == seat.car:
				seat.force_exit(car.door_point(Car.LEFT))
			car.get_parent().remove_child(car)
			car.queue_free()
			if event.car == _working_car:
				_working_car = ""
		"view":
			# Money coming in rings the till, for every player.
			if event.view.get("cash", 0) > view.get("cash", 1 << 30):
				Sfx.ui(&"till")
			view = event.view
			_arm_from_view()
			_show_printer()
			_show_watchers()
			_sync_sky()
		"down_result":
			down_screen.take_result(event)
		"refused":
			_say("Can't: %s" % event.reason)
			if event.op.get("op") == "strip" and event.op.get("car") == _working_car:
				_working_car = ""
			if event.op.get("op") == "steal" and seat.car != null and seat.car.name == event.op.get("car"):
				seat.force_exit(seat.car.door_point(Car.LEFT))
		"race_on":
			race_job.begin()
		"armour":
			player.health.add_armour(Health.MAX_ARMOUR)
			_say("Dealer: a vest. It stops most of what's fired at you, till it doesn't.")
		"ammo":
			var spec := WeaponSpecs.get_spec(StringName(event.weapon))
			arsenal.give(StringName(event.weapon), spec.get("pickup_ammo", 0))
			_say("Dealer: a box for the %s." % CityWeapons.name_of(StringName(event.weapon)))
		"van_stopped":
			if van_job != null:
				van_job.stopped()
		"chase":
			if wanted != null:
				wanted.report(Wanted.Crime.CARJACK)
				_say("Someone called it in: police on the way. Lose them.")
		"done":
			_say(event.text, String(event.get("sender", "")), String(event.get("kind", "info")))
			if event.get("banner") is String:
				hud.banner(event.banner)
			if event.has("cue"):
				Sfx.ui(StringName(event.cue))
		_:
			if enemies != null and enemies.on_net_event(event):
				return
			for job in jobs:
				if job.on_net_event(event):
					return


## Guest: where the host's traffic is now. The velocity is kept on the frozen copy so a car going
## too fast can't be jumped into, as on the host.
func on_traffic(moves: Array) -> void:
	for move: Variant in moves:
		if not (move is Array and move.size() == 3 and move[0] is String and move[1] is Transform3D and move[2] is Vector3):
			continue
		var car := cars.get_node_or_null(NodePath(move[0])) as Car
		if car == null or car == seat.car or not car.has_meta("traffic") or not (move[1] as Transform3D).is_finite():
			continue
		car.global_transform = move[1]
		car.linear_velocity = move[2]


## Another player's body and, while they drive, their car.
func on_peer_state(peer: int, pos: Vector3, yaw: float, car_name: String, car_xform: Transform3D) -> void:
	if not puppets.has(peer):
		var body := BodyMesh.build(peer % 1000)
		add_child(body)
		puppets[peer] = {body = body, car = ""}
		# The world stays built, and the cars awake, round every player, not only this one.
		sleeper.add_target(body)
		if streamer != null:
			streamer.add_target(body)
	var puppet: Dictionary = puppets[peer]
	var body: BodyMesh = puppet.body
	body.set_speed(body.global_position.distance_to(pos) * Net.SEND_RATE)
	body.global_position = pos
	body.rotation.y = yaw
	body.visible = car_name == ""
	puppet.car = car_name
	var car := _find_car(car_name)
	if car == null or car == seat.car:
		return
	if car.get_parent() == cars:
		_take_from_town(car)
		# Static, not kinematic: a kinematic VehicleBody3D that settled on its wheels turns them NaN
		# once moved by hand.
		car.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		car.freeze = true
		car.reparent(driven)
	car.global_transform = car_xform


## Another player pulled the town's driver out of `car`: on the host its TrafficDriver stops
## (and unseats its driver), elsewhere the copy's driver goes.
func _take_from_town(car: Car) -> void:
	if not car.has_meta("traffic"):
		return
	car.remove_meta("traffic")
	var driver := car.get_node_or_null("TrafficDriver")
	if driver != null:
		driver.queue_free()
	else:
		car.unseat(Car.LEFT)


func on_peer_parked(_peer: int, car_name: String, xform: Transform3D) -> void:
	var car := _find_car(car_name)
	if car != null and car.get_parent() == driven:
		_release(car, xform)


func _release(car: Car, xform: Transform3D) -> void:
	car.reparent(cars)
	car.global_transform = xform
	car.freeze = false


func _spawn_car(entry: Dictionary) -> void:
	var car := CarBuilder.build(entry.kind, entry.seed)
	if car == null:
		push_error("Main: could not build car %s of kind %s" % [entry.name, entry.kind])
		return
	car.name = entry.name
	car.set_meta("seed", entry.seed)
	car.set_meta("slot", entry.slot)
	car.set_meta("sim_id", entry.sim_id)
	car.set_meta("parts_off", entry.parts_off)
	if entry.stolen:
		car.set_meta("stolen", true)
	if entry.hacked:
		car.set_meta("hacked", true)
	if entry.revinned:
		car.set_meta("revinned", true)
	if entry.get("bus", false):
		car.set_meta("bus", true)
	if entry.get("traffic", false):
		car.set_meta("carjack", true)
	if entry.get("armoured", false):
		car.set_meta("armoured", true)
	if entry.get("shipment", false):
		car.set_meta("shipment", true)
	if entry.get("manager", false):
		car.set_meta("manager", true)
	if entry.get("stopped", false):
		car.set_meta("stopped", true)
	cars.add_child(car)
	car.global_transform = entry.xform
	if HustlerOps.CAR_TIERS.get(entry.kind, -1) == HustlerConfig.CarTier.PREMIUM or entry.get("armoured", false) or entry.get("shipment", false):
		ArtStyle.glint(car)
	if entry.get("driven_by_town", false) and not Net.is_host_or_offline():
		# The host drives it; this copy only follows (static freeze: see on_peer_state).
		car.set_meta("traffic", true)
		car.occupied = true
		car.seat(BodyMesh.build(entry.seed), Car.LEFT)
		car.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		car.freeze = true
	_show_parts_off(car)


## From surveillance on, an unmarked police car sits across from the garage. It isn't in `cars`,
## so nobody can take it.
func _show_watchers() -> void:
	var unmarked := get_node_or_null("Unmarked")
	if view.investigation < 2:
		if unmarked != null:
			unmarked.queue_free()
		return
	if unmarked == null:
		unmarked = CarBuilder.build(&"sedan", 4242)
		unmarked.name = "Unmarked"
		unmarked.freeze = true
		add_child(unmarked)
		unmarked.global_transform = places.unmarked


## The printer stands in the garage once bought; its lamp burns while it prints.
func _show_printer() -> void:
	var printer := get_node_or_null("Printer")
	if not view.get("has_printer", false):
		if printer != null:
			printer.queue_free()
		return
	if printer == null:
		printer = HustleDressing.printer()
		add_child(printer)
		printer.global_transform = places.printer
	printer.get_node("Lamp").visible = view.printing_until >= 0


## Hides what has been stripped off `car`; parts without a mesh of their own (seats, engine) show
## only in the money.
func _show_parts_off(car: Car) -> void:
	for i in mini(car.get_meta("parts_off"), config.strip_parts.size()):
		match config.strip_parts[i].name:
			"wheels":
				for wheel in car.wheels:
					wheel.get_node("Wheel").visible = false
			"doors":
				for door in car.doors:
					door.visible = false
			"lights and trim":
				car.get_node("Trim").visible = false


func _find_car(car_name: String) -> Car:
	if car_name == "":
		return null
	var car := cars.get_node_or_null(car_name) as Car
	return car if car != null else driven.get_node_or_null(car_name) as Car


func _nearest_stolen(at: Vector3) -> Car:
	var best: Car = null
	var best_d := STRIP_REACH
	for car: Car in cars.get_children():
		var d := _flat(at, car.global_position)
		if car.has_meta("stolen") and not car.has_meta("shipment") and d <= best_d:
			best = car
			best_d = d
	return best


## A re-VINned car parked on the dealer's lot.
## The suburban front door within reach of `at`, as an index into places.houses, or -1.
func _house_at(at: Vector3) -> int:
	for i in _house_doors.size():
		if _flat(at, _house_doors[i]) <= HOUSE_REACH:
			return i
	return -1


## A stolen car standing empty in the chop shop's yard.
func _stolen_in_chop_yard() -> Car:
	return _stolen_in_yard(places.chop)


## A stolen car on the sim's books, nobody in it, within a yard's reach of `yard`.
func _stolen_in_yard(yard: Vector3) -> Car:
	for car: Car in cars.get_children():
		if car.has_meta("stolen") and car.get_meta("sim_id", -1) >= 0 and car != seat.car and _flat(yard, car.global_position) <= Places.CHOP_YARD:
			return car
	return null


func _revinned_on_lot() -> Car:
	for car: Car in cars.get_children():
		if car.has_meta("revinned") and _flat(places.dealer, car.global_position) <= places.dealer_lot:
			return car
	return null


## Nobody swims in Come Up: a player who wades out past their depth is washed back to where they last
## stood on dry land. Checked a few times a second.
func _tick_shore(delta: float) -> void:
	if city == null or seat.car != null:
		return
	_shore_s -= delta
	if _shore_s > 0.0:
		return
	_shore_s = 0.25
	var at := player.global_position
	var layout := District.layout()
	var xz := Vector2(at.x, at.z)
	var level := layout.terrain.water_level_at(xz)
	if is_nan(level) and layout.terrain is IslandTerrain and (layout.terrain as IslandTerrain).coast_distance(xz) < 0.0:
		level = WorldMap.SEA_LEVEL
	elif is_nan(level) and District.slice and layout.height_at(xz) < -0.6:
		level = -0.4
	if is_nan(level) or at.y > level - DEEP_WATER:
		if is_nan(level) and player.is_on_floor():
			_last_dry = at
		return
	if _last_dry != Vector3.ZERO:
		player.teleport(_last_dry + Vector3(0, 0.3, 0))
		_say("Too deep to wade: back to the shore.")


## Stolen cars standing on the garage floor.
func _cars_in_garage() -> int:
	return cars.get_children().filter(func(c: Car) -> bool: return c.has_meta("stolen") and places.in_garage(c.global_position)).size()


## Messages arriving together (a sale and the job it completed) are shown together: each a toast
## from `sender` of `kind` (ToastFeed; "tick" for a small step of work on the status line).
func _say(text: String, sender := "", kind := "info") -> void:
	_message = text if _message_s <= 0.0 else _message + "\n" + text
	_message_s = MESSAGE_S
	if hud != null:
		hud.toast(text, sender, kind)


## Host: a message for the phone's saved inbox (Inbox), replicated with the view.
func _log(sender: String, text: String) -> void:
	if sim != null:
		Inbox.add(sim.state, sender, text)


## The phone's work list: the fixer's job, then each heist and what it still needs.
func phone_jobs() -> Array[String]:
	if view.is_empty():
		return []
	@warning_ignore("shadowed_variable")
	var jobs: Array[String] = []
	if view.job_active:
		jobs.append("Fixer: %s. %s" % [view.job_title, view.job_brief])
	else:
		jobs.append("Fixer: has work for you (F at the fixer).")
	var raid: Dictionary = view.get("raid", {})
	if not raid.is_empty():
		jobs.append("Raid: %s on your %s by %s." % [Empire.RIVALS[raid.rival].name.capitalize(), Properties.target_name(raid.target), _clock(raid.due)])
	if view.get("export", "") != "":
		jobs.append("Dorn's buyer: a %s today, whole, at the export quay." % CarSpecs.get_spec(StringName(view.export)).name.to_lower())
	var hit: Dictionary = view.get("contract", {})
	if not hit.is_empty():
		jobs.append("Contract: $%d for the mark in %s (the red beacon), by %s." % [hit.pay, Districts.LIST[hit.district].name, _clock(hit.due)])
	var crate: Dictionary = view.get("contraband", {})
	if not crate.is_empty():
		jobs.append("Dorn: %s for drop %d by %s." % ["truckload (in the van)" if crate.get("truck", false) else "crate",
			crate.to % places.drops.size() + 1, _clock(crate.due)])
	for m: Dictionary in view.get("story", []):
		var count: String = " (%d/%d)" % [m.progress, m.count] if m.count > 1 else ""
		jobs.append("%s: %s%s. %s" % [m.contact, m.title, count, m.brief])
	for id: String in Heists.LIST:
		var blocker: String = view.heist_blockers.get(id, "")
		var next: String = view.get("heist_next", {}).get(id, "")
		var line := "%s: %s" % [Heists.name_of(id), "ready." if blocker == "" else blocker]
		if next != "":
			line += " %s" % Heists.PREPS[next].brief
		line += HeistPlanner.phone_note(view, id)
		jobs.append(line)
	for job: WorldJob in self.jobs:
		jobs.append_array(job.phone_lines(view))
	return jobs


## Everything the HUD shows, by section (see Hud.refresh).
func _hud_sections() -> Dictionary:
	if view.is_empty():
		return {money = "Joining...", debt = "", clock = "", wanted = 0, heat = 0, heat_text = "", weapon = "", status = [],
			action = [], message = ""}
	var minute: int = view.minute
	var status: Array[String] = [
		Rep.hud_line(view),
		"Lockpick %d%s" % [view.lockpick, "  (%d more thefts to level up)" % view.thefts_to_next if view.thefts_to_next > 0 else ""],
		"Parts $%d   Stolen cars waiting %d" % [view.parts, view.stolen],
		"Garage %s   Motel room %s" % ["yes" if view.has_garage else "no", "yes" if view.has_motel_room else "no"],
	]
	var action: Array[String] = []
	var weapon := ""
	var held := arsenal.states[arsenal.current] as WeaponState
	if arsenal.current != &"fists":
		weapon = "%s%s" % [CityWeapons.name_of(arsenal.current), "   %d | %d" % [held.ammo_in_mag, held.reserve] if held.uses_ammo() else ""]
	if player.health.armour > 0.0:
		weapon = ("%s   " % weapon if weapon != "" else "") + "Vest %d" % roundi(player.health.armour)
	if race_job.racing():
		action.append(race_job.hud_line())
	if _holdup_s >= 0.0:
		action.append("HOLDUP: keep the gun on the clerk, %d s" % ceili(_holdup_s))
	if _cooking != null:
		action.append("Cooking: %s %d/%d  %s  F when the needle is on the mark" % [CookMinigame.STEPS[mini(_cooking.step, 2)],
			_cooking.step + 1, CookMinigame.STEPS.size(), PrintPanel.bar(_cooking.marker, Vector2(_cooking.target - 0.03, _cooking.target + 0.03))])
	if view.get("has_flat", false):
		var flat: Dictionary = view.flat
		var cooking: String = "   cooking %s till %s" % [Drugs.name_of(flat.cooking), _clock(flat.ready_at)] if flat.cooking != "" else ""
		status.append("Flat: %d plants (%d ready, %d thirsty)%s%s" % [flat.plants, flat.ripe, flat.thirsty, cooking, GrowRoom.status(view)])
	if not view.get("stock", {}).is_empty():
		status.append("Product: %s   (F by a townsperson to deal)" % ", ".join(view.stock.keys().map(func(p: String) -> String:
			var mixed: String = " + " + Drugs.stack_text(Drugs.mixes_of(view.stock[p])) if not Drugs.mixes_of(view.stock[p]).is_empty() else ""
			return "%d %s%s (%d%%)" % [view.stock[p].units, Drugs.name_of(p), mixed, roundi(view.stock[p].quality * 100)])))
	if view.get("has_front", false):
		status.append("Clean money $%d   Washing $%d (F at the car wash: +$%d)" % [view.clean, view.laundering, LAUNDER_STEP])
	if not view.get("crew", []).is_empty():
		status.append("Crew: %s" % ", ".join(view.crew.map(func(p: Dictionary) -> String:
			return "%s, %s" % [p.name, "IN A CELL (C: bail)" if p.jailed else "laid up after a beating" if p.get("benched", false) else "%s (%d%%)%s" % [TASK_NAMES[p.task] + (" in %s" % Districts.name_of(p.corner) if p.task == "deal" else ""),
				roundi(p.progress * 100), "  wants a raise (C)" if p.raise_asked else ""]])))
	if _working_car != "" and view.get("working", {}).has(_working_car):
		var work: Dictionary = view.working[_working_car]
		var left := maxi(0, work.until - view.minute)
		action.append("New VIN: %d s" % left if work.part == "new VIN" else "Taking the %s off: %d s" % [work.part, left])
	if _picking != null:
		action.append("Picking the lock: pin %d/%d  %s  E when the marker is in the window" % [_picking.pins_set + 1,
			_picking.pins, PrintPanel.bar(_picking.marker, Vector2(_picking.window_start, _picking.window_start + _picking.window))])
	if not _hacking.is_empty():
		action.append("Hacking the lock: %d s" % ceili(_hacking.left))
	if view.tool_for_sale:
		status.append("The fixer sells a hacking tool: $%d (G at the fixer)" % config.hacking_tool_price)
	if view.offer >= 0:
		action.append("Fence offers $%d for the parts   F: deal   G: push for more" % view.offer)
	var sealed: String = "   GARAGE SEALED until day %d" % (view.sealed_until / HustlerConfig.MINUTES_PER_DAY + 1) if view.sealed_until > view.minute else ""
	var here := district_of(player.global_position)
	var heat_here := int(view.get("heat_by", {}).get(here, view.heat))
	var elsewhere := DistrictHeat.elsewhere(view.get("heat_by", {}), here)
	if elsewhere != "":
		status.append(elsewhere)
	if view.investigation > 0:
		status.append("The shark's cop can lose paperwork: $%d (G at the shark, once a day)" % view.bribe_price)
	if view.job_active:
		var due: String = "   deliver by %s" % _clock(view.package_due) if view.package_due >= 0 else ""
		status.append("Job: %s%s" % [view.job_title, due])
	else:
		status.append("The fixer has work for you (F at the fixer)")
	for o: Dictionary in view.get("opportunities", []):
		status.append("Tip: %s%s by %s (Tab)" % [o.name, " %d/%d" % [o.progress, o.count] if o.count > 1 else "", _clock(o.due)])
	if view.has_printer:
		var printing: String = "printing, ready at %s" % _clock(view.printing_until) if view.printing_until >= 0 else "idle"
		status.append("Printer %s   Fake cash $%d face value" % [printing, view.fake_cash])
	for job in jobs:
		status.append_array(job.status_lines(view))
	if Net.role != Net.Role.OFFLINE:
		status.append("%s, %s" % ["Hosting" if Net.role == Net.Role.HOST else "Guest", Profile.partners(view.get("players", {}), my_profile_id, puppets.size())])
	if action.is_empty() and seat.car == null:
		var prompt := "   ".join([_prompt(), HeistPlanner.prompt(self), interiors.prompt(player.global_position)]).strip_edges()
		if prompt != "":
			action.append(prompt)
	return {
		money = "$%d" % view.cash,
		debt = "Debt $%d   due by day %d: $%d" % [view.debt, view.due_day, view.due] if view.debt > 0 else "Debt paid",
		clock = "Day %d  %s%s" % [minute / HustlerConfig.MINUTES_PER_DAY + 1, _clock(minute),
			"" if city == null else "\n%s" % District.place_name(player.global_position)],
		wanted = wanted.stars if wanted != null else 0,
		heat = heat_here,
		heat_text = "Heat %d (%s): %s%s" % [heat_here, Districts.name_of(here), INVESTIGATION[view.investigation], sealed],
		weapon = weapon, status = status, action = action,
		message = _message if _message_s > 0.0 else "",
		cash = int(view.cash), clean = int(view.get("clean", 0)),
	}


## The HUD's sections as plain text, top to bottom (what tests and logs read).
func _hud_text() -> String:
	var h := _hud_sections()
	var lines: Array[String] = [h.money, h.debt, h.clock, "WANTED %s" % "*".repeat(h.wanted) if h.wanted > 0 else "",
		h.heat_text, h.weapon]
	lines.append_array(h.status)
	lines.append_array(h.action)
	lines.append(h.message)
	return "\n".join(lines.filter(func(l: String) -> bool: return l != ""))


static func _clock(minute: int) -> String:
	return "%02d:%02d" % [minute / 60 % 24, minute % 60]


func _add_environment() -> void:
	# Static registries from a previous Main (tests build many) would hold freed materials.
	Wetness.clear()
	NightLights.clear()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("6f8fb4")
	sky_mat.sky_horizon_color = Color("c4c8c8")
	sky_mat.ground_horizon_color = Color("c4c8c8")
	sky_mat.ground_bottom_color = Color("8c8a84")
	var env := Environment.new()
	environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Filmic response and contact shadows: without them bodies and cars look like plastic
	# floating over the street. Settings follow Hradov '91's, plus ambient occlusion.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 0.9
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.06
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	# Light enough that the island's far hills (1-3 km) keep their colour: haze, not a white-out.
	env.fog_density = 0.0005
	env.fog_light_color = Color("c4c8c8")
	env.fog_sky_affect = 0.3
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("fff1dc")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	day_cycle = DayCycle.new()
	add_child(day_cycle)
	day_cycle.setup(GameClock.new(config.start_minute), env, sun, weather)
	var sky_layers := SkyLayers.new()
	sky_layers.name = "SkyLayers"
	add_child(sky_layers)
	sky_layers.setup(day_cycle.clock, sun, weather)
	var rain := Rain.new()
	add_child(rain)
	rain.setup(weather)
	# A missing file is a first start; an unreadable one keeps the defaults and says why.
	if FileAccess.file_exists(_settings_path()) and settings.load(_settings_path()) != OK:
		push_error("Main: could not read %s, using default settings" % _settings_path())
	for problem in settings.problems:
		push_warning("Main: %s" % problem)
	GraphicsQuality.apply(settings.quality, get_viewport(), env, sun)
	ArtStyle.apply_environment(env)
	print_pass = ArtStyle.print_pass(func() -> Variant:
		var cam := get_viewport().get_camera_3d()
		return District.district_at(cam.global_position) if city != null and cam != null else null,
		func() -> int: return view.get("rank", 0),
		func() -> int: return view.get("cash", -1),
		func() -> float: return day_cycle.clock.night_factor(),
		func() -> float: return float(wanted.stars) / Wanted.MAX_STARS if wanted != null else 0.0)
	print_pass.set_creases(GraphicsQuality.level(settings.quality).ssao)
	add_child(print_pass)


## The clock and weather from the host's view, so every player sees the same sky.
func _sync_sky() -> void:
	day_cycle.clock.minutes = fposmod(view.minute, GameClock.DAY)
	var sky: Dictionary = view.get("sky", {})
	if sky.is_empty():
		return
	weather.overcast = sky.overcast
	weather.rain = sky.rain
	weather.kind = sky.kind


## The player's settings file; tests, probes and smoke runs keep their own beside their save.
func _settings_path() -> String:
	return SETTINGS_PATH if save_path in Title.SLOTS else save_path.get_basename() + "_settings.cfg"


func _set_quality(quality: Settings.Quality) -> void:
	settings.quality = quality
	print_pass.set_creases(GraphicsQuality.level(quality).ssao)
	GraphicsQuality.apply(settings.quality, get_viewport(), environment, sun)


func _save_and_quit() -> void:
	if sim != null:
		save()
	get_tree().quit()


## Builds the city's cells around `at` now, before a player lands there (start, respawn, a jump).
func _load_around(at: Vector3) -> void:
	if streamer != null:
		streamer.load_now(Vector2(at.x, at.z))


## The tense cue: the police are after us, or a holdup or the van is under way.
func _tense() -> bool:
	return (wanted != null and wanted.stars > 0) or _holdup_s >= 0.0 or (van_job != null and van_job.crack_s >= 0.0) or bank_job.drilling() or jobs.any(func(job: WorldJob) -> bool: return job.busy())


## F8: the next graphics quality, LOW → MEDIUM → HIGH → LOW, saved for the next game.
func cycle_quality() -> void:
	_set_quality((settings.quality + 1) % Settings.Quality.size() as Settings.Quality)
	if settings.save(_settings_path()) != OK:
		push_error("Main: could not save %s" % _settings_path())
	Hints.save_enabled(_settings_path(), Hints.enabled)
	_say("Graphics: %s (F8 to change)" % Settings.Quality.keys()[settings.quality])


## Adds world job `job` to the scene and sets it up; Main asks it, after the ones before it, where the
## player stands, what F, G and the prompt do there, and for its phone lines and event texts.
func register_job(job: WorldJob) -> WorldJob:
	jobs.append(job)
	add_child(job)
	job.setup(self)
	return job


## The first registered job with a spot where `at` is, as "job:<index>:<its spot id>", or "".
func _job_spot(at: Vector3) -> String:
	for i in jobs.size():
		var id := jobs[i].spot(at)
		if id != "":
			return "job:%d:%s" % [i, id]
	return ""


## H on foot at a registered job's spot: true when the job used it.
func _job_third() -> bool:
	var job_spot := _job_spot(player.global_position)
	return job_spot != "" and _job_of(job_spot).third(_job_spot_id(job_spot))


## The job a "job:<index>:<id>" spot is of.
func _job_of(where: String) -> WorldJob:
	return jobs[where.get_slice(":", 1).to_int()]


## The job's own spot id in a "job:<index>:<id>" spot.
static func _job_spot_id(where: String) -> String:
	return where.split(":", true, 2)[2]


## Host: a simulation event no branch of _show_sim_events knows, in the words of the first job that
## claims it, else of EventTexts; nothing when neither has a line for it.
func _show_job_event(e: Dictionary) -> void:
	var text := ""
	for job in jobs:
		text = job.event_text(e)
		if text != "":
			break
	if text == "":
		text = EventTexts.text(e)
	if text == "":
		return
	var shown := {ev = "done", text = text}
	if EventTexts.cue(e) != "":
		shown.cue = EventTexts.cue(e)
	_emit(shown)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
