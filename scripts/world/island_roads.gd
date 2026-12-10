class_name IslandRoads
extends RefCounted
## The island's ways besides Route 1 (spec.md § Ways): Route 2 up the island's spine, the country roads,
## the dirt tracks and the trails, each laid by its class (WorldMap.HIGHWAY, COUNTRY, TRACK, TRAIL wide),
## joined to the roads already laid, bent round its corners and planned to climb no steeper than the
## engine's grade (the Spire's roads by serpentines). Points are the concept's, in metres (x east, z
## south); add() moves an end onto the road it joins. Ways the concept sends over the sea end at the shore
## until the engine has sea bridges (plan.md decision 4).

## {name, points, kind}: kinds &"highway", &"country", &"track", &"trail". Laid in this order, each
## joining the ones before it. A `spur` joins at its start only; a `climb` ({centre, from, to, spiral}) is
## traced up a summit instead of drawn (_climb); a `drop` (why) is not laid, only noted.
const WAYS: Array[Dictionary] = [
	# Route 2 from the City's west side over the Delta Bridge to Route 1 by the Salt Inlet; Route 1 runs on
	# round the inlet's head to Saltby (it takes the concept's Route 2 line there), where Route 2 leaves it
	# again north through Millbrook and Fernhill up to Spire Pass and down to Route 1 at Smugglers' Bay.
	# The concept's Saddle Tunnel ran 100 m from Route 1 on the Spire's east foot: Route 1 takes its place.
	{name = "Route 2", kind = &"highway", points = [Vector2(4000, 4550), Vector2(3667, 4500), Vector2(3333, 4367), Vector2(3133, 4133),
		Vector2(2933, 3833)]},
	{name = "Route 2 north", kind = &"highway", points = [Vector2(2533, 3083), Vector2(2317, 2750), Vector2(2167, 2333), Vector2(2183, 1917),
		Vector2(2417, 1600), Vector2(2333, 1367), Vector2(2500, 1200), Vector2(2667, 1033)]},
	# Route 1's line west of the Fjord Bridge, over the Gull Peninsula's east flank to the fjord's mouth.
	{name = "Fjord road", kind = &"highway", points = [Vector2(367, 1500), Vector2(433, 1083), Vector2(700, 1060), Vector2(900, 860),
		Vector2(1000, 600)]},
	{name = "R0", kind = &"country", points = [Vector2(2167, 2333), Vector2(2583, 2417), Vector2(3000, 2367), Vector2(3433, 2317), Vector2(3833, 2533)]},
	{name = "R1", kind = &"country", points = [Vector2(2167, 2333), Vector2(1750, 2267), Vector2(1367, 2217), Vector2(1083, 2167), Vector2(933, 2367)]},
	{name = "R2", kind = &"country", points = [Vector2(2183, 1917), Vector2(2500, 1850), Vector2(2750, 1800), Vector2(3167, 1583), Vector2(3533, 1317),
		Vector2(4000, 1633)]},
	{name = "R3", kind = &"country", points = [Vector2(2183, 1917), Vector2(1950, 1650), Vector2(1750, 1500)]},
	# West of Mirror Lake to Route 1 at the fjord's head (Route 1 runs up the fjord's east shore).
	{name = "R4", kind = &"country", points = [Vector2(1367, 2217), Vector2(1300, 1990), Vector2(1090, 1730), Vector2(1033, 1367)]},
	{name = "R5", kind = &"country", points = [Vector2(2167, 2333), Vector2(2000, 2667), Vector2(1850, 2967), Vector2(1600, 3317)]},
	# Off Route 1 west of R5's junction (a crossroads there leaves R5's last bend no room).
	{name = "R6", kind = &"country", points = [Vector2(1545, 3355), Vector2(1367, 3717), Vector2(1067, 4083), Vector2(700, 4230), Vector2(367, 4333),
		Vector2(183, 4433)]},
	{name = "R7", kind = &"country", points = [Vector2(1662, 3350), Vector2(1750, 3833), Vector2(1930, 4340), Vector2(1667, 4733)]},
	# From Route 1 to the Inlet Bridge's west end, then down the inlet's west shore between the two mesas.
	{name = "R8", kind = &"country", points = [Vector2(1933, 3433), Vector2(2230, 3630), Vector2(2120, 3980), Vector2(1975, 4060), Vector2(1945, 4200),
		Vector2(2010, 4690)]},
	{name = "R9", kind = &"country", points = [Vector2(2583, 2417), Vector2(2833, 2750), Vector2(2600, 3033), Vector2(2533, 3083)]},
	{name = "R10", kind = &"country", points = [Vector2(3000, 2367), Vector2(2917, 2833), Vector2(3267, 3167), Vector2(3583, 3500), Vector2(3833, 3917)]},
	# Up the gorge's west rim (its floor is the river's) to Gorge Halt.
	{name = "R11", kind = &"country", points = [Vector2(3370, 2324), Vector2(3400, 2120), Vector2(3450, 1930), Vector2(3490, 1770)]},
	{name = "R12", kind = &"country", points = [Vector2(3933, 2967), Vector2(4010, 2760), Vector2(3983, 2600)]},
	{name = "R13", kind = &"country", points = [Vector2(3950, 3417), Vector2(4417, 3467), Vector2(4833, 3467), Vector2(4917, 4000), Vector2(4633, 4167)]},
	{name = "R14", kind = &"country", points = [Vector2(4083, 4883), Vector2(3750, 4800), Vector2(3583, 4633)]},
	# Round Cape Heights north of the Highcliff tarn (clear of its bank), low along the north shore and up the
	# cliffs' top on the east (over the dome it cut 29 m deep), and back along East Bay's shore into
	# Harbourside, ending on R12's straight (the concept has both end at (3983, 2600), where R12 bends onto
	# Route 1 and a crossing has no room).
	{name = "R15", kind = &"country", points = [Vector2(4000, 1633), Vector2(4333, 1667), Vector2(4583, 1460), Vector2(4720, 1490),
		Vector2(4830, 1560), Vector2(4910, 1650), Vector2(4930, 1800), Vector2(4900, 1950), Vector2(4800, 2080), Vector2(4750, 2120), Vector2(4500, 2190), Vector2(4250, 2260), Vector2(4080, 2420), Vector2(4040, 2600), Vector2(4004, 2720)]},
	{name = "R16", kind = &"country", points = [Vector2(4000, 833), Vector2(4250, 700), Vector2(4500, 550), Vector2(4750, 350), Vector2(4950, 267)]},
	# Route 1 to Cove End, dropped (`drop`, noted at run time): it crossed the Kettle hills' north crest 44 m deep,
	# and the hills fall to the sea all along the north coast, so no line along their flank climbs within 8 %.
	# Cove End stands on Route 1 by the reservoir's north shore instead (IslandTowns), where the concept has its
	# diner.
	{name = "R17", kind = &"country", points = [Vector2(3750, 550), Vector2(3433, 433), Vector2(3267, 533)],
		drop = "it crossed the Kettle hills' north crest 44 m deep; Cove End stands on Route 1"},
	{name = "R18", kind = &"country", points = [Vector2(2667, 1033), Vector2(2833, 833), Vector2(2800, 600)]},
	# The Spire's summit road: a serpentine up the south face, then winding round the cone (too narrow
	# for hairpins) to a car park beside the Radio Mast.
	{name = "R19", kind = &"country", climb = {centre = WorldMap.SPIRE, from = Vector2(2333, 1367), to = SUMMIT_PARK, spiral = 160.0}},
	# Off the Fjord road round the Gull Peninsula's north slope to Pinegate (the concept's line ran over the
	# summit, 45 m deep).
	{name = "R20", kind = &"country", points = [Vector2(985, 640), Vector2(900, 520), Vector2(780, 450), Vector2(640, 470), Vector2(560, 430)]},
	{name = "R21", kind = &"country", points = [Vector2(317, 1917), Vector2(250, 1667)]},
	# Round Castle Hill up to the ruin.
	{name = "R22", kind = &"country", climb = {centre = WorldMap.CASTLE_HILL, from = Vector2(3049, 1645), to = WorldMap.CASTLE_HILL + Vector2(-50, 0), spiral = INF}},
	{name = "R23", kind = &"country", points = [Vector2(2833, 2750), Vector2(3167, 2833), Vector2(3267, 3167)]},
	{name = "R24", kind = &"country", points = [Vector2(1750, 2267), Vector2(1667, 2583), Vector2(1850, 2967)]},
	{name = "R25", kind = &"country", points = [Vector2(1333, 3500), Vector2(1167, 3167), Vector2(1133, 2933)]},
	# West of the mesa the concept's corner sat on.
	{name = "R26", kind = &"country", points = [Vector2(567, 3432), Vector2(260, 3650), Vector2(300, 3900), Vector2(330, 4040)]},
	{name = "R27", kind = &"country", points = [Vector2(3133, 4133), Vector2(3067, 4500), Vector2(3133, 4800)]},
	# Down the Salt Inlet's east shore from Route 1 (the Inlet Bridge's east end).
	{name = "R28", kind = &"country", points = [Vector2(2850, 3640), Vector2(2767, 4000), Vector2(2833, 4333)]},
	# Off R2 by Ridgeway below the Kettle hills' south-west arc (the concept's line from the dam's foot crossed it,
	# 29 m deep).
	{name = "R29", kind = &"country", points = [Vector2(3390, 1425), Vector2(3300, 1395), Vector2(3200, 1300), Vector2(3167, 1167)]},
	{name = "X1", kind = &"country", points = [Vector2(3067, 4500), Vector2(2933, 4500)]},
	{name = "X2", kind = &"country", points = [Vector2(3583, 3500), Vector2(3950, 3417)]},
	# Off R10 past its river bridge, by the Drive-In to Route 1.
	{name = "X3", kind = &"country", points = [Vector2(3364, 3268), Vector2(3717, 3250), Vector2(3933, 2967)]},
	{name = "X4", kind = &"country", points = [Vector2(2017, 4425), Vector2(2108, 4433)]},
	{name = "T0", kind = &"track", points = [Vector2(1850, 2967), Vector2(2167, 3000)]},
	{name = "T1", kind = &"track", points = [Vector2(1520, 2240), Vector2(1560, 2050), Vector2(1640, 1900)]},
	{name = "T2", kind = &"track", points = [Vector2(2583, 2417), Vector2(2667, 2083)]},
	# From the Bay Tunnel's north end up Hollow Woods to the Sawmill.
	{name = "T3", kind = &"track", climb = {centre = WorldMap.HOLLOW_WOODS, from = Vector2(933, 2367), to = Vector2(633, 1800)}},
	{name = "T4", kind = &"track", points = [Vector2(3750, 2417), Vector2(3883, 2750)]},
	# From Pinecrest up the Spire's west face to the Ridge Observatory, then round the flank to the Ski
	# Lodge. The concept's last leg on to the summit is left out: R19 reaches it.
	{name = "T5", kind = &"track", climb = {centre = WorldMap.SPIRE, from = Vector2(1750, 1500), to = Vector2(1700, 933)}},
	{name = "T5 north", kind = &"track", spur = true, points = [Vector2(1700, 933), Vector2(1640, 740), Vector2(1833, 550)]},
	{name = "T6", kind = &"track", points = [Vector2(4950, 267), Vector2(5050, 283)]},
	{name = "T7", kind = &"track", points = [Vector2(1067, 4083), Vector2(1367, 3883)]},
	{name = "T8", kind = &"track", points = [Vector2(700, 4230), Vector2(667, 3817)]},
	{name = "T9", kind = &"track", points = [Vector2(2033, 4700), Vector2(1750, 4533)]},
	{name = "T10", kind = &"track", points = [Vector2(3067, 4500), Vector2(2833, 4750)]},
	{name = "T11", kind = &"track", points = [Vector2(3583, 4633), Vector2(3417, 4833)]},
	{name = "T12", kind = &"track", points = [Vector2(1000, 3667), Vector2(1133, 3417), Vector2(1033, 3167)]},
	# Off Route 1 down to the fish farm's pens in the fjord.
	{name = "T13", kind = &"track", points = [Vector2(1475, 960), Vector2(1380, 940)]},
	{name = "T15", kind = &"track", points = [Vector2(4750, 2083), Vector2(4917, 2250)]},
	# Off R21 to Westcliff's cove.
	{name = "T17", kind = &"track", spur = true, points = [Vector2(262, 1760), Vector2(200, 1833)]},
	{name = "T18", kind = &"track", points = [Vector2(2167, 3000), Vector2(2260, 3125)]},
	# Footpaths (no cars), on the ground as it lies.
	{name = "P0", kind = &"trail", points = [Vector2(550, 1767), Vector2(433, 2000), Vector2(550, 2217), Vector2(750, 2300)]},
	{name = "P1", kind = &"trail", points = [Vector2(633, 1800), Vector2(750, 1583), Vector2(933, 1500)]},
	{name = "P2", kind = &"trail", points = [Vector2(700, 4230), Vector2(950, 4225), Vector2(1333, 4367), Vector2(1600, 4420), Vector2(1800, 4520)]},
	{name = "P3", kind = &"trail", points = [Vector2(330, 4060), Vector2(500, 4000), Vector2(667, 3817)]},
	{name = "P4", kind = &"trail", points = [Vector2(2883, 1650), Vector2(2833, 1333), Vector2(2750, 967)]},
	{name = "Spire Downhill", kind = &"trail", points = [Vector2(2050, 800), Vector2(2150, 933), Vector2(2000, 1033), Vector2(2150, 1167),
		Vector2(1967, 1267), Vector2(2067, 1400), Vector2(1867, 1500), Vector2(1750, 1617)]},
]

## The Spire road's car park, under the summit beside the Radio Mast (IslandPlaces' `mast`).
const SUMMIT_PARK := Vector2(2045, 828)

## Each road kind's width, how round its corners are, and its surface (asphalt unless named).
const KINDS := {
	&"highway": {width = WorldMap.HIGHWAY, radius = 250.0},
	&"country": {width = WorldMap.COUNTRY, radius = 150.0},
	&"track": {width = WorldMap.TRACK, radius = 70.0, surface = &"gravel"},
}
## A trail is a footpath this wide (EstateLayout.paths), its corners this round.
const PATH_WIDTH := 2.5
const PATH_RADIUS := 30.0
## The steepest a way's levels are planned to climb: under TerrainShape.ROAD_GRADE, so the grid's
## readback stays inside it.
const GRADE := 0.07
## Levels are planned on the ground sampled at least this often, smoothed over SMOOTH either side.
const SAMPLE := 8.0
const SMOOTH := 80.0
## The ground is shaped to a way's levels by corridors about this long, where it lies further than
## CORRIDOR_SKIP from them (closer, the engine's grading does the rest).
const CORRIDOR := 120.0
const CORRIDOR_SKIP := 0.6
## A way's legs are split no longer than this.
const LEG := 100.0
## A way's end joins the nearest road within JOIN_REACH; onto a junction within JUNCTION_SNAP of where
## it lands (a crossroads) if that has fewer than MOST_LEGS legs (towns.md § 3.3), else the nearest point
## with room for LaneGraph's pull-backs (_fits), searched every ROOM_STEP along the roads near it.
## Vertices closer than CORNER_SNAP are tidied into one.
const JOIN_REACH := 220.0
const JUNCTION_SNAP := 35.0
const CORNER_SNAP := 6.0
const MOST_LEGS := 4
## A concept point this close past a moved join (JUNCTION_GAP + SLIDE), that the way doubles back from, goes.
const SLIDE := 45.0
const ROOM_STEP := 2.0
## _fits asks this much more room than the pull-backs need (bends and slants are read off the layout).
const ROOM_SPARE := 1.05
## How much more slanted than guessed a joining way's first leg may leave its road (degrees).
const GUESS_SLACK := 30.0
## A join is only made where the way's last APPROACH metres reach it without crossing another road.
const APPROACH := 60.0
## A crossing that leaves a road no room moves onto that road's corner if one is this close and has room.
const CROSS_SNAP := 12.0
## A way's bend next to a junction is merged into a straight leg (for the pull-backs) only while the corner
## beyond it still turns less than this (degrees; a bend, not a junction: LaneGraph.BEND_MAX_DEGREES).
const MERGE_TURN := 45.0
## Junctions keep at least this far apart, and roads meet at no flatter angle than JOIN_ANGLE degrees.
const JUNCTION_GAP := 25.0
const JOIN_ANGLE := 35.0
## A way keeps this far inland: what the concept runs past it (a sea bridge, a causeway) is cut off, and
## what is left shorter than SHORTEST is dropped.
const SHORE_KEEP := 15.0
const SHORTEST := 40.0
## A way keeps to ground this high too (a beach inside the coast line is cut off).
const SHORE_HIGH := WorldMap.SEA_LEVEL + 1.5
## Climbs (serpentines): traced in steps this long across the slope round a summit, turning back in
## hairpins of HAIRPIN radius (HAIRPIN_STEPS legs) where a leg has swept its share of the face: at least
## SWEEP radians either side of the face's middle, more where the legs need it to fan out LEG_GAP
## apart, but no further than SPIRAL_SWEEP. Within its `spiral` metres of the summit a climb winds round
## it instead, at the full GRADE (round a cone the rings close in as a climb slows). A trace gives up after
## CLIMB_MOST metres of steps.
const CLIMB_STEP := 10.0
const TRACE_TURN := 20.0
## The last straight to the top leaves the trace turning no more than this (degrees).
const FINAL_TURN := 35.0
## The tightest circle a trace turns in (CLIMB_STEP legs turning TRACE_TURN each).
const TURN_RADIUS := CLIMB_STEP / (2.0 * sin(deg_to_rad(TRACE_TURN) / 2.0))
## A trace running level this long without reaching its top ends where it came nearest.
const LEVEL_MOST := 400.0
## Once as high as its top, a climb keeps within this of its height.
const LEVEL_BAND := 3.0
## Within this of its top, a climb runs straight there whatever the ground (its corridor evens it).
const NEAR_TOP := 25.0
const HAIRPIN := 20.0
const HAIRPIN_STEPS := 7
const LEG_GAP := 45.0
const SWEEP := 0.6
const SPIRAL_SWEEP := 1.6
const CLIMB_MOST := 9000.0
## A climb is traced at most this many times, each a little gentler.
const CLIMB_TRIES := 4
## A climb keeps this far (plus half their width) from the roads laid, but within FOOT of where it starts.
const CLEAR := 16.0
const FOOT := 50.0
## A climb leaves its road straight for this many steps.
const FOOT_STEPS := 3
## A traced climb is thinned to legs no longer than THIN_LEG, each within THIN_ERROR of the trace.
const THIN_LEG := 50.0
const THIN_ERROR := 0.8

## Each way's points as laid (after joining, bending and splitting), by name.
static var ways := {}
## What add() had to change from the concept, or could not do: one line each.
static var notes := PackedStringArray()


## Lays every way of WAYS into `l`, shaping `t` under them. Route 1 must be laid already.
static func add(l: EstateLayout, t: IslandTerrain) -> void:
	ways.clear()
	notes.clear()
	for way: Dictionary in WAYS:
		if way.has("drop"):
			notes.append("%s: dropped (%s)" % [way.name, way.drop])
		elif way.kind == &"trail":
			_trail(l, t, way)
		else:
			_lay(l, t, way)


## A road: kept ashore, joined, bent (or traced up its climb), cut where it crosses roads, its levels
## planned and the ground shaped to them, then laid.
static func _lay(l: EstateLayout, t: IslandTerrain, way: Dictionary) -> void:
	var kind: Dictionary = KINDS[way.kind]
	var pts: Array
	if way.has("climb"):
		pts = _climb(l, t, way.name, way.climb, kind.width)
		if pts.is_empty():
			return
	else:
		pts = _ashore(t, way.points, way.name)
		if pts.size() < 2:
			return
		pts = WorldMap.bend(l, WorldMap._legs(_join_ends(l, pts, way.name, kind.width, way.get("spur", false)), INF), kind.radius)
	pts = _room(l, _tidy(l, _cross(l, WorldMap._legs(pts, LEG), way.name, kind.width)), kind.width, way.name)
	var pins: Array[int] = []
	for k in pts.size():
		if _legs_at(l, pts[k]) > 0:
			pins.append(k)
	var top := pins.duplicate()
	if way.has("climb") and not pins.has(pts.size() - 1):
		# The top is held at the ground too, so the levels make up what the hairpins climb too steeply.
		top.append(pts.size() - 1)
	if shape(t, pts, kind.width, top):
		pass
	elif shape(t, pts, kind.width, pins):
		notes.append("%s: its levels fall short of the top it climbs to" % way.name)
	else:
		notes.append("%s: its joins are too far apart in height for the grade" % way.name)
	WorldMap.road(l, pts, kind.width, &"grass", kind.get("surface", &"asphalt"))
	ways[way.name] = pts


## A trail: a footpath on the ground as it lies, its corners rounded.
static func _trail(l: EstateLayout, t: IslandTerrain, way: Dictionary) -> void:
	var pts := _ashore(t, way.points, way.name)
	if pts.size() < 2:
		return
	pts = WorldMap._legs(WorldMap.bend(l, pts, PATH_RADIUS), LEG)
	for k in pts.size() - 1:
		l.paths.append({from = pts[k], to = pts[k + 1], width = PATH_WIDTH})
	ways[way.name] = pts


# --- Shaping -------------------------------------------------------------------------------------------

## Plans levels along `line` (the ground smoothed, every climb held under GRADE, over waters a deck's
## height, never below the shore), held at the ground's height at the vertices in `pins` (where the way
## meets a road already laid), and shapes the ground to them with corridors. False, shaping nothing, when
## two held levels are too far apart for the grade.
static func shape(t: IslandTerrain, line: Array, width: float, pins: Array[int]) -> bool:
	var along := PackedFloat32Array()
	var ground := PackedFloat32Array()
	var vertex := PackedInt32Array()
	var held := {}
	var s := 0.0
	for k in line.size():
		var b: Vector2 = line[k]
		if k > 0:
			var a: Vector2 = line[k - 1]
			var pieces := maxi(ceili(a.distance_to(b) / SAMPLE), 1)
			for i in range(1, pieces):
				along.append(s + a.distance_to(b) * i / pieces)
				ground.append(_floor(t, a.lerp(b, float(i) / pieces)))
			s += a.distance_to(b)
		vertex.append(along.size())
		if k in pins:
			held[along.size()] = t._ground(b, false)
		along.append(s)
		ground.append(_floor(t, b))
	var levels := _plan(ground, along, held)
	if levels.is_empty():
		return false
	var from := 0
	for k in range(1, line.size()):
		if along[vertex[k]] - along[vertex[from]] < CORRIDOR and k < line.size() - 1 and not k in pins:
			continue
		var worst := 0.0
		for i in range(vertex[from], vertex[k] + 1):
			worst = maxf(worst, absf(levels[i] - ground[i]))
		if worst > CORRIDOR_SKIP:
			# The banks reach as far as the ground beside the road lies from its level (a cross-slope too).
			var side := worst
			for j in range(from, k + 1):
				var a: Vector2 = line[maxi(j - 1, 0)]
				var b: Vector2 = line[mini(j + 1, line.size() - 1)]
				var across := (b - a).normalized().orthogonal() * (width / 2.0 + IslandTerrain.CORRIDOR_VERGE + 10.0)
				for q: Vector2 in [line[j] + across, line[j] - across]:
					side = maxf(side, absf(t._ground(q, false) - levels[vertex[j]]))
			t.add_corridor(PackedVector2Array(line.slice(from, k + 1)), levels[vertex[from]], levels[vertex[k]], width,
				minf(side * IslandTerrain.CORRIDOR_RUN + 10.0, IslandTerrain.CORRIDOR_REACH))
		from = k
	return true


## The ground a road at `p` must keep over: above the shore, a deck's clearance over a water.
static func _floor(t: IslandTerrain, p: Vector2) -> float:
	var h := maxf(t._ground(p, false), WorldMap.SEA_LEVEL + 3.0)
	var level := t.water_level_at(p)
	return h if is_nan(level) else maxf(h, level + TerrainShape.BRIDGE_CLEARANCE)


## Levels for `ground` sampled at `along`: smoothed over SMOOTH either side, kept within GRADE of every
## held level ({sample: level}, the ends of a way with none), then every climb cut to GRADE one pass each
## way. Empty when two held levels are too far apart for the grade.
static func _plan(ground: PackedFloat32Array, along: PackedFloat32Array, held: Dictionary) -> PackedFloat32Array:
	var n := ground.size()
	if held.is_empty():
		held = {0: ground[0], n - 1: ground[n - 1]}
	var levels := PackedFloat32Array()
	levels.resize(n)
	var lo := 0
	var hi := 0
	var sum := 0.0
	for i in n:
		while hi < n and along[hi] <= along[i] + SMOOTH:
			sum += ground[hi]
			hi += 1
		while along[lo] < along[i] - SMOOTH:
			sum -= ground[lo]
			lo += 1
		levels[i] = sum / (hi - lo)
	var ok := true
	for i in n:
		var low := -INF
		var high := INF
		for j: int in held:
			var reach := GRADE * absf(along[i] - along[j])
			low = maxf(low, held[j] - reach)
			high = minf(high, held[j] + reach)
		ok = ok and low <= high + 0.01
		levels[i] = clampf(levels[i], low, maxf(low, high))
	for i in range(1, n):
		var rise := GRADE * (along[i] - along[i - 1])
		levels[i] = clampf(levels[i], levels[i - 1] - rise, levels[i - 1] + rise)
	for i in range(n - 2, -1, -1):
		var rise := GRADE * (along[i + 1] - along[i])
		levels[i] = clampf(levels[i], levels[i + 1] - rise, levels[i + 1] + rise)
	return levels if ok else PackedFloat32Array()


# --- Joining -------------------------------------------------------------------------------------------

## `pts` with each end moved onto (or led to) the road it joins. An end whose nearest road lies nearer
## the way's other end is left a dead end (a spur off that road), as is the end of a `spur`. A way joining
## nothing at either end is led from its start to the nearest road, however far.
static func _join_ends(l: EstateLayout, pts: Array, name: String, width: float, spur: bool) -> Array:
	var out := pts.duplicate()
	var noted := notes.size()
	var start: Variant = _join(l, out[0], JOIN_REACH, name, width, out[1])
	var start_notes := notes.slice(noted)
	var end: Variant = null if spur else _join(l, out[-1], JOIN_REACH, name, width, out[-2])
	var end_notes := notes.slice(noted + start_notes.size())
	if start != null and end != null and (end as Vector2).distance_to(out[-1]) > (end as Vector2).distance_to(out[0]):
		end = null
		end_notes.clear()
	if start != null and end != null and (start as Vector2).distance_to(out[0]) > (start as Vector2).distance_to(out[-1]):
		start = null
		start_notes.clear()
	# Only the joins made are noted.
	notes.resize(noted)
	notes.append_array(start_notes + end_notes)
	if start == null and end == null:
		start = _join(l, out[0], INF, name, width, out[1])
		notes.append("%s: joins nothing near; led from its start to %s" % [name, start])
	if start != null:
		out = _attach(l, out, start, name)
	if end != null:
		out.reverse()
		out = _attach(l, out, end, name)
		out.reverse()
	return out


## `pts` starting at `at` (on a road): its first point moved there or a leg added (dropping points it
## passes), and a bend added if it would leave the road flatter than JOIN_ANGLE.
static func _attach(l: EstateLayout, pts: Array, at: Vector2, name: String) -> Array:
	var out := pts.duplicate()
	if at.distance_to(out[0]) < JUNCTION_GAP:
		out[0] = at
	else:
		out.push_front(at)
	# Points the new start passed by (close to it, near and doubling back, or on a road: where the concept
	# had the junction before the join moved) go.
	while out.size() > 2 and (at.distance_to(out[1]) < JUNCTION_GAP
			or at.distance_to(out[1]) < JUNCTION_GAP + SLIDE and ((out[1] as Vector2) - at).dot((out[2] as Vector2) - out[1]) < 0.0
			or not _closest(l, out[1], WorldMap.HIGHWAY).is_empty()):
		out.remove_at(1)
	var leaving: Vector2 = ((out[1] as Vector2) - at).normalized()
	for i in l.near(&"roads", at, 0.5):
		var r: Dictionary = l.roads[i]
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, r.from, r.to)) > 0.5:
			continue
		for end: Vector2 in [r.from, r.to]:
			if end.distance_to(at) < 0.5:
				continue
			var along := (end - at).normalized()
			var turn := leaving.angle_to(along)
			if absf(turn) < deg_to_rad(JOIN_ANGLE):
				var away := along.rotated(-signf(turn) * deg_to_rad(JOIN_ANGLE + 20.0))
				out.insert(1, at + away * minf(40.0, at.distance_to(out[1]) / 2.0))
				notes.append("%s: leaves the road at %s more squarely" % [name, at.round()])
				return out
	return out


## Where a way `width` wide ending at `p` (its next point `toward`) joins the roads within `reach`, or
## null: onto a junction close to the nearest point on a centre line if it has legs to spare and room
## (_fits), else the nearest point with room, at least JUNCTION_GAP from other junctions. A road bent
## round a corner is many short legs: the join lands on a straight stretch, where LaneGraph's pull-backs fit.
static func _join(l: EstateLayout, p: Vector2, reach: float, name: String, width: float, toward: Vector2) -> Variant:
	var hit := _closest(l, p, reach)
	if hit.is_empty():
		return null
	var at: Vector2 = hit.at
	var junction: Variant = _junction_near(l, at, JUNCTION_SNAP)
	if junction != null and _legs_at(l, junction) < MOST_LEGS and _fits(l, junction, [[_leaving(l, junction, toward), width]], true):
		return junction
	var best: Variant = null
	var near := INF
	# [gap from p, road], nearest first.
	var candidates: Array = []
	for i: int in range(l.roads.size()) if is_inf(reach) else Array(l.near(&"roads", p, reach)):
		candidates.append([Geometry2D.get_closest_point_to_segment(p, l.roads[i].from, l.roads[i].to).distance_to(p), i])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for c: Array in candidates:
		if c[0] >= near:
			break
		var q: Variant = _room_on(l, c[1], p, width, toward, near)
		if q != null:
			best = q
			near = (q as Vector2).distance_to(p)
	if best == null:
		notes.append("%s: no room to join near %s" % [name, at.round()])
		return at
	if (best as Vector2).distance_to(at) > 5.0:
		notes.append("%s: joins %d m from %s, where the junction has room" % [name, roundi((best as Vector2).distance_to(at)), at.round()])
	return best


## The point on road `i` nearest `p` (closer than `near`) where a way `width` wide heading for `toward` can
## join it with room (_fits), at least JUNCTION_GAP from any other junction, or null.
static func _room_on(l: EstateLayout, i: int, p: Vector2, width: float, toward: Vector2, near: float) -> Variant:
	var r: Dictionary = l.roads[i]
	var length: float = (r.from as Vector2).distance_to(r.to)
	var steps := maxi(ceili(length / ROOM_STEP), 1)
	var spots: Array[Vector2] = [Geometry2D.get_closest_point_to_segment(p, r.from, r.to)]
	for k in steps + 1:
		var q: Vector2 = (r.from as Vector2).lerp(r.to, float(k) / steps)
		if q.distance_to(p) < near:
			spots.append(q)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(p) < b.distance_to(p))
	for q in spots:
		if _junction_near(l, q, JUNCTION_GAP) == null and not _crosses(l, q, q + (toward - q).limit_length(APPROACH)) \
				and _fits(l, q, [[_leaving(l, q, toward), width]], true):
			return q
	return null


## Whether the leg from `a` (on a road) to `b` crosses a road, or touches one, anywhere but at `a`.
static func _crosses(l: EstateLayout, a: Vector2, b: Vector2) -> bool:
	for i in l.grid(&"roads").near_rect(Rect2(a, Vector2.ZERO).expand(b).grow(1.0)):
		var r: Dictionary = l.roads[i]
		var x: Variant = Geometry2D.segment_intersects_segment(a, b, r.from, r.to)
		if x != null and (x as Vector2).distance_to(a) > 1.0:
			return true
	return false


## The way a leg leaves the roads at `at` heading for `toward`: turned to leave them at JOIN_ANGLE + 20
## degrees if it would leave flatter (as _attach bends it).
static func _leaving(l: EstateLayout, at: Vector2, toward: Vector2) -> Vector2:
	var d := (toward - at).normalized() if toward.distance_to(at) > 0.5 else Vector2.RIGHT
	for o: Array in _touching(l, at):
		var u: Vector2 = o[0] * signf((o[0] as Vector2).dot(d))
		var turn := u.angle_to(d)
		if absf(turn) < deg_to_rad(JOIN_ANGLE):
			return u.rotated((signf(turn) if turn != 0.0 else 1.0) * deg_to_rad(JOIN_ANGLE + 20.0))
	return d


## The legs of the roads laid whose carriageway covers `p` (as LaneGraph._pull_back counts them), but road
## `skip`: [direction, width, lane offset].
static func _touching(l: EstateLayout, p: Vector2, skip := -1) -> Array:
	var out := []
	for j in l.near(&"roads", p, 0.5):
		var o: Dictionary = l.roads[j]
		if j != skip and EstateLayout.on_segment(o, p, 0.5):
			out.append([((o.to - o.from) as Vector2).normalized(), float(o.width)])
	return out


## How far LaneGraph pulls the lanes of a leg running `dir` (lanes `offset` off its centre) back from a
## junction where `others` ([direction, width]) meet it (LaneGraph._pull_back).
static func _pull(dir: Vector2, offset: float, others: Array) -> float:
	var pull := 0.0
	for o: Array in others:
		var sine := maxf(absf(dir.cross(o[0])), LaneGraph.MIN_CROSSING_SINE)
		pull = maxf(pull, (o[1] / 2.0 + LaneGraph.JUNCTION_GAP + offset * absf(dir.dot(o[0]))) / sine)
	return pull


## Whether a junction at `p` with new legs `legs` ([direction, width]) leaves every road it cuts room for
## LaneGraph's pull-backs: each piece of road next to `p` at least the pulls at its two ends over
## LaneGraph.MAX_PULL_SHARE long (the far end's as it is now: none at a bend). A point within 1 % of a
## road's end but off it has no room (LaneGraph cuts no road there). `guessed`: the legs' directions are
## only a guess (a way joining), so the room is for GUESS_SLACK degrees more slant.
static func _fits(l: EstateLayout, p: Vector2, legs: Array, guessed := false) -> bool:
	for i in l.near(&"roads", p, 0.5):
		var r: Dictionary = l.roads[i]
		if not EstateLayout.on_segment(r, p, 0.5):
			continue
		var from: Vector2 = r.from
		var to: Vector2 = r.to
		var length := from.distance_to(to)
		var t := clampf((p - from).dot(to - from) / (length * length), 0.0, 1.0)
		if t * length < LaneGraph.MEET:
			t = 0.0
		elif (1.0 - t) * length < LaneGraph.MEET:
			t = 1.0
		elif t <= 0.01 or t >= 0.99:
			return false
		var others := _touching(l, p, i)
		var pull := 0.0
		var into := (to - from) / length * (1.0 if t == 1.0 else -1.0)
		# A way running on from a dead end, turning less than a bend's most, only bends there.
		if not (others.is_empty() and legs.size() == 1 and (t == 0.0 or t == 1.0)
				and into.dot(legs[0][0]) > cos(deg_to_rad(LaneGraph.BEND_MAX_DEGREES))):
			others.append_array(legs)
			var offset: float = r.get("lane_offset", r.width / 4.0)
			pull = _pull((to - from) / length, offset, others)
			if guessed:
				# The joining way may leave up to GUESS_SLACK more slanted than guessed (not under JOIN_ANGLE).
				var dir := (to - from) / length
				for leg: Array in legs:
					var a := maxf(asin(clampf(absf(dir.cross(leg[0])), 0.0, 1.0)) - deg_to_rad(GUESS_SLACK), deg_to_rad(JOIN_ANGLE))
					pull = maxf(pull, (leg[1] / 2.0 + LaneGraph.JUNCTION_GAP + offset * cos(a)) / sin(a))
		var cuts := LaneGraph._cuts_along(l, i)
		for side: float in [-1.0, 1.0]:
			var c := -1.0
			for cut in cuts:
				if (cut - t) * side * length >= LaneGraph.MEET and (c < 0.0 or absf(cut - t) < absf(c - t)):
					c = cut
			if c < 0.0:
				continue
			var far := from.lerp(to, c)
			var far_pull := 0.0 if (c == 0.0 or c == 1.0) and LaneGraph.is_bend(l, i, far) else LaneGraph._pull_back(l, i, far)
			if (pull + far_pull) * ROOM_SPARE > LaneGraph.MAX_PULL_SHARE * absf(c - t) * length:
				return false
	return true


## The nearest point on any road's centre line within `reach` of `p`: {at, road}, or {}.
static func _closest(l: EstateLayout, p: Vector2, reach: float) -> Dictionary:
	var best := {}
	var near := reach
	var candidates: Array = range(l.roads.size()) if is_inf(reach) else Array(l.near(&"roads", p, reach))
	for i: int in candidates:
		var r: Dictionary = l.roads[i]
		var q := Geometry2D.get_closest_point_to_segment(p, r.from, r.to)
		if q.distance_to(p) <= near:
			near = q.distance_to(p)
			best = {at = q, road = i}
	return best


## The nearest junction (a point where three or more road legs meet) within `radius` of `p`, or null.
static func _junction_near(l: EstateLayout, p: Vector2, radius: float) -> Variant:
	var best: Variant = null
	for i in l.near(&"roads", p, radius):
		var r: Dictionary = l.roads[i]
		for end: Vector2 in [r.from, r.to]:
			if end.distance_to(p) <= radius and (best == null or end.distance_to(p) < (best as Vector2).distance_to(p)) and _legs_at(l, end) >= 3:
				best = end
	return best


## How many road legs leave `p`: one for a road ending there, two for one running through.
static func _legs_at(l: EstateLayout, p: Vector2) -> int:
	var n := 0
	for i in l.near(&"roads", p, 0.5):
		var r: Dictionary = l.roads[i]
		if p.distance_to(r.from) < 0.5 or p.distance_to(r.to) < 0.5:
			n += 1
		elif Geometry2D.get_closest_point_to_segment(p, r.from, r.to).distance_to(p) < 0.5:
			n += 2
	return n


## `pts` with a vertex wherever it crosses a road already laid (onto that road's corner if one is within
## 2 m), so the crossing is a junction both share and its level is held there.
static func _cross(l: EstateLayout, pts: Array, name: String, width: float) -> Array:
	var out: Array = [pts[0]]
	for k in range(1, pts.size()):
		var a: Vector2 = pts[k - 1]
		var b: Vector2 = pts[k]
		var hits: Array[Vector2] = []
		for i in l.grid(&"roads").near_rect(Rect2(a, Vector2.ZERO).expand(b)):
			var r: Dictionary = l.roads[i]
			var x: Variant = Geometry2D.segment_intersects_segment(a, b, r.from, r.to)
			if x == null or (x as Vector2).distance_to(a) < 0.5 or (x as Vector2).distance_to(b) < 0.5:
				continue
			var u: Vector2 = (b - a).normalized()
			var legs := [[u, width], [-u, width]]
			var there: Variant = _junction_near(l, x, 2.0)
			if there != null:
				x = there
			elif not _fits(l, x, legs):
				# Too near the road's corner for the pull-backs: onto the corner if its legs have room.
				var moved := false
				for end: Vector2 in [r.from, r.to]:
					if (x as Vector2).distance_to(end) < CROSS_SNAP and _fits(l, end, legs):
						x = end
						moved = true
						break
				if not moved:
					notes.append("%s: crossing at %s leaves no room for the pull-backs" % [name, (x as Vector2).round()])
			var angle := rad_to_deg(absf(asin(clampf(u.cross((r.to - r.from).normalized()), -1.0, 1.0))))
			if angle < JOIN_ANGLE:
				notes.append("%s: crosses a road at %s at only %d degrees" % [name, (x as Vector2).round(), roundi(angle)])
			if not hits.has(x):
				hits.append(x)
		hits.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.distance_to(a) < q.distance_to(a))
		for x in hits:
			if (out[-1] as Vector2).distance_to(x) < 2.0:
				out[-1] = x
			elif b.distance_to(x) >= 2.0:
				var near: Variant = _junction_near(l, x, JUNCTION_GAP)
				if near != null and (near as Vector2).distance_to(x) > 0.5:
					notes.append("%s: crossing at %s is %d m from a junction" % [name, x.round(), roundi((near as Vector2).distance_to(x))])
				out.append(x)
		out.append(b)
	return out


## `pts` without points closer than CORNER_SNAP to the one before: of two such, the one on another road
## (a crossing or a join) stays, and the way's ends stay.
static func _tidy(l: EstateLayout, pts: Array) -> Array:
	var out: Array = [pts[0]]
	for k in range(1, pts.size()):
		var p: Vector2 = pts[k]
		if p.distance_to(out[-1]) >= CORNER_SNAP:
			out.append(p)
		elif k == pts.size() - 1 or (_legs_at(l, p) > 0 and _legs_at(l, out[-1]) == 0):
			if out.size() > 1:
				out[-1] = p
			else:
				out.append(p)
	return out


## `pts` (a way about to be laid) with the bends next to each junction on it merged into straight legs
## long enough for LaneGraph's pull-backs at both their ends (MAX_PULL_SHARE of the leg), so lanes never
## reach into the crossing. A merge stops where the corner beyond would turn MERGE_TURN or more, or the
## way would leave a road at under JOIN_ANGLE; what still lacks room is noted.
static func _room(l: EstateLayout, pts: Array, width: float, name: String) -> Array:
	var out := pts.duplicate()
	var k := 0
	while k < out.size():
		if _legs_at(l, out[k]) == 0:
			k += 1
			continue
		for side: int in [1, -1]:
			while true:
				var n := k + side
				if n < 0 or n >= out.size():
					break
				if _pull_at(l, out, k, side, width) + _pull_at(l, out, n, -side, width) <= LaneGraph.MAX_PULL_SHARE * (out[k] as Vector2).distance_to(out[n]):
					break
				var far := n + side
				var plain := far >= 0 and far < out.size() and _legs_at(l, out[n]) == 0
				if plain and far + side >= 0 and far + side < out.size() and _legs_at(l, out[far]) == 0:
					var into: Vector2 = (out[far] as Vector2) - out[k]
					plain = absf(rad_to_deg(into.angle_to((out[far + side] as Vector2) - out[far]))) < MERGE_TURN
				if plain:
					var leaving: Vector2 = ((out[far] as Vector2) - out[k]).normalized()
					for o: Array in _touching(l, out[k]):
						plain = plain and absf(rad_to_deg(asin(clampf(absf(leaving.cross(o[0])), 0.0, 1.0)))) >= JOIN_ANGLE
				if not plain:
					notes.append("%s: the leg at %s is short for the pull-backs (%d m)" % [name, (out[k] as Vector2).round(), roundi((out[k] as Vector2).distance_to(out[n]))])
					break
				out.remove_at(n)
				if side < 0:
					k -= 1
		k += 1
	return out


## How far LaneGraph will pull the lanes of `pts`'s leg from vertex `k` to `k + side` back at `k`: none at a
## bend (one other leg, turning under LaneGraph.BEND_MAX_DEGREES), the turning room at a dead end, else
## the pull from the roads laid there and the way's other leg.
static func _pull_at(l: EstateLayout, pts: Array, k: int, side: int, width: float) -> float:
	var p: Vector2 = pts[k]
	var dir: Vector2 = ((pts[k + side] as Vector2) - p).normalized()
	var others := _touching(l, p)
	var back := k - side
	if back >= 0 and back < pts.size():
		var other: Vector2 = ((pts[back] as Vector2) - p).normalized()
		if others.is_empty():
			return 0.0 if -other.dot(dir) > cos(deg_to_rad(LaneGraph.BEND_MAX_DEGREES)) else _pull(dir, width / 4.0, [[other, width]])
		others.append([other, width])
	if others.is_empty():
		return LaneGraph.DEAD_END_ROOM
	return _pull(dir, width / 4.0, others)


## The part of `pts` that keeps SHORE_KEEP inland (the longest such run), or [] if it is shorter than
## SHORTEST.
static func _ashore(t: IslandTerrain, pts: Array, name: String) -> Array:
	var at: Array[Vector2] = []
	var leg := PackedInt32Array()
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var pieces := maxi(ceili(a.distance_to(b) / 4.0), 1)
		for i in pieces:
			at.append(a.lerp(b, float(i) / pieces))
			leg.append(k)
	at.append(pts[-1])
	leg.append(pts.size() - 1)
	var best := Vector2i(0, -1)
	var start := -1
	for i in at.size() + 1:
		var dry := i < at.size() and t.coast_distance(at[i]) >= SHORE_KEEP and t._ground(at[i], false) > SHORE_HIGH
		if dry and start < 0:
			start = i
		elif not dry and start >= 0:
			if i - 1 - start > best.y - best.x:
				best = Vector2i(start, i - 1)
			start = -1
	if best.y - best.x == at.size() - 1:
		return pts
	if best.y < 0 or (best.y - best.x) * 4.0 < SHORTEST:
		notes.append("%s: dropped (it lies in the sea)" % name)
		return []
	var out: Array = [at[best.x]]
	for k in range(leg[best.x] + 1, leg[best.y] + 1):
		out.append(pts[k])
	if not (out[-1] as Vector2).is_equal_approx(at[best.y]):
		out.append(at[best.y])
	notes.append("%s: cut at the shore (%s to %s)" % [name, at[best.x].round(), at[best.y].round()])
	return out


# --- Climbs --------------------------------------------------------------------------------------------

## A road up a summit's slope from a road near `c.from` to `c.to` round `c.centre`: traced across the
## slope with hairpins (winding round it within `c.spiral` of it), its legs climbing less each try until
## the whole climbs within GRADE. It ends there, or where it comes level with `c.to` too close to swing
## round to it (a dead end; its last legs are long enough to turn in). [] when no way up is found.
static func _climb(l: EstateLayout, t: IslandTerrain, name: String, c: Dictionary, width: float) -> Array:
	var from: Variant = _join(l, c.from, JOIN_REACH, name, width, c.from + _foot(c.from, c.to, c.centre) * 50.0)
	if from == null:
		from = c.from
		notes.append("%s: its foot joins no road" % name)
	var g := GRADE - 0.012
	var pts: Array = []
	var climbs := INF
	for _try in CLIMB_TRIES:
		pts = _trace(l, t, from, c.to, c.centre, g, c.get("spiral", 0.0))
		if pts.is_empty():
			# Not laid: a straight road up would have its corridors carve the summit away.
			notes.append("%s: no way up found at a %.3f climb" % [name, g])
			return []
		climbs = absf(t._ground(pts[-1], false) - t._ground(from, false)) / _length(pts)
		if climbs <= GRADE - 0.003:
			break
		g -= 0.006
	if climbs > GRADE - 0.003:
		notes.append("%s: climbs %.3f on average" % [name, climbs])
	return _thin(pts)


## The trace of a climb from `from` to `to` round `centre`, or [] if it never gets there. Each step
## heads as far up towards the summit as it can while climbing no more than `g` (straight up on gentle
## ground, across the slope on steep), turning at most TRACE_TURN from the step before; once as high
## as `to`, it heads for it as gently as the ground allows until it can run straight there, swinging
## round to face it first.
static func _trace(l: EstateLayout, t: IslandTerrain, from: Vector2, to: Vector2, centre: Vector2, g: float, spiral: float) -> Array:
	var out: Array = [from]
	var p := from
	var middle := _middle(from, to, centre)
	var dir := _winding(from, middle, centre)
	var heading := _leaving(l, from, from + _foot(from, to, centre) * 50.0)
	for _step in FOOT_STEPS:
		p += heading * CLIMB_STEP
		out.append(p)
	var sweep := -1.0
	var winding := false
	var level := false
	var level_from := 0
	var h_to := t._ground(to, false)
	for _step in int(CLIMB_MOST / CLIMB_STEP):
		var h := t._ground(p, false)
		if _straight(t, p, to, h, h_to):
			# Swing round to face `to` (a bend, not a junction) before running there.
			if heading == Vector2.ZERO or absf(heading.angle_to(to - p)) <= deg_to_rad(FINAL_TURN):
				out.append(to)
				return out
			heading = heading.rotated(clampf(heading.angle_to(to - p), -deg_to_rad(TRACE_TURN), deg_to_rad(TRACE_TURN)))
			p += heading * CLIMB_STEP
			out.append(p)
			continue
		if not level and h >= h_to - 1.0:
			level = true
			level_from = out.size()
		if level and p.distance_to(to) < 2.0 * TURN_RADIUS and absf(heading.angle_to(to - p)) > deg_to_rad(FINAL_TURN):
			# As high as the top but too close to swing round to it: the way ends here.
			return out
		if level and (out.size() - level_from) * CLIMB_STEP > LEVEL_MOST:
			# Round and round at the top's height: the way ends where it came nearest.
			var nearest := level_from
			for k in range(level_from, out.size()):
				if (out[k] as Vector2).distance_to(to) < (out[nearest] as Vector2).distance_to(to):
					nearest = k
			return out.slice(0, nearest + 1)
		if level:
			# As high as the top: on towards it at about its height.
			heading = _level_step(t, p, h, h_to, heading, to, g)
			p += heading * CLIMB_STEP
			out.append(p)
			continue
		winding = winding or p.distance_to(centre) < spiral
		var inward := (centre - p).normalized()
		# Across the slope the way the climb winds (`dir`), turned towards the summit by `k` 5° steps.
		var across := inward.rotated(-dir * PI / 2.0)
		var want := minf((GRADE if winding else g) * CLIMB_STEP, h_to - h)
		var best := Vector2.ZERO
		var best_score := INF
		for k in range(-6, 19):
			var u := across.rotated(dir * deg_to_rad(5.0 * k))
			if heading != Vector2.ZERO and absf(u.angle_to(heading)) > deg_to_rad(TRACE_TURN):
				continue
			var climb := t._ground(p + u * CLIMB_STEP, false) - h
			var score := -float(k) if climb <= want + 0.05 else 1000.0 + climb - want
			if _crowds(l, p + u * CLIMB_STEP, from):
				score += 5000.0
			if score < best_score:
				best_score = score
				best = u
		if best == Vector2.ZERO:
			best = heading
		var q := p + best * CLIMB_STEP
		if best_score > -1.0 and sweep < 0.0:
			# Across the slope now: how far this leg sweeps before it turns back.
			var slope := maxf((t._ground(p + inward * CLIMB_STEP, false) - h) / CLIMB_STEP, 0.05)
			sweep = minf(LEG_GAP * slope / (4.0 * g * p.distance_to(centre)), SPIRAL_SWEEP)
		var off := wrapf(_bearing(q - centre) - middle, -PI, PI)
		if sweep >= 0.0 and not winding and absf(off) > maxf(sweep, SWEEP) and signf(off) == dir:
			var turn := _hairpin(p, centre, dir)
			out.append_array(turn)
			heading = ((turn[-1] as Vector2) - (turn[-2] as Vector2)).normalized()
			p = turn[-1]
			dir = -dir
			sweep = -1.0
			continue
		heading = best
		p = q
		out.append(q)
	return []


## The bearing of the face a climb from `from` ends on round `centre`; for a climb to `centre` itself, the
## face it starts up.
static func _middle(from: Vector2, to: Vector2, centre: Vector2) -> float:
	return _bearing(to - centre) if to.distance_to(centre) > 1.0 else _bearing(from - centre)


## Which way round `centre` a climb from `from` winds towards the face at bearing `middle`: 1 or -1.
static func _winding(from: Vector2, middle: float, centre: Vector2) -> float:
	var dir := signf(wrapf(middle - _bearing(from - centre), -PI, PI))
	return dir if dir != 0.0 else 1.0


## The way a climb leaves its road at `from`: half up the slope and half across it the way it winds, so it
## neither runs along the road nor starts straight up the fall line.
static func _foot(from: Vector2, to: Vector2, centre: Vector2) -> Vector2:
	var dir := _winding(from, _middle(from, to, centre), centre)
	return (centre - from).normalized().rotated(-dir * PI / 4.0)


## Whether a climb's step to `q` comes within CLEAR of a road laid (away from its foot at `from`).
static func _crowds(l: EstateLayout, q: Vector2, from: Vector2) -> bool:
	if q.distance_to(from) < FOOT:
		return false
	for i in l.near(&"roads", q, CLEAR):
		var r: Dictionary = l.roads[i]
		if Geometry2D.get_closest_point_to_segment(q, r.from, r.to).distance_to(q) < CLEAR + r.width / 2.0:
			return true
	return false


## The heading of a step from `p` (height `h`) turned at most TRACE_TURN from `heading`, as near `to`'s
## bearing as it can while climbing or falling within `g` and keeping within LEVEL_BAND of `h_to`.
static func _level_step(t: IslandTerrain, p: Vector2, h: float, h_to: float, heading: Vector2, to: Vector2, g: float) -> Vector2:
	var best := heading
	var best_score := INF
	for k in range(-4, 5):
		var u := heading.rotated(deg_to_rad(5.0 * k))
		var next := t._ground(p + u * CLIMB_STEP, false)
		var off := maxf(absf(next - h) - g * CLIMB_STEP, absf(next - h_to) - LEVEL_BAND)
		var score := absf(u.angle_to(to - p)) + (0.0 if off <= 0.0 else 10.0 + off)
		if score < best_score:
			best_score = score
			best = u
	return best


## Whether a straight leg from `p` to `to` climbs within the grade and keeps near the ground.
static func _straight(t: IslandTerrain, p: Vector2, to: Vector2, h: float, h_to: float) -> bool:
	var d := p.distance_to(to)
	if absf(h_to - h) > (GRADE - 0.01) * d:
		return false
	if d <= NEAR_TOP:
		return true
	var pieces := ceili(d / 20.0)
	for i in range(1, pieces):
		var f := float(i) / pieces
		if absf(t._ground(p.lerp(to, f), false) - lerpf(h, h_to, f)) > 6.0:
			return false
	return true


## A hairpin from `p`, heading round `centre` the way `dir` turns, back the other way HAIRPIN * 2 nearer it.
static func _hairpin(p: Vector2, centre: Vector2, dir: float) -> Array:
	var out_dir := (p - centre).normalized()
	var ahead := out_dir.rotated(dir * PI / 2.0)
	var middle := p - out_dir * HAIRPIN
	var out: Array = []
	for k in range(1, HAIRPIN_STEPS + 1):
		var a := PI * k / HAIRPIN_STEPS
		out.append(middle + (out_dir * cos(a) + ahead * sin(a)) * HAIRPIN)
	return out


static func _bearing(v: Vector2) -> float:
	return atan2(v.y, v.x)


static func _length(pts: Array) -> float:
	var s := 0.0
	for k in range(1, pts.size()):
		s += (pts[k] as Vector2).distance_to(pts[k - 1])
	return s


## `pts` with the points dropped that lie within THIN_ERROR of a leg no longer than THIN_LEG.
static func _thin(pts: Array) -> Array:
	var out: Array = [pts[0]]
	var k := 0
	while k < pts.size() - 1:
		var j := k + 1
		while j + 1 < pts.size() and _within_thin(pts, k, j + 1):
			j += 1
		out.append(pts[j])
		k = j
	return out


static func _within_thin(pts: Array, k: int, j: int) -> bool:
	var a: Vector2 = pts[k]
	var b: Vector2 = pts[j]
	if a.distance_to(b) > THIN_LEG:
		return false
	for i in range(k + 1, j):
		if Geometry2D.get_closest_point_to_segment(pts[i], a, b).distance_to(pts[i]) > THIN_ERROR:
			return false
	return true
