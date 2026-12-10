# 20. Island v5: towns (organic settlements)

How to build the concept's organic settlements (`~/come-up-map/concept3.gd`) in the game, and what the
playable City should be. Read-only survey of the code as of branch `feat/island-v5`; all line numbers
refer to that tree. Measurements were taken headless on this machine (scripts in `/tmp/towns_measure/`,
not in the repo).

## Recommendation in short
- Write one game-side generator, `Settlement` (`scripts/world/settlement.gd`). It ports the concept's
  `_footprint`, `_streets` and `_houses` algorithm to metres and to the engine's rules, and writes plain
  `EstateLayout` data: road legs, `outlines`, `areas` and `props`. It also returns each settlement's
  door, shopfront, kerb and yard spots for jobs. No engine change is needed to start. Two small engine
  requests come later (see "Engine requests").
- The concept's spacing cannot be used 1:1. Its streets are 16 m apart (Old Town). A game street with
  houses on both sides needs 30-45 m between centre lines, so the gaps roughly double.
- Keep District's grid as the playable City core. Move it (OX/OZ) into the concept City's footprint
  with the docks on the quay. Grow the City's other quarters (Crown Hills, Eastside, Southgate's loops,
  Riverbend, Seabreeze, Northside, Strand Resort) organically round it, joined to the ring road. Growing
  the whole City organically would break about 30 grid-bound constants and functions, the bus and race
  routes, the map's district rects and 14 District tests (details under "The playable City").

## 1. What the concept does
Units: blobs, seeds and centres are in concept units (1 unit = 5120/3072 = 1.667 m). Everything
`_streets`/`_houses` reads from the options dictionary (`seg`, `gap`, `w`, `d`, `setback`, `street_w`) is in
drawing pixels after `P()`: 1 px = K / S = **2.327 m** (`concept3.gd:6-7`, `351-352`).

- `_blob` (`concept3.gd:703-715`): an ellipse whose radius wobbles with harmonics 2..6 (random amplitude
  and phase from the settlement's RNG), 72 points.
- `_footprint` (`718-727`): the blobs are merged one by one (`Geometry2D.merge_polygons`, keeping the
  largest piece), then intersected with the coast, or with an islet when the coast misses.
- `taken` spatial hash (`730-770`): cells of HASH = 14 px. Each entry is a point and a street id.
  `_mark_line` samples a line every 0.4 cell; `_mark_area` fills a polygon (harbours, parks, plazas,
  canals) with id -1, so streets stop at it and houses keep off it.
- `_streets` (`773-822`) works breadth-first from the seeds `[start, heading]`. Each step turns by up to
  `turn` (side streets: `side_turn`) and moves `seg` px. A street stops when it leaves the area, or when it
  comes within `gap` of another street's sample, where it snaps onto that sample (a T). From step 2 on, a
  step may branch with chance `branch`, at 90° ± `skew`, down to `depth` levels. When the queue empties,
  "infill" sprouts side streets off random existing streets until `max` streets or `max * 6` tries. Short
  streets are dropped: under 3 points for depth 0, under 5 for the rest.
- `_houses` (`825-859`): for each leg midpoint, on both sides, with chance `fill`: a rectangle `w` x `d`
  set `setback` behind the centre line, turned to the leg. It is kept if its centre is inside the area
  and clear of `taken`. A `core` option makes houses near a point bigger and repaints them; `pool` adds
  a pool behind.
- `_grow` (`867-890`): one RNG per settlement (`r.seed = seed`). It builds the footprint, clips it by the
  `avoid` outlines (neighbouring districts), then runs `under` (reservations), then streets, then
  houses. `_city` (`904-987`) grows six districts in a fixed order. They share one `taken` and an `avoid`
  list, and lay six winding boulevards first (marked id -1, so the district streets T into them).
- Specials: `_gullhaven` (`1006`: harbour reserved, citadel on top), `_mirage` (`1030`: the first street
  is the Strip, no houses on it, neon blocks along it), `_marshport` (`1058`: random-walk canals marked
  as taken, bridge ticks), `_highcliff` (`1095`: seeds radiating from a crown along ridges), `_town`
  (`1124`: 2-6 streets radiating from one centre point), `_village` (`1141`: one straight 117 m road with
  houses scattered round it, no street growth).

Measured at the concept's own scale (`/tmp/towns_measure/measure.gd` subclasses concept3 and counts):

| Settlement | streets | road legs | street km | houses | 2D time |
|---|---|---|---|---|---|
| City (6 districts) | 238 | 1256 | 28.5 | 909 | 131 ms |
| Gullhaven | 138 | 740 | 12.7 | 503 | 90 ms |
| Mirage | 96 | 499 | 14.5 | 411 | 70 ms |
| Marshport | 101 | 532 | 10.4 | 446 | 73 ms |
| Highcliff | 35 | 209 | 4.6 | 92 | 16 ms |
| 10 towns | 100 | 421 | 7.9 | 329 | 33 ms |
| 22 villages | 22 straight roads | 22 | 2.6 | ~180 | - |
| **Total** | ~730 | ~3700 | ~81 | ~2870 | ~0.42 s |

Zones (m): Downtown 0.14 km², Old Town 0.13, Eastside 0.10, Docks 0.11, Crown Hills 0.08, Southgate 0.27.
The City's districts cover x ≈ 3720-5000, z ≈ 3670-4720 m. Gullhaven is 0.22 km², Mirage 0.37 and
Marshport 0.24.

Scale check: the concept City has ~34 km of street per km². District's grid has 8.2 km in 0.48 km²
(`district.gd:375-390`), about 17 km/km². Concept house sizes in metres: Old Town 9-16 x 8-13; towns
12-19 x 9-14; villas 19-26 x 14-21; Eastside slabs 35-49 x 12-14; downtown 23-37 x 21-33; docks sheds
33-51 x 16-26. The house sizes are fine. Only the spacing between streets must grow.

## 2. What the game has
- **District** (`scripts/world/district.gd`): an 800 x 600 m axis-aligned grid at OX/OZ (`17-20`).
  - Streets are constants: MAIN_Z, AVENUE_X, EAST_AVENUE_X, SIDE_STREETS, X_STREETS, SUBURB_STREETS
    (`27-38`). Blocks are COLUMNS x BANDS cells (`52-56`).
  - Each cell kind has its own builder: `_block` rows (`425`), `_modern_block` (`437`), `_park`,
    `_industry`, `_hustlers_corner` (workshop, car wash, scrapyard rects, `489`), `_square` (`501`),
    `_suburb`/`_houses` (`533-553`), `_mall`, `_downtown` towers (`565`), `_docks` cranes (`584`),
    `_dealer` (`605`).
  - Places are fixed offsets from the grid (`_make_places`, `168-231`). Kerb parking runs along each axis
    street (`_kerb`, `340`; `_near_junction`, `361`). ExtraPlaces spots come from walking the cells
    (`_extra_spots` `260`, `_pavement_spots` `276`, `_lots` `318`).
  - `district_at` is three threshold tests (`516-523`). Bus stops sit on the main road (`416`).
  - Everything in it is a Rect2 with a ±X/±Z front. TownBuilder rows need a front of ±X or ±Z
    (`addons/engine/world/town_builder.gd:5`). ModernBuilder kinds (workshop, motel, car_dealer,
    office_tower, modern_block) are rects too.
- **IslandPlaces._hamlet** (`scripts/world/island_places.gd:81-125`): takes every road with an end inside a
  Rect2. It puts the chapel on the free lot nearest the middle, then cottages along each leg on both
  sides (`COTTAGE_GAP` 10-30 m, 80 % fill), as `outlines` with look `house`/`church`, colour, roof colour
  and 1-2 floors. Trees go behind the cottages.
  - `_lot` (`128-135`) makes a lot square to any leg: frontage x depth, `back` m behind the road's edge.
  - `_cottage_fits` (`138-162`) checks: inside the rect, `is_point_free` on the corners and centre, no
    forest/field/area/pad box nearby, 10 m from landmarks, no overlap with `taken`. `taken` is a linear
    list.
  - Lots are counted per leg: on a curve made of 6-15 m legs, `along` restarts on every leg, so curves get
    fewer cottages.
- **WorldMap.road / bend** (`scripts/world/world_map.gd:282-329`): `road` appends one leg per point pair,
  with `lane_offset = width / 4`. `bend` rounds each corner into an arc of legs ≥ 6 m turning ≤ 15°.
  It keeps a corner sharp if it lies on a road already in `l` (`_on_road`, `325`).
- **WorldMap pipeline** (`107-119`): shape terrain, pads, waters, roads, `IslandPlaces.add`, then
  `t.grade(l.roads)`. `grade` may run only once (`terrain_shape.gd:151-153`). Settlements must therefore
  be added before it.
- **Engine constraints that shape a generator:**
  - `EstateLayout.outlines` take any polygon. `validate` checks them only against roads, not against
    each other, because terraced houses share walls (`estate_layout.gd:75-78`).
  - `parking` is `Array[Rect2]`, so axis-aligned only (`48`).
  - `grid(which)` rebuilds its SegmentGrid whenever that array's size changes (`107-125`).
  - `is_point_free` rebuilds `solid_footprints()` (string-formatted names) on every call (`313-341`).
  - `LayoutKit.free_for_prop` scans every prop (`layout_kit.gd:18`).
  - OutlineBuilder: looks are `block, house, civic, works, shed, church` (`outline_builder.gd:19`).
    FOOTING is 1.5 m, so walls reach 1.5 m below the middle's ground (`23`). Gable roofs up to 450 m²,
    hip roofs up to 260 m² (`25-29`). Towers (onion, spire, pyramid caps), arcades and shop fascias
    are optional.
  - LaneGraph rules are listed in section 3.3.

## 3. Proposed generator: `Settlement`

### 3.1 Inputs (one spec per settlement, data only)
```
{name: "Gullhaven", zone: &"gullhaven", seed: 2002,
 blobs: [[centre_m: Vector2, rx_m, rz_m, rot], ...],       # concept blobs x 1.667
 seeds: [[start_m or &"on_road", heading], ...],            # depth-0 streets
 style: &"old_lanes", density: 1.0,                         # preset + scale on fill/max
 under: [{kind: &"harbour"/&"plaza"/&"park"/&"canal"/&"stadium", points or line, ...}],
 avoid: [zone ids], main_road: [points] (optional: an island road that is its main street)}
```
- Store the specs as constants in a game-side list. Move the concept's settlement data into it,
  converted to metres. Keep them out of `WorldMap`: it is already 432 lines.
- A **style preset** holds the concept's option keys in metres, re-tuned for game spacing:

| preset (concept source) | leg m | turn / side | gap m | street width / verge | house m (front x depth) | floors | fill | look, colours |
|---|---|---|---|---|---|---|---|---|
| old_lanes (Old Town, Gullhaven) | 18 | 0.30 / 0.40 | 34 | 7 pavement (main 8) | 9-16 x 8-13, terraced (gap 0-1) | 2-4 | 0.95 | house; clay/cream |
| town (`_town`, Riverbend...) | 20 | 0.22 / 0.32 | 38 | 8 / 7 pavement | 12-19 x 9-14 | 1-3 | 0.85 | house; palette per town |
| villas (Crown Hills, Highcliff) | 22 | 0.40 / 0.55 | 50 | 6 grass | 19-26 x 14-21, back 6-10 | 2 | 0.6 | house, hipped; white; pool 0.55 |
| suburb_loops (Southgate, Mirage) | 22 | 0.22 / 0.45 | 40 | 7 pavement | 12-16 x 10-14 | 1-2 | 0.8 | house; sand/brick |
| avenues (Downtown, if organic) | 35 | 0.03 / 0.05 | 75 | 12-14 pavement | 23-37 x 21-33 | 5-13 | 0.95 | block/civic; arcades on the main street |
| slabs (Eastside) | 30 | 0.05 / 0.07 | 60 | 9 pavement | 35-49 x 12-14 | 5-8 | 0.9 | block |
| docks | 32 | 0.04 / 0.04 | 60 | 10 pavement | 33-51 x 16-26 | 1 (9-11 m) | 0.95 | works/shed + containers, cranes |
| strip (Mirage's first street) | 30 | 0.07 | - | 12 pavement | 20-35 x 16-25, no lots on other streets' first legs | 2-4 | 1.0 | civic + signs |
| canal (Marshport) | 18 | 0.12 / 0.20 | 36 | 7 pavement | 9-14 x 8-12, terraced | 2-3 | 0.9 | house; canals as engine waters |
| village (`_village`) | - | - | - | island road | cottages | 1-2 | 0.8 | reuse `_hamlet` |

The gap is the concept's `gap` scaled so back-to-back lots fit: road width + 2 x 2.5 m pavement
(`ground_builder.gd:7`) + 2 x (0.5-1 m setback + house depth). Expected game output: about half the
concept's street length (~40 km) and ~1500-2000 outlines. This is an estimate; measure it once the
generator exists.

### 3.2 Pipeline (per settlement, in spec order, inside `WorldMap.add_island` after `_roads`, before `IslandPlaces.add` and `t.grade`)
1. **Footprint.**
   - Merge the blobs (port `_blob`/`_footprint` 1:1, in metres).
   - Intersect with `WorldMap.COAST`.
   - Clip out `avoid` zones, waters buffered by 8 m, landmark pads, and the City rect + ring.
   - Keep the largest piece.
2. **Hash.** Build one local hash (cell 16 m) of segments and polygons, filled in this order:
   - the island roads crossing the footprint's box, from `l.roads` read once;
   - the `under` reservations (plaza, park, harbour, stadium; canals are added as `t.add_water` and
     marked);
   - every street and lot as it is placed.
   Within the loop, never call `l.near`, `l.is_point_free`, `outline_at` or `LayoutKit.place`: each
   append would rebuild the layout's grid (see section 3.5).
3. **Streets.** Port `_streets` in metres, with the junction rules in section 3.3 and these checks at each
   step:
   - the point is inside the footprint;
   - no water under the new leg (`terrain.water_at` on its samples; `terrain_shape.gd:118`) unless the
     spec allows bridges there;
   - the leg's grade is |Δ `IslandTerrain.base_at`| / length ≤ 0.07. ROAD_GRADE is 0.08
     (`terrain_shape.gd:14`) and `grade()` cuts or fills to it. If the grade is too steep, try headings
     ±15°, ±30° and ±45° towards the contour; if none passes, stop the street.

   Depth-0 seeds marked `&"on_road"` start on the nearest island road point (as
   `IslandPlaces._on_nearest_road`, `island_places.gd:184`). An island road that runs through the town
   is already in the hash. It acts as the main street.
4. **Smooth.** Round each street's corners like `WorldMap.bend` (legs ≥ 6 m, ≤ 15° each). Keep every
   junction vertex sharp. Today `bend` only keeps corners that lie on roads already in `l`, and the
   settlement's own side streets are not in `l` yet. Either add an optional `keep` point list to `bend`
   (game-side, one parameter), or append the streets parent first and bend each child against `l`.
   Then append the legs with `WorldMap.road(l, points, width, verge)`. Tag them `town = name` (an extra
   key; the engine ignores it). `IslandRoadside.country_roads` (`island_roadside.gd:29-37`) must then skip
   tagged roads, or every town street gets telegraph poles and guardrails.
5. **Lots.**
   - Walk each street as one polyline, not leg by leg, so curves fill. Step by frontage + gap; gap is 0-1 m
     for terraces, 3-30 m for detached houses.
   - Each lot is a rectangle square to the local tangent, set back road.width/2 + verge width + 0.5-1 m
     (generalise `IslandPlaces._lot` to take a polyline and an arc length).
   - Skip a lot if its front is within 14 m of a junction centre on that street (District's
     JUNCTION_CLEAR, `district.gd:103`). Section 3.4 lists the other rejection tests.
6. **Buildings.** For each kept lot, write an `outlines` entry:
   - `points`, `look`, `floors`, `height` (floors x 3.0-3.4 + 0.6-1.4), `seed`;
   - `roof` (gabled when 4 near-square corners and ≤ 450 m², else hipped or flat), `ridge` along the
     frontage for terraces;
   - `colour` and `roof_colour` from the style palette;
   - in the core (the concept's `core`/`core_r`/`core_scale`): taller, bigger, `arcade` on the street wall
     with `shops` words.

   Special buildings are placed by rule:
   - the church on the free lot nearest the square (as `_hamlet` does now), with a spire tower;
   - a civic hall on the square with an onion or pyramid tower;
   - works and sheds on docks lots;
   - Gullhaven's citadel and Highcliff's hotel are named specials.
7. **Props and areas.**
   - The square and plazas are `EstateLayout.area(points, &"cobble")`. Parks get trees.
   - `LayoutKit.add_lamps` runs on the settlement's road index range: `lamp` on lanes, `modern_lamp` on
     avenues.
   - A bus stop and a bench go on the main street. Garden trees go behind houses, and pools behind villas
     (an IslandProps kind). Containers and cranes go on docks yards.
   - Props are placed against the local hash, then appended in one batch.
8. **Spots** (the bridge to jobs). Return `{zone: polygon, roads: Vector2i range, outlines: Vector2i
   range, square: Vector2, spots: {door: [], shopfront: [], kerb: [Transform3D], yard: []}}`.
   - `door`: halfway between the road edge and the front wall. `shopfront`: the same, but only for arcade
     or shop lots.
   - `kerb`: at the road edge, yaw along the lane, only on streets ≥ 8 m wide; on narrower lanes a parked
     car blocks traffic (District shifts its lanes for parked cars, `district.gd:40-50`).
   - `yard`: works lots and open lots.

   `District._extra_spots` / `ExtraPlaces.put`, `house_doors()` (burglary, `district.gd:127-136`) and
   `IslandPlaces.add_slots` can then read these lists the way they read the grid's now.

### 3.3 How streets join so LaneGraph traffic works
LaneGraph cuts each road where another road's end lies on it or another centre line crosses it
(`lane_graph.gd:89-110`). It pulls lanes back from crossings (`_pull_back`, `114`), clusters lane ends
within 12 m into one junction (`JUNCTION_RADIUS`, `16`), and treats two legs that meet end to end with
nothing else there and turn < 50° as a bend, not a junction (`is_bend`, `146`; `BEND_MAX_DEGREES`,
`137`). The rules:
1. **A street starts exactly on another street's centre line**: at a vertex of it, or at the closest point
   on a leg. The concept snaps onto sample points, which also lie on the line. Snap with
   `Geometry2D.get_closest_point_to_segment`, and accept the join only if the point is within 0.5 m
   (`MEET`, `139`).
2. **Join angle at least 35°**; side streets 60-120°. The concept's 90° ± 0.6 rad gives 56-124°. Below
   MIN_CROSSING_SINE 0.35 (~20°, `20`), the pull-back is computed as if the angle were 20°, so lanes
   overlap the other road. If a snap-join comes in too flat, bend its last leg or drop it.
3. **Junctions at least 25 m apart along any street.** Closer ones merge into one 12 m cluster and lock
   together. When a snap lands within 25 m of an existing junction on the hit street, move it onto that
   junction (making a crossroads) or stop the street short.
4. **At most 4 legs per junction.** The concept's `_town` sends 2-6 streets out of one centre point, which
   makes a 6-way junction. Make the square a closed loop road (`bend` with first point = last) with the
   streets starting on its ring, or start the streets on the square area's edge.
5. **Pieces between junctions at least ~20 m.** A piece shorter than its two pull-backs is squeezed to
   80 % (`MAX_PULL_SHARE`, `135`), and lanes then cross the junction box.
6. **Bends are free.** Keep legs ≥ 6 m and ≤ 15° (as `WorldMap.bend`), well under the 50° bend limit, so
   cars run through curves without junction locks.
7. **Dead ends are allowed but few.** A dead-end lane turns back into its reverse lane, with 6 m of room
   (`DEAD_END_ROOM`, `18`; `_link_dead_ends`, `218`). Cars U-turn there. Before giving up on a street that
   ran out of footprint, extend it to the nearest other street within 30 m if rule 2 holds. A
   cul-de-sac may get a round asphalt `area` as its turning head (looks only). A settlement has at most
   2/3 x streets + 2 dead ends (was streets / 2 + 2). The stricter room check at each junction
   (`Settlement._room_at`, stage 3) ends slanting streets short where LaneGraph could not pull back on the
   short legs they would meet. A village's lanes are mostly cul-de-sacs anyway.
8. **No accidental crossings.** Streets stop at the first hit, as in the concept, so they never cross
   mid-leg. A deliberate crossroads is two streets through one vertex. Bridges and flyovers use the road
   `layer` key (`same_level`, `131`).
9. **Every settlement joins the island network** at ≥ 1 point: its main street is an island road, or a
   depth-0 seed starts on one. A test then checks that traffic can reach every lane (as
   `test_traffic_can_reach_every_lane_and_passes_the_parked_cars`, `tests/unit/test_district.gd:105`).

### 3.4 How houses avoid roads, water and steep ground
A lot is placed only if all of these hold:
- **Roads:** the lot polygon clears every leg's footprint (carriageway + verge + 0.5 m) in the local
  hash. `validate` rejects an outline within 1 m of a carriageway (`estate_layout.gd:140`, `validate`).
- **Other lots:** no polygon overlap with neighbours in the hash. Terraced lots on the same street may
  touch, because outlines may share walls.
- **Footprint:** all four corners are inside the zone polygon.
- **Water and coast:** `terrain.water_at(p)` is empty at the corners, and `coast_distance` > 8 m
  (`island_terrain.gd:130`).
- **Steep ground:** the max minus min of `IslandTerrain.base_at` over the 4 corners and the centre is
  ≤ 1.2 m, inside OutlineBuilder's 1.5 m FOOTING. Big footprints (blocks, works > 400 m²) get a
  `t.add_pad` on their bounding Rect2 instead, or are skipped on slopes.
- **Island features:** clear of pads, fields, forests, paved areas and landmarks, as
  `_cottage_fits` checks (`island_places.gd:145-155`). Look each up once per settlement into the hash
  rather than once per lot.
- **Fields keep off towns:** `IslandPlaces._fields` keeps fields off hamlet rects (`island_places.gd:584`).
  Make it read the settlement zone polygons.

### 3.5 Determinism and cost
- **Seeds.**
  - One `RandomNumberGenerator` per settlement, seeded from its spec (the concept does this,
    `concept3.gd:868-869`). Do not use the shared island RNG: `IslandPlaces.add` passes one RNG through
    every place in turn (`island_places.gd:47-75`), so inserting one place reshuffles all later ones.
  - Grow in fixed spec order. The City's quarters share one hash, as the concept's `_city` shares
    `taken`, so their order matters.
  - No global `randf`, no time, no iteration over Dictionaries keyed by floats.
  - The layout is rebuilt from code on every run, as District and IslandPlaces are now. Add a golden test
    per settlement: road count, outline count and the first outline's points.
- **Measured now** (headless, this machine, `/tmp/towns_measure/baseline.gd`, `outline_cost.gd`):
  - `District.layout()` on the current island: 2.9 s for 406 road legs (28.3 km), 192 buildings,
    70 outlines and 645 props.
  - `validate`: 0.8 s. `LaneGraph.from_layout`: 69 ms (1034 lanes).
  - OutlineBuilder: 0.5 ms per outline warm, ~13 ms per outline cold (the first touch includes the
    terrain under it). `OutlineBuilder.far` takes 7 ms for 70 outlines.
- **Expected with the settlements:**
  - ~2000-2500 more road legs. LaneGraph is roughly linear: ~0.5 s.
  - 1500-2000 outlines. `validate`'s outline-vs-road check uses the grid, so it is cheap.
  - Generation in GDScript with terrain samples: ~1-1.5 s, extrapolated from the concept's 0.42 s in
    2D. This holds only if the generator keeps its own hash.
- **Traps that turn it O(n²):**
  - `EstateLayout.grid()` rebuilds on every size change (`estate_layout.gd:107-125`), and `_hamlet` calls
    `is_point_free` after each append.
  - `is_point_free` → `solid_footprints()` formats a name per building per call (`313-325`).
  - `LayoutKit.place` scans all props (`layout_kit.gd:18`).
  - `_cottage_fits` checks the `taken` list linearly (`island_places.gd:156-160`).

  At 2000 houses these cost seconds. Fix: batch the appends, and query the local hash.
- **validate's props pass** is props x solid footprints, and already 0.8 s. Every tree and lamp the towns
  add makes it longer. Keep props per house low (0-1 trees), or take the engine request below.
- **Streaming:** old-lane quarters hold ~150-250 outlines per 256 m cell (`world_cells.gd:5`). The
  streamer builds outlines 40 per item (`world_streamer.gd:14`) under a 3 ms budget (`12`). At 0.5 ms
  each that is ~20 ms per item, so hitches are likely in dense quarters. Verify in-game; see the engine
  requests.

### 3.6 Engine requests (later, generic)
1. `WorldStreamer.OUTLINES_PER_ITEM` adaptive to measured cost (or 8-10).
2. `EstateLayout.validate` / `is_point_free`: index solid footprints and props in a SegmentGrid
   instead of rebuilding lists per call (already flagged in `docs/plans/19-island-map.md`).
3. Optional: oriented parking lots (`parking` is Rect2 only), for car parks on organic streets.

## 4. Mapping the concept's settlements
| Concept | Preset | Notes |
|---|---|---|
| Gullhaven (`_gullhaven`) | old_lanes | harbour reserved; citadel special; climbs the Spire's foot, so the grade check matters |
| Mirage (`_mirage`) | strip + suburb_loops | first street is the Strip (wide, no lots from other rules); Neon Syndicate |
| Marshport (`_marshport`) | canal | canals are engine waters (`t.add_water`); streets cross them only at right angles, every ~120 m: bridges for free (`EstateLayout._on_bridge`) |
| Highcliff (`_highcliff`) | villas | seeds along ridges from the crown; hotel special on top |
| 10 towns (`_town`) | town | square loop instead of a 6-way point (rule 4); Riverbend, Seabreeze, Northside and Strand Resort sit by the City |
| 22 villages (`_village`) | village | reuse `IslandPlaces._hamlet` along the island road, with a polygon area instead of a Rect2 |
| City quarters | see section 5 | |

## 5. The playable City

### Option A: keep District's grid, moved into the concept City (recommended)
- **What moves.** Every District constant is already OX/OZ-relative (`district.gd:17-110`). It was moved
  once before, with places, jobs and tests following (`19-island-map.md`, Progress 2026-12-08). Moving it
  means changing OX/OZ, plus:
  - WorldMap's ring road and highway stubs, which hang off the grid's streets (`world_map.gd:338-366`);
  - the city pad (`257`);
  - lost-cash and island coordinates near the city.
- **Fit.** The concept's `CITY` rect is `Rect2(2300, 2250, 480, 480)` units = x 3833-4633, z 3750-4550 m:
  exactly 800 m wide, the grid's WIDTH (`concept3.gd:87`). The grid's quarters match the concept's
  layout: Old Town west, downtown north-east, docks south-east on the sea, suburbs south.
- **Placement candidate:** OX ≈ 4160, OZ ≈ 3800 (x 4160-4960, z 3800-4400).
  - The ring then runs at x ≈ 4972, and the docks' last yard (the export quay: `places.gd:53`,
    `district.gd:198-202`) stays on the water. The concept coast there is x ≈ 4990 m at z ≈ 4080
    (COAST vertex (2995, 2450)). Straighten that vertex into a quay line.
  - West of the grid, between it and the storm drain (concept x 3833-4033 m), the concept's Old Town
    lanes become an organic old quarter. Riverbend lies beyond them.
  - Crown Hills moves north of the ring (z ≈ 3550-3790) onto its hill; Eastside sits north-east by
    Northside; Southgate's loops run south to the beach (z ≈ 4410-4800); Seabreeze and Strand Resort lie
    on the south-east coast.
  - Each organic quarter joins the ring at a street-end stub, making a 4-way junction, or ≥ 25 m from
    one.
  - The alternative OX = 3833 (the concept's CITY rect as drawn) puts the export quay inland. Reject it.
- **district_at** (`district.gd:516-523`): first test the settlement zone polygons (organic quarters
  mapped to the four sim districts, e.g. old quarter and Riverbend → `old_town`, Southgate → `suburbs`,
  Eastside → `downtown`), then the grid rule, then nearest. `map_data.gd:102-105` adds the zone polygons
  to its district rects.
- **Cost of A.** The core keeps the grid's look, not the concept's crooked Old Town and slanted downtown.
  Mitigations:
  - the organic quarters wrap round the grid on three sides;
  - the grid's interior streets stay straight, as a planned 19th-century core would.
- **What A does not break:** places, interiors, bus, race, ExtraPlaces, kerb mixes, house doors and
  test_district (14 tests) keep working after the OX/OZ move.

### Option B: grow the whole City organically
What breaks, and what each break would need:
- **Places** (`district.gd:168-231`): garage, workshop roller door, fence, fixer, shark, motel, guns, flat,
  store, jewels, warehouse, club and club car, bank, fronts, city hall, agent, gallery, dorn, chop,
  export, race, payphone, mall, dealer, drops and stolen parking. Each is an offset from
  COLUMNS/BANDS/SIDE_STREETS. Every one needs a rule ("the shopfront lot nearest X in zone Y") and a
  re-check that its job still plays.
- **Special buildings:** the workshop, car wash, scrapyard, motel, car dealer and lot, mall and car park,
  office towers and docks cranes are rect builders with ±X/±Z fronts. TownBuilder rows are ±X/±Z only
  (`town_builder.gd:5`). On curved streets they need axis-aligned patches, or OutlineBuilder looks,
  which have no roller door, showroom or tower kinds.
- **Kerb parking and car mixes** (`_kerb` `340`, `_near_junction` `361`, MAIN/FLATS/RICH/DOCKS/SUBURB
  mixes) assume axis streets with shifted lane offsets.
- **ExtraPlaces spots:** `_extra_spots`, `_pavement_spots` and `_lots` walk the grid cells. Callers:
  `arms_job.gd:263,280`, `fare_job.gd:617`, `_place_corners` (`234`).
- **Bus round:** `main.gd:1715-1735` builds its route and stops from BUS_STOPS_X, MAIN_Z, X_STREETS,
  AVENUE_X and SIDE_STREETS. **Race route:** `race_job.gd:10-12` uses OX/OZ offsets.
- **district_at and map:** `district.gd:516-523`; `map_data.gd:102-105` (district rects, turf painting).
- **WorldMap:** the ring road around District.RECT and stubs from every street end (`world_map.gd:339-352`);
  highways start on MAIN_Z, AVENUE_X and EAST_AVENUE_X (`354-366`); the city pad (`257`); `sandiness`.
- **IslandPlaces:** signposts and the power-station garage on AVENUE_X/EAST_AVENUE_X/MAIN_Z
  (`island_places.gd:474-494`). **IslandRoadside:** `country_roads` uses District.RECT
  (`island_roadside.gd:31`).
- **Tests:**
  - all 14 in `tests/unit/test_district.gd`: bus stops by BUS_STOPS_X, avenue parking, the garage floor,
    the dealer lot, race checkpoints on a street, suburban doors, the bank downtown, and others;
  - `test_island_roadside.gd:6,25` (MAIN_Z);
  - `test_world_map.gd:9` (the city flat on its pad).
- **Interiors** (`interiors.gd:58-110`) depend only on Places marks, so they survive if every mark is
  valid. They become a risk if a mark lands on a slope (rooms are 40 m under the mark).
- **The sim** (`scripts/sim/districts.gd`) uses district ids only, so it survives.

Summary: B is a rewrite of District plus re-checking every city job. A gives the concept's map shape and
most of its organic look for the cost of a move. Do A now. Revisit B one quarter at a time later, once
`Settlement` provides spots that Places and ExtraPlaces can consume.

## 6. Build order
1. `Settlement` on a flat test layout: footprint, hash, streets (rules in 3.3), lots, outlines. Unit
   tests: deterministic counts, no outline on a road, no overlapping lots, every lane reachable,
   junctions ≥ 25 m apart, no junction with more than 4 legs.
2. Terrain-aware checks (grade, slope, water, coast). Run it on one town and one old_lanes settlement on
   the new island; screenshot off-screen (Xvfb).
3. Presets and specs for all concept settlements; tag the roads; roadside, scatter and fields respect the
   zones.
4. Villages through `_hamlet` with polygon areas and per-place RNGs.
5. Move District to OX ≈ 4160, OZ ≈ 3800. Grow the City's organic quarters round it. Extend
   `district_at`, `map_data` and `house_doors`.
6. Performance pass: layout time, validate, LaneGraph, streaming hitches in the densest cells.
