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
const DAY_MINUTE := 13 * 60
const NIGHT_MINUTE := 23 * 60


func _ready() -> void:
	var quality := Settings.Quality.HIGH
	var out := "user://shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			quality = Settings.Quality[arg.trim_prefix("--quality=")]
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = SAVE
	get_tree().root.add_child(main)
	await _frames(120)
	GraphicsQuality.apply(quality, get_viewport(), main.environment, main.sun)
	for time: String in ["day", "night", "rain"]:
		if time == "night" and main.shipment_job.truck() == null:
			main.shipment_job.spawn()
			main.club_job.spawn_manager_car()
		# The host's sim owns the clock: the view it sends each second sets the sky.
		main.sim.state.minute = (main.sim.state.day() + 1) * HustlerConfig.MINUTES_PER_DAY + (NIGHT_MINUTE if time == "night" else DAY_MINUTE)
		var wet := 1.0 if time == "rain" else 0.0
		main.weather.kind = Weather.Kind.RAIN if time == "rain" else Weather.Kind.CLEAR
		main.weather.overcast = wet
		main.weather.rain = wet
		main.day_cycle.clock.minutes = fposmod(main.sim.state.minute, GameClock.DAY)
		for view: String in VIEWS:
			var spot: Array = VIEWS[view]
			main._load_around(spot[0])
			main.player.teleport(spot[0])
			main.camera.global_position = spot[0] + Vector3(0, 1.8, 0)
			await _frames(45)
			var cam := get_viewport().get_camera_3d()
			cam.global_position = spot[0] + Vector3(0, 1.8, 0)
			cam.look_at(spot[1])
			await _frames(3)
			var file := "%s/%s_%s.png" % [out, view, time]
			get_viewport().get_texture().get_image().save_png(file)
			print("SHOT ", ProjectSettings.globalize_path(file))
	main.hud.visible = true
	main.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
