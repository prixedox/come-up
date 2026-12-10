extends SceneTree
## Pictures of the island for people, not the game (plans/19-island-map.md):
##   godot --path . -s tools/map_poster.gd -- [--out=<dir>]
##     the whole island from above, coloured by land type, every region named with what it is.
## The work lives in map_poster_driver.gd, loaded at run time: this script compiles before the autoloads.


func _initialize() -> void:
	root.add_child.call_deferred((load("res://tools/map_poster_driver.gd") as GDScript).new())
