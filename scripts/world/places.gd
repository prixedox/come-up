class_name Places
extends RefCounted
## Where everything is in a world: the Hustler's addresses, the street slots cars park in, and the
## spots stolen cars are parked on after loading a save. Greybox and the district each fill one;
## Main reads only this.

## How close (m) a player must stand to a place's mark to use it.
const REACH := 4.0
## Stolen cars the garage floor holds for stripping or a new VIN.
const GARAGE_CARS := 2

var spawn := Vector3.ZERO
## The garage door's mark; the floor a car stands on to be worked "in the garage".
var garage := Vector3.ZERO
var garage_floor := Rect2()
var fence := Vector3.ZERO
var shark := Vector3.ZERO
var fixer := Vector3.ZERO
var motel := Vector3.ZERO
var dealer := Vector3.ZERO
## A car to be sold whole must stand within this of the dealer's mark.
var dealer_lot := 9.0
## Package drops, taken in turn: the n-th job delivers to drops[n % drops.size()].
var drops: Array[Vector3] = []
## Where street cars park; a car taken from a slot is replaced in the same slot.
var slots: Array[Transform3D] = []
## Where cars stolen before a save are parked again on loading, in order.
var stolen_parking: Array[Transform3D] = []
## The printer against the garage's back wall, and the unmarked police car watching the garage.
var printer := Transform3D.IDENTITY
var unmarked := Transform3D.IDENTITY


func in_garage(at: Vector3) -> bool:
	return garage_floor.has_point(Vector2(at.x, at.z))
