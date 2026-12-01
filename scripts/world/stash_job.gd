class_name StashJob
extends WorldJob
## A rival's stash house (plans/18-full-game-pass.md, rival-bosses): a yard in each rival's home
## district (ExtraPlaces "stash_<rival>"). While it is stocked, GUARDS armed men keep its door; with them
## all down, F at the door and BREAK_S there breaks it open and asks the host for stash_hit (Rivals): the
## product inside, their ground and their nerve. The host runs the guards through HostEnemies (group
## "stash:<rival>"), so every co-op player fights the same men, and refuses a stash_hit while any of
## them still stands. They restock after Rivals.STASH_DAYS; a broken outfit's house stands empty.

## Guards on a stocked stash: GUARDS.x to GUARDS.y, a pistol or a machine pistol each.
const GUARDS := Vector2i(4, 5)
const WEAPONS: Array[StringName] = [&"pistol", &"vosa"]
## Guards are posted when a player comes this near, and go once everyone is this far.
const ARRIVE := 70.0
const FAR := 130.0
## A player this near (or a shot fired this near) sets them off.
const PROVOKE_REACH := 16.0
## Seconds at the door to break it open.
const BREAK_S := 6.0
## How far from the door a player may stand and still have the host accept the break-in.
const HOST_REACH := 12.0

## rival -> guards posted for this stocking (host).
var _posted := {}
## Lots posted so far, so each lot gets ids of its own.
var _lots := 0
## The break-in under way: {rival, left (s)}, or {}.
var _breaking := {}


func setup(game: Main) -> void:
	super(game)
	name = "StashJob"
	MapData.add_source(_map_icons)
	Objective.add_source(_objectives)
	if main.enemies != null and Net.is_host_or_offline():
		main.enemies.shot_heard.connect(_on_shot)


static func place_id(rival: String) -> String:
	return "stash_%s" % rival


static func group_of(rival: String) -> String:
	return "stash:%s" % rival


## The rival's outfit as the view has it ({} before the module's view arrives).
func _outfit(rival: String) -> Dictionary:
	return main.view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {}).get(rival, {})


func _where(rival: String) -> Vector3:
	return main.places.extra_at(place_id(rival)) if main.places != null else Vector3.ZERO


## The guards at `rival`'s stash: Pedestrians on the host, puppets on a guest.
func guards(rival: String) -> Array:
	return main.enemies.group(group_of(rival)) if main.enemies != null else []


## Whether nobody at `rival`'s stash can still fight.
func clear(rival: String) -> bool:
	return guards(rival).all(func(g: Variant) -> bool: return HostEnemies.is_out(g))


# --- WorldJob ------------------------------------------------------------------------------

func spot(at: Vector3) -> String:
	if not main.view.get("layer_won", false):
		return ""
	for rival: String in Empire.RIVALS:
		if near(at, _where(rival)):
			return rival
	return ""


func act(spot_id := "") -> void:
	var rival := spot_id
	var o := _outfit(rival)
	if o.is_empty():
		return
	if o.get("broken", false):
		main._say("The stash house stands empty: there's nobody left to keep it.")
		return
	if not o.get("stash_open", false):
		main._say("Nothing inside worth the trouble yet. They restock by day %d." % (int(o.get("stash_ready", 0)) + 1))
		return
	if not clear(rival):
		if main.enemies != null:
			main.enemies.provoke(group_of(rival))
		main._say("Their men are on the door. Put them down first.")
		return
	if not _breaking.is_empty():
		main._say("Keep at it: %d s." % ceili(_breaking.left))
		return
	_breaking = {rival = rival, left = BREAK_S}
	main._say("Breaking the door in: stay with it.")


func prompt(spot_id := "") -> String:
	var rival := spot_id
	var o := _outfit(rival)
	if o.is_empty():
		return ""
	var whose := "Stash house of %s" % o.get("display_name", Empire.RIVALS[rival].name)
	if o.get("broken", false):
		return "%s: empty, nobody keeps it now" % whose
	if not o.get("stash_open", false):
		return "%s: cleaned out, restocked by day %d" % [whose, int(o.get("stash_ready", 0)) + 1]
	if not clear(rival):
		var standing := guards(rival).filter(func(g: Variant) -> bool: return not HostEnemies.is_out(g)).size()
		return "%s: %d men on the door. Put them down" % [whose, standing]
	if not _breaking.is_empty():
		return "Breaking in... %d s (stay at the door)" % ceili(_breaking.left)
	return "F  Break into the stash house of %s (%d s at the door)" % [o.get("display_name", Empire.RIVALS[rival].name), roundi(BREAK_S)]


func busy() -> bool:
	return not _breaking.is_empty()


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if not view.get("layer_won", false):
		return lines
	var outfits: Dictionary = view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {})
	for rival: String in outfits:
		var o: Dictionary = outfits[rival]
		if o.get("broken", false):
			continue
		var district := Districts.name_of(String(o.get("home", Empire.RIVALS[rival].home)))
		if o.get("stash_open", false):
			lines.append("Stash house of %s in %s: stocked and guarded. Hit it for their product." % [o.display_name, district])
		else:
			lines.append("Stash house of %s in %s: restocked by day %d." % [o.display_name, district, int(o.stash_ready) + 1])
	return lines


func host_op(op: Dictionary, peer: int) -> bool:
	if op.get("op") != "stash_hit" or not op.get("rival") in Empire.RIVALS:
		return false
	var rival: String = op.rival
	if main.enemies == null:
		return false
	if not clear(rival):
		Net.tell(peer, {ev = "refused", reason = "Their men are still on the door.", op = op})
		return true
	var at := _peer_body(peer)
	if at == null or Main._flat(at.global_position, _where(rival)) > HOST_REACH:
		Net.tell(peer, {ev = "refused", reason = "You have to be at the stash house's door.", op = op})
		return true
	return false


# --- the door and the guards -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	_tick_break(delta)
	if main.enemies == null or not Net.is_host_or_offline():
		return
	for rival: String in Empire.RIVALS:
		_tick_guards(rival)


func _tick_break(delta: float) -> void:
	if _breaking.is_empty():
		return
	var rival: String = _breaking.rival
	if main.seat.car != null or Main._flat(main.player.global_position, _where(rival)) > Places.REACH:
		_breaking = {}
		main._say("Stopped: stay at the door to break it in.")
		return
	if not clear(rival):
		_breaking = {}
		main._say("More of them! Deal with them first.")
		return
	_breaking.left -= delta
	if _breaking.left <= 0.0:
		_breaking = {}
		Net.request_op({op = "stash_hit", rival = rival})


## Host: guards posted on a stocked stash when someone comes near, gone once everyone has left; set off
## by a player walking up.
func _tick_guards(rival: String) -> void:
	var at := _where(rival)
	if at == Vector3.ZERO:
		return
	var o := _outfit(rival)
	var d := main.enemies.nearest_distance(at)
	var stocked: bool = main.view.get("layer_won", false) and o.get("stash_open", false)
	if _posted.get(rival, false):
		if d > FAR:
			main.enemies.clear(group_of(rival))
			_posted[rival] = false
		elif not clear(rival) and d <= PROVOKE_REACH:
			main.enemies.provoke(group_of(rival))
		return
	if stocked and d <= ARRIVE:
		_post(rival, at)


func _post(rival: String, at: Vector3) -> void:
	main.enemies.clear(group_of(rival))
	_lots += 1
	_posted[rival] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d" % [rival, _lots, int(main.view.get("minute", 0))])
	var count := rng.randi_range(GUARDS.x, GUARDS.y)
	for i in count:
		var angle := TAU * i / count + rng.randf_range(-0.3, 0.3)
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(2.5, 5.0)
		main.enemies.spawn({id = "stash:%s:%d:%d" % [rival, _lots, i], seed = rng.randi_range(0, 1 << 20),
			at = at + offset + Vector3(0, 0.05, 0), weapon = WEAPONS[rng.randi() % WEAPONS.size()], tough = true,
			health = 100.0, group = group_of(rival), hold = true})


func _on_shot(at: Vector3, _peer: int) -> void:
	for rival: String in Empire.RIVALS:
		if _posted.get(rival, false) and Main._flat(at, _where(rival)) <= PROVOKE_REACH * 2.0 and not clear(rival):
			main.enemies.provoke(group_of(rival))


## Host: the body standing for `peer`: the host's own player, or a guest's puppet.
func _peer_body(peer: int) -> Node3D:
	if peer == 1:
		return main.player
	var puppet: Dictionary = main.puppets.get(peer, {})
	return puppet.get("body") as Node3D if is_instance_valid(puppet.get("body")) else null


# --- map and tracker ------------------------------------------------------------------------

func _map_icons(view: Dictionary) -> Array:
	var out := []
	if not view.get("layer_won", false) or main == null or main.places == null:
		return out
	var outfits: Dictionary = view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {})
	for rival: String in outfits:
		var at := _where(rival)
		if at == Vector3.ZERO or outfits[rival].get("broken", false):
			continue
		out.append({pos = at, glyph = "$", colour = Color("ef6b5b"), category = "city",
			label = "Stash house of %s" % outfits[rival].display_name})
	return out


func _objectives(_main: Main, view: Dictionary) -> Array:
	var out := []
	if not view.get("layer_won", false) or main == null or main.places == null:
		return out
	var outfits: Dictionary = view.get("ext", {}).get(Rivals.KEY, {}).get("outfits", {})
	for rival: String in outfits:
		var at := _where(rival)
		if at != Vector3.ZERO and outfits[rival].get("stash_open", false):
			out.append({pos = at, label = "Hit the stash house of %s" % outfits[rival].display_name, kind = "hit"})
	return out
