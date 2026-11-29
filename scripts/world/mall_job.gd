class_name MallJob
extends Node
## The mall's electronics stock, out through its loading bay at night (milestone 11). Prep "alarm_code":
## bought from the night guard at the bay by day. Prep "box_van": a stolen van left at the bay. Finale:
## F at the bay by night with the van there starts the clock (the silent alarm reaches the police in
## CLOCK_S); each F loads a pallet of boxes, one per LOAD_S, until all PALLETS are in, the clock runs out
## or the player leaves. The take is the share loaded.

const PALLETS := 8
const LOAD_S := 1.5
const CLOCK_S := 50.0
## The van counts as at the bay this near it.
const VAN_REACH := 14.0

var main: Main
## Seconds left before the police arrive, or -1 when no job is on.
var clock_s := -1.0
var loaded := 0
var _since_load := 0.0
## The van prep asked for once, not every frame till the host's answer comes back.
var _van_asked := false


func setup(game: Main) -> void:
	main = game
	name = "MallJob"


func at_bay() -> bool:
	return Main._flat(main.player.global_position, main.places.mall) <= Places.REACH


func loading() -> bool:
	return clock_s >= 0.0


## A stolen van, empty, standing at the bay.
func van_at_bay() -> Car:
	for car: Car in main.cars.get_children():
		if car.kind == &"van" and car.has_meta("stolen") and car != main.seat.car \
				and Main._flat(car.global_position, main.places.mall) <= VAN_REACH:
			return car
	return null


func act() -> void:
	if loading():
		_load()
		return
	var next: String = main.view.get("heist_next", {}).get("mall", "")
	if next == "alarm_code":
		if ShipmentJob.is_night(main.view.minute):
			main._say("The night guard won't sell you anything with the shutters down. Come by day.")
		else:
			Net.request_op({op = "heist_prep", heist = "mall", prep = "alarm_code"})
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("mall", "")
	if blocker != "":
		main._say(blocker)
		return
	if not ShipmentJob.is_night(main.view.minute):
		main._say("The mall's open: half the suburbs is in there. Come back after %02d:00." % (ShipmentJob.NIGHT_FROM / 60))
		return
	if van_at_bay() == null:
		main._say("Nothing to load into: bring a stolen van to the bay.")
		return
	clock_s = CLOCK_S
	loaded = 0
	_since_load = LOAD_S
	main._say("Code in, shutter up. Load the van (F, F, F): the silent alarm reaches the police in %d s." % roundi(CLOCK_S))
	_load()


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.view.is_empty():
		return
	if loading():
		clock_s -= delta
		_since_load += delta
		if clock_s <= 0.0:
			Sfx.at(CrimeSounds.ALARM, main.player.global_position)
		if clock_s <= 0.0 and main.wanted != null:
			main.wanted.report(Wanted.Crime.ASSAULT)
		if not at_bay() or clock_s <= 0.0:
			_finish()
		return
	if main.view.get("heist_next", {}).get("mall", "") != "box_van":
		_van_asked = false
	elif not _van_asked and van_at_bay() != null:
		_van_asked = true
		Net.request_op({op = "heist_prep", heist = "mall", prep = "box_van"})


func _load() -> void:
	if _since_load < LOAD_S or loaded >= PALLETS:
		return
	_since_load = 0.0
	loaded += 1
	if loaded >= PALLETS:
		_finish()


func _finish() -> void:
	clock_s = -1.0
	if loaded == 0:
		main._say("You drove off with an empty van.")
		return
	Net.request_op({op = "heist_finish", heist = "mall", clean = float(loaded) / PALLETS})


func prompt() -> String:
	if loading():
		return "F  Load the next pallet (%d/%d)   %d s" % [loaded, PALLETS, ceili(clock_s)]
	if main.view.get("heist_next", {}).get("mall", "") == "alarm_code":
		return "F  Buy the alarm code from the night guard ($%d, by day)" % Heists.PREPS.alarm_code.price
	return "F  Load the mall's stock into the van (night)" if main.view.get("heist_blockers", {}).get("mall", "") == "" \
		else "The mall's loading bay (Tab: what the job needs)"
