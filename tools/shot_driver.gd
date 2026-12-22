extends Node
## Started by tools/shot_probe.gd.

const SAVE := "user://shot_save.json"
## name -> [where the player stands, a point the camera looks at]
const VIEWS := {
	"garage": [Vector3(110, 0.5, 205), Vector3(125, 1.5, 222)],
	"main_road": [Vector3(60, 0.5, 207), Vector3(140, 2.0, 200)],
	"payphone": [Vector3(140, 1.8, 196), Vector3(146, 1.2, 187)],
	"square": [Vector3(205, 0.5, 215), Vector3(240, 2.0, 232)],
	"side_street": [Vector3(150, 0.5, 86), Vector3(230, 2.0, 80)],
	"jeweller": [Vector3(284, 0.5, 197), Vector3(290, 1.0, 190.5)],
	"warehouse": [Vector3(430, 0.5, 248), Vector3(416, 1.0, 258)],
	"club": [Vector3(105, 0.5, 318), Vector3(125, 1.0, 313)],
	"bank": [Vector3(596, 0.5, 128), Vector3(609, 2.0, 141)],
	"downtown": [Vector3(560, 0.5, 207), Vector3(640, 12.0, 160)],
	"docks": [Vector3(530, 1.5, 252), Vector3(560, 6.0, 262)],
	"suburbs": [Vector3(120, 0.5, 476), Vector3(190, 3.0, 490)],
	"varga_bar": [Vector3(552, 0.5, 318), Vector3(562, 1.5, 313)],
	"mall": [Vector3(240, 0.5, 396), Vector3(260, 4.0, 410)],
	"houses": [Vector3(140, 0.5, 478), Vector3(150, 3.0, 500)],
	"towers": [Vector3(560, 0.5, 80), Vector3(600, 25.0, 40)],
	"flat_room": [Vector3(251.5, -39.9, 316.8), Vector3(249, -39.4, 310)],
	"store_room": [Vector3(332.5, -38.4, 89.8), Vector3(329, -39.2, 83)],
	"jewels_room": [Vector3(292.5, -38.4, 194.5), Vector3(289, -39.2, 188.5)],
	"gallery_room": [Vector3(494.5, -38.4, 190.5), Vector3(490, -39.0, 183)],
	"club_room": [Vector3(122, -38.4, 316.2), Vector3(119, -39.2, 311)],
}
## Island views (WorldMap), in world metres; y is height over the ground at each point.
const ISLAND_VIEWS := {
	"isl_overview": [Vector3(2560, 1700, 5100), Vector3(2560, 0, 2300)],
	"isl_spire": [Vector3(2150, 40, 1950), Vector3(2033, 160, 800)],
	"isl_volcano": [Vector3(1120, 40, 4800), Vector3(833, 150, 4705)],
	"isl_coast": [Vector3(2950, 80, 1350), Vector3(2930, 0, 650)],
	"isl_city_land": [Vector3(3750, 60, 3820), Vector3(4500, 10, 4450)],
	"isl_dam": [Vector3(3583, 15, 1420), Vector3(3583, 55, 1100)],
	"isl_desert": [Vector3(1180, 40, 3420), Vector3(700, 10, 3800)],
	"isl_gorge": [Vector3(3720, 30, 2150), Vector3(3590, 20, 1600)],
	"isl_kettle": [Vector3(3583, 300, 1750), Vector3(3583, 40, 700)],
	"isl_monk": [Vector3(1560, 25, 1900), Vector3(1358, 2, 1758)],
	"isl_ford": [Vector3(1020, 12, 3700), Vector3(1085, 2, 3545)],
	"isl_bay_road": [Vector3(3010, 30, 1330), Vector3(3090, 0, 1180)],
	"isl_serpentine": [Vector3(2330, 200, 1330), Vector3(2060, 0, 960)],
	"isl_summit": [Vector3(2330, 290, 1330), Vector3(2050, 235, 785)],
	"isl_bridge": [Vector3(3270, 15, 3285), Vector3(3326, 3, 3229)],
	"isl_junction": [Vector3(2240, 40, 2420), Vector3(2172, 0, 2332)],
	"isl_gullhaven": [Vector3(1720, 60, 880), Vector3(1500, 5, 580)],
	"isl_mirage": [Vector3(1480, 50, 3000), Vector3(1660, 5, 3300)],
	"isl_city_edge": [Vector3(3820, 45, 3900), Vector3(4200, 5, 4200)],
	"isl_highcliff": [Vector3(4130, 70, 2150), Vector3(4310, 15, 1800)],
	"isl_airport": [Vector3(4200, 60, 3540), Vector3(4450, 10, 3200)],
	"isl_airport_lot": [Vector3(4300, 22, 3485), Vector3(4345, 0, 3375)],
	"isl_speedway": [Vector3(3330, 45, 3640), Vector3(3440, 5, 3503)],
	"isl_stones": [Vector3(2565, 6, 2625), Vector3(2591, 2, 2596)],
	"isl_power": [Vector3(4000, 50, 2420), Vector3(4147, 25, 2257)],
	"isl_raceway": [Vector3(1330, 45, 4110), Vector3(1462, 10, 3939)],
	"isl_drive_in": [Vector3(3650, 30, 3370), Vector3(3740, 8, 3270)],
	"isl_truck_stop": [Vector3(2880, 30, 3750), Vector3(2953, 12, 3667)],
	"isl_lighthouse": [Vector3(4800, 45, 390), Vector3(4945, 20, 242)],
}

## Frames to wait at start for island views: one far land chunk a frame for every land cell.
const FAR_LAND_FRAMES := 480

const DAY_MINUTE := 13 * 60
const NIGHT_MINUTE := 23 * 60
const DUSK_MINUTE := 19 * 60 + 30


func _ready() -> void:
	var quality := Settings.Quality.HIGH
	var out := "user://shots"
	var only_views: PackedStringArray = []
	var times: PackedStringArray = ["day", "night", "rain", "dusk"]
	# The print pass keeps colour back till the crew's street rank rises; -1 leaves it to the game.
	var rank := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			quality = Settings.Quality[arg.trim_prefix("--quality=")]
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--views="):
			only_views = arg.trim_prefix("--views=").split(",")
		elif arg.begins_with("--times="):
			times = arg.trim_prefix("--times=").split(",")
		elif arg.begins_with("--rank="):
			rank = int(arg.trim_prefix("--rank="))
	DirAccess.make_dir_recursive_absolute(out)
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = SAVE
	get_tree().root.add_child(main)
	# The far land (IslandLook) comes in a chunk a frame: island views wait for all of it.
	var island := only_views.is_empty() or Array(only_views).any(func(v: String) -> bool: return v.begins_with("isl_"))
	await _frames(FAR_LAND_FRAMES if island else 120)
	main._set_quality(quality)
	if rank >= 0:
		main.print_pass.rank = func() -> int: return rank
	for time: String in times:
		if time == "night" and main.shipment_job.truck() == null:
			main.shipment_job.spawn()
			main.club_job.spawn_manager_car()
		# The host's sim owns the clock: the view it sends each second sets the sky.
		main.sim.state.minute = (main.sim.state.day() + 1) * HustlerConfig.MINUTES_PER_DAY + ({"night": NIGHT_MINUTE, "dusk": DUSK_MINUTE}.get(time, DAY_MINUTE))
		var wet := 1.0 if time == "rain" else 0.0
		main.weather.kind = Weather.Kind.RAIN if time == "rain" else Weather.Kind.CLEAR
		main.weather.overcast = wet
		main.weather.rain = wet
		main.day_cycle.clock.minutes = fposmod(main.sim.state.minute, GameClock.DAY)
		var all := {}
		for view: String in VIEWS:
			var city := Vector3(District.OX, 0, District.OZ)
			all[view] = [VIEWS[view][0] + city, VIEWS[view][1] + city]
		var layout := District.layout()
		for view: String in ISLAND_VIEWS:
			var at: Array = ISLAND_VIEWS[view]
			all[view] = at.map(func(v: Vector3) -> Vector3:
				var xz := Vector2(clampf(v.x, 0, layout.size.x - 1), clampf(v.z, 0, layout.size.y - 1))
				return Vector3(v.x, layout.height_at(xz) + v.y - 1.8, v.z))
		if District.slice:
			all = _slice_views(main)
		for view: String in all:
			if not only_views.is_empty() and view not in only_views:
				continue
			var spot: Array = all[view]
			main._load_around(spot[0])
			main.player.teleport(spot[0])
			main.camera.global_position = spot[0] + Vector3(0, 1.8, 0)
			await _frames(45)
			var cam := get_viewport().get_camera_3d()
			# The rig follows the player, who falls from an aerial view's spot: hold it still to shoot.
			main.camera.process_mode = Node.PROCESS_MODE_DISABLED
			cam.global_position = spot[0] + Vector3(0, 1.8, 0)
			cam.look_at(spot[1])
			await _frames(3)
			var file := "%s/%s_%s.png" % [out, view, time]
			get_viewport().get_texture().get_image().save_png(file)
			print("SHOT ", ProjectSettings.globalize_path(file))
			main.camera.process_mode = Node.PROCESS_MODE_INHERIT
		# The city map (M) over the last view, when asked for: `--views=...,map`.
		if "map" in only_views:
			main.hud.visible = true
			main.city_map.open()
			await _frames(30)
			var file := "%s/map_%s.png" % [out, time]
			get_viewport().get_texture().get_image().save_png(file)
			print("SHOT ", ProjectSettings.globalize_path(file))
			main.city_map.toggle()
	main.hud.visible = true
	main.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	get_tree().quit()


## The test map's views (`-- --slice`): each Hustler place seen from across its street, and the City from above.
func _slice_views(main: Main) -> Dictionary:
	var views := {}
	var p := main.places
	for id: String in ["garage", "fence", "fixer", "shark", "chop", "dealer", "front", "bank", "city_hall", "motel", "warehouse", "hospital"]:
		var at: Vector3 = p.get(id)
		var back := SliceMap._away_from_street(at)
		views["slice_" + id] = [at - back * 16.0 + Vector3(0, 1.5, 0), at + Vector3(0, 2.0, 0)]
	views.slice_varga = [p.fronts.varga - SliceMap._away_from_street(p.fronts.varga) * 16.0 + Vector3(0, 1.5, 0), p.fronts.varga + Vector3(0, 2, 0)]
	# The fixer up close (he stands 1.5 m behind his mark) and a parked car beside the garage's street.
	var fx: Vector3 = p.fixer + Vector3(0, 0, -1.5)
	var fb := SliceMap._away_from_street(p.fixer)
	views.slice_person = [fx - fb * 4.0 + Vector3(0, 1.6, 0), fx + Vector3(0, 1.0, 0)]
	if not p.slots.is_empty():
		var slot: Transform3D = p.slots[0]
		views.slice_car = [slot.origin + slot.basis.x * 6.0 + slot.basis.z * 4.0 + Vector3(0, 2.0, 0), slot.origin + Vector3(0, 0.7, 0)]
	var middle := SliceMap.rect().get_center()
	var ground := District.layout().height_at(middle)
	views.slice_air = [Vector3(middle.x - 300, ground + 220, middle.y + 420), Vector3(middle.x, ground, middle.y - 50)]
	views.slice_low = [Vector3(middle.x - 260, ground + 70, middle.y + 260), Vector3(middle.x - 180, ground, middle.y + 120)]
	var stadium := Vector2(2400, 2640) * (5120.0 / 3072.0)
	var sg := District.layout().height_at(stadium)
	views.slice_stadium = [Vector3(stadium.x + 90, sg + 70, stadium.y + 110), Vector3(stadium.x, sg, stadium.y)]
	# The plain block (a building no kit model fits) nearest the fixer, from up the street.
	for g: Dictionary in SliceMap.data().kit:
		if g.group == "buildings" and g.file == "box":
			var near: Array = g.xf.duplicate()
			near.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.distance_to(p.fixer) < b.origin.distance_to(p.fixer))
			var o: Vector3 = (near[0] as Transform3D).origin
			views.slice_block = [o + Vector3(18, 6, 18), o]
	# Down the garage's street from 40 m along it, eye height over the ground there (the street slopes).
	var eye := p.garage + SliceMap._street_dir(p.garage) * 40.0
	eye.y = District.layout().height_at(Vector2(eye.x, eye.z)) + 2.0
	var gb := SliceMap._away_from_street(p.garage)
	views.slice_garage_out = [p.garage - gb * 12.0 + SliceMap._street_dir(p.garage) * 9.0 + Vector3(0, 3.0, 0), p.garage + gb * 7.5 + Vector3(0, 2.0, 0)]
	views.slice_street = [eye, p.garage - SliceMap._street_dir(p.garage) * 40.0 + Vector3(0, 2.0, 0)]
	return views


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
