# Development setup

## Required

| Tool | Version | Notes |
|---|---|---|
| Godot | 4.7.2-stable, standard build (not .NET) | `godot` on PATH; also exports Linux and Windows builds |
| Export templates | 4.7.2 | Editor → Manage Export Templates; only needed for release builds |
| Git | latest | engine updates use `git subtree` |
| `../engine` | checked out next to this repo | the shared engine; `addons/engine/` here is a subtree of its `addon` branch |
| Steam client | latest | only once Steam lobbies are added |

GUT (the test framework) is vendored in `addons/gut/`; nothing else to install.

## Licences and costs

- Godot: MIT, free, no royalty.
- Steam Direct: $100 one-off per game. Until then, test with Steam's shared test App ID **480** (Spacewar).
- GodotSteam (when Steam lobbies are added): MIT.
- No bought assets: meshes, textures, sound and music are generated in code by the engine.

## Commands

```bash
tools/test.sh                              # unit tests (GUT, headless)
tools/test.sh res://tests                  # unit and integration tests
godot --headless -s tools/balance.gd       # economy checks against docs/ECONOMY.md, exit code 1 if any fail
godot --path .                             # play alone
godot --path . -- --host                   # host a co-op game (ENet port 24570)
godot --path . -- --join=127.0.0.1         # join one
```

## Engine

The engine is shared with Hradov '91. Change it in `../engine`, run its tests there, then:

```bash
(cd ../engine && tools/split.sh)
git subtree pull --prefix=addons/engine ../engine addon --squash
```

Don't edit `addons/engine/` here directly: the next pull would conflict with it.

## Co-op testing on one PC

Run two instances, one with `-- --host` and one with `-- --join=127.0.0.1`. Steam P2P needs two
Steam accounts on two machines.

## Prototype controls

WASD move or drive, mouse look, E get in or out of a car (stealing it), F act: strip a stolen
car you stand next to, rent the garage at its door, sell parts at the fence. Esc frees the mouse.

## Platforms

- Linux is the dev platform; Godot exports Windows from Linux with the export templates.
- Steam Deck runs the native Linux build.

## Repository rules

- No secrets in the repo (Steam keys, publisher credentials).
- Big binary files (if any ever appear) go in Git LFS.
