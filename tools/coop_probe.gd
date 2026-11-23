extends SceneTree
## One side of the two-process co-op check (tools/coop_check.sh runs all three).
##   godot --headless -s tools/coop_probe.gd -- --role=host|guest|rejoin --port=N
## The checks live in coop_driver.gd, loaded at run time: this script is compiled before the
## autoloads exist, so it can't name Net or anything that uses it.


func _initialize() -> void:
	root.add_child.call_deferred((load("res://tools/coop_driver.gd") as GDScript).new())
