class_name Businesses
extends RefCounted
## Legitimate businesses bought with clean cash at the property office (the Boss layer's money sink).
## Each washes `capacity` more dirty cash a night beside the car wash and pays `income` clean a day,
## so laundering grows into a ladder: wash, buy, wash more.

const LIST := {
	"laundromat": {name = "Laundromat", price = 6000, capacity = 1500, income = 150},
	"pizzeria": {name = "Pizzeria", price = 12000, capacity = 2500, income = 350},
	"taxi": {name = "Taxi firm", price = 20000, capacity = 4000, income = 600},
	"nightclub": {name = "Nightclub", price = 40000, capacity = 7000, income = 1200},
}


static func name_of(id: String) -> String:
	return LIST[id].name
