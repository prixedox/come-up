extends SceneTree
## Screenshots of the district from a few street views, by day and by night, at a graphics quality.
##   godot --path . -s tools/shot_probe.gd --resolution 1600x900 -- [--quality=LOW|MEDIUM|HIGH] [--out=<dir>]
##     [--views=garage,club] [--times=day,night] [--rank=0..9 (the print pass's colour)]
## Writes <out>/<view>_<day|night>.png (default out: user://shots). The shooting lives in
## shot_driver.gd, loaded at run time: this script is compiled before the autoloads exist.


func _initialize() -> void:
	root.add_child.call_deferred((load("res://tools/shot_driver.gd") as GDScript).new())
