class_name HustlerState
extends RefCounted
## Everything a save must hold for the Hustler layer. Plain data: no nodes.

const VERSION := 1

var version := VERSION
var minute := 0
## RandomNumberGenerator.state, so a loaded save keeps rolling the same numbers.
var rng_state := 0

var dirty_cash := 0

var debt_balance := 0
var debt_paid_this_week := 0
var missed_payments := 0

var has_motel_room := true
var has_garage := false

var lockpick_level := 1
var has_hacking_tool := false
## HustlerConfig.CarTier values, oldest first.
var stolen_cars: Array[int] = []
var parts_value := 0

var has_printer := false
## {ready_at_minute: int, quality: float} while a batch prints, else empty.
var batch := {}
## {face_value: int, quality: float}, quality 0..1.
var fake_cash: Array[Dictionary] = []


func day() -> int:
	return minute / HustlerConfig.MINUTES_PER_DAY
