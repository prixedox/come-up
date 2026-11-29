# 5. Early Operator

**Goal:** the bridge from doing the work to running it. Pillar 1: "Promote, don't replace": the first
worker frees the player for something better, and doing a job yourself still pays more.

**Done when**
- The player hires a worker, gives them a task, and has something new to do with the freed time.
- Dirty money must be laundered through a front before it buys "clean" things.
- Balance report: a worker earns ~60% of the player's rate; the player's own runs always pay more.

**Size:** 6–8 weeks.

## Tasks

### 5.1 Crew in the sim
- `scripts/sim/crew.gd`: `{id, name, seed, skill: {steal, strip, print, drive}, loyalty, greed, nerve, record,
  wage, task}`. Traits 0..1. Generated from a seed; `record` = past arrests.
- Recruiting: the fixer offers 2–3 candidates a week; hiring costs a signing fee.
- Save: crew list in `HustlerState` (VERSION bump).

### 5.2 Worker tasks
- Tasks: steal junkers, strip in the garage, run the printer, sell to the fence.
- Sim runs them on the tick: output per hour = player's rate × 0.6 × skill.
- Each worker is a body in the world doing it (walks to cars, stands at the printer): presentation only.
- Wage $100/day + a cut, paid at midnight; unpaid wage lowers loyalty.

### 5.3 Worker events
- Gets caught (nerve, record, heat): arrested; bail them ($) or risk them talking (+heat, investigation step).
- Steals from you (greed vs loyalty): parts or cash go missing; the player can confront them.
- Wants a raise after N good days.
- Events through one `events` list in the sim, shown as phone messages (milestone 7).

### 5.4 Clean and dirty money
- `HustlerState.clean_cash`. Dirty pays crew, the shark, black-market items. Clean buys property, legal cars,
  upgrades.
- Spending clean money without cover raises a "tax" heat (DESIGN.md).

### 5.5 First front
- Car wash (fits the chop shop) or laundromat. Buy with dirty cash at a premium, or clean.
- Daily laundering capacity (e.g. $1,500/day), fee 10–20%. Player can run it by hand
  (wash cars minigame: extra capacity) or staff it.

### 5.6 Layer handover
- When the Hustler layer is won (2.1), the fixer introduces "the business": the HUD grows a crew panel.
- First week of Operator: one worker slot, one front. More slots via reputation (later).

### 5.7 Balance
- Rows in `tools/balance.gd`: "player alone", "player + 1 worker", "player + 2 workers + front".
- Checks: workers never out-earn the player per hour; with 2 workers income ≥ 1.5× solo.

## Order
5.1 → 5.2 → 5.4 → 5.5 → 5.3 → 5.6 → 5.7 (balance runs at every step, not only last).

## Risks
- Workers as bodies in the world are the expensive part; start with them invisible (sim only) and add bodies
  once the numbers feel right.
- Too many menus kills the "hands-on" pitch: every Operator choice should be made by talking to someone
  in the world, not a spreadsheet.
