# Come Up (working title)

Co-op (1–4 players) crime empire game in a modern city. Start as a nobody with a stolen car and a debt,
end up running the city. Automation promotes the player to a new layer of play instead of replacing them.

Status: Phase 1 prototype. A greybox block where up to four players steal parked cars (E), strip them and sell
the parts (F), print fake cash in the rented garage (F there, after buying the printer) and sell it to
the fence too, and pay off the loan shark (F), on top of the Hustler-layer simulation (GDScript) with tests and a
balance report. Stealing cars trains lockpicking: 5 thefts reach the mid-tier cars. The host's game is saved to
`user://save.json` after every change and each in-game hour, and loaded on start.

## Docs

- [Design](docs/DESIGN.md) — pitch, pillars, layers, rackets, systems, roadmap
- [Economy](docs/ECONOMY.md) — Hustler layer numbers (first pass)
- [Tasks](docs/TASKS.md) — milestones and the work under each
- [Architecture](docs/ARCHITECTURE.md) — simulation vs presentation, networking, saves, folder layout
- [Setup](docs/SETUP.md) — tools, licences, packages needed for development

## Stack

Godot 4.7 (standard build) · GDScript · GUT tests · shared engine in `addons/engine/` (git subtree of `../engine`)

```bash
tools/test.sh res://tests                  # unit and integration tests
tools/coop_check.sh                        # co-op over real ENet: host, a guest playing the loop, a late joiner
godot --headless --fixed-fps 60 -s tools/car_check.gd   # test-drives each car: acceleration, top speed, braking, rollover
godot --path . -- --host                   # play, hosting co-op; others add -- --join=<address>
godot --headless -s tools/balance.gd       # checks docs/ECONOMY.md targets, exit code 1 if any fail
git subtree pull --prefix=addons/engine ../engine addon --squash   # update the engine
```

## People

Everyone in the game is one of the MakeHuman people in `assets/people/` (CC0 base mesh, skins, hair and
clothes from MakeHuman's asset packs), registered in `Main.PEOPLE`. Each has a spec in `assets/people/specs/`;
to remake one, with Blender, MPFB 2 and the asset packs unpacked into `<library>`:

```bash
blender -b --factory-startup --python ../engine/tools/people/make_person.py -- \
  $PWD/assets/people/man_jacket.gltf $PWD/assets/people/specs/man_jacket.json <library>
```
