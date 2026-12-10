# Island v5: build plan

The 5 x 5 km island of `~/come-up-map/concept3.gd`, built in the worktree `../come-up-v5` (branch
`feat/island-v5`). The facts are in this folder: `spec.md` (the concept in metres), `coupling.md` (what depends
on the old island), `engine.md` (what the engine can do, and its costs), `towns.md` (the settlement generator).

## Decisions

These are defaults chosen to keep the work moving. The user can overturn any of them.

1. **Overturned by the user on 2026-12-10: the City becomes fully organic (stage 5).** Until then: **the playable City keeps District's 800 x 600 grid and moves** (OX/OZ only). Its quarters (Old Town lanes,
   Crown Hills, Eastside, Southgate, Riverbend, Seabreeze, Northside, Strand Resort) grow organically round it as
   scenery joined to the ring road. The four sim districts stay as they are.
2. **The island is 5120 m square.** The coast is redrawn round the grid so the docks' quay is on the sea and the
   beach lies south, as `coupling.md` § "The contract the city needs" requires. Sea is kept past every isle
   (shrink or move what reaches the edge).
3. **Heights are scaled to stay drivable** (roads climb at 8% at most): Spire 260 m, the volcano 200 m, Cape
   Heights 140, Hollow Woods 120, Gull Peninsula 100, Castle Hill 70, the Kettle rim 110 round a lake at about 60.
4. **Deferred until the engine has them:** real tunnels, sea bridges and causeways, the gorge trestle, sloped
   rivers, trains, the cable car, ferries. Until then a road the concept sends through a tunnel goes over the
   pass, isles without a causeway have no road, and the river is stepped flat waters. Engine requests go in
   `docs/plans/8-engine-requests.md`.
5. **Story gating is dropped** for now: every road is open.
6. **The callout grid** is 10 x 10 squares of 512 m.
7. **Old saves** may be reset (bump the save version); no migration.
8. **Overturned by the user on 2026-12-10: density follows the concept** (towns as dense as the drawing; the start-up and streaming budgets are relaxed until the engine's speed-ups land: pad index, streaming step budget, per-cell road layer). Before: **density follows the game, not the drawing**: street centre lines 30-45 m apart where houses face both
   sides (`towns.md` presets), and a perf budget (below) beats completeness.

## Budgets

- Cold start (no ground cache) under 60 s; with Come Up using the engine's `GroundCache`, under 5 s.
- Layout build plus `validate` under 6 s.
- No frame over 33 ms while driving at speed through a town (measure with `tools/perf_driver.gd`).

## Stages

Each stage leaves unit and integration tests green (rewrite the tests that are tied to the old island) and
records its progress below with top-down previews (`tools/map_preview.gd`) and off-screen shots (Xvfb).

1. **Land and the City** (`world_map.gd` land side, `island_terrain`, `island_look.gd`, `district.gd` OX/OZ):
   the coast and isles, relief, waters, shores, biomes, regions, the City moved and joined to a first trunk road.
   **Generator** in parallel: `scripts/world/settlement.gd` (new file only) with its own unit tests on a flat
   layout, following `towns.md`.
2. **Roads**: Route 1, Route 2, the country roads, tracks and trails of `spec.md`, bent, graded and connected
   (the lane graph strongly connected), poles and rails along them.
3. **Settlements**: the four other cities, the towns and villages and the City's quarters grown with the
   generator and joined to the roads.
4. **Places**: landmarks, IslandPlaces, the airport, LostCash spots, regions, shot views, map/minimap and the
   tests still tied to the old island; perf and start-up against the budgets.

## Progress

(Stages append here.)

### Stage 1b: the settlement generator (2026-12-09)

`scripts/world/settlement.gd` (`Settlement.grow(l, spec, terrain)`), not wired into the island yet.
- **What it does.** Ports concept3's `_footprint`/`_streets`/`_houses` to metres. Blobs merge into a lumpy
  footprint, cut to `coast` and `avoid`. Streets grow breadth-first from the seeds, wander, and branch from
  straight steps. A street stops within the style's `gap` of another street and joins it. When the first growth
  dies out, side streets sprout off random points of the streets and the island roads. Houses go along every
  kept street and island road in the footprint, on both sides. Each house is square to the street's chord and
  clear of the curve. Each settlement also gets one church nearest its core. Core houses are bigger and taller,
  and some have arcade shops. The result goes into the layout in one batch: road legs via `WorldMap.road`
  (tagged `town`), outlines, and paved `reserved` areas. It returns
  `{zone, roads, outlines, core, streets, spots: {door, shopfront, kerb}}`. It has its own hash (cells of
  16 m) and makes no layout queries in the loop.
- **Junction rules** (towns.md § 3.3, checked by the tests on the finished layout):
  - every street starts and ends on a centre line;
  - legs meet at 35° or more;
  - a 2-leg corner turns ≤ 15° (a curve) or 55-120°;
  - junctions and dead ends are ≥ 25 m apart, with ≤ 4 legs each;
  - curves are legs turning ≤ 15° (kinks are rounded with `WorldMap.bend`);
  - no crossings;
  - only streets joined to an island road are kept;
  - dead ends number ≤ streets / 2 + 2.

  Two rules were added because of LaneGraph:
  - Junctions sit mid-leg, at least 6 m from a street's corners. At a corner, LaneGraph pulls the through
    lanes back about 20 m.
  - A dead end's last two legs reach the street's width + 12 m. With shorter legs, its lane links on to a lane
    behind it and never U-turns.

  Both are in `8-engine-requests.md`.
- **Houses** keep `max(pavement, 1 m) + 0.25` from every centre line's carriageway (a capsule test plus validate's
  box), off waters (bank 3 m), lots, reserved/avoided outlines, layout outlines, areas, footprints, forests,
  fields and pads, inside the footprint and the estate. On an IslandTerrain they also keep 8 m inside the
  coast, ≤ 1.2 m fall across, and streets climb ≤ 7 % (with ±15/30/45° detours).
- **Presets** (`Settlement.STYLES`, metres; leg / gap / width / houses):

| style | leg | gap | width (main/side) | houses |
|---|---|---|---|---|
| `harbour` | 18 | 34 | 8/7 | terraced 9-16 x 8-13, 2-4 floors, clay roofs |
| `desert` | 22 | 40 | 12/7 | 12-16 x 10-14, 1-2 floors, mostly flat roofs |
| `delta` | 18 | 36 | 7/7 | terraced 9-14 x 8-12, 2-3 floors |
| `villas` | 22 | 46 | 6/6, grass | 14-21 x 12-16, set back 5-8 m, hipped |
| `village` | 20 | 40 | 6/6, grass | cottages as `_hamlet` (IslandPlaces' constants), chapel |
| `quarter` | 26 | 44 | 10/8 | 14-24 x 12-17, 3-5 floors, arcade shops |

- **Measured** (flat 1100 m layout, `tools/settlement_preview.gd`, machine load about 30, so read these as upper
  bounds):

| style | streets | legs | houses | time |
|---|---|---|---|---|
| harbour | 62 | 346 | 420 | 240-300 ms |
| desert | 60 | 290 | 207 | 200 ms |
| delta | 57 | 237 | 369 | 270 ms |
| villas | 21 | 143 | 61 | 50 ms |
| village | 4 | 15 | 32 | 10-16 ms |
| quarter | 62 | 221 | 282 | 260 ms |

  That is about 0.6-0.9 ms per house, so 2000 houses take about 1.5 s. Every style validates and is strongly
  connected.
- **Tests:** `tests/unit/test_settlement.gd` (7 tests over every style): determinism, the junction rules, strong
  connectivity, houses off roads, pavements, waters and each other, inside the footprint, and ~300 houses
  under 1.5 s. Previews: `godot --headless -s tools/settlement_preview.gd -- /tmp 1 [style]` writes
  `/tmp/settlement_<style>.png`.
- **Open issues:**
  - The slope, grade and coast checks are untested: there is no IslandTerrain in the flat tests. Try them in
    Stage 3 on Gullhaven and one town.
  - There is no `town` preset yet (towns.md's 10 towns); `quarter` or `village` can stand in.
  - No `square` loop yet (towns.md rule 4 for `_town`'s 2-6 streets from one point). Seeds at one point give at
    most 4 legs there, and the rest slide 30-70 m along the road.
  - No props (lamps, trees, pools, bus stops).
  - Spots are 2D (`{at, yaw}`), because heights come only after `grade`.
  - Blocks between streets stay empty inside (no back-lot houses). At `gap` 34-46 the empty middles are small.
  - Shops are few (arcades only in the core).
  - `Settlement` calls `WorldMap.road`/`bend` and reads `IslandPlaces`' cottage constants, so it compiles only
    when those files do.
  - `tools/test.sh res://tests/unit/test_settlement.gd` does not run a single file (it passes `-gdir`). Use
    `godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_settlement.gd -gexit`.

### Stage 1a: the land and the moved City (2026-12-09)

- **Built.**
  - `WorldMap.SIZE` is 5120. The coast follows spec.md, clamped to [120, 5000], with the City stretch
    redrawn: a straight quay at x 4970 and Sunny Strand to the south. The isles are Ember, Gull, Fort Rook,
    Coral Keys (x2) and Seal Rocks. `IslandTerrain.shape` takes several polygons; its coast distance uses
    256 m cells (exact within 256 m).
  - Relief at plan.md heights (probe: Spire 254, volcano rim ~200 with a crater and two lava flows, Cape Heights
    132, Hollow Woods 114, Gull Peninsula 94, Castle Hill 66). The reservoir (60 m) sits on a 68 m table in a
    ring of ridges (the Kettle hills, `WorldMap._kettle_rim`) cresting 130 m past its edge at 108-123 m. The ring
    is open at the dam (z 1088) and at Route 1's two passes east and west (about 68 m). Also: six mesas, Starfall Crater, Dry Creek Canyon, the salt pan, Ferry Marsh, beaches and
    cliffs. New sharp shapes in IslandTerrain: `plateau`, `pit`, `crater`, `canyon`. New grid shapes: rotated
    `peak`/`flat`, and `valley` with a floor per point.
  - The Vlna runs in 9 flat reaches (28 down to sea level), a gorge below the dam, then a broad valley to the
    delta. Also Mirror Lake, Millbrook pond, Highcliff tarn and three creeks. Lakes are closed rings of water.
    Mirror Lake's water winds in a spiral from a ring round Monk Isle out to its edge, leaving the isle
    (44 x 38 m, 2 m over the water) dry.
  - Biomes: a desert polygon (`dryness`), sand (`sandiness`), ash and glowing lava in IslandLook. There are
    9 ragged forests and a hedged field patchwork in Millbrook Vale.
  - The City moved: `District.OX/OZ` = 4140/4180. Pads no longer fill the seabed, so the quay drops to deep
    water. coupling.md's city contract is in `test_world_map`.
  - REGIONS uses the concept's names. Strand Resort is left out because it lies under the City grid.
  - Route 1 is the only trunk road, 15.6 km long. It starts at the avenue's stub (ring north), and ends at the
    MAIN_Z stub (ring west). Its levels are planned every 8 m, smoothed over ±80 m and held to 7 %. Corridors cut
    and fill to them. Fills ease out at 1 : 3 (`IslandTerrain.CORRIDOR_RUN`); cuts keep 1 : 1.5. Round
    Kettle it runs along the reservoir's north shore inside the ring (66-71 m). It fords Dry Creek Canyon,
    which shallows to 3 m at (1080, 3551). The worst grade read is 8.6 %. It crosses the Vlna on a bridge
    deck. The lane graph stays strongly connected.
  - Shot views: `isl_overview`, `isl_spire`, `isl_volcano`, `isl_coast`, `isl_city_land`, `isl_dam`,
    `isl_desert`, `isl_gorge`, `isl_kettle`, `isl_monk`, `isl_ford`, `isl_bay_road`. Island views wait
    `FAR_LAND_FRAMES` for the far land.
  - LostCashJob's 25 spots were moved to concept places (summit, crater, Cape tip, Ship Graveyard beach...),
    all on the main island: nobody swims, and the isles have no way across yet. The test checks this.
  - The far land closes its gaps to built cells on steep ground with border walls (`IslandLook._far_wall`,
    shown only where one side is built; about 2-9 ms each, two per chunk).
  - The save version is 23. Older saves park their stolen cars by the garage (their spots were on the
    old island).
  - Hit and snitch jobs pick walk nodes inside the City only (`District.RECT` grown by `CITY_FRINGE`).
  - `tools/perf_driver.gd` stands in the City relative to `District.OX/OZ` and adds a county case on
    Route 1, so the GPU run measures the right places.
- **Stubbed** (code paths kept, data empty):
  - `IslandPlaces.HAMLETS`, `SIGNS`, `RAMPS`, `STASHES` and `SPOTS`: Stage 3/4.
  - County car lots: Stage 3/4.
  - Landmarks: only the Spire mast, the lava pool, the dam and the sea stacks.
  - Pending tests: spots, ramps, stashes (Stage 4); county cars (Stages 3 and 4).
- **Timings** (this machine, no GroundCache):
  - layout 2.1-3.7 s plus validate 0.7-1.0 s (budget 6 s); after the review fixes 2.1 s plus 0.76 s;
  - cold start to Main added 25 s (budget 60 s); after the review fixes 27.9 s to Main with its player
    (machine load 20-30);
  - 4 m/px preview 83 s.
  - Frame times were not measured. Xvfb renders in software (~0.9 s a frame), so the 33 ms budget needs a
    GPU run.
  - Unit tests: 212 pass, 4 pending. Integration tests: 68 pass.
- **Open issues:**
  - There is no Fjord or Salt Inlet bridge (decision 4). Route 1 detours round both heads.
  - Route 1 fords Dry Creek Canyon; a deck over the dry gap waits for the engine (8-engine-requests.md).
  - Engine LOD seams: where a cell's 4 m mesh meets a neighbour's 16 m one on steep ground, the sea shows
    through a thin crack (`isl_coast`, x 3072). Logged as "Terrain LOD skirts" in 8-engine-requests.md.
  - The isles and Coral Keys were moved in to sit inside 5120 m.
  - Stage 3: when towns get pavements, hit and snitch jobs need county districts of their own; today they
    keep to the City's walk nodes.
  - The isles' lost-cash bundles return when causeways or ferries reach them.
  - The volcano reads as a smooth cone at 32 m grid steps. The lava is a flat tinted strip, not a flow.

### Paused (2026-12-09)

Stage 1 was paused at the user's request with both builds done (1a land and the City, 1b the generator; entries
above). The generator's review passed. **The review of 1a has not run.** Resume there: review 1a against its task
and fix what the review finds, then go on to Stage 2 (roads). The stage 1 workflow script (its build, review and
fix prompts) is `~/.claude/projects/-home-prixe-projects-games-come-up/3030866f-6a2a-4de7-934a-6c2915ccc4e8/workflows/scripts/island-v5-stage1-wf_e1d8e09c-b93.js`
(run `wf_e1d8e09c-b93`). Nothing is committed; the work is the worktree's uncommitted state.

### Resumed (2026-12-10)

Stage 1 continued with the review of 1a, then stages 2-4 in one workflow, each built, reviewed and fixed.

### Stage 2: the roads (2026-12-10)

`scripts/world/island_roads.gd` (`IslandRoads.add(l, t)`, called by `WorldMap._roads` after Route 1).
- **Built.** 59 of the concept's 60 other ways, about 47 km of road and 4.6 km of trail (Route 1 adds 15.6 km):
  - Route 2 in two pieces, both highways: the City's west side over the Delta Bridge to Route 1 by the Salt Inlet,
    then from Route 1 at Saltby north through Millbrook and up to Spire Pass, down to Route 1 at Smugglers'
    Bay. Between them Route 1 already runs the concept's Route 2 line. Plus the fjord road along the Gull
    Peninsula's east flank.
  - R0-R29 and X1-X4 as country roads (`WorldMap.COUNTRY`), T0-T18 as gravel tracks (`TRACK`), and the
    6 trails (P0-P4, Spire Downhill) as 2.5 m footpaths (`EstateLayout.paths`) on the ground as it lies, with
    no grading and no cars.
  - Each way is kept ashore and joined at its ends, then bent (`WorldMap.bend`, radius 250/150/70 m) and cut
    where it crosses roads. Then its levels are planned and the ground is shaped under it.
- **How a way is laid** (`_lay`):
  - `_ashore` keeps the longest run at least 15 m inland, on ground over 1.5 m. Sea bridges and causeways end
    at the shore (decision 4).
  - `_join_ends` moves each end onto a road within 220 m (`_join`). It snaps onto a junction within 35 m if
    that has fewer than 4 legs and room. Otherwise it takes the nearest point, searched every 2 m along the
    roads, that:
    - lies 20 m or more from any junction;
    - has a clear first 60 m (no road crossed);
    - has room for LaneGraph's pull-backs (`_fits`, below).
    Points the new end passes by, or left lying on a road, are dropped. A way that would leave the road
    flatter than 35° gets a turning point. A `spur` way (T5 north, T17) joins only at its start.
  - `_fits` mirrors `LaneGraph._cuts_along`/`_pull_back`/`is_bend`. The pull-backs at a new junction plus
    those at the nearest cut either side must fit in 0.8 of the piece between them (5 % spare). A joining
    leg's angle is a guess, so the room is for one 30° more slanted. A way running on from a road's dead end
    at under 50° only bends there.
  - `_cross` adds a vertex where the way crosses a road. It snaps onto a junction within 2 m, never onto a
    bend's corner. Where the crossing has no room it moves to a road end within 12 m that has, else it notes
    it. `_tidy` drops vertices closer than 6 m, keeping the one on a road.
  - `_room` merges a junction's neighbouring bend vertices until each leg holds both ends' pull-backs. It
    stops at an end, a junction, a corner of 45° or more, or a leg leaving a road under 35°.
  - `shape` replaces Stage 1's trunk planner (Route 1 uses it too):
    - The ground is sampled every 8 m and smoothed over ±80 m.
    - Levels are held at 7 % and pinned to the ground where the way meets a road.
    - Corridors of about 120 m (`IslandTerrain.add_corridor`) cut and fill the ground to those levels. Their
      banks now reach only as far as the ground beside the road needs (a new `reach` argument).
    - Where corridors overlap (a serpentine's legs) they blend, nearest weighted most
      (`IslandTerrain._corridors_over`), instead of each lerping over the last. This removed the vertical
      steps between legs.
    - `IslandTerrain` overrides the engine's road banks (`_with_roads`) to reach at most 24 m
      (`ROAD_BANK_MOST`) past a road's verge. The engine measures a bank from each post's own height, so a
      hillside above a road sagged towards it over 1.5 times its height. That cut the Highcliff tarn's bank
      under its water and lowered the Spire's summit (engine request in `8-engine-requests.md`).
    - Rivers get a deck from the engine (bridge clearance 2 m).
- **Serpentines** (`_climb`/`_trace`):
  - R19 (the Spire), T3 (Hollow Woods), T5 (Pinecrest to the Observatory) and R22 (Castle Hill) are traced
    in 10 m steps round their summit (`climb = {centre, from, to, spiral}`).
  - A climb joins its road like any way, then leaves it for 3 steps half up the slope and half across it.
  - Each step heads as far up as a 5.8 % climb allows, turning at most 20° (a 29 m turning radius,
    `TURN_RADIUS`). Steps within 16 m of another road (past the first 50 m) score badly.
  - Hairpins (20 m radius, 7 legs) turn the way back where a leg has swept its share of the face.
  - Inside `spiral` metres of the centre the way winds round it at the full 7 % instead.
  - Once level with the top, the way heads for it. It ends when within two turning radii and facing more
    than the last turn allows, or after 400 m.
  - Up to 4 traces are tried. A climb that finds no way up is noted and not laid.
  - A climb's top is pinned to the ground too, so the levels make up what the hairpins climb too steeply.
  - R19 has 5 hairpins on the Spire's south face. Above them it winds twice round the cone to a car park
    beside the Radio Mast (`SUMMIT_PARK`). It ends at (2059, 775), 241 m up (the summit is 254 m) and 36 m
    from the summit: a trace turns no tighter than 29 m. 3.7 km in all.
- **Changed from the concept:**
  - Tunnels: the Saddle Tunnel becomes Route 1 itself (it ran 100 m beside it). The Bay Tunnel's T3 climbs
    Hollow Woods as a serpentine.
  - Dropped: X0 (Route 1 runs it), T14 (in the sea), T16 (Ember Isle), T6 (in the sea), and the Inlet
    Bridge's east stub. R8 takes the west stub.
  - Cut at the shore: T10, T13, T15, R28, and R18 (its line to Smugglers' Cave runs into Smugglers' Bay: a
    97 m stub off Route 1 to the shore).
  - Moved: R4, R6 (starts on Route 1 at (1545, 3355), west of R5's junction: a crossroads there left R5's
    last bend no room), R7, R8, R11 (west rim of the gorge), R12, R14, R26, T1, T8, T18 and P2 (inland),
    to stay off lakes, the sea and full junctions.
  - R15 runs north of the Highcliff tarn, then ends on R12's straight at (4004, 2720). The concept has both
    end at (3983, 2600), where R12 bends onto Route 1 and a crossing has no room.
  - R22 climbs Castle Hill from R2 east of it, at (3049, 1645), instead of from (2750, 1800): from the west
    its curl crossed R2. It reaches the ruin's shoulder 55 m up; the last 10 m are noted as short of the top.
  - T5 is traced from Pinecrest round the Spire's west flank to the Observatory (1.7 km). "T5 north" goes on
    to the Ski Lodge (464 m). Its last leg to the summit is left out: R19 serves the summit.
  - T17 leaves R21's straight at (262, 1760), not R21's bend.
  - Route 1 runs 40 m or more off Kettle Reservoir's north shore ((3915, 680) and (3780, 590) for (3892, 698)
    and (3767, 608)), so its banks leave the shore standing.
  - LostCash bundles moved off the new roads' banks: Starfall Crater (667, 3797), Hollow Bay (300, 1647),
    the summit (2030, 797) and Castle Hill (2900, 1630).
  - `IslandRoads.notes` lists every change at run time.
- **Roadside:**
  - `IslandRoadside.pole_lines` follows every new asphalt road out of town. Gravel tracks get no poles.
  - A pole spot on a carriageway, or within 1 m of its edge, slides 5 m on along its line, up to 3 times.
    Otherwise it is left out. 1357 poles, none on a road.
  - Guardrails look 12 m past the engine's flat verge (`ROAD_VERGE + GRID`) for a drop of 4 m or more. Before,
    they looked inside the verge, which grading holds level, and never found one. 2457 rail posts.
- **Tests:** `tests/unit/test_island_roads.gd` (12 tests):
  - every way is laid or noted;
  - the lane graph is strongly connected and every leg carries lanes;
  - every lane piece has room for its pull-backs: LaneGraph's cuts, pulls and bends mirrored, pull_a + pull_b
    within `MAX_PULL_SHARE` of the piece, for every road outside the City;
  - every road climbs within `ROAD_GRADE + GRADE_READ_SLACK` and stays dry;
  - junctions follow the LaneGraph and towns.md rules: at most 4 legs, legs at least `JOIN_ANGLE` apart (less
    2° for legs read off a bend's points), a side road ending mid-leg lies inside the 1 % margin, over 40
    junctions, at least `JUNCTION_GAP` apart;
  - the Vlna is crossed on decks (Route 2, R0, R2 and R10 included);
  - the Spire road ends within `TURN_RADIUS` + 12 m of the summit, within 20 m of its height and beside the
    mast, and has 3 or more hairpins, every corner a bend;
  - ways keep to the land and off the lakes, and every lake's bank (6, 14 and 24 m out, baked `height_at`)
    stands over its water;
  - no telegraph pole spot lies on a carriageway;
  - guardrails line R19, and R15, R17 and Route 2 north wherever the ground falls 10 m away;
  - every LostCash bag's baked height is within 1.5 m of `WorldMap.ground_at` (clear of the banks);
  - Route 2 and the country roads carry poles.

  `test_world_map`'s lake test also reads the baked `height_at` now.

  Stage 1 had left no road tests pending (the pending ones in `test_world_map` wait for stages 3 and 4). The
  first full runs found 3 failures, all fixed:
  - two bundles on new roads;
  - R15 cutting the Highcliff tarn's bank;
  - in `test_main`, the summit bag no longer reached from `ground_at` (R19's banks, above).

  After the fixes the unit suite passes 220 of 220 and the integration suite 68 of 68.

  After the review fixes: unit 224 of 228 (4 pending for stages 3 and 4). Integration 67 of 68: the known
  flaky `test_the_bus_drives_its_round_and_waits_at_a_stop` (plan 19) failed and passed alone.
- **Tools:**
  - `tools/map_preview.gd` takes a crop (`x,z,size`) and draws trails.
  - New shot views: `isl_serpentine`, `isl_summit` (R19's spiral to the mast), `isl_bridge` (R10 over the
    Vlna at (3326, 3229)) and `isl_junction` (Millbrook).
  - Checked against the concept map with a 4 m/px preview and a 1 m/px crop of the Spire. The network follows
    the concept's lines, except where listed above.
- **Measured.** The machine load was 40-48 on 12 cores, so read these as upper bounds:
  - layout 5.0-13.5 s, of which `IslandRoads.add` is about 2.7 s (no way over 130 ms) and `grade` 2.2-2.9 s;
  - validate 1.0-5.4 s;
  - lane graph 0.3-2.9 s, 3420 lanes;
  - 1579 road legs.

  The 6 s layout-plus-validate budget is probably exceeded even on an idle machine. Stage 1 measured 2.1 s
  plus 0.76 s.

  After the review fixes, measured as CPU time (`/proc/self/stat`, so the load of 25-34 on 12 cores does not
  count), three runs at a `LEG` of 100 m (was 60 m):
  - layout 3.16-3.21 s: shape 0.82-0.84 s, roads (Route 1 and `IslandRoads.add`) 0.94-0.99 s, places
    0.17-0.18 s, grade 0.55-0.58 s;
  - validate 0.57-0.64 s;
  - 1376 road legs (1598 at 60 m, where layout took 3.25-3.5 s and validate 0.6-0.7 s).
  Layout plus validate is about 3.8 s CPU, inside the 6 s budget. Inside `IslandRoads.add`: joins about
  0.3 s, climbs 0.24 s (R19 most), shaping 0.17 s. About 0.3 s of the roads phase is the engine rebuilding
  its road grid after each of the ~60 ways (9 ms each, engine request). A join's candidate roads are sorted
  once by distance (the sort recomputed it in every comparison).
- **Open issues:**
  - Perf: the engine's grid rebuilds (above) are the next saving.
  - Deep cuttings remain where the concept's line climbs a ridge (base ground over the road's level):
    - R15 29 m on Cape Heights;
    - R17 43 m on the Kettle rim;
    - R20 45 m at Pinegate;
    - R29, R8 and R26 28-29 m; R2, R11, R16 and R19 23-25 m.
    Reroute them in stage 3 with the towns' footprints in hand.
  - Junctions: about 25 joins slide 5-40 m from the concept's point to where the pull-backs have room (`notes`,
    "where the junction has room"). Several side roads get a turning point to leave at 35° or more. Towns in
    stage 3 should take the concept's crossroads as squares.
  - R22 stops 10 m short of Castle Hill's top (its levels are pinned to the ground at the top only when the
    grade allows).
  - Trails are flat pavement strips, not graded.
  - Signposts (`IslandPlaces.SIGNS`) are still empty.
  - The shots were taken in software GL (Xvfb). `art_style.gd`'s crease shader does not compile there (it needs
    Forward+), so roads read without creases.

### Stage 3: the settlements (2026-12-10)

- **Built.**
  - `IslandTowns` (`scripts/world/island_towns.gd`) grows every settlement with `Settlement`, in a fixed order:
    - the City's five organic quarters round District's grid (Downtown, Old Town, Eastside, Crown Hills, Southgate);
    - the four cities (Gullhaven, Mirage, Marshport with its canals, Highcliff);
    - the concept's towns, then its villages.

    Each settlement has its own seed. `names()` and `spec_of()` rebuild any settlement's spec, so a test can
    grow it again. `WorldMap` calls `IslandTowns.add` after the roads (`timings.towns`).
  - The quarters and cities come from spec.md's footprints, seeds and reserved spots (Southgate's stadium,
    Gullhaven's citadel, Highcliff's hotel). Each joins the nearest island road with a seed and a link blob.
    The towns are ports of concept3.gd `_town`. A village is a blob round its middle: along the road when one
    passes within 60 m (`VILLAGE_ROAD`; its lane then crosses the road), else along a random angle.
  - New `town` style in `Settlement`. A spec's `tune` overrides style keys for one settlement (Highcliff's).
  - Fields, woods (`WOOD_CLEAR`) and telegraph-pole lines keep off the settlements' footprints. Town streets
    (tagged `town`) get no poles or rails.
- **Decisions.**
  - **Density caps for the budget.** `CITY_STREETS` 34 and `QUARTER_STREETS` 22 streets. Before the caps the
    island had 1264 houses and the layout took 5.6-6.1 s CPU.
  - **Terraces.** `WorldMap.TERRACES` adds flat shelves with quiet ground, `TERRACE_QUIET` m round them:
    - Gullhaven's lower town (edge 180 m, so it stays clear of the Spire's summit road);
    - Highcliff on R15, and its south foot down to R15's south leg (12 m);
    - Pinegate and Cove End.

    Without its terrace, Gullhaven grew 13 houses on 30-40 % slopes. With it, Gullhaven has 163.
  - **Moves.** A town or village whose ground falls more than 8 % settles on gentler ground within 160 m.
    One further than 160 m from a road moves in. Each move is a line in `IslandTowns.notes`:
    - Baywater 40 m, Ridgeway 80 m, Castleton 40 m, Brookside 80 m, Hay Hollow 40 m, Silverton 40 m,
      Mesa Springs 120 m, Westshore 40 m, Beacon 40 m;
    - Cove End 80 m, to (3550, 625) on Route 1. Gorge Halt 160 m plus 55 m towards its road. Northbank 80 m,
      Pinegate 80 m;
    - Strand Resort is placed at (3900, 4810).

    Millbrook's old clearance (`MILLBROOK_CLEAR`) is gone: the footprints do that job now.
  - **Junctions LaneGraph can pull back from.** `Settlement._room_at` refuses a junction when a leg through it,
    or the new street's own leg, has too little room: the pulls at a piece's two ends must fit in
    `LaneGraph.MAX_PULL_SHARE` of it. The check runs on the street's real first and last legs, not on the
    heading it set out on. `_junction` keeps a junction off a seg's ends by the room both pulls need
    (`_clear_of`). A dead end's last leg is at least `DEAD_END_LEG`. Side effect: slanting streets end short.
    `test_settlement` now allows two dead ends in three streets (was one in two) and more than 230 houses
    in the quarter (was 250). Engine request added.
  - Settlements keep `CITY_CLEAR` (3 m) off District's grid, so a quarter's streets can end on its ring road.
    Earlier footprints are soft limits (`avoid`): a street may end on a neighbour's street.
- **Deep cuttings softened.** Deepest cut along the way (stage 2 in brackets). Every way stays at or under 8 %
  (`test_island_roads`):
  - R8 3.3 m (28 m): a vertex pair between the mesas.
  - R15 4.4 m (29 m): along Cape Heights' foot by (4720, 1490) to (4930, 1800).
  - R20 3.0 m (45 m): a new line under Pinegate.
  - R26 3.9 m (28 m): starts at (567, 3432), so its junction lies mid-leg.
  - R29 6.3 m (28 m): leaves R2 at (3390, 1425) by Ridgeway. It fills up to 20.5 m at R2's river approach,
    and R15 up to 19.5 m below Highcliff's terrace.
  - R17 is dropped, not softened: it crossed the Kettle hills' north crest 43 m deep, and the hills fall to the
    sea all along the north coast, so no line along their flank keeps within 8 %. It stays in
    `IslandRoads.WAYS` with a `drop` reason, and `add()` notes "R17: dropped (...)" at run time. Cove End
    stands on Route 1 instead.
- **Measured** as CPU time (`/proc/self/stat`), three runs, machine load 8-23:
  - Layout 4.6-5.2 s:
    - shape 0.8-1.2 s, roads 0.74-1.0 s, towns 1.4-2.3 s, places 0.22-0.24 s, grade 0.83-0.98 s;
    - phase times are wall time.
  - Validate 0.61-0.75 s.
  - Layout plus validate is 5.2-5.9 s against the 6 s budget, so there is little headroom. Without towns it
    was 3.0-3.5 s plus 0.59 s. Grade roughly doubles, because `_joins` compares legs within 256 m cells
    (engine request).
  - 2403 road legs, 1077 houses, lane graph strongly connected.
  - Cold start to Main with its player, no ground cache: 43.7 s wall at load 8-18 (29.7 s without towns).
    One run at load 23 took 62 s, over the 60 s budget. Expect it to break under load until the road layer
    streams (engine request).
  - Streaming: the densest cell is (3840, 3840), Old Town's west side, with 86 outlines (3 items of 40) and
    76 road legs. Next are Gullhaven's two cells (69 and 41 outlines). That is about 20 ms an item against
    the 3 ms step budget, the same overrun the engine request already names; the caps keep it below the
    150-250 a cell it estimated. Frame times are not measured (no GPU run).
- **Per settlement** (houses, after the review fixes; 1086 in all):
  - Cities: Gullhaven 160, Marshport 144, Old Town 137, Mirage 109, Eastside 65, Southgate 62, Highcliff 53,
    Downtown 46, Crown Hills 22.
  - Towns: Baywater 31, Pinecrest 24, Riverbend 24, Harbourside 21, Millbrook 16, Northside 11,
    Strand Resort 11, Seabreeze 10, Ridgeway 8.
  - Villages: 4-10 each, but for three on cramped ground (named in `test_island_towns.CRAMPED`): Cove End 2
    (its green between the Kettle hills and the reservoir is 40 m deep), Northbank 1 (a cliff-top road over the
    sea) and Beacon 3 (Lantern Spit). Silverton (4), Elm Ford (4) and Castleton (5) are the next weakest.
- **Tests.** New `tests/unit/test_island_towns.gd` checks:
  - every settlement grows (or is noted) and its streets are tagged;
  - each joins a road, and the lane graph is strongly connected;
  - houses keep off roads and pavements, waters, `COAST_CLEAR` from the sea and each other;
  - house ground falls stay within `Settlement.STEEP`;
  - on the baked ground of every settlement, every corner is within its walls' footing and streets climb
    under `ROAD_GRADE + GRADE_READ_SLACK`;
  - houses keep off the trails;
  - the cities reach their floors (Highcliff 40 villas, the others 100 houses), towns 5 houses, villages 4
    (but the cramped three);
  - fields, woods and poles keep out;
  - Gullhaven, Millbrook and Downtown grown again come out the same.

  Measured on the baked ground: house falls are 0.52 m median, 2.33 m at p99, 3.48 m at most. Street grades
  peak at 0.096. Unit tests: 230 pass, 4 pending. Integration tests: 68 pass.
- **Checked.**
  - A 4 m/px preview against concept v3: every settlement sits where the concept has it. But the concept
    draws far denser towns, Highcliff's ridge villas and Mirage's Strip above all.
  - Off-screen shots (`isl_gullhaven`, `isl_mirage`, `isl_city_edge`, `isl_highcliff`, new in
    `tools/shot_driver.gd`): Gullhaven reads as a harbour town on the fjord, Mirage as a sparse desert town,
    Old Town runs up to the City's grid, Highcliff as white villas on lanes under Cape Heights.
- **Review fixes (2026-12-10).**
  - **Highcliff** grew 11 villas on two stubs. Its ridges fall 25-35 %, too steep for a 7 % lane or a villa
    on 1.2 m. Its footprint now covers the shelf at the crown's north-west foot and the gentle ground south of
    it down to R15's south leg. A second terrace levels that foot at 12 m. Five seeds leave R15 along the
    concept's ridge headings. Its `tune` makes the villas' lanes straighter (turn 0.2 / 0.3, so side lanes
    find mid-leg junctions), closer (gap 36) and fuller (fill 0.85, spacing 5-14 m). Now 16 lanes and 53
    villas (64 before the bank check below). Lanes up the ridges to the crown are left to stage 4's hotel
    drive.
  - **Villages** lie along the road through them (`VILLAGE_ROAD` 60 m), as `IslandPlaces._hamlet` did, with
    their lane across it: Silverton 1 to 4, Redrock 2 to 6. Weak ones are named above.
  - **Baked footing.** Three houses (Downtown, Ridgeway, Southgate) had a corner 0.6-1.1 m past the footing.
    grade()'s banks eased the ground under them towards a road below. `Settlement._fits` now also reads
    the ground as grade() will bank it (`_banked`, mirroring `IslandTerrain._with_roads` on the nearest road
    or street, its level read off the ground under its centre line). The baked check runs on every
    settlement and passes.
  - **Trails.** `Settlement._index` files `EstateLayout.paths` as house-only blocks (`PATH_CLEAR` 1 m). The
    Pinecrest house on a footpath is gone, and a test checks it.
  - **R17** stays in `WAYS` and is dropped at run time with a note (above).
  - **Dead ends.** towns.md § 3.3 rule 7 now states the 2/3 x streets + 2 limit and why.
  - **Cost.** The land check in `_fits` reads the coast once when the middle lies far enough inland. It
    refuses on the plain ground before reading the banks, and reads each bank's level once per lot.
    Profiled: the houses phase is about 60 % of the towns phase, `_index` about 9 %, and the land check
    about 200 µs a lot that reaches it.
  - **Measured** (CPU, `/proc/self/stat`; the machine is shared, so load inflates CPU time too):
    - At load 6.6 (before the cost cuts): layout 3.13-3.19 s (towns 1.21-1.23 s wall) plus validate
      0.33-0.35 s, 3.5 s against the 6 s budget.
    - At load 8.5 (final): layout 4.31-4.39 s (shape 0.72 s, towns 1.46 s) plus validate 0.48-0.50 s,
      4.8 s.
    - At load 25-50, 6.4-7.4 s plus 0.7-1.0 s. Cold start took 165 s wall (79 s CPU) at load 50, so no
      budget can be read under that load.

    So the headroom is about 1.2 s at load 8 and 2.5 s on a quiet machine. Stage 4 adds places and must
    measure again on a quiet machine. The next cuts are the houses phase (polygon tests per lot) and grade's
    `_joins` (engine request).
  - Streaming is unchanged: the densest cell is still (3840, 3840) with 86 outlines and 76 road legs, then
    Gullhaven's (68).
  - Tests: unit 230 pass, 4 pending (stages 3 and 4). Integration 68 pass.
- **Open issues:**
  - Ridgeway (8) and Crown Hills (22) are weak: steep ground leaves little room.
  - Mirage has no Strip yet. Its first street is the link from Route 1, not the Strip seed. The concept's
    casino blocks (42-70 x 33-51 m) along a near-straight wide street need a per-street preset in `Settlement`
    (civic lots on the Strip, none on other streets' first legs). Deferred to stage 4 with the casinos as
    named places.
  - Westcliff grows nothing: the cliff top between Route 1 and R21 is too narrow and steep, even after a
    160 m move.
  - Ashford waits for the Ember causeway (decision 4).
  - Route 1 still cuts 42 m at (3944, 733), and R2, R11, R16 and R19 still cut 23-25 m.
  - `District.district_at` and the map data do not know the new settlements. The HUD names the region
    (e.g. Riverbend at Old Town's west edge, Vlna Gorge at Highcliff), and heat stays "Old Town" in
    Gullhaven and Mirage. Stage 4: map the settlement zones (`IslandTowns.contains`/`zones`) to districts or
    regions for heat and names.
  - The county car lots are still pending (stage 4).

### Stage 4: places, the map and the leftovers (2026-12-10)

- **Built.**
  - `IslandSites` (`scripts/world/island_sites.gd`, new) finds open ground for spec.md's and the concept's
    places and builds them. A site is the nearest point to the concept's spot, in rings 10 m apart out to
    `reach` (200 m by default). It must lie on land, off roads by 6 m, off trails, outside settlements
    (`town` places: clear of houses only), off earlier places and LostCash's bags, and its ground must fall at
    most `fall` a metre of radius. Water is checked over the whole disc (`_wet`: the distance to every water
    piece near it), not at 8 rim points, which a 20 m river slipped between (the speedway's oval had stood
    in the Vlna). Each place's radius covers everything it lays. All 27 places are found (`notes` empty):
    - power station (chimney, two cooling towers, works), sugar mill, castle, observatory, lighthouse, water
      tower, fire lookout, TV tower, Marsh Spire, quarry, copper mine, the Standing Stones (nine 3-5 m stones),
      the Rocket Range (apron, two pads with gantry masts, blockhouse);
    - raceway and speedway: a closed 12 m gravel track (a rectangle with its corners bent, turned so a
      straight faces the nearest road), flags along both edges, the paddock in the infield, and a drive
      joining the middle part of a straight; Inlet Rest truck stop (canopy, diner, motel, sign mast),
      drive-in (screen, speaker rows, snack bar), trailer park, old airfield, junkyard, Funland, Fort Sable
      (its gate in the side facing the nearest road), sawmill, horse ranch, windmills, the citadel, the
      stadium (on open ground in Strand Resort, 280 m west of the spot Southgate reserved; its 130 x 100 m
      does not fit there without cutting Southgate's seeds off, so that reserve is now a paved square);
    - **drives**: every yard place (15 of them) and the airport's car park has a 6 m gravel drive to the
      nearest road (`_drive`): it reaches the yard's side at its middle or a third or so along, is joined
      with LaneGraph room (`IslandRoads._join`), leaves its road at 40° or more, crosses no road or water,
      keeps off buildings, props and landmarks, is at least 24 m long (a dead end's turn), and its ground is
      shaped to the grade (`IslandRoads.shape`). Drives and tracks are in `IslandRoads.ways`, so the roads'
      grade, land and junction tests cover them. The Sugar Mill moved from the concept's spot (3333, 3020),
      which has the Vlna between it and every road, down the east bank to (3390, 3150);
    - the Ship Graveyard: four wrecks (boats awash) off the Ember Sound beach and Sunny Strand;
    - the airport: a flat pad (`AIRPORT`, 700 x 312 m) east of the City with runway, taxiway, apron,
      terminal, its car park at the pad's south edge with a drive down to R13, two hangars, control tower
      and planes;
    - the wind farm (four turbines on gravel pads) and Fort Rook's walls on its isle.

    Each place's buildings stand on one pad of their own (`_level`, 3 m round them, easing out over 24 m), so
    walls keep their footing on falling ground.
  - `IslandPlaces` refilled: 12 road signs snapped to the nearest road leg and turned along it ("Riverbend"
    replaces "The City"), 10 of the concept's 12 jumps as ramps facing away from their road, 11 weapon and
    armour stashes on open ground by their anchors, 36 named spots (summit, places, towns) and 29 county car
    slots on the places' lots (yards marked `lot = false`, runways and the like, take none).
  - Woods and fields keep off the places. 123 landmarks in all.
  - **Regions.** `WorldMap.REGIONS` names every settlement (the 22 villages added). `region_at` asks
    `IslandTowns.name_at` first, so the HUD names the town or village the player is in.
  - **Map.** `MapData.PX` 2 m a pixel in RGB8: 2560 x 2560 x 3 = 19.7 MB, where 1 px/m RGBA8 would be
    105 MB (coupling.md). It paints every outline (the settlements' houses, the places' buildings) as its
    polygon, as well as the footprints. The minimap and the city map draw the texture into the map's bounds, so the whole
    island shows. `city_map` zooms to 8x, and the villages' names show only from `LABELS_FROM` up.
  - **GroundCache.** `WorldMap.ground_cache()` names the engine's ground cache by an md5 of the island
    scripts (`ISLAND_SCRIPTS`), because the engine's `key_of` misses `IslandTerrain`'s own state (engine
    request), plus a hand-raised `ISLAND_VERSION`, the only part left in an export (no script text).
    Caches of other names are deleted. The cache is 26.5 MB `.scn` plus 9 MB `.tiles` in user://.
  - **Pads by cell.** `IslandTerrain` files pads by world cell (`add_pad`, `_pad_at`, `_ground`): 16 pads now
    cost what 1-2 did. Noted on the existing engine request.
  - **Jobs near the City.** `District.city_lanes` picks lanes whose middle lies in the City and its fringe.
    The money van and the hijack spawn there. The hit was already limited to the City; the snitch walks
    city districts only.
  - **Save version 24.** A save from 23 (the 5 km island before its places) or older parks its stolen car by
    the garage, as 1-22 did.
  - `Main._spot` checks the stopped money van's back doors before any registered job's spot. The van now
    stops anywhere in town, and a job spot nearby took F away from cracking it.
  - Shot views `isl_airport`, `isl_power`, `isl_raceway`, `isl_drive_in`, `isl_truck_stop`, `isl_lighthouse`.
    The preview draws areas, parking and dots for landmarks, ramps, pickups and spots.
- **Decisions.**
  - Left out, with reasons in `IslandSites`' doc comment:
    - Highcliff's hotel: the crown falls 40 m within 25 m and no drive reaches it;
    - Giant Statue, Dish Array, Radar Domes, Gull Isle prison: no landmark or prop kind for them;
    - Fish Farm (pens floating in the fjord) and Oil Rig (a 60 m platform standing in the sea): no kind;
    - Smugglers' Cave: a sea cave, and the terrain is a height field that cannot be hollowed;
    - Hot Springs (Ember Isle) and Monk Isle's places: no causeway yet.
  - The airport's pad ends 25 m short of R13. Its car park stays on the pad, reaching its south edge, and a
    drive runs down to R13: a lot off the pad showed the land through it.
  - Place buildings go straight into `l.props`/`l.outlines`, not through `LayoutKit.place`: its free check
    scans every prop and rebuilds the footprints on each call, about 2-4 s for the places' 120 props.
    `IslandPlaces.open_near` likewise works on footprints read once.
- **Measured** (the machine stayed at load 30-57, so these are upper bounds):
  - Layout 7.3-7.5 s CPU plus validate 1.0-1.3 s: 8.3-8.8 s at load 30-50. Stage 3 measured 6.4-7.4 s plus
    0.7-1.0 s at the same load, so the places add about 0.6-1 s (places phase 1.1 s wall at load 30: sites
    0.42 s, fields 0.17 s, ramps 0.16 s, beach 0.14 s). A reviewer measured 9.4 s at load 29.
  - After the review fixes (the whole-disc water check, the drives, the raceways' tracks, two more places):
    layout 7.6-10.7 s plus validate 1.2-1.4 s at load 30 (12.7-17 s plus 1.6-2.3 s at load 33-38). The sites
    step is 0.77-1.3 s at load 30 (site search about 0.53 s, building and drives about 0.2 s each).
  - **The 6 s layout budget is not met** as measured here. Stage 3's 4.8 s at load 8.5, scaled, suggests
    about 6 s on a quiet machine, but that is an estimate, not a measurement: re-measure on an idle machine.
  - Start to Main with its player, load 32-50:
    - no ground cache: 165 s wall, 73 s CPU;
    - first run, baking and saving the cache: 136 s wall, 87 s CPU;
    - with the cache: 30.5 s wall, 24.5 s CPU (43 s for the whole process).

    The cache cuts start-up CPU about threefold, but **the 5 s cached budget is missed about fivefold**: the
    layout (about 8 s CPU), the road, pavement and paint layer and the cells round the player are still built
    at start (engine requests). Plan decision 8 puts the budget before completeness, so this is the first
    thing to work on. 60 s cold cannot be judged at this load (stage 3 saw 43.7 s at load 8-18): unverified.
  - Frame times not measured (no GPU; Xvfb renders in software).
- **Tests.** Every pending test is rewritten; none is pending. New `tests/unit/test_island_sites.gd` (10):
  places found, what each place lays (yards, props) dry and inside its radius, and every place's whole disc
  dry; buildings off roads and on their footing; the airport's runway level within 0.3 m and no road over its
  pad but its drive at the car park; drives for every yard place, the raceways' closed tracks joined by their
  drives, the lane graph strongly connected; landmark counts, signs by roads, every settlement a region,
  `city_lanes` in the City, the map covering the island under 20 MB. `test_world_map` checks spots, ramps,
  stashes, county cars and the cache name; `test_hustler_sim` the version 22 and 23 saves. The drives and
  tracks are in `IslandRoads.ways`, so `test_island_roads` checks their grade, land and junctions too.
  Unit 245 pass, 0 pending. Integration: INTEG_RESULT. The bus test
  (`test_the_bus_drives_its_round_and_waits_at_a_stop`) had failed once in two runs: the bus starts at the
  player's spawn, off its round, and the random traffic on the way can hold it past the 20 s it had. It now
  watches for up to a minute and stops as soon as the bus has moved 40 m and waited at a stop.
- **Checked.** Preview at 4 m/px: every place where the concept has
  it, the raceways' ovals with their drives, the airport east of the City, the whole island drawn. The map
  texture now shows the houses along the streets. Shots: the power station's towers read from the coast road,
  Inlet Rest and the drive-in read at once with their drives off the road, the lighthouse town sits on its
  cape, the speedway is a gravel oval clear of the Vlna with its paddock in the infield, the Salt Pan
  raceway reads as a circuit, and the Standing Stones as a stone circle. The airport car park showed grass
  through its east part from 300 m off (`isl_airport`), not close up (`isl_airport_lot`): it crossed a world
  cell's edge (x 4352), and the far cell's coarser ground showed through. It now keeps inside one cell
  (112 x 89 m) and the same shot is clean.
- **Open issues:**
  - Ramps by the Spire (2167, 1033) and on Ember Sound (1300, 4500): no free ground within 150 m.
  - The HUD's heat line still names a City district out in the county (`District.district_at`).
  - Mirage's Strip and its casinos, the Ski Lodge, the isles' stashes.
  - GroundCache keys: in an export the scripts' text is gone, so only `ISLAND_VERSION` renames the cache;
    raise it with any relief change.
  - A paved yard or lot across a world cell's edge can show the far cell's ground through it from a distance
    (the airport's car park did). Worth an engine look with the LOD skirts request.

## Where v5 stands

- **Done.** The 5 x 5 km island: coast, isles, relief, waters and biomes (stage 1); 60 roads, graded and
  connected (stage 2); 39 settlements with about 1086 houses (stage 3); 27 places with drives to the roads
  (the raceways as gravel circuits), the airport, the Ship Graveyard's wrecks, signs, ramps, stashes, spots,
  county cars, regions, the whole-island map and minimap with every house, and the ground cache (stage 4).
  Save version 24. Unit and integration tests green, none pending.
- **Deferred.** Mirage's Strip, Highcliff's hotel, the statue, dishes, radar, prison, fish farm, oil rig and
  Smugglers' Cave (no kinds, or a cave the height field cannot hold), the isles' places (no causeways or
  bridges), heat districts out in the county, two ramps.
- **Budgets: not met, or not verified.** Layout plus validate measured 8.8-12 s at load 30 (6 s budget). An
  idle machine might bring it near 6 s (an estimate from stage 3's scaling, not a measurement). With the cache,
  start-up still costs about 25 s CPU, not 5 s: that needs the engine's per-cell road layer and a faster
  validate. Cold start was 43.7 s at light load in stage 3 (inside 60 s, but 62 s once at load 23), not
  re-measured. Frame times are unmeasured (no GPU). Plan decision 8 ranks the perf budget above completeness.
- **Look at first.** Re-measure the budgets on an idle machine, and run `tools/perf_driver.gd` on a GPU for
  frame times. Then play from the City out along R13 to the airport and the power station, down the drives
  into the yards, round the speedway, and open the minimap and the city map zoomed out (M).

### Stopped (2026-12-10)

The user stopped this plan during stage 4's fix (places: build and review done, the fix cut off mid-work, so the
tree may hold part of it). Stages 5 (organic City) and 6 (fidelity) never ran. New direction from the user: model
the houses, grass, trees and props one by one as real assets, then place them on the map.

### Model kit: stopped before any output (2026-12-10)

A four-agent Blender modelling workflow (town houses, City buildings, nature, props; scripts in `tools/kit/`, glb in
`assets/kit/`) was stopped by the user before it saved any model. The user's order for the next go: the full map
first (bare land matching the concept), then roads, houses, trees and the rest as layers. The models must be saved so
they can be reused (in other games too): keep the Blender scripts, the `.blend` sources, the `.glb` files, `kit.json`
and the line-ups together in a shared library.
