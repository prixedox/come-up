class_name ShipmentJob
extends Node
## The warehouse shipment (milestone 11.5). Prep "inside_info": F at the warehouse by day buys the
## night schedule. Then, at night, a loaded truck stands locked in the yard: pick its lock, drive it
## to the garage and leave it there. The take is cut by how much the truck was knocked about.
## Taking it sets off the yard's alarm (a star).

const TRUCK := "ShipmentTruck"
const NIGHT_FROM := 20 * 60
const NIGHT_TO := 5 * 60
## The host looks for a truck to put in the yard this often.
const CHECK_S := 5.0

var main: Main
var _check_s := 0.0


func setup(game: Main) -> void:
	main = game
	name = "ShipmentJob"


func truck() -> Car:
	return main.cars.get_node_or_null(TRUCK) as Car


static func is_night(minute: int) -> bool:
	var m := minute % HustlerConfig.MINUTES_PER_DAY
	return m >= NIGHT_FROM or m < NIGHT_TO


func at_warehouse() -> bool:
	return Main._flat(main.player.global_position, main.places.warehouse) <= Places.REACH


## F at the warehouse: buy the schedule by day; say what's on otherwise.
func act() -> void:
	var next: String = main.view.get("heist_next", {}).get("shipment", "")
	if next == "inside_info":
		if is_night(main.view.minute):
			main._say("Nobody's loading at this hour. Come back by day.")
		else:
			Net.request_op({op = "heist_prep", heist = "shipment", prep = "inside_info"})
		return
	var blocker: String = main.view.get("heist_blockers", {}).get("shipment", "")
	if blocker != "":
		main._say(blocker)
	elif not is_night(main.view.minute):
		main._say("The truck's loaded after 20:00. Come back then, pick its lock and drive it to your garage.")
	else:
		main._say("The truck's in the yard: pick its lock (E) and drive it to your garage.")


func prompt() -> String:
	return "F  Buy the night schedule ($%d)" % Heists.PREPS.inside_info.price \
		if main.view.get("heist_next", {}).get("shipment", "") == "inside_info" else "F  Ask about the shipment"


func _physics_process(delta: float) -> void:
	if main == null or main.sim == null or not Net.is_host_or_offline():
		return
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	var t := truck()
	if t == null:
		if main.sim.heist_blocker("shipment") == "" and is_night(main.sim.state.minute):
			spawn()
	elif t.has_meta("stolen") and not t.occupied and Main._flat(t.global_position, main.places.garage) <= Main.GETAWAY_REACH:
		Net.request_op({op = "heist_finish", heist = "shipment", clean = clampf(t.damage.health / 100.0, 0.2, 1.0)})


## Host: the loaded truck beside the gate, along the warehouse front.
func spawn() -> void:
	main._emit({ev = "spawn", name = TRUCK, kind = &"van", seed = 4040, slot = -1, stolen = false, sim_id = -1, parts_off = 0,
		hacked = false, revinned = false, shipment = true,
		xform = Transform3D(Basis.IDENTITY, main.places.warehouse + Vector3(1.5, WorldBuilder.PARKED_DROP, 9))})
