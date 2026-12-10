# 8. Engine requests

**Goal:** one place for what Come Up needs from `../engine`. The engine session owns that repo: send it
requests, don't edit `addons/engine/` here. Pull with
`git subtree pull --prefix=addons/engine ../engine addon --squash`, then run the tests.

## Done
- Car registry (`CarSpecs.register`), modern looks (body bumpers, slim lamps, shoulder, modern paint, rim size).
- First-person camera option (unused: Come Up is third-person).
- Input bindings registry, graphics quality settings, sound/texture registries.

## Open, by when Come Up needs them

| Need | For milestone | Ask |
|---|---|---|
| Modern buildings: flats, shop fronts, motel, car wash, workshop with roller door, scrapyard | 4 | builder kinds, or a registry so Come Up adds its own |
| District layout for a modern city (no tram, wider roads, parking lots) | 4 | `EstateLayout` features or a second layout kind |
| Police for several players at once | 3 | `PoliceDispatch` per player, host-run |
| Material hook for toon shading | 7 | a material factory or registry the game can override |
| Strip a car part by part (doors, wheels, bonnet off) | 2 | `CarParts` remove-by-name with a visual |
| Finger bones for MakeHuman people | when holding things | `make_person.py` exports MPFB finger bones |
| Modern car silhouettes (SUV, hatch) beyond the 1980s box | 7 | new shape parameters |
| Outfits on the player's own body (wardrobe, plan 18) | 18 | `Player.set_body(seed)` or `Player.set_person(scene: PackedScene)` that rebuilds `_body` (today it is built once from `BODY_SEED`, private): Come Up would pick a `Main.PEOPLE` spec per outfit. Until then the outfit shows on the HUD only |
| Enemies with a melee weapon in hand (the club's bouncers with bats) | 18 (jewel-club-finales) | `Pedestrian.arm` accepts melee weapons (an `enemy` use for `bat`, swung instead of punching); ClubJob's fists-only bouncers switch to `&"bat"` |
| Car tuning for kept cars (engine, grip, armour) | 18 | `Car.tuning` {engine, grip, damage} multipliers read by `CarDrive` and `CarDamage`. For now `CarMods` writes the per-car `spec.engine_force`, the wheels' `wheel_friction_slip`, and swaps `Car.damage` for a subclass that scales hits |
| Car damage multiplier | 18 | a `CarDamage.scale` (or `Car.damage_mult`) property, so armour needs no `CarDamage` subclass |
| ~~Angled roads (the island's serpentine and country roads)~~ | 19 | done: engine main d0a96c3 (slanted roads, bends without junctions); in Come Up's working tree, the `addon` branch not yet published |
| ~~Roads on slopes without the ground showing through~~ | 19 | done: engine 678cd58 lays road surfaces and paint on the terrain mesh (`EstateLayout.drawn_height_at`), junctions included; kerbs and pavements still follow `height_at` |
| ~~Opt out of DistantGround~~ | 19 | done: `EstateLayout.distant_ground` (engine 3ea257d); Come Up sets it false |
| Terrain material hook | 19 | a material the game sets for terrain chunks (Come Up swaps it on `node_added` today) |
| Cheaper start with a big map | 19 | `EstateLayout.validate` (~0.5-0.9 s with the island's props, footprints and roads) indexed by cell; `WorldBuilder._lift` without baking a cell per pickup (~75 ms each on the island) |

## Not needed (for now)
- Weapons, view model, dodge/patch poses: Come Up is not a shooter (DESIGN.md scope cuts).
- First person: decide in milestone 7; default stays third-person.

## Island v5 (5 x 5 km) requests, 2026-12-09

Found by the v5 engine reading (`docs/plans/20-island-v5/engine.md`, measured there). Most urgent first.

| Request | Plan | Why |
|---|---|---|
| Spatial index for terrain pads | 20 | Each pad is checked at every terrain post: 22 pads cost 73 ms a cell, 142 cost 412 ms; v5 needs 80-100. Come Up files its 16 pads by cell in `IslandTerrain` (overriding `add_pad`, `_pad_at` and its own `_ground`); `WaterBuilder._pad_under` still scans them all |
| Streaming step budget | 20 | A terrain step is about 8 ms against the 3 ms budget; towns hold 150-250 outlines a cell at about 0.5 ms each, 40 a step |
| Faster `EstateLayout.validate` | 20 | Quadratic in footprints and props (0.8 s today, about 3x the buildings in v5) |
| Road, pavement and paint layer built per cell | 20 | Built whole at start: 17 s cold today, about 45-60 s at 5 km, about 60 MB resident per 28 km of road |
| Bridges and decks over the sea or a dry gap | 20 | Causeways of 465-828 m and a gorge trestle; grading only cuts down. Route 1 crosses Dry Creek Canyon at (1080, 3551): Come Up shallows the canyon to a 3 m ford there (`WorldMap.DRY_CREEK_DEPTHS`) until a deck can span it |
| Road tunnels | 20 | Needs holes in the terrain mesh and collider |
| Terrain LOD skirts | 20 | `TerrainBuilder` shows a cell's 4 m mesh to `LOD_RANGE` (300 m) and its 16 m mesh past it; where a fine cell meets a coarse one on steep ground the edges part and the sea shows through (`isl_coast` view, along x 3072 by Smugglers' Bay). A skirt down each mesh's edges would close it. Come Up closes its own far-land-to-cell gaps with border walls (`IslandLook._far_wall`) |
| Bug: axis-aligned rails flat at y = 0.2 | 20 | `ground_builder.gd:601-611` ignores the terrain |
| Rotated pads, forests and fields; sloped water | 20 | Later |
| Waters with a hole (a lake round an isle), low priority | 20 | Come Up works round it: Mirror Lake is one water wound in a spiral from a ring round Monk Isle out to the lake's edge (`WorldMap._lake_round_isle`, about 130 legs where a plain lake ring has 26). A polygon water with holes would be cheaper to test and draw |
| A water's surface ending round, as its carved bed does | 20 | A fat polyline's square surface ends leave dry pits past them; Come Up draws every lake as a closed ring of water to have no ends |
| LaneGraph: a T at a polyline's corner pulls the through lanes back ~20 m | 20 | `_pull_back` counts the street's own next leg (ending at the corner) as a road crossing at MIN_CROSSING_SINE: (w/2 + 1 + offset) / 0.35. Skip legs that only bend on (`is_bend` from the other side). Settlement works round it: its junctions sit mid-leg, 6 m off corners (`Settlement.VERTEX_CLEAR`) |
| LaneGraph: a dead end after short legs never turns cars round | 20 | `_link_ends` links the lane into a dead end on to its own street's lane starting behind it within `width + LINK_SLACK` (same direction), so `_link_dead_ends` skips it and the reverse lanes are unreachable. Do not link a lane to one behind it on the same chain. Settlement works round it: a dead end's last two legs reach `width + 12` m (`Settlement.DEAD_END_TAIL`) |
| `TerrainShape._with_roads`: cap how far a road's banks reach | 20 | A bank runs `max(ROAD_BLEND, abs(ground - level) * BANK_RUN)` past the verge, measured from each post's own height, so a hillside 60 m above a road sags towards it for 90 m: it cut the Highcliff tarn's bank under its water and the Spire's summit under R19's car park. Come Up overrides `_with_roads` (`IslandTerrain`) to cap the reach at `ROAD_BANK_MOST` (24 m); a `BANK_MOST` constant or virtual would let it drop the copy |
| `EstateLayout.grid`: add roads to the index instead of rebuilding it | 20 | The grid is rebuilt whenever `roads` changes size: about 9 ms for 1,450 roads, once for each of the island's ~60 ways as `IslandRoads` lays them (about 0.3 s of its 0.94 s CPU). An `append` that files the new items into the cached grid would make it near free |
| LaneGraph: through lanes pull back at a slanting T | 20 | `_pull_back` pulls a road's lanes back `(w/2 + 1 + offset * cos) / sine` from every road meeting it, also where the road runs straight on through a T and its lanes never stop: about 11 m each way at 35°. A piece shorter than both pulls over `MAX_PULL_SHARE` scales them down and the lanes reach into the junction. Settlement refuses such joins (`Settlement._room_at`, `_clear_of`): its 18-20 m legs take only near-square junctions mid-leg, so slanting streets end short and towns have more dead ends (`test_settlement` allows two in three). A smaller pull for the lanes running on (they only need the side road's mouth clear) would give them back |
| `TerrainShape.grade`: `_joins` cost in dense cells | 20 | `_joins` files legs in 256 m road cells and compares each leg with every other leg in its cell, so a town's cell (150-300 street legs) costs most of grade's time: grade went 0.55 s to 1.1 s with the island's 39 settlements. Smaller cells or the layout's road grid would make it near linear |
| `GroundCache.key_of`: a key from the terrain itself | 20 | The key hashes TerrainShape's noise seed, ridges, pads, cuts, waters and graded roads, but not what a subclass shapes the ground with (IslandTerrain's base grid, coast and corridors): move a hill and keep the roads, and stale heights load. A virtual `TerrainShape.cache_key()` (bytes a subclass adds to) would cover it. Come Up names its cache file by an md5 of its island scripts and a hand-raised `WorldMap.ISLAND_VERSION` instead (`WorldMap.ground_cache`); in an export (no `.gd` text) only the version is left, so a relief change that forgets to raise it loads stale heights |
