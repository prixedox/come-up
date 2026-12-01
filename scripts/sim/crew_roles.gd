class_name CrewRoles
extends RefCounted
## Heist crew in roles (plans/18-full-game-pass.md, crew-roles): a driver, a hacker and a gunman, each
## a worker told to come on the next heist in that role (Crew.TASKS heist_driver, heist_hacker,
## heist_gunman). HustlerSim.finish_heist settles the run through here, and skills grow with use: a
## heist in a role, and days at a task.
## - driver (drive): the heist's heat x(1 - DRIVER_HEAT x drive); with drive >= GETAWAY_DRIVE the
##   getaway car prep counts as done.
## - hacker (hack): only the cut in the sim; the world's drills, keycards and alarms run at
##   HeistRoles.timer_mult (1 - HACK_TIMER x hack).
## - gunman (shoot): on a loud approach the take x(1 + GUNMAN_TAKE x shoot); a gunman of little nerve
##   may bolt before the job. At the finale he stands beside the player (HeistRoles.spawn_ally).
## Each role takes a cut of the take, paid as wages: config.heist_cut_percent + CUT_SKILL x skill.

## role -> {task: the Crew.TASKS entry, skill: the skill it uses, name: as the players read it}.
const ROLES := {
	"driver": {task = "heist_driver", skill = "drive", name = "Driver"},
	"hacker": {task = "heist_hacker", skill = "hack", name = "Hacker"},
	"gunman": {task = "heist_gunman", skill = "shoot", name = "Gunman"},
}
const DRIVER_HEAT := 0.35
const GETAWAY_DRIVE := 0.6
const GUNMAN_TAKE := 0.15
const HACK_TIMER := 0.4
## A gunman with nerve under BOLT_NERVE runs before the job BOLT_PERCENT of the time, losing
## BOLT_LOYALTY and his cut.
const BOLT_NERVE := 0.3
const BOLT_PERCENT := 20
const BOLT_LOYALTY := 0.1
## Each role's cut on top of config.heist_cut_percent: this share of the take per point of skill.
const CUT_SKILL := 0.15
## Skills never grow past this.
const SKILL_CAP := 0.95
## A finished heist grows the role's skill by this.
const HEIST_GROWTH := 0.03
## A day at a task grows its skill by half a point: saves keep skills on the 0.01 grid, so it comes
## as DAY_GROWTH every other day.
const DAY_GROWTH := 0.01
## Days with the crew that are worth a word.
const MILESTONES: Array[int] = [10, 30, 60]
## Work task -> the skill a day of it grows.
const TASK_SKILLS := {"steal": "steal", "strip": "strip", "print": "print", "deal": "deal"}


## The role task `task` is for, or "" for work that isn't a heist role.
static func role_of(task: String) -> String:
	for role: String in ROLES:
		if ROLES[role].task == task:
			return role
	return ""


## The skill `role` uses.
static func skill_of(role: String) -> String:
	return ROLES[role].skill


## role -> the worker who comes on the next heist in it: of everyone free, fit and told to come in that
## role, the one best at it. Roles nobody fills are left out.
static func crew(sim: HustlerSim) -> Dictionary:
	var out := {}
	for person: Dictionary in sim.state.crew:
		var role := role_of(person.task)
		if role == "" or person.jailed_until >= 0 or RivalMoves.benched(sim, person):
			continue
		if not out.has(role) or person[skill_of(role)] > out[role][skill_of(role)]:
			out[role] = person
	return out


## Whether heist prep `prep` is covered by the crew: a good enough driver brings his own getaway car.
static func covers(sim: HustlerSim, prep: String) -> bool:
	if prep != "getaway_car":
		return false
	var driver: Dictionary = crew(sim).get("driver", {})
	return not driver.is_empty() and driver.drive >= GETAWAY_DRIVE


## The roles who actually turn up for heist `id`: a jumpy crew may lose one (HeistPlans.crew_on_job),
## and a gunman of little nerve may run.
static func turn_up(sim: HustlerSim, id: String, roles: Dictionary) -> Dictionary:
	var people: Array[Dictionary] = []
	for role: String in roles:
		people.append(roles[role])
	var stayed := HeistPlans.crew_on_job(sim, id, people)
	var out := {}
	for role: String in roles:
		if roles[role] in stayed:
			out[role] = roles[role]
	var gunman: Dictionary = out.get("gunman", {})
	if not gunman.is_empty() and gunman.nerve < BOLT_NERVE and sim._roll(1, 100) <= BOLT_PERCENT:
		gunman.task = ""
		gunman.loyalty = maxf(0.0, snappedf(gunman.loyalty - BOLT_LOYALTY, 0.01))
		sim.events.append({ev = "crew_bolted", crew = gunman.id, name = gunman.name, heist = id, heist_name = Heists.name_of(id)})
		out.erase("gunman")
	return out


## Settles heist `id`'s run with `roles` on a take of `gross`: the gunman's share of a loud job, each
## role's cut, the driver's heat off, then each role's skill grows and they're back waiting for orders.
## Returns {gross (after the gunman), cut (all the roles' cuts), heat_mult, names: {role: name}}.
static func settle(sim: HustlerSim, id: String, roles: Dictionary, gross: float) -> Dictionary:
	if roles.has("gunman") and HeistPlans.approach_of(sim, id) == "loud":
		gross *= 1.0 + GUNMAN_TAKE * roles.gunman.shoot
	var heat_mult := 1.0
	if roles.has("driver"):
		heat_mult = maxf(0.0, 1.0 - DRIVER_HEAT * roles.driver.drive)
	var cut := 0
	var names := {}
	for role: String in roles:
		var person: Dictionary = roles[role]
		var skill := skill_of(role)
		cut += roundi(gross * (sim.config.heist_cut_percent / 100.0 + CUT_SKILL * person[skill]))
		person[skill] = _grown(person[skill], HEIST_GROWTH)
		person.task = ""
		names[role] = person.name
	return {gross = gross, cut = mini(cut, roundi(gross)), heat_mult = heat_mult, names = names}


## A day worked by `person` (HustlerSim._pay_crew, after their days count went up): every other day at
## a task grows its skill, and some days with the crew are worth a word.
static func day_worked(sim: HustlerSim, person: Dictionary) -> void:
	var skill: String = TASK_SKILLS.get(person.task, "")
	if skill != "" and not RivalMoves.benched(sim, person) and person.days % 2 == 0:
		person[skill] = _grown(person[skill], DAY_GROWTH)
	if person.days in MILESTONES:
		sim.events.append({ev = "crew_milestone", crew = person.id, name = person.name, days = person.days})


## For main._sim_view: role -> {id, name, skill (of the role), seed}, for the roles filled.
static func view(sim: HustlerSim) -> Dictionary:
	var out := {}
	var roles := crew(sim)
	for role: String in roles:
		var person: Dictionary = roles[role]
		out[role] = {id = person.id, name = person.name, skill = person[skill_of(role)], seed = person.seed}
	return out


static func _grown(skill: float, by: float) -> float:
	return minf(SKILL_CAP, snappedf(skill + by, 0.01)) if skill < SKILL_CAP else skill
