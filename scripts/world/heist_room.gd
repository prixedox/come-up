class_name HeistRoom
extends RefCounted
## What the heists run inside a room (Interiors) ask about the players: where each one is, whether any
## of them is in a room, and how the job is planned. The host answers from its own player and the
## guests' puppets; a guest only knows its own player and the puppets it sees.


## Where player `peer` stands now (1: the host, or the only player offline), or Vector3.INF when unknown.
static func peer_pos(main: Main, peer: int) -> Vector3:
	if peer == 1 or not Net.online():
		return main.player.global_position if main.player != null else Vector3.INF
	var puppet: Dictionary = main.puppets.get(peer, {})
	if puppet.is_empty() or not is_instance_valid(puppet.get("body")):
		return Vector3.INF
	return (puppet.body as Node3D).global_position


## Where every player stands: this machine's player first, then each partner's puppet.
static func players(main: Main) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if main.player != null and not main.player.health.is_dead():
		out.append(main.player.global_position)
	for peer: int in main.puppets:
		var body: Variant = main.puppets[peer].get("body")
		if is_instance_valid(body):
			out.append((body as Node3D).global_position)
	return out


## Whether any player is inside room `id`.
static func anyone_in(main: Main, id: String) -> bool:
	return players(main).any(func(at: Vector3) -> bool: return main.interiors.room_at(at) == id)


## Whether any player stands within `reach` m (on the ground) of `place`.
static func anyone_near(main: Main, place: Vector3, reach: float) -> bool:
	return players(main).any(func(at: Vector3) -> bool: return Main._flat(at, place) <= reach)


## Whether this machine's player is inside room `id`.
static func me_in(main: Main, id: String) -> bool:
	return main.player != null and main.interiors.room_at(main.player.global_position) == id


## The approach heist `id` is planned to go, from the view ("loud" when nobody planned it).
static func approach(view: Dictionary, id: String) -> String:
	return String(view.get("heist_plans", {}).get(id, {}).get("approach", Heists.default_approach(id)))


## The minute of the day now, from the view.
static func minute_of_day(view: Dictionary) -> int:
	return int(view.get("minute", 12 * 60)) % (24 * 60)
