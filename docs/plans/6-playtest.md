# 6. Vertical slice playtest

**Goal:** answer the Phase 2 question from DESIGN.md: "Is it fun for 3 hours?" with people who didn't make it.

**Done when**
- At least 3 playtests of ~3 h (one co-op), each with notes and a session log.
- A short list of what to change, decided, and the changes in TASKS.md.

**Size:** 2–3 weeks, plus the testers' time.

## Tasks

### 6.1 Builds
- Export presets for Linux x64 and Windows x64 (`export_presets.cfg`, no secrets in it).
- `tools/build.sh` makes both, named with the git commit.
- Smoke test each build: start, new game, steal one car, save, quit, reload.
- Steam Deck: the Linux build at 1280×800 with a gamepad (ARCHITECTURE.md: Deck from the slice).

### 6.2 Tester kit
- One page: how to start, host and join, controls, what to try, what we want to hear.
- A form or text file of questions: when were you bored, confused, what did you want to do and couldn't.

### 6.3 Session log
- The game writes `user://logs/session-<date>.jsonl`: every sim event with the minute
  (steal, strip, sell, print, pay, heat, arrest), money each in-game hour, quits.
- `tools/log_report.gd` turns a log into: money per hour by racket, time to garage / printer / debt paid,
  time spent idle (no event for 5+ min).
- Logs stay on the tester's machine; they send them by hand. No telemetry upload.

### 6.4 Run the tests
- Solo × 2, co-op × 1. Watch if possible (screen share), don't help.
- Notes to `docs/playtests/`.

### 6.5 Rebalance
- Compare logs to ECONOMY.md targets. Change `HustlerConfig`, rerun `tools/balance.gd`, update ECONOMY.md
  with a dated section like the earlier passes.

## Risks
- Finding testers: start with friends; Steam Next Fest is far later (Phase 6).
