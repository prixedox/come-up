#!/bin/sh
# Walk the v5 island (see README.md here). In WSL, GALLIUM_DRIVER=d3d12 puts OpenGL on the real GPU, not llvmpipe.
cd "$(dirname "$0")/../.." && GALLIUM_DRIVER=d3d12 exec godot --rendering-driver opengl3 --rendering-method gl_compatibility \
	--path . -s tools/island5/concept3d.gd -- play "$@"
