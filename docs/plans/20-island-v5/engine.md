# 20. Island v5: what the engine gives a 5 km island, and what it lacks

Scope: `addons/engine` (the copy in this worktree) against the concept `~/come-up-map/concept3.gd`
(5120 x 5120 m, metres = units * 5120 / 3072). Read-only survey plus a headless timing probe
(`/tmp/v5probe/probe*.gd`, not committed). Machine: i5-12400F, Godot 4.7.2, `--headless` (dummy
renderer, so GPU buffers are not in the memory figures).

Verdict key: **engine** = supported directly; **game** = buildable in game code on top of the engine
(IslandTerrain, WorldMap, IslandLook, Landmarks are game code); **request** = needs an engine change.

## 1. What the engine has

### Layout data (`EstateLayout`, addons/engine/world/estate_layout.gd)
- `size` (37) sets the world rect; everything is validated against it with `EDGE_MARGIN` 4 m (6, 344-434).
- `roads` {from, to, width, surface, verge} at any angle (42-45). `verge = &"grass"` drops pavements.
  Optional `layer` (bridge 1, tunnel -1) is read only by `LaneGraph.same_level` (lane_graph.gd:130-131)
  and the pavement cutters (ground_builder.gd:177, 232); nothing else knows it (see 3.5).
- `rails` {from, to} at any angle (60-61); `paths`, `parking` (Rect2), `areas` (Rect2 or any simple
  polygon, 62-64, 250-252).
- `blocks`, `buildings`: axis-aligned Rect2 (39-41). TownBuilder rows and ModernBuilder kinds face
  only +-X/+-Z (town_builder.gd:5, modern_builder.gd:5).
- `outlines`: any polygon building, any angle, shared walls allowed, looks block/house/civic/works/shed/
  church, roofs, towers, arcades (75-78; outline_builder.gd:3-19, check 88-115). This is the only
  building type that fits organic, angled streets.
- `forests` and `fields` are Rect2 only (65-71); `hedges` are polylines (72-74).
- `terrain: TerrainShape` (86-88), `distant_ground` (90-92), `ground_cache` (93-94).
- `height_at` / `drawn_height_at` give the bridge deck over a water, else the ground (159-174).

### Terrain (`TerrainShape`, terrain_shape.gd)
- Heights baked lazily per 256 m cell (`WorldCells.SIZE`, world_cells.gd:5) into a `GRID` = 4 m grid
  (10), 65 x 65 floats a tile, read bilinearly (299-313) or as the mesh's triangles (326-345).
- Features: FastNoise or a measured elevation grid (57, 86-91), `ridges` (43), `pads` (axis-aligned
  Rect2 with a margin, 44, 98-99), `cuts` (46), `waters` (48-50).
- `grade(roads)` (151-203): each road gets a level every 4 m, never climbing more than `road_grade`
  (default `ROAD_GRADE` 0.08, 14, 54). It only lowers levels to the ground's envelope (`_envelope`
  534-549): it cuts through humps and never bridges dips. Road ends within `ROAD_JOIN` 1.5 m (+ half
  width) of another road share a level (29, 553-568). `_hold_to_pads` (210-288) pins roads to pad
  heights and lifts them `BRIDGE_CLEARANCE` 2 m (39) over waters; pads too far apart for the grade
  only `push_error`.
- Banks: cuttings and embankments at 1 : `BANK_RUN` 1.5 (25), blending over `ROAD_BLEND` 12 m (24).
- `bake_rows` (371-414) lets the streamer bake a tile 8 rows at a time; `baked_tiles`/`restore_tiles`
  (355-361) feed GroundCache. Tiles are never evicted.

### IslandTerrain (game code: scripts/world/island_terrain.gd)
Extends TerrainShape: a base grid `STEP` 32 m (24) built once from shapes (`shape` 53-68): peak, ridge,
plateau (mesa), rolling, valley, pit, rough (9-22); one coast polygon `_coast` (39, 129-136) falling
to `SEA_FLOOR` -10 over `SHORE` 40 m, with `shores` overrides for cliffs/beaches (189-195);
`add_corridor` (73-81) cuts *and fills* a road's line to an even climb, which the engine grading cannot.
Plateaus and pits are worked out per 4 m post (`_sharp_at` 104-116); everything else comes from the
32 m grid, sampled bicubically (220-240), so features narrower than ~60-100 m are smoothed away.

### Waters (terrain_shape.gd:106-128, water_builder.gd)
- A water is a polyline, one `width`, one `level` (109-114). The channel is carved to
  `WATER_DEPTH` 2.5 m below the level (32, 470-477); out of town the banks ease to the level over
  `WATER_BANK` 10 m (37, 458-465); through a pad it gets stone walls and a quay (water_builder.gd:108-153).
- Every road over a water gets a flat deck and railings automatically (water_builder.gd:157-201);
  `WaterArea` floods any car driven in (water_area.gd). `water_at` / `water_level_at` (118-128).
- The surface is strips plus discs at inner joints (water_builder.gd:35-64): ends are square, while the
  carved channel's ends are round (distance to the line). Lakes are fat polylines.
- All waters and bridges are built once at start, not streamed (world_builder.gd:146-147).

### Ground (GroundBuilder, ground_builder.gd)
- Roads, pavements, kerbs, paths, parking, areas, tram, rails and paint (RoadMarkings) are built for the
  **whole layout at once** in `WorldBuilder._base` (world_builder.gd:145) and stay loaded. Slanted
  pieces go into a `SlabBatch` (64 m chunks, slab_batch.gd:5) with trimesh colliders.
- On terrain the road surface lies on the terrain mesh's triangles (`_on_mesh`, 43, 58).
- Axis-aligned rails use `_railway` (601-611), which lays a flat `_slab` at y = 0.2 with no terrain
  height: on a hilly layout only slanted rails follow the ground (`_slanted_railway`, 615-621).
- `GroundCache` (ground_cache.gd) saves the built ground and every baked tile to a file keyed on the
  layout, terrain and the md5 of every engine world script (36-48). On a miss it first bakes every tile
  from (-1, -1) to one past the map (24-29). Come Up does not set `ground_cache` today.

### Streaming (WorldStreamer, WorldCells)
- 256 m cells (world_cells.gd:5); `LOAD_RADIUS` 300, `UNLOAD_RADIUS` 360 (world_streamer.gd:197-199),
  `BUILD_BUDGET_USEC` 3000 per physics frame but always at least one item (200, 250-255).
- Per cell: a TerrainBuilder.Job (mesh, coarse mesh past `LOD_RANGE` 300, HeightMapShape3D collider;
  terrain_builder.gd:8, 92-136, 231-248), then the cell's blocks, buildings, props, outlines (groups of
  40), GroundDetail chunks (32 m, every chunk of every cell, sea included: ground_detail.gd:34-44) and
  Countryside chunks (64 m, only where trees or hedges are).
- `TerrainBuilder.ROWS_PER_STEP` 8 (50): a 65-row tile bakes in ~9 steps.
- The far land is game code (`IslandLook.far_land`, `FAR_STEP` 32, one chunk a frame: island_look.gd:18-23);
  the engine's `distant_ground` is off (world_map.gd:113).

### Traffic (LaneGraph, lane_graph.gd)
- One lane per direction per road, offset `lane_offset` (default width/4) (3-6, 74-79). No multi-lane
  carriageways; `oneway` roads give one lane.
- Roads are split where another road's end touches them or centre lines cross (`_cuts_along` 89-107).
- Bends: an end where exactly one other road ends and the turn is under `BEND_MAX_DEGREES` 50 (137,
  146-171) is no junction; lanes run on without slowing. Any third road there makes it a junction.
- Junction pull-back: `(other.width/2 + JUNCTION_GAP 1 + offset*cos) / max(sin, MIN_CROSSING_SINE 0.35)`
  (13, 20, 114-125), capped at `MAX_PULL_SHARE` 0.8 of the piece (135, 67-71). Lanes link when the turn
  is under 120 degrees (`dir.dot > -0.5`, 212) within `LINK_SEARCH` 80 m (197).
- `JUNCTION_RADIUS` 12 m clusters lane ends into one junction (16, 293-316); `DEAD_END_ROOM` 6 m (18).
- `keep_largest_component` drops unreachable lanes (390-443).
- TrafficBrain `CRUISE` 9 m/s, `JUNCTION` 4 m/s, per-car `cruise` (traffic_brain.gd:6-16). Come Up passes
  an empty LaneGraph to Population and drives its own traffic on the real one (main.gd:308-309, 430).

## 2. Concept features: verdict

| Feature | Verdict | How, and the catch |
|---|---|---|
| Irregular coast with fjords | **game** | IslandTerrain coast polygon. The 32 m base grid plus `SHORE` 40 m blurs inlets under ~100 m wide (Gull Fjord is ~100 m). Fix in game: smaller STEP (16 m: 4x shape cost) or a per-post coast term like `_sharp_at` (coast_distance costs 8 us a post with 68 points; the concept has ~95). |
| Offshore isles (7) | **game** | `_coast` is one polygon (island_terrain.gd:39, 129-136). Make it a list; `coast_distance` = max over polygons. Sea and its flood volume are game code already (IslandLook.sea). |
| Volcano / ash mountain | **game** | peak + pit (crater) shapes; ash colour in IslandLook's land shader; lava is a Landmarks mesh. Rock colour by slope comes free (terrain_builder.gd:15-16, 188). |
| Mountain 380 m | **game** | peaks/ridges, but roads up it at 8 % need ~4.75 km of road; serpentines via `add_corridor`. Boundary walls reach only `BOUNDARY_HEIGHT` 30 + `TERRAIN_HEADROOM` 150 m (world_builder.gd:5-10): fine at the sea edge, but a summit near the map edge would overtop them. |
| Mesas | **game** | `plateau` shape, worked per post so its edges stay sharp (already used). Round only. |
| Canyon (Dry Creek, Vlna Gorge) | **game**, limited | `valley` follows the 32 m grid, so walls are soft. A steep canyon needs a per-post valley in `_sharp_at` (game code). A heightmap has no vertical walls, overhangs or arches (arch = landmark mesh). |
| Lakes at several levels | **engine**, with caveats | One water per lake, each its own `level`. The game must shape a basin first: banks are pulled *up* to the level within 10 m (`_banks` lerps both ways), so a lake set above the land gets a 10 m levee and a surface hanging over the low ground beyond. Lake outline = a fat polyline; square surface ends vs round carved ends can show surface over land at the corners (check with a screenshot). Several overlapping waters can make an irregular lake. |
| Rivers and creeks | **engine** (flat), **request** (sloped) | Each water has a single level (terrain_shape.gd:48-50). A river from the reservoir (~60 m) down the gorge to the delta must be a chain of waters at stepped levels with weirs/falls drawn by the game. Engine request: a level per point (sloped surface, banks and decks following it). |
| Road bridges over rivers/creeks | **engine** | Automatic deck and railings 2 m over the water, ramping at the road grade (water_builder.gd:157-201, terrain_shape.gd:221-226). Flat slab, no piers or arches (game can add landmark piers). |
| Bridges over the sea (Inlet, Long Causeway 830 m, Fjord, Ember Causeway) | **request** (or game hack) | The sea is not an engine water; grading only cuts, so a road over the inlet dives to the sea floor. Hack: add a sea-level water along each bridge line to get a deck (it would z-fight the game's sea plane and carve the seabed). Clean fix: see viaduct request below. |
| Gorge Trestle / any bridge over a dry dip | **request** | `grade` never lifts a road over a dip (terrain_shape.gd:148-150, 534-549); IslandTerrain corridors can only fill (embankment). Request: a road flag or polyline "deck from A to B at level L" that height_at, WaterBuilder-like decks and LaneGraph honour, with the ground left alone under it. |
| Rail line (5.3 km, 8 stations) | **game**, gaps | `rails` draw track at any angle, block walking. But rails are not graded (grade takes roads only, terrain_shape.gd:151), not bridged over waters (WaterBuilder loops roads only, water_builder.gd:167), and axis-aligned rails ignore terrain height (ground_builder.gd:601-611, a bug). No train. Game: grade rail legs with `add_corridor`, keep every leg slanted, build trains as a path follower. Requests: rails in `grade`, rail bridges, fix the flat axis-aligned rail. |
| Road tunnels (2, 290 m and 400 m) | **request** | Terrain mesh and HeightMapShape3D collider have no holes (terrain_builder.gd:200-248); grading turns a tunnel line into a deep open cutting with 1 : 1.5 banks. LaneGraph already has `layer` -1. Workaround in game: cut-and-cover (a concrete gallery mesh over the cutting, terrain shaped over its roof with a corridor). Real tunnels need terrain holes in mesh and collider, a tunnel shell, and grading that ignores layer -1 roads. |
| Cable car | **game** | Landmarks pylons + a gondola on a path (no engine support needed). |
| Ferries (4 runs, 5.7 km) | **game** | No boats in the engine (Landmarks has static boats). Ferry = scripted path follower + piers; cars on deck need a moving platform. Concept routes reach y = 3080 units = 5133 m, past 5120: the layout's boundary walls (world_builder.gd:178-188) would cut them, so the layout must be larger than the island. |
| Airport runway | **engine** | A wide concrete road or `area` polygon on a pad (`add_pad` is axis-aligned, so the runway should run along X or Z, as the concept's does roughly). Planes are game code. |
| Organic town streets: curved | **engine** | Roads at any angle; WorldMap.bend (game) rounds corners into <= 15 degree legs >= 6 m so LaneGraph treats them as bends. |
| Junctions at any angle | **engine**, with limits | See section 4. Buildings along angled streets must be `outlines`; blocks, town rows and modern buildings are axis-aligned only. |
| Many settlements (5 cities, 10 towns, 22 villages) | **engine** + **game**, cost | Pads are axis-aligned rects and are scanned linearly per terrain post (see 3.2). Outlines on slopes rely on `FOOTING` 1.5 m (outline_builder.gd:23); steeper lots need a pad. Farmland fields are rects only (no rotated patchwork). |

## 3. The size change: measured, then estimated for 5120 m

### 3.1 Today (3072 m, 12 x 12 = 144 cells)
Layout: 406 roads (297 slanted, 28.3 km), 192 buildings, 70 outlines, 645 props, 300 forests, 51 fields,
56 areas, 7 waters, 22 pads.

| Step | Measured |
|---|---|
| `District.layout()` (city + island shapes + places + grade) | 2.9-3.0 s |
| `IslandTerrain.shape` (97 x 97 posts at 32 m) | 0.30 s |
| `grade` (406 roads, no corridors) | 0.22 s |
| `validate` | 0.78 s |
| Bake one cell (65 x 65 posts) | mean 74.5 ms, median 72, p90 93, max 114; sea cells 65 ms |
| Bake all 144 cells | 10.7 s |
| `TerrainBuilder.chunk` from a baked tile | 3-12 ms |
| `GroundBuilder.build` (tiles prebaked) | 5.7 s, 1505 nodes, 890 meshes |
| `WorldBuilder.build_streamed` from cold (validate + ground + water + far + dynamic) | **17.0 s**, baking 86 tiles on the way (ground reads heights along every road) |
| `WaterBuilder.build` | 62 ms |
| `WorldCells.index` | 91 ms |
| `LaneGraph.from_layout` | 55 ms (1034 lanes, 105 junctions) |
| `WalkGraph.from_layout` | 11 ms |
| `build_cell` contents | 41 ms (empty sea cell: 64 GroundDetail chunks) to 477 ms (city cell) |
| GroundCache first run (bake 225 tiles + build + save) | 27.6 s; files 6.6 MB scene + 3.8 MB tiles |
| GroundCache load | 0.18 s |

Per post: `IslandTerrain._ground` 11.6 us, `base_at` 6.6 us, `_pad_at` 2.4 us (22 pads),
`coast_distance` 8.2 us (68 points), `rough_height_at` 15.9 us.

### 3.2 What scales with what
- **Pads are the hot spot.** `_ground` loops every pad per post (island_terrain.gd:155-159) and
  `bake_rows` calls `_pad_at` per post (terrain_shape.gd:403, 292-296); neither is indexed (waters are:
  `_waters_near`, estate_layout.gd:178-189, and the per-run filter, terrain_shape.gd:390). Measured:
  22 pads 73.5 ms/cell; +40 pads 220 ms; +120 pads 412 ms (~3 ms per pad per cell). +40 small waters
  far away: 94.7 ms (+21 ms). A 5 km island with ~40 settlements and ~40 flat places needs ~80-100 pads:
  ~300-350 ms a cell unless pads get a spatial index.
- Streaming step: a cell bakes in ~9 steps of 8 rows (terrain_builder.gd:50); today ~8 ms a step, over
  the 3 ms budget already (one item always runs). At 100 pads ~35-40 ms a step: a dropped frame or two
  per step while driving.
- `validate` is O(footprints^2) plus props x `solid_footprints()` rebuilt per call (estate_layout.gd:
  313-340, 360-377); `LayoutKit.free_for_prop` scans every prop (layout_kit.gd:18-20) and
  `WorldMap._on_road` scans every road (world_map.gd:325-329, game code).
- `GroundBuilder.build` grows with road length (~0.2 s per km today) and is always loaded.

### 3.3 Estimate for 5120 m (20 x 20 = 400 cells, x2.8; land ~18 km2, x3)
- Concept ways: Route 1 14.3 km, Route 2 4.8 km, 30 roads 30.8 km, 19 tracks 6.9 km, extra 2.1 km =
  ~59 km outside towns (today 28 km in total). Town and city streets come on top: guess 30-50 km, so
  ~90-110 km of road, several thousand legs once curves are bent into 6-15 m pieces.
- Base grid: 161 x 161 posts at 32 m (x2.75): `shape` ~0.8-1.2 s with the concept's extra shapes.
- Bake all cells: 400 x 75 ms = 30 s at today's pad count; ~120 s at 100 unindexed pads. GroundCache's
  ring of 22 x 22 + border = 529 tiles: ~40 s (today's pads).
- Cold start without a cache: ground ~18-22 s, plus baking the ~280 land cells the roads cross
  (~21 s at today's pads, far more with 100), plus `validate` several seconds (quadratic growth):
  **~45-60 s**, more with unindexed pads. Not shippable.
- With GroundCache: first run ~60 s (bake every tile + build + save), later loads ~0.5-1 s. The path
  must be `user://` in an export (res:// is read-only), so the first launch pays it once; or ship the
  files. `key_of` hashes `res://addons/engine/world/*.gd` (ground_cache.gd:45-47): in an export that
  lists `.gdc` or nothing, the key would no longer see engine changes (only `VERSION`, ground_cache.gd:11, guards it).
- `LaneGraph.from_layout` ~0.2-0.3 s (~4000 lanes); `WorldCells.index` ~0.25 s+.

### 3.4 Memory
- Terrain tiles: 65 x 65 floats = 16.9 KB each (measured 2.3 MB for 144). 400 tiles = 6.8 MB,
  529 = 8.9 MB. Never evicted (`_tiles`, terrain_shape.gd:64), which is fine at this size.
- Base grids: 2 x 161^2 floats = 0.2 MB.
- Ground node: static memory rose 47 -> 107 MB building today's ground (28 km; headless, so GPU
  buffers are not counted). ~100 km of road: ~200-250 MB always resident, plus colliders. This is the
  strongest case for streaming the ground per cell.
- GroundCache files: ~20-25 MB scene + ~9 MB tiles (scaled from 6.6 + 3.8 MB).

### 3.5 Other limits found
- Float precision is fine at 5 km.
- GroundDetail builds 64 chunks for every cell, sea included (ground_detail.gd:34-44, world_cells.gd:
  39-41): ~120 sea cells of wasted streaming work.
- `layer` is lane-only: TerrainShape grades and blends a layer 1 or -1 road with the ground and with
  crossing roads like any other (terrain_shape.gd:151-203, 499-519), so a flyover or underpass cannot
  be drawn today even though LaneGraph keeps it apart.

## 4. LaneGraph limits for the island's traffic
- **Junction angle:** any angle works, but below ~20.5 degrees (`MIN_CROSSING_SINE` 0.35) pull-back is
  computed as if 20.5 degrees. Pull-back for an 8 m road (offset 2) crossing an 8 m road: 5 m at 90
  degrees, 9.1 m at 45, ~19.7 m at 20 or less. For 10 m highways at 45 degrees: ~11 m each end.
- **Minimum leg between two junctions:** the pull-backs must fit in `MAX_PULL_SHARE` 0.8 of the piece,
  else they are scaled down and lanes poke into the crossing road: ~12.5 m between two square crossings
  of 8 m roads, ~27 m between two 45 degree crossings of 10 m roads, ~50 m for acute (< 20 degree) ones.
- **Bends:** a chain counts as one road only if each joint turns under 50 degrees and no third road
  touches the joint (lane_graph.gd:137, 146-171). WorldMap.bend's 15 degrees and 6 m legs
  (world_map.gd:47-48) are well inside. A side road joining exactly at a bend joint turns that joint
  into a junction (traffic slows to 4 m/s and takes the junction lock).
- **Near-end junctions are lost:** a road end touching another road within 1 % of that road's length
  from its end is not cut (`t > 0.01 and t < 0.99`, lane_graph.gd:99, 104). On a 1 km leg a side road
  joining within 10 m of the end gets no junction. Keep junctions at leg ends or legs short.
- **U-turns** sharper than 120 degrees at a junction are never linked (lane_graph.gd:212); a lane with no
  onward link turns round into its twin (218-235).
- **Lanes:** one per direction; no dual carriageway except as two one-way roads, no lane speed limit.
  Traffic cruises at 9 m/s (traffic_brain.gd:6): slow for 5 km highways unless the game raises `cruise`.
- **Grading joins:** road ends must lie within 1.5 m + half width of the other road to share its level
  (terrain_shape.gd:29, 553-568); otherwise a junction can step.
- **Junction lock** holds one car per junction (junction_locks.gd:3-4): dense organic towns with many
  close junctions will queue.

## 5. Engine requests, by weight for the rebuild
1. Stream GroundBuilder per cell (or per SlabBatch chunk) instead of one always-loaded node; or at least
   make GroundCache the default path. Start-up and resident memory both depend on it.
2. Index pads (as waters are) in `_pad_at`, `_ground` and WaterBuilder `_pad_under`; ideally let
   ROWS_PER_STEP adapt to measured cost (already asked in plan 19).
3. Decks over dry ground and sea: a road span held at a level (viaduct, trestle, causeway) that grading,
   height_at, LaneGraph and a deck builder honour.
4. Sloped waters: a level per point for rivers that fall.
5. Rails: grade them, bridge them over waters, fix flat axis-aligned rails on terrain.
6. Tunnels: terrain holes in mesh and collider along a polygon, tunnel shell, `layer` -1 kept out of grading.
7. `validate` / `is_point_free` with a spatial index for footprints and props.
8. Rotated pads, forests and fields (polygon or rect + angle); GroundDetail skipping sea cells.
9. Multi-polygon coast is game code (IslandTerrain), not an engine request.

## 6. Probe
`/tmp/v5probe/probe.gd`, `probe2.gd`, `probe3.gd` (not committed): build `District.layout()`, time
`IslandTerrain.shape`, `grade`, every cell's `tile()`, `TerrainBuilder.chunk`, `GroundBuilder.build`,
`WorldBuilder.build_streamed`, GroundCache build/load, LaneGraph, WalkGraph, `build_cell`, and bake
cost with extra pads and waters. Run with
`godot --headless --path <worktree> -s /tmp/v5probe/probe.gd`.
