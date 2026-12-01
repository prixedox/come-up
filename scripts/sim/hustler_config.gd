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
## The docks' chop shop buys a stolen car whole, VIN and all, for this share of its parts value.
var chop_percent := 45
var heat_chop := 2
## Exports: Dorn's buyer wants one kind of car a day, whole, at the export quay, and pays export_percent
## of its parts' value (twice and a half what stripping brings) for export_heat.
var export_percent := 250
var export_heat := 3
var fence_payout_percent := 60
var haggle_range_percent := 15
## Haggling at the fence: he opens at haggle -1 and each push moves it up an equal step to +1.
## Chance (percent) he walks off instead, by push; then he won't deal for fence_sulk_minutes.
var haggle_walk_percent: Array[int] = [15, 35, 60]
var fence_sulk_minutes := 60

## Heat: how much the police want this district, 0..100 (milestone 3). What each act adds:
var heat_per_theft := {CarTier.JUNKER: 2, CarTier.MID: 4, CarTier.PREMIUM: 8}
## Per part stripped outside the garage, in the open.
var heat_alley_part := 2
## A whole car sold to the dealer can be traced back.
var heat_whole_car_sale := 3
## Per batch of fake cash sold, at quality 0; better fakes draw less (× (1 - quality)).
var heat_fake_batch := 6
## Where no townspeople can look (the greybox, balance runs) a theft is seen at this chance; in the
## district the townspeople decide. A seen theft adds witness_extra_percent more heat.
var witness_percent := 20
var witness_extra_percent := 100
## Daily decay of heat, and on a day without any crime (lying low).
var heat_decay_percent := 10
var heat_lie_low_percent := 30
## Heat at which the investigation reaches rumour, surveillance, informant, raid; it eases a step
## once heat drops this far below that step's threshold.
var investigation_at: Array[int] = [25, 50, 75, 100]
var investigation_ease := 10
## A raid seals the garage for this long and leaves the heat here.
var raid_garage_days := 2
var heat_after_raid := 50
## Crew (Operator layer): the fixer offers this many people each week once the Hustler layer is won;
## hiring one costs the signing fee, then the wage every day.
var crew_candidates := 3
var crew_signing_fee := 300
var crew_wage := 100
## A worker does a job at this share of the player's pace, scaled by skill from half (no skill)
## to all of it (full skill): ~47% for an average worker, under 60% for the best (ECONOMY.md), so
## the player doing it personally always earns more.
var worker_pace := 0.6
## How long the player takes for one theft, which a worker's pace is measured against.
var player_steal_minutes := real_minutes(4)
## The print quality a worker gets out of the printer: from this at no skill to this plus the span.
var worker_print_quality := 0.3
var worker_print_quality_span := 0.4
## A worker not paid at midnight loses this much loyalty.
var unpaid_loyalty := 0.1
## A worker seen stealing is arrested this often (percent at no nerve; full nerve halves it, each past
## arrest adds caught_per_record). Bail costs bail_price within bail_hours, or they talk: talk_heat.
var caught_percent := 40
var caught_per_record := 5
var bail_price := 400
var bail_hours := 24
var talk_heat := 20
## Each night a greedy, disloyal worker may skim: greed × (1 - loyalty) × skim_percent percent of
## the time, taking skim_share percent of the parts in hand or the dirty cash.
var skim_percent := 30
var skim_share := 10
## Never more than this a night: pocket money, not the bank.
var skim_max := 300
## After this many days a worker asks for a raise of raise_amount; not given by the next night,
## loyalty drops by refused_loyalty. A worker at no loyalty walks.
var raise_after_days := 7
var raise_amount := 50
var refused_loyalty := 0.15
## The car wash as a front: bought with dirty cash at a premium, it washes up to front_capacity of
## dirty money a day into clean, keeping front_fee_percent. Available once the Hustler layer is won.
var front_price := 5000
var front_capacity := 1500
var front_fee_percent := 15
## A second worker needs a legitimate-looking business behind them: bought with clean money.
var crew_slot_price := 2500
var max_crew_slots := 4
## Heist crew (milestone 11.8): each worker told to come on the next heist takes heist_cut_percent of
## the take, and adds up to heist_bonus_percent to it (by drive and nerve: a sharp driver gets more
## of it away) and takes heist_heat_off_percent of its heat with steady nerve.
var heist_cut_percent := 10
## Smuggling (16.5): a crate from Dorn's yard pays contraband_min..max at one of contraband_drops drops
## within contraband_minutes; with heat at contraband_stop_heat or more, contraband_stop_percent of runs are
## stopped and seized.
var contraband_drops := 3
var contraband_minutes := 180
var contraband_min := 400
var contraband_max := 1000
var contraband_heat := 4
var contraband_stop_heat := 60
var contraband_stop_percent := 25
## In a world with streets (Main sets it) the police tail a crate taken at contraband_stop_heat or more
## instead of the hidden roll: lose the tail before the drop or the crate is seized there. Off for
## headless and balance runs, which keep the roll.
var tail_in_world := false
## A truckload: a stolen van loaded at Dorn's yard pays truck_min..max at the drop within truck_minutes,
## for truck_heat; it's seized as a crate is.
var truck_min := 1200
var truck_max := 2200
var truck_minutes := 240
var truck_heat := 10
## Contracts (hits): taken at the payphone once the shark's paid; the target is somewhere in a part of
## town until contract_minutes are up, and pays contract_min..max for contract_heat.
var contract_min := 1000
var contract_max := 2400
var contract_minutes := 300
var contract_heat := 12
var heist_bonus_percent := 25
var heist_heat_off_percent := 20
## The gun dealer's prices (dirty cash) by WeaponSpecs id, in the order he shows them, and a box
## of rounds for a gun or a few more of a thrown weapon (its pickup_ammo).
var weapon_prices := {
	"bat": 80, "knife": 150, "crowbar": 120, "pistol": 1200, "sokol": 1800, "shotgun": 2500,
	"vosa": 4000, "samopal": 7000, "bolt_rifle": 5000, "molotov": 300, "grenade": 600,
	"golf_club": 100, "machete": 250, "revolver": 2200, "pump_shotgun": 4500, "compact_smg": 5500, "carbine": 9000,
	"hammer": 90, "double_barrel": 3000, "sniper": 12000, "lmg": 15000,
}
var ammo_price := 100
## A bulletproof vest from the gun dealer: a full Health.MAX_ARMOUR for the player who buys it.
var armour_price := 400
## A street race's stake, dirty cash; a win pays it back twice over.
var race_stake := 500
## Burglary: a house by night pays burglary_min..max; burglary_wake_percent of them wake someone, who
## calls it in (burglary_heat, and the police are told).
var burglary_min := 150
var burglary_max := 650
var burglary_wake_percent := 25
var burglary_heat := 6
## The night burglaries happen in, minutes of the day: from burglary_from to burglary_until.
var burglary_from := 22 * 60
var burglary_until := 5 * 60
## The drug racket (milestone 10): a flat rented by the day holds grow_slots plants and the cook
## bench. A plant costs seed_price, grows for grow_minutes and needs water every water_minutes;
## each minute dry costs it drought_per_minute of its quality.
var flat_rent_per_day := 120
var grow_slots := 6
var seed_price := 30
var grow_minutes := real_minutes(30)
var water_minutes := real_minutes(8)
var drought_per_minute := 0.002
## A corner dealer (crew task "deal") sells a unit every deal_minutes at the player's pace (scaled
## like any worker's) and keeps dealer_cut_percent of it; robbed_percent of the time someone takes
## what they carry (robbed_units).
var deal_minutes := real_minutes(1)
var dealer_cut_percent := 20
var robbed_percent := 3
var robbed_units := 4
## From this heat on, a buyer may be an undercover cop, undercover_percent of the deals.
var undercover_heat := 25
var undercover_percent := 8
## A hand-to-hand sale draws its heat only this often: one deal on a corner is nothing, a corner busy
## all night is. Without it heat's daily decay held a dealer to a few units a day (ECONOMY.md).
var drug_heat_percent := 25
## Sold to an undercover cop: the fine is the bust's, at most this many times the deal's worth.
var undercover_fine_deals := 3
## Killed: the hospital bill is this share of the dirty cash.
var hospital_percent := 20
## From this heat on, a theft someone saw brings the police after the thief (a chase).
var chase_heat := 50
## Caught by the police: they keep this share of the dirty cash (at most busted_fine_max) and the car,
## and the heat rises. The cap keeps one bust from wiping out a late game's savings.
var busted_fine_percent := 30
var busted_fine_max := 1000
var heat_busted := 10
## A bribe (through the shark's cop) takes this much heat off, at most once a day, for a price that
## rises with the heat.
var bribe_heat := 20
var bribe_base := 200
var bribe_per_heat := 10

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
