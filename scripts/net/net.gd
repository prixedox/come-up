extends Node
## Co-op over ENet (the pattern from Outhold): one player hosts, the others join by address.
## The host runs the simulation and owns the world; guests ask it for changes. Each player
## sends where they are, and whoever drives a car sends where that car is.
## An autoload, so it is up before the main scene reads the command line.

const PORT := 24570
const MAX_GUESTS := 3
## Position updates per second.
const SEND_RATE := 20.0
## ENet drops a peer silent for this long (ms). A guest building a big city's snapshot of cars stalls
## for seconds on a slow machine; ENet's own 5 s minimum dropped it while it loaded.
const PEER_TIMEOUT_MIN := 20000
const PEER_TIMEOUT_MAX := 60000
## Anything further out than this is a broken or hostile packet, not a place in the block.
const MAX_COORD := 10000.0

enum Role { OFFLINE, HOST, GUEST }

var role := Role.OFFLINE
## Set on a guest once the host's world has arrived.
var joined := false
var _send_timer := 0.0
var _traffic_timer := 0.0
## This install's player (Profile): its id and display name, kept in the settings file.
var me: Profile
## Host and offline: who plays on which peer, {peer_id: {id, name}}; peer 1 is the host itself.
## A guest's entry arrives with its hello.
var profiles := {}
## This player's profile id as the host knows it (a guest learns it from the host's welcome: a
## second copy of one install gets an id of its own).
var my_id := ""
var _keep_timer := 0.0


func _ready() -> void:
	me = Profile.load_or_create()
	_reset_profiles()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--name="):
			rename(arg.trim_prefix("--name="))
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			host()
		elif arg.begins_with("--join="):
			join(arg.trim_prefix("--join="))
	multiplayer.peer_connected.connect(_patient)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		profiles.erase(id)
		_call_main("on_peer_left", [id]))
	multiplayer.connected_to_server.connect(_say_hello)
	multiplayer.server_disconnected.connect(func() -> void:
		if role == Role.OFFLINE:
			return
		push_error("Lost the connection to the host; playing on alone.")
		role = Role.OFFLINE
		joined = false
		_reset_profiles()
		multiplayer.multiplayer_peer = null)


## Now and then: puts the profile back into the settings file if Settings rewrote it without.
func _process(delta: float) -> void:
	_keep_timer -= delta
	if _keep_timer <= 0.0:
		_keep_timer = Profile.KEEP_EVERY
		me.keep()


func host(port: int = PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_GUESTS)
	if err != OK:
		push_error("Could not host on port %d: %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	_reset_profiles()
	return OK


func join(address: String, port: int = PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		push_error("Could not join %s:%d: %s" % [address, port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	role = Role.GUEST
	return OK


## Closing the game says goodbye, so the others drop our body and car now, not after ENet's
## timeout of half a minute or more.
func _exit_tree() -> void:
	me.keep()
	leave()


func leave() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	role = Role.OFFLINE
	joined = false
	_reset_profiles()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null


## Gives peer `id` the long timeout, on whichever side this is.
func _patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet != null and enet.get_peer(id) != null:
		enet.get_peer(id).set_timeout(0, PEER_TIMEOUT_MIN, PEER_TIMEOUT_MAX)


func is_host_or_offline() -> bool:
	return role != Role.GUEST


func online() -> bool:
	return role == Role.HOST or (role == Role.GUEST and joined)


func _on_peer_connected(id: int) -> void:
	if role != Role.HOST:
		return
	var main := get_tree().current_scene
	if main != null and main.has_method("snapshot"):
		_receive_world.rpc_id(id, main.call("snapshot"))


@rpc("authority", "call_remote", "reliable")
func _receive_world(world: Dictionary) -> void:
	joined = true
	_call_main("load_snapshot", [world])


## Ask the host for a change; on the host itself this applies it straight away.
func request_op(op: Dictionary) -> void:
	if role == Role.GUEST:
		_request_op.rpc_id(1, op)
	else:
		_call_main("host_op", [op, 1])


@rpc("any_peer", "call_remote", "reliable")
func _request_op(op: Dictionary) -> void:
	if role == Role.HOST:
		_call_main("host_op", [op, multiplayer.get_remote_sender_id()])


## Host: a change was made; every guest makes it too.
func broadcast(event: Dictionary) -> void:
	if role == Role.HOST:
		_apply_event.rpc(event)


## Host: tell one player something only they need (a refused request).
func tell(peer: int, event: Dictionary) -> void:
	if peer == 1 or role != Role.HOST:
		_call_main("apply_event", [event])
	else:
		_apply_event.rpc_id(peer, event)


@rpc("authority", "call_remote", "reliable")
func _apply_event(event: Dictionary) -> void:
	_call_main("apply_event", [event])


## Every frame: our body, and the car we drive (car_name "" on foot), now and then.
func send_state(delta: float, pos: Vector3, yaw: float, car_name: String, car_xform: Transform3D) -> void:
	if not online():
		return
	_send_timer -= delta
	if _send_timer > 0.0:
		return
	_send_timer = 1.0 / SEND_RATE
	_state.rpc(pos, yaw, car_name, car_xform)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, car_name: String, car_xform: Transform3D) -> void:
	# Untrusted: a peer's claims only move its own puppet and the car it says it drives.
	if not pos.is_finite() or pos.length() > MAX_COORD or not is_finite(yaw) \
			or not car_xform.is_finite() or car_xform.origin.length() > MAX_COORD:
		return
	_call_main("on_peer_state", [multiplayer.get_remote_sender_id(), pos, yaw, car_name, car_xform])


## Host, SEND_RATE times a second: where the town's own drivers have taken their cars, as
## [name, transform, velocity] each.
func send_traffic(delta: float, moves: Array) -> void:
	if role != Role.HOST:
		return
	_traffic_timer -= delta
	if _traffic_timer > 0.0:
		return
	_traffic_timer = 1.0 / SEND_RATE
	_traffic.rpc(moves)


@rpc("authority", "call_remote", "unreliable_ordered")
func _traffic(moves: Array) -> void:
	_call_main("on_traffic", [moves])


## Getting out of a car: where it was left, sent reliably so it doesn't stay frozen elsewhere.
func send_parked(car_name: String, xform: Transform3D) -> void:
	if online():
		_parked.rpc(car_name, xform)


@rpc("any_peer", "call_remote", "reliable")
func _parked(car_name: String, xform: Transform3D) -> void:
	if xform.is_finite() and xform.origin.length() <= MAX_COORD:
		_call_main("on_peer_parked", [multiplayer.get_remote_sender_id(), car_name, xform])


# --- player profiles ----------------------------------------------------------------

## Back to this player alone: the host's (or offline player's) own entry as peer 1.
func _reset_profiles() -> void:
	profiles = {1: me.entry()}
	my_id = me.id


## Changes this player's display name and keeps it. A guest tells the host; the host's own entry
## reaches the others through the next view.
func rename(new_name: String) -> void:
	me.rename(new_name)
	if role == Role.GUEST:
		if joined:
			_say_hello()
	else:
		profiles[1] = me.entry()


## Host and offline: {profile id: name} for everyone connected, this player included.
func players() -> Dictionary:
	var out := {}
	for peer: int in profiles:
		out[profiles[peer].id] = profiles[peer].name
	return out


## Host: marks request `op` with the profile of the peer that sent it, overwriting whatever the
## request claims; a peer whose hello hasn't arrived sends an unmarked request.
func stamp(op: Dictionary, peer: int) -> void:
	op.erase("player")
	op.erase("player_name")
	var entry: Dictionary = profiles.get(peer, {})
	if not entry.is_empty():
		op.player = entry.id
		op.player_name = entry.name


## Guest: tells the host who plays here, on connecting and after a rename.
func _say_hello() -> void:
	if role == Role.GUEST:
		_hello.rpc_id(1, me.id, me.name)


@rpc("any_peer", "call_remote", "reliable")
func _hello(id: Variant, display_name: Variant) -> void:
	if role != Role.HOST:
		return
	var peer := multiplayer.get_remote_sender_id()
	if not Profile.valid_id(id):
		push_warning("Net: peer %d said hello with an unusable id %s" % [peer, str(id)])
		return
	# A second copy of one install (two windows on one machine) shares its id: it gets one derived
	# from it, the same each time, so the two stay apart.
	var unique: String = id
	while profiles.keys().any(func(p: int) -> bool: return p != peer and profiles[p].id == unique):
		unique = unique.sha256_text().left(Profile.ID_BYTES * 2)
	var shown := Profile.clean_name(display_name)
	profiles[peer] = {id = unique, name = shown if shown != "" else Profile.default_name(unique)}
	_welcome.rpc_id(peer, unique)


@rpc("authority", "call_remote", "reliable")
func _welcome(id: Variant) -> void:
	if Profile.valid_id(id):
		my_id = id


func _call_main(method: String, args: Array) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method(method):
		main.callv(method, args)
