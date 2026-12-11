extends GutHookScript
## Runs any test directory on the test map (SliceMap) instead of the district grid:
##   godot --headless --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gdir=res://tests/integration \
##     -gpre_run_script=res://tests/slice/slice_hook.gd -gexit


func run() -> void:
	District.slice = true
