extends GutTest

const DIR := "user://test_sessions"


func after_all() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)
	DirAccess.remove_absolute(DIR)


func test_each_entry_is_a_json_line_with_the_minute() -> void:
	var log := SessionLog.new()
	assert_true(log.open(DIR))
	log.write(600, {ev = "op", op = "steal"})
	log.write(660, {ev = "hour", cash = 120})
	log.close()
	var lines := FileAccess.get_file_as_string(log.path).strip_edges().split("\n")
	assert_eq(lines.size(), 2)
	var first: Dictionary = JSON.parse_string(lines[0])
	assert_eq(first.op, "steal")
	assert_eq(first.minute, 600.0)
	assert_true(first.has("real_s"))


func test_the_report_sums_money_ops_milestones_and_idle_time() -> void:
	var entries: Array[Dictionary] = [
		{ev = "session_start", cash = 200.0, minute = 0.0, real_s = 0.0},
		{ev = "op", op = "steal", cash = 200.0, minute = 10.0, real_s = 60.0},
		{ev = "op", op = "rent_garage", cash = 50.0, minute = 20.0, real_s = 120.0},
		{ev = "op", op = "steal", cash = 50.0, minute = 900.0, real_s = 1800.0},
		{ev = "hour", cash = 1400.0, minute = 960.0, real_s = 3600.0},
	]
	var text: String = load("res://tools/log_report.gd").report(entries)
	assert_string_contains(text, "Played 60 real minutes")
	assert_string_contains(text, "$1200 per real hour")
	assert_string_contains(text, "steal x2")
	assert_string_contains(text, "Garage rented        at 2 min")
	assert_string_contains(text, "2-30 min")
