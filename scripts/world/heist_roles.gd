class_name HeistRoles
extends WorldJob
## The heist crew's roles in the world (plans/18-full-game-pass.md, crew-roles; the sim side is
## CrewRoles). A hacker on the job speeds the drills and holds off the alarms (timer_mult, read by the
## jobs), and at a finale the gunman stands beside the player with a pistol (spawn_ally, called by the
## bank, club and van jobs), shooting the men of that job's HostEnemies group. The phone's job list
## shows who's in which role, and crew milestones read here.
##
## The gunman is a host-run Pedestrian spawned through HostEnemies (so every guest sees him) in a group
## of his own, ALLY_GROUP + job. He follows the nearest player, turns on the job's men within
## ENGAGE_REACH, never on a player (a stray shot from a friend is shrugged off), and slips away after
## ALLY_S or when every player is LEAVE_REACH from him.

## The jobs a gunman comes to: job -> the HostEnemies group he shoots at.
const JOBS := {"bank": "bank", "club": "club", "van": "van"}
const ALLY_GROUP := "crew_ally:"
const ALLY_HEALTH := 160.0
const ALLY_WEAPON := "pistol"
## Seconds he stays with the players.
const ALLY_S := 150.0
## He goes for the job's men within this, and walks up to a player farther than FOLLOW_GAP.
const ENGAGE_REACH := 35.0
const FOLLOW_GAP := 3.0
const LEAVE_REACH := 80.0
## He spawns this far to the player's side.
const SIDE := 1.5
## How often the host steers him.
const TICK_S := 0.25

## Host: job -> {node: Pedestrian, left: float seconds, foe: Node3D or null}.
var _allies := {}
var _tick_s := 0.0


func setup(game: Main) -> void:
	super(game)
	name = "HeistRoles"


## The clock multiplier a hacker on the heist crew gives the world's drills, keycards and alarms
## (from a view): 1 - CrewRoles.HACK_TIMER x hack, or 1 with no hacker. A drill takes this times as
## long; an alarm clock runs 1 / this times as long.
static func timer_mult(view: Dictionary) -> float:
	var hacker: Dictionary = view.get("heist_roles", {}).get("hacker", {})
	if hacker.is_empty():
		return 1.0
	return clampf(1.0 - CrewRoles.HACK_TIMER * float(hacker.get("skill", 0.0)), 0.2, 1.0)


## The finale of `job` (one of JOBS) starts: with a gunman on the crew, he turns up beside the player.
## Any player may call it; the host spawns him once per job.
static func spawn_ally(game: Main, view: Dictionary, job: String) -> void:
	var gunman: Dictionary = view.get("heist_roles", {}).get("gunman", {})
	if gunman.is_empty() or not job in JOBS or game.player == null:
		return
	var side := game.player.global_basis.x * SIDE
	game._say("%s is beside you, pistol out." % gunman.get("name", "Your gunman"))
	Net.request_op({op = "crew_ally", job = job, at = game.player.global_position + side})


func host_op(op: Dictionary, _peer: int) -> bool:
	if op.get("op") != "crew_ally":
		return false
	var job: Variant = op.get("job")
	var at: Variant = op.get("at")
	if not (job is String and job in JOBS and at is Vector3 and (at as Vector3).is_finite() and (at as Vector3).length() <= Net.MAX_COORD):
		push_warning("HeistRoles: a malformed crew_ally: %s" % op)
		return true
	_spawn(job, at)
	return true


func phone_lines(view: Dictionary) -> Array[String]:
	var roles: Dictionary = view.get("heist_roles", {})
	var lines: Array[String] = []
	if view.get("crew", []).is_empty():
		return lines
	var parts: Array[String] = []
	for role: String in CrewRoles.ROLES:
		var spec: Dictionary = CrewRoles.ROLES[role]
		var person: Dictionary = roles.get(role, {})
		parts.append("%s: %s" % [spec.name, "nobody" if person.is_empty() else
			"%s (%s %d)" % [person.name, spec.skill, roundi(float(person.skill) * 10)]])
	var hint := ""
	if roles.get("driver", {}).get("skill", 0.0) >= CrewRoles.GETAWAY_DRIVE:
		hint = " The driver brings the getaway car."
	lines.append("Heist crew. %s.%s (C at a worker: give them a role)" % [", ".join(PackedStringArray(parts)), hint])
	return lines


func event_text(e: Dictionary) -> String:
	if e.get("ev") != "crew_milestone":
		return ""
	match int(e.get("days", 0)):
		10:
			return "%s: ten days in. Starting to know how you work." % e.get("name", "")
		30:
			return "%s: a month with the crew. People on the street know the name now." % e.get("name", "")
		_:
			return "%s: %d days with you. One of the old hands." % [e.get("name", ""), int(e.get("days", 0))]


# --- host: the gunman beside the players ------------------------------------------------

func _spawn(job: String, at: Vector3) -> void:
	if main.enemies == null or main.sim == null:
		return
	var gunman: Dictionary = main.sim.heist_crew().get("gunman", {})
	if gunman.is_empty():
		return
	var live: Dictionary = _allies.get(job, {})
	if not live.is_empty() and is_instance_valid(live.node) and not live.node.is_dead():
		return
	var p := main.enemies.spawn({id = "%s%s" % [ALLY_GROUP, job], seed = int(gunman.seed), at = at, weapon = ALLY_WEAPON,
		tough = true, health = ALLY_HEALTH, group = ALLY_GROUP + job, hold = true})
	if p == null:
		return
	_allies[job] = {node = p, left = ALLY_S, foe = null}


func _physics_process(delta: float) -> void:
	if _allies.is_empty() or main == null or main.enemies == null or not Net.is_host_or_offline():
		return
	_tick_s -= delta
	if _tick_s > 0.0:
		return
	var step := TICK_S - _tick_s
	_tick_s = TICK_S
	for job: String in _allies.keys():
		var a: Dictionary = _allies[job]
		a.left -= step
		if not is_instance_valid(a.node) or a.node.is_dead():
			_allies.erase(job)
			continue
		var p: Pedestrian = a.node
		var lead := main.enemies.nearest_body(p.global_position)
		if a.left <= 0.0 or lead == null or Main._flat(p.global_position, lead.global_position) > LEAVE_REACH:
			_allies.erase(job)
			main.enemies.clear(ALLY_GROUP + job)
			continue
		_steer(a, p, lead, JOBS[job])


## Sends him at the nearest of `group`'s men, else after `lead`; a fight with anyone else is dropped.
func _steer(a: Dictionary, p: Pedestrian, lead: Node3D, group: String) -> void:
	var foe := _nearest_foe(p, group)
	if foe != null:
		if foe != a.foe or not p.is_fighting():
			a.foe = foe
			p.attack(foe)
		return
	a.foe = null
	if p.is_fighting():
		# Whoever he's at isn't one of the job's men: a friend's stray round, so he lets it go.
		p.attack(null)
	if Main._flat(p.global_position, lead.global_position) > FOLLOW_GAP:
		p.beat = PackedVector3Array([lead.global_position])
	else:
		p.beat = PackedVector3Array()
		p.hold = true


func _nearest_foe(p: Pedestrian, group: String) -> Node3D:
	var best: Node3D = null
	var best_d := ENGAGE_REACH
	for man: Variant in main.enemies.group(group):
		if HostEnemies.is_out(man):
			continue
		var d := Main._flat(p.global_position, (man as Node3D).global_position)
		if d <= best_d:
			best_d = d
			best = man
	return best
