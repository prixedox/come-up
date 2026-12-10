# Tasks

Working list from the design (DESIGN.md roadmap) and the economy (ECONOMY.md). Tick items as they land;
add new ones under the milestone they serve. `[x]` done, `[ ]` to do, `[?]` needs a decision from Martin.

## Overview

| # | Milestone | Goal | State |
|---|---|---|---|
| 1 | [Finish the prototype](plans/1-prototype.md) | Greybox loop playable by 2 people over the network, felt by hand | Done |
| 2 | [Hustler, playable start to end](plans/2-hustler.md) | 0–5 h: from the debt to a paid-off shark, garage and printer | Done |
| 3 | [Heat v1](plans/3-heat.md) | The city reacts to theft: police notice, chase, raid | Done, but witnesses and chases land with milestone 4 (plan 3) |
| 4 | [First district](plans/4-district.md) | Replace the greybox with one procedural district | Done; 4.8 perf: LOW at 31 ms under load after the engine's fixes and CarSleeper, 30 fps target not yet held |
| 5 | [Early Operator](plans/5-operator.md) | First workers and a front business: the bridge to running things | Done (bodies for workers and the 1.5× balance open) |
| 6 | [Vertical slice playtest](plans/6-playtest.md) | "Is it fun for 3 h?" with real players | Ready to run: builds, kit and log done; the playtests need testers |
| 7 | [Look and feel](plans/7-look-and-feel.md) | Realistic look (with 14), audio, UI that isn't a debug label | Done: HUD, prompts, phone, menu and settings, sounds, ambience, music, weather, printer and cook loops, heist alarm bells and rival stings |
| 8 | [Engine requests](plans/8-engine-requests.md) | Things Come Up needs from `../engine` (owned by the engine session) | Ongoing |
| 9 | [Weapons and combat](plans/9-full-game.md) | Buy, carry and use 8+ weapons; police and townspeople react | Mostly done: dealer, arsenal, death, 22 weapons (claw hammer, double-barrel, sniper rifle, light machine gun added), a vest, co-op shots seen and heard (9.5 first pass). Left: shared hits on shared enemies, own meshes |
| 10 | [Drugs racket](plans/9-full-game.md) | Grow and cook three products, sell on the street and through dealers | Done: four products (moss, chalk, neon, halo), flat, corner dealers by district, undercover cops, stash raids, demand by neighbourhood, rivals undercut on their ground, mixes from the corner shop (baking soda, energy drink, cough syrup) |
| 11 | [Heists](plans/9-full-game.md) | Six heist types with preps and finales, solo or co-op | Done: eight: shop holdup, armoured van, jeweller, warehouse shipment, club counting room, mall loading bay, art gallery (stealth, a guard on his round), bank, crew on heists. Also street races, suburban burglary and contract hits from the payphone; rooms for the store, jeweller and club |
| 12 | [People, cars, weapons](plans/9-full-game.md) | Full, varied streets | Mostly done: 16 people models, 16 car kinds (muscle, minivan, roadster, box truck added), motorbikes, a bus, traffic, crowds by district (40). Left: 20+ people models (engine) |
| 13 | [More districts](plans/13-districts.md) | Three joined districts with streaming | Done: Old Town, downtown (office towers), the docks (containers, chop shop), the suburbs (houses); deals, thefts and crowds by district; co-op streams round every player |
| 14 | [Graphics](plans/9-full-game.md) | Banknote-print low-poly look (was San Andreas realism); LOW holds 30 fps on the UHD 620 | In progress: weather, clouds, wet roads, settings, textures and markings (engine), interiors for the flat, motel, gun dealer, store, jeweller and club, the banknote-print style and low-poly people (2026-12-02). Left: 30 fps at LOW |
| 15 | [Operator and Boss layers](plans/15-boss.md) | DESIGN.md phases 3–4 (after milestone 5) | Mostly done: territory, two rivals with guards and raids you fight, shakedowns, truces, lieutenants, City Hall, director, corner dealers by district, balance rows for every late racket (ECONOMY.md 2026-11-29), four businesses for clean cash at the property office. Left: the 1.5x crew target (needs Martin's call) |
| 16 | [Missions and story](plans/16-missions.md) | Contacts with mission chains that unlock rackets | Mostly done: fixer tutorial, Ruth (drugs, to halo), Kovac (heists), Dorn (smuggling, crates and truckloads, a car a day for export), an ending, people at every mark. Left: boats (no boats in the engine) |
| 17 | [Release polish](plans/17-release.md) | Menus, slots, controller, Steam, exports | In progress: title menu, three save slots, controller with right-stick look, printer and cook loops. settings on the title. Left: Steam (needs Martin's app id) |
| 18 | [Full-game pass](plans/18-full-game-pass.md) | 50 researched tasks: rep ranks, director deck, map and GPS, phone apps, customers, new rackets and heists, rival bosses, turf wars, case file, safehouses, garage, wardrobe, skills, onboarding | Waves 0-2 coded and merged (40 of 49), untested. Left: wave 3 (act 2 story, career and achievements, heist board, big scores, HUD, settings, traffic, balance), tests |
| 19 | [The island](plans/19-island-map.md) | A compact San Andreas-style map round the city: beach, river, dam, mountain, village, woods, harbour, badlands | In progress (2026-12-08): terrain, sea, river and dam, roads and serpentine, towns, farms, woods, fields, ramps, landmarks, scatter (rocks, cacti, reeds, bales), poles and signs, Fort Point, drive-in, trailer park, observatory, 25 bags of lost cash, map and HUD names. Left: angled roads (engine) |

Full-game order (Martin, 2026-11-28): 4 → 5 → 9 → 10 → 11.1–11.3 → 12 → 6 → 7 + 14 → 11.4–11.8 → 13 → 16 → 15 → 17.
See plans/9-full-game.md for what this changes in DESIGN.md (weapons, drugs at launch, realistic look).

Each milestone has a detailed plan in `docs/plans/` (goal, done-when, tasks, order, risks).
Milestones 2–6 together are Phase 2 (vertical slice) in DESIGN.md.

---

## 1. Finish the prototype

- [x] Greybox block, parked cars, fence, garage, loan shark
- [x] Steal (E), strip (F), sell parts (F)
- [x] Host-authoritative co-op, up to 4 players over ENet
- [x] Hustler simulation with unit tests and a balance report (`tools/balance.gd`)
- [x] Save and load, unreadable saves kept aside
- [x] Lockpicking learned by stealing
- [x] Counterfeit printer in the garage (fixed quality)
- [x] Modern cars (CityCars) with tiers
- [x] Hand playtest solo: Martin looked at the game on 2026-11-23 ("looks nice") and accepted the milestone; a full week is left for the slice playtest (milestone 6)
- [x] Co-op: covered by `tools/coop_check.sh` on one machine; two machines left for milestone 6 (accepted 2026-11-23)
- [x] Check new car handling: `tools/car_check.gd` measures each car; tuned apart (feel by hand still in the playtests)
- [x] Co-op over a real connection: `tools/coop_check.sh` (host + guest playing the loop + late joiner); fixed NaN wheels on remote cars and slow leave
- [x] Printer at worst quality (4.0 h payback): accepted; the print minigame gets a quality floor of ~0.3 (decided 2026-11-23)

## 2. Hustler, playable start to end

Debt and shark
- [x] Shark escalation on missed payments: cash taken, then a stolen car, then the printer; no game over (decided 2026-11-23)
- [x] Shark reminder a day before each installment (message; phone in milestone 7)
- [x] Win state for the layer: debt cleared, garage rented, printer owned; a summary panel with earnings by racket

Chop shop
- [x] Alley stripping: twice as slow as the garage, 60% value (heat comes with milestone 3)
- [x] Stripping takes time: five parts, 36 s each in the garage, the next starts while the player stays; walking away stops it
- [x] Lockpicking by hand: E sets pins in a sweeping window (3 pins junker, 4 mid); skill widens it
- [x] Haggling at the fence: opening offer, R pushes up to 3 times, he may walk off for an hour
- [x] Garage floor holds 2 stolen cars; work on a third there is refused
- [x] Hacking tool: the fixer sells it ($2,000, after 3 jobs, R); premium locks take 8 s to hack (F), then E
- [x] Re-VIN a car (8 min in the garage, R) and sell it whole at the dealer for 80% of its value

Counterfeit
- [x] Print minigame: paper, drying, aging set the quality (floor 0.3)
- [x] A finished batch tells every player, wherever they are (message; phone in milestone 7)
- [x] Printer visible in the garage once bought; its lamp burns while printing

Motel and time
- [x] Motel room in the world: rent it, sleep 20:00–05:00 to 07:00 (everyone at the motel in co-op), lost if unpaid
- [x] Day/night lighting from the sim clock (engine DayCycle); a new game starts at 08:00

Milestone check (plans/2-hustler.md "Done when")
- [x] Every verb has a hands-on step: lockpick, strip (stay by the car), haggle, print, hack
- [x] Balance report covers haggling, alley, print quality, hacking tool, re-VIN, the fixer, and passes
- [x] Accepted by Martin on 2026-11-23 ("continue"); the new-player playtest moves to milestone 6

Fixer (tutorial)
- [x] One fixer NPC who gives the first jobs and teaches each verb
- [x] Package runs: the fixer hands the package, deliver to a drop before the deadline, paid on arrival; once a day after the tutorial
- [x] Job list data (`scripts/sim/jobs.gd`)

## 3. Heat v1

- [x] Heat in the sim, per district, decaying daily (faster lying low); per player waits for lasting player identities
- [x] Heat per theft by tier (2/4/8), alley parts, dealer sales, poor fakes
- [ ] Witnesses: a theft seen by a pedestrian adds more (now a fixed 20% chance in the sim; real sight lines with milestone 4's pedestrians)
- [x] Police from the engine (`police/`, `wanted.gd`) chase at high heat; losing them clears the chase (landed with milestone 4)
- [x] Investigation steps: rumour → surveillance (unmarked car) → informant → raid (cars and parts taken, garage sealed 2 days)
- [x] Lower heat: lie low, bribe the shark's cop (R at the shark); scapegoat later
- [x] HUD shows heat, the investigation step, a sealed garage and the bribe price
- [x] Balance report includes heat: normal play never raided in 10 days, greedy raided by ~day 5

## 4. First district

- [x] Decide the district: a European modern city (Martin, 2026-11-23)
- [x] Ask the engine session for modern European buildings (2026-11-23; delivered in engine 0b774e9: perimeter block, motel, car wash, workshop, scrapyard, dealer)
- [x] Witnesses with real sight lines (from milestone 3): a theft is seen when one of the stealing player's townspeople is within 30 m with nothing of the world between; the host takes the player's word (co-op among friends). Worlds without townspeople keep the 20% roll
- [x] Police chases at high heat (from milestone 3): a theft seen at heat 50+ sends the engine's police after the thief; busted = 30% of dirty cash, the car, +10 heat, let go by the garage. Each player has their own police (others don't see them yet; host-run chases with milestone 9)

- [x] Procedural district from the engine's city tools instead of the greybox (`District`: the engine's modern blocks on the main road and avenue, a workshop as the garage, car wash, scrapyard, motel and car dealer; the pub is still the engine's old shop box)
- [x] Places from data: fence, shark, garage, motel, fixer, printer shop (`Places`, filled by `District` and `Greybox`)
- [x] Parked cars spread over streets, mix by neighbourhood (rich streets park premium cars): 78 kerb slots; sedans and vans on the main road, old cars on the side streets, premium on the avenue's north end. `CarSleeper` left out: its radii (300/360 m) put nothing to sleep in a 400 m district, and it follows one player; revisit with co-op streaming (4.7)
- [x] Pedestrians (engine population): 32 townspeople on the district's pavements, each player's own (not synced)
- [x] Save holds where stolen cars were left (save version 8: kind, seed and `[x, z, yaw]` per stolen car; older saves park them by the garage; a car left in a street slot takes the slot over on loading)
- [x] AI traffic (decided 2026-11-28: light traffic, run by the host): 8 cars in the main road's mix on the engine's lanes (`TrafficDriver`), sent to guests 20 times a second; lanes sit clear of the kerb parking. Carjacking needs no lock but is always seen. Not yet: smoothing on guests, replacing carjacked cars

## 5. Early Operator

- [x] Crew data: skill, loyalty, greed, nerve, record (`Crew`, save v9)
- [x] Hire the first worker ($100/day) to steal, strip or print at 30-60% of the player's pace by skill (C/H at the fixer). Not yet: workers as bodies in the world, a cut
- [x] Worker events: caught (bail or they talk), skims, wants a raise, walks out
- [x] Clean vs dirty cash in the sim and HUD; clean money buys more worker slots
- [x] First front: the car wash, $1,500 a night at 15% (save v10). Not yet: washing cars by hand for extra capacity
- [x] Hustler → Operator handover: the win screen sends the player to the fixer and the car wash
- [x] Balance: player doing a job personally always earns more (pillar 1). FAIL on player + 2 workers ≥ 1.5× solo (0.8×): heat brakes it, open question in ECONOMY.md

## 6. Vertical slice playtest

- [x] Build exports for Linux and Windows (`tools/build.sh`; `-- --save=<path>` for smoke runs)
- [x] Short how-to-play sheet for testers (`docs/playtests/TESTER-KIT.md`)
- [x] Session log written by the game (`user://sessions/*.jsonl`, default save only) and `tools/log_report.gd`
- [ ] 3 playtests of 3 h, notes in docs/ (needs Martin and testers: the builds and kit are ready)
- [ ] Rebalance from the logs and notes

## 7. Look and feel

- [x] ~~Toon/comic shading~~ ~~Realistic look instead (Martin, 2026-11-28)~~ Banknote-print low-poly look (Martin, 2026-12-02; DESIGN.md, Tech): `ArtStyle` restyles the engine's world at run time (palette-snapped textures, toon shading, print pass with district inks, outlines, hatching and a guilloche sky); people decimated to ~4k triangles and flat-shaded by `tools/people_lowpoly.py`
- [x] Print pass at LOW: crease outlines (the normal buffer, an extra pass without SSAO) only where SSAO is on; depth outlines, hatching and the grade stay
- [ ] Check the print pass on the UHD 620 at LOW (needs Martin's machine: only llvmpipe here)
- [x] Real HUD: cash, debt, due date, heat, stars, weapon, prompts (`Hud`); phone messages wait for 7.3
- [x] Phone UI for messages and jobs (Tab): the last 12 messages with times, the fixer's job and each heist's state and next prep
- [x] Sounds: the engine's Sfx was never in the tree (guns, steps, doors were silent); now it is, plus a till for money in, clicks on lock pins, metal knocks per part, stings for busted, killed and the layer won. Ambience beds and events (traffic hum, rain, crickets, birds, dogs) follow the clock and weather. Music: a car radio (Q: pop, brass, off) and a tense cue while wanted or mid-heist. Printer and cook loops (WorkSounds)
- [x] Weather (14.2): the engine's Weather, clouds (SkyLayers), rain streaks and wet, darker paving; the host's weather rides the view so guests see the same sky
- [x] Menu on Esc with a settings screen (14.3): mouse, volume, music, fullscreen, graphics quality; save and quit
- [x] Interaction prompts near the fence, shark, garage and cars ("F: sell"), from the same `_spot` check as F

## 8. Engine requests

- [x] Car registry and modern looks (CarSpecs.register, body bumpers, slim lamps, modern paint)
- [ ] Finger bones for MakeHuman people, when Come Up holds things (steering wheel first)
- [ ] Modern car silhouette (SUV / hatch shapes beyond the 1980s box), if the cars still look retro after the art pass
- [ ] Move the "act" key to InputBindings.register
- [?] First person in Come Up: design says third-person; the engine supports a V toggle
