extends GutTest

## On Route 1 out in the open, up the east side north of the City.
const OPEN_ROAD := Vector2(3940, 3200)


func test_country_roads_carry_poles_and_wires_but_the_city_none() -> void:
	var l := District.layout()
	var west := IslandRoadside.place(l, WorldCells.cell_of(OPEN_ROAD))
	assert_gt(west[&"pole"].size(), 3, "Route 1's poles")
	assert_gt(west[&"wire"].size(), 6, "and their wires")
	var city := IslandRoadside.place(l, WorldCells.cell_of(District.RECT.get_center()))
	assert_eq(city[&"pole"].size(), 0)


func test_poles_stand_clear_of_the_road_on_dry_ground() -> void:
	var l := District.layout()
	for cy in range(1, 20, 3):
		for cx in range(1, 20, 3):
			for xf: Transform3D in IslandRoadside.place(l, Vector2i(cx, cy))[&"pole"]:
				var at := Vector2(xf.origin.x, xf.origin.z)
				assert_true(GroundDetail.is_open(l, at, 1.0), "pole at %s is off the road" % at)
				assert_gt(xf.origin.y, WorldMap.SEA_LEVEL, "pole at %s is dry" % at)


func test_a_wire_runs_from_one_pole_top_to_the_next() -> void:
	var l := District.layout()
	var all := IslandRoadside.place(l, WorldCells.cell_of(OPEN_ROAD))
	var wire: Transform3D = all[&"wire"][0]
	var length := wire.basis.z.length()
	assert_almost_eq(length, IslandRoadside.POLE_GAP, 3.0, "a span is about a pole gap long")
