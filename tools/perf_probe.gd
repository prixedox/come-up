extends SceneTree
## Frame time in the district, windowed, with townspeople and traffic switched off in turn (A/B in one
## run, as other jobs on the machine make separate runs incomparable).
##   godot --path . -s tools/perf_probe.gd --resolution 1600x900
## The measuring lives in perf_driver.gd, loaded at run time: this script is compiled before the
## autoloads exist, so it can't name Net or anything that uses it.


func _initialize() -> void:
	root.add_child.call_deferred((load("res://tools/perf_driver.gd") as GDScript).new())
