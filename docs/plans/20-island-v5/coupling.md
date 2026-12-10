# Island v5: what depends on the current island's geometry

Read-only survey of `scripts/`, `tests/`, `tools/` and `scenes/` in the come-up-v5 worktree. It covers
everything that assumes the 3 km island (`WorldMap`, `IslandPlaces`) or the city's spot on it
(`District.OX/OZ = 2032, 1984`). Line numbers are as of commit 1b44d06 plus the uncommitted tree.

## Verdict in short

- **The city moves cleanly.** Every street, block, place, kerb slot, lot and pavement spot in
  `district.gd` is built from `OX`/`OZ`. The two `const` lines (`district.gd:17-18`) move the whole city
  layout and every `Places` address. Code outside the world build reads the city through
  `District.*` constants or `main.places`, so it moves too. That covers jobs, police, traffic, the bus,
  the race route, the HUD zones and shot_driver's city views.
- **The countryside does not survive a move.** `WorldMap` and `IslandPlaces` mix city-relative values
  (`District.MAIN_Z`, `AVENUE_X`, `EAST_AVENUE_X`, `RECT`) with absolute numbers chosen for a city at
  (2032, 1984). Examples: the coast at x 2861 hugging the docks, `PIER_X` 2432, the highway's bend points,
  `GARAGE` at x 2660, the "Truck Stop" and "Sunny Strand" region points. Change `OX/OZ` alone and the
  island comes out broken: the city off its pad's coast, roads kinking back to old spots, and a
  negative-width rect at the Ashgrove garage. The countryside is being replaced anyway, so that is fine.
  The replacement must re-provide the hooks listed under "The contract the city needs from the island".
- **Only the sim is free of geometry.** `scripts/sim/` holds no coordinates. It is keyed by the four
  district ids (`Districts.LIST`, `scripts/sim/districts.gd:15`). If v5 changes the set of districts,
  that is a much bigger change than moving the city.
- **Island-coordinate tests to rewrite:** all 13 tests in `test_world_map.gd`, 6 of the 7 in
  `test_island_scatter.gd`, 1 of the 3 in `test_island_sounds.gd` and all 3 in `test_island_roadside.gd`.
  `test_lost_cash.gd`'s fourth test needs no edit, but `LostCashJob.SPOTS` (data) must be redone.
  `test_district.gd`, `test_landmarks.gd` and `tests/integration/test_main.gd` survive a city move
  unchanged.

## How District's layout is built

1. `District.layout()` (`district.gd:116`) builds `_make_layout()` once, then adds the island's car
   slots. `places()` (`:138`) builds `_make_places()`. Each calls the other on first use. `_building`
   (`:111`) stops the loop, and `_add_island_slots()` (`:149`) runs `IslandPlaces.add_slots` once both
   exist.
2. The street grid is all constants offset from `OX`/`OZ` (`:20-37`):
   - `RECT = Rect2(OX, OZ, 800, 600)`.
   - `MAIN_Z = OZ+200`, `AVENUE_X = OX+200`, `EAST_AVENUE_X = OX+600`.
   - `EAST_X = OX+400` and `SOUTH_Z = OZ+400` are the district borders.
   - `SIDE_STREETS`, `X_STREETS`, `SUBURB_STREETS`.
   - The block cells are `COLUMNS` (8) × `BANDS` (6) at `:52-56`, also `OX/OZ +` offsets.
3. Specials are `Rect2(OX + .., OZ + ..)`: `WORKSHOP`, `GARAGE_FLOOR`, `GARAGE_YARD`, `CAR_WASH`,
   `SCRAPYARD`, `SQUARE`, `PUB`, `MOTEL`, `SHOWROOM`, `DEALER_LOT` (`:68-85`). Two more are
   `UNMARKED_AT` (`:87`) and `BUS_STOPS_X` (`:101`).
4. `_make_layout()` (`:375-412`):
   - Sets `l.size = WorldMap.SIZE` (`:377`).
   - Appends the city roads (`:378-386`), all ending exactly on `RECT`'s edges.
   - Fills each cell with a block kind from a seeded RNG (seed 2026, `:388`): park, modern block, town
     rows, downtown, docks, suburb, mall, and the special corners.
   - Adds lamps and bus stops.
   - Calls `WorldMap.add_island(l)` (`:411`), which grows the same `EstateLayout` to the whole island:
     terrain, pads, waters, country roads, `IslandPlaces.add`, then grading.
   So there is one layout for city and county, and one lane graph and walk graph over both.
5. `_make_places()` (`:168-230`) puts every address from those constants, then adds the extras:
   - kerb slots (`_kerb`, `:340`);
   - `ExtraPlaces` picks among `_lots()` and `_pavement_spots()` (`:250-335`), built from
     `COLUMNS`/`BANDS` only, so always inside the city;
   - the district corners (`_place_corners`, `:234`).
6. `district_at()` (`:516-522`) clamps any point into `RECT`, then splits it at `SOUTH_Z`, `EAST_X` and
   `MAIN_Z`. Out in the county you therefore get the nearest city district: the "county keeps the
   nearest district's rules" choice.
7. `place_name()` (`:526-529`) returns the district name inside `RECT.grow(CITY_FRINGE = 40)`. Outside
   it, it returns `WorldMap.region_at()`, the nearest `WorldMap.REGIONS` point.

### Can the city be moved by changing OX/OZ alone?

Every absolute coordinate in `district.gd`:

| Line | Value | Depends on |
|---|---|---|
| 17-18 | `OX := 2032.0`, `OZ := 1984.0` | the only absolute position |
| 377 | `l.size = WorldMap.SIZE` | island size (overwritten by `add_island` at `world_map.gd:108`) |
| 388 | `rng.seed = 2026` | not geometry; same layout wherever the city sits |
| 411 | `WorldMap.add_island(l)` | the countryside |
| 529 | `WorldMap.region_at(...)` | `WorldMap.REGIONS` |
| 153 | `IslandPlaces.add_slots(...)` | the countryside's lots |

All the rest is `OX`/`OZ`-relative or a size or offset. So within `district.gd` the answer is yes. Two
caveats follow.

- **Float precision** is no blocker. At x ≈ 4000-5000 m, float32 spacing is about 0.5 mm. The tightest
  tolerance found is 0.01 m (`test_district.gd:87`, whose comment already mentions "float32's grain at
  island coordinates").
- **The city needs flat land.** `WorldMap._pads` (`world_map.gd:257`) flattens
  `RECT.grow(RING + 8)` to height 0 with a 90 m fall-off. A new site needs land round the rect, about
  40 m of margin on each side before the coast. The docks' quay and the beach promenade also expect the
  sea right past the east and south edges (next section).

Absolute values outside `district.gd` that are tied to a city at (2032, 1984). These are the things that
"assume the city is at 2032, 1984":

| Where | Value | Tied to |
|---|---|---|
| `world_map.gd:21-22` | coast `(2861,1955)…(2861,2612)`, `(2860,2745)…(2000,2695)` | east coast just past `RECT.end.x + RING` (2844), south coast past the promenade |
| `world_map.gd:227-228` | shores `(2861,2280)` w 5 (quay), `(2450,2700)` w 90 (beach) | the docks' quay and Sunny Strand |
| `world_map.gd:215` | `rough` at `(2430,2280)` r 700, 0.15 | "flat city edge and beach" |
| `world_map.gd:236-237` | river ends at `(1955,2780)`, passes x 1905-1930 at z 1750-2450 | "west of the city", the 3 bridges |
| `world_map.gd:355-358` | west highway bends at x 1860, 1730 on `z = MAIN_Z` | leaves the city's west edge |
| `world_map.gd:362-363` | north road z 1880, 1750, 1620, 1380 on `x = AVENUE_X` | leaves the city's north edge |
| `world_map.gd:366-367` | power station road z 1720, 1580 on `x = EAST_AVENUE_X` | ends at `POWER_STATION.end.y` (1470) |
| `world_map.gd:413-414` | coast road x 1880, 1790, 1700, 1620, 1500 on `z = RECT.end.y + RING` | the promenade |
| `world_map.gd:33,36` | REGIONS "Sunny Strand" `(2450,2650)`, "Truck Stop" `(1500,2184)` (2184 = `MAIN_Z`) | beach, highway |
| `world_map.gd:69` | `TRUCK_STOP` at z 2196 = `MAIN_Z + 12` | south side of the west highway |
| `island_places.gd:14` | `PIER_X := 2432.0` (= `EAST_X`, the `OX+400` street's end) | the pier off the promenade |
| `world_map.gd:86`, `island_places.gd:474` | `GARAGE` at x 2660; forecourt width `GARAGE.x - EAST_AVENUE_X - 6` = 22 m | negative width if `EAST_AVENUE_X` moves 22 m or more east |
| `island_places.gd:423-424` | campsite boats `(1925,2560)`, `(1934,2612)` | river mouth by the city |
| `island_scatter.gd:15` | `FERRY_MARSH (1780,2520)` | marsh west of the city |
| `lost_cash_job.gd:10-14` | e.g. `(2440,2638)` beach, `(1746,2612)`, `(1690,2438)` | beach and marsh |
| `tools/shot_driver.gd:31,36,44` | `isl_city_west`, `isl_sign (1972,2.2,2181)`, `isl_beach` | the city's west sign and the beach |
| `tools/perf_driver.gd:9` | `STAND_AT := Vector3(200, 0.5, 210)` | **already stale**: old city-local coords that now stand in the NW sea; should be `places.*` or `OX+200, OZ+210` |

## Coupling by system

### 1. World build: island side (replaced in v5)

These files are the countryside. Every literal in them is the 3 km island.

- **`scripts/world/world_map.gd`** (432 lines):
  - Defines `SIZE` 3072², `COAST`, `REGIONS` and place rects. The place rects are `SUMMIT`,
    `MILLBROOK`, `GULL_BAY`, `TRUCK_STOP`, `POWER_STATION`, `AIRFIELD`, `QUARRY`, `RACEWAY`, `CAPE`,
    `CAMPSITE`, `FORT_POINT`, `DRIVE_IN`, `TRAILER_PARK`, `OBSERVATORY`, `GARAGE`, `PONDS`, `RED_FLATS`,
    `DAM_*`, `MIDDLE_Z`, `HARBOUR_Z`, `SPIT_X`, `TURBINES` and `LIGHTHOUSE` (`:9-96`).
  - Also holds the terrain shapes (`:185-217`), shores (`:221`), river (`:235`), waters (`:240`), pads
    (`:256`) and every country road (`:338-432`).
  - Has two generic helpers worth keeping: `road()` (`:282`) and `bend()` (`:295`).
  - `ground_at()`, `spot()`, `region_at()`, `landmarks()` and `pond_rect()` are generic in shape.
  - `dryness()` (`:174`) is a radial falloff round `RED_FLATS`.
  - `sandiness()` (`:179`) is coast distance, with the city excluded through `District.RECT.grow(30)`.
- **City-relative hooks in `world_map.gd`** (keep the idea, re-plan the geometry):
  - `_pads`: `District.RECT.grow(RING + 8)` flat at 0 (`:257`).
  - The ring road `RECT.grow(RING)` with pavements (`:339-342`).
  - Every city street end extended `RING` metres onto the ring (`:343-351`). This needs the street ends
    to lie exactly on `RECT`'s edges, which `_make_layout` guarantees.
  - The west highway along `MAIN_Z` (`:354`).
  - The north road up `AVENUE_X` (`:361`).
  - The power-station road up `EAST_AVENUE_X` (`:365`).
  - The coast road and spit track along `city.end.y` (`:413, :421`).
  - The tracks to the raceway, quarry and airfield and the west coast road, all starting on `MAIN_Z`
    (`:386, :417, :427-430`).
  - The drive-in spur from `AVENUE_X` (`:422`).
- **`scripts/world/island_places.gd`** (711 lines): all of it is the old county. City-coupled parts:
  - `_beach` (`:368-389`): pier at `PIER_X`, front = `RECT.end.y + RING + …`, lifeguards and umbrellas
    spread over `RECT.position.x … RECT.end.x`.
  - `_observatory_and_garage` (`:471-476`): `EAST_AVENUE_X` against the absolute `GARAGE`.
  - `_signs` (`:482-498`): signs at `city.position − 70`, on `MAIN_Z` and on `AVENUE_X`/`EAST_AVENUE_X`.
  - `add_slots` (`:651-678`): skips lots inside `RECT.grow(CITY_FRINGE)` and uses `District.*_MIX`.
  - `_room_for_car` (`:692`): reads `LostCashJob.SPOTS`.
  - `_places` (`:696-711`): the 16 named spots (`summit`, `millbrook`, …, `observatory`) via
    `LayoutKit.name_place`.
  - Hamlet keys must be `WorldMap.REGIONS` names (`:22-28`).
  - Sign texts must be `REGIONS` keys (`_sign` reads `WorldMap.REGIONS[p[1]]`, `:506`).
- **`scripts/world/island_look.gd`**: generic apart from size.
  - Reads `WorldMap.SIZE`, `SEA_LEVEL`, `dryness`, `sandiness`, `terrain()` and `landmarks()`, plus
    `IslandPlaces.WOOD_CELL` (`:89-216`).
  - Its work grows with the area: the biome image is `SIZE/32` px a side (`:137`), the flood cells
    `SIZE/128` (`:184`) and the far land `SIZE/256` cells a side (`:216`). From 3072 to 5120 that is
    2.8× the work.
- **`scripts/world/island_scatter.gd`**: absolute `FERRY_MARSH`/`MARSH_RADIUS` (`:15-16, :129`). It
  excludes `RECT.grow(CITY_FRINGE)` (`:86, :99`).
- **`scripts/world/island_roadside.gd`**: poles follow every asphalt road whose midpoint lies outside
  `RECT.grow(CITY_FRINGE + 30)` (`:31`). This is generic.
- **`scripts/world/island_sounds.gd`**: the city is silent through `District.RECT.has_point` (`:50`).
  Cicadas follow `dryness`. This is generic.
- **`scripts/world/landmarks.gd`, `island_props.gd`**: builders by kind, with no world coordinates.
  Both are reusable as they are.
- **`scripts/world/island_terrain.gd`**: generic. One `COAST` polygon only (`shape()`, `:55`), so the
  concept's extra islands (Ember Isle, Gull Isle, Fort Rook, Coral Keys, Seal Rocks, Monk Isle) need
  multi-polygon support or a separate approach. The grid is `STEP = 32`: 161² at 5120 against 97² now.

### 2. Jobs

Nearly all jobs read `main.places` (addresses, `drops`, `corners`, `slots`, `extra_at(...)`), which come
from `District._make_places`. They move with the city and need no change for a move. Exceptions and
notes:

| File | What it assumes | Survives OX/OZ move | When the countryside is replaced |
|---|---|---|---|
| `race_job.gd:10-12` | `ROUTE` = `OX/OZ +` offsets round Old Town's block | yes | no change |
| `lost_cash_job.gd:9-15` | 25 absolute bundle spots on the old county; must equal `LostCash.COUNT` (`scripts/sim/lost_cash.gd:8`) | n/a (county) | **all 25 must be re-placed**; `IslandPlaces._room_for_car` reads them too |
| `fare_job.gd:279, 555, 617` | kerbs = `District._pavement_spots(true)` (city only); names by `district_at` | yes | none, unless fares should go to the county |
| `arms_job.gd:263, 280` | `District._extra_spots("kerb", district)` | yes | none |
| `hit_job.gd:29-41` | target = walk-graph node whose `district_at` = contract district | yes | **watch**: `district_at` clamps county points into the nearest district, so any pavement out of town counts. Today those are Millbrook's cross street, Gull Bay's harbour street and the ring road. With v5's towns that could put a hit target kilometres away. Restrict to `RECT` |
| `snitch_job.gd:72, 500-510` | same `district_at` bucketing of walk nodes for routes | yes | same issue as `hit_job` |
| `van_job.gd:113` | armoured van on **any** random lane | yes | on a 5 km island most lanes are country roads, so the van will mostly spawn out of town. Pre-existing behaviour, worse at the new size |
| `hijack_job.gd:339-345` | truck on a random lane "well away" (16 tries) | yes | same scaling concern |
| `tail_job.gd:234-247` | lanes within a ring round the player | yes | none |
| `getaway_job.gd:203-209`, `customer_job.gd:86-94`, `tail_job.gd:75` | `places.drops` = the three city parks | yes | none |
| `collect_job`, `turf_job`, `crew_bodies`, `host_enemies`, `front_guards`, `fight_job`, `raid_job`, `club/bank/jewel/gallery/mall…` | `places.*`, `extra_at`, `corners`, `slots` | yes | none |

No job reads `WorldMap.spot()` or the `IslandPlaces` named spots. Their only user is
`test_world_map.gd:80-88`. They are ready for county jobs but unused.

### 3. Police and wanted

- `main.gd:1653-1664`: `DistrictWanted` asks `district_of(player)`, which is `District.district_at`
  (`main.gd:1001`). `PoliceDispatch` runs on the whole-island `LaneGraph` and `WalkGraph`. No
  coordinates are involved; it survives a move.
- A county effect, by design (`district.gd:514-515`): police strength and heat scaling out in the county
  are the nearest city district's. On the v5 map with four more cities, this rule may need to become
  "county rules" or per-town districts (open question).
- `police_driver.gd` in the engine is generic.

### 4. Traffic, population, bus

- `main.gd:305-311`: one `WalkGraph` and `LaneGraph` from the whole layout. `Population.spawn` uses
  them, and `_crowd` reads `Districts.LIST[District.district_at(...)].crowd` (`:1008`).
- `main.gd:1684-1692`: traffic is placed on lanes near `places.spawn` first. It moves with the city.
- `main.gd:1704`: every traffic car uses `District.MAIN_MIX`, including country traffic.
- `main.gd:1721-1727`: the bus stops are `BUS_STOPS_X` on `MAIN_Z`, and the route is built from
  `OX/OZ` and street constants. It moves with the city.
- The lane graph covers the whole island. At 5 km there are more lanes, more junctions and more
  `GPS` path work (`gps.gd`, cache 256). `test_district.gd:96` asserts that the whole-island lane graph
  is strongly connected, so every new country road must join up.

### 5. Sim

`scripts/sim/*` holds no coordinates and no `District`/`WorldMap` references. It is keyed by district
ids (`districts.gd:15`: `old_town`, `downtown`, `docks`, `suburbs`). About 35 files across
scripts and tests name those ids. Moving the city or replacing the county changes nothing here. Changing
the set of districts (the concept draws six city districts plus four other cities) would touch:

- `Districts`, `DistrictHeat`, `Turf` and rivals' turf;
- `ExtraPlaces.LIST` (`extra_places.gd:17+`, each entry pinned to a district);
- `District.district_at`, `_place_corners` and `MapData.zones`;
- the customers' `HANGOUTS`;
- tests.

### 6. HUD and map

- **`map_data.gd`**:
  - `zones` are built from `District.RECT`, `EAST_X`, `SOUTH_Z`, `MAIN_Z` and `WIDTH` (`:100-105`).
    These are relative, so they survive a move.
  - `bounds = Rect2(0, layout.size)`, and `_blank()` makes an RGBA8 image of 1 px per metre over the
    whole island (`:184-185`). At 3072² that is 37.7 MB. **At 5120² it is 105 MB of CPU image plus
    the GPU texture.** Consider a coarser island layer with only the city at 1 px/m.
  - `_paint_island` samples `t.base_at` every 16 m (`ISLAND_PX`) over the whole size.
- **`city_map.gd`**:
  - `FIT` fits the whole `bounds` at zoom 1 (`:253`), and `ZOOM_MAX` is 4. At 5120 m the city
    (800 m) starts as a small patch.
  - Region labels come from `WorldMap.REGIONS`, skipping those inside `District.RECT` (`:387-399`).
  - `District.layout().height_at` is used for the pin (`:289`).
- **`minimap.gd`**: draws `map.texture` at `bounds.position` (`:91`). It is generic, but it draws the
  whole big texture.
- **HUD place line** `main.gd:2317`: `District.place_name` uses `RECT.grow(40)`, else the nearest
  `REGIONS` point. **REGIONS must be rewritten** for the new names (Gullhaven, Mirage, Marshport and
  others).
- **`main.gd:2155-2170`** (too-deep-water teleport) reads `terrain.water_level_at`, `coast_distance`
  and `WorldMap.SEA_LEVEL`. This is generic.

### 7. Save and net

- **Saves:** the save stores stolen cars' world positions, `at = [x, z, yaw]` (`main.gd:1606`, read at
  `:1567`; checked in `hustler_state.gd:288`). After a move, an old save puts those cars back at their
  old coordinates, out in the new countryside or the sea. There is no migration. `HustlerState.VERSION`
  is 22 (`hustler_state.gd:5`). Bump it with an offset, or drop `at` for old versions.
- **Net:** `net.gd:16`: `MAX_COORD := 10000.0`. The 5120² diagonal is 7241, so this still holds.

### 8. Tools

- **`tools/shot_driver.gd`**:
  - `VIEWS` (`:6-27`) are city-local and get `OX/OZ` added (`:117-119`). They survive a move.
  - `ISLAND_VIEWS` (`:30-68`, 38 views) and `DAM_Z_VIEW` (`:70`) are absolute old-island coordinates
    and **all must be redone**.
- **`tools/map_poster_driver.gd`**:
  - Reads `WorldMap.SIZE/REGIONS/dryness/sandiness`. Uses `REGIONS["Ferry Marsh"]` as the marsh tint
    centre (`:64`).
  - `NUDGE` holds label offsets by old region names (`:10`).
  - A city tint over `District.RECT` (`:80`).
- **`tools/map_preview.gd`**: generic over `WorldMap.SIZE`.
- **`tools/perf_driver.gd:9`**: `STAND_AT (200,0.5,210)` is already wrong since the city moved to
  2032,1984 (it stands in the NW sea). Fix it to be relative.
- **`car_check`, `coop_*`, `title_shot`**: no island geometry (`coop_driver` uses `places.spawn`).

### 9. Scenes

`scenes/main.tscn` and `title.tscn` contain no transforms. The world is built entirely in code.

## Tests tied to island coordinates

| Test | Island assumption | Action |
|---|---|---|
| `test_world_map.gd:5` layout validates | none | keep |
| `:9` city flat, corners sea | corners `(20,20)…(3050,3050)` | rewrite for 5120 (or use `WorldMap.SIZE`) |
| `:18` Spire | `SUMMIT`, `SUMMIT_LEVEL`, pinnacle `(1240,505)` > 150 | rewrite (the concept Spire is 380 m) |
| `:30` river bridged ≥ 3 times | `RIVER_LEVEL` water | rewrite for the new river (the concept has 13 bridges) |
| `:46` dam holds reservoir | `(2400,600)`, `(2420, DAM_FOOT+40)`, `DAM_Z` | rewrite |
| `:54` regions name the county | `(1350,1200)` = Millbrook, `(450,420)` = Gull Bay, county clamps to `old_town` | rewrite |
| `:61` landmarks on land off roads | count > 20 | probably keep |
| `:80` island spots open ground | the 16 named spot ids | rewrite the list |
| `:90` woods, fields, ramps | ≥ 10 forests, ≥ 30 fields, ≥ 5 ramps | re-tune |
| `:97` landmarks build, boats float | generic | keep |
| `:110` stashes | ≥ 6 outside `RECT`, has armour | re-tune |
| `:117` no dry land under the sea | grid over `WorldMap.SIZE` | keep |
| `:131` county cars | > 25 outside the city | re-tune |
| `test_island_scatter.gd:12, 17, 24, 29, 42, 54` | `RED_FLATS`, `(1150,600)` boulders, `FERRY_MARSH`, river at x 1910 z 1700-2500, `(1300,1500)` | rewrite the points |
| `test_island_scatter.gd:36` city gets none | `RECT` centre | keep |
| `test_island_sounds.gd:9` | summit `(1150,170,600)`, shore `(1300,2,2600)`, `RED_FLATS` | rewrite the points |
| `test_island_sounds.gd:19, 25` | `RECT` centre / loops | keep |
| `test_island_roadside.gd:4, 23` | `(900, MAIN_Z)` = the west highway's cell | rewrite the point |
| `test_island_roadside.gd:13` | cells `(1..9, 2..9)` step 3 | keep, though it passes vacuously where there are no poles; widen for 5120 (20 cells) |
| `test_lost_cash.gd:34` | `LostCashJob.SPOTS` dry, open, out of town, clear of landmarks | keep; it will catch a bad new `SPOTS` table |

Survive a move unchanged (all relative or `places`-based):

- `test_district.gd`: all 14 tests, including the race route, bus stops, house doors and lane
  connectivity. `:96` (whole-island lane graph strongly connected) and `:8` (`validate`) will exercise
  the new countryside too.
- `test_landmarks.gd`: kinds only, at local coordinates.
- `tests/integration/test_main.gd`:
  - Most tests boot the greybox (`:22`).
  - City tests use `places.*`.
  - `:524` (`Vector3(5, 0.5, 5)`) and `:710` (`Vector3(0, 0, 70)`) are throwaway "anywhere" points.
    `:710` runs in the greybox.

## The contract the city needs from the island (rebuild checklist)

What `world_map.gd` and `island_places.gd` currently provide that the city and game code rely on:

1. **A flat pad.** `RECT.grow(RING + 8)` at height 0, on land, with room round it.
2. **The ring road.** `RECT.grow(RING)` with pavements, plus every city street end stubbed onto it
   (`world_map.gd:339-351`). Without the ring, the lane graph's dead ends break `is_strongly_connected`.
3. **Exits from the ring** into the country network, so the lane graph stays connected. Today these are
   west on `MAIN_Z`, north on `AVENUE_X` and `EAST_AVENUE_X`, and south-west along the promenade.
4. **The sea past the docks' east edge** (quay shore) and a beach and promenade south of `RECT`. This
   applies only if v5 keeps the docks on the water and Sunny Strand by the city. In the concept the
   docks are east and the Strand is south (concept `_city`, `concept3.gd:904-987`).
5. **`WorldMap.REGIONS`** for `place_name`, the city map and signs. **`IslandPlaces.add_slots`** for
   county cars. **`WorldMap.landmarks`/`terrain`/`ground_at`/`SEA_LEVEL`/`SIZE`/`dryness`/
   `sandiness`** for IslandLook, sounds, scatter, map and lost cash.
6. **`LostCashJob.SPOTS`** (25), consistent with the new county.

### Where the city would go on the concept

The concept's `CITY := Rect2(2300, 2250, 480, 480)` in units (`concept3.gd:87`) is
`Rect2(3833, 3750, 800, 800)` m. That is 800 m wide, the game city's exact width. So `OX ≈ 3833`,
`OZ ≈ 3750-3950` fits the 800 × 600 grid inside it.

The concept draws the city as six organic districts spread over about units x 2290-3080, z 2230-2810,
which is about 1.3 × 1.0 km:

- Downtown, Old Town, Eastside, The Docks, Crown Hills, Southgate.
- Plus Riverbend west of it, where the story starts.

The game city is a 4-district grid. Keeping it means the concept's city is a reskin target, not a
layout.
