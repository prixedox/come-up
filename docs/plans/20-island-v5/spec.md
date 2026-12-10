# 20. The 5 km island: build spec from concept v3

Source: `~/come-up-map/concept3.gd` (1567 lines, a 2D drawing script, outside the repo), rendered as
`~/come-up-map/island_concept_v3_map.jpg` and `island_concept_v3_game.jpg`. This doc restates every shape,
way and place it draws, in metres. It specifies the island only. It does not plan the build.

## Units and conventions
- Concept units are a 3072 frame. Metres = units x K, K = 5120 / 3072 = 1.6667 (concept3.gd:6). Every number
  below is rounded to whole metres. Radii and lengths are converted the same way.
- Axes are the current game's: x east, z south, origin at the north-west corner of a 5120 x 5120 m square
  (concept y down = world z). Current island: `WorldMap.SIZE := Vector2(3072, 3072)` (world_map.gd:9).
- Headings (street seeds) are radians in the same frame: direction = (cos h, sin h) in (x, z). 0 = east,
  PI/2 = south.
- Settlement knobs (`seg`, `gap`, house `w`/`d`) are in drawing pixels (concept3.gd:773-858). 1 px = K / S =
  5120 / 2200 = 2.327 m. They are converted below, but they are the drawing's density. Read them as character,
  not as literal block sizes (see Risks).
- Cell = the 10 x 10 callout grid square (see Callout grid).
- Measured headless with a throwaway script that extends concept3.gd (footprints, areas, lengths, river
  crossings). Measured numbers are marked "measured".

## Size
- Main island: 18.2 km² land, coast 27.2 km long (measured; the side note says 18 km², concept3.gd:1548).
  The current island is ~6 km² (docs/plans/19-island-map.md "Size"). That is 3x the land and 2.8x the square.
- Isles add ~0.45 km² (table below).

## Coast (concept3.gd:25-57)
A closed outline, clockwise from the Gull Peninsula. Points are Catmull-Rom smoothed when drawn
(`pts`, concept3.gd:360), with a few metres of ragged noise (`ragged`, concept3.gd:384).

| Section (comment in file) | Index | Points (x, z) m |
|---|---|---|
| Gull Peninsula | 0-4 | (500, 383) (700, 300) (933, 383) (1067, 700) (1167, 1067) |
| Gull Fjord: head, east shore | 5-8 | (1267, 1317) (1367, 1000) (1333, 583) (1433, 333) |
| North coast (Northbank beach) | 9-11 | (1833, 292) (2250, 225) (2583, 333) |
| Smugglers' Bay | 12-17 | (2700, 500) (2750, 833) (2867, 1050) (3033, 1017) (3117, 750) (3167, 433) |
| North coast to the Cape | 18-19 | (3417, 333) (3750, 417) |
| The Cape arm, out and back | 20-29 | (4083, 533) (4417, 400) (4667, 200) (4917, 133) (5058, 275) (4942, 442) (4717, 558) (4500, 733) (4283, 950) (4200, 1183) |
| Cape Sound shore, Cape Heights | 30-34 | (4367, 1367) (4667, 1417) (4925, 1583) (4975, 1917) (4833, 2167) |
| East Bay | 35-41 | (4633, 2250) (4333, 2308) (4133, 2467) (4167, 2708) (4417, 2833) (4767, 2858) (4975, 3083) |
| The City's peninsula, Sunny Strand | 42-48 | (5017, 3500) (4992, 4083) (4925, 4583) (4800, 4842) (4500, 4933) (4083, 4992) (3750, 4917) |
| Vlna delta (river mouth) | 49-51 | (3533, 4992) (3333, 5058) (3167, 4975) |
| Salt Inlet: east shore, head, west shore | 52-62 | (2967, 4833) (2833, 4417) (2733, 4000) (2667, 3583) (2550, 3267) (2433, 3167) (2333, 3267) (2283, 3667) (2217, 4083) (2117, 4500) (2000, 4833) |
| Ember Sound | 63-67 | (1667, 4800) (1417, 4633) (1167, 4433) (933, 4283) (667, 4283) |
| Lantern Spit, hooked | 68-75 | (417, 4383) (200, 4517) (117, 4383) (300, 4183) (250, 3917) (150, 3667) (100, 3333) (250, 3133) |
| Hollow Bay | 76-81 | (550, 3108) (800, 2975) (875, 2700) (733, 2450) (467, 2367) (200, 2442) |
| West coast north | 82-88 | (100, 2167) (158, 1833) (92, 1500) (250, 1300) (383, 1150) (333, 833) (300, 583) |

Named water (labels, concept3.gd:211-219): Gull Fjord (deep inlet between the peninsula and Gullhaven,
head at (1267, 1317)); Smugglers' Bay (2933, 700), sea caves; East Bay (4500, 2500), port and oil jetty;
Hollow Bay (500, 2700), sheltered; Salt Inlet (2383, 4317), a 1.7 km sea inlet whose head is at
~(2400, 3200); Ember Sound between the south-west coast and Ember Isle; Cape Sound (comment only, line 37)
between the Cape arm and Cape Heights. Shallows: four bands 52/32/16/6 px out from the coast (121, 74, 37,
14 m), 60 % of that round isles (concept3.gd:466-469).

### Isles (concept3.gd:59-68)
| Isle | Place | Outline (x, z) m | Box (measured) | Area |
|---|---|---|---|---|
| ember | Ember Isle, volcano, Ashford | (433, 4767) (550, 4567) (800, 4600) (1067, 4667) (1267, 4800) (1200, 5000) (933, 5075) (633, 5067) (450, 4967) | 850 x 523 | 34.4 ha |
| gull | Gull Isle, island prison | (117, 133) (300, 83) (450, 167) (367, 283) (167, 275) | 341 x 212 | 5.7 ha |
| rook | Fort Rook, sea fort | (2483, 4975) (2567, 4933) (2633, 4983) (2567, 5042) | 150 x 108 | 1.1 ha |
| key1 | Coral Keys | (4917, 4967) (5017, 4917) (5083, 4983) (5000, 5050) | 166 x 133 | 1.5 ha |
| key2 | Coral Keys | (4700, 5033) (4800, 5008) (4833, 5083) (4733, 5100) | 139 x 96 | 1.1 ha |
| seal | Seal Rocks | (5050, 550) (5092, 533) (5100, 583) (5058, 600) | 54 x 69 | 0.3 ha |
| monk | Monk Isle, monastery, inside Mirror Lake | (1333, 1733) (1383, 1717) (1408, 1758) (1358, 1783) | 75 x 68 | 0.4 ha |

Several isles reach past 5080 m (Coral Keys to 5102, Seal Rocks to 5102). The 5120 square has under 40 m
of sea past them.

### Beaches (concept3.gd:69-78)
Drawn 14 px (~33 m) wide along the coast.
| # | Where | Line (x, z) m |
|---|---|---|
| 0 | Northbank, north coast | (1833, 292) (2250, 225) (2583, 333) |
| 1 | Smugglers' Bay head | (2867, 1050) (3033, 1017) (3117, 750) |
| 2 | Sunny Strand, the City's south shore | (4800, 4842) (4500, 4933) (4083, 4992) (3750, 4917) |
| 3 | Ember Sound shore (Ship Graveyard) | (1667, 4800) (1417, 4633) (1167, 4433) |
| 4 | Salt Inlet head, west shore (Saltby) | (2667, 3583) (2550, 3267) (2433, 3167) |
| 5 | Hollow Bay, Baywater | (550, 3108) (800, 2975) (875, 2700) |
| 6 | Lantern Spit hook (Beacon) | (417, 4383) (200, 4517) (117, 4383) |
| 7 | East Bay head (Harbourside) | (4133, 2467) (4167, 2708) (4417, 2833) |

### Cliffs (concept3.gd:79-86)
| # | Where | Line (x, z) m |
|---|---|---|
| 0 | Gull Peninsula north | (300, 583) (500, 383) (700, 300) (933, 383) |
| 1 | Cape tip, lighthouse | (4667, 200) (4917, 133) (5058, 275) (4942, 442) |
| 2 | Cape Heights seaward face | (4667, 1417) (4925, 1583) (4975, 1917) (4833, 2167) |
| 3 | Lantern Spit, west | (250, 3917) (150, 3667) (100, 3333) (250, 3133) |
| 4 | Gull Fjord west wall | (1067, 700) (1167, 1067) |
| 5 | Gull Fjord east wall | (1367, 1000) (1333, 583) |
| 6 | West coast, Westcliff | (100, 2167) (158, 1833) (92, 1500) |

## Relief

### Massifs (concept3.gd:118-127)
The drawing gives only two heights: the Spire 380 m and Ember Isle 260 m (PLACES, concept3.gd:211, 216). The
others are proposed here. The drawing's hill shade raises each massif by 0.8 x its outline radius in
arbitrary units (concept3.gd:1373-1380, 1409). Scaled so the Spire is 380 m, that gives the "drawing ratio"
column; it is too tall for play, so the proposal is lower.

| Massif | Summit (x, z) m | Cell | Outline radius | Drawing ratio | Proposed | Outline (x, z) m |
|---|---|---|---|---|---|---|
| The Spire | (2033, 800), Radio Mast | D2 | 675 | 380 (given) | **380 m** | (1500, 550) (1833, 400) (2250, 383) (2600, 600) (2667, 1033) (2467, 1267) (2100, 1333) (1700, 1267) (1467, 1000) |
| Castle Hill | (2883, 1650), Castle Ruin | F4 | 239 | 135 | 90 m | (2667, 1550) (2933, 1467) (3083, 1650) (2933, 1833) (2700, 1767) |
| Cape Heights | (4667, 1800), Giant Statue | J4 | 543 | 306 | 180 m | (4267, 1433) (4833, 1467) (4917, 1917) (4633, 2150) (4333, 2067) |
| Hollow Woods hills | (550, 1767) | B4 | 486 | 273 | 150 m | (200, 1433) (667, 1367) (933, 1583) (867, 2083) (500, 2250) (200, 2000) |
| Kettle hills | (3583, 867) = lake centre | G2 | 604 | ring | rim 150 m, lake ~70 m | (3167, 550) (3967, 500) (4117, 1000) (3967, 1333) (3250, 1333) |
| Gull Peninsula hills | (700, 700) | B2 | 406 | 229 | 130 m | (500, 417) (867, 383) (1000, 800) (833, 1083) (467, 1000) |
| Ember volcano ("ash") | (833, 4800) | B10 | 433 | 260 (given) | **260 m** | the whole Ember Isle outline |

- Kettle hills are a ring: a lake lies within 80 units of the summit, so the shade raises a rim round it
  (concept3.gd:1377-1380, 1409). The current reservoir is at 62 m with a 68 m crest (world_map.gd:50, 58).
- The Spire's outline holds Gullhaven's east edge, the Ski Lodge (1833, 550), the Ridge Observatory
  (1700, 933) and Pinecrest's ground at its foot (1750, 1500).
- Base land: 10 ± 22 units of noise (concept3.gd:1406). Proposed: lowland 5-25 m, farmland rolling 10-40 m.

### Volcano and lava (concept3.gd:591-607, 105)
- Crater at (833, 4800): dark rim 63 x 50 m radii, glowing lava lake 37 x 27 m, hot core 17 x 12 m. Smoke
  drifts north-east.
- Ash bands at 85/65/45/28 % of the way from summit to shore.
- Lava flows, both from the crater: (833, 4800) (933, 4933) (1000, 5050) south-east to the sea;
  (833, 4800) (667, 4917) (550, 5033) south-west to the sea.
- Forest on its north-west flank (FORESTS #8). Ashford village on its south foot (town seed 9).

### Mesas (concept3.gd:101-102)
Ellipses with ry = 0.7 rx, turned 0.4 rad. The shade adds a flat top of 45 units (concept3.gd:1411).
Proposed 30-45 m tall with steep sides.
| Centre (x, z) m | Cell | Radii m | Near |
|---|---|---|---|
| (933, 3833) | B8 | 108 x 76 | Dry Creek Canyon |
| (2083, 4133) | E9 | 75 x 52 | Fort Sable |
| (400, 4133) | A9 | 83 x 58 | Dish Array |
| (1767, 4267) | D9 | 117 x 82 | Rocket Range |
| (867, 3267) | B7 | 58 x 41 | Copper Mine |
| (417, 3667) | A8 | 75 x 52 | Trailer Park |

### Crater, canyon, salt pan, sinkhole
- Starfall Crater (concept3.gd:103, 532-534): centre (667, 3817), radius 117 m, rim to 140 m; bowl floor
  offset 10 m south-east. Shade: rim +35, floor -30 units (concept3.gd:1412-1413). Proposed: rim 25 m above the
  plain, floor 15 m below it, and never below sea level (the current quarry flooded, plan 19 "Fixed").
- Dry Creek Canyon (concept3.gd:104, 535-537): (1067, 2933) (1000, 3167) (1133, 3417) (1033, 3667)
  (1167, 3917) (1100, 4167), 1.3 km. Drawn 47 m wide at the top, 21 m floor. Proposed 20-30 m deep. An arch
  near (1100, 3800) (PLACES). It runs under Route 1 near its north end and near ROADS #6 at its south end
  (check: crossings need bridges).
- Salt Pan (concept3.gd:100, 522-525): ellipse at (1367, 3883), radii 367 x 200 m, turned 0.15. A raceway
  oval on it: centre (1317, 3900), radii 250 x 100 m, turned 0.15, track drawn ~9 m wide.
- The Pit sinkhole (concept3.gd:659): (700, 1933), radius 30 m, in Hollow Woods.

## Land cover
| Zone | Line | Outline (x, z) m |
|---|---|---|
| Desert (Red Flats), cut to the coast | 95-96 | (250, 3133) (800, 2983) (1083, 2867) (1500, 2933) (2000, 3000) (2333, 3267) (2250, 4000) (2033, 4833) (1667, 4833) (1167, 4433) (667, 4267) (100, 4417) (100, 3333) |
| Farmland (Millbrook Vale) | 97-98 | (1500, 1967) (1917, 1867) (2417, 1917) (3000, 2083) (3167, 2500) (3000, 2933) (2500, 3033) (2000, 2983) (1583, 2833) (1433, 2417) |
| Marsh (Ferry Marsh, delta) | 99 | (2867, 4267) (3133, 4133) (3267, 4417) (3467, 4833) (3250, 5000) (3000, 4867) (2833, 4500) |
| Vineyard | 128 | rect (3667, 2417) size 283 x 317, rows 33 m apart, slanting |

- Desert edge fades over two halos of 35 and 70 m (concept3.gd:513-516). The desert is everything south-west
  of Baywater to Ember Sound and the Salt Inlet's west shore: 3.3 km² (raw outline, before the coast cut).
  Farmland outline 1.6 km², marsh 0.3 km².
- Farm fields: 420 random quads 67-150 x 47-100 m inside the zone, kept 183 m clear of Millbrook's centre
  (concept3.gd:543-555), turned by a smooth field (`0.5 sin(x 0.004) + 0.4 cos(z 0.005)`), 8 colours
  (wheat, olive, rape...). 60 hedgerows 67-150 m long. Orchards (7 x 5 trees, 20 m apart): (2750, 2500),
  (1667, 2083), (2417, 2833) (concept3.gd:562-565).
- Meadow (default land) is everything else green.
- Golf (Cape Heights, concept3.gd:129): fairways (4750, 1917)-(4833, 2083), (4867, 1667)-(4833, 1867),
  (4500, 2000)-(4667, 2100), greens at the second point.

### Forests (concept3.gd:106-116)
| # | Name (from the map) | Outline (x, z) m |
|---|---|---|
| 0 | Cape woods, west of the Cape arm | (4267, 933) (4500, 833) (4700, 933) (4667, 1200) (4417, 1267) (4267, 1133) |
| 1 | Hollow Woods | (167, 1367) (583, 1267) (1067, 1433) (1133, 1667) (1067, 2167) (867, 2333) (500, 2300) (183, 2083) |
| 2 | Gull Peninsula pines | (417, 500) (800, 433) (967, 800) (933, 1167) (550, 1200) (383, 867) |
| 3 | Spire south slope (over Pinecrest) | (1600, 1267) (2083, 1383) (2600, 1300) (2667, 1500) (2250, 1633) (1800, 1600) (1550, 1467) |
| 4 | Kettle west (Cove End) | (3217, 500) (3467, 433) (3333, 700) (3267, 1167) (3150, 1000) |
| 5 | Kettle east | (3883, 633) (4083, 600) (4133, 1033) (3967, 1267) (3833, 1167) |
| 6 | Cape Heights west (Highcliff) | (4300, 1433) (4500, 1467) (4433, 1917) (4267, 2083) (4200, 1750) |
| 7 | Salt Inlet east shore | (2667, 3250) (2833, 3167) (2967, 3500) (2867, 3833) (2733, 3667) |
| 8 | Ember Isle north-west | (533, 4667) (700, 4633) (667, 4833) (500, 4883) |

## Water

### River Vlna (concept3.gd:89-90, 618-630)
From the foot of Kettle Dam south to the sea through Marshport; 4.3 km (measured).
(3583, 1150) (3533, 1367) (3633, 1600) (3533, 1833) (3667, 2033) (3433, 2317) (3550, 2633) (3267, 2967)
(3350, 3417) (3200, 3833) (3133, 4267) (3267, 4667) (3333, 5050).
- Drawn ~28 m wide (12 px outer, 8 px water ~19 m).
- Vlna Gorge: river points 1-5, (3533, 1367) to (3667, 2033), with walls drawn 37 m each side
  (concept3.gd:624-629). Proposed 30-50 m deep, from below the dam to Elm Ford. Label at (3800, 1883).
- Mouth: the Vlna delta between coast points 49-51; the marsh and Marshport's canals (below) are its delta.
- Level: the current river runs at sea level (`RIVER_LEVEL := SEA_LEVEL`, world_map.gd:49).

### Creeks (concept3.gd:91-92)
| # | Line (x, z) m | Length | Reading |
|---|---|---|---|
| 0 | (1333, 1892) (1300, 1583) (1267, 1333) | 562 m | Mirror Lake's outflow north over Fjord Falls (1267, 1267) into Gull Fjord |
| 1 | (2167, 2083) (2417, 1917) (2667, 1967) (2917, 1867) | 831 m | Millbrook brook from Castleton west to near Millbrook; reaches no river or sea (ambiguous) |
| 2 | (833, 2167) (700, 2417) | 283 m | Hollow Woods creek south towards Hollow Bay; stops 50 m short of the shore |

### Lakes (concept3.gd:93-94)
Ellipses: centre, radii, rotation (rad). A shallow ring 10 m wider round each.
| Lake | Centre (x, z) m | Radii m | Rot | Note |
|---|---|---|---|---|
| Kettle Reservoir | (3583, 867) | 317 x 233 | -0.30 | dam on its south side |
| Mirror Lake | (1383, 1767) | 250 x 158 | 0.20 | Monk Isle in it; label at (1383, 1550) |
| Millbrook pond | (1967, 2500) | 43 x 30 | 0 | 200 m west of Millbrook |
| Highcliff tarn | (4583, 1667) | 67 x 42 | 0.50 | beside Highcliff's hotel |

Kettle Dam wall: (3433, 1100) to (3733, 1133), 302 m (concept3.gd:677). Current dam: 270 m span
(world_map.gd:54, landmarks.gd:224).

## Ways

### Road classes
| Class | Const | Line | Drawn | Proposed width (current widths world_map.gd:99-101) |
|---|---|---|---|---|
| Route 1, coast loop | ROUTE1 | 133-138 | 6 px gold | highway 10 m |
| Route 2, island spine | ROUTE2, ROUTE2_N | 139-142 | 5 px orange | highway 10 m |
| Country road | ROADS, EXTRA_ROADS | 143-174, 303-304 | 3 px white | country 8 m |
| Dirt track | TRACKS | 175-183 | dashed brown | track 6 m |
| Footpath / trail | TRAILS | 300-302 | dashed brown (same look as tracks) | path, no cars (proposed) |
| Downhill bike trail | DOWNHILL | 298-299 | dashed red on white | path |
| Railway | RAIL | 184-185 | black, white dashes | single track |

### Route 1, the coast loop (14.4 km measured)
Starts at the City's north edge and ends at its west edge, so with the City's streets it is a full loop.
(4083, 3750) (3950, 3417) (3933, 2967) (3833, 2533) (3883, 2083) (4000, 1633) (4117, 1333) (4000, 833)
(3750, 550) (3417, 700) (3167, 1167) (2900, 1217) (2667, 1033) (2600, 533) (2250, 350) (1833, 400) (1467, 483)
(1000, 600) (750, 733) (433, 1083) (367, 1500) (317, 1917) (500, 2267) (933, 2367) (1067, 2750) (867, 3167)
(567, 3417) (833, 3600) (1333, 3500) (1600, 3317) (1933, 3433) (2283, 3667) (2717, 3717) (3033, 3817)
(3417, 3917) (3833, 4083).
Path: north up the east of the river past Harbourside and the airport, round the Kettle hills, round
Smugglers' Bay, along the north coast past Northbank and Gullhaven, over the Fjord Bridge, down the west
coast through Hollow Woods, through the Bay Tunnel to Baywater, round the Red Flats past Silverton, through
Mirage's south, over the Inlet Bridge and the Vlna Bridge into the City by Riverbend.

### Route 2, the island spine (4.6 km + 170 m)
ROUTE2: (4000, 4550) (3667, 4500) (3333, 4367) (3133, 4133) (2933, 3833) (2750, 3467) (2533, 3083)
(2317, 2750) (2167, 2333) (2183, 1917) (2417, 1600) (2333, 1367) (2500, 1200) (2450, 967).
Saddle Tunnel (2450, 967)-(2600, 717), then ROUTE2_N: (2600, 717) (2633, 550), meeting Route 1 at
(2600, 533). Path: the City's south-west (Southgate), over the Delta Bridge, round the Salt Inlet's head past
Saltby, through Millbrook, up through Fernhill to Spire Pass (label (2600, 1267)), the tunnel, the north
coast.

### Country roads (ROADS, concept3.gd:143-174; EXTRA_ROADS, 303-304)
| # | Line (x, z) m | Length | Joins |
|---|---|---|---|
| R0 | (2167, 2333) (2583, 2417) (3000, 2367) (3433, 2317) (3833, 2533) | 1742 | Millbrook east, Elm Ford (fords the river), Route 1 |
| R1 | (2167, 2333) (1750, 2267) (1367, 2217) (1083, 2167) (933, 2367) | 1354 | Millbrook west, Lakeside, Oakridge, Route 1 at the Bay Tunnel |
| R2 | (2183, 1917) (2500, 1850) (2750, 1800) (3167, 1583) (3533, 1317) (4000, 1633) | 2083 | Route 2, Fernhill, Castleton, below the dam (crosses the river), Route 1 |
| R3 | (2183, 1917) (1950, 1650) (1750, 1500) | 605 | Route 2 to Pinecrest |
| R4 | (1367, 2217) (1300, 1967) (1133, 1700) (1033, 1367) (1467, 483) | 1926 | Lakeside, west of Mirror Lake, Fjord Falls, up the fjord's east shore to Gullhaven |
| R5 | (2167, 2333) (2000, 2667) (1850, 2967) (1600, 3317) | 1139 | Millbrook south, Hay Hollow, Mirage |
| R6 | (1600, 3317) (1367, 3717) (1067, 4083) (700, 4267) (367, 4333) (183, 4433) | 1901 | Mirage, Mesa Springs, to Beacon on Lantern Spit |
| R7 | (1600, 3317) (1750, 3833) (1833, 4333) (1667, 4733) | 1483 | Mirage, Fort Sable, Rocket Range, Old Airfield |
| R8 | (2283, 3667) (2167, 4167) (2033, 4700) | 1063 | Inlet Bridge west end, Westshore, down the inlet's west shore |
| R9 | (2583, 2417) (2833, 2750) (2600, 3033) (2533, 3083) | 882 | R0, Brookside, Saltby |
| R10 | (3000, 2367) (2917, 2833) (3267, 3167) (3583, 3500) (3833, 3917) | 1915 | R0, Sugar Mill, crosses the river ~(3306, 3206), Speedway, City |
| R11 | (3433, 2317) (3583, 1917) (3533, 1750) | 607 | Elm Ford up the gorge to Gorge Halt (crosses the river 3x in the gorge) |
| R12 | (3933, 2967) (4117, 2733) (4267, 2600) | 498 | Route 1 to Harbourside and East Bay ferry |
| R13 | (3950, 3417) (4417, 3467) (4833, 3467) (4917, 4000) (4633, 4167) | 1791 | Route 1, airport south, round Seabreeze to the Docks |
| R14 | (4633, 4417) (4833, 4667) (4500, 4833) (4083, 4883) (3750, 4800) (3583, 4633) | 1714 | Docks, Strand Resort, Sunny Strand promenade, Funland |
| R15 | (4000, 1633) (4333, 1667) (4583, 1567) (4833, 1750) (4750, 2083) (4500, 2217) (4267, 2600) | 2020 | Route 1, Highcliff loop round Cape Heights, Power Station, Harbourside |
| R16 | (4000, 833) (4250, 700) (4500, 550) (4750, 350) (4950, 267) | 1113 | Route 1 out along the Cape arm to the lighthouse |
| R17 | (3750, 550) (3433, 433) (3267, 533) | 538 | Route 1 to Cove End |
| R18 | (2667, 1033) (2833, 833) (2800, 600) | 501 | Route 1 to Smugglers' Cave |
| R19 | (2333, 1367) (2167, 1133) (2250, 933) (2050, 817) | 747 | Route 2 up to the Spire summit (Radio Mast) |
| R20 | (750, 733) (633, 500) (550, 417) | 380 | Route 1 to Pinegate |
| R21 | (317, 1917) (250, 1667) | 259 | Route 1 to Westcliff |
| R22 | (2750, 1800) (2883, 1650) | 201 | R2 to Castle Ruin |
| R23 | (2833, 2750) (3167, 2833) (3267, 3167) | 700 | R9 to Sugar Mill |
| R24 | (1750, 2267) (1667, 2583) (1850, 2967) | 758 | R1, Horse Ranch, Hay Hollow station |
| R25 | (1333, 3500) (1167, 3167) (1133, 2933) | 609 | Route 1 to Redrock |
| R26 | (567, 3417) (333, 3667) (267, 4083) | 768 | Silverton, Trailer Park, Dish Array |
| R27 | (3133, 4133) (3067, 4500) (3133, 4800) | 682 | Route 2 into Marshport |
| R28 | (2717, 3717) (2767, 4000) (2833, 4333) | 628 | Route 1 (Inlet Bridge east), Inlet Rest, down the inlet's east shore |
| R29 | (3533, 1317) (3300, 1267) (3167, 1167) | 407 | below the dam to Route 1 (Ridgeway) |
| X0 | (367, 1500) (700, 1467) (1033, 1367) | 683 | Route 1 to R4 through Hollow Woods |
| X1 | (2933, 4500) (3067, 4500) | 133 | Long Causeway east end to Marshport |
| X2 | (3583, 3500) (3950, 3417) | 376 | R10 to Route 1 |
| X3 | (3267, 3167) (3717, 3250) (3933, 2967) | 826 | Sugar Mill, Drive-In, Route 1 |
| X4 | (2108, 4433) (2017, 4425) | 92 | Long Causeway west end to R8 |

### Tracks (concept3.gd:175-183)
| # | Line (x, z) m | To |
|---|---|---|
| T0 | (1850, 2967) (2167, 3000) | Quarry |
| T1 | (1500, 2000) (1633, 1800) | east of Lakeside to Mirror Lake's east shore |
| T2 | (2583, 2417) (2667, 2083) | off R0 north into the fields |
| T3 | (933, 2367) (750, 2083) (633, 1833) (550, 1767) | Bay Tunnel north to the Sawmill and Hollow summit |
| T4 | (3750, 2417) (3883, 2750) | Vineyard |
| T5 | (1750, 1500) (1667, 1000) (1833, 550) (2050, 817) | Pinecrest up past the Observatory and Ski Lodge to the summit (1.35 km) |
| T6 | (4950, 267) (5050, 283) | lighthouse |
| T7 | (1067, 4083) (1367, 3883) | Salt Pan raceway |
| T8 | (700, 4267) (667, 3817) | Starfall Crater |
| T9 | (2033, 4700) (1750, 4533) | Old Airfield |
| T10 | (3067, 4500) (2833, 4750) | Marshport west, delta |
| T11 | (3583, 4633) (3417, 4833) | Funland to the delta shore |
| T12 | (1000, 3667) (1133, 3417) (1033, 3167) | along Dry Creek Canyon |
| T13 | (1467, 1000) (1500, 800) | Fish Farm |
| T14 | (2800, 600) (2933, 550) | Smugglers' Bay shore |
| T15 | (4750, 2083) (4917, 2250) | Cape Heights cliff |
| T16 | (767, 4650) (833, 4800) | up the volcano |
| T17 | (250, 1667) (200, 1833) | Westcliff |
| T18 | (2167, 3000) (2333, 3267) | Quarry to Saltby |

### Trails (concept3.gd:300-302)
| # | Line (x, z) m | Length |
|---|---|---|
| P0 | (550, 1767) (433, 2000) (550, 2217) (750, 2300) | 733, Hollow summit to the Fire Lookout side |
| P1 | (633, 1800) (750, 1583) (933, 1500) | 450, Sawmill north |
| P2 | (700, 4267) (933, 4417) (1333, 4367) (1667, 4200) (1833, 4333) | 1283, along Ember Sound past Hot Springs side to the Rocket Range |
| P3 | (267, 4083) (500, 4000) (667, 3817) | 497, Dish Array to Starfall Crater |
| P4 | (2883, 1650) (2833, 1333) (2750, 967) | 697, Castle Ruin north to Smugglers' Cave |

- Spire Downhill (bike, concept3.gd:298): (2050, 800) (2150, 933) (2000, 1033) (2150, 1167) (1967, 1267)
  (2067, 1400) (1867, 1500) (1750, 1617), 1.34 km, Radio Mast to Pinecrest, ~300-360 m drop (~25 %).
- Storm Drain (concept3.gd:305): a concrete channel ~30 m wide through the City to the sea:
  (3833, 3667) (3883, 3883) (3850, 4083) (3917, 4267) (3883, 4500) (3967, 4700) (4033, 4933), 1.32 km.
- Smuggling runs, boat (concept3.gd:306-308): east (4883, 5067) (5100, 4750) (5067, 4417) (4992, 4333);
  north (2750, 967) (2833, 700) (2500, 167) (1500, 200) (1242, 500); south-west (1467, 4917) (1167, 5133)
  (500, 5017) (233, 4500). Some points lie past 5120.

### Railway (concept3.gd:184-185), 5.3 km
(4200, 3750) (4000, 3533) (3800, 3033) (3733, 2500) (3600, 2083) (3167, 1967) (2700, 2100) (2250, 2300)
(1950, 2600) (1833, 2933) (1583, 3250) (1167, 3400) (750, 3500).
From the City's north (Northside) up the river's east side, over the Gorge Trestle, west through Millbrook,
south-west past Mirage to the Copper Mine. Eight stations (SPOTS "station", concept3.gd:285-286): (4117, 3667)
City/Northside, (3800, 3033) Vineyard, (3600, 2083) Gorge Halt, (3167, 1967) Castleton, (2250, 2300)
Millbrook, (1833, 2933) Hay Hollow, (1583, 3250) Mirage, (750, 3500) Copper Mine. Fast travel.

### Tunnels, cable car, ferries
- Saddle Tunnel (2450, 967)-(2600, 717), 292 m, Route 2 under the Spire's east shoulder.
- Bay Tunnel (933, 2367)-(1067, 2750), 406 m, Route 1 under Hollow Woods' south end to Baywater.
- Cable car (concept3.gd:187): Pinecrest (1750, 1500) to the summit (2033, 817), 739 m, ~360 m rise.
- Ferries (concept3.gd:188-189):

| # | Line (x, z) m | Length | Run |
|---|---|---|---|
| F0 | (4083, 5000) (3000, 5100) (1500, 5100) (1167, 4983) | 2952 | Sunny Strand pier to Ember Isle (Ashford) |
| F1 | (1467, 433) (833, 200) (450, 183) | 1061 | Gullhaven to Gull Isle ("prison boat") |
| F2 | (4267, 2600) (4583, 2500) (5050, 2500) | 800 | Harbourside to the Oil Rig |
| F3 | (4083, 5000) (4833, 5100) (4983, 5000) | 955 | Sunny Strand pier to Coral Keys |

### Bridges (concept3.gd:190-193)
| Name | From | To | Span | Over |
|---|---|---|---|---|
| Fjord Bridge | (1433, 500) | (983, 617) | 465 m | Gull Fjord mouth, Route 1 |
| Inlet Bridge | (2283, 3667) | (2717, 3717) | 436 m | Salt Inlet, Route 1 |
| Gorge Trestle | (3533, 2067) | (3733, 2033) | 203 m | Vlna Gorge, the railway (drawn black) |
| Vlna Bridge | (3233, 3883) | (3467, 3933) | 239 m | the Vlna, Route 1 (see Ambiguities: off the river) |
| Delta Bridge | (3100, 4167) | (3267, 4267) | 194 m | the Vlna, Route 2 |
| Ember Causeway | (1067, 4433) | (1000, 4633) | 211 m | Ember Sound to Ember Isle |
| Long Causeway | (2108, 4433) | (2933, 4500) | 828 m | Salt Inlet's mouth, Mirage side to Marshport |

Unnamed river crossings (measured; the drawing adds small bridges, concept3.gd:1303-1325; the side note
says 13 bridges in all): Route 1 at (3194, 3856); R0/R11 at Elm Ford (3433, 2316); R2 below the dam
(3534, 1317); R11 in the gorge at (3447, 2281), (3584, 1908), (3547, 1775); R10 at (3306, 3206); X3 at
(3295, 3173).

## The five cities
Each is a footprint merged from lumpy blobs (`_blob`, radius wobbles by harmonics 2-6 with seeded
amplitudes up to 0.3/(k-1), concept3.gd:703-714), cut to the coast, then streets grown from seeds
(concept3.gd:773-822) and houses along them. Blobs: centre (x, z) m, radii m, rotation rad. Footprints were
measured with the same seeds.

### The City (concept3.gd:904-987), six districts, ~101 ha
Hull of all districts x 3720-4975, z 3671-4721 (1255 x 1050 m), centroid (4243, 4170). `CITY` rect
(concept3.gd:87) = (3833, 3750) size 800 x 800 m, but it is never drawn. Core (4283, 4100). Label
"THE CITY, six districts" at (4267, 4283). Districts are grown in order, each clipped against the ones
before (concept3.gd:954-978).

| District | Blobs (centre, rx x rz, rot) | Seeds (from, headings) | Footprint (measured) | Character (drawing knobs in m) |
|---|---|---|---|---|
| Downtown | (4283, 4100) 220x163 0.3; (4400, 4000) 134x115 0 | (4283, 4100): 0.15, 1.72, 3.29, 4.86 (a cross) | x 4077-4534 z 3862-4287, 14.4 ha | towers on long, near-straight avenues crossing almost square; street seg 33 m, gap 30 m; towers 23-37 x 21-33 m; greys; plaza radii 47 x 33 m at (4217, 4050) |
| Old Town | (3983, 4067) 220x163 -0.3; (3883, 3917) 134x115 0.5 | (4000, 4067): 0.3, 2.0, 3.6, 5.0 | x 3720-4155 z 3813-4252, 12.6 ha | oldest part, crooked lanes, red roofs; seg 16 m, gap 16 m; houses 9-16 x 8-13 m; depth 4 branching |
| Eastside | (4583, 3883) 192x153 0.4; (4500, 3758) 125x96 0 | (4567, 3883): 0.6, 2.2, 3.8 | x 4346-4805 z 3671-4043, 10.4 ha | housing-project slabs on stiff straight streets; seg 28 m, gap 28 m; slabs 35-49 x 12-14 m |
| The Docks | (4817, 4317) 288x153 0.3; (5133, 4383) 317x133 0.1 | (4767, 4317): 0.3, 1.9, 3.4 | x 4538-4975 z 4125-4501, 11.3 ha | warehouses and containers down to piers with cranes on the east shore (concept3.gd:990-1002); seg 30 m; sheds 33-51 x 16-26 m |
| Crown Hills | (4100, 3817) 230x115 -0.15; (4300, 3817) 134x96 0.3 | (4117, 3817): 0, 3.1 | x 3861-4377 z 3691-3923, 7.7 ha | big villas with pools (60 %) on lanes winding round the hill; seg 23 m, gap 28 m; villas 19-26 x 14-21 m |
| Southgate | (4083, 4433) 288x153 0.2; (4483, 4467) 249x163 -0.3; (4283, 4617) 192x115 0 | (4267, 4467) 0.1, 3.2; (4117, 4433) 1.4; (4483, 4483) 1.7 | x 3800-4741 z 4245-4721, 27.1 ha | suburbs, cul-de-sacs and loops; seg 21 m; houses 12-16 x 9-14 m, 20 % pools; park radii 67 x 42 m at (4483, 4333); stadium (4000, 4400) 40 x 27 m radii |

Boulevards tying the districts (drawn with 22-unit wobble, concept3.gd:908-913):
(4200, 4033) (4067, 3958) (3817, 3883); (3833, 4333) (4083, 4233) (4267, 4367) (4350, 4200);
(4350, 4117) (4483, 3933) (4650, 3717); (4400, 4167) (4650, 4233) (4983, 4367);
(4033, 4667) (4133, 4500) (4267, 4367); (4500, 4683) (4483, 4500) (4650, 4233).
Sunny Strand pier: from (4075, 4917) south ~100 m, ~19 m wide; Ferris wheel at its head (4082, 5025)
(concept3.gd:985-986). TV Tower (4200, 3883), Stadium (4000, 4400).

### Gullhaven (concept3.gd:1006-1026): old harbour city, crooked lanes
- Footprint x 1332-1960, z 444-994 (627 x 550 m), 22.4 ha, centroid (1657, 723) (measured). Seed 2002.
- Blobs: (1500, 550) 200x125 0.2; (1633, 733) 133x200 -0.4; (1800, 550) 142x92 -0.3; (1500, 867) 100x142 0.5;
  (1767, 867) 92x75 0.
- Seeds: (1400, 550) headings 0.15, 0.95, 1.6; (1633, 750) headings -1.1, 2.3, 0.4.
- Harbour basin (1367, 542), 70 x 50 m, with three jetties west into Gull Fjord. Citadel: a pentagon of
  radius ~40 m at (1825, 758), above the town on the Spire's flank.
- Knobs as Old Town: seg 16 m, gap 16 m, houses 9-16 x 8-13 m, up to 360 streets, depth 4. Red roofs and
  cream render. Sits on the slope from the fjord up the Spire's west side.

### Mirage (concept3.gd:1030-1054): neon desert city on the Strip
- Footprint x 1157-2259, z 2932-3657 (1102 x 725 m), 36.9 ha, centroid (1729, 3312). Seed 3003.
- Blobs: (1367, 3133) 200x133 0.5; (1617, 3267) 267x167 0.45; (1883, 3417) 217x158 0.6; (2100, 3550) 150x100 0.3;
  (1683, 3067) 142x108 -0.2; (1767, 3550) 133x92 0.1.
- Seeds: the Strip (1267, 3100) heading 0.42 (ESE); (1667, 3308) 2.1; (1917, 3450) -1.0; (1467, 3200) -1.4.
- The Strip is the first street grown: seg 28 m, 70 steps max, near straight (turn 0.07). It bends "where the
  old wash did". Neon-topped casinos 42-70 x 33-51 m (`_house` takes half sizes here, concept3.gd:1047-1050) on both sides every other segment, a sign at its west
  start and a dark pyramid at its east end. Off it: looping suburbs, seg 28 m, gap 23 m, houses 12-19 x 9-14 m,
  sand and tan palette.

### Marshport (concept3.gd:1058-1091): canal city on the delta
- Footprint x 2924-3539, z 4247-4916 (614 x 668 m), 24 ha, centroid (3211, 4609). Seed 4004.
- Blobs: (3133, 4383) 158x133 0.3; (3217, 4617) 233x175 -0.2; (3083, 4817) 200x108 0.15; (3367, 4767) 142x100 -0.5.
- Seeds: (3083, 4367) 0.2; (3292, 4500) 2.9; (3033, 4650) -0.3; (3350, 4767) 3.3; (3150, 4867) -1.4; (3217, 4600) 1.2.
- Canals: from (3175, 4200) heading south, 14 m steps, up to ~980 m, drifting back to south; up to 7 side
  channels branching ±0.9 rad. Drawn ~14 m wide, cut to land, footbridges every ~240 m. Streets stop at canals.
- seg 19 m, gap 19 m, houses 9-14 x 8-12 m, red, cream, ochre, sea-green. Marsh Spire cathedral (3350, 4333).

### Highcliff (concept3.gd:1095-1108): villas down the ridges of Cape Heights
- Footprint x 4156-4665, z 1513-2144 (508 x 631 m), 13.8 ha, centroid (4404, 1781). Seed 5005.
- Hotel on top at the crown (4483, 1667), radii 27 x 18 m, with a 28 x 14 m pool; the tarn beside it.
- Five ridge lanes from the crown, each in its own blob: heading 2.3, 383 m; 3.0, 283 m; 1.65, 417 m;
  0.95, 250 m; -2.55, 233 m. Blobs (measured centres): (4355, 1809) 233x50 2.30; (4343, 1686) 183x50 3.00;
  (4466, 1874) 250x50 1.65; (4556, 1768) 166x50 0.95; (4386, 1601) 158x50 -2.55; crown (4483, 1666) 116x83.
- Lanes wind (turn 0.45), seg 21 m, gap 26 m, villas 14-21 x 12-16 m, 55 % with pools, white palette.
- Label at (4400, 2117), south of the crown.

## Towns (concept3.gd:198-201, grown by `_town`, 1124-1138)
Each: a square at the centre, N through streets from it, side lanes, houses 12-19 x 9-14 m, seg 19 m.
Blobs from `reach`; footprints measured.
| Town | Centre (x, z) m | Cell | Streets | Houses/street | Reach | Seed | Footprint (measured) | Note |
|---|---|---|---|---|---|---|---|---|
| Millbrook | (2167, 2333) | E5 | 6 | 14 | 158 | 1 | x 2055-2340 z 2204-2512, 5.4 ha | farm town; Water Tower its flag |
| Baywater | (933, 2833) | B6 | 5 | 12 | 133 | 2 | x 831-1060 z 2710-2974, 3.6 ha | harbour town on Hollow Bay |
| Harbourside | (3983, 2600) | H6 | 5 | 11 | 125 | 4 | x 3871-4121 z 2484-2723, 3.5 ha | port town on East Bay |
| Ridgeway | (3333, 1333) | G3 | 4 | 10 | 117 | 5 | x 3214-3423 z 1190-1424, 3.0 ha | dam town below Kettle Dam |
| Pinecrest | (1750, 1500) | D3 | 4 | 8 | 92 | 7 | x 1689-1838 z 1426-1614, 1.8 ha | mountain village, cable car base |
| Strand Resort | (4500, 4800) | I10 | 4 | 9 | 92 | 8 | x 4438-4586 z 4704-4879, 1.7 ha | hotels and casino |
| Ashford | (800, 4933) | B10 | 3 | 7 | 75 | 9 | x 718-845 z 4849-5005, 1.3 ha | volcano village |
| Riverbend | (3600, 3917) | H8 | 4 | 9 | 100 | 10 | x 3484-3694 z 3856-4041, 2.1 ha | riverside suburb; the start |
| Seabreeze | (4800, 4000) | J8 | 3 | 8 | 83 | 11 | x 4734-4890 z 3937-4052, 1.4 ha | seaside suburb |
| Northside | (4333, 3583) | I7 | 2 | 6 | 67 | 12 | x 4253-4391 z 3537-3650, 0.9 ha | airport village |

## Villages (concept3.gd:203-209, `_village` 1141-1152)
A ~117 m lane and N houses (12-16 x 9-14 m) scattered ±53 x ±27 m along it, turned by seed.
| Village | Centre (x, z) m | Cell | Houses | Note |
|---|---|---|---|---|
| Westcliff | (300, 1667) | A4 | 10 | cliff village |
| Lakeside | (1300, 1967) | C4 | 9 | lake village |
| Oakridge | (1083, 2167) | C5 | 10 | village |
| Castleton | (2800, 1850) | F4 | 7 | under the castle |
| Brookside | (2833, 2750) | F6 | 10 | village |
| Hay Hollow | (1750, 2750) | D6 | 8 | farm hamlet |
| Redrock | (1150, 3000) | C6 | 9 | miners' village |
| Silverton | (567, 3417) | B7 | 9 | ghost town |
| Mesa Springs | (1067, 4067) | C8 | 8 | oasis |
| Saltby | (2533, 3067) | E6 | 10 | fishing village, Salt Inlet head |
| Westshore | (2083, 3833) | E8 | 8 | inlet village |
| Beacon | (233, 4367) | A9 | 6 | spit hamlet |
| Cove End | (3433, 467) | G1 | 10 | north coast village |
| Elm Ford | (3467, 2317) | G5 | 8 | ford hamlet |
| Gorge Halt | (3583, 1767) | G4 | 6 | railway halt |
| Cape Marina | (4500, 567) | I2 | 9 | marina |
| (unnamed) | (4933, 283) | J1 | 7 | at the lighthouse; no label |
| Northbank | (2333, 383) | E1 | 8 | beach village |
| Fernhill | (2500, 1600) | E4 | 6 | pass village |
| Pinegate | (633, 550) | B2 | 8 | peninsula village |
| Inlet Rest | (2867, 3800) | F8 | 6 | truck stop |
| Vineyard | (3833, 2867) | H6 | 7 | winery |

## Airport (concept3.gd:88, 1111-1120): Vlna Airport
- Rect (4050, 3000), 750 x 417 m; grass ellipse filling it.
- Runway (4083, 3133) to (4767, 3167): 684 m, drawn ~33 m wide, dashed centre line.
- Taxiway (4150, 3250) to (4700, 3300). Terminal (4333, 3283), ~233 x 70 m. A tall grey block (tower or
  hangar) at (4600, 3267), ~23 x 79 m.
- 684 m is short for airliners; fine for light planes and a cargo prop.

## Places (concept3.gd:210-253)
Tier 3 = city, 2 = region label, 1 = town label, 0 = place to visit (icon). Positions are label/icon points.

### Regions (tier 2)
| Name | Note | (x, z) m | Cell |
|---|---|---|---|
| THE SPIRE | mountain, 380 m | (2242, 683) | E2 |
| GULL PENINSULA | cliffs and pines | (700, 933) | B2 |
| HOLLOW WOODS | forest hills | (550, 2083) | B5 |
| MIRROR LAKE | lake and monastery isle | (1383, 1550) | C4 |
| KETTLE RESERVOIR | lake and dam | (3583, 783) | G2 |
| VLNA GORGE | river canyon | (3800, 1883) | H4 |
| THE CAPE | clifftop villas and marina | (4633, 333) | J1 |
| CAPE HEIGHTS | hills, golf, statue | (4717, 1433) | J3 |
| RED FLATS | desert | (1267, 3600) | C8 |
| SALT PAN | dry lake, raceway | (1367, 4000) | C8 |
| EMBER ISLE | volcano, 260 m | (833, 4667) | B10 |
| SALT INLET | sea inlet | (2383, 4317) | E9 |
| FERRY MARSH | river delta | (2817, 4117) | F9 |
| SMUGGLERS' BAY | sea caves | (2933, 700) | F2 |
| EAST BAY | port and oil jetty | (4500, 2500) | I5 |
| HOLLOW BAY | sheltered bay | (500, 2700) | A6 |
| SUNNY STRAND | beach, pier and fairground | (4033, 4917) | H10 |
| MILLBROOK VALE | farmland | (2500, 2167) | E5 |

City labels (tier 3): GULLHAVEN (1683, 733) D2; MIRAGE (1800, 3267) D7; MARSHPORT (3167, 4500) G9;
HIGHCLIFF (4400, 2117) I5; THE CITY (4267, 4283) (drawn separately, concept3.gd:1338).
Town labels (tier 1): Millbrook (2167, 2500), Baywater (1000, 2983), Harbourside (3983, 2750), Ridgeway
(3333, 1467), Pinecrest (1750, 1617), Strand Resort (4533, 4717), Ashford (800, 5033), Riverbend (3583, 4050),
Seabreeze (4817, 4117), Northside (4333, 3650). Village labels sit ~83 m from the village centres above.

### Places to visit (tier 0, concept3.gd:235-252)
L = landmark seen from afar (concept3.gd:313-314), T = new tower (315), S = hidden stash (295-296).
| Name | Note | (x, z) m | Cell | Flags |
|---|---|---|---|---|
| Gull Isle | island prison | (283, 175) | A1 | S |
| Fort Rook | sea fort | (2558, 4983) | E10 | S |
| Seal Rocks | seals | (5075, 567) | J2 | S |
| Coral Keys | private islands | (4883, 5033) | J10 | |
| Oil Rig | offshore, 60 x 60 m platform (concept3.gd:655) | (5050, 2500) | J5 | |
| Monk Isle | monastery | (1370, 1750) | C4 | S |
| Ridge Observatory | telescope | (1700, 933) | D2 | L |
| Ski Lodge | slopes | (1833, 550) | D2 | |
| Castle Ruin | on Castle Hill | (2883, 1650) | F4 | L S |
| Kettle Dam | dam and spillway | (3583, 1167) | G3 | L S |
| Wind Farm | 4 turbines (3833, 1333) (3900, 1400) (3967, 1433) (4033, 1467) | (3917, 1367) | H3 | L |
| Giant Statue | on the summit | (4700, 1850) | J4 | L S |
| Starfall Crater | meteor crater | (667, 3817) | B8 | S |
| Dry Creek Canyon | canyon and arch | (1100, 3800) | C8 | |
| Fort Sable | army base: fenced rect (1833, 4000) 233 x 150 m, 3 sheds | (1967, 4067) | D8 | |
| Old Airfield | plane boneyard; runway (1583, 4600) 467 x 23 m | (1750, 4600) | D9 | |
| Ship Graveyard | wrecks (1433, 4917) (1517, 4858) (1567, 4933); a fourth off Sunny Strand (3750, 4983) | (1467, 4883) | C10 | S |
| Hot Springs | steaming pools | (1033, 4717) | C10 | S |
| Copper Mine | mine and rail end | (800, 3400) | B7 | |
| Quarry | terraced pit | (2167, 3000) | E6 | |
| The Pit | sinkhole r 30 m | (700, 1933) | B4 | S |
| Sawmill | logging | (633, 1800) | B4 | |
| Fjord Falls | waterfall | (1267, 1267) | C3 | S |
| Fish Farm | fjord pens | (1233, 933) | C2 | |
| Standing Stones | stone circle | (2600, 2600) | F6 | S |
| Horse Ranch | ranch | (1583, 2467) | D5 | |
| Windmills | old mills | (1917, 2083) | D5 | |
| Motocross | dirt jumps | (2367, 2883) | E6 | |
| Junkyard | chop shop | (3633, 3667) | H8 | |
| Speedway | oval (3467, 3417) radii 83 x 47 m, rot 0.3 | (3467, 3417) | G7 | |
| Funland | abandoned theme park, wheel + coaster loop (3517-3667, 4617-4750) | (3583, 4683) | G10 | |
| Drive-In | cinema | (3717, 3250) | H7 | |
| Power Station | chimneys, on East Bay | (4267, 2383) | I5 | L |
| Smugglers' Cave | sea cave | (2750, 933) | F2 | S |
| Lighthouse | Cape Light | (5050, 275) | J1 | L S |
| Radio Mast | summit | (2050, 800) | E2 | L S |
| Trailer Park | trailers | (417, 3833) | A8 | |
| Stadium | in the City | (4000, 4400) | H9 | |
| Water Tower | Millbrook's flag | (2217, 2233) | E5 | L T |
| Fire Lookout | over the woods | (400, 2367) | A5 | L T |
| Dish Array | radio telescopes | (250, 4033) | A8 | L T |
| TV Tower | the City's needle | (4200, 3883) | I8 | L T |
| Marsh Spire | cathedral | (3350, 4333) | G9 | L T |
| Radar Domes | abandoned base | (4767, 1033) | J3 | |
| Rocket Range | test pads | (1917, 4367) | D9 | |
| Sugar Mill | old chimney | (3333, 3000) | G6 | L T |

Also a landmark ring on the Sunny Strand Ferris wheel (4082, 5025) (concept3.gd:1278). Landmarks: 14 + the
wheel. Stashes: 16.

## Crews and turf (concept3.gd:255-261, 1197-1207)
Turf = a tinted halo round the zone's footprint. `town:N` = the town with that seed.
| Crew | Colour | Runs | Turf |
|---|---|---|---|
| the Varga family | 2bb3c0 | in the game (empire.gd:25, home docks) | The Docks, Old Town, MARSHPORT, GULLHAVEN |
| the Kings | e04a3c | in the game (empire.gd:26, home downtown) | Downtown, Southgate, Eastside, Northside (town:12), Harbourside (town:4) |
| Neon Syndicate | e040a0 | new: gambling, laundering | MIRAGE, Strand Resort (town:8) |
| Dust Riders | f08a24 | new: car theft, desert runs | Baywater (town:2), Ashford (town:9) |
| Crown Family | f2c94c | new: old money, bribes | Crown Hills, HIGHCLIFF |
Free to take: Riverbend and the farm towns (concept3.gd:1543).

## Game spots (concept3.gd:263-292)
| Kind | Glyph | Where (x, z) m, nearest place |
|---|---|---|
| start (your first garage) | S | (3733, 4117) Riverbend |
| police | P | (4333, 4050) City Downtown; (1600, 633) Gullhaven; (1767, 3350) Mirage; (3233, 4600) Marshport; (2200, 2383) Millbrook; (4000, 2683) Harbourside; (3350, 1383) Ridgeway |
| hospital | + | (3900, 3967) City Old Town; (1983, 3458) Mirage; (1767, 550) Gullhaven; (2250, 2450) Millbrook |
| safehouse | H | (3567, 4083) Riverbend; (2817, 1967) Castleton; (2117, 3950) Westshore; (3458, 583) Cove End; (658, 667) Pinegate; (825, 5058) Ashford |
| fixer (jobs) | J | (4050, 4017) City Old Town; (1025, 3025) Baywater; (3383, 1475) Ridgeway; (1650, 783) Gullhaven; (1667, 3250) Mirage |
| chop shop | C | (3658, 3700) Junkyard; (1208, 3142) Redrock; (4383, 3617) Northside; (3492, 2433) Elm Ford |
| print shop (fake cash) | $ | (3967, 4142) City Old Town; (3117, 4750) Marshport; (1783, 1658) Pinecrest; (567, 3525) Silverton |
| smuggling cove / drop | ~ | (2750, 967) Smugglers' Cave; (633, 2758) Hollow Bay; (1467, 4917) Ship Graveyard; (4883, 5067) Coral Keys; (4942, 4267) Docks shore; (1242, 967) Fish Farm; (233, 4492) Beacon |
| fence / black market | F | (4617, 3875) Eastside; (1500, 3175) Mirage; (1500, 542) Gullhaven; (2892, 3900) Inlet Rest |
| front (laundering) | L | (4367, 4508) Southgate; (3967, 2825) Harbourside; (1917, 3425) Mirage; (4550, 4758) Strand Resort; (2150, 2575) Millbrook |
| respray (lose heat) | R | (3817, 3833) Crown Hills/Old Town edge; (1417, 3333) Mirage west; (2600, 2433) Millbrook Vale; (1467, 750) Gullhaven; (4133, 2600) Harbourside; (3267, 4750) Marshport |
| rail station | T | the 8 stations listed under Railway |
| marina and boat shop | B | (4500, 700) Cape Marina; (1317, 600) Gullhaven harbour; (933, 2867) Baywater; (3100, 4933) Marshport; (4117, 4933) Sunny Strand; (4367, 2633) Harbourside/East Bay |
| gas and diner | G | (3883, 2083) Route 1 by the gorge; (3417, 700) Cove End; (2083, 375) Northbank; (750, 733) Pinegate; (333, 1950) Westcliff; (1067, 2750) Bay Tunnel south; (833, 3600) Silverton; (2317, 2750) Route 2 south of Millbrook; (2367, 1500) Fernhill; (3667, 4500) Southgate west; (3933, 3167) Drive-In |
| City Hall (bribes) | M | (4417, 4117) Downtown |
| rival front (shakedown) | X | (4767, 4383) Docks; (4233, 4000) Downtown; (1833, 3333) Mirage; (933, 2933) Baywater; (4267, 1967) Highcliff |

### Stunt jumps (concept3.gd:293-294), 12
(2167, 1033) Spire; (2392, 2908) Motocross; (1083, 3500) Red Flats; (3725, 1975) Vlna Gorge; (1508, 3892) Salt
Pan; (3658, 1217) Kettle Dam; (3625, 4658) Funland; (2192, 3033) Quarry; (4367, 1975) Highcliff; (642, 1975)
The Pit; (4933, 425) Cape tip; (1300, 4500) Ember Sound shore.

### Stashes (concept3.gd:295-296), 16, at these places
Radio Mast, Castle Ruin, The Pit, Monk Isle, Fort Rook, Gull Isle, Seal Rocks, Lighthouse, Starfall Crater,
Smugglers' Cave, Fjord Falls, Standing Stones, Kettle Dam, Giant Statue, Ship Graveyard, Hot Springs.

### Races / challenges (concept3.gd:311-312), 8 start flags
(3517, 3400) Speedway; (1467, 3967) Salt Pan raceway; (2083, 783) Spire summit (downhill); (4600, 4083) City
east; (2417, 2867) Motocross; (3000, 4833) Marshport/delta; (4117, 3050) Vlna Airport runway; (1450, 1683)
Mirror Lake.

### Chokepoints, police roadblocks (concept3.gd:309-310), 8
(1208, 558) Fjord Bridge; (2500, 3692) Inlet Bridge; (3350, 3908) Vlna Bridge; (3183, 4217) Delta Bridge;
(2525, 842) Saddle Tunnel north; (1000, 2558) Bay Tunnel north; (2500, 1200) Spire Pass; (2520, 4467) Long
Causeway.

## Story gating (concept3.gd:1561-1564)
1. The City: start in Riverbend, in debt.
2. Vlna, Delta and Inlet bridges open: Millbrook, Marshport, Mirage.
3. Spire Pass and Saddle Tunnel open: Gullhaven, the north, the Cape.
Islands: by boat, any time.

## Callout grid (concept3.gd:1235-1243)
10 x 10 squares. Columns A-J west to east, rows 1-10 north to south. Square = 3072 / 10 units = **512 m**.
Column = "ABCDEFGHIJ"[floor(x / 512)], row = floor(z / 512) + 1. Example: the start (3733, 4117) is H9.
The file's comment says 500 m squares (line 1235) and the scale bar draws 500 m as "one grid square"
(line 1502-1503); both are 2.4 % off.

## Look (legend, concept3.gd:316-321)
Deep sea 24506b, shallows 4f8fa8, lakes and rivers 5fa6c6, beach e6d39c, meadows 8fae5a, farmland d3c164,
forest 3c6636, marsh 6d8c64, desert c8763f, salt pan ece4cc, hills a3a36e, mountain rock 998c7c, peaks
efebe2, volcanic ash 4a3d38, lava e8552c, towns b9785e, city bab4aa. Massif bands from base to peak
(concept3.gd:574): a3a36e, 9b9a6c, 998c7c, a89c8a, c4baa8, e2dccf, f6f3ec (snow on the Spire only; small
massifs stop at the 5th band).

## Current-island places and their home on the concept island
Current constants are in world_map.gd:9-101 and island_places.gd:8-39; spots in island_places.gd:695-711.

| Current place | Where now (world_map.gd) | Concept home | Fit |
|---|---|---|---|
| The City (District, 800 x 600 at OX 2032, OZ 1984; district.gd:14-20) | south-east | The City, six districts round (4243, 4170) | natural; districts map: old_town to Old Town, downtown to Downtown, docks to The Docks, suburbs to Southgate. Eastside and Crown Hills are new |
| Millbrook (MILLBROOK, :59) | middle | Millbrook town (2167, 2333), Millbrook Vale | natural |
| The Spire, summit, mast (SUMMIT, SUMMIT_LEVEL 168, :55-56) | middle north | The Spire, summit (2033, 800), Radio Mast, 380 m | natural; twice the height |
| Kettle Dam, reservoir (DAM_*, RESERVOIR_LEVEL, :50-58) | north-east | Kettle Reservoir and Dam, wall (3433, 1100)-(3733, 1133) | natural |
| River Vlna (_river, :235) | dam to sea west of the city | River Vlna, dam to the delta at Marshport | natural; longer, with a gorge |
| Gull Bay harbour town (GULL_BAY, :68) | north-west cove | Gullhaven on Gull Fjord (a city now), or Baywater on Hollow Bay (a harbour town) | natural; name collides with Gull Peninsula, Gull Isle and Gullhaven |
| Lighthouse (LIGHTHOUSE (250, 255), :65) | Gull Bay headland, north-west | Lighthouse "Cape Light" (5050, 275), the Cape tip, north-east | natural, other corner |
| Red Flats (RED_FLATS, :96) | south-west | Red Flats desert, south-west | natural; larger |
| Raceway (RACEWAY, :74) | Red Flats dirt oval | Salt Pan raceway oval (1317, 3900); or the Speedway (3467, 3417) near the City | natural |
| Truck stop (TRUCK_STOP, :69) | west highway | Inlet Rest truck stop (2867, 3800), Route 1 by the Inlet Bridge | natural |
| Quarry (QUARRY, :72) | Red Flats north | Quarry (2167, 3000), terraced pit, south of Millbrook | natural |
| Old airfield (AIRFIELD, :71) | Red Flats south | Old Airfield boneyard (1750, 4600); Vlna Airport is new | natural |
| Power station (POWER_STATION, :70) | on the river north of the city | Power Station (4267, 2383) on East Bay | natural, now on the coast |
| Cape villa (CAPE, :76) | north-east cape | The Cape "clifftop villas", Cape Marina (4500, 567); also Highcliff | natural |
| Campsite (CAMPSITE, :77) | marsh at the river mouth | none named; Ferry Marsh is now Marshport's ground | none (could go on the delta's west bank) |
| Fort Point (FORT_POINT, SPIT_X, :79-80) | fort on a sand spit off the south coast | Fort Rook sea fort on an isle (2558, 4983); Lantern Spit (Beacon) is the spit | partial: fort and spit are now separate |
| Drive-in (DRIVE_IN, :83) | east of the north road | Drive-In (3717, 3250) | natural |
| Trailer park (TRAILER_PARK, :84) | Red Flats west edge | Trailer Park (417, 3833) | natural |
| Ridge observatory (OBSERVATORY, :85) | Hollow Woods ridge | Ridge Observatory (1700, 933) on the Spire's flank | natural, other ridge |
| Garage on the power station road (GARAGE, :86) | power station road | none; gas and diner spots stand in | none |
| Castle ruin, Castle Hill (CASTLE, island_places.gd:15) | over Millbrook | Castle Ruin on Castle Hill (2883, 1650) | natural |
| Wind turbines (TURBINES, :67) | Hollow Woods crest | Wind Farm (3917, 1367) by the reservoir | natural, moved |
| Sunny Strand beach, pier, Ferris wheel (PIER_X, island_places.gd:14) | south of the city | Sunny Strand, pier (4075, 4917), wheel (4082, 5025) | natural |
| Hollow Woods, logging camp (LOGGING_CAMP, island_places.gd:13) | west | Hollow Woods, Sawmill (633, 1800) | natural |
| Hollow Pond, jetty and boat (PONDS, :89) | Hollow Woods | none in the woods; Mirror Lake (jetty, Monk Isle) is the nearest kind | partial |
| Farm pond (PONDS) | near Millbrook | Millbrook pond (1967, 2500) | natural |
| Ferry Marsh pools (PONDS) | river mouth | Ferry Marsh delta, Marshport canals | natural |
| Farmsteads, silos (FARMS, island_places.gd:12) | round Millbrook | Millbrook Vale, Horse Ranch, Windmills | natural |
| Hamlets Hollow End, Ashgrove (HAMLETS, island_places.gd:22) | middle road, power station road | any of the 22 villages; no names match | none by name |
| Saltby hamlet (HAMLETS) | west coast road | Saltby fishing village (2533, 3067), Salt Inlet head | name only; another place |
| Water tower at the truck stop (island_places.gd:302) | truck stop | Water Tower, Millbrook (2217, 2233) | moved |
| Sign mast (island_places.gd:301) | truck stop | Inlet Rest | natural |
| Crusher (island_places.gd:336) | quarry | Quarry, Copper Mine | natural |
| Control tower (island_places.gd:328) | airfield | Old Airfield, Vlna Airport | natural |
| Church (Millbrook) | Millbrook | Millbrook; Marsh Spire cathedral is new | natural |
| Crashed plane on the Red Flats | Red Flats | Old Airfield boneyard | natural |
| Lost cash (25 bags), pickups (8), ramps (6) | various | 16 stashes, 12 jumps | to re-place |
| Region names (REGIONS, :32-43) | | Vlna Valley becomes Vlna Gorge; Castle Hill, Kettle Dam, Ferry Marsh, Red Flats, Hollow Woods, The Cape, Sunny Strand keep their names. Gull Bay, Truck Stop, Fort Point, Hollow End, Ashgrove, Hollow Pond, Dry Creek Trailers have no namesake (Dry Creek is now the canyon) | |

## Ambiguities
1. **Vlna Bridge is off the river.** Its segment (3233, 3883)-(3467, 3933) lies 40-270 m east of the river
   line. Route 1 actually crosses the river at (3194, 3856) (measured). Treat the Vlna Bridge as Route 1's
   crossing there.
2. **Route 1 runs into Kettle Reservoir.** Its smoothed line comes to 0.72 of the lake ellipse (inside) near
   (3417, 700). Pull it north or shrink the lake.
3. **Gating leaks.** Stage 2 opens "Vlna, Delta and Inlet bridges", but the river is also crossed by R0 (Elm
   Ford), R2 (below the dam), R10, X3 and R11, and Route 2 rounds the inlet's head. Stage 3 opens the north via
   Spire Pass and the Saddle Tunnel, but Route 1 reaches Kettle, Cove End and the Cape from the City without
   them. The gating needs more closed roads or different rules.
4. **Ember Causeway reaches no road** at either end; only trail P2 and ferry F0 come near.
5. **Creek 1** (Millbrook brook) ends inland at both ends.
6. **Monk Isle** is listed with the sea isles (concept3.gd:67) but stands in Mirror Lake.
7. **Lighthouse village** (4933, 283) has no name.
8. **Grid** squares are 512 m, labelled 500 m.
9. **CITY rect** (concept3.gd:87) is unused; the districts' hull is 1255 x 1050 m.
10. **Highcliff's label** is 450 m south of its crown. The Spire's label is 240 m north-east of its summit.
11. **The Docks' second blob** is centred at x 5133, past the island's edge (cut by the coast).
12. **Labels vs points.** Village labels sit ~83 m from the village centres; use the centres.
13. **Two ovals.** The Salt Pan raceway and the Speedway both exist. The current raceway maps to either.

## Risks for the rebuild
- **Scale and cost.** 18 km² of land, 2.8x today's square. Today the layout builds in ~0.9 s, `EstateLayout.validate`
  costs 0.5-0.9 s, a mountain cell bakes in ~75 ms (plan 19, Progress). Expect all of these to grow ~3x unless
  cells and props are budgeted.
- **Grades.** Engine roads climb at 8 % at most (plan 19, Roads; the Spire serpentine runs at 7.5 %). The concept
  draws R19 straight up the Spire (747 m for ~230 m of climb, ~31 %) and T5 (1.35 km for ~360 m). Both need
  serpentines several times longer. A 380 m summit needs ~4.75 km of road at 8 %.
- **Drawing density vs game density.** Street gaps of 16-30 m and 9-16 m houses are drawing scale. The current
  city uses ~80 m bands (district.gd:52-55). Counts like Gullhaven's 360 streets are not a build target.
- **The City.** The current District is a fixed 800 x 600 grid at one origin (District.OX/OZ, district.gd:17-20,
  22 files use WorldMap or District.RECT). The concept's City is organic and 1255 x 1050 m. Either move the grid
  (e.g. east edge on the Docks shore, x ~4950) and grow Old Town, Crown Hills and Eastside round it, or rebuild it.
- **Engine features the concept assumes.** Tunnels (the lane graph knows a layer -1 for tunnels, lane_graph.gd:129,
  but no tunnel geometry was found), sea bridges and causeways up to 828 m (engine bridges are for waters it
  carves, terrain_shape.gd:107-109), a working railway, a cable car and ferries. The engine draws railway
  beds (ground_builder.gd:4) only.
- **Sea at the edge.** Isles and smuggling runs reach 5100 m; the 5120 square leaves almost no sea border on the
  east and south. The current island keeps ~150-300 m of sea all round.
- **Low ground.** The marsh, the delta, Marshport's canals and the crater floor must stay above the sea plane
  (the quarry flooded before, plan 19).
