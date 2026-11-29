extends GutTest
## Uses its own files, never the player's slots.

const DIR := "user://test_title"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func after_each() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, f])
	DirAccess.remove_absolute(DIR)


func _slots() -> Array[String]:
	var out: Array[String] = []
	for i in 3:
		out.append("%s/slot_%d.json" % [DIR, i])
	return out


func test_a_new_game_takes_the_first_empty_slot_and_continue_the_latest() -> void:
	var slots := _slots()
	assert_eq(Title.empty_slot(slots), 0)
	assert_eq(Title.latest_slot(slots), -1)
	var state := HustlerState.new()
	state.minute = HustlerConfig.MINUTES_PER_DAY * 3 + 60
	state.dirty_cash = 1234
	var f := FileAccess.open(slots[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(state.to_dict()))
	f.close()
	assert_eq(Title.empty_slot(slots), 0)
	assert_eq(Title.latest_slot(slots), 1)
	assert_eq(Title.describe(slots[1]), "day 4, $1234")
	f = FileAccess.open(slots[0], FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	assert_eq(Title.describe(slots[0]), "unreadable")
	assert_eq(Title.empty_slot(slots), 2)


func test_deleting_a_slot_moves_it_aside_and_frees_the_slot() -> void:
	var slots := _slots()
	for i in 2:
		var f := FileAccess.open(slots[i], FileAccess.WRITE)
		f.store_string(JSON.stringify(HustlerState.new().to_dict()))
		f.close()
	assert_eq(Title.delete_slot(slots[0]), OK)
	assert_false(FileAccess.file_exists(slots[0]))
	assert_true(FileAccess.file_exists(slots[0] + ".deleted"), "kept aside")
	assert_eq(Title.empty_slot(slots), 0)
	var f := FileAccess.open(slots[0], FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	assert_eq(Title.delete_slot(slots[0]), OK, "an older .deleted is replaced")
	assert_eq(FileAccess.get_file_as_string(slots[0] + ".deleted"), "{}")
