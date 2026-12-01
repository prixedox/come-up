class_name District
extends RefCounted
## The first district Come Up is played in: 400 × 400 m of a European city. A main road runs
## east to west through the middle and an avenue north to south, with side streets between,
## and modern perimeter blocks line the main road and the avenue, older plastered rows the side
## streets. South of the main road, west of the avenue, is the hustler's corner: the workshop
## rented as the garage, a car wash and the fence's scrapyard. East of the avenue are the square
## where the fixer waits, the pub the shark drinks in, the motel, and the car dealer.
## Package drops are in the parks at three corners.

## North to south; the city runs WIDTH west to east (see plans/13-districts.md): the first district
## west of x = 400, downtown (north) and the docks (south) east of it, and the suburbs south of z = 400
## along the whole width.
const SIZE := 600.0
## Where the suburbs begin, a side street between them and the city.
const SOUTH_Z := 400.0
const WIDTH := 800.0
## Where the first district ends and the east half begins, a side street between them.
const EAST_X := 400.0
const MAIN_Z := 200.0
const MAIN_WIDTH := 14.0
const AVENUE_X := 200.0
const AVENUE_WIDTH := 12.0
## East-west side streets (z), and the north-south ones (x), which in the east half include the
## street joining the districts and the downtown avenue's neighbours.
const SIDE_STREETS: Array[float] = [80.0, 320.0]
const X_STREETS: Array[float] = [80.0, 320.0, 400.0, 480.0, 720.0]
## The suburbs' east-west streets: the one along their north edge and one through the middle.
const SUBURB_STREETS: Array[float] = [400.0, 480.0]
const EAST_AVENUE_X := 600.0
const SIDE_WIDTH := 9.0
const ROW_DEPTH := 12.0
## Where traffic drives, from each street's middle, and where cars park at its kerbs: a lane
## sits a parked car's half width, a moving car's and 0.2 m in from the parked cars, so traffic
## passes them without stopping (engine TrafficDriver.PARKED_CLEARANCE).
const MAIN_LANE := 2.8
const MAIN_PARKING := 5.0
const AVENUE_LANE := 2.4
const AVENUE_PARKING := 4.8
const SIDE_LANE := 1.25
## Out by the 9 m side streets' kerbs, for room between oncoming cars and the parked ones.
const SIDE_PARKING := 3.45
## City blocks between the streets, kept off the pavements: [low, high] along each axis.
## Columns run west to east, bands north to south; index 2 of each lies south/east of the middle.
const COLUMNS: Array[Vector2] = [Vector2(6, 72.5), Vector2(87.5, 191), Vector2(209, 312.5), Vector2(327.5, 392.5),
	Vector2(407.5, 472.5), Vector2(487.5, 591), Vector2(609, 712.5), Vector2(727.5, 794)]
const BANDS: Array[Vector2] = [Vector2(6, 72.5), Vector2(87.5, 190), Vector2(210, 312.5), Vector2(327.5, 392.5),
	Vector2(407.5, 472.5), Vector2(487.5, 594)]
## Cells that are parks with a package drop in the middle, and those built specially below.
const PARKS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 3)]
## Modern perimeter blocks and the street their front faces; other cells get rows of houses.
const MODERN := {
	Vector2i(1, 1): Vector2(0, 1), Vector2i(2, 1): Vector2(0, 1),
	Vector2i(1, 0): Vector2(1, 0), Vector2i(2, 0): Vector2(-1, 0),
	Vector2i(1, 3): Vector2(1, 0), Vector2i(2, 3): Vector2(-1, 0),
}
const SPECIAL: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)]

## The workshop rented as the garage, its roller door on the main road side (-Z).
const WORKSHOP := Rect2(112, 213, 11, 12)
## Inside the workshop's walls, where a car is worked on "in the garage".
const GARAGE_FLOOR := Rect2(112.5, 213.5, 10, 11)
const GARAGE_YARD := Rect2(106, 210, 40, 22)
const CAR_WASH := Rect2(90, 214, 14, 9)
const SCRAPYARD := Rect2(150, 226, 38, 40)
const SQUARE := Rect2(212, 212, 56, 44)
const PUB := Rect2(272, 214, 34, 14)
## The motel faces the square (-Z).
const MOTEL := Rect2(220, 262, 40, 12)
## A suburban plot (a detached house's; a semi-detached pair's is half as wide again), deep enough for
## ModernBuilder's front garden.
const HOUSE_PLOT := Vector2(14.0, 18.0)
## A downtown office tower's footprint side, at most.
const TOWER_SIDE := 28.0
## The dealer's showroom faces its lot (+Z).
const SHOWROOM := Rect2(335, 212, 40, 12)
const DEALER_LOT := Rect2(332, 234, 56, 40)
## The unmarked police car stands at the kerb across the main road from the garage.
const UNMARKED_AT := Vector3(124, 0.6, MAIN_Z - 5)
## Who parks where, as weights over Places.STREET_KINDS (beater, estate, sedan, van, suv, coupe,
## hatch, pickup, exec, sports, motorbike, muscle, minivan, roadster, box truck): shoppers' sedans, hatches and vans on the main road, old cars by the
## flats on the side streets, the money on the avenue's north end.
const MAIN_MIX: Array[float] = [1, 1, 4, 3, 0.5, 0.5, 3, 1.5, 0.3, 0.1, 1, 1, 2, 0.3, 1]
const FLATS_MIX: Array[float] = [4, 4, 1.5, 1, 0.2, 0.2, 2, 1, 0, 0, 1.5, 1, 1.5, 0, 0.3]
const RICH_MIX: Array[float] = [0, 0.5, 2, 0.5, 3, 3, 0.5, 0.5, 3, 1.5, 0.5, 0.5, 1, 2, 0]
## Work vehicles by the docks' yards: vans and pickups, old cars.
const DOCKS_MIX: Array[float] = [2, 1, 1, 5, 0.5, 0, 1, 4, 0, 0, 0.5, 0.5, 0.3, 0, 4]
## Family cars in the suburbs: estates, hatches, SUVs and pickups.
const SUBURB_MIX: Array[float] = [1, 4, 2, 0.5, 2.5, 0.5, 3, 2, 0.3, 0.2, 0.5, 1, 3, 0.5, 0.3]
## The suburbs' mall: a low modern block with the car park beside it.
const MALL_CELL := Vector2i(2, 4)
## Where buses stop on the main road: by the industry, the square and the dealer.
const BUS_STOPS_X: Array[float] = [45.0, 245.0, 365.0]
## No kerbside parking this close to a crossing street's middle.
const JUNCTION_CLEAR := 14.0
## Cars stand with their nose along +Z turned by the yaw, so PI/2 faces +X.
const EAST_YAW := PI / 2.0
## ExtraPlaces' pavement and kerb spots are this far apart (m) along a block's side.
const EXTRA_STEP := 10.0

static var _layout: EstateLayout
static var _places: Places


## The district as layout data, built once.
static func layout() -> EstateLayout:
	if _layout == null:
		_layout = _make_layout()
	return _layout


## The suburbs' front doors, at the end of each garden path: burgled by night. Places can't hold them:
## the layout is built from Places.
static func house_doors() -> Array[Vector3]:
	var doors: Array[Vector3] = []
	for b: Dictionary in layout().buildings:
		if b.kind in [&"house", &"semi_house"]:
			var r: Rect2 = b.rect
			var z: float = r.position.y + ModernBuilder.GARDEN_FRONT if b.front.y < 0.0 else r.end.y - ModernBuilder.GARDEN_FRONT
			for x: float in ([r.get_center().x] if b.kind == &"house" else [r.position.x + r.size.x / 4.0, r.end.x - r.size.x / 4.0]):
				doors.append(Vector3(x, 0, z))
	return doors


static func places() -> Places:
	if _places == null:
		_places = _make_places()
	return _places


## The city's world with every Hustler place dressed in, or null after a push_error when the
## layout does not validate. Buildings and props come and go by cell: a WorldStreamer fills its
## "Cells" around the player (Main).
static func build() -> Node3D:
	var world := WorldBuilder.build_streamed(layout())
	if world == null:
		return null
	world.name = "District"
	HustleDressing.add(world, places())
	return world


static func _make_places() -> Places:
	var p := Places.new()
	p.spawn = Vector3(108, 0.5, 211)
	p.garage = Vector3(_roller_door_x(), 0, WORKSHOP.position.y - 1.5)
	p.garage_floor = GARAGE_FLOOR
	p.fence = Vector3(SCRAPYARD.get_center().x, 0, SCRAPYARD.position.y - 4)
	p.fixer = Vector3(SQUARE.get_center().x - 2, 0, SQUARE.get_center().y)
	p.shark = Vector3(PUB.get_center().x, 0, PUB.end.y + 4)
	p.motel = Vector3(MOTEL.get_center().x, 0, MOTEL.position.y - 3)
	p.front = Vector3(CAR_WASH.get_center().x, 0, CAR_WASH.position.y - 2.5)
	# At the back of the block north of the main road, on the side street: a back room.
	p.guns = Vector3(150, 0, SIDE_STREETS[0] + SIDE_WIDTH / 2.0 + 2.0)
	# Above a shop in the old rows on the south side street, where nobody asks.
	p.flat = Vector3(250, 0, SIDE_STREETS[1] - SIDE_WIDTH / 2.0 - 2.0)
	p.store = Vector3(330, 0, SIDE_STREETS[0] + SIDE_WIDTH / 2.0 + 2.0)
	# In the smart block's shop row on the main road, across from the square.
	p.jewels = Vector3(290, 0, BANDS[1].y + 1.5)
	# In the first docks yard behind the warehouse that faces the main road (see _docks).
	p.warehouse = Vector3(COLUMNS[4].x + 8, 0, BANDS[2].x + 40)
	# On the south side street, in the hustler's block's row, its manager parked at the kerb in front.
	p.club = Vector3(120, 0, SIDE_STREETS[1] - SIDE_WIDTH / 2.0 - 2.0)
	p.club_car = Vector3(135, 0, SIDE_STREETS[1] - SIDE_PARKING)
	# Downtown, on the east avenue's pavement among the towers.
	p.bank = Vector3(EAST_AVENUE_X + AVENUE_WIDTH / 2.0 + 2.0, 0, 140)
	# The Vargas' bar on the docks' south street, the Kings' office on downtown's north one.
	p.fronts = {varga = Vector3(560, 0, SIDE_STREETS[1] - SIDE_WIDTH / 2.0 - 2.0), kings = Vector3(650, 0, SIDE_STREETS[0] + SIDE_WIDTH / 2.0 + 2.0)}
	p.city_hall = Vector3(520, 0, BANDS[1].y + 1.5)
	p.agent = Vector3(536, 0, BANDS[1].y + 1.5)
	p.gallery = Vector3(490, 0, BANDS[1].y - 2.0)
	# In the docks yard south of the main road, clear of its crane and wagons (see _docks).
	p.dorn = Vector3(COLUMNS[5].x + 12, 0, BANDS[3].x + 40)
	# The next yard east, at the same clear spot.
	p.chop = Vector3(COLUMNS[6].x + 12, 0, BANDS[3].x + 40)
	# And the yard after that, on the quay.
	p.export = Vector3(COLUMNS[7].x + 12, 0, BANDS[3].x + 40)
	p.race = Vector3(170, 0, BANDS[1].y + 1.5)
	# On the pavement, not the kerb: cars park along the main road.
	p.payphone = Vector3(146, 0, BANDS[1].y - 2.0)
	# Behind the mall's block (see _mall), at the car park's edge.
	p.mall = Vector3(_cell(MALL_CELL).get_center().x, 0, _cell(MALL_CELL).position.y + 42.0)
	p.dealer = Vector3(SHOWROOM.get_center().x, 0, SHOWROOM.end.y + 4)
	p.dealer_lot = 30.0
	for park in PARKS:
		var c := _cell(park).get_center()
		p.drops.append(Vector3(c.x, 0, c.y))
	_kerb(p, true, MAIN_Z, Vector2(12, EAST_X - 12), MAIN_PARKING, 24.0, MAIN_MIX)
	_kerb(p, true, MAIN_Z, Vector2(EAST_X + 12, WIDTH - 12), MAIN_PARKING, 24.0, DOCKS_MIX)
	for street in SIDE_STREETS:
		_kerb(p, true, street, Vector2(12, EAST_X - 12), SIDE_PARKING, 30.0, FLATS_MIX)
	_kerb(p, true, SIDE_STREETS[0], Vector2(EAST_X + 12, WIDTH - 12), SIDE_PARKING, 30.0, RICH_MIX)
	_kerb(p, true, SIDE_STREETS[1], Vector2(EAST_X + 12, WIDTH - 12), SIDE_PARKING, 30.0, DOCKS_MIX)
	for street in SUBURB_STREETS:
		_kerb(p, true, street, Vector2(12, WIDTH - 12), SIDE_PARKING, 36.0, SUBURB_MIX)
	_kerb(p, false, AVENUE_X, Vector2(12, MAIN_Z), AVENUE_PARKING, 24.0, RICH_MIX)
	_kerb(p, false, EAST_AVENUE_X, Vector2(12, MAIN_Z), AVENUE_PARKING, 24.0, RICH_MIX)
	for i in 8:
		var at := Vector3(128 + 3.5 * (i % 4), 0.6, 214 + 10 * floori(i / 4.0))
		p.stolen_parking.append(Transform3D(Basis.IDENTITY, at))
	p.printer = Transform3D(Basis(Vector3.UP, PI), Vector3(_roller_door_x() + 1.0, 0, GARAGE_FLOOR.end.y - 0.8))
	p.unmarked = Transform3D(Basis(Vector3.UP, -EAST_YAW), UNMARKED_AT)
	_place_extras(p)
	_place_corners(p)
	return p


## Each district's dealing corner: the pavement spot nearest its middle (the busiest streets), clear of every place.
static func _place_corners(p: Places) -> void:
	var middles := {old_town = Vector2(EAST_X / 2.0, SOUTH_Z / 2.0), downtown = Vector2((EAST_X + WIDTH) / 2.0, MAIN_Z / 2.0),
		docks = Vector2((EAST_X + WIDTH) / 2.0, (MAIN_Z + SOUTH_Z) / 2.0), suburbs = Vector2(WIDTH / 2.0, (SOUTH_Z + SIZE) / 2.0)}
	var spots := _pavement_spots(false)
	for district: String in Districts.LIST:
		var middle: Vector2 = middles.get(district, Vector2.ZERO)
		var mine := spots.filter(func(at: Vector3) -> bool: return district_at(at) == district)
		mine.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return Vector2(a.x, a.z).distance_to(middle) < Vector2(b.x, b.z).distance_to(middle))
		var taken := p.points()
		for at: Vector3 in mine:
			if ExtraPlaces.clear(at, taken):
				p.corners[district] = at
				break


## Every ExtraPlaces entry at a seeded pick among the spots of its kind in its district.
static func _place_extras(p: Places) -> void:
	for id in ExtraPlaces.ids():
		var entry: Dictionary = ExtraPlaces.LIST[id]
		ExtraPlaces.put(p, id, _extra_spots(entry.kind, entry.district))


## Where an ExtraPlaces entry of `kind` can stand in `district`: a yard in one of the district's open lots
## (or, where it has none, on a pavement), a kerb at a street's edge, a shopfront or a door on the pavement
## in front of a block's facade. Built from the street grid alone: the layout is made from Places.
static func _extra_spots(kind: String, district: String) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if kind == "yard":
		for at in _lots():
			if district_at(at) == district:
				spots.append(at)
		if not spots.is_empty():
			return spots
	for at in _pavement_spots(kind == "kerb"):
		if district_at(at) == district:
			spots.append(at)
	return spots


## Spots every EXTRA_STEP along each block's sides that face a street, clear of the crossings: on the
## pavement halfway between the facade and the road, or at the kerb (`kerb`). Parks have no facades.
static func _pavement_spots(kerb: bool) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for c in COLUMNS.size():
		for b in BANDS.size():
			var cell := Vector2i(c, b)
			if cell in PARKS and not kerb:
				continue
			var r := _cell(cell)
			# Each side as [street middle or NAN, the side's own coordinate, +1/-1 from the street to the block, along x].
			var sides := [
				[(COLUMNS[c - 1].y + r.position.x) / 2.0 if c > 0 else NAN, r.position.x, 1.0, false],
				[(r.end.x + COLUMNS[c + 1].x) / 2.0 if c < COLUMNS.size() - 1 else NAN, r.end.x, -1.0, false],
				[(BANDS[b - 1].y + r.position.y) / 2.0 if b > 0 else NAN, r.position.y, 1.0, true],
				[(r.end.y + BANDS[b + 1].x) / 2.0 if b < BANDS.size() - 1 else NAN, r.end.y, -1.0, true],
			]
			for side: Array in sides:
				var street: float = side[0]
				if is_nan(street):
					continue
				var along_x: bool = side[3]
				var half := _street_half_width(street, along_x)
				var out := half + 0.6 if kerb else (half + absf(float(side[1]) - street)) / 2.0
				var across: float = street + out * float(side[2])
				var first := r.position.x if along_x else r.position.y
				var to := r.end.x if along_x else r.end.y
				var d := first + EXTRA_STEP / 2.0
				while d < to - EXTRA_STEP / 2.0:
					if not _near_junction(d):
						spots.append(Vector3(d, 0, across) if along_x else Vector3(across, 0, d))
					d += EXTRA_STEP
	return spots


## Half the width of the street whose middle is at `at`: one along X (`along_x`) or along Z.
static func _street_half_width(at: float, along_x: bool) -> float:
	if along_x:
		return (MAIN_WIDTH if is_equal_approx(at, MAIN_Z) else SIDE_WIDTH) / 2.0
	return (AVENUE_WIDTH if is_equal_approx(at, AVENUE_X) or is_equal_approx(at, EAST_AVENUE_X) else SIDE_WIDTH) / 2.0


## Open ground off the streets: the strip between the two industry sheds, behind each docks warehouse
## (clear of the crane's legs and the containers) and along the mall's car park.
static func _lots() -> Array[Vector3]:
	var lots: Array[Vector3] = []
	var industry := _cell(Vector2i(0, 2))
	for dx in range(14, 57, 14):
		lots.append(Vector3(industry.position.x + dx, 0, industry.position.y + 40))
	for c in range(4, COLUMNS.size()):
		for b in [2, 3]:
			var yard := _cell(Vector2i(c, b))
			var x := yard.position.x + 8.0
			while x <= yard.end.x - 20.0:
				lots.append(Vector3(x, 0, yard.position.y + 38.0))
				x += 14.0
	var mall := _cell(MALL_CELL)
	var along := mall.position.x + 8.0
	while along <= mall.end.x - 8.0:
		lots.append(Vector3(along, 0, mall.position.y + 44.0))
		along += 14.0
	return lots


## Parking slots at both kerbs of the street along X (`along_x`) or Z at `at`, from span.x to
## span.y, `offset` from its middle, every `gap` with the sides staggered, clear of junctions.
static func _kerb(p: Places, along_x: bool, at: float, span: Vector2, offset: float, gap: float, mix: Array[float]) -> void:
	for side: int in [-1, 1]:
		var d := span.x + (gap / 2.0 if side < 0 else 0.0)
		while d < span.y:
			var pos := Vector3(d, 0.6, at + offset * side) if along_x else Vector3(at + offset * side, 0.6, d)
			if not _near_junction(d) and pos.distance_to(UNMARKED_AT) > 8.0:
				# Right-hand traffic: east-west streets' south kerb faces east, north-south streets'
				# west kerb faces south (+Z, yaw 0).
				var yaw := EAST_YAW * side if along_x else (0.0 if side < 0 else PI)
				p.slots.append(Transform3D(Basis(Vector3.UP, yaw), pos))
				p.slot_mix.append(PackedFloat32Array(mix))
			d += gap


## World x of the workshop's roller door: ModernBuilder puts it near the left end as seen from
## the street, which for a front facing -Z is the east end.
static func _roller_door_x() -> float:
	return WORKSHOP.end.x - 0.8 - ModernBuilder.ROLLER_DOOR.x / 2.0


## Every crossing in the district is at 80, 200 or 320 along either axis.
static func _near_junction(d: float) -> bool:
	for street in SIDE_STREETS + SUBURB_STREETS + X_STREETS + [AVENUE_X, EAST_AVENUE_X]:
		if absf(d - street) < JUNCTION_CLEAR:
			return true
	return false


static func _cell(cell: Vector2i) -> Rect2:
	var x := COLUMNS[cell.x]
	var z := BANDS[cell.y]
	return Rect2(x.x, z.x, x.y - x.x, z.y - z.x)


static func _make_layout() -> EstateLayout:
	var l := EstateLayout.new()
	l.size = Vector2(WIDTH, SIZE)
	l.roads.append({from = Vector2(0, MAIN_Z), to = Vector2(WIDTH, MAIN_Z), width = MAIN_WIDTH, lane_offset = MAIN_LANE})
	for x in [AVENUE_X, EAST_AVENUE_X]:
		l.roads.append({from = Vector2(x, 0), to = Vector2(x, SIZE), width = AVENUE_WIDTH, lane_offset = AVENUE_LANE})
	for at in SIDE_STREETS:
		l.roads.append({from = Vector2(0, at), to = Vector2(WIDTH, at), width = SIDE_WIDTH, lane_offset = SIDE_LANE})
	for at in SUBURB_STREETS:
		l.roads.append({from = Vector2(0, at), to = Vector2(WIDTH, at), width = SIDE_WIDTH, lane_offset = SIDE_LANE})
	for at in X_STREETS:
		l.roads.append({from = Vector2(at, 0), to = Vector2(at, SIZE), width = SIDE_WIDTH, lane_offset = SIDE_LANE})
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for c in COLUMNS.size():
		for b in BANDS.size():
			var cell := Vector2i(c, b)
			if cell.y >= 4:
				_mall(l, _cell(cell)) if cell == MALL_CELL else _suburb(l, _cell(cell), rng)
			elif cell.x >= 4:
				_downtown(l, _cell(cell), rng) if cell.y <= 1 else _docks(l, _cell(cell), rng)
			elif cell in PARKS:
				_park(l, _cell(cell), rng)
			elif MODERN.has(cell):
				_modern_block(l, _cell(cell), MODERN[cell], rng)
			elif not cell in SPECIAL:
				_block(l, _cell(cell), rng)
	_industry(l)
	_hustlers_corner(l, rng)
	_square(l, rng)
	_dealer(l, rng)
	l.spawn = places().spawn
	_bus_stops(l)
	# Today's LED lamps on the main road and the avenue, the old lanterns on the side streets.
	LayoutKit.add_lamps(l, [0, 1, 2], &"modern_lamp", 30.0)
	LayoutKit.add_lamps(l, range(3, l.roads.size()), &"lamp", 30.0)
	return l


## Bus stops on the main road's south pavement, open towards the road, each with a bin.
static func _bus_stops(l: EstateLayout) -> void:
	var z := MAIN_Z + MAIN_WIDTH / 2.0 + GroundBuilder.PAVEMENT_WIDTH / 2.0 + 0.2
	for x in BUS_STOPS_X:
		# A shelter is open towards its local +Z; turned half round, that faces the road to the north.
		LayoutKit.place(l, &"bus_stop", Vector2(x, z), PI, 0.0)
		LayoutKit.place(l, &"bin", Vector2(x + 3.5, z), 0.0, 0.0)


## Rows of houses round the edge of city block `r`, one per side, each facing its street.
static func _block(l: EstateLayout, r: Rect2, rng: RandomNumberGenerator) -> void:
	_row(l, r.position, r.size.x, Vector2(0, -1), rng)
	_row(l, Vector2(r.position.x, r.end.y - ROW_DEPTH), r.size.x, Vector2(0, 1), rng)
	var inner := r.size.y - 2.0 * ROW_DEPTH - 1.0
	_row(l, Vector2(r.position.x, r.position.y + ROW_DEPTH + 0.5), inner, Vector2(-1, 0), rng)
	_row(l, Vector2(r.end.x - ROW_DEPTH, r.position.y + ROW_DEPTH + 0.5), inner, Vector2(1, 0), rng)
	for i in 6:
		var at := Vector2(rng.randf_range(r.position.x + 16, r.end.x - 16), rng.randf_range(r.position.y + 16, r.end.y - 16))
		LayoutKit.place(l, &"tree", at, rng.randf() * TAU, 2.0, rng.randi())


## One perimeter block filling city block `r`, its paved courtyard inside.
static func _modern_block(l: EstateLayout, r: Rect2, front: Vector2, rng: RandomNumberGenerator) -> void:
	l.buildings.append({kind = &"modern_block", rect = r, front = front, floors = rng.randi_range(5, 7), seed = rng.randi()})
	l.areas.append({rect = r.grow(-ModernBuilder.WING), surface = &"concrete"})


## A row of houses filling up to `length` from `corner` (the footprint's low X, low Z corner),
## facing `front`. Houses are whole bays, so the row is centred in its length.
static func _row(l: EstateLayout, corner: Vector2, length: float, front: Vector2, rng: RandomNumberGenerator) -> void:
	var houses: Array[Dictionary] = []
	var bays_left := floori(length / TownBuilder.BAY)
	while bays_left >= 3:
		var bays := mini(rng.randi_range(3, 6), bays_left)
		if bays_left - bays < 3:
			bays = bays_left
		houses.append({
			bays = bays, floors = rng.randi_range(3, 5), paint = rng.randi() % TownBuilder.PAINTS.size(),
			style = rng.randi() % TexGen.TOWN_STYLES, ground = TownBuilder.GROUNDS[rng.randi() % TownBuilder.GROUNDS.size()],
			sign = 7 if rng.randf() < 0.12 else -1,
		})
		bays_left -= bays
	if houses.is_empty():
		return
	var actual := TownBuilder.row_length(houses)
	var slack := (length - actual) / 2.0
	var rect := Rect2(corner + Vector2(slack, 0), Vector2(actual, ROW_DEPTH)) if absf(front.y) > 0.5 \
		else Rect2(corner + Vector2(0, slack), Vector2(ROW_DEPTH, actual))
	l.buildings.append({kind = &"town_row", rect = rect, front = front, seed = rng.randi(), houses = houses, height = 18.0})


## Grass with trees and benches round a paved middle, where a package drop is.
static func _park(l: EstateLayout, r: Rect2, rng: RandomNumberGenerator) -> void:
	var middle := Rect2(r.get_center() - Vector2(10, 10), Vector2(20, 20))
	l.areas.append({rect = middle, surface = &"concrete"})
	for i in 4:
		var side := Vector2.from_angle(i * PI / 2.0)
		LayoutKit.place(l, &"bench", r.get_center() + side * 8.0, LayoutKit.yaw_towards(-side), 0.5)
	for i in 18:
		var at := Vector2(rng.randf_range(r.position.x + 4, r.end.x - 4), rng.randf_range(r.position.y + 4, r.end.y - 4))
		if not middle.grow(4).has_point(at):
			LayoutKit.place(l, &"tree", at, rng.randf() * TAU, 2.0, rng.randi())


## The light-industry edge west of the hustler's corner: two sheds by the side street.
static func _industry(l: EstateLayout) -> void:
	var r := _cell(Vector2i(0, 2))
	l.areas.append({rect = r, surface = &"concrete"})
	l.buildings.append({kind = &"shed", rect = Rect2(r.position.x + 4, r.position.y + 4, 50, 28), height = 9.0, seed = 3, front = Vector2(1, 0), roof = &"gable", sign = -1})
	l.buildings.append({kind = &"warehouse", rect = Rect2(r.position.x + 4, r.position.y + 48, 54, 36), height = 10.0, seed = 5, front = Vector2(1, 0), roof = &"saw", sign = -1})


## The workshop and car wash on a yard off the main road and the fence's scrapyard behind them,
## the block's other sides lined with houses.
static func _hustlers_corner(l: EstateLayout, rng: RandomNumberGenerator) -> void:
	var r := _cell(Vector2i(1, 2))
	l.areas.append({rect = GARAGE_YARD, surface = &"concrete"})
	l.buildings.append({kind = &"workshop", rect = WORKSHOP, front = Vector2(0, -1), seed = 1})
	l.buildings.append({kind = &"car_wash", rect = CAR_WASH, front = Vector2(0, -1), seed = 2})
	l.buildings.append({kind = &"scrapyard", rect = SCRAPYARD, front = Vector2(0, -1), seed = 3})
	_row(l, Vector2(r.position.x, r.end.y - ROW_DEPTH), r.size.x, Vector2(0, 1), rng)
	_row(l, Vector2(r.position.x, GARAGE_YARD.end.y + 4), r.end.y - ROW_DEPTH - GARAGE_YARD.end.y - 5, Vector2(-1, 0), rng)


## The cobbled square with the fixer, the pub on its east side where the shark drinks, and the
## motel south of it; houses line the side street and the street to the east.
static func _square(l: EstateLayout, rng: RandomNumberGenerator) -> void:
	var r := _cell(Vector2i(2, 2))
	l.areas.append({rect = SQUARE, surface = &"cobble"})
	l.buildings.append({kind = &"pub", rect = PUB, height = 7.0, seed = 2})
	l.buildings.append({kind = &"motel", rect = MOTEL, front = Vector2(0, -1), seed = 4})
	for i in 6:
		var at := Vector2(SQUARE.position.x + 6 + i * 9, SQUARE.end.y - 3)
		LayoutKit.place(l, &"tree", at, rng.randf() * TAU, 1.5, rng.randi())
	LayoutKit.place(l, &"bench", Vector2(SQUARE.get_center().x + 8, SQUARE.get_center().y), -PI / 2.0, 0.5)
	_row(l, Vector2(r.position.x, r.end.y - ROW_DEPTH), r.size.x, Vector2(0, 1), rng)
	_row(l, Vector2(r.end.x - ROW_DEPTH, PUB.end.y + 10), r.end.y - ROW_DEPTH - PUB.end.y - 11, Vector2(1, 0), rng)


## Which part of the city `at` is in, as a Districts.LIST id.
static func district_at(at: Vector3) -> String:
	if at.z > SOUTH_Z:
		return "suburbs"
	if at.x < EAST_X:
		return "old_town"
	return "downtown" if at.z < MAIN_Z else "docks"


## A suburban block: rows of houses on its streets and gardens of trees (the ground's own grass) behind.
static func _suburb(l: EstateLayout, r: Rect2, rng: RandomNumberGenerator) -> void:
	_houses(l, r.position, r.size.x, Vector2(0, -1), rng)
	if r.size.y > 80.0:
		_houses(l, Vector2(r.position.x, r.end.y - HOUSE_PLOT.y), r.size.x, Vector2(0, 1), rng)
	for i in 10:
		var at := Vector2(rng.randf_range(r.position.x + 6, r.end.x - 6), rng.randf_range(r.position.y + HOUSE_PLOT.y + 4, r.end.y - HOUSE_PLOT.y - 4))
		LayoutKit.place(l, &"tree", at, rng.randf() * TAU, 2.0, rng.randi())


## Fenced plots along a street, `front` towards it: detached houses and semi-detached pairs mixed.
static func _houses(l: EstateLayout, corner: Vector2, length: float, front: Vector2, rng: RandomNumberGenerator) -> void:
	var x := 2.0
	while true:
		var semi := rng.randf() < 0.35
		var width: float = HOUSE_PLOT.x * (1.5 if semi else 1.0)
		if x + width > length - 2.0:
			return
		l.buildings.append({kind = &"semi_house" if semi else &"house", rect = Rect2(corner + Vector2(x, 0), Vector2(width, HOUSE_PLOT.y)),
			front = front, seed = rng.randi()})
		x += width + 1.0


## The mall: a low block on the suburbs' north street, its car park behind.
static func _mall(l: EstateLayout, r: Rect2) -> void:
	var block := Rect2(r.position.x, r.position.y, r.size.x, 40)
	l.buildings.append({kind = &"modern_block", rect = block, front = Vector2(0, -1), floors = ModernBuilder.MIN_FLOORS, seed = 77})
	l.areas.append({rect = block.grow(-ModernBuilder.WING), surface = &"concrete"})
	l.parking.append(Rect2(r.position.x + 4, block.end.y + 3, r.size.x - 8, r.end.y - block.end.y - 6))


## A downtown block: one tall perimeter block facing the main road or, north of it, the side street.
## About half of them are instead a plaza with two office towers on it.
static func _downtown(l: EstateLayout, r: Rect2, rng: RandomNumberGenerator) -> void:
	var front := Vector2(0, 1) if r.end.y >= BANDS[1].y else Vector2(0, -1)
	if rng.randf() < 0.5:
		l.buildings.append({kind = &"modern_block", rect = r, front = front, floors = ModernBuilder.MAX_FLOORS, seed = rng.randi()})
		l.areas.append({rect = r.grow(-ModernBuilder.WING), surface = &"concrete"})
		return
	l.areas.append({rect = r, surface = &"concrete"})
	var side := minf(TOWER_SIDE, minf(r.size.y - 12.0, r.size.x / 2.0 - 10.0))
	var z := r.end.y - side - 4.0 if front.y > 0.0 else r.position.y + 4.0
	for i in 2:
		var x := r.position.x + 6.0 if i == 0 else r.end.x - 6.0 - side
		l.buildings.append({kind = &"office_tower", rect = Rect2(x, z, side, side), front = front, seed = rng.randi(),
			floors = rng.randi_range(ModernBuilder.TOWER_MIN_FLOORS, ModernBuilder.TOWER_MAX_FLOORS)})
	for i in 3:
		LayoutKit.place(l, &"bench", Vector2(r.get_center().x - 6.0 + i * 6.0, r.get_center().y), 0.0, 0.5)


## A docks yard: a warehouse and a shed along its streets, concrete between, a gantry crane over
## the middle and freight wagons waiting by it.
static func _docks(l: EstateLayout, r: Rect2, rng: RandomNumberGenerator) -> void:
	l.areas.append({rect = r, surface = &"concrete"})
	l.buildings.append({kind = &"warehouse", rect = Rect2(r.position.x + 4, r.position.y + 4, r.size.x - 8, 30),
		height = 10.0, seed = rng.randi(), front = Vector2(0, -1), roof = &"saw", sign = -1})
	var yard_end := r.end.y
	# Only the deep yards south of the main road have room for a shed behind the crane.
	if r.size.y >= 90.0:
		yard_end = r.end.y - 30
		l.buildings.append({kind = &"shed", rect = Rect2(r.position.x + 4, yard_end, r.size.x * 0.6, 26),
			height = 8.0, seed = rng.randi(), front = Vector2(0, 1), roof = &"gable", sign = -1})
	var middle := Vector2(r.get_center().x, (r.position.y + 34 + yard_end) / 2.0)
	LayoutKit.place(l, &"gantry_crane", middle, 0.0, 0.0)
	# Containers stacked one to three high at the yard's east end, waiting for the crane.
	for i in 3:
		if LayoutKit.place(l, &"shipping_container", Vector2(r.end.x - 12.0, middle.y - 6.0 + i * 3.0), 0.0, 0.0, rng.randi()):
			l.props[-1].tiers = rng.randi_range(1, 3)
	for i in 2:
		LayoutKit.place(l, &"wagon", middle + Vector2(-12 + i * 15, 12), PI / 2.0, 0.0, i % 2)


## The dealer's showroom on the main road with its lot of cars for sale behind it.
static func _dealer(l: EstateLayout, rng: RandomNumberGenerator) -> void:
	var r := _cell(Vector2i(3, 2))
	l.buildings.append({kind = &"car_dealer", rect = SHOWROOM, front = Vector2(0, 1), seed = 6})
	l.parking.append(DEALER_LOT)
	_row(l, Vector2(r.position.x, r.end.y - ROW_DEPTH), r.size.x, Vector2(0, 1), rng)
