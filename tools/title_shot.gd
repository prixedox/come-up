extends SceneTree
## Saves a screenshot of the title menu to the path after `--out=` and quits. Reads the saves, never writes them.


func _init() -> void:
	var out := "user://title.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	change_scene_to_file.call_deferred("res://scenes/title.tscn")
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("SHOT ", out)
	quit()
