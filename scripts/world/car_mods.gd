class_name CarMods
extends RefCounted
## A kept car's mods (Garage) made real on its Car, through what the engine's Car exposes: the
## per-car spec's engine force (CarDrive reads it), the wheels' grip, the damage model (an armoured
## one taking ArmouredDamage.SHARE of every hit) and the paint (CarBuilder.repaint). Applied on every
## player's copy of the car, so whoever drives it drives the tuned car. See docs/plans/8-engine-requests.md
## for the tuning hooks asked of the engine instead.

## Engine force by stage, 0 (stock) to 3.
const ENGINE_MULT: Array[float] = [1.0, 1.1, 1.2, 1.3]
## Grip of sport tyres, times the stock wheels' friction slip.
const TYRES_GRIP := 1.25


## Puts `mods` ({engine, armour, tyres, colour}, as Garage keeps them) on `car`. Cheap when nothing
## changed since the last call.
static func apply(car: Car, mods: Dictionary) -> void:
	var engine := clampi(int(mods.get("engine", 0)), 0, ENGINE_MULT.size() - 1)
	var armour: bool = mods.get("armour", false) == true
	var tyres: bool = mods.get("tyres", false) == true
	var colour := int(mods.get("colour", 0))
	var stamp := "%d|%s|%s|%d" % [engine, armour, tyres, colour]
	if car.get_meta("mods", "") == stamp:
		return
	car.set_meta("mods", stamp)
	var stock := CarSpecs.get_spec(car.kind)
	if not stock.is_empty() and stock.has("engine_force"):
		car.spec.engine_force = float(stock.engine_force) * ENGINE_MULT[engine]
	for wheel: VehicleWheel3D in car.wheels:
		wheel.wheel_friction_slip = CarBuilder.FRICTION_SLIP * (TYRES_GRIP if tyres else 1.0)
	_set_armour(car, armour)
	CarBuilder.repaint(car, colour if colour > 0 else int(car.get_meta("seed", 0)))


## Takes every mod off `car` again (it isn't a kept car any more).
static func reset(car: Car) -> void:
	if not car.has_meta("mods"):
		return
	apply(car, {})
	car.remove_meta("mods")


## Whether `car` wears armour plating now.
static func armoured(car: Car) -> bool:
	return car.damage is ArmouredDamage


static func _set_armour(car: Car, on: bool) -> void:
	if armoured(car) == on:
		return
	var health := car.damage.health
	var damage := CarDamage.new()
	if on:
		damage = ArmouredDamage.new()
	damage.health = health
	car.damage = damage


## Car damage behind armour plating: crashes and bullets cost SHARE of what they would.
class ArmouredDamage:
	extends CarDamage

	## Share of crash and bullet damage an armoured car takes.
	const SHARE := 0.6

	func impact(delta_v: float) -> void:
		if delta_v > THRESHOLD:
			health = maxf(health - (delta_v - THRESHOLD) * SCALE * SHARE, 0.0)

	func hit(amount: float) -> void:
		health = maxf(health - amount * SHARE, 0.0)
