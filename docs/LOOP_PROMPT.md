# The full-game loop prompt

Martin's standing prompt for building Come Up out to a full game, run as a self-paced `/loop` in
Claude Code. Paste the line below to resume it:

```
/loop until the game is done in size of full game between schedule 1 and gta 5 heists.. i want there lot of gameplay long gameplay.. continue with different type of heists, drugs, and other illegal stuffs.. i want atleast gta sa graphics and textures.. also add more pedestrians, different weapons, different cars, etc.. continue until done.. write plan first then execute tasks from plan until done
```

## Where it stopped (2026-12-01)

The full-game pass (plans/18-full-game-pass.md) replaced the list below: 50 tasks from genre research and
code audits, built by parallel agents in worktrees. Waves 0-2 are merged on main (40 of 49 coding tasks),
written without tests at Martin's request.

Next, in order:
1. Run `tools/test.sh res://tests`, `godot --headless -s tools/balance.gd` and `tools/coop_check.sh`;
   fix what the untested waves broke.
2. Play the new features by hand (map M, phone apps, customers, new rackets and heists).
3. Wave 3 of plan 18 with `docs/plans/18-build-workflow.js`: story act 2, career and achievements,
   heist board, big scores, compact HUD, settings and title, traffic density, balance pass, docs.
4. Still open from before: the crew's 1.5x target (Martin's call), engine asks (20+ people models,
   a silenced gun, 30 fps at LOW), boats.

On this WSL machine the Linux build renders on the CPU (llvmpipe). For the GPU, run the Windows editor
binary on the WSL path: `Godot_v4.7.2-stable_win64.exe --path '\\wsl.localhost\Ubuntu\home\prixe\projects\games\come-up'`.
