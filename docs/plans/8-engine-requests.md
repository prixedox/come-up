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

## Not needed (for now)
- Weapons, view model, dodge/patch poses: Come Up is not a shooter (DESIGN.md scope cuts).
- First person: decide in milestone 7; default stays third-person.
