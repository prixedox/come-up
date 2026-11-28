# 16. Missions and story

**Goal (plan 9):** the fixer's job chain as the tutorial, then story contacts per racket with mission chains that
unlock rackets, heists and districts.

## How it works
- A **contact** is a person who calls the player's phone once they've met (a condition on the save: the flat
  rented, a gun bought, ...). Each has a chain of **missions**, one current at a time.
- A mission's goal is a request the player makes anyway (an op from HustlerOps, optionally with fields that must
  match, e.g. `heist_finish` with `heist = "jewels"`) and a count (sell 10 units). Doing the work counts, wherever
  and however it's done, solo or by any co-op player: no scripted cutscenes, the sandbox is the mission.
- Finishing a mission pays, sends the next message and can **unlock** something: the heists are opened one by
  one by the heist planner, so the late game has a spine.
- The phone (Tab) lists every met contact's current mission; their messages land in the inbox.

## Contacts (first pass)
1. **The fixer** (exists): the tutorial jobs.
2. **Ruth**, who knows product (met when the flat is rented): harvest, cook, sell on the street, put a worker on
   a corner, cook neon, sell downtown.
3. **Kovac**, the heist planner (met when the crew owns a gun): the corner shop, then the jeweller, the warehouse
   shipment, the armoured van, the club and the bank, each heist locked until his chain reaches it.
4. Later: **Dorn** at the docks (smuggling runs), a crooked councillor (the Boss layer, 15).

## Tasks
- 16.1 Sim: `Story` data, state (save v15), progress from ops, pay, unlocks; unit tests.
- 16.2 Heists gated by Kovac's chain; the blocker says who to see.
- 16.3 Phone and messages: contacts' missions on the phone, a call when one is done.
- 16.4 An ending: the bank done is the story's end, a summary like the Hustler layer's, then free play.
- 16.5 Dorn's smuggling chain at the docks (needs a boat or truck delivery; after 13's containers).

## Progress
- 2026-11-28: 16.1-16.4 done. `Story` holds Ruth's six missions (harvest, cook, sell 10, a corner dealer, neon,
  20 units downtown) and Kovac's six (each heist in turn, store to bank); missions count ops (any player, anywhere),
  pay into "jobs", and Kovac's chain unlocks the heists one by one. Contacts stay met once they've counted
  anything. Save v15. The phone lists each met contact's mission with progress; a finished one calls with what's
  next. The bank ends the story with a summary, then free play. Not yet: Dorn (16.5), voiced or written scenes,
  contacts as people in the world.
- 2026-11-28: 16.5 first pass. Dorn calls once Kovac's warehouse job is done. F at his yard in the docks (DORN mark)
  hands out a crate worth $600-1500 for one of the three drops, due within three game hours; the phone says which
  drop and by when. Delivered, it pays into the new "smuggling" racket and adds a little heat; late, it's lost; with
  heat 60+, a quarter of drops are stopped and the crate seized. His chain: 1, 5, then 10 runs. Save v17. Not yet:
  a boat or truck run, containers (13), police tailing a crate.
