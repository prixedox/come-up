class_name Profile
extends RefCounted
## Who plays on this install: a stable id, made once on first launch, and a display name. Both
## live in the player's settings file under [player], beside (not inside) Settings' own values.
## The host stamps each request with the requesting player's id, so the simulation keeps a
## profile per player (HustlerState.profiles) that lasts from one session to the next.

## The settings file the profile lives in (Main's SETTINGS_PATH, read before Main is up).
const PATH := "user://settings.cfg"
const SECTION := "player"
## Random bytes in a new id: 16 hex characters.
const ID_BYTES := 8
## Longest id a request may carry (a guest's id comes from outside: it is checked).
const MAX_ID := 32
## Longest display name.
const MAX_NAME := 24
## How often (seconds) the file is checked: Settings.save writes the whole file afresh, without
## the [player] section, so the profile writes itself back when the file changes under it.
const KEEP_EVERY := 5.0

var id := ""
var name := ""
var path := PATH
## The file's modified time after this profile last wrote it.
var _written := -1


## The profile kept in `p_path`, made (and written there) if the file has none or a broken one.
static func load_or_create(p_path := PATH) -> Profile:
	var p := Profile.new()
	p.path = p_path
	var cfg := ConfigFile.new()
	cfg.load(p_path)
	var saved_id: Variant = cfg.get_value(SECTION, "id", "")
	var saved_name: Variant = cfg.get_value(SECTION, "name", "")
	p.id = str(saved_id) if valid_id(saved_id) else new_id()
	p.name = clean_name(saved_name)
	if p.name == "":
		p.name = default_name(p.id)
	if not (saved_id is String and saved_id == p.id and saved_name is String and saved_name == p.name):
		p.save()
	return p


## A fresh random id: lowercase hex characters, two per byte.
static func new_id() -> String:
	return Crypto.new().generate_random_bytes(ID_BYTES).hex_encode()


## Whether `v` can be a player id: a String of 1 to MAX_ID characters, letters, digits, - and _.
static func valid_id(v: Variant) -> bool:
	if not (v is String and (v as String).length() in range(1, MAX_ID + 1)):
		return false
	for c in (v as String):
		if not (c.is_valid_ascii_identifier() or c.is_valid_int() or c == "-"):
			return false
	return true


## "Player" and the id's last four characters.
static func default_name(p_id: String) -> String:
	return "Player %s" % p_id.right(4).to_upper()


## `v` made safe to show: a String, no control characters, trimmed to MAX_NAME. "" if nothing is left.
static func clean_name(v: Variant) -> String:
	if not v is String:
		return ""
	var out := ""
	for c in (v as String):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.strip_edges().left(MAX_NAME).strip_edges()


## Changes the display name and writes it. A blank name goes back to the default.
func rename(new_name: String) -> void:
	name = clean_name(new_name)
	if name == "":
		name = default_name(id)
	save()


## Writes [player] into the file, keeping every other section in it.
func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, "id", id)
	cfg.set_value(SECTION, "name", name)
	var err := cfg.save(path)
	if err != OK:
		push_error("Profile: could not save %s: %s" % [path, error_string(err)])
	_written = FileAccess.get_modified_time(path)
	return err


## Writes the profile back if something else rewrote the file since (and dropped [player]).
func keep() -> void:
	if FileAccess.get_modified_time(path) == _written:
		return
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK and str(cfg.get_value(SECTION, "id", "")) == id and str(cfg.get_value(SECTION, "name", "")) == name:
		_written = FileAccess.get_modified_time(path)
		return
	save()


## What Net shares of this profile: {id, name}.
func entry() -> Dictionary:
	return {id = id, name = name}


## The profiles block of a save (HustlerState.profiles), checked: {id: {name, joined_day}}. A save
## from before profiles has none ({}); a malformed entry is dropped with a warning (the player
## gets a fresh one the next time they play), not the whole save.
static func read_saved(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		push_warning("Profile: save field profiles is %s, expected a dictionary; starting it empty" % str(v))
		return out
	for pid: Variant in v:
		var p: Variant = v[pid]
		if not (valid_id(pid) and p is Dictionary and (p.get("joined_day") is float or p.get("joined_day") is int)
				and clean_name(p.get("name")) != ""):
			push_warning("Profile: dropping a malformed saved profile %s: %s" % [str(pid), str(p)])
			continue
		# Fields a later system keeps in the entry ride along unchanged.
		out[pid] = (p as Dictionary).duplicate(true)
		out[pid].merge({name = clean_name(p.name), joined_day = maxi(int(p.joined_day), 0)}, true)
	return out


## The co-op status words for the other players in `players` ({id: name}) besides `me`:
## "with Ana, Bo". Falls back to a count while the names have not arrived.
static func partners(players: Dictionary, me: String, others: int) -> String:
	var names: Array[String] = []
	for pid: Variant in players:
		if str(pid) != me:
			names.append(str(players[pid]))
	if names.is_empty():
		return "%d other player(s)" % others if others > 0 else "nobody else here yet"
	names.sort()
	return "with " + ", ".join(names)
