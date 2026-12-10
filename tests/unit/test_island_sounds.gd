extends GutTest


func before_all() -> void:
	District.layout()
	IslandSounds.register()


func test_the_summit_is_windy_the_beach_loud_with_surf_the_desert_with_cicadas() -> void:
	var summit := IslandSounds.levels(Vector3(WorldMap.SPIRE.x, WorldMap.SPIRE_HEIGHT, WorldMap.SPIRE.y), 0.0)
	assert_gt(summit[IslandSounds.WIND], 0.9)
	# On Sunny Strand, by the water's edge.
	var shore := IslandSounds.levels(Vector3(District.EAST_X + 150.0, 1, 4905), 0.0)
	assert_gt(shore[IslandSounds.SURF], 0.7)
	var flats := IslandSounds.levels(Vector3(WorldMap.RED_FLATS.x, 10, WorldMap.RED_FLATS.y), 0.0)
	assert_gt(flats[IslandSounds.CICADAS], 0.8)
	assert_lt(IslandSounds.levels(Vector3(WorldMap.RED_FLATS.x, 10, WorldMap.RED_FLATS.y), 1.0)[IslandSounds.CICADAS], 0.01, "quiet by night")


func test_the_city_keeps_its_own_sounds() -> void:
	var c := District.RECT.get_center()
	for bed: StringName in IslandSounds.BED_DB:
		assert_eq(IslandSounds.levels(Vector3(c.x, 1, c.y), 0.0)[bed], 0.0)


func test_each_bed_is_a_loop() -> void:
	for bed: StringName in IslandSounds.BED_DB:
		var s := SoundBank.stream(bed)
		assert_eq(s.loop_mode, AudioStreamWAV.LOOP_FORWARD, String(bed))
