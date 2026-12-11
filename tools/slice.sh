#!/bin/sh
# Plays the test map: the v5 island's City (SliceMap) with the game's mechanics, from its own save.
# Extra arguments go to the game (e.g. --host). In WSL, GALLIUM_DRIVER=d3d12 puts OpenGL on the real GPU.
cd "$(dirname "$0")/.." && GALLIUM_DRIVER=d3d12 exec godot --rendering-driver opengl3 --rendering-method gl_compatibility \
	--path . scenes/main.tscn -- --slice --save=user://slice_play.json "$@"
