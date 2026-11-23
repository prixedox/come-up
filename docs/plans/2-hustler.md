# 2. Hustler, playable start to end

**Goal:** the first 0–5 hours as DESIGN.md describes them: a nobody with a debt, a fixer who teaches the verbs,
cars, a garage, a printer, and the shark paid off. The layer ends with a clear "you made it" moment.

**Done when**
- A new player, with no help from us, pays the debt by day ~10 (ECONOMY.md target) in a playtest.
- Every verb has a hands-on step (lockpick, strip, haggle, print), not only a key press.
- Balance report covers the new pieces (haggling, alley, print quality, hacking tool) and passes.

**Size:** 6–8 weeks.

## Rules for every task here
- Sim first: rule in `scripts/sim/` with a unit test, request checked in `HustlerOps`, then presentation.
- New state fields bump `HustlerState.VERSION` and add a migration in `from_dict` (old saves keep loading).
- Every request works for a guest (goes through `Net.request_op`) and is tested via `Main.host_op`.

## 2.1 Debt and the shark
- **Escalation** (ECONOMY.md: beating, car taken, +20%). Sim already counts `missed_payments` and adds the
  penalty. Add presentation by count: 1 → shark's men wait at the motel, take all cash in hand;
  2 → they take the newest stolen car (or garage car); 3 → game over or a forced "job" (decide).
  Sim: `HustlerSim.shark_collect(step)` returns what was taken; events sent to all players.
- **Reminder** one in-game day before each installment: message on screen (phone later, milestone 7).
- **Layer won:** when debt hits 0 with garage and printer owned, show a summary screen
  (days taken, money earned per racket) and unlock the Operator stub.

## 2.2 Chop shop
- **Alley stripping:** today only 60% value. Add: takes twice as long, and adds heat once milestone 3 exists
  (leave a `heat` return value ready, no system yet).
- **Stripping takes time:** player stands at the car and holds F for ~3 real minutes (garage) or ~6 (alley),
  progress bar; moving away cancels. Parts come off in steps (wheels, doors, engine), each adding value, so a
  cancelled strip still pays something. Sim: `strip_step(tier, step)`; car mesh loses parts (CarParts in engine).
- **Haggling** at the fence: sim takes `haggle` -1..1 already. Minigame: fence makes an offer, player pushes
  up to 3 times; each push has a rising chance he walks away for an hour. Result maps to -1..1.
- **Garage capacity 2:** a stolen car parked inside the garage zone counts; a third is refused at strip time
  with a message. Matters once garage stripping is the faster option.
- **Hacking tool:** sold by the fixer after his 3rd job, price ~$2,000. Sim already checks
  `has_hacking_tool`. Then premium cars can be stolen; add a short "hack" step to the steal (hold E).
- **Re-VIN** (later in this milestone): a stolen car taken to the garage, re-VINned (~5 min), sold whole to a
  dealer at ~X% of value. Needs a price in ECONOMY.md first.

## 2.3 Counterfeit
- **Print minigame,** three steps, each 0..1, averaged into quality:
  paper (pick the right stock from 3, by feel/colour), drying (stop a moving bar in a zone),
  aging (rub/crumple a few times: too few or too many lowers it). Floor ~0.3.
  Request carries quality; `HustlerOps` checks 0..1 (untrusted from a guest).
- **Batch done** → message to every player, wherever they are.
- **Printer visible** in the garage when owned; shows running/idle (light on).

## 2.4 Motel and time
- **Motel room** in the world, $40/day (sim charges it already). F at the bed: sleep until morning
  (`advance` fast-forwards; in co-op only when all players agree or are at the motel).
- Losing the room (rent unpaid) → no sleeping, a mood line from the fixer.
- **Day and night** from `sim.state.minute` through the engine's `GameClock`/`DayCycle`
  (feed the sim clock in instead of the engine ticking its own).

## 2.5 The fixer (tutorial)
- One NPC near the spawn with a job list. Jobs are data (`scripts/sim/jobs.gd`, like CityCars):
  `{id, title, verb, target, pay, unlocks}`.
- First jobs teach one verb each: steal a junker → strip it → sell to the fence → rent the garage →
  print one batch → deliver a package.
- **Package runs:** pick up at A, drive to B within a time limit; pay on arrival; failing loses the fixer's trust.
- Sim: `jobs_done`, `current_job`; job checks run on host events (`stolen`, `stripped`, `sold`…).

## Order
2.5 first jobs (they frame everything) → 2.2 stripping time + haggling → 2.3 print minigame → 2.1 escalation
→ 2.4 motel/time → 2.2 hacking tool and re-VIN → layer-won screen → playtest.

## Risks
- Minigames can feel like chores; each must take under 30 s and be skippable at a cost (lower result).
- Fast-forward sleep in co-op needs a rule; pick "all players at the motel" to start.
