class_name IslandSites
extends RefCounted
## The island's places to visit (plans/20-island-v5 spec.md § Places to visit, § Airport, and the old island's
## places in their new homes): Vlna Airport's runway on its pad, the power station on East Bay, the quarry,
## the raceway on the Salt Pan, the truck stop at Inlet Rest, the drive-in, the trailer park, the observatory,
## the lighthouse, the concept's landmarks and new towers that Landmarks can build, and the rest. Each stands on
## open ground found near the concept's point (site()): dry, inland, level enough, clear of the roads, the
## trails, the settlements (or their houses, for a town's own tower) and the places before it. Built of outlines,
## paved yards, Landmarks and IslandProps, each yard with a gravel drive to the nearest road (_drive) and each
## raceway a gravel circuit (_oval); what a place lays is tagged `site` = its id. IslandPlaces.add calls add()
## after the towns and before the woods and fields, which keep off the places (clear()).

## The places in the order add() finds their ground: id -> {name (as the map and the HUD call it), at (the
## concept's point, moved inland where it lay in the sea), radius (m kept clear round it: everything the place
## lays stands inside it), and optionally town (true: it may stand in a settlement, clear of its houses), reach
## (m searched; SITE_REACH), fall (SITE_FALL; more for a ruin, whose walls reach into the ground), drive (true: a
## gravel drive from its first yard to the nearest road, _drive; sides: which of the yard's sides it may leave
## from, 0 north, 1 east, 2 south, 3 west)}. The raceways lay their own track and drive (_oval).
## Left out until Landmarks or IslandProps has a kind for them: the Giant Statue, the Dish Array, the Radar
## Domes, the Gull Isle prison, the Fish Farm's pens in the fjord (floating rings), the Oil Rig (a 60 m platform
## standing in the sea), Smugglers' Cave (a sea cave: the terrain is a height field and cannot be hollowed);
## until a causeway or a ferry reaches them: Hot Springs and the rest of Ember Isle, Monk Isle; until a drive
## and a terrace reach Highcliff's crown (it falls 40 m within 25 m of the spot IslandTowns keeps): its hotel.
## The Ship Graveyard's wrecks are boats awash off its beach (SHIP_GRAVEYARD).
const PLACES := {
	&"power_station": {name = "Power Station", at = Vector2(4220, 2290), radius = 68.0, reach = 300.0, drive = true},
	# The concept's spot (3333, 3020) has the Vlna between it and every road: down the east bank to R10.
	&"sugar_mill": {name = "Sugar Mill", at = Vector2(3390, 3150), radius = 42.0, drive = true},
	&"castle": {name = "Castle Ruin", at = WorldMap.CASTLE_HILL, radius = 26.0, reach = 150.0, fall = 0.3},
	&"observatory": {name = "Ridge Observatory", at = Vector2(1700, 945), radius = 14.0, town = true},
	&"lighthouse": {name = "Lighthouse", at = Vector2(4960, 255), radius = 12.0, town = true},
	&"water_tower": {name = "Water Tower", at = Vector2(2217, 2233), radius = 7.0, town = true},
	&"fire_lookout": {name = "Fire Lookout", at = Vector2(430, 2330), radius = 8.0},
	&"tv_tower": {name = "TV Tower", at = Vector2(4200, 3883), radius = 9.0, town = true},
	&"marsh_spire": {name = "Marsh Spire", at = Vector2(3350, 4333), radius = 26.0, town = true},
	&"quarry": {name = "Quarry", at = Vector2(2190, 3000), radius = 50.0, drive = true},
	&"copper_mine": {name = "Copper Mine", at = Vector2(800, 3400), radius = 48.0, drive = true},
	&"raceway": {name = "Salt Pan Raceway", at = Vector2(1317, 3900), radius = 120.0},
	&"speedway": {name = "Speedway", at = Vector2(3467, 3417), radius = 92.0},
	&"truck_stop": {name = "Inlet Rest", at = Vector2(2930, 3700), radius = 36.0, drive = true},
	&"drive_in": {name = "Drive-In", at = Vector2(3717, 3250), radius = 56.0, drive = true},
	&"trailer_park": {name = "Trailer Park", at = Vector2(417, 3833), radius = 52.0, drive = true, sides = [1, 3]},
	&"old_airfield": {name = "Old Airfield", at = Vector2(1750, 4600), radius = 115.0, reach = 400.0, drive = true},
	&"junkyard": {name = "Junkyard", at = Vector2(3633, 3667), radius = 36.0, drive = true},
	&"funland": {name = "Funland", at = Vector2(3583, 4683), radius = 38.0, drive = true},
	&"fort_sable": {name = "Fort Sable", at = Vector2(1967, 4067), radius = 85.0, reach = 300.0},
	&"sawmill": {name = "Sawmill", at = Vector2(633, 1800), radius = 30.0, reach = 350.0, fall = 0.08, drive = true},
	&"horse_ranch": {name = "Horse Ranch", at = Vector2(1583, 2467), radius = 36.0, drive = true},
	&"windmills": {name = "Windmills", at = Vector2(1917, 2083), radius = 36.0, drive = true},
	&"citadel": {name = "Gullhaven Citadel", at = Vector2(1825, 758), radius = 26.0, town = true, reach = 90.0, fall = 0.3},
	&"stadium": {name = "Stadium", at = Vector2(3880, 4420), radius = 84.0, reach = 400.0},
	&"standing_stones": {name = "Standing Stones", at = Vector2(2600, 2600), radius = 14.0},
	&"rocket_range": {name = "Rocket Range", at = Vector2(1917, 4367), radius = 44.0, reach = 300.0, drive = true},
}
## Vlna Airport (spec.md § Airport): the runway along X on a pad levelled to the ground at its middle, a
## taxiway, the apron, the terminal and its car park at the pad's south edge (the pad ends 25 m short of R13, and a
## lot off the pad shows the land through it) with a drive down to R13, two hangars and the control tower.
const AIRPORT := Rect2(4080, 3105, 700, 312)
const RUNWAY := Rect2(4090, 3118, 680, 36)
const AIRPORT_MARGIN := 60.0
## The concept's four wind turbines by Kettle Reservoir (each moved to open ground within TURBINE_REACH).
const TURBINES: Array[Vector2] = [Vector2(3833, 1333), Vector2(3900, 1400), Vector2(3967, 1433), Vector2(4033, 1467)]
const TURBINE_REACH := 60.0
## Rings site() searches, how far by default, and what a place keeps clear of.
const SITE_STEP := 10.0
const SITE_REACH := 200.0
## Metres inside the coast, past a road's edge and from a LostCash bag a place's ground keeps.
const SITE_SHORE := 10.0
const SITE_ROAD := 6.0
const SITE_BAG := 8.0
## The ground under a place falls at most this much per metre of its radius (plus a metre).
const SITE_FALL := 0.06
## A place's buildings stand on a pad this much bigger than they are, easing back to the land over LEVEL_MARGIN.
const LEVEL_GROW := 3.0
const LEVEL_MARGIN := 24.0
## Fort Rook, the sea fort on its isle: its walls stand there to be seen from the shore.
const FORT_ROOK := Vector2(2560, 4925)
## The Ship Graveyard (spec.md): its wrecks, boats awash off the Ember Sound beach and off Sunny Strand.
const SHIP_GRAVEYARD: Array[Vector2] = [Vector2(1433, 4917), Vector2(1517, 4858), Vector2(1567, 4933), Vector2(3750, 4983)]
## A drive (_drive) is a gravel track at least DRIVE_SHORTEST long (room for LaneGraph's pull-back at its road
## and a dead end's turn), leaving its road no flatter than IslandRoads.JOIN_ANGLE + DRIVE_SPARE degrees. It
## meets a raceway's straight (a junction) no further than DRIVE_SLANT degrees off square, a yard's side (open
## paving) no further than YARD_SLANT, at one of the fractions DRIVE_ALONG of the side, best first.
const DRIVE_SHORTEST := 24.0
const DRIVE_SPARE := 5.0
const DRIVE_SLANT := 50.0
const YARD_SLANT := 80.0
const DRIVE_ALONG: Array[float] = [0.5, 0.3, 0.7, 0.12, 0.88]
## Room a drive keeps past its edge from buildings and the place's props, and from a landmark's middle
## (more for a landmark of a bigger `radius`).
const DRIVE_ROOM := 1.5
const DRIVE_MARK_ROOM := 9.0
## The Standing Stones' ring radius; a stone is left out within STONE_BAG of a LostCash bag (one lies among them).
const STONE_RING := 8.0
const STONE_BAG := 5.0
## The yard sides a drive may leave from: 0 north, 1 east, 2 south, 3 west.
const SIDES: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
## A raceway's track: this wide, its corners rounded to this share of its half-width, flags every FLAG_STEP
## along it FLAG_OFF past each edge.
const RACE_WIDTH := 12.0
const RACE_BEND := 0.8
## Turns (radians) from facing the nearest road a raceway tries, in order, till one of its straights has a drive.
const RACE_TURNS: Array[float] = [0.0, 0.4, -0.4, 0.8, -0.8, PI / 2.0]
const FLAG_STEP := 16.0
const FLAG_OFF := 3.0

## The places found: {id, name, at, radius} each, in PLACES' order (the airport and wind farm too).
static var found: Array[Dictionary] = []
## What add() could not place: one line each.
static var notes := PackedStringArray()


## Finds every place's ground and builds it into `l` (its landmarks into IslandPlaces.landmarks).
static func add(l: EstateLayout, t: IslandTerrain, rng: RandomNumberGenerator) -> void:
	found.clear()
	notes.clear()
	_airport(l, t)
	_wind_farm(l, t)
	for id: StringName in PLACES:
		var p: Dictionary = PLACES[id]
		var at := site(l, t, p.at, p.radius, p.get("town", false), p.get("reach", SITE_REACH), p.get("fall", SITE_FALL))
		if at == Vector2.INF:
			notes.append("%s: no open ground within %d m of %s" % [p.name, p.get("reach", SITE_REACH), p.at])
			continue
		found.append({id = id, name = p.name, at = at, radius = p.radius})
		var first := {outline = l.outlines.size(), area = l.areas.size(), prop = l.props.size(), mark = IslandPlaces.landmarks.size(),
			road = l.roads.size()}
		var level := WorldMap.ground_at(at)
		_build(l, t, id, at, rng)
		_level(l, t, first.outline, level)
		if p.get("drive", false):
			_drive(l, t, p.name, l.areas[first.area].rect, first.mark, first.prop, p.get("sides", [0, 1, 2, 3]))
		# What each place laid is tagged with its id (its drive and track too), for the tests and the map.
		for kind: String in ["area", "prop", "road"]:
			var items: Array = l.get(kind + "s")
			for i in range(first[kind], items.size()):
				items[i].site = id
	if t.coast_distance(FORT_ROOK) > 20.0:
		IslandPlaces.mark(&"castle_ruin", FORT_ROOK, 0.3, {seed = 11})
	for k in SHIP_GRAVEYARD.size():
		if t.coast_distance(SHIP_GRAVEYARD[k]) > 0.0:
			notes.append("Ship Graveyard: the wreck at %s is ashore" % SHIP_GRAVEYARD[k])
			continue
		IslandPlaces.mark(&"boat", SHIP_GRAVEYARD[k], 0.7 + k * 1.3, {seed = 7 + k, float = true})


## Whether `p` lies within `margin` of a place's ground.
static func clear(p: Vector2, margin := 0.0) -> bool:
	for s in found:
		if p.distance_to(s.at) < s.radius + margin:
			return false
	return true


## Where the place `id` stands, or Vector2.INF.
static func where(id: StringName) -> Vector2:
	for s in found:
		if s.id == id:
			return s.at
	return Vector2.INF


## The point nearest `want` (rings SITE_STEP apart out to `reach`) where a place `radius` m round fits:
## see fits().
static func site(l: EstateLayout, t: IslandTerrain, want: Vector2, radius: float, town := false, reach := SITE_REACH, fall := SITE_FALL) -> Vector2:
	var wet := _waters_near(t, Rect2(want, Vector2.ZERO).grow(reach + radius))
	var r := 0.0
	while r <= reach:
		var n := maxi(1, ceili(TAU * r / SITE_STEP))
		for k in n:
			var p := want + Vector2.RIGHT.rotated(TAU * k / n) * r
			if fits(l, t, p, radius, town, fall, wet):
				return p
		r += SITE_STEP
	return Vector2.INF


## Whether a place `radius` m round fits at `p`: on land SITE_SHORE inside the coast, out of the waters (_wet), off the
## roads by SITE_ROAD and the trails, outside the settlements (`town`: clear of their houses only), off the
## places found before and LostCash's bags, its ground falling `fall` a metre of radius or less.
static func fits(l: EstateLayout, t: IslandTerrain, p: Vector2, radius: float, town := false, fall := SITE_FALL, wet: Array = []) -> bool:
	if not Rect2(Vector2.ZERO, WorldMap.SIZE).grow(-radius - 20.0).has_point(p) or District.RECT.grow(District.CITY_FRINGE + radius).has_point(p):
		return false
	for s in found:
		if p.distance_to(s.at) < s.radius + radius:
			return false
	for q in LostCashJob.SPOTS:
		if q.distance_to(p) < SITE_BAG:
			return false
	# The ground first as drawn (cheap), then as baked, corridors and pads and all.
	var most := fall * radius + 1.0
	var base := t.base_at(p)
	for k in 8:
		if absf(t.base_at(p + Vector2.RIGHT.rotated(TAU * k / 8.0) * radius) - base) > most + 1.0:
			return false
	if t.coast_distance(p) < radius + SITE_SHORE:
		return false
	for i in l.near(&"roads", p, radius + SITE_ROAD):
		if EstateLayout.segment_distance(l.roads[i], p) < radius + SITE_ROAD:
			return false
	for i in l.near(&"paths", p, radius):
		if EstateLayout.segment_distance(l.paths[i], p) < radius:
			return false
	if town:
		if l.outline_at(p, radius) >= 0:
			return false
	elif IslandTowns.contains(p, radius):
		return false
	var h := WorldMap.ground_at(p)
	for k in 8:
		if absf(WorldMap.ground_at(p + Vector2.RIGHT.rotated(TAU * k / 8.0) * radius) - h) > most:
			return false
	return not _wet(wet if not wet.is_empty() else _waters_near(t, Rect2(p, Vector2.ZERO).grow(radius)), p, radius)


## Whether any of the waters' pieces `wet` (_waters_near) reaches within `radius` of `p`: the whole disc, not
## only points on its rim, which a river narrower than their gaps slips between.
static func _wet(wet: Array, p: Vector2, radius: float) -> bool:
	for w: Array in wet:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, w[0], w[1])) < w[2] + radius:
			return true
	return false


## The pieces of the waters ([from, to, half its width]) that reach into `box`, and a marker piece far off so
## the list is never empty (an empty list asks fits() to gather its own).
static func _waters_near(t: IslandTerrain, box: Rect2) -> Array:
	var out: Array = [[-WorldMap.SIZE * 100.0, -WorldMap.SIZE * 100.0, 0.0]]
	for w: Dictionary in t.waters:
		if not (w.box as Rect2).intersects(box):
			continue
		var pts: PackedVector2Array = w.points
		for k in pts.size() - 1:
			if Rect2(pts[k], Vector2.ZERO).expand(pts[k + 1]).grow(w.width / 2.0).intersects(box):
				out.append([pts[k], pts[k + 1], w.width / 2.0])
	return out


static func _build(l: EstateLayout, t: IslandTerrain, id: StringName, c: Vector2, rng: RandomNumberGenerator) -> void:
	match id:
		&"power_station": _power_station(l, c)
		&"sugar_mill":
			_yard(l, c + Vector2(-36, -20), Vector2(60, 40), &"gravel")
			_house(l, c + Vector2(-12, 0), Vector2(26, 20), &"works", 12.0, {roof = &"gabled", ridge = 0.0, colour = Color("b5684a")})
			IslandPlaces.mark(&"chimney", c + Vector2(16, 0), 0.0, {height = 60.0})
		&"castle":
			IslandPlaces.mark(&"castle_ruin", c, 0.4, {seed = 7})
		&"observatory":
			IslandPlaces.mark(&"observatory", c, PI * 0.5)
		&"lighthouse":
			IslandPlaces.mark(&"lighthouse", c, PI * 0.25, {height = 26.0})
		&"water_tower":
			IslandPlaces.mark(&"water_tower", c, 0.3, {seed = 3})
		&"fire_lookout":
			IslandPlaces.mark(&"control_tower", c, 0.8)
		&"tv_tower":
			IslandPlaces.mark(&"mast", c, 0.0, {height = 150.0})
		&"marsh_spire":
			IslandPlaces.mark(&"church", c, 0.2, {size = Vector3(18, 14, 40)})
		&"quarry":
			_yard(l, c - Vector2(45, 20), Vector2(90, 40), &"gravel", false)
			IslandPlaces.mark(&"crusher", c + Vector2(-10, 0), PI * 0.5)
		&"copper_mine":
			_yard(l, c - Vector2(40, 18), Vector2(80, 36), &"gravel", false)
			IslandPlaces.mark(&"crusher", c + Vector2(-12, 0), 0.0)
			_house(l, c + Vector2(22, -28), Vector2(24, 12), &"shed", 7.0, {roof = &"gabled", ridge = 0.0})
		&"raceway": _oval(l, t, "Salt Pan Raceway", c, Vector2(105, 55), rng)
		&"speedway": _oval(l, t, "Speedway", c, Vector2(80, 45), rng)
		&"truck_stop": _truck_stop(l, c)
		&"drive_in": _drive_in(l, c)
		&"trailer_park": _trailer_park(l, c, rng)
		&"old_airfield": _old_airfield(l, c)
		&"junkyard":
			_yard(l, c - Vector2(28, 22), Vector2(56, 44), &"gravel")
			_house(l, c + Vector2(-14, -12), Vector2(20, 12), &"shed", 6.0, {roof = &"gabled", ridge = 0.0})
			for k in 4:
				_prop(l, &"shipping_container", c + Vector2(8 + k * 4.0, 10 - k * 3.0), k * 0.4, k)
		&"funland":
			_yard(l, c - Vector2(30, 20), Vector2(60, 40), &"gravel")
			IslandPlaces.mark(&"ferris_wheel", c + Vector2(-8, 0), PI * 0.5, {radius = 16.0})
			for k in 3:
				_prop(l, &"kiosk", c + Vector2(16, -12 + k * 12.0), -PI / 2.0, rng.randi())
		&"fort_sable": _fort_sable(l, t, c)
		&"sawmill":
			_yard(l, c - Vector2(26, 14), Vector2(52, 28), &"gravel")
			_house(l, c + Vector2(0, -6), Vector2(34, 14), &"shed", 7.0, {roof = &"gabled", ridge = 0.0})
			_house(l, c + Vector2(20, 10), Vector2(8, 5), &"house", 3.0, {roof = &"flat"})
		&"horse_ranch", &"windmills": _farm(l, c, rng)
		&"citadel":
			IslandPlaces.mark(&"castle_ruin", c, 0.1, {seed = 21})
		&"stadium": _stadium(l, t, c)
		&"standing_stones":
			for k in 9:
				var at := c + Vector2(STONE_RING, 0).rotated(TAU * k / 9.0)
				if not LostCashJob.SPOTS.any(func(q: Vector2) -> bool: return q.distance_to(at) < STONE_BAG):
					IslandPlaces.mark(&"sea_stack", at, 0.0, {height = rng.randf_range(3.2, 4.6), seed = rng.randi(), stone = true})
		&"rocket_range": _rocket_range(l, c)


## The ground under the outlines from `first` on (a place's buildings) levelled at `level` on one pad, easing
## back to the land over LEVEL_MARGIN: a site's ground may fall a few metres across, more than a wall's footing.
static func _level(l: EstateLayout, t: IslandTerrain, first: int, level: float) -> void:
	if first == l.outlines.size():
		return
	var box := OutlineBuilder.bounds(l.outlines[first].points)
	for i in range(first + 1, l.outlines.size()):
		box = box.merge(OutlineBuilder.bounds(l.outlines[i].points))
	t.add_pad(box.grow(LEVEL_GROW), level, LEVEL_MARGIN)


## A paved yard `size` from `corner`; `lot`: cars may park on it (IslandPlaces.add_slots), not on a runway.
static func _yard(l: EstateLayout, corner: Vector2, size: Vector2, surface: StringName, lot := true) -> void:
	l.areas.append({rect = Rect2(corner, size), surface = surface, lot = lot})


## A prop on a place's own ground (site() kept it clear, so LayoutKit.place's search of every prop is not needed).
static func _prop(l: EstateLayout, kind: StringName, at: Vector2, rot: float, seed := 0) -> void:
	l.props.append({kind = kind, pos = at, rot = rot, seed = seed})


## A building `size` (along x, z) centred at `at` as an outline of `look`, `height` to the eaves.
static func _house(l: EstateLayout, at: Vector2, size: Vector2, look: StringName, height: float, extra := {}) -> void:
	var h := size / 2.0
	var o := {points = PackedVector2Array([at - h, at + Vector2(h.x, -h.y), at + h, at + Vector2(-h.x, h.y)]), height = height,
		look = look, seed = int(at.x * 31.0 + at.y)}
	o.merge(extra)
	l.outlines.append(o)


static func _power_station(l: EstateLayout, c: Vector2) -> void:
	_yard(l, c - Vector2(58, 34), Vector2(116, 68), &"concrete")
	_house(l, c + Vector2(-26, -16), Vector2(56, 24), &"works", 18.0, {roof = &"flat", colour = Color("9fa3a4")})
	_house(l, c + Vector2(-30, 18), Vector2(34, 16), &"works", 11.0, {roof = &"gabled", ridge = 0.0})
	IslandPlaces.mark(&"chimney", c + Vector2(4, 4), 0.0, {height = 90.0})
	IslandPlaces.mark(&"cooling_tower", c + Vector2(34, -18), 0.0, {height = 48.0, radius = 17.0})
	IslandPlaces.mark(&"cooling_tower", c + Vector2(34, 22), 0.0, {height = 48.0, radius = 17.0})


## A raceway: a closed gravel track RACE_WIDTH wide round a rectangle `half` (its half-size) turned so a straight
## faces the nearest road (or as near that as RACE_TURNS finds a drive), its corners rounded (WorldMap.bend),
## flags along both edges, the paddock and a start hut in the infield, and a drive (_drive_line) near square to
## the middle part of a straight. No drive, no track: a loop
## joined to nothing would cut traffic off.
static func _oval(l: EstateLayout, t: IslandTerrain, name: String, c: Vector2, half: Vector2, rng: RandomNumberGenerator) -> void:
	var toward := ((IslandRoads._closest(l, c, INF).at as Vector2) - c).normalized()
	var straight := 2.0 * (half.x - half.y * RACE_BEND)
	var drive: Array = []
	var rot := 0.0
	for turn: float in RACE_TURNS:
		var out := toward.rotated(turn)
		rot = Vector2.UP.angle_to(out)
		var ends: Array = []
		for f: float in [0.0, -0.2, 0.2]:
			for s: float in [1.0, -1.0]:
				ends.append([c + out * s * half.y + out.orthogonal() * f * straight, out * s])
		drive = _drive_line(l, t, name, ends, IslandPlaces.landmarks.size(), l.props.size(), DRIVE_SLANT, false)
		if not drive.is_empty():
			break
	if drive.is_empty():
		notes.append("%s: no drive to a road, so no track" % name)
	else:
		var corners: Array = []
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			corners.append(c + (half * k).rotated(rot))
		var loop := WorldMap.bend(l, corners, half.y * RACE_BEND)
		WorldMap.road(l, loop, RACE_WIDTH, &"grass", &"gravel")
		IslandRoads.ways["%s track" % name] = loop
		_lay_drive(l, t, name, drive, true)
		for k in loop.size() - 1:
			var a: Vector2 = loop[k]
			var b: Vector2 = loop[k + 1]
			var side := (b - a).normalized().orthogonal()
			var n := maxi(1, roundi(a.distance_to(b) / FLAG_STEP))
			for i in n:
				for off: float in [-1.0, 1.0]:
					var at := a.lerp(b, float(i) / n) + side * off * (RACE_WIDTH / 2.0 + FLAG_OFF)
					if Geometry2D.get_closest_point_to_segment(at, drive[0], drive[1]).distance_to(at) > WorldMap.TRACK / 2.0 + FLAG_OFF:
						_prop(l, &"flag", at, (b - a).angle(), rng.randi())
	_yard(l, c - Vector2(22, 8), Vector2(44, 16), &"gravel")
	_house(l, c + Vector2(28, 0), Vector2(8, 5), &"house", 3.0, {roof = &"flat"})


## A gravel drive to `yard` (_drive_line) from whichever of its `sides` (SIDES' indices), at one of the
## fractions `along` it, is nearest a road with room; laid as `name` drive, noted when there is none.
static func _drive(l: EstateLayout, t: IslandTerrain, name: String, yard: Rect2, first_mark: int, first_prop: int, sides: Array,
		along: Array = DRIVE_ALONG) -> void:
	var ends: Array = []
	for side: int in sides:
		var out: Vector2 = SIDES[side]
		var across := out.orthogonal()
		for f: float in along:
			ends.append([yard.get_center() + out * yard.size / 2.0 + across * (f - 0.5) * absf(across.dot(yard.size)), out])
	var line := _drive_line(l, t, name, ends, first_mark, first_prop, YARD_SLANT, true)
	if line.is_empty():
		notes.append("%s: no drive to a road" % name)
	else:
		_lay_drive(l, t, name, line, false)


## A drive [on a road, end] to one of `ends` ([point, outward direction]), the nearest a road first: joined with
## room for LaneGraph (IslandRoads._join), coming from outside no more than `slant` degrees off square, leaving
## its road no flatter than JOIN_ANGLE + DRIVE_SPARE, crossing no road or water, and clear of the buildings, the
## place's props (from `first_prop`) and its landmarks (from `first_mark`). `extend`: a drive shorter than
## DRIVE_SHORTEST runs on into its yard, else it is passed over. [] when none is.
static func _drive_line(l: EstateLayout, t: IslandTerrain, name: String, ends: Array, first_mark: int, first_prop: int, slant: float,
		extend: bool) -> Array:
	var order: Array = []
	for e: Array in ends:
		var hit := IslandRoads._closest(l, e[0], IslandRoads.JOIN_REACH)
		if not hit.is_empty():
			order.append([(hit.at as Vector2).distance_to(e[0]), e])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var noted := IslandRoads.notes.size()
	for o: Array in order:
		var edge: Vector2 = o[1][0]
		var got: Variant = IslandRoads._join(l, edge, IslandRoads.JOIN_REACH, name, WorldMap.TRACK, edge)
		IslandRoads.notes.resize(noted)
		if got == null:
			continue
		var q: Vector2 = got
		var d := q.distance_to(edge)
		if d < 1.0 or (q - edge).normalized().dot(o[1][1]) < cos(deg_to_rad(slant)) or (d < DRIVE_SHORTEST and not extend):
			continue
		var end := edge if d >= DRIVE_SHORTEST else q + (edge - q).normalized() * DRIVE_SHORTEST
		if _leaves_square(l, q, end) and _drive_clear(l, t, q, end, first_mark, first_prop):
			return [q, end]
	return []


## Whether a way from `q` (on a road's centre line) to `end` leaves every leg there at JOIN_ANGLE + DRIVE_SPARE
## or more (a leg straight on across a crossroads is no leg it leaves along).
static func _leaves_square(l: EstateLayout, q: Vector2, end: Vector2) -> bool:
	var u := (end - q).normalized()
	for i in l.near(&"roads", q, 0.5):
		var r: Dictionary = l.roads[i]
		if Geometry2D.get_closest_point_to_segment(q, r.from, r.to).distance_to(q) > 0.5:
			continue
		for leg: Vector2 in [r.from, r.to]:
			if leg.distance_to(q) > 0.5 and absf(rad_to_deg(u.angle_to(leg - q))) < IslandRoads.JOIN_ANGLE + DRIVE_SPARE:
				return false
	return true


## Whether a drive from `a` (on a road) to `b` crosses no road and no water and keeps clear of the buildings, the
## place's props from `first_prop` and its landmarks from `first_mark`, its gravel's end cap too.
static func _drive_clear(l: EstateLayout, t: IslandTerrain, a: Vector2, b: Vector2, first_mark: int, first_prop: int) -> bool:
	if IslandRoads._crosses(l, a, b):
		return false
	var half := WorldMap.TRACK / 2.0
	b += (b - a).normalized() * half
	var steps := maxi(ceili(a.distance_to(b) / 2.0), 1)
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		if not t.water_at(p).is_empty() or l.outline_at(p, half + GroundBuilder.PAVEMENT_WIDTH + DRIVE_ROOM) >= 0:
			return false
		for bd: Dictionary in l.buildings:
			if (bd.rect as Rect2).grow(half + DRIVE_ROOM).has_point(p):
				return false
		for k in range(first_mark, IslandPlaces.landmarks.size()):
			var m: Dictionary = IslandPlaces.landmarks[k]
			if p.distance_to(m.at) < half + maxf(DRIVE_MARK_ROOM, m.get("radius", 0.0) + DRIVE_ROOM):
				return false
		for k in range(first_prop, l.props.size()):
			if p.distance_to(l.props[k].pos) < half + DRIVE_ROOM + EstateLayout.ROAD_CLEARANCE:
				return false
	return true


## Lays the drive `line` ([on a road, end]) as `name` drive: its ground shaped to climb within the grade from
## its road (and to the raceway's track it ends on, `onto`), registered in IslandRoads.ways.
static func _lay_drive(l: EstateLayout, t: IslandTerrain, name: String, line: Array, onto: bool) -> void:
	var pts := WorldMap._legs(line, IslandRoads.LEG)
	var pins: Array[int] = [0]
	if onto:
		pins.append(pts.size() - 1)
	if not IslandRoads.shape(t, pts, WorldMap.TRACK, pins):
		notes.append("%s drive: its ends are too far apart in height for the grade" % name)
	WorldMap.road(l, pts, WorldMap.TRACK, &"grass", &"gravel")
	IslandRoads.ways["%s drive" % name] = pts


## The truck stop: a forecourt with the pumps' canopy, a diner, a motel behind, the sign mast.
static func _truck_stop(l: EstateLayout, c: Vector2) -> void:
	_yard(l, c - Vector2(26, 22), Vector2(52, 28), &"concrete")
	IslandPlaces.mark(&"petrol_canopy", c + Vector2(-8, -10), 0.0)
	_house(l, c + Vector2(16, -12), Vector2(14, 10), &"house", 4.0, {roof = &"flat", colour = Color("e6dcc3")})
	_house(l, c + Vector2(0, 18), Vector2(44, 12), &"house", 6.0, {roof = &"flat", floors = 2, colour = Color("d79a80")})
	IslandPlaces.mark(&"sign_mast", c + Vector2(-28, 6), 0.0)
	_prop(l, &"price_board", c + Vector2(-22, -24), 0.0)


## The drive-in: its screen at the north end facing rows of speaker posts, a snack bar at the back.
static func _drive_in(l: EstateLayout, c: Vector2) -> void:
	_yard(l, c - Vector2(42, 30), Vector2(84, 66), &"gravel")
	IslandPlaces.mark(&"drive_in_screen", c + Vector2(0, -36), PI)
	for row in 4:
		var x := -36.0
		while x <= 36.0:
			IslandPlaces.mark(&"speaker_post", c + Vector2(x, -14 + row * 12), 0.0)
			x += 12.0
	_house(l, c + Vector2(0, 40), Vector2(14, 8), &"house", 4.0, {roof = &"flat"})


## Two rows of trailers either side of a gravel lane.
static func _trailer_park(l: EstateLayout, c: Vector2, rng: RandomNumberGenerator) -> void:
	_yard(l, c - Vector2(48, 5), Vector2(96, 10), &"gravel", false)
	for i in 6:
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.2:
				continue
			var at := c + Vector2(-40 + i * 16, side * 15)
			IslandPlaces.mark(&"trailer", at, rng.randf_range(-0.15, 0.15) + (0.0 if side > 0 else PI), {seed = rng.randi()})
	_prop(l, &"lamp", c + Vector2(-46, 8), 0.0)


## The plane boneyard: an old runway, a hangar, the control tower and wrecks left on the grass.
static func _old_airfield(l: EstateLayout, c: Vector2) -> void:
	_yard(l, c - Vector2(105, 11), Vector2(210, 22), &"concrete", false)
	_yard(l, c + Vector2(-80, -56), Vector2(50, 30), &"concrete")
	_house(l, c + Vector2(-55, -60), Vector2(30, 18), &"shed", 8.0, {roof = &"gabled", ridge = 0.0})
	IslandPlaces.mark(&"control_tower", c + Vector2(30, -40), PI)
	IslandPlaces.mark(&"light_plane", c + Vector2(-20, -34), 0.4, {seed = 0, wreck = true})
	IslandPlaces.mark(&"light_plane", c + Vector2(20, 34), 2.2, {seed = 1, wreck = true})
	IslandPlaces.mark(&"light_plane", c + Vector2(-70, 36), 1.1, {seed = 2})


## The army base: a concrete yard fenced round with a gate in the side facing the nearest road and a drive from
## it, three sheds.
static func _fort_sable(l: EstateLayout, t: IslandTerrain, c: Vector2) -> void:
	var r := Rect2(c - Vector2(70, 45), Vector2(140, 90))
	var first_mark := IslandPlaces.landmarks.size()
	var first_prop := l.props.size()
	_yard(l, r.position, r.size, &"concrete")
	for i in 3:
		_house(l, c + Vector2(-40 + i * 40, 18), Vector2(30, 12), &"works", 6.0, {roof = &"gabled", ridge = 0.0, colour = Color("a8b48c")})
	var toward := ((IslandRoads._closest(l, c, INF).at as Vector2) - c).normalized()
	var side := 0
	for k in SIDES.size():
		if SIDES[k].dot(toward) > SIDES[side].dot(toward):
			side = k
	var gate := c + SIDES[side] * r.size / 2.0
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		LayoutKit.add_fence(l, corners[k], corners[(k + 1) % 4], true, 0.1, gate if k == side else Vector2.INF, 10.0 if k == side else 0.0)
	_drive(l, t, "Fort Sable", r, first_mark, first_prop, [side], [0.5])


## The rocket range: a concrete apron with two launch pads and their gantry masts, the blockhouse behind a
## bank of gravel.
static func _rocket_range(l: EstateLayout, c: Vector2) -> void:
	_yard(l, c - Vector2(36, 16), Vector2(72, 32), &"concrete")
	for x: float in [-20.0, 20.0]:
		_yard(l, c + Vector2(x - 6, -6), Vector2(12, 12), &"concrete", false)
		IslandPlaces.mark(&"mast", c + Vector2(x, -12), 0.0, {height = 28.0})
	_yard(l, c + Vector2(-14, 22), Vector2(28, 8), &"gravel", false)
	_house(l, c + Vector2(0, 34), Vector2(14, 8), &"works", 3.0, {roof = &"flat", colour = Color("9fa3a4")})


## A farmstead: the house, a barn, a silo and a gravel yard between them.
static func _farm(l: EstateLayout, c: Vector2, rng: RandomNumberGenerator) -> void:
	_yard(l, c - Vector2(16, 8), Vector2(32, 18), &"gravel")
	_house(l, c + Vector2(-20, -18), Vector2(12, 10), &"house", 6.0, {roof = &"gabled", ridge = 0.0, floors = 2,
		colour = IslandPlaces.COTTAGE_COLOURS[rng.randi() % IslandPlaces.COTTAGE_COLOURS.size()]})
	_house(l, c + Vector2(10, -18), Vector2(26, 14), &"shed", 7.0, {roof = &"gabled", ridge = 0.0, colour = Color("8e4a3a")})
	IslandPlaces.mark(&"silo", c + Vector2(22, 18), 0.0, {seed = rng.randi()})


## The football ground on its own pad, its gate to the south.
static func _stadium(l: EstateLayout, t: IslandTerrain, c: Vector2) -> void:
	var r := Rect2(c - Vector2(65, 50), Vector2(130, 100))
	t.add_pad(r.grow(6.0), WorldMap.ground(t, c), 30.0)
	l.buildings.append({kind = &"stadium", rect = r, front = Vector2(0, 1), seed = 5})


## Vlna Airport on its pad: the runway, a taxiway joined to it at both ends, the apron, the terminal and its car
## park with its drive to R13, two hangars, the control tower and light planes on the apron.
static func _airport(l: EstateLayout, t: IslandTerrain) -> void:
	t.add_pad(AIRPORT, WorldMap.ground(t, AIRPORT.get_center()), AIRPORT_MARGIN)
	var x := RUNWAY.position.x
	_yard(l, RUNWAY.position, RUNWAY.size, &"concrete", false)
	_yard(l, Vector2(x + 60, 3190), Vector2(560, 18), &"concrete", false)
	for end: float in [x + 60, x + 602]:
		_yard(l, Vector2(end, RUNWAY.end.y), Vector2(18, 3190 - RUNWAY.end.y), &"concrete", false)
	_yard(l, Vector2(x + 120, 3208), Vector2(430, 52), &"concrete")
	_house(l, Vector2(x + 245, 3292), Vector2(230, 50), &"civic", 11.0, {roof = &"flat", colour = Color("e6e0d4")})
	# The car park keeps inside one world cell (x 4096 to 4352): across a cell edge the far side's coarser ground
	# showed through it from a few hundred metres off (it clears up close).
	var lot := Rect2(x + 150, 3328, WorldCells.SIZE * 17.0 - x - 150.0, AIRPORT.end.y - 3328)
	l.parking.append(lot)
	for i in 2:
		_house(l, Vector2(x + 430 + i * 50, 3284), Vector2(42, 34), &"shed", 10.0, {roof = &"gabled", ridge = 0.0, colour = Color("aab1b0")})
	IslandPlaces.mark(&"control_tower", Vector2(x + 560, 3282), PI)
	IslandPlaces.mark(&"light_plane", Vector2(x + 200, 3232), PI, {seed = 0})
	IslandPlaces.mark(&"light_plane", Vector2(x + 260, 3236), PI * 0.9, {seed = 1})
	found.append({id = &"airport", name = "Vlna Airport", at = AIRPORT.get_center(), radius = AIRPORT.size.y / 2.0 + 10.0})
	var first_road := l.roads.size()
	_drive(l, t, "Vlna Airport", lot, 0, l.props.size(), [2])
	for i in range(first_road, l.roads.size()):
		l.roads[i].site = &"airport"


## The wind farm's four turbines by Kettle Reservoir, each on a gravel pad.
static func _wind_farm(l: EstateLayout, t: IslandTerrain) -> void:
	var first := Vector2.INF
	for want in TURBINES:
		var at := site(l, t, want, 12.0, false, TURBINE_REACH)
		if at == Vector2.INF:
			notes.append("Wind Farm: no ground for the turbine at %s" % want)
			continue
		IslandPlaces.mark(&"wind_turbine", at, 0.7)
		_yard(l, at - Vector2(8, 8), Vector2(16, 16), &"gravel", false)
		found.append({id = &"wind_turbine", name = "Wind Farm", at = at, radius = 12.0})
		if first == Vector2.INF:
			first = at
	if first != Vector2.INF:
		found.append({id = &"wind_farm", name = "Wind Farm", at = first, radius = 0.0})
