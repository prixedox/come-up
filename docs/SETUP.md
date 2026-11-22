# Development setup

What a dev machine needs before the Unity project exists.

## Required

| Tool | Version | Install |
|---|---|---|
| Unity Hub | latest | https://unity.com/download |
| Unity Editor | Unity 6 LTS (6000.x) | via Unity Hub, with **Windows Build Support (IL2CPP)** and **Linux Build Support (Mono + IL2CPP)** modules |
| .NET SDK | 8 | `winget install Microsoft.DotNet.SDK.8` — builds and tests the simulation layer outside Unity |
| Git + Git LFS | latest | `winget install Git.Git` then `git lfs install` |
| Steam client | latest | needed to test Steam lobbies and co-op |
| IDE | JetBrains Rider or Visual Studio 2022 / VS Code + C# Dev Kit | set as external editor in Unity |

## Licences and costs

- Unity Personal: free under $200k revenue in the last 12 months. No runtime fee, no royalty.
- Steam Direct: $100 one-off per game. Until then, test with Steam's shared test App ID **480** (Spacewar).
- FishNet, Steamworks.NET: free (MIT).
- Asset Store budget before release: roughly $200–500 (city pack, vehicle controller).

## Packages (added when the Unity project is created)

- **FishNet** — networking (Asset Store or GitHub release).
- **Steamworks.NET** + **FishySteamworks** transport — Steam lobbies and P2P.
- **Universal Render Pipeline (URP)** — from the Unity template.
- **Input System** — Unity package.
- **Cinemachine** — third-person camera.
- Prototype art: Unity primitives / ProBuilder greybox. City pack (e.g. Synty POLYGON City) only from the vertical slice on.

## Co-op testing on one PC

- **ParrelSync** (free, GitHub) clones the project so two editors run side by side as host + client.
- Steam P2P needs two Steam accounts on two machines; for local tests use FishNet's Tugboat (UDP) transport.

## Linux builds and testing

- Build Linux from Windows: Linux Build Support module. For IL2CPP, also add the
  `com.unity.toolchain.win-x86_64-linux-x86_64` package (cross-compile toolchain).
- Test machine: Ubuntu 24.04 LTS (VM with GPU passthrough, or a second PC) with the Steam client.
- Steam Deck / Proton: Steam → game Properties → Compatibility → force Proton, to test the Windows build on Linux.
- Steamworks.NET ships `libsteam_api.so` for Linux; make sure it is included in the Linux build.

## Simulation without Unity

The simulation sources live in `game/Assets/_Project/Simulation/`; `sim/` compiles them with Unity's limits
(netstandard2.1, C# 9), so these run on any OS without the editor:

```
dotnet test sim/ComeUp.Simulation.Tests     # unit tests
dotnet run --project sim/ComeUp.Balance     # checks docs/ECONOMY.md targets, exit code 1 if any fail
```

Tests target .NET 8 with `RollForward=Major`, so a machine with only a newer runtime also runs them.

## Repository rules

- Git LFS for binary assets (textures, models, audio) — see `.gitattributes` once the project exists.
- Unity `.gitignore` is in the repo root.
- Asset Store packages with licences that forbid redistribution must not be committed if the repo ever goes public.
