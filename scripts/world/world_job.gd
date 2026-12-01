class_name WorldJob
extends Node
## One activity in the world (a heist's finale, a racket's round, a side gig): the base every *_job.gd
## that registers with Main.register_job extends. Main asks its registered jobs, in registration order,
## before its own places: where the player stands (spot), what F, G and the HUD prompt do there, whether
## the job is mid-run (busy), what it adds to the phone, and how its events read. A job overrides only
## what it needs; every default does nothing.
##
## Spot ids are the job's own: Main turns them into "job:<index>:<id>" for its _spot and hands the bare id
## back to act, second and prompt.

var main: Main


## Called once by Main.register_job, after the job is in the tree.
func setup(game: Main) -> void:
	main = game


## The job's own spot id for a player standing at `at`, or "" when the job has nothing there.
func spot(_at: Vector3) -> String:
	return ""


## F at spot `_spot_id`.
func act(_spot_id := "") -> void:
	pass


## G at spot `_spot_id`: true when the job used the key, false to leave it to Main's own G.
func second(_spot_id := "") -> bool:
	return false


## H at spot `_spot_id`: true when the job used the key, false to leave it to Main's own H.
func third(_spot_id := "") -> bool:
	return false


## The HUD's key line at spot `_spot_id`.
func prompt(_spot_id := "") -> String:
	return ""


## Mid-job (a clock running, loot in hand): counts as tense, like a holdup or a chase.
func busy() -> bool:
	return false


## Lines the phone's job list adds for this job, from the HUD's view.
func phone_lines(_view: Dictionary) -> Array[String]:
	return []


## Lines the HUD's status column adds for this job, from the HUD's view.
func status_lines(_view: Dictionary) -> Array[String]:
	return []


## The message for simulation event `_e` (host, Main._show_sim_events), or "" when the event isn't ours.
func event_text(_e: Dictionary) -> String:
	return ""


## A replicated event Main.apply_event doesn't know (sent with Main._emit): true when the job handled it.
func on_net_event(_e: Dictionary) -> bool:
	return false


## Host: a player's request (Net.request_op) before Main and HustlerOps see it: true when the job
## answered it, false to pass it on (a job may only watch one, a "shot" say, and still pass it on).
func host_op(_op: Dictionary, _peer: int) -> bool:
	return false


## True when `at` is within Places.REACH of `place` on the ground, the reach of every mark.
static func near(at: Vector3, place: Vector3) -> bool:
	return place != Vector3.ZERO and Main._flat(at, place) <= Places.REACH
