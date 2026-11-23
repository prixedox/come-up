class_name HustlerConfig
extends RefCounted
## Tunable numbers for the Hustler layer, first pass from docs/ECONOMY.md.
## Durations are in-game minutes, money whole dollars.

enum CarTier { JUNKER, MID, PREMIUM }

const MINUTES_PER_DAY := 24 * 60
const DAYS_PER_WEEK := 7
## 1 in-game day = 24 real minutes, so one real minute is one in-game hour.
const GAME_MINUTES_PER_REAL_MINUTE := 60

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
var fence_payout_percent := 60
var haggle_range_percent := 15

var printer_price := 1200
var print_batch_supplies_cost := 100
var print_batch_face_value := 1000
var print_batch_minutes := real_minutes(20)
var fake_cash_min_price_percent := 20
var fake_cash_max_price_percent := 45


static func real_minutes(minutes: int) -> int:
	return minutes * GAME_MINUTES_PER_REAL_MINUTE
