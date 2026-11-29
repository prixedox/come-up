class_name Jobs
extends RefCounted
## The fixer's jobs, in the order he gives them. The first ones teach one verb each; the last is a
## package run he hands out again and again. `goal` is the request that completes the job (an op
## name from HustlerOps.OPS), or "stripped" for a car stripped to the shell; a "deliver" job
## starts a clock of `minutes` in-game minutes.
## `done_if` names a HustlerState flag that already meets the goal, so the job pays when taken.
## `once_a_day`: offered at most once per in-game day, so a quick, safe run can't out-earn the rackets.

const LIST: Array[Dictionary] = [
	{title = "First wheels", goal = "steal", pay = 100,
		brief = "Take a car off the street. A beater or an estate; the rest are beyond you for now."},
	{title = "Take it apart", goal = "stripped", pay = 100,
		brief = "Strip the car you took. In the alley you lose parts; a garage keeps them all."},
	{title = "Meet the fence", goal = "sell", pay = 100,
		brief = "Sell the parts at the fence. He pays cash and asks nothing."},
	{title = "A package", goal = "deliver", pay = 200, minutes = 240,
		brief = "Take this package to the drop. Don't open it, don't be late."},
	{title = "Your own place", goal = "rent_garage", pay = 150, done_if = "has_garage",
		brief = "Rent the garage. Full value on every car, and I'll cover the first day."},
	{title = "Funny money", goal = "print", pay = 200,
		brief = "Buy a printer for the garage and run a batch. It prints while you work."},
	{title = "Package run", goal = "deliver", pay = 150, minutes = 240, once_a_day = true,
		brief = "Another package for the drop. Same rules."},
]
