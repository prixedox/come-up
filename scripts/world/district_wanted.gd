class_name DistrictWanted
extends Wanted
## The engine's wanted stars, fading by part of town: where the police are thick on the ground
## (Districts.LIST police, downtown 1.4) a star takes that many times longer to lose, and where they
## are thin (the docks, 0.6) it goes quicker.

## The part of town the player stands in (a Districts.LIST id); Old Town when unset.
var where := Callable()


func tick(dt: float, seen: bool, searching := true) -> void:
	super.tick(dt / police(), seen, searching)


## The police factor where the player stands.
func police() -> float:
	var id: Variant = where.call() if where.is_valid() else "old_town"
	return float(Districts.LIST.get(id, Districts.LIST.old_town).police)
