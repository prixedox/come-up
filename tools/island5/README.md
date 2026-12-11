# Island v5 builder

The 5 km island built from the concept (`concept3.gd`, the 2D concept map with every road, town, place and game
spot) into 3D (`concept3d.gd`): terrain from the concept's height field, roads on graded beds with tunnels and
bridges, the concept's houses as asset-kit buildings (`assets/kit/`), trees, cars, street furniture, landmarks,
the crime layer (crew turf, spots, stashes, roadblocks, smuggling coves, storm drain), sky, sea and day/night.

```bash
tools/island5/play.sh                 # walk it: M map (click to teleport), T time of day, B beacons, F fly
tools/island5/play.sh shot            # self-check: renders out/play_*.png and quits
tools/island5/play.sh paintonly       # only paints out/paint.png and out/game_map.png
GALLIUM_DRIVER=d3d12 godot --rendering-driver opengl3 --rendering-method gl_compatibility --path . \
  -s tools/island5/concept3.gd -- --layer=game     # the 2D concept map as a PNG in out/
```

A build takes about 1.5 minutes (longer when the machine is busy). Outputs go to `out/` (not versioned).

The kits are built in Blender by `tools/kit/<kit>/build_<kit>.py` (buildings, nature, vehicles, props); each writes
its `.glb` files, `kit.json` and `lineup.png`, which are copied to `assets/kit/<kit>/`. The shared copy of the kits
lives in `../asset-kit` for other games.
