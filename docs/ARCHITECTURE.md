# Architecture

## Two layers

```
Simulation (plain C#, no UnityEngine)      Presentation (Unity)
- economy, money (dirty/clean)        <--  - scenes, player, vehicles, NPCs
- crew, heat, territory, reputation        - UI, phone, map
- rival AI, director (events)              - input, camera, audio
- save state                           -->  reads state, sends player commands
```

- **Simulation** lives in its own assembly (`ComeUp.Simulation.asmdef`, `noEngineReferences: true`).
  It is also built as a .NET 8 class library so tests run with `dotnet test`, without the editor.
- It advances on a fixed tick (e.g. 1 tick = 1 in-game minute) and can fast-forward (sleep, offline catch-up).
- **Presentation** never changes simulation state directly. It sends **commands**
  (`SellParts`, `HireWorker`, `PayBribe`…) that the simulation validates and applies.

## Networking

- FishNet, host-authoritative. The simulation runs **only on the host**.
- Clients send commands to the host via ServerRpc; the host replicates the resulting state
  (SyncVars / SyncTypes) or events (ObserversRpc).
- Player movement and vehicles use client-side prediction / owner authority as FishNet allows;
  money, inventory and anything with value are host-only.
- Every feature is tested with two players from the start.

## Content

- Data as ScriptableObjects: rackets, items, car tiers, NPC traits, events, districts.
- The simulation receives plain data (IDs + numbers) converted from those assets, so tests can use hand-written data.

## Save system

- Save = serialised simulation state (JSON), with a `version` field from the first save.
- Migrations by version number; never break old saves silently.
- In co-op, the host owns the save.

## Platforms

| Platform | Priority | How |
|---|---|---|
| Windows x64 | primary | native build |
| Steam Deck (SteamOS) | from vertical slice | Windows build via Proton; aim for "Deck Verified" (gamepad, 1280×800 UI, readable text) |
| Linux x64 (Ubuntu) | before Early Access | native build, separate Steam depot |

- Windows and Linux players play co-op together through Steam as long as they run the same build version.
- Code rules that keep Linux cheap:
  - Paths via `Application.persistentDataPath` and `Path.Combine`; never hard-coded `\` or drive letters.
  - File names are case-sensitive on Linux: `Save.json` ≠ `save.json`.
  - No Windows-only APIs or DLLs; check Linux support before buying any plugin or asset.
  - Shaders must work under Vulkan (Unity's Linux renderer).
- Every release candidate gets a smoke test on Ubuntu (VM or second PC) and Steam Deck / Proton.

## Folder layout (planned)

```
/docs                    design and dev docs
/game                    Unity project
  Assets/_Project/
    Simulation/          plain C# (asmdef, no engine refs)
    Gameplay/            MonoBehaviours, networking
    Content/             ScriptableObjects
    Art/ Audio/ Scenes/ UI/
/sim                     .NET 8 solution wrapping Simulation for tests
  ComeUp.Simulation.Tests/
```

## Conventions

- C# naming per .NET guidelines; one type per file.
- Conventional commits (`feat:`, `fix:`, `refactor:`, `docs:`).
- No secrets in the repo (Steam keys, publisher credentials).
