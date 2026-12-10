extends Node
## Started by tools/perf_probe.gd. Prints "PERF <case>: <ms> ms" per case and quits.

## Its own save, never the player's; removed at the end.
const SAVE := "user://perf_save.json"
const SETTLE_FRAMES := 240
const FRAMES := 300
## Where the camera looks over the square and the main road: the busiest view (city-local, from District's corner).
const STAND_AT := Vector3(District.OX + 200, 0.5, District.OZ + 210)
## How far along Route 1 (0..1) the county case stands: the open road north of the City.
const COUNTY_ALONG := 0.1


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.save_path = SAVE
	get_tree().root.add_child(main)
	await _frames(SETTLE_FRAMES)
	main._load_around(STAND_AT)
	main.player.teleport(STAND_AT)
	await _frames(60)
	for quality: Settings.Quality in [Settings.Quality.HIGH, Settings.Quality.MEDIUM, Settings.Quality.LOW]:
		GraphicsQuality.apply(quality, get_viewport(), main.environment, main.sun)
		print("PERF all at %s: %.1f ms, %d draw calls" % [Settings.Quality.keys()[quality], await _measure(), _draw_calls()])
	print("PERF physics %.1f ms, process %.1f ms a tick, %d active bodies, %d nodes" % [
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var people := main.population.pedestrians
	for i in range(people.size() / 2, people.size()):
		people[i].process_mode = Node.PROCESS_MODE_DISABLED
		people[i].visible = false
	print("PERF half the townspeople (%d): %.1f ms" % [people.size() / 2, await _measure()])
	for p: Pedestrian in people:
		p.process_mode = Node.PROCESS_MODE_INHERIT
	for p: Pedestrian in main.population.pedestrians:
		p.visible = false
	print("PERF townspeople hidden, still walking: %.1f ms" % await _measure())
	for p: Pedestrian in main.population.pedestrians:
		p.visible = true
		p.process_mode = Node.PROCESS_MODE_DISABLED
	print("PERF townspeople shown, frozen: %.1f ms" % await _measure())
	for p: Pedestrian in main.population.pedestrians:
		p.visible = false
	print("PERF without townspeople: %.1f ms" % await _measure())
	for car: Car in main.cars.get_children():
		if car.has_meta("traffic"):
			car.process_mode = Node.PROCESS_MODE_DISABLED
	print("PERF without townspeople and traffic: %.1f ms" % await _measure())
	for p: Pedestrian in main.population.pedestrians:
		p.visible = true
		p.process_mode = Node.PROCESS_MODE_INHERIT
	for car: Car in main.cars.get_children():
		car.process_mode = Node.PROCESS_MODE_INHERIT
	var road: Vector2 = WorldMap.route1[int(WorldMap.route1.size() * COUNTY_ALONG)]
	var county := Vector3(road.x, District.layout().height_at(road) + 0.5, road.y)
	main._load_around(county)
	main.player.teleport(county)
	await _frames(60)
	GraphicsQuality.apply(Settings.Quality.HIGH, get_viewport(), main.environment, main.sun)
	print("PERF county on Route 1 at %s: %.1f ms, %d draw calls" % [county, await _measure(), _draw_calls()])
	main.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _measure() -> float:
	var start := Time.get_ticks_usec()
	await _frames(FRAMES)
	return (Time.get_ticks_usec() - start) / 1000.0 / FRAMES


func _draw_calls() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
