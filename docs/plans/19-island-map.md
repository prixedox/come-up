# 19. The island: a compact map with everything

**Goal (Martin, 2026-12-08):** a map in the spirit of San Andreas's (not its geography or names): not big,
but every part of it is something. City, beach, farmland, forest, a mountain, a dry badland, a river, a
dam, small towns. Interesting wherever you stand, and quick to cross.

## What players say (research, 2026-12-08)
- Liked in San Andreas: three moods of city with countryside between, each rural region its own
  climate; the big mountain and riding down it; backwater small towns; regions gated by bridges.
- Disliked: the desert and countryside feel barren; long early drives. GTA V's county is "too big for
  so little to do"; Mafia II's city empty. Density makes a map feel big, not area.
- Rules taken from it:
  1. Something visible calls you every ~30 s of travel: a landmark, not necessarily an activity.
  2. Each region has a tall "flag" seen from far (mast, cooling towers, wheel, church spire, castle).
  3. One mountain over the city, a winding road up it and a way down.
  4. Natural edges (river, ridge, coast) crossed at a few chokepoints (bridges, a pass): escapes and roadblocks.
  5. Density falls off: city, suburbs, village, farms, open land with a stop every few hundred metres.
  6. Blend regions over wide bands; colour and slope say why the land changes.
  7. Every water edge does something: quay, beach and pier, cliffs and a lighthouse, a harbour.
  8. Roads climb and bend and hills block long sightlines, so 2.5 km feels bigger. No road to nowhere.
  9. Hide things on high ground and behind half-blocked views.
- Sources: GTA wiki and insider-gaming (sizes), Ghost of Tsushima weenies (gamedeveloper.com), Mafia 3
  city design (80.lv), BotW triangle design, Sportskeeda and GamesRadar on San Andreas's countryside.

## Size
San Andreas is ~33 km²; ours is 3072 × 3072 m with sea round it, about 2.7 × 2.6 km of land (~6 km²),
1/5 the area. A car at 36-40 m/s crosses it in ~75 s straight; the roads bend, so 2-3 minutes.

## The map (x east, z south; the city is the old 800 × 600 one, moved to ORIGIN = (2032, 1984))
```
          x 0      512     1024     1536     2048     2560    3072
z    0    ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
          ~ GULL BAY      THE SPIRE (190 m,       RESERVOIR  ~~
  512     ~ harbour,      transmitter mast)       (lake, 62 m) ~
          ~ cliffs,       serpentine road         ===DAM===    ~
 1024     ~ lighthouse    MILLBROOK village,       river       ~
          ~ HOLLOW WOODS  castle ruin, farms,      valley  POWER ~
 1536     ~ (forest,      windmills, fields         \     STATION~
          ~  logging)     ......................... river        ~
 2048     ~ RED FLATS     truck stop + motel        |  CITY       ~
          ~ quarry, mesas,                          |  (old town,  ~
 2560     ~ airfield,     marsh / estuary       mouth   downtown,  ~
          ~~~ dunes ~~~~~~~~~~~~~~~~~~~~ beach, pier + wheel  docks)~
 3072     ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```
| Region | What is there | Flag (seen from far) | For play |
|---|---|---|---|
| The city | unchanged districts, a ring road round it, a quay along the docks | towers, cranes | everything so far |
| Sunny Strand | promenade, beach, pier with a Ferris wheel, huts | the wheel | deals at the beach, a hideout under the pier |
| Power station | halls and two cooling towers on the river | steam towers | a heist target later |
| River Vlna | from the dam south to the sea, west of the city; 3 bridges | | the chokepoint between city and county |
| Kettle Dam | a 60 m concrete wall, the lake behind, a road along its crest | the dam | escape route, a drop |
| The Spire | the mountain: serpentine road to a summit with a mast and lookout | the mast, red lights at night | races down, a lookout |
| Millbrook | village on a pad: church, pub, rows, petrol station; farms round it | church spire, castle ruin | grow-op barn, a country bank |
| Farmland | wheat, rapeseed, meadows, hedges, poplar lines, windmills | windmills | quiet roads, drops |
| Hollow Woods | spruce and broadleaf forest on hills, a logging camp, cabins | | cook lab cabin, body dumps |
| Gull Bay | harbour town in a cove, cliffs, lighthouse on the point | lighthouse | smuggling by boat later |
| Red Flats | dry ochre badland: mesas, quarry pit with terraces, dunes, old airfield, a race track | quarry crane, control tower | drug flights, races, the quarry |
| Truck stop | motel, petrol, diner on the west highway | sign mast | hijacks |

## Roads
- A ring round the city joins every street end; highways leave it west (bridge, truck stop, Red Flats),
  north (power station, dam, Millbrook) and along the coast.
- Engine roads are straight and axis-aligned with an 8 % grade at most, so hills are climbed by
  serpentines (legs along the contour joined by hairpins). Bendy roads wait on the engine's angled
  roads (in progress on `feat/angled-roads`).
- Gravel tracks to the quarry, the logging camp, the ruin and the farms; a pier and promenade.

## How it is built
- `IslandTerrain` (extends TerrainShape): a base height grid built from region shapes (coast, peaks,
  plateaus, valleys, the quarry pit) sampled bicubically, plus the engine's noise, cuts and pads. Fast
  per post, so streaming keeps its budget.
- The sea: one flat surface at SEA_LEVEL out to the horizon and a flood volume; the river and the
  reservoir are engine waters (bridges for free).
- `WorldMap` builds the layout: the city's layout moved to ORIGIN, the ring, roads, towns, fields, forests,
  hedges; `Landmarks` builds the flags (mast, towers, wheel, pier, dam, lighthouse, church, windmills,
  castle, quarry, airfield) game-side; `LandLook` colours the ground by region (sand, ochre, rock, snow
  line); `FarLand` is a coarse mesh of the whole island so mountains show past the streaming radius.
- `tools/map_preview.gd` renders the height map, water and roads to a PNG for quick iteration.

## Tasks
1. Island terrain, sea, city moved to ORIGIN (places, jobs, tests follow), far land, land colours.
2. Ring road and highways, serpentine, bridges; traffic and police drive them.
3. Towns: Millbrook, Gull Bay, truck stop, farms, power station, airfield, quarry.
4. Countryside: forests, fields, hedges and poplars; scatter (rocks, shrubs, reeds) game-side.
5. Landmarks.
6. The map screen and HUD know the regions; a "county" district for prices and heat.
7. Fog and draw distance so the flags read; perf check at LOW.
8. Tests: layout validates, every road joins the network, places stand on land, terrain builds in budget.

## Progress
- 2026-12-08: built. The engine addon pulled to 12c3877 (terrain, rivers with bridges, countryside); the city
  moved to ORIGIN (every District constant in world metres, `district_at` clamps the county to the nearest
  district, `place_name` gives the HUD a region); `IslandTerrain` (base grid, plateaus and pits per post,
  corridors that cut and fill for the serpentine and the dam road); `WorldMap` (coast, shapes, waters, pads,
  ring road, highways, three bridges, the Spire's serpentine at 7.5 %, the dam loop down to the power station);
  `IslandPlaces` (Millbrook, Gull Bay, truck stop, power station, airfield, quarry, four farms, logging camp,
  raceway, cape villa, campsite, beach, 12 woods, ~60 fields, poplar lines and hedges, 6 ramps, 12 named spots);
  `IslandLook` (sea and flood volumes, land colours, far land); the map and minimap paint the island; players
  who wade too deep are put back on the shore. `Landmarks` (16 kinds: mast, cooling towers, chimney, ferris
  wheel, lighthouse, church, castle ruin, turbines, dam, water tower, control tower, silos, sign mast, piers,
  boats, crusher; `tests/unit/test_landmarks.gd`) and `IslandProps` (petrol canopy, pool), always loaded;
  eight hidden pickups (armour on the summit, a rifle in the castle...). `tests/unit/test_world_map.gd`.
- Fixed from the screenshots: plateaus filled the river's valley back in below the dam (valleys now carve
  plateaus too); the quarry dug under the sea's plane, which runs under the whole island, and flooded (a test
  now checks no dry land dips under it); Gull Bay's cove reaches the quay; grass varies in meadow patches.
- Second pass: `IslandScatter` streams boulders (mountain, coast), red rocks and cacti (Red Flats), reeds
  (marsh, riverbanks) and hay bales (meadows) per cell, a few rows a frame (a whole cell is ~14 ms on a slow
  CPU); `IslandRoadside` puts telegraph poles with three wires along every country road and guardrails where
  a road's edge drops away. New places: Fort Point (an old fort on a sand spit off the south coast), the Vlna
  drive-in, Dry Creek trailer park, the ridge observatory, a garage on the power station road; lifeguard huts
  and umbrellas on the beach, sea stacks off the cliffs, a café and benches at the summit; green direction
  signs with distances at the junctions; the map names the island's places.
- Lost cash (`LostCash`, `LostCashJob`): 25 bags of the old gang's notes hidden where only the curious go
  (the summit, the castle, the fort, the quarry floor, behind the drive-in's screen...); $300 each, $7500
  for the last; walking into one claims it for the whole crew.
- Ponds (three pools on Ferry Marsh, Hollow Pond in the woods, a farm pond); 47 street cars parked on the
  island's yards, quays and lots (`IslandPlaces.add_slots`); `IslandSounds`: wind rising with height, surf
  near the coast, cicadas on the Red Flats by day. Light planes on the old airfield's apron and a crashed
  one on the Red Flats; a jetty and rowing boat on Hollow Pond; the drive-in screen glows after dark. Far
  land builds a chunk a frame after start. `tools/map_poster.gd` draws the island from above, coloured by
  land type with every region named (`godot --path . -s tools/map_poster.gd -- --out=<dir>`).
- Far hills kept their colour: the far land's vertex colours are sRGB (they read as linear, washed pale), and
  the day fog is 0.0005 (0.0009 whited out everything past ~800 m on a 3 km island).
- Cost: a mountain cell bakes in ~75 ms over ~9 steps, its worst step ~12 ms (the engine's own limit); the
  layout builds in ~0.9 s.
- Engine requests: angled roads (in progress there) to replace the serpentine's right angles; a terrain
  material hook (Come Up overrides the chunk meshes' material on node_added); ROWS_PER_STEP adaptive to cost;
  `EstateLayout.validate` costs ~0.5-0.9 s at start with the island's props (props x footprints x roads);
  `WorldBuilder._lift` bakes a terrain cell for every pickup at start (each island pickup ~75 ms).
- 2026-12-09: angled roads. The engine copied in at main d0a96c3 (working tree; publish the `addon` branch and
  pull the subtree to make it official). `WorldMap.road` takes legs at any angle; `WorldMap.bend` rounds a
  line's corners into arcs (legs of 6 m+ turning 15° at most, so lanes run on through) and keeps corners on
  another road sharp as junctions. Curved: the Spire's hairpins (radius 28 m: wider made the climb 8.2 %), the
  dam roads, the raceway (an oval now), the spit, lighthouse, quarry, airfield and logging tracks.
  `IslandRoadside` puts poles every 40 m along slanted legs (none on a curve's short legs); the map stamps
  slanted roads instead of filling their bounding box. The highways and the middle road stay straight:
  towns and places line them.
- Winding country roads: the west coast road swings in and out with the shore (straight where the middle
  road, the signpost and the observatory and trailer park tracks meet it), the power station road bends
  past the drive-in's hill, and the middle road wanders through Hollow Woods west of the poplars.
  `tools/map_preview.gd` stamps slanted roads. Terrain showed through a road's edges on slopes; fixed in the
  engine (678cd58).
- Hollow End: the first hamlet of polygon buildings (`EstateLayout.outlines`, engine b7cf44e). Cottages
  stand along the middle road's bend west of the poplars, turned square to the road whatever its angle,
  set back 4-9 m. They go only where they clear roads, buildings, pads, paved areas, woods, fields,
  landmarks and each other (`IslandPlaces._hamlet`, reusable for any stretch of road).
- Three hamlets now (`IslandPlaces.HAMLETS`, each a region name): Hollow End, Ashgrove on the power station
  road's bend, Saltby on the west coast road's last swing. One house in five lots is left empty, gaps of
  10-30 m; mostly single storeys in whitewash, ochre, pale blue, sage, salmon or grey render under clay,
  brown or slate roofs, with a garden tree or two behind.
- Millbrook's Back Lane: a curving lane from the cross street's east end round to the middle road, with
  cottages along it (`IslandPlaces.MILLBROOK_LANE`). Fields keep off every hamlet's rect.
- Gull Bay's Upper Lane: from the harbour street's east end up behind the rows and round to the west coast
  road (`IslandPlaces._on_nearest_road` finds where it meets a curved road), cottages on both sides.
- Ragged woods: each wood's rect is cut into 20 m squares on a grid from the origin, the inner ones kept,
  those within 70 m of the edge kept where noise says (`IslandPlaces._ragged_wood`), each row's runs one
  forest. Trees stand on their own world grid, so the pieces meet without seams; the woodland tint
  (`IslandLook._woodland`) looks the squares up in a set. The cape road winds along the east cliffs too.
- The Millbrook road south swings across the fields, straight through the village and past the two farm
  tracks; its poplars follow it (`WorldMap.millbrook_road`, `IslandPlaces._beside`).
- The north road sweeps west and back twice (straight past its signposts, over the river and by the
  drive-in), and the south coast road skirts the marsh pools west of the river's mouth. Left straight: the
  west highway, the middle road east of the poplars and the city's own streets.
- Every hamlet has a chapel: whitewashed, slate roof, gable and spire to the road, on the free lot nearest
  the hamlet's middle (`IslandPlaces._lot` makes lots for chapel and cottages alike).
- The middle road east of the poplars bows north between the north road and the dam turning and south
  before Millbrook; both poplar rows follow it (`WorldMap.middle_road`, `_beside` on either axis). Only the
  west highway and the city's streets stay straight.
- The west highway swings between its turnings (straight over the river, past the truck stop, at every
  junction and signpost): no long straight road is left outside the city. Telegraph poles now run down
  whole chains of legs (`IslandRoadside.pole_lines`: roads that are the only two meeting at a point and turn
  under a bend's most), a pole every 40 m, so the wires carry on unbroken round curves instead of breaking
  at every leg.
- Engine copied in at af0238c (working tree; roads, their paint, pavements and kerbs lie on the terrain mesh, so grass no longer
  shows through on slopes or junction blends): `WorldMap.ground_at` reads `TerrainShape.rough_height_at` (the
  private `_banks`/`_channel` it called changed shape); the engine's new DistantGround is off
  (`l.distant_ground = false`, engine 3ea257d), since `IslandLook.far_land` (the island's colours, 1.5 m
  down) fought it a metre apart in stripes.
- Flaky: `test_the_bus_drives_its_round_and_waits_at_a_stop` fails about one run in three (the bus moves
  under a metre in twenty seconds); it failed once before the hamlets too, right after the engine sync. When
  it passes the bus drives 66 m, waits its stop out and goes on. Looks like a start-up race (cells streamed on
  threads), not the layout; not yet chased down.
- Screenshots off-screen: `xvfb-run -a -s "-screen 0 1280x720x24" env -u WAYLAND_DISPLAY godot
  --rendering-driver opengl3 --path . -s tools/shot_probe.gd ...` (llvmpipe, the Compatibility look).
- Concept for the next island (5 x 5 km, five cities, game layer): `~/come-up-map/concept3.gd`, outside the
  repo; renders `island_concept_v3_map.jpg` and `_game.jpg`.
