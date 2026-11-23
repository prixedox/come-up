class_name HustlerConfig
extends RefCounted
## Tunable numbers for the Hustler layer, first pass from docs/ECONOMY.md.
## Durations are in-game minutes, money whole dollars.

enum CarTier { JUNKER, MID, PREMIUM }

const MINUTES_PER_DAY := 24 * 60
const DAYS_PER_WEEK := 7
## 1 in-game day = 24 real minutes, so one real minute is one in-game hour.
const GAME_MINUTES_PER_REAL_MINUTE := 60

## A new game starts at 08:00 on day 1.
var start_minute := 8 * 60
## Sleeping at the motel: allowed from evening until early morning, and wakes at morning.
var sleep_from_hour := 20
var sleep_until_hour := 5
var wake_hour := 7
var starting_dirty_cash := 200
var starting_debt := 5000
var weekly_installment := 1000
var missed_payment_penalty_percent := 20
var motel_rent_per_day := 40
var garage_rent_per_day := 150
var starting_lockpick_level := 1
## Lockpick level -> cars stolen in total to reach it. ECONOMY.md left the unlock open;
## practice on junkers makes mid cars reachable on day 1, which the day-10 debt target needs.
var thefts_for_lockpick := {2: 5, 3: 15}

## CarTier -> {min_part_value, max_part_value, lockpick_level, needs_hacking_tool}
var car_tiers := {
	CarTier.JUNKER: {min_part_value = 250, max_part_value = 400, lockpick_level = 1, needs_hacking_tool = false},
	CarTier.MID: {min_part_value = 600, max_part_value = 900, lockpick_level = 2, needs_hacking_tool = false},
	CarTier.PREMIUM: {min_part_value = 1500, max_part_value = 2500, lockpick_level = 3, needs_hacking_tool = true},
}

## Assumption: ECONOMY.md says "fewer parts" in the alley but gives no number.
var alley_strip_yield_percent := 60
## What a car is stripped of, in order, and each part's percent of the car's part value.
var strip_parts: Array[Dictionary] = [
	{name = "wheels", share = 25}, {name = "doors", share = 20}, {name = "lights and trim", share = 15},
	{name = "seats", share = 10}, {name = "engine", share = 30},
]
## One part in the garage; five make the ~3 real minutes ECONOMY.md gives a strip.
var strip_part_minutes := 36
## The alley has no lift or tools: each part takes this much longer.
var alley_strip_time_percent := 200
## A new VIN on an untouched car, in the garage; then a dealer buys it whole for this share of its
## part value. First pass: about the same per hour as stripping (ECONOMY.md).
var revin_minutes := 8 * GAME_MINUTES_PER_REAL_MINUTE
var dealer_percent := 80
var fence_payout_percent := 60
var haggle_range_percent := 15
## Haggling at the fence: he opens at haggle -1 and each push moves it up an equal step to +1.
## Chance (percent) he walks off instead, by push; then he won't deal for fence_sulk_minutes.
var haggle_walk_percent: Array[int] = [15, 35, 60]
var fence_sulk_minutes := 60

## The fixer sells a hacking tool (premium cars' locks) once he knows you: after this many jobs.
var hacking_tool_price := 2000
var hacking_tool_after_jobs := 3
var printer_price := 1200
var print_batch_supplies_cost := 100
var print_batch_face_value := 1000
var print_batch_minutes := real_minutes(20)
var fake_cash_min_price_percent := 20
var fake_cash_max_price_percent := 45


static func real_minutes(minutes: int) -> int:
	return minutes * GAME_MINUTES_PER_REAL_MINUTE
