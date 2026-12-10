class_name WorldMap
extends RefCounted
## The island Come Up is played on (plans/20-island-v5): 5120 m square with the sea round it, after the
## concept map (spec.md, every number in metres). The City (District) sits in the south-east with the
## docks' quay on the sea and Sunny Strand south of it; the Vlna comes down from Kettle Reservoir through
## its gorge to the delta west of the City; the Spire stands over the north coast, Hollow Woods and the
## Gull Peninsula hold the north-west, the Red Flats desert the south-west, Millbrook Vale's farmland the
## middle, Cape Heights the east; Ember Isle's volcano lies off the south-west coast. add_island() puts
## all of it round the city's own layout.

const SIZE := Vector2(5120, 5120)
const SEA_LEVEL := -2.0
const SEED := 1991

## The coast, clockwise from the Gull Peninsula: land inside. The concept's points, kept 120 m inside the
## map (so sea runs past them), with the City's stretch redrawn round District's grid: a straight quay just
## past the ring road on the east and Sunny Strand's beach south of it. Smoothed as drawn (coast()).
const COAST: Array[Vector2] = [
	# Gull Peninsula.
	Vector2(500, 383), Vector2(700, 300), Vector2(933, 383), Vector2(1067, 700), Vector2(1167, 1067),
	# Gull Fjord: its head, its east shore.
	Vector2(1267, 1317), Vector2(1367, 1000), Vector2(1333, 583), Vector2(1433, 333),
	# The north coast (Northbank beach), Smugglers' Bay, on to the Cape.
	Vector2(1833, 292), Vector2(2250, 225), Vector2(2583, 333),
	Vector2(2700, 500), Vector2(2750, 833), Vector2(2867, 1050), Vector2(3033, 1017), Vector2(3117, 750), Vector2(3167, 433),
	Vector2(3417, 333), Vector2(3750, 417),
	# The Cape arm, out and back.
	Vector2(4083, 533), Vector2(4417, 400), Vector2(4667, 200), Vector2(4917, 133), Vector2(5000, 275), Vector2(4942, 442),
	Vector2(4717, 558), Vector2(4500, 733), Vector2(4283, 950), Vector2(4200, 1183),
	# Cape Sound and Cape Heights, East Bay.
	Vector2(4367, 1367), Vector2(4667, 1417), Vector2(4925, 1583), Vector2(4975, 1917), Vector2(4833, 2167),
	Vector2(4633, 2250), Vector2(4333, 2308), Vector2(4133, 2467), Vector2(4167, 2708), Vector2(4417, 2833), Vector2(4767, 2858),
	Vector2(4975, 3083),
	# The City's shore: the quay straight down its east side, Sunny Strand along its south.
	Vector2(5000, 3500), Vector2(4985, 3900), Vector2(QUAY_X, 4100), Vector2(QUAY_X, 4400), Vector2(QUAY_X, 4600),
	Vector2(QUAY_X, 4790), Vector2(4935, 4880), Vector2(4800, 4910), Vector2(4500, 4925), Vector2(4083, 4945), Vector2(3750, 4917),
	# The Vlna's delta.
	Vector2(3533, 4992), Vector2(3333, 5000), Vector2(3167, 4975),
	# The Salt Inlet: east shore, head, west shore.
	Vector2(2967, 4833), Vector2(2833, 4417), Vector2(2733, 4000), Vector2(2667, 3583), Vector2(2550, 3267), Vector2(2433, 3167),
	Vector2(2333, 3267), Vector2(2283, 3667), Vector2(2217, 4083), Vector2(2117, 4500), Vector2(2000, 4833),
	# Ember Sound, Lantern Spit (hooked), Hollow Bay, the west coast.
	Vector2(1667, 4800), Vector2(1417, 4633), Vector2(1167, 4433), Vector2(933, 4283), Vector2(667, 4283),
	Vector2(417, 4383), Vector2(200, 4517), Vector2(120, 4383), Vector2(300, 4183), Vector2(250, 3917), Vector2(150, 3667),
	Vector2(120, 3333), Vector2(250, 3133),
	Vector2(550, 3108), Vector2(800, 2975), Vector2(875, 2700), Vector2(733, 2450), Vector2(467, 2367), Vector2(200, 2442),
	Vector2(120, 2167), Vector2(158, 1833), Vector2(120, 1500), Vector2(250, 1300), Vector2(383, 1150), Vector2(333, 833),
	Vector2(300, 583),
]
## The docks' quay: the coast's x down the City's east side, just past the ring road (District.RECT.end.x + RING).
const QUAY_X := 4970.0
## The isles, moved in from the concept where they reached the map's edge (Ember Isle 95 m north, Gull
## Isle in from the corner, Fort Rook 60 m north, Seal Rocks 110 m west, the Coral Keys shrunk to 60 % and
## tucked in off the City's corner). Monk Isle stands in Mirror Lake (MONK_ISLE).
const ISLES := {
	"Ember Isle": [Vector2(433, 4672), Vector2(550, 4472), Vector2(800, 4505), Vector2(1067, 4572), Vector2(1267, 4705),
		Vector2(1200, 4905), Vector2(933, 4980), Vector2(633, 4972), Vector2(450, 4872)],
	"Gull Isle": [Vector2(147, 183), Vector2(330, 133), Vector2(480, 217), Vector2(397, 333), Vector2(197, 325)],
	"Fort Rook": [Vector2(2483, 4915), Vector2(2567, 4873), Vector2(2633, 4923), Vector2(2567, 4982)],
	"Coral Keys": [Vector2(4913, 4953), Vector2(4973, 4923), Vector2(5012, 4963), Vector2(4962, 5003)],
	"Coral Keys South": [Vector2(4740, 4981), Vector2(4800, 4966), Vector2(4820, 5011), Vector2(4760, 5021)],
	"Seal Rocks": [Vector2(4940, 550), Vector2(4982, 533), Vector2(4990, 583), Vector2(4948, 600)],
}
## Each coast span between two points is drawn as this many Catmull-Rom pieces.
const COAST_PIECES := 4

## Region names for the HUD, the map and the signs, by the point each is nearest (outside the city and the
## settlements' footprints, see region_at): the concept's regions, cities and towns at their label points
## (Ember Isle's moved with it, Strand Resort with its town onto the strand west of the City), and its villages
## at their middles (IslandTowns.VILLAGES).
const REGIONS := {
	"The Spire": Vector2(2033, 800), "Gull Peninsula": Vector2(700, 933), "Hollow Woods": Vector2(550, 2083),
	"Mirror Lake": Vector2(1383, 1550), "Kettle Reservoir": Vector2(3583, 783), "Vlna Gorge": Vector2(3800, 1883),
	"The Cape": Vector2(4633, 333), "Cape Heights": Vector2(4717, 1433), "Red Flats": Vector2(1267, 3600),
	"Salt Pan": Vector2(1367, 4000), "Ember Isle": Vector2(833, 4572), "Salt Inlet": Vector2(2383, 4317),
	"Ferry Marsh": Vector2(2817, 4117), "Smugglers' Bay": Vector2(2933, 700), "East Bay": Vector2(4500, 2500),
	"Hollow Bay": Vector2(500, 2700), "Sunny Strand": Vector2(4033, 4917), "Millbrook Vale": Vector2(2500, 2167),
	"Gullhaven": Vector2(1683, 733), "Mirage": Vector2(1800, 3267), "Marshport": Vector2(3167, 4500),
	"Highcliff": Vector2(4404, 1781),
	"Millbrook": Vector2(2167, 2333), "Baywater": Vector2(933, 2833), "Harbourside": Vector2(3983, 2600),
	"Ridgeway": Vector2(3333, 1333), "Pinecrest": Vector2(1750, 1500), "Ashford": Vector2(800, 4838),
	"Riverbend": Vector2(3600, 3917), "Seabreeze": Vector2(4800, 4000), "Northside": Vector2(4333, 3583),
	"Strand Resort": Vector2(3900, 4810),
	"Westcliff": Vector2(300, 1667), "Lakeside": Vector2(1300, 1967), "Oakridge": Vector2(1083, 2167),
	"Castleton": Vector2(2800, 1850), "Brookside": Vector2(2833, 2750), "Hay Hollow": Vector2(1750, 2750),
	"Redrock": Vector2(1150, 3000), "Silverton": Vector2(567, 3417), "Mesa Springs": Vector2(1067, 4067),
	"Saltby": Vector2(2533, 3067), "Westshore": Vector2(2083, 3833), "Beacon": Vector2(233, 4367),
	"Cove End": Vector2(3470, 625), "Elm Ford": Vector2(3467, 2317), "Gorge Halt": Vector2(3583, 1767),
	"Cape Marina": Vector2(4500, 567), "Lighthouse": Vector2(4933, 283), "Northbank": Vector2(2333, 383),
	"Fernhill": Vector2(2500, 1600), "Pinegate": Vector2(633, 550), "Inlet Rest": Vector2(2867, 3800),
	"Vineyard": Vector2(3833, 2867),
}

# --- Relief (heights in metres over the sea; plan.md decision 3 scales them to stay drivable) -----------
const RING := 12.0
## Rounded corners (bend): the most a leg of an arc turns, and its shortest leg.
const BEND_STEP_DEGREES := 15.0
const BEND_LEG := 6.0
const SPIRE := Vector2(2033, 800)
const SPIRE_HEIGHT := 260.0
## Ember Isle's volcano: the crater on its summit, and the lava flows from it to the sea.
const VOLCANO := Vector2(833, 4705)
const VOLCANO_HEIGHT := 200.0
const VOLCANO_RADII := Vector2(430, 300)
const CRATER_RADIUS := 70.0
const LAVA := [
	[Vector2(833, 4705), Vector2(933, 4838), Vector2(1000, 4955)],
	[Vector2(833, 4705), Vector2(667, 4822), Vector2(550, 4938)],
]
const CASTLE_HILL := Vector2(2883, 1650)
const CAPE_HEIGHTS := Vector2(4667, 1800)
const HOLLOW_WOODS := Vector2(550, 1767)
const GULL_PENINSULA := Vector2(700, 700)
## The Red Flats' middle (the desert's heart, clear of its mesas, crater and canyon).
const RED_FLATS := Vector2(1267, 3600)
## Mesas: {at, radii, height}, each turned 0.4 rad, steep-sided.
const MESAS: Array[Dictionary] = [
	{at = Vector2(933, 3833), radii = Vector2(108, 76), height = 40.0}, {at = Vector2(2083, 4133), radii = Vector2(75, 52), height = 32.0},
	{at = Vector2(400, 4133), radii = Vector2(83, 58), height = 36.0}, {at = Vector2(1767, 4267), radii = Vector2(117, 82), height = 45.0},
	{at = Vector2(867, 3267), radii = Vector2(58, 41), height = 30.0}, {at = Vector2(417, 3667), radii = Vector2(75, 52), height = 34.0},
]
const STARFALL_CRATER := Vector2(667, 3817)
## Dry Creek Canyon's line and its depth at each point: it shallows to a ford where Route 1 crosses it,
## until the engine can lay a deck over a dry gap (8-engine-requests.md).
const DRY_CREEK: Array[Vector2] = [Vector2(1067, 2933), Vector2(1000, 3167), Vector2(1133, 3417), Vector2(1103, 3492),
	Vector2(1080, 3551), Vector2(1057, 3608), Vector2(1033, 3667), Vector2(1167, 3917), Vector2(1100, 4167)]
const DRY_CREEK_DEPTHS: Array[float] = [24.0, 24.0, 24.0, 24.0, 3.0, 24.0, 24.0, 24.0, 24.0]
const SALT_PAN := {at = Vector2(1367, 3883), radii = Vector2(367, 200), rot = 0.15, height = 10.0}
## Sunny Strand: the beach between the City's promenade and the sea, low and flat.
const STRAND := {at = Vector2(4540, 4870), radii = Vector2(480, 90), height = 0.5}
## Ferry Marsh, the Vlna's delta: low wet ground just above the sea.
const MARSH := {at = Vector2(3150, 4570), radii = Vector2(430, 230), rot = 1.12, height = 0.6}

# --- Waters --------------------------------------------------------------------------------------------
## Kettle Reservoir: its oval, held on its south side by Kettle Dam, in a table of hills.
const KETTLE := {at = Vector2(3583, 867), radii = Vector2(317, 233), rot = -0.3}
const RESERVOIR_LEVEL := 60.0
const KETTLE_TABLE := 68.0
## The Kettle hills: a ring of ridges round the reservoir, their crest RIM_OUT past the lake's edge, about
## KETTLE_RIM high (RIM_RISE over the table's falling edge there), each RIM_WIDTH to its foot. The ring is
## open RIM_PASS either side of the dam and of each place Route 1 crosses it.
const KETTLE_RIM := 110.0
const RIM_OUT := 130.0
const RIM_RISE := 58.0
const RIM_WIDTH := 90.0
const RIM_PASS := 170.0
const RIM_SIDES := 72
## The dam's wall: its upstream face along z, from x to x, and its crest.
const DAM_Z := 1088.0
const DAM_SPAN := Vector2(3433, 3733)
const DAM_LEVEL := 66.0
## The other lakes: {at, radii, rot, level, isle}; each sits in a basin dug to just under its level. An
## `isle` ({at, radii}, turned with the lake) is left dry in the water and raised over it.
const LAKES: Array[Dictionary] = [
	{name = "Mirror Lake", at = Vector2(1383, 1767), radii = Vector2(250, 158), rot = 0.2, level = MIRROR_LEVEL, isle = MONK_ISLE},
	{name = "Millbrook pond", at = Vector2(1967, 2500), radii = Vector2(43, 30), rot = 0.0, level = 16.0},
	{name = "Highcliff tarn", at = Vector2(4583, 1667), radii = Vector2(67, 42), rot = 0.5, level = 104.0},
]
const MIRROR_LEVEL := 5.5
## Monk Isle, the monastery's isle in Mirror Lake (spec.md): the hole the lake's water leaves round it.
const MONK_ISLE := {at = Vector2(1358, 1758), radii = Vector2(22, 19)}
## A lake's isle stands this high over the water on top, falling to the lake's bed over ISLE_EDGE.
const ISLE_RISE := 2.0
const ISLE_EDGE := 8.0
## The water round an isle is laid as a spiral of this width, from the isle out to the lake's edge.
const ISLE_WATER := 40.0
## The bank round a lake: this wide past its edge, before the land eases back to its own height.
const LAKE_SHELF := 30.0
## A lake's basin rises from just under its level to its banks over this much past its edge.
const LAKE_EDGE := 12.0
## The Vlna from the foot of Kettle Dam to the sea, as flat reaches stepping down at weirs: {points, level}.
## The first three run in the gorge.
const RIVER: Array[Dictionary] = [
	{points = [Vector2(3583, 1090), Vector2(3583, 1150), Vector2(3533, 1367), Vector2(3583, 1480)], level = 28.0},
	{points = [Vector2(3583, 1480), Vector2(3633, 1600), Vector2(3533, 1833)], level = 24.0},
	{points = [Vector2(3533, 1833), Vector2(3667, 2033), Vector2(3560, 2170)], level = 20.0},
	{points = [Vector2(3560, 2170), Vector2(3433, 2317), Vector2(3490, 2480)], level = 15.0},
	{points = [Vector2(3490, 2480), Vector2(3550, 2633), Vector2(3410, 2800)], level = 11.0},
	{points = [Vector2(3410, 2800), Vector2(3267, 2967), Vector2(3310, 3190)], level = 8.0},
	{points = [Vector2(3310, 3190), Vector2(3350, 3417), Vector2(3280, 3620)], level = 5.0},
	{points = [Vector2(3280, 3620), Vector2(3200, 3833), Vector2(3165, 4050)], level = 2.5},
	{points = [Vector2(3165, 4050), Vector2(3133, 4267), Vector2(3267, 4667), Vector2(3333, 5050)], level = SEA_LEVEL},
]
const GORGE_REACHES := 3
const RIVER_WIDTH := 20.0
## Creeks, each as reaches like the river's: Mirror Lake's outflow north to Fjord Falls over Gull Fjord's
## head; Millbrook brook; the Hollow Woods creek falling into Hollow Bay.
const CREEKS: Array[Array] = [
	[{points = [Vector2(1310, 1625), Vector2(1290, 1480), Vector2(1267, 1350)], level = MIRROR_LEVEL}],
	[{points = [Vector2(2167, 2083), Vector2(2417, 1917), Vector2(2667, 1967), Vector2(2917, 1867)], level = 9.0}],
	[{points = [Vector2(833, 2167), Vector2(770, 2290)], level = 1.0},
		{points = [Vector2(770, 2290), Vector2(700, 2417), Vector2(672, 2480)], level = SEA_LEVEL}],
]
const CREEK_WIDTH := 9.0

# --- Land cover --------------------------------------------------------------------------------------
## The Red Flats desert (the sea cuts it to the coast): its edge fades over DESERT_FADE.
const DESERT: Array[Vector2] = [Vector2(250, 3133), Vector2(800, 2983), Vector2(1083, 2867), Vector2(1500, 2933),
	Vector2(2000, 3000), Vector2(2333, 3267), Vector2(2250, 4000), Vector2(2033, 4833), Vector2(1667, 4833),
	Vector2(1167, 4433), Vector2(667, 4267), Vector2(100, 4417), Vector2(100, 3333)]
const DESERT_FADE := Vector2(-70, 35)
## Shelves under the cities on steep ground: Settlement's streets climb 7 % at most and its houses stand on ground
## falling 1.2 m at most, and the Spire's and Cape Heights' flanks fall 30 % and more. Gullhaven's lower town between
## Gull Fjord and the Spire (the flank rises behind it to the citadel), Highcliff's villas at Cape Heights' north-west
## foot and on its south foot down to R15; the hillside villages' greens: Pinegate (on R20) and Cove End (on Route 1
## under the Kettle hills).
## Each a `flat` shape ({at, radii, rot, height, edge}) with quiet ground (TERRACE_ROUGH) over it and TERRACE_QUIET
## round it (no further: Gullhaven's would reach the Spire's summit road).
const TERRACES: Array[Dictionary] = [
	{at = Vector2(1585, 700), radii = Vector2(190, 300), rot = 0.15, height = 22.0, edge = 180.0},
	{at = Vector2(4400, 1640), radii = Vector2(200, 130), rot = -0.6, height = 18.0, edge = 160.0},
	{at = Vector2(4290, 2000), radii = Vector2(110, 190), rot = 0.0, height = 12.0, edge = 120.0},
	{at = Vector2(640, 480), radii = Vector2(80, 55), rot = 0.0, height = 32.0, edge = 90.0},
	{at = Vector2(3610, 585), radii = Vector2(120, 40), rot = 0.0, height = 68.0, edge = 70.0},
]
const TERRACE_ROUGH := 0.2
const TERRACE_QUIET := 100.0
## Millbrook Vale's farmland.
const VALE: Array[Vector2] = [Vector2(1500, 1967), Vector2(1917, 1867), Vector2(2417, 1917), Vector2(3000, 2083),
	Vector2(3167, 2500), Vector2(3000, 2933), Vector2(2500, 3033), Vector2(2000, 2983), Vector2(1583, 2833), Vector2(1433, 2417)]
## The forests (IslandPlaces._ragged_wood): {points, density}.
const FORESTS: Array[Dictionary] = [
	{points = [Vector2(4267, 933), Vector2(4500, 833), Vector2(4700, 933), Vector2(4667, 1200), Vector2(4417, 1267), Vector2(4267, 1133)], density = 0.8},
	{points = [Vector2(167, 1367), Vector2(583, 1267), Vector2(1067, 1433), Vector2(1133, 1667), Vector2(1067, 2167), Vector2(867, 2333),
		Vector2(500, 2300), Vector2(183, 2083)], density = 1.2},
	{points = [Vector2(417, 500), Vector2(800, 433), Vector2(967, 800), Vector2(933, 1167), Vector2(550, 1200), Vector2(383, 867)], density = 1.0},
	{points = [Vector2(1600, 1267), Vector2(2083, 1383), Vector2(2600, 1300), Vector2(2667, 1500), Vector2(2250, 1633), Vector2(1800, 1600),
		Vector2(1550, 1467)], density = 0.8},
	{points = [Vector2(3217, 500), Vector2(3467, 433), Vector2(3333, 700), Vector2(3267, 1167), Vector2(3150, 1000)], density = 0.8},
	{points = [Vector2(3883, 633), Vector2(4083, 600), Vector2(4133, 1033), Vector2(3967, 1267), Vector2(3833, 1167)], density = 0.8},
	{points = [Vector2(4300, 1433), Vector2(4500, 1467), Vector2(4433, 1917), Vector2(4267, 2083), Vector2(4200, 1750)], density = 0.7},
	{points = [Vector2(2667, 3250), Vector2(2833, 3167), Vector2(2967, 3500), Vector2(2867, 3833), Vector2(2733, 3667)], density = 0.7},
	{points = [Vector2(533, 4572), Vector2(700, 4538), Vector2(667, 4738), Vector2(500, 4788)], density = 0.7},
]
## Where the coast is a beach (wide and low) or a cliff (narrow), along these lines.
const BEACHES := [
	[Vector2(1833, 292), Vector2(2250, 225), Vector2(2583, 333)],
	[Vector2(2867, 1050), Vector2(3033, 1017), Vector2(3117, 750)],
	[Vector2(4935, 4880), Vector2(4800, 4910), Vector2(4500, 4925), Vector2(4083, 4945), Vector2(3750, 4917)],
	[Vector2(1667, 4800), Vector2(1417, 4633), Vector2(1167, 4433)],
	[Vector2(2667, 3583), Vector2(2550, 3267), Vector2(2433, 3167)],
	[Vector2(550, 3108), Vector2(800, 2975), Vector2(875, 2700)],
	[Vector2(417, 4383), Vector2(200, 4517), Vector2(120, 4383)],
	[Vector2(4133, 2467), Vector2(4167, 2708), Vector2(4417, 2833)],
]
const CLIFFS := [
	[Vector2(300, 583), Vector2(500, 383), Vector2(700, 300), Vector2(933, 383)],
	[Vector2(4667, 200), Vector2(4917, 133), Vector2(5000, 275), Vector2(4942, 442)],
	[Vector2(4667, 1417), Vector2(4925, 1583), Vector2(4975, 1917), Vector2(4833, 2167)],
	[Vector2(250, 3917), Vector2(150, 3667), Vector2(120, 3333), Vector2(250, 3133)],
	[Vector2(1067, 700), Vector2(1167, 1067)],
	[Vector2(1367, 1000), Vector2(1333, 583)],
	[Vector2(120, 2167), Vector2(158, 1833), Vector2(120, 1500)],
]
const BEACH_WIDTH := 90.0
const CLIFF_WIDTH := 8.0
const QUAY_WIDTH := 5.0

## Highway, country road and track widths.
const HIGHWAY := 10.0
const COUNTRY := 8.0
const TRACK := 6.0
## Route 1's legs are split no longer than this (the ground under it is shaped in pieces of about twice it).
const TRUNK_LEG := 60.0
## Route 1, the coast loop, from the City's north edge round the island back to its west edge (spec.md),
## past the fjord's head and the Salt Inlet's head until the engine has sea bridges, and along Kettle
## Reservoir's north shore inside the Kettle hills (the concept's line runs into the lake, and 40 m or more off
## it, so its banks leave the shore standing), through the ring's passes east and west. Its ends on the ring
## road are added in _route1.
const ROUTE1: Array[Vector2] = [
	Vector2(4320, 3960), Vector2(4083, 3750), Vector2(3950, 3417), Vector2(3933, 2967), Vector2(3833, 2533), Vector2(3883, 2083),
	Vector2(4000, 1633), Vector2(4117, 1333), Vector2(4000, 833), Vector2(3915, 680), Vector2(3780, 590), Vector2(3593, 588),
	Vector2(3417, 642), Vector2(3285, 757), Vector2(3233, 901), Vector2(3167, 1167), Vector2(2900, 1217), Vector2(2667, 1033), Vector2(2600, 533), Vector2(2250, 350), Vector2(1833, 400),
	Vector2(1467, 483), Vector2(1480, 800), Vector2(1470, 1100), Vector2(1400, 1380), Vector2(1250, 1450), Vector2(1033, 1390),
	Vector2(700, 1467), Vector2(367, 1500), Vector2(317, 1917), Vector2(500, 2267), Vector2(933, 2367), Vector2(1067, 2750),
	Vector2(867, 3167), Vector2(567, 3417), Vector2(833, 3600), Vector2(1333, 3500), Vector2(1600, 3317), Vector2(1933, 3433),
	Vector2(2180, 3180), Vector2(2350, 3060), Vector2(2520, 3080), Vector2(2660, 3250), Vector2(2780, 3550), Vector2(3033, 3817),
	Vector2(3417, 3917), Vector2(3833, 4083), Vector2(4000, 4300),
]

## Where the built ground and every baked height are kept between runs (GroundCache), named by a hash of the
## island's own scripts and ISLAND_VERSION: the engine's key sees the roads, pads and waters but not
## IslandTerrain's base grid (8-engine-requests.md). A file of another name is an older island's and is removed.
const GROUND_CACHE := "user://island_ground_%s.scn"
## Raise on any change to the island's relief: an exported game has no script text to hash (get_md5 gives ""),
## and user:// outlives its versions, so this alone renames the cache there.
const ISLAND_VERSION := 1
const ISLAND_SCRIPTS: Array[String] = ["world_map", "island_terrain", "island_roads", "island_towns", "settlement",
	"island_places", "island_sites", "district"]

static var _terrain: IslandTerrain
## How long add_island's phases took, in ms ({shape, roads, towns, places, grade}): for plan.md's budget.
static var timings := {}
## Route 1's points as built (bent), from the City's north edge round to its west edge.
static var route1: Array = []


## Fills `l` (the city's layout, already in world metres) out to the whole island and grades it.
static func add_island(l: EstateLayout) -> void:
	l.size = SIZE
	var t := IslandTerrain.new(SEED)
	_terrain = t
	l.terrain = t
	# IslandLook.far_land is the far ground, in the island's colours.
	l.distant_ground = false
	l.ground_cache = ground_cache()
	var t0 := Time.get_ticks_usec()
	t.shape(SIZE, coasts(), _shapes(), _shores())
	_pads(t)
	_waters(t)
	timings.shape = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	_roads(l, t)
	timings.roads = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	IslandTowns.add(l, t)
	timings.towns = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	IslandPlaces.add(l, t)
	timings.places = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	t.grade(l.roads)
	timings.grade = (Time.get_ticks_usec() - t0) / 1000.0


static func terrain() -> IslandTerrain:
	return _terrain


## GROUND_CACHE for this island's scripts, any other island's file removed.
static func ground_cache() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(str(ISLAND_VERSION).to_utf8_buffer())
	for name in ISLAND_SCRIPTS:
		ctx.update(FileAccess.get_md5("res://scripts/world/%s.gd" % name).to_utf8_buffer())
	var path := GROUND_CACHE % ctx.finish().hex_encode().left(12)
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with("island_ground_") and not file.begins_with(path.get_file()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	return path


## The coasts as drawn: the main island first, then the isles, each smoothed.
static func coasts() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = [smooth(COAST, COAST_PIECES)]
	for name: String in ISLES:
		out.append(smooth(ISLES[name], COAST_PIECES))
	return out


## The closed outline through `points` as a Catmull-Rom curve, `pieces` legs between each two.
static func smooth(points: Array, pieces: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n:
		var a: Vector2 = points[(i - 1 + n) % n]
		var b: Vector2 = points[i]
		var c: Vector2 = points[(i + 1) % n]
		var d: Vector2 = points[(i + 2) % n]
		for k in pieces:
			var f := float(k) / pieces
			out.append(0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f))
	return out


## The landmarks (IslandPlaces.landmarks) with their base heights: on the ground, on the sea for what
## floats, on the pier's deck for what stands on it, at the gorge's floor for the dam.
static func landmarks(l: EstateLayout) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pier_deck := 0.0
	for spec: Dictionary in IslandPlaces.landmarks:
		var s := spec.duplicate()
		var xz: Vector2 = s.at
		var y := ground_at(xz)
		if s.get("float", false):
			y = s.get("level", SEA_LEVEL)
		elif s.kind == &"pier":
			pier_deck = y + float(s.deck)
		elif s.get("on_pier", false):
			y = pier_deck
		elif s.kind == &"dam":
			y = float(s.foot)
			s.height = float(s.crest) - y
		elif s.has("y"):
			y = float(s.y)
		s.at = Vector3(xz.x, y, xz.y)
		out.append(s)
	return out


## The ground's height at `xz` off the roads, as a streamed cell bakes it, without baking the cell:
## for things placed once at start (landmarks), where baking every cell they stand in would cost seconds.
static func ground_at(xz: Vector2) -> float:
	return _terrain.rough_height_at(xz)


## Where a named island spot (IslandPlaces._places) is, on the ground.
static func spot(l: EstateLayout, name: StringName) -> Vector3:
	var at: Vector3 = l.places[name].pos
	return Vector3(at.x, l.height_at(Vector2(at.x, at.z)), at.z)


## The place name at `xz` outside the city: the settlement whose footprint holds it, else the nearest region.
static func region_at(xz: Vector2) -> String:
	var town := IslandTowns.name_at(xz)
	if town != "":
		return town
	var best := ""
	var near := INF
	for name: String in REGIONS:
		var d := xz.distance_to(REGIONS[name])
		if d < near:
			near = d
			best = name
	return best


## How dry the ground is at `xz`, 0..1: the Red Flats' ochre desert, its edge fading over DESERT_FADE.
static func dryness(xz: Vector2) -> float:
	return smoothstep(DESERT_FADE.x, DESERT_FADE.y, polygon_distance(xz, DESERT))


## Whether the shore at `xz` may be sand, 0..1: along the coast, not on the city's quay.
static func sandiness(xz: Vector2) -> float:
	if District.RECT.grow(30.0).has_point(xz) or _terrain == null:
		return 0.0
	return 1.0 - smoothstep(120.0, 200.0, _terrain.coast_distance(xz))


## Volcanic ash on Ember Isle's cone, 0..1: thick up the mountain, thinning towards its shore.
static func ash(xz: Vector2) -> float:
	var r := ((xz - VOLCANO) / VOLCANO_RADII).length()
	return 1.0 - smoothstep(0.55, 0.95, r)


## Lava at `xz`, 0..1: the two flows from the crater down to the sea, and the crater's lake.
static func lava(xz: Vector2) -> float:
	var d := xz.distance_to(VOLCANO) - 20.0
	for flow: Array in LAVA:
		d = minf(d, IslandTerrain._along_line(xz, PackedVector2Array(flow)).x)
	return 1.0 - smoothstep(8.0, 30.0, d)


## Signed distance from `xz` to the polygon `points`' edge: positive inside.
static func polygon_distance(xz: Vector2, points: Array) -> float:
	var poly := PackedVector2Array(points)
	var d := INF
	for k in poly.size():
		d = minf(d, xz.distance_to(Geometry2D.get_closest_point_to_segment(xz, poly[k], poly[(k + 1) % poly.size()])))
	return d if Geometry2D.is_point_in_polygon(xz, poly) else -d


static func _shapes() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# Low rolling land everywhere; higher swells in Millbrook Vale, dunes in the Red Flats.
		{type = "rolling", rect = Rect2(Vector2.ZERO, SIZE), height = 14.0, scale = 1.0},
		{type = "rolling", rect = Rect2(1450, 1850, 1750, 1200), height = 22.0, scale = 1.3},
		{type = "rolling", rect = Rect2(100, 2850, 2300, 2000), height = 8.0, scale = 0.5},
		# The massifs.
		{type = "peak", at = SPIRE, radii = Vector2(650, 500), rot = 0.15, height = SPIRE_HEIGHT - 14.0, power = 1.15},
		{type = "peak", at = GULL_PENINSULA, radii = Vector2(330, 380), rot = 0.0, height = 88.0, power = 1.2},
		{type = "peak", at = HOLLOW_WOODS, radii = Vector2(400, 460), rot = 0.0, height = 108.0, power = 1.25},
		{type = "peak", at = CASTLE_HILL, radii = Vector2(240, 190), rot = 0.0, height = 62.0, power = 1.0},
		{type = "peak", at = CAPE_HEIGHTS, radii = Vector2(400, 370), rot = 0.0, height = 128.0, power = 1.1},
		# The volcano's cone runs up past its rim height: the crater takes its top off.
		{type = "peak", at = VOLCANO, radii = VOLCANO_RADII, rot = 0.0, height = VOLCANO_HEIGHT / (1.0 - CRATER_RADIUS / VOLCANO_RADII.x) - 10.0, power = 1.0},
		# The gorge's table south of the reservoir, Kettle's table and the hills on its rim either side of the dam.
		{type = "flat", at = Vector2(3640, 1700), radii = Vector2(330, 470), rot = 0.0, height = 55.0, edge = 320.0},
		{type = "flat", at = KETTLE.at, radii = Vector2(400, 300), rot = KETTLE.rot, height = KETTLE_TABLE, edge = 250.0},
		{type = "peak", at = Vector2(3330, 1200), radius = 230.0, height = 15.0, power = 1.0},
		{type = "peak", at = Vector2(3880, 1150), radius = 230.0, height = 15.0, power = 1.0},
	]
	out.append_array(_kettle_rim())
	for terrace: Dictionary in TERRACES:
		var shelf := terrace.duplicate()
		shelf.type = "flat"
		out.append(shelf)
	out.append_array([
		# Basins: the lakes', the salt pan's, the marsh's.
		{type = "flat", at = KETTLE.at, radii = KETTLE.radii, rot = KETTLE.rot, height = RESERVOIR_LEVEL - 1.5, edge = LAKE_EDGE},
		{type = "flat", at = SALT_PAN.at, radii = SALT_PAN.radii, rot = SALT_PAN.rot, height = SALT_PAN.height, edge = 90.0},
		{type = "flat", at = MARSH.at, radii = MARSH.radii, rot = MARSH.rot, height = MARSH.height, edge = 160.0},
		{type = "flat", at = STRAND.at, radii = STRAND.radii, rot = 0.0, height = STRAND.height, edge = 60.0},
	])
	# Each lake on a shelf a little above its level (a slope's lake gets a bank on its low side), dug out
	# inside where the lake is wider than the grid shows (a pond's own bed is its water's channel).
	for lake: Dictionary in LAKES:
		out.append({type = "flat", at = lake.at, radii = lake.radii + Vector2(LAKE_SHELF, LAKE_SHELF), rot = lake.rot,
			height = lake.level + 1.5, edge = 60.0})
		if minf(lake.radii.x, lake.radii.y) > 2.0 * IslandTerrain.STEP:
			out.append({type = "flat", at = lake.at, radii = lake.radii, rot = lake.rot, height = lake.level - 1.5, edge = LAKE_EDGE})
	# The Vlna's valleys, stepping down reach by reach: a gorge below the dam, then a broad valley.
	out.append(_valley(RIVER.slice(0, GORGE_REACHES), 18.0, 70.0))
	out.append(_valley(RIVER.slice(GORGE_REACHES), 30.0, 200.0))
	for creek: Array in CREEKS:
		out.append(_valley(creek, 10.0, 50.0))
	# Sharp shapes: lake isles, the mesas, Starfall Crater, Dry Creek Canyon, the volcano's crater.
	for lake: Dictionary in LAKES:
		if lake.has("isle"):
			out.append({type = "plateau", at = lake.isle.at, radii = lake.isle.radii - Vector2.ONE * ISLE_EDGE / 2.0, rot = lake.rot,
				height = ISLE_RISE + 1.5, edge = ISLE_EDGE})
	for m: Dictionary in MESAS:
		out.append({type = "plateau", at = m.at, radii = m.radii, rot = 0.4, height = m.height, edge = 14.0})
	out.append({type = "crater", at = STARFALL_CRATER, radius = 117.0, rim = 25.0, rim_width = 60.0, depth = 18.0, lowest = SEA_LEVEL + 4.0})
	out.append({type = "canyon", points = PackedVector2Array(DRY_CREEK), depths = PackedFloat32Array(DRY_CREEK_DEPTHS), floor = 21.0, top = 60.0, lowest = 3.0})
	out.append({type = "crater", at = VOLCANO, radius = CRATER_RADIUS, rim = 0.0, rim_width = 0.0, depth = 65.0, lowest = 100.0})
	# Rock on the mountains and the volcano, dunes in the desert, quiet ground round the City and the marsh.
	out.append_array([
		{type = "rough", at = SPIRE, radius = 700.0, amount = 2.2},
		{type = "rough", at = VOLCANO, radius = 450.0, amount = 1.4},
		{type = "rough", at = RED_FLATS, radius = 1000.0, amount = 0.6},
		{type = "rough", at = District.RECT.get_center(), radius = 1000.0, amount = 0.15},
		{type = "rough", at = MARSH.at, radius = 450.0, amount = 0.1},
		{type = "rough", at = KETTLE.at, radius = 2.0 * (KETTLE.radii.x + 60.0), amount = 0.15},
	])
	for lake: Dictionary in LAKES:
		out.append({type = "rough", at = lake.at, radius = 2.0 * (maxf(lake.radii.x, lake.radii.y) + 60.0), amount = 0.15})
	for terrace: Dictionary in TERRACES:
		out.append({type = "rough", at = terrace.at, radius = maxf(terrace.radii.x, terrace.radii.y) + TERRACE_QUIET, amount = TERRACE_ROUGH})
	return out


## The Kettle hills' ridges: the crest's oval round the reservoir, cut into arcs where it passes the dam
## or Route 1 crosses it.
static func _kettle_rim() -> Array[Dictionary]:
	var radii: Vector2 = KETTLE.radii + Vector2(RIM_OUT, RIM_OUT)
	var crest: Array[Vector2] = []
	for k in RIM_SIDES:
		var a := TAU * k / RIM_SIDES
		crest.append(KETTLE.at + (Vector2(cos(a), sin(a)) * radii).rotated(KETTLE.rot))
	var passes: Array[Vector2] = [Vector2((DAM_SPAN.x + DAM_SPAN.y) / 2.0, DAM_Z)]
	for k in RIM_SIDES:
		for j in ROUTE1.size() - 1:
			var hit: Variant = Geometry2D.segment_intersects_segment(crest[k], crest[(k + 1) % RIM_SIDES], ROUTE1[j], ROUTE1[j + 1])
			if hit != null:
				passes.append(hit)
	var open := func(p: Vector2) -> bool: return passes.any(func(q: Vector2) -> bool: return p.distance_to(q) < RIM_PASS)
	# Walk the ring from a point in the dam's pass, so every arc comes out whole.
	var start := 0
	for k in RIM_SIDES:
		if crest[k].distance_to(passes[0]) < crest[start].distance_to(passes[0]):
			start = k
	var out: Array[Dictionary] = []
	var arc := PackedVector2Array()
	for i in RIM_SIDES + 1:
		var p := crest[(start + i) % RIM_SIDES]
		if not open.call(p):
			arc.append(p)
		elif arc.size() > 1:
			out.append({type = "ridge", points = arc, height = RIM_RISE, width = RIM_WIDTH, power = 0.8})
			arc = PackedVector2Array()
		else:
			arc.clear()
	return out


## A valley along `reaches`' points, its floor just above each reach's level (and above the sea, so a
## reach at sea level runs through low dry ground rather than drowning it).
static func _valley(reaches: Array, inner: float, outer: float) -> Dictionary:
	var points := PackedVector2Array()
	var floors := PackedFloat32Array()
	for reach: Dictionary in reaches:
		for p: Vector2 in reach.points:
			points.append(p)
			floors.append(maxf(reach.level + 0.4, SEA_LEVEL + 2.5))
	return {type = "valley", points = points, floors = floors, inner = inner, outer = outer}


## Where the coast is a beach, a cliff or the City's quay: entries along each line (later ones win).
static func _shores() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: Array in BEACHES:
		_shore_along(out, PackedVector2Array(line), BEACH_WIDTH, 110.0)
	for line: Array in CLIFFS:
		_shore_along(out, PackedVector2Array(line), CLIFF_WIDTH, 90.0)
	for name: String in ISLES:
		if name != "Ember Isle" and name != "Gull Isle":
			out.append({at = _middle(ISLES[name]), radius = 120.0, width = 12.0})
	_shore_along(out, PackedVector2Array([Vector2(QUAY_X, District.RECT.position.y - 10.0), Vector2(QUAY_X, District.RECT.end.y - 20.0)]), QUAY_WIDTH, 60.0)
	return out


static func _shore_along(out: Array[Dictionary], line: PackedVector2Array, width: float, radius: float) -> void:
	for k in line.size() - 1:
		var steps := maxi(ceili(line[k].distance_to(line[k + 1]) / (radius * 0.6)), 1)
		for i in steps + (1 if k == line.size() - 2 else 0):
			out.append({at = line[k].lerp(line[k + 1], float(i) / steps), radius = radius, width = width})


static func _middle(points: Array) -> Vector2:
	var sum := Vector2.ZERO
	for p: Vector2 in points:
		sum += p
	return sum / points.size()


static func _waters(t: IslandTerrain) -> void:
	_lake(t, KETTLE, RESERVOIR_LEVEL)
	for lake: Dictionary in LAKES:
		_lake(t, lake, lake.level)
	for reach: Dictionary in RIVER:
		t.add_water(PackedVector2Array(reach.points), RIVER_WIDTH, reach.level)
	for creek: Array in CREEKS:
		for reach: Dictionary in creek:
			t.add_water(PackedVector2Array(reach.points), CREEK_WIDTH, reach.level)


## A lake filling the oval `lake` ({at, radii, rot}): a closed ring of water round the oval, wide enough to
## cover its middle, so it has no ends (a water's surface ends square where its carved bed ends round).
static func _lake(t: IslandTerrain, lake: Dictionary, level: float) -> void:
	if lake.has("isle"):
		_lake_round_isle(t, lake, level)
		return
	var radii: Vector2 = lake.radii
	var width := minf(radii.x, radii.y) * 1.2
	var ring := PackedVector2Array()
	var sides := 24
	for k in sides + 2:
		var a := TAU * k / sides
		ring.append(lake.at + (Vector2(cos(a), sin(a)) * (radii - Vector2.ONE * width / 2.0)).rotated(lake.rot))
	t.add_water(ring, width, level)


## A lake with a dry isle in it: one water winding out from a ring round the isle to a ring along the
## lake's edge, its turns close enough to overlap, so it covers all but the isle and has no open end.
static func _lake_round_isle(t: IslandTerrain, lake: Dictionary, level: float) -> void:
	var isle: Dictionary = lake.isle
	var half := Vector2.ONE * ISLE_WATER / 2.0
	var inner: Vector2 = isle.radii + half
	var outer: Vector2 = lake.radii - half
	var turns := ceili(maxf(outer.x - inner.x, outer.y - inner.y) / (ISLE_WATER * 0.8))
	var sides := 16
	var path := PackedVector2Array()
	for k in sides * (turns + 2) + 2:
		var f := clampf(float(k - sides) / (sides * turns), 0.0, 1.0)
		var a := TAU * k / sides
		var centre: Vector2 = (isle.at as Vector2).lerp(lake.at, f)
		path.append(centre + (Vector2(cos(a), sin(a)) * inner.lerp(outer, f)).rotated(lake.rot))
	t.add_water(path, ISLE_WATER, level)


static func _pads(t: IslandTerrain) -> void:
	t.add_pad(District.RECT.grow(RING + 8.0), 0.0, 90.0)


static func ground(t: IslandTerrain, xz: Vector2) -> float:
	return roundf(t.base_at(xz))


## A road through `points`, its legs at any angle.
static func road(l: EstateLayout, points: Array, width: float, verge := &"grass", surface := &"asphalt") -> void:
	for k in points.size() - 1:
		var a: Vector2 = points[k]
		var b: Vector2 = points[k + 1]
		var road := {from = a, to = b, width = width, verge = verge, lane_offset = width / 4.0}
		if surface != &"asphalt":
			road.surface = surface
		l.roads.append(road)


## `points` with each corner rounded into an arc of up to `radius` m, in legs of at least BEND_LEG m that turn
## at most BEND_STEP_DEGREES each, so traffic runs on through (LaneGraph.is_bend). A corner on a road already
## in `l` stays sharp: it is a junction. A closed line (first point = last) is rounded all the way round.
static func bend(l: EstateLayout, points: Array, radius: float) -> Array:
	var closed := (points[0] as Vector2).is_equal_approx(points[points.size() - 1])
	var src: Array = points.slice(0, points.size() - 1) if closed else points.duplicate()
	var n := src.size()
	var out: Array = []
	for i in n:
		var p: Vector2 = src[i]
		if not (closed or (i > 0 and i < n - 1)) or _on_road(l, p):
			out.append(p)
			continue
		var a: Vector2 = src[(i - 1 + n) % n]
		var b: Vector2 = src[(i + 1) % n]
		if p.distance_to(a) < 0.5 or p.distance_to(b) < 0.5:
			out.append(p)
			continue
		var into := (p - a).normalized()
		var turn := into.angle_to((b - p).normalized())
		if absf(turn) < 0.02:
			out.append(p)
			continue
		var half := tan(absf(turn) / 2.0)
		var cut := minf(radius * half, minf(p.distance_to(a), p.distance_to(b)) * 0.5)
		var r := cut / half
		var start := p - into * cut
		var centre := start + into.rotated(signf(turn) * PI / 2.0) * r
		var steps := clampi(ceili(absf(turn) / deg_to_rad(BEND_STEP_DEGREES)), 1, maxi(1, floori(r * absf(turn) / BEND_LEG)))
		for k in steps + 1:
			out.append(centre + (start - centre).rotated(turn * k / steps))
	if closed:
		out.append(out[0])
	return out


static func _on_road(l: EstateLayout, p: Vector2) -> bool:
	for i in l.near(&"roads", p, 1.0):
		if EstateLayout.segment_distance(l.roads[i], p) < 1.0:
			return true
	return false


static func _roads(l: EstateLayout, t: IslandTerrain) -> void:
	var city := District.RECT.grow(RING)
	# The ring round the city, every street end joined to it.
	road(l, [city.position, Vector2(city.end.x, city.position.y), city.end, Vector2(city.position.x, city.end.y), city.position],
		District.SIDE_WIDTH, &"pavement")
	for road: Dictionary in l.roads.duplicate():
		for end: Vector2 in [road.from, road.to]:
			var out := Vector2.ZERO
			if is_equal_approx(end.x, District.RECT.position.x): out = Vector2(-RING, 0)
			elif is_equal_approx(end.x, District.RECT.end.x): out = Vector2(RING, 0)
			elif is_equal_approx(end.y, District.RECT.position.y): out = Vector2(0, -RING)
			elif is_equal_approx(end.y, District.RECT.end.y): out = Vector2(0, RING)
			if out != Vector2.ZERO:
				l.roads.append({from = end, to = end + out, width = road.width, lane_offset = road.get("lane_offset", road.width / 4.0)})
	_route1(l, t, city)
	IslandRoads.add(l, t)


## Route 1 round the island: off the ring on the avenue's line north, back onto it on the main road's line
## from the west. Bent, its ground shaped to an even climb, then laid.
static func _route1(l: EstateLayout, t: IslandTerrain, city: Rect2) -> void:
	var points: Array = [Vector2(District.AVENUE_X, city.position.y)]
	points.append_array(ROUTE1)
	points.append(Vector2(city.position.x, District.MAIN_Z))
	route1 = _legs(bend(l, points, 250.0), TRUNK_LEG)
	IslandRoads.shape(t, route1, HIGHWAY, [0, route1.size() - 1] as Array[int])
	road(l, route1, HIGHWAY)


## `points` with every leg longer than `most` split into equal straight pieces, and none of no length.
static func _legs(points: Array, most: float) -> Array:
	var out: Array = [points[0]]
	for k in range(1, points.size()):
		var a: Vector2 = out[-1]
		var b: Vector2 = points[k]
		if a.distance_to(b) < 0.5:
			continue
		var pieces := maxi(ceili(a.distance_to(b) / most), 1)
		for i in range(1, pieces + 1):
			out.append(a.lerp(b, float(i) / pieces))
	return out
