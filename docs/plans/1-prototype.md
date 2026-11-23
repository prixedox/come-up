# 1. Finish the prototype

**Goal:** prove the greybox loop (steal → strip → sell → pay the shark, printer on the side) works for one
player and for two players over the network, by hand, not only in tests.

**Done when**
- One solo session of a full in-game week (~2.8 real hours) is played and the notes are in `docs/playtests/`.
- Two machines play together for 30+ minutes, including a guest joining mid-game and leaving.
- No open bug that blocks the loop; the balance report passes or its failures are accepted on purpose.

**Size:** ~1 week.

## Tasks

### 1.1 Solo hand playtest
- Back up `user://save.json` first (never delete a player's save).
- Play from a new game to the first installment (day 7). Keep a notes file while playing:
  minute-by-minute what you did, what was unclear, where you waited with nothing to do.
- Check against ECONOMY.md: a junker run should take ~10 min, the garage ~1 h in, the printer later.
- Output: `docs/playtests/2026-xx-solo-1.md` with three lists: boring, confusing, broken.

### 1.2 Co-op hand playtest
- Host: `godot --path . -- --host`; guest on a second machine: `-- --join=<ip>`.
- Script to follow: both steal at once; guest strips a car the host stole; guest drives the host's stolen car;
  guest leaves while driving; guest rejoins; host saves and quits, then reloads.
- Watch for: cars duplicated or missing after a rejoin, money not matching between screens,
  a guest's car frozen after they leave (`on_peer_left`).
- Output: `docs/playtests/2026-xx-coop-1.md` and a bug per problem in TASKS.md.

### 1.3 Car handling check
- The new CityCars changed mass (980–2300 kg) and top speed (38–68 m/s). Drive each kind round the block.
- Tune `engine_force` / `top_speed` in `scripts/world/city_cars.gd` until each feels like its class:
  beater sluggish, van heavy, coupe fast but controllable.
- If a car flips or can't climb the kerb, that's an engine-side spec limit: tell the engine session.

### 1.4 Two-peer integration test
- Today the integration tests drive `Main.host_op` directly with peer ids; no real network.
- Try: two `Main` instances in one GUT run, an ENet host and client on localhost with
  different `MultiplayerAPI` roots (`get_tree().set_multiplayer(api, path)`).
- If `Net` as an autoload blocks this (one global instance), say so in the plan and keep the manual test.
- Test: guest steals a car, host sees `stolen`; guest strips it, both views show the parts.

### 1.5 Decision: printer at worst quality
- Today: 4.0 h payback at quality 0.0, target ~2 h. Quality is fixed at 0.5 until the print minigame
  (milestone 2), so this only matters once the minigame exists.
- Options: (a) raise `fake_cash_min_price_percent` 20 → 30; (b) keep it: bad prints should hurt;
  (c) make the minigame's floor ~0.3 so 0.0 can't happen.
- Recommendation: (b) plus (c): the check tests a case the player can't reach. Change the check to the
  minigame's floor when it lands.

## Risks
- Playtests are the user's time; everything else here waits for them.
- Net autoload may make an in-process two-peer test hard; don't spend more than a day on it.
