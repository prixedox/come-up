extends GutTest


func _cell_at(xz: Vector2) -> Vector2i:
	return WorldCells.cell_of(xz)


func _kinds(cell: Vector2i) -> Dictionary:
	return IslandScatter.place(District.layout(), cell)


func test_a_cell_gets_the_same_things_every_time() -> void:
	var cell := _cell_at(WorldMap.RED_FLATS)
	assert_eq(_kinds(cell), _kinds(cell))


func test_the_red_flats_grow_cacti_and_red_rocks() -> void:
	var all := _kinds(_cell_at(WorldMap.RED_FLATS))
	assert_gt(all[&"cactus"].size(), 5)
	assert_gt(all[&"red_rock"].size(), 5)
	assert_eq(all[&"reeds"].size(), 0, "no reeds in the desert")


## On the Spire's south face, above its woods.
const MOUNTAIN := Vector2(2033, 1000)
## In Millbrook Vale's fields.
const FARMLAND := Vector2(2500, 2500)


func test_the_mountain_is_strewn_with_boulders_and_the_marsh_with_reeds() -> void:
	assert_gt(_kinds(_cell_at(MOUNTAIN))[&"boulder"].size(), 10)
	assert_gt(_kinds(_cell_at(IslandScatter.FERRY_MARSH))[&"reeds"].size(), 10)


func test_the_river_banks_grow_reeds() -> void:
	var reeds := 0
	for reach: Dictionary in WorldMap.RIVER.slice(WorldMap.GORGE_REACHES):
		reeds += _kinds(_cell_at(reach.points[1]))[&"reeds"].size()
	assert_gt(reeds, 20)


func test_the_city_gets_none() -> void:
	var all := _kinds(_cell_at(District.RECT.get_center()))
	for kind: StringName in IslandScatter.KINDS:
		assert_eq(all[kind].size(), 0, String(kind))


func test_nothing_stands_on_a_road_or_in_the_sea() -> void:
	var l := District.layout()
	for xz: Vector2 in [WorldMap.RED_FLATS, MOUNTAIN, IslandScatter.FERRY_MARSH, FARMLAND]:
		var all := _kinds(_cell_at(xz))
		for kind: StringName in IslandScatter.KINDS:
			for xf: Transform3D in all[kind]:
				var at := Vector2(xf.origin.x, xf.origin.z)
				assert_true(GroundDetail.is_open(l, at, 1.0), "%s at %s is clear" % [kind, at])
				assert_gt(l.height_at(at), WorldMap.SEA_LEVEL - 0.5, "%s at %s is dry" % [kind, at])
				assert_true(l.terrain.water_at(at).is_empty(), "%s at %s is out of the water" % [kind, at])


func test_a_cell_builds_a_node_with_solid_rocks() -> void:
	var node := IslandScatter.build_cell(District.layout(), _cell_at(WorldMap.RED_FLATS))
	assert_not_null(node)
	assert_not_null(node.get_node_or_null("Cactus"))
	assert_gt(node.get_node("Solid").get_child_count(), 5)
	node.free()
