class_name CityWeapons
extends RefCounted
## Come Up's weapons over the engine's set (milestone 9.3): the built-ins renamed in English, and
## modern kinds that borrow a built-in's mesh, moves and sounds (`looks`) in a number-key slot (`group`).

## English names for the engine's built-ins (whose own names are Hradov's Czech).
const NAMES := {
	&"fists": "Fists", &"bat": "Baseball bat", &"knife": "Knife", &"crowbar": "Crowbar", &"pistol": "Pistol",
	&"sokol": "Heavy pistol", &"shotgun": "Sawn-off shotgun", &"vosa": "Machine pistol", &"samopal": "Assault rifle",
	&"bolt_rifle": "Hunting rifle", &"molotov": "Molotov", &"grenade": "Grenade",
}
## Slots: 0 melee, 1 pistols, 2 shotguns, 3 SMGs, 4 rifles.
const ADDED := {
	&"machete": {name = "Machete", kind = &"melee", damage = 40.0, cooldown = 0.7, reach = 1.4, looks = &"knife", group = 0},
	&"golf_club": {name = "Golf club", kind = &"melee", damage = 20.0, cooldown = 0.6, reach = 1.8, looks = &"bat", group = 0},
	# Six heavy rounds, slow to reload one by one.
	&"revolver": {name = "Revolver", kind = &"hitscan", damage = 45.0, cooldown = 0.5, mag = 6, reload = 2.4,
		range = 75.0, spread_move = 2.2, spread_aim = 0.4, pickup_ammo = 12, kick = 0.4, looks = &"sokol", group = 1},
	# Damage is per pellet: six shells, a pump between shots.
	&"pump_shotgun": {name = "Pump shotgun", kind = &"hitscan", damage = 13.0, cooldown = 0.8, mag = 6, reload = 3.2,
		range = 35.0, spread_move = 5.5, spread_aim = 3.5, pellets = 8, falloff_from = 6.0, falloff_to = 26.0,
		knock_down = 6.0, pickup_ammo = 12, kick = 0.6, two_handed = true, looks = &"shotgun", group = 2},
	&"compact_smg": {name = "Compact SMG", kind = &"hitscan", damage = 11.0, cooldown = 0.06, mag = 30, reload = 1.6,
		range = 45.0, spread_move = 3.5, spread_aim = 1.2, auto = true, climb = 0.5, climb_max = 6.0,
		climb_recover = 10.0, pickup_ammo = 60, kick = 0.12, looks = &"vosa", group = 3},
	# Steadier and further than the old army rifle, a little lighter per round.
	&"carbine": {name = "Carbine", kind = &"hitscan", damage = 22.0, cooldown = 0.09, mag = 30, reload = 1.9,
		range = 140.0, spread_move = 3.0, spread_aim = 0.35, auto = true, climb = 0.6, climb_max = 6.0,
		climb_recover = 9.0, pickup_ammo = 30, kick = 0.2, two_handed = true, looks = &"samopal", group = 4},
	&"hammer": {name = "Claw hammer", kind = &"melee", damage = 30.0, cooldown = 0.65, reach = 1.2, looks = &"crowbar", group = 0},
	# Both barrels close up put anyone down; two shells, then a long reload.
	&"double_barrel": {name = "Double-barrel", kind = &"hitscan", damage = 18.0, cooldown = 0.35, mag = 2, reload = 2.6,
		range = 30.0, spread_move = 6.0, spread_aim = 4.0, pellets = 9, falloff_from = 5.0, falloff_to = 22.0,
		knock_down = 5.0, pickup_ammo = 10, kick = 0.8, two_handed = true, looks = &"shotgun", group = 2},
	# One round kills from across the district, if it lands: steady only when aimed and still.
	&"sniper": {name = "Sniper rifle", kind = &"hitscan", damage = 95.0, cooldown = 1.4, mag = 5, reload = 3.0,
		range = 260.0, spread_move = 6.0, spread_aim = 0.05, pickup_ammo = 10, kick = 0.9, two_handed = true,
		looks = &"bolt_rifle", group = 4},
	# A belt of a hundred, heavy and wild on the move.
	&"lmg": {name = "Light machine gun", kind = &"hitscan", damage = 16.0, cooldown = 0.08, mag = 100, reload = 5.0,
		range = 110.0, spread_move = 5.0, spread_aim = 1.4, auto = true, climb = 0.4, climb_max = 5.0,
		climb_recover = 8.0, pickup_ammo = 100, kick = 0.25, two_handed = true, looks = &"samopal", group = 4},
}


## Registers the English names and every added weapon; false (after WeaponSpecs pushed why) if one is malformed.
static func register_all() -> bool:
	for id: StringName in NAMES:
		var spec := WeaponSpecs.get_spec(id)
		spec.name = NAMES[id]
		spec.erase("looks")
		spec.erase("group")
		if not WeaponSpecs.register(id, spec):
			return false
	for id: StringName in ADDED:
		if not WeaponSpecs.register(id, ADDED[id]):
			return false
	return true


static func name_of(id: StringName) -> String:
	return WeaponSpecs.get_spec(id).name
