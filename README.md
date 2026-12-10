# Come Up (working title)

Co-op (1–4 players) crime empire game in a modern city. Start as a nobody with a stolen car and a debt,
end up running the city. Automation promotes the player to a new layer of play instead of replacing them.

Status: Phase 2, the Hustler layer playable start to end in a greybox block, for up to four players. A fixer
teaches each verb with paid jobs and package runs. Pick a car's lock (E) and take it, or hack a premium one
with his tool; strip it part by part (F, faster and full value on the rented garage's floor) or give it a
new VIN (R) and sell it whole at the dealer; haggle the parts away at the fence (F, R to push). Print fake
cash in the garage through a short minigame. Pay off the loan shark before his men come, sleep at the
motel, and win the layer with the debt paid, the garage rented and a printer running. The host's game is
saved to `user://save.json` after every change and each in-game hour, and loaded on start.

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
godot --path . -- --host                   # play, hosting co-op; others add -- --join=<address> (and --name=<shown name>)
godot --headless -s tools/balance.gd       # checks docs/ECONOMY.md targets, exit code 1 if any fail
godot --headless -s tools/map_preview.gd -- /tmp/island.png 4   # the island from above: relief, roads, towns, woods
git subtree pull --prefix=addons/engine ../engine addon --squash   # update the engine
```

## People

Everyone in the game is one of the MakeHuman people in `assets/people/` (CC0 base mesh, skins, hair and
clothes from MakeHuman's asset packs), registered in `Main.PEOPLE`. Each has a spec in `assets/people/specs/`;
to remake one, with Blender, MPFB 2 and the asset packs unpacked into `<library>`:

```bash
blender -b --factory-startup --python ../engine/tools/people/make_person.py -- \
  $PWD/assets/people/man_jacket.gltf $PWD/assets/people/specs/man_jacket.json <library>
blender -b --factory-startup --python tools/people_lowpoly.py -- $PWD/assets/people/man_jacket.gltf
```

The second step gives the game's low-poly look: about 4k triangles, flat-shaded, the skeleton kept in the
engine's bone order. The city's look (banknote print: district inks, outlines, hatching) is `ArtStyle`,
`scripts/world/art_style.gd`; `tools/shot_probe.gd` takes screenshots to check it.

## The island

The city stands in the south-east of a 3 km island (`WorldMap`, plans/19-island-map.md): the ground is
`IslandTerrain` (a base height grid built from the map's shapes, under the engine's noise, pads and roads),
the river and reservoir are engine waters, the sea, land colours and far land are `IslandLook`, the towns,
farms, woods and fields `IslandPlaces`, and the tall landmarks `Landmarks`. `tools/map_preview.gd` draws it
from above; `tools/shot_probe.gd -- --views=isl_beach,isl_summit --rank=9` shoots it from the ground.
