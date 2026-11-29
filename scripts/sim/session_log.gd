class_name SessionLog
extends RefCounted
## The playtest log (milestone 6.3): one JSON object per line in user://sessions/session-<time>.jsonl:
## every request the host applied, every simulation event, and the money each in-game hour, each with
## the in-game minute and real seconds since the start. It stays on the player's machine.

const DIR := "user://sessions"

var path := ""
var _file: FileAccess
var _start_ms := 0


## Opens a new log; returns false (after pushing why) if it can't be written.
func open(dir := DIR) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	path = "%s/session-%s.jsonl" % [dir, Time.get_datetime_string_from_system().replace(":", "-")]
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error("SessionLog: could not write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	_start_ms = Time.get_ticks_msec()
	return true


func write(minute: int, entry: Dictionary) -> void:
	if _file == null:
		return
	var line := entry.duplicate()
	line.minute = minute
	line.real_s = snappedf((Time.get_ticks_msec() - _start_ms) / 1000.0, 0.1)
	_file.store_line(JSON.stringify(line))
	_file.flush()


func close() -> void:
	if _file != null:
		_file.close()
		_file = null
