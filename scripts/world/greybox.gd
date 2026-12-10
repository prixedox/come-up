class_name Greybox
extends RefCounted
## The Phase 1 prototype block: one street, a row of parked cars and every Hustler place, in plain
## boxes. The game is played in the District; the greybox stays as the tests' quick world.

const SIZE := 160.0
## Where each parked car stands; a stripped car's replacement appears in the same slot.
const SLOTS: Array[Vector3] = [
	Vector3(-30, 0.6, 6), Vector3(-22, 0.6, 6), Vector3(-14, 0.6, 6), Vector3(-6, 0.6, 6),
	Vector3(6, 0.6, 6), Vector3(14, 0.6, 6), Vector3(22, 0.6, 6), Vector3(30, 0.6, 6),
]
const SPAWN := Vector3(0, 0.1, -4)
const GARAGE_AT := Vector3(-30, 0, -30)
const FENCE_AT := Vector3(34, 0, -22)
const SHARK_AT := Vector3(10, 0, -30)
const FIXER_AT := Vector3(-8, 0, -38)
const MOTEL_AT := Vector3(-60, 0, -13)
const FRONT_AT := Vector3(52, 0, -10)
const GUNS_AT := Vector3(-40, 0, 30)
const FLAT_AT := Vector3(-52, 0, -44)
const STORE_AT := Vector3(30, 0, -44)
const JEWELS_AT := Vector3(-20, 0, 50)
const WAREHOUSE_AT := Vector3(55, 0, 25)
const CLUB_AT := Vector3(-30, 0, -60)
const CLUB_CAR_AT := Vector3(-22, 0.6, -60)
const BANK_AT := Vector3(40, 0, -62)
const FRONTS := {varga = Vector3(-60, 0, 40), kings = Vector3(0, 0, 60)}
const CITY_HALL_AT := Vector3(60, 0, -35)
const AGENT_AT := Vector3(60, 0, -47)
const GALLERY_AT := Vector3(-62, 0, -30)
const EXPORT_AT := Vector3(72, 0, 10)
const DORN_AT := Vector3(55, 0, 0)
const CHOP_AT := Vector3(55, 0, -15)
const MALL_AT := Vector3(-55, 0, -15)
const DEALER_AT := Vector3(22, 0, 30)
## The dealing corners, one per district (the greybox is one district), CORNER_FROM_FIXER m round the fixer.
const CORNER_FROM_FIXER := 25.0
const CORNERS := {
	old_town = FIXER_AT + Vector3(0, 0, 1) * CORNER_FROM_FIXER,
	downtown = FIXER_AT + Vector3(-1, 0, 0) * CORNER_FROM_FIXER,
	docks = FIXER_AT + Vector3(0, 0, -1) * CORNER_FROM_FIXER,
	suburbs = FIXER_AT + Vector3(0.7071, 0, -0.7071) * CORNER_FROM_FIXER,
}
const DROPS: Array[Vector3] = [Vector3(66, 0, -62), Vector3(-68, 0, 60), Vector3(64, 0, 58)]
## Where cars stolen before a save are parked again on loading, one after another along z.
const LOADED_STOLEN_AT := Vector3(-20, 0.6, -24)
const LOADED_STOLEN_GAP := 3.5
## The garage's floor: a car parked on it is stripped as in the garage.
const GARAGE_FLOOR := Rect2(GARAGE_AT.x - 4, GARAGE_AT.z - 10, 8, 10)
const CAR_YAW := PI / 2.0
## The plain blocks along the street: one 14 m cube at each x, north and south of it.
const BLOCKS_X: Array[float] = [-60.0, -40.0, 40.0, 60.0]
const BLOCKS_Z: Array[float] = [-24.0, 26.0]
const BLOCK_SIZE := 14.0
## ExtraPlaces' entries stand on rings this far (m) round the middle, a spot every RING_STEP m along
## each: the first clear spot of the first ring that has one, then the next ring out (ExtraPlaces.CLEAR
## apart, one ring holds only a dozen or two).
const RINGS: Array[float] = [40.0, 52.0, 64.0, 76.0]
const RING_STEP := 4.0

const _ASPHALT := Color("3a3d42")
const _PAVEMENT := Color("8d8a84")
const _WALL := Color("b9a58f")


static func places() -> Places:
	var p := Places.new()
	p.spawn = SPAWN
	p.garage = GARAGE_AT
	p.garage_floor = GARAGE_FLOOR
	p.fence = FENCE_AT
	p.shark = SHARK_AT
	p.fixer = FIXER_AT
	p.motel = MOTEL_AT
	p.front = FRONT_AT
	p.guns = GUNS_AT
	p.flat = FLAT_AT
	p.store = STORE_AT
	p.jewels = JEWELS_AT
	p.warehouse = WAREHOUSE_AT
	p.club = CLUB_AT
	p.club_car = CLUB_CAR_AT
	p.bank = BANK_AT
	p.fronts = FRONTS.duplicate()
	p.city_hall = CITY_HALL_AT
	p.agent = AGENT_AT
	p.gallery = GALLERY_AT
	p.export = EXPORT_AT
	p.dorn = DORN_AT
	p.chop = CHOP_AT
	p.mall = MALL_AT
	p.dealer = DEALER_AT
	p.drops = DROPS.duplicate()
	p.corners = CORNERS.duplicate()
	for at in SLOTS:
		p.slots.append(Transform3D(Basis(Vector3.UP, CAR_YAW), at))
		p.slot_mix.append(PackedFloat32Array(Places.MIXED))
	for i in 8:
		p.stolen_parking.append(Transform3D(Basis(Vector3.UP, CAR_YAW), LOADED_STOLEN_AT + Vector3(0, 0, LOADED_STOLEN_GAP * i)))
	p.printer = Transform3D(Basis.IDENTITY, GARAGE_AT + Vector3(2.6, 0, -9.2))
	p.unmarked = Transform3D(Basis.IDENTITY, GARAGE_AT + Vector3(9, 0.6, 2))
	var spots: Array[Vector3] = []
	for radius in RINGS:
		spots.append_array(_ring(radius))
	for id in ExtraPlaces.ids():
		ExtraPlaces.put(p, id, _first_clear(spots, p.points()))
	return p


## The first of `spots` clear of every point in `taken`, as a one-spot list (empty when none is): the
## greybox packs its entries in ring order, inside out, where a seeded pick would leave gaps.
static func _first_clear(spots: Array[Vector3], taken: Array[Vector3]) -> Array[Vector3]:
	for at in spots:
		if ExtraPlaces.clear(at, taken):
			return [at]
	return []


## The spots of the ring `radius` m round the middle, off the street (and its parked cars) and out of
## the blocks: the greybox has one district, so every entry may take any of them.
static func _ring(radius: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var margin := BLOCK_SIZE / 2.0 + 2.0
	var count := ceili(TAU * radius / RING_STEP)
	for i in count:
		var at := Vector3(cos(TAU * i / count) * radius, 0, sin(TAU * i / count) * radius)
		if absf(at.z) < 9.0:
			continue
		var in_block := false
		for x in BLOCKS_X:
			for z in BLOCKS_Z:
				in_block = in_block or (absf(at.x - x) < margin and absf(at.z - z) < margin)
		if not in_block:
			spots.append(at)
	return spots


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Greybox"
	_box(root, Vector3(0, -0.5, 0), Vector3(SIZE, 1, SIZE), _PAVEMENT)
	_box(root, Vector3(0, -0.49, 0), Vector3(SIZE, 1, 14), _ASPHALT)
	for x in BLOCKS_X:
		_box(root, Vector3(x, 6, BLOCKS_Z[0]), Vector3(BLOCK_SIZE, 12, BLOCK_SIZE), _WALL)
		_box(root, Vector3(x, 5, BLOCKS_Z[1]), Vector3(BLOCK_SIZE, 10, BLOCK_SIZE), _WALL)
	HustleDressing.garage_shell(root, places())
	HustleDressing.add(root, places())
	return root


static func _box(root: Node3D, center: Vector3, size: Vector3, colour: Color) -> void:
	HustleDressing.box(root, center, size, colour)
