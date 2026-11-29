# 3. Heat v1

**Goal:** the city reacts. Stealing raises heat; enough heat brings the police in the moment and an
investigation over days. Pillar 4: "The city pushes back."

**Done when**
- A theft seen by someone can end in a chase, and a careless week ends in a raid on the garage.
- Lying low and bribing visibly bring heat down.
- The balance report shows that normal play stays below a raid and greedy play doesn't.

**Size:** 4–6 weeks.

## Two kinds of heat
- **Wanted (seconds–minutes):** the engine's `Wanted` (0–2 stars, decays out of sight) with `CrimeLog` and
  `PoliceDispatch` (a unit per star). Live in presentation, per player. Reuse as is.
- **Heat (days):** new in the sim, per player and per district, 0–100. Drives the investigation.
  Rises from crimes, falls slowly each day, faster when lying low.

## Tasks

### 3.1 Heat in the sim
- `HustlerState`: `heat: Dictionary` player → value (co-op: per player, DESIGN.md), `district_heat`.
- `HustlerConfig`: heat per theft by tier (junker 3, mid 6, premium 12), alley strip +5,
  daily decay 10%, lying low (no crime that day) 25%.
- Commands return the heat they add; `advance` applies decay at the day boundary.
- Save: bump VERSION, migrate old saves to heat 0.

### 3.2 Witnesses
- Theft in view of a pedestrian (engine `Population`, a ray from the ped's head to the car)
  doubles the heat and reports `Wanted.Crime.CARJACK` to the `CrimeLog` → a star.
- Needs pedestrians, so after milestone 4 starts; until then a fixed "witness chance" in the sim.

### 3.3 Police chase
- Wire `PoliceDispatch.setup(cars, lanes, player, wanted, crime_log, walk)` in Main; needs a `LaneGraph`,
  so this lands with the district (milestone 4). Greybox: no lanes, no chase.
- `busted` signal → arrest: lose cash in hand and the car; heat +10.
- Co-op: each player has their own `Wanted`; the host runs every dispatch (host-authoritative), guests see
  police cars as synced cars. This is the hard part: budget a week.

### 3.4 Investigation
- Thresholds on district heat: 25 rumour (fixer warns), 50 surveillance (unmarked car near the garage),
  75 informant (a contact turns), 100 raid (police take the garage's cars and parts; garage closed 2 days).
- Each step is a sim event with a message; the raid is a presentation scene (police cars at the garage).

### 3.5 Lowering heat
- Lie low: a day without crimes decays more (above).
- Bribe: at the shark or a new contact, $ per heat point, price rises with heat.
- Scapegoat: later (Operator, needs crew).

### 3.6 HUD and balance
- HUD: a heat bar per player plus the district's investigation step.
- `tools/balance.gd`: add heat to normal play; check: normal play never reaches a raid in 10 days,
  "steal everything" reaches one by day ~5.

## Order
3.1 sim → 3.6 HUD and balance → 3.4 investigation → 3.5 bribes → (with milestone 4) 3.2 witnesses, 3.3 chases.

## Risks
- Engine police is built for Hradov's estate and a single player; multi-player chases may need engine work.
- Heat that feels random kills fun: always show why it rose ("seen by a witness +6").
