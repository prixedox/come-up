# Architecture

## Two layers

```
Simulation (GDScript, RefCounted, no nodes) Presentation (Godot scenes)
- economy, money (dirty/clean)        <--  - scenes, player, vehicles, NPCs
- crew, heat, territory, reputation        - UI, phone, map
- rival AI, director (events)              - input, camera, audio
- save state                           -->  reads state, sends player commands
```

- **Simulation** lives in `scripts/sim/` as `RefCounted` classes with no nodes, so GUT tests run it headless.
- It advances on a fixed tick (e.g. 1 tick = 1 in-game minute) and can fast-forward (sleep, offline catch-up).
- **Presentation** never changes simulation state directly. It sends **commands**
  (`SellParts`, `HireWorker`, `PayBribe`…) that the simulation validates and applies.

## Networking

- Godot high-level multiplayer over ENet, host-authoritative. The simulation runs **only on the host**.
  Outhold (`../voidheim/godot/tools/net.gd`) already has a working ENet co-op to start from; Steam lobbies later via GodotSteam.
- Clients send commands to the host via RPC; the host replicates the resulting state or events.
  In the prototype: `Net` (autoload, `scripts/net/net.gd`) carries guest requests to `Main.host_op`,
  which checks them with `HustlerOps` and broadcasts events (`spawn`, `stolen`, `removed`, `view`);
  a joining guest gets `Main.snapshot()`.
- Each install has a lasting player id and name (`Profile`, `[player]` in `user://settings.cfg`). A guest says
  hello with them; `Net.profiles` maps peers to profiles and `Main.host_op` stamps every request with the
  sender's id (`op.player`), so the simulation keeps per-player blocks in `HustlerState.profiles`.
- Player movement and vehicles use owner authority; money, inventory and anything with value are host-only.
- Every feature is tested with two players from the start.

## Content

- Data in code as dictionaries and config objects (`HustlerConfig`), like the engine's `CarSpecs`: rackets, items,
  car tiers, NPC traits, events, districts. Tests hand-write their own.

## Save system

- Save = serialised simulation state (JSON), with a `version` field from the first save.
- Migrations by version number; never break old saves silently.
- New systems are `SimModule`s (`scripts/sim/sim_module.gd`), listed once in `SimModules.all()`. Each keeps its
  state in its own block of `state.ext` (read back with defaults, so old saves need no version bump), answers its
  own requests through `HustlerOps.apply`, and hooks the minute, the new day and every applied request.
  Side jobs run as gigs (`Gigs.LIST`).
- In co-op, the host owns the save.

## Platforms

| Platform | Priority | How |
|---|---|---|
| Windows x64 | primary | native build |
| Linux x64 (Ubuntu) | primary (dev machine) | native build, separate Steam depot |
| Steam Deck (SteamOS) | from vertical slice | native Linux build; aim for "Deck Verified" (gamepad, 1280×800 UI, readable text) |

- Windows and Linux players play co-op together through Steam as long as they run the same build version.
- Godot exports both from Linux. Paths via `user://` and `res://`; file names are case-sensitive.
- Every release candidate gets a smoke test on Windows and Steam Deck.

## Folder layout

```
project.godot
addons/engine/           shared engine (git subtree of ../engine, branch addon) — edit it there, not here
addons/gut/              test framework
scripts/sim/             simulation (RefCounted, no nodes) and HustlerOps, its checked entry point for requests
scripts/net/             Net autoload (ENet)
scripts/world/           greybox block
scripts/main.gd          the playable scene: players, cars, HUD, host/guest event handling
scenes/main.tscn
tests/unit/, tests/integration/   GUT tests
tools/                   test.sh, balance.gd
docs/
```

## Conventions

- GDScript style as in the engine: typed, tabs, one `class_name` per file, `##` doc comments.
- Conventional commits (`feat:`, `fix:`, `refactor:`, `docs:`).
- No secrets in the repo (Steam keys, publisher credentials).
