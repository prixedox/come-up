# 9. Full game: the road from slice to a long crime sandbox

**Asked by Martin, 2026-11-28:** a full-size game somewhere between Schedule I and GTA V's heists, with a lot of
long gameplay: different types of heists, drugs and other illegal work, more pedestrians, weapons and cars, and
graphics at least as good as GTA San Andreas. This plan turns that into milestones 9–17 after the slice
(milestones 4–8 still come first, in order).

## What this changes in DESIGN.md
- **Combat:** DESIGN.md said "not a shooter". Martin now wants weapons. Combat becomes a real tool (engine
  `Arsenal`/`WeaponSpecs`: melee, pistols, SMG, shotgun, rifle, throwables), but the money stays the game:
  heists and deals pay, and shooting brings heat fast.
- **Drugs:** a launch racket now, not post-launch. Come Up's version is its own (no copying of any one game's
  recipes, names or UI): fictional products, a lab you build up, street dealing to townspeople and corners
  held by crew.
- **Look:** ~~realistic GTA San Andreas level or better~~ changed on 2026-12-02 to a stylised low-poly
  "banknote print" (DESIGN.md, Tech): graphics serve the systems, and every asset stays quick to make.
- Everything is still generated in code or made with the engine's tools, with no bought asset packs.

## Scale target
- Hustler 0–5 h, Operator 5–25 h, Boss 25 h+ (unchanged), plus heists from the Operator layer on.
- 3–4 districts (downtown, docks, suburbs, the first district), each with its own rackets, shops and police.
- At least 6 heist types, 3 drug products with grades, 12+ car kinds, 10+ weapons, 20+ people models.

## Milestones

### 9. Weapons and combat
Done when: a player can buy, carry, switch and use 8+ weapons. Townspeople flee gunfire, police respond to it,
and co-op players see each other's shots and hits.
- 9.1 Gun dealer place (back room of the pawn shop): buy weapons and ammo with dirty cash.
- 9.2 Engine `Arsenal` on the player: switch (1–9 and the wheel), fire, reload, HUD ammo.
- 9.3 Modern kinds over the engine's 1991 set (`WeaponSpecs` registry like CarSpecs; engine request if missing).
- 9.4 Health, death and hospital respawn (lose cash in hand), armour.
- 9.5 Co-op: shots and hits are host-checked; guests see tracers and hits.
- 9.6 Heat: gunfire and killings report to CrimeLog; wanted stars rise.

Progress 2026-11-28: the gun dealer (GUNS mark, back of the block on the north side street) sells the
engine's 11 weapons for dirty cash (G shows the next, F buys, F again buys a box of rounds); owned weapons
are the crew's and kept in the save (v11), every player carries them. The engine's Arsenal is on each player
(1-6, wheel, left mouse fires, right aims, R reloads); gunfire reaches the townspeople and the wanted level.
Killed: wake at the motel, the hospital bill is 20% of the dirty cash. The second action moved from R to G
(R is the engine's reload). Since 6abf6bf (9.3): English names and six modern kinds (golf club, machete, revolver, pump shotgun,
compact SMG, carbine) through WeaponSpecs.register, 18 weapons in all. Not yet: own meshes for them, armour,
co-op hits (9.5: a guest's shots only hit on their own machine).

### 10. Drugs racket
Done when: from a rented flat to a lab, a player can make three products of varying quality, sell them hand to
hand to townspeople and through corner dealers, and lose stock to raids and robbers.
- 10.1 Sim: products (`herb`, `powder`, `crystal`, all fictional names in game), ingredients, batches,
  quality, stock and street price per district (data in code, unit tested).
- 10.2 Grow room (herb): plants, light and water, harvest timing.
- 10.3 Cook bench (powder, crystal): a short timing minigame per step; mistakes lower quality or start a fire.
- 10.4 Street sales: townspeople ask; demand per neighbourhood; deals by phone message.
- 10.5 Corner dealers (Operator bridge): hire, supply, collect; they get robbed or arrested.
- 10.6 Heat and risk: undercover buyers, stash raids, rival dealers.

### 11. Heists
Done when: six heist types, each with planning, prep jobs and a finale, playable solo and better in co-op.
- 11.1 Heist framework (sim): board, preps, crew roles, take split, outcomes, cooldowns, saved.
- 11.2 Store holdup (small, Hustler): register cash, the clerk's alarm, escape.
- 11.3 Armoured van: track the route, stop the van, open the back, escape the chase.
- 11.4 Jewellery store: casing (photos), stealth or loud, a timer for the cases.
- 11.5 Warehouse or dock container job: steal a whole shipment (truck driving).
- 11.6 Casino or club counting room: disguises, a keycard prep, a vault door drill.
- 11.7 Bank: the big one, with several preps (getaway cars, drill, inside man), stealth or loud, a police siege.
- 11.8 Heist crew: hire a driver, hacker and gunman with skills and cuts; in co-op, players take the roles.

Progress 2026-11-28 (11.4): the jeweller's smash and grab on the main road across from the square:
case it (30 s near the window, no gun out, no stars), a getaway car by the garage, then F at the window
sets off the alarm and each F smashes one of six cases in 40 s; the take is the share emptied. Not yet:
stealth, photos, a real interior.
Progress 2026-11-28 (11.5): the warehouse shipment in the industry cell: buy the night schedule from a
loader by day ($600), then from 20:00 a loaded truck stands in the yard; pick its lock (the alarm calls the
police), drive it to the garage and leave it there. The take drops with the truck's damage. Not yet: the
docks and containers (milestone 13), a real truck model (engine bikes and buses request).
Progress 2026-11-28 (11.6): the club's counting room on the south side street: buy a bouncer's jacket by day
($400), steal the manager's car outside at night (a premium car: lockpick 3 and the hacking tool) for the
keycard, then drill the safe at the back door for 25 s at night; a gun out or police on you while drilling
cuts the take to 60%. Not yet: the interior, staff who fight back.
Progress 2026-11-28 (11.7): the bank on the avenue: an inside man ($3000) and a thermal drill ($2500) bought
there by day, a getaway car, then in opening hours F starts the vault drill: two stars at once, 60 s held at the
vault, each co-op player inside makes it go faster; $20-40k, a week's cooldown. It sits in the first district
until downtown exists (13). Not yet: a bank building and lobby, a stealth way in, a scripted siege.
Progress 2026-11-28 (11.8): heist crew: a worker ordered to "come on the next heist" takes a 10% cut, adds up
to 25% to the take by drive and nerve and keeps up to 20% of its heat off by nerve, then waits for orders again.
H away from the fixer picks which worker C orders (C only reached the first before). In co-op players fill the
roles themselves (the bank's drill goes faster per player). Not yet: crew bodies at the heist, separate roles
(driver, hacker, gunman) with their own effects.

### 12. More people, cars and weapons (content)
Done when: the streets feel full and varied on the dev machine at LOW quality.
- 12.1 People: 20+ MakeHuman models (age, size, clothes by neighbourhood), more townspeople with distance LOD,
  types (workers, shoppers, joggers, homeless, cops on foot).
- 12.2 Cars: 12+ kinds (hatch, taxi, bus, truck, pickup, sports car, motorbike, police SUV), traffic mix per road.
- 12.3 Engine requests where needed (motorbikes, buses on routes, finger bones, modern silhouettes).

### 13. More districts
Done when: three districts are joined by roads and drivable end to end, with streaming.
- 13.1 Downtown (towers, bank, jewellery, casino), docks (containers, warehouses), suburbs (houses, malls).
- 13.2 District heat, prices and rivals per district; streaming per player (4.7 notes).

### 14. Graphics to San Andreas level and beyond
Done when: screenshots at MEDIUM look like a modern GTA-likes' street, not a greybox; LOW holds 30 fps on the UHD 620.
2026-12-02: the target is now the banknote-print look (DESIGN.md, Tech), not realism. 14.1's normal maps and
detail give way to ArtStyle: palette-snapped textures, toon shading, a print pass (district inks, outlines,
hatching, guilloche sky) and low-poly people.
- 14.1 Real textures from the engine's TexGen for every surface (brick, plaster, glass, asphalt with markings,
  pavement slabs), normal maps, decals (grime, cracks, graffiti).
- 14.2 Lighting: night with street lights and lit windows, rain with wet roads, fog, GI/SSAO per quality level.
- 14.3 Settings screen applies GraphicsQuality (from 4.8).
- 14.4 Interiors for the places the player works in (garage, lab, flat, bank lobby, store).
  2026-11-29 first pass: `Interiors`, San Andreas style: E at the flat, motel or gun dealer's mark goes into
  a room built 40 m under it (textured floor and walls, a lamp, furniture), E at its door comes out; the place's
  work happens inside, wanted players can't go in. Not yet: store, jeweller, bank lobby and club (their heists
  stage people and cases on the street), real furniture models.

### 15. Operator and Boss layers (DESIGN.md phases 3–4)
- Milestone 5 (crew, fronts, laundering), then territory, rivals with their own AI, lieutenants, politics.

### 16. Missions and story
- The fixer's job chain as the tutorial, then story contacts per racket (the dealer, the heist planner, the
  dock boss) with mission chains that unlock rackets, heists and districts.

### 17. Release polish
- Menus, saves with slots, controller, audio for everything, Steam (GodotSteam lobbies), exports, playtests.

## Order
4 (chases, perf) → 5 → 9 → 10 → 11.1–11.3 → 12 → 6 (playtest) → 7 + 14 → 11.4–11.8 → 13 → 16 → 15 → 17.
Weapons come before heists and drugs because both need them. The first playtest waits until there is enough
variety to be worth three hours.

## Risks
- Size: this is years of solo work. Each milestone must leave the game playable and tested.
- The UHD 620: more people, cars and textures fight frame rate; every content step gets a perf check.
- Co-op: every new system is host-authoritative from day one (weapons and heists especially).
