# The full-game loop prompt

Martin's standing prompt for building Come Up out to a full game, run as a self-paced `/loop` in
Claude Code. Paste the line below to resume it:

```
/loop until the game is done in size of full game between schedule 1 and gta 5 heists.. i want there lot of gameplay long gameplay.. continue with different type of heists, drugs, and other illegal stuffs.. i want atleast gta sa graphics and textures.. also add more pedestrians, different weapons, different cars, etc.. continue until done.. write plan first then execute tasks from plan until done
```

## Where it stopped (2026-11-29)

Last commit on `godot`: export orders (Dorn's buyer takes one kind of car a day). The milestone table
in TASKS.md is current.

Next, in order:
1. Find why `tools/coop_check.sh` fails for host, guest and rejoin together when run straight after
   the full test suite (twice now; it passed alone three times in a row).
2. Co-op: shared hits on shared enemies (9.5). Guards, raiders, contract marks and the gallery guard
   are still each player's own.
3. More rackets or heists; the boat runs wait for boats in the engine.
4. Balance: exports and businesses are not in `tools/balance.gd` yet; the crew's 1.5x target needs
   Martin's call (ECONOMY.md, Operator pass).
5. Engine asks: 20+ people models, a silenced gun (gunshot noise per weapon), 30 fps at LOW.
