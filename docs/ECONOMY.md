# Economy — Hustler layer, first pass

All numbers are starting assumptions to be tested in the prototype, not balance.

## Time

- 1 in-game day = 24 real minutes.
- Target: Hustler layer lasts ~4–5 real hours (~10–12 in-game days).

## Starting state

- Cash: $200 dirty, $0 clean.
- Debt to a loan shark: $5,000. Weekly installment $1,000 (every 7 in-game days ≈ 2.8 h).
  Missed payment → escalating consequences (beating, car taken, debt +20%).
- Lives in a motel: $40/day.

## Chop shop (manual)

One run ≈ 10 real minutes: find and steal (~4 min), strip in garage (~3 min), sell to a fence (~3 min).

| Car tier | Part value | Requirement | Heat per theft |
|---|---|---|---|
| Junker | $250–400 | none | low |
| Mid | $600–900 | lockpick lvl 2 | medium |
| Premium | $1,500–2,500 | lockpick lvl 3 + hacking tool | high |

- Fence pays 60% of part value; haggling ±15%.
- Junker run ≈ $190 → ~$1,100/h. Mid ≈ $450 → ~$2,700/h.
- Lockpicking is learned by doing: level 2 after 5 thefts, level 3 after 15 (`thefts_for_lockpick`).
- Before the garage, stripping happens in an alley: slower, fewer parts, more heat.

## Garage

- Rent: $150/day. Unlocks full stripping, storage for 2 cars, and is the first base.
- Expected unlock: ~1 h in.

## Counterfeit (semi-passive)

- Printer: $1,200 (dirty). Was $2,500: it cost ~9 in-game days of junker profit and saving for it
  caused a missed installment. Paper + ink per batch: $100.
- Batch: 20 real minutes, produces $1,000 face value.
- Sells at 20–45% of face value depending on quality (paper, drying, aging done by hand) → $200–450 per batch.
- It runs while the player steals cars: the first taste of income that doesn't need the player there.

## First worker (bridge to Operator)

- Cost: $100/day + a cut.
- Does about 60% of the player's rate on a task, with small risk events (gets caught, steals).
- The player doing the same job personally always earns more. This is the "promote, don't replace" rule in numbers.

## Checks for the prototype

- Debt payable by day ~10 with normal play, tight but doable.
- The garage should pay for itself within one in-game day.
- The printer should pay for itself within ~2 real hours.
- If any loop is dominant (always the best choice), rebalance before adding content.

## Simulation results (2026-11-22)

`godot --headless -s tools/balance.gd` plays scripted normal play (back-to-back chop-shop runs,
garage after ~1 h, spare cash above $300 goes to the debt, haggle 0, 50 seeds) and checks the targets above.
Assumption added: stripping in the alley yields 60% of the parts.

| Check | Result |
|---|---|
| Income/h: junker alley / junker garage / mid / premium | $707 / $1,182 / $2,738 / $7,180 |
| Garage pays for itself in 1 day | PASS: +$190/day vs $150 rent |
| Printer pays back in ~2 h | FAIL: 2.7 h at best quality, 4.0 h at mid, 8.3 h at worst |
| Debt paid by day ~10, junkers only | FAIL: day ~19.6 (net ~$280/day after rent) |
| Debt, junkers + printer | FAIL: saving $2,500 for the printer causes a missed installment |
| Debt, mid cars from the start | PASS: day ~6.7 |

Open design questions before rebalancing:

- **How does the player reach lockpick level 2?** The day-10 target only works with mid cars, and nothing defines the unlock.
- **The printer is a trap in the Hustler layer.** It costs ~9 in-game days of junker profit and pays back slower than the target.
  Options: cheaper printer (~$1,200), better fake-cash prices, or move it later.
- Premium cars earn ~2.6× mid; check they don't become the dominant loop once heat exists.

### Second pass (2026-11-23)

Lockpick level 2 after 5 thefts, printer $1,200. Normal play now steals junkers until lockpicking reaches mid cars.

| Check | Result |
|---|---|
| Printer pays back in ~2 h | PASS at quality 0.5 (2.0 h) and 1.0 (1.3 h); FAIL at 0.0 (4.0 h) |
| Debt paid by day ~10, cars only | PASS: median day 7.9 |
| Debt, cars + printer | PASS: median day 7.9, no missed installments |

Open: should the worst-quality print run pay back in ~2 h too, or is the slow payback the price of skipping the
hand work? The check still counts it as a failure.

## The fixer (2026-11-23)

The fixer's jobs (`scripts/sim/jobs.gd`) teach one verb each and pay a little: steal $100, strip $100,
sell $100, a package $200, rent the garage $150 (the first day's rent back), print a batch $200,
$850 in all. After that he offers one package run a day at $150; a run takes ~3 real minutes, so it
is worth ~$375 per real hour at most, a side income below junker runs (~$1,185/h).

| Check | Result |
|---|---|
| Package runs below junker runs per hour | PASS: $375 vs $1,185 |
| Debt, cars only (with the fixer) | PASS: median day 7.2 (was 7.9 without him) |
| Debt, cars + printer q 0.5 (with the fixer) | PASS: median day 7.7 |

Paying off by day ~7 with back-to-back runs is faster than the day-10 target; scripted play never
idles, so the playtest (milestone 6) decides whether to tighten it.

## Stripping part by part (2026-11-23)

A car comes apart in five parts, in order: wheels 25%, doors 20%, lights and trim 15%, seats 10%,
engine 30% of its part value (rolled when it's stolen). In the rented garage, with the car on its
floor, each part takes 36 real seconds (3 minutes a car) at full value; anywhere else (the alley)
each takes twice as long and pays 60%. Walking away stops the part being worked; parts already off
stay paid.

| Check | Result |
|---|---|
| Junker, alley / garage per real hour | $538 / $1,178 (alley was $709 when it was as fast) |
| Garage pays for itself in a day | PASS: +$254/day vs $150 rent |
| Debt, cars only | PASS: median day 7.8 |

## Haggling (2026-11-23)

The fence opens at the bottom of the haggle range (60% less 15%). Each push (G) raises it a third of
the way to the top (+15%), but he may walk off instead: 15%, 35%, then 60%. A walk-off loses the
offer and he won't deal for an in-game hour. Expected price as a share of the fair 60%, by pushes:
0: 0.850, 1: 0.935, 2: 0.961, 3: 0.916. Two pushes is best on average; pushing to the top is a
gamble that loses on average. The balance report still assumes the middle (haggle 0).

## Print minigame (2026-11-23)

A batch's quality comes from three hand-done steps, each scored 0..1: paper (pick the 75% cotton,
25% linen stock out of three), drying (stop a sweeping marker in a zone) and aging (rub the bills
until the wear sits in a band). Quality = 0.3 + 0.7 × the average, so the floor is 0.3 (decided
2026-11-23). At the floor the printer pays back in 2.3 real hours, accepted; at 0.5 in 2.0 h; at
1.0 in 1.3 h.

## The shark's escalation (2026-11-23)

A missed installment still adds 20% to the debt. Then his men come, harder each time: first they take
the cash in hand (it doesn't count against the debt), from the second miss also the newest stolen car,
from the third also the printer. There is no game over: the debt can always still be paid (decided
2026-11-23; revisit after the playtest). He sends a reminder one in-game day before he collects.
Normal play in the balance report never misses a payment.

## Days and the motel (2026-11-23)

A new game starts at 08:00 on day 1, so the first rent falls due after 16 hours, not 24. The motel
room ($40 a night) lets the players sleep from 20:00 until 05:00; they wake at 07:00 and the time
in between runs on (rent, the shark, the printer). In co-op everyone has to be at the motel.
A room lost to unpaid rent can be rented again. Debt with cars only: median day 7.8, unchanged.

## Hacking tool (2026-11-23)

The fixer sells the hacking tool for $2,000 once you've done three of his jobs. A premium car's lock
then takes 8 seconds by the car to hack (F) before it can be taken (E); lockpick level 3 is still
needed. In the balance report's normal play the tool rarely arrives before the debt is paid (median
day 8.1 either way): premium cars are money for after the shark, as intended.

## Re-VIN and the dealer (2026-11-23)

First-pass numbers, as ECONOMY.md had none: an untouched stolen car on the rented garage's floor gets a
new VIN in 8 real minutes (R by the car); the dealer then buys it whole for 80% of its part value.
Junkers: $1,128 per real hour that way vs $1,178 stripping, a different way to earn rather than a
better one; heat (milestone 3) is meant to set them apart (a whole car is easier to trace). The
garage floor holds two stolen cars for stripping or a new VIN.

The balance report measured time from minute 0 while games now start at 08:00; it now measures from
the start, which put junker stripping back at $1,178/h.

## Heat v1 (2026-11-23)

Heat is the district's, 0–100 (per player once players have a lasting identity; network ids change
every session). It comes from thefts (junker 2, mid 4, premium 8; a witness doubles it, at a fixed 20%
chance until the district's pedestrians can see), parts stripped outside the garage (2 each), whole
cars sold to the dealer (3) and fake cash sold (6 per batch at quality 0, less for better fakes). It
falls 10% a day, or 30% on a day without crime. At 25 rumours start, at 50 an unmarked car watches the
garage, at 75 an informant talks, at 100 the police raid: every stolen car and the parts in hand are
taken, the garage is sealed for two days, and heat drops back to 50. The shark's cop takes 20 heat
off once a day for $200 + $10 per heat point.

The balance report's normal play now minds the heat (bribes once watched, lies low a day when an
informant talks) and keeps $500 back for rent; greedy play strips in the alley, prints at the floor
and never stops.

| Check | Result |
|---|---|
| Normal play, 10 days | PASS: never raided, peak heat 69 |
| Greedy play | PASS: raided by median day 5.3 |
| Debt, cars only / + printer | PASS: median day 9.6 / 10.5 (was 7.8 / 8.2 before heat: now near the day-10 target) |

### Operator pass (2026-11-28, milestone 5.7)

`tools/balance.gd` now has Operator rows: garage, junkers, two workers of average skill (0.55), wages
paid, bail paid, per real hour over 6 hours and 50 seeds. Workers work at `worker_pace` (60%) × (0.5 +
skill/2) of the player's pace: ~47% for an average worker.

| Row | $/real hour |
|---|---|
| Player alone (steal, strip, sell) | 1,113 |
| Two workers alone (one steals, one strips) | 368 |
| Player steals and sells, two workers strip | 892 |

- PASS: two workers earn less than the player alone (pillar 1).
- FAIL: player + two workers reach only 0.8× solo, not the plan's 1.5×. They move 1.4× the cars, but the
  extra thefts keep heat at the investigation steps, and the scripted play then bribes daily and lies low
  a day at the informant step. Heat, not wages, eats the gain.
- Tuning done on the way: bail $800 → $400 (it cost more than the junkers a worker brings in), skimming
  capped at $300 a night (it took 10% of all dirty cash), a bailed worker goes back to their task.
- Open question for Martin: should the Operator layer's extra volume be safe from heat (workers' thefts in
  other districts, lower heat per worker theft), or is heat the intended brake, with the 1.5× target
  reached through higher-value work (mid cars, printing, the front)?

### Late rackets (2026-11-29)

`tools/balance.gd` keeps each late racket up for 6 real hours over 50 seeds, heat costs included (bribes,
lying low, raids, seizures, undercover fines), and checks it pays more than a mid car in the garage
($2,699/real h) and less than twice a premium one ($14,392); chalk, the first cook, only has to beat
junkers in the garage ($1,180); and the heists must top the list. Minutes per run are estimates from the
city: a crate 2.5, a truckload 5 (2 to bring a stolen van), a race 2 (seven in ten won), a house 1, a
drug unit sold hand to hand 0.5, a heist prep 3 and a finale 5 (80% clean).

| Row | $/real hour |
|---|---|
| Cook and sell chalk (the docks) | 1,373 |
| Cook and sell neon | 4,006 |
| Street races | 5,657 |
| Burglary (whole day, nothing else by day) | 6,211 |
| Dorn's truckloads | 6,775 |
| Dorn's crates | 6,805 |
| Cook and sell halo | 6,842 |
| Contracts (4 real min each) | 7,198 |
| Every heist as soon as it's ready | 8,207 |

The rows run with the shark paid off (the Boss layer on: rivals' raids and the market move), which cost
every racket 10-40% against the first run without it.

Tuning on the way:
- Drugs lost money (-$10k to -$16k/h). Three causes: a bust's fine was 30% of all dirty cash (one bust
  with $100k on hand cost $30k), every unit sold added its full heat while heat only decays 10% a day,
  and an undercover buyer cost more than the units were worth. Now a bust's fine is capped at $1,000
  (`busted_fine_max`), an undercover fine at 3 times the deal (`undercover_fine_deals`), a hand-to-hand
  sale draws its heat one time in four (`drug_heat_percent` 25), and product heat per unit is chalk 1,
  neon 1, halo 2 (was 2, 3, 5).
- Fixed on the way: a sale to an undercover cop that took the last units left an empty lot in the stock.
- Smuggling paid more than the heists: crates are now $400-1,000 (was $600-1,500), truckloads
  $1,200-2,200 (was $3,000-6,000 on 2026-11-28) for 10 heat with a four-hour window the drive fits in.
- The scripted dealer sells only under the second investigation step, cooks only when the last batch is
  nearly gone, and sells where the price is best against the risk of an undercover buyer.
- Contracts paid $10,953/h at $1,500-3,500, above the heists: now $1,000-2,400. Halo fell under neon
  once the Boss layer was on: its price is $320 (was $260).
- Not measured yet: the front and laundering, crew corners, the races' real win rate.

### Businesses (2026-11-29)

The property office beside City Hall sells four businesses for clean cash (`scripts/sim/businesses.gd`).
Each washes more dirty cash a night beside the car wash (same 15% fee) and pays its own clean takings
at midnight. Payback, counting a full night's washing (capacity × 0.85 + income) against the price:

| Business | Price (clean) | Washes a night | Takings a day | Payback |
|---|---|---|---|---|
| Laundromat | 6,000 | 1,500 | 150 | 4.2 days (1.7 real h) |
| Pizzeria | 12,000 | 2,500 | 350 | 4.9 days |
| Taxi firm | 20,000 | 4,000 | 600 | 5.0 days |
| Nightclub | 40,000 | 7,000 | 1,200 | 5.6 days (2.2 real h) |

All four together wash $16,500 a night: about the late rackets' dirty income (ECONOMY late rackets), so a
player who owns them all can wash everything they earn. Not yet in `tools/balance.gd`.

### Mixes (2026-11-29)

The corner shop's mixes cost a share of the product's list price per unit (a flat price made the
energy drink worth +66% on halo, above the heists). `tools/balance.gd` cooks and sells halo with each:

| Row | $/real hour |
|---|---|
| Halo, plain | 6,842 |
| Halo + cough syrup (4% a unit, 0.6 heat) | 7,140 |
| Halo + energy drink (22% a unit, 1.2× price) | 7,502 |
| Halo + baking soda (5% a unit, 1.5× units, weaker) | 7,585 |
| Every heist as soon as it's ready | 8,207 |

Cough syrup does little for a player dealing by hand (a halo deal's heat rounds to 2 either way in the
suburbs); it's meant for corner dealers, whose per-unit heat it cuts. Not measured for crews yet.

### Stacked mixes, traits and saturation (2026-12-01, drug-market)

A lot now takes up to 3 different mixes, stacked in order, and carries traits (Drugs.TRAITS). Each
product starts with its own (moss calm, chalk wired, neon euphoric, halo dreamy); every mix turns one
trait into another and adds its own. A unit fetches the mixes' price multipliers times the traits'
price_mults against the plain product's own trait, capped at x2.2. Best stacks found by hand: chalk +
syrup + cocoa + menthol x1.77 for 22% of the list price a unit; halo + cocoa + menthol x1.49 for 18%.
Saturation (Recipes) checks it: every unit sold in a district takes 1.5% off that product's price there
(floor 60%), and a day gives 12% back. Not in `tools/balance.gd` yet; the balance pass should measure it.
