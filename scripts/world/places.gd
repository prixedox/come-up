class_name Places
extends RefCounted
## Where everything is in a world: the Hustler's addresses, the street slots cars park in, and the
## spots stolen cars are parked on after loading a save. Greybox and the district each fill one;
## Main reads only this.

## How close (m) a player must stand to a place's mark to use it.
const REACH := 4.0
## Stolen cars the garage floor holds for stripping or a new VIN.
const GARAGE_CARS := 2
## The kinds parked on the street, and how often each parks where nobody is better or worse off:
## mostly cheap cars, a few worth working up to. Neighbourhoods weight them their own way.
const STREET_KINDS: Array[StringName] = [&"beater", &"estate", &"sedan", &"van", &"suv", &"coupe", &"hatch",
	&"pickup", &"exec", &"sports", CarSpecs.BIKE, &"muscle", &"minivan", &"roadster", &"box_truck"]
## The greybox keeps its first six kinds, so its tests stay as they were.
const MIXED: Array[float] = [3, 3, 2, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0]

const CHOP_YARD := 14.0

var spawn := Vector3.ZERO
## The garage door's mark; the floor a car stands on to be worked "in the garage".
var garage := Vector3.ZERO
var garage_floor := Rect2()
var fence := Vector3.ZERO
var shark := Vector3.ZERO
var fixer := Vector3.ZERO
var motel := Vector3.ZERO
## Where a map with a hospital patches the player up after a death (ZERO: the motel), and where one with a
## police station lets them go after an arrest (ZERO: by the garage).
var hospital := Vector3.ZERO
var precinct := Vector3.ZERO
var dealer := Vector3.ZERO
## The car wash bought as a front: dirty cash handed in here comes out clean.
var front := Vector3.ZERO
## The pawn shop's back room, where the gun dealer sells.
var guns := Vector3.ZERO
## The rented flat: plants on the sills and a cook bench in the kitchen.
var flat := Vector3.ZERO
## The corner shop whose till can be held up; the clerk stands behind the counter here.
var store := Vector3.ZERO
## The jeweller's window on a smart street: cased, then smashed and grabbed.
var jewels := Vector3.ZERO
## The warehouse yard's gate, where the night shipment truck stands.
var warehouse := Vector3.ZERO
## The club's back door to the counting room, and where its manager parks at night.
var club := Vector3.ZERO
var club_car := Vector3.ZERO
## The bank's door on the avenue.
var bank := Vector3.ZERO
## The rivals' fronts (Empire.RIVALS ids -> where), shaken down at gunpoint, and City Hall, where officials are bought.
var fronts := {}
var city_hall := Vector3.ZERO
## The property office beside City Hall: businesses for clean cash.
var agent := Vector3.ZERO
## The art gallery's door downtown.
var gallery := Vector3.ZERO
## The export quay where Dorn's buyer takes his car of the day.
var export := Vector3.ZERO
## The payphone contracts come in on; only in the city (ZERO in the greybox).
var payphone := Vector3.ZERO
## Dorn's yard at the docks, where smuggled crates are picked up (milestone 16.5).
var dorn := Vector3.ZERO
## The chop shop's gate at the docks: a stolen car left in its yard (CHOP_YARD) is bought whole.
var chop := Vector3.ZERO
## The street-race organiser on the main road's north pavement (city only).
var race := Vector3.ZERO
## The mall's loading bay, behind its block.
var mall := Vector3.ZERO
## A car to be sold whole must stand within this of the dealer's mark.
var dealer_lot := 9.0
## Each district's dealing corner (Districts.LIST id -> where): crew dealing there stand at it (CrewBodies).
var corners := {}
## ExtraPlaces' entries where this world put them (id -> where), for activities added after the places above.
var extra := {}
## Package drops, taken in turn: the n-th job delivers to drops[n % drops.size()].
var drops: Array[Vector3] = []
## Where street cars park; a car taken from a slot is replaced in the same slot.
var slots: Array[Transform3D] = []
## Per slot, how often each of STREET_KINDS parks there.
var slot_mix: Array[PackedFloat32Array] = []
## Where cars stolen before a save are parked again on loading, in order.
var stolen_parking: Array[Transform3D] = []
## The printer against the garage's back wall, and the unmarked police car watching the garage.
var printer := Transform3D.IDENTITY
var unmarked := Transform3D.IDENTITY


func in_garage(at: Vector3) -> bool:
	return garage_floor.has_point(Vector2(at.x, at.z))


## Where ExtraPlaces entry `id` is in this world, or ZERO when it has none.
func extra_at(id: String) -> Vector3:
	return extra.get(id, Vector3.ZERO)


## Every address this world has a mark or a person at (fronts, drops and extras too), for keeping new
## places clear of them.
func points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for prop: Dictionary in get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.type == TYPE_VECTOR3:
			var at: Vector3 = get(prop.name)
			if at != Vector3.ZERO:
				out.append(at)
	for at: Vector3 in fronts.values():
		out.append(at)
	out.append_array(drops)
	for at: Vector3 in corners.values():
		out.append(at)
	for at: Vector3 in extra.values():
		out.append(at)
	return out


## Where the player comes to after a death.
func patched_up_at() -> Vector3:
	return hospital if hospital != Vector3.ZERO else motel


## Where the police let the player go after an arrest.
func let_go_at() -> Vector3:
	return precinct if precinct != Vector3.ZERO else spawn
