# Come Up — Design Doc v0.1

Working title. Co-op (1–4) crime empire game, modern city, Godot 4.7.

## Pitch

Start as a nobody with a stolen car and a debt; end up running the city.
The game changes as you rise — from doing the work, to running it, to ruling.
Automation never replaces the player; it promotes them to a new layer of play.

## Pillars

1. **Promote, don't replace.** Every task you hand off opens a new layer of play. Doing a job personally always pays more.
2. **Money is the game.** Dirty vs clean cash, laundering, a money trail the police can follow.
3. **People, not machines.** Crew are characters with skill, loyalty, greed, nerve and a record.
4. **The city pushes back.** The bigger you get, the more heat, rivals and press. Late game gets harder, not emptier.
5. **Better together.** Co-op partners naturally split roles; solo is fully playable.

## Layers

### Hustler (0–5 h)
Third-person, solo, hands-on. Steal cars and strip them, print small batches of fake cash, run packages for a fixer
(fixer NPCs give jobs and double as the tutorial). Goal: pay off the debt, rent a first garage.

### Operator (5–25 h)
Up to three rackets at once. Workers do routine work. The player handles what workers can't:
big deals in person, risky deliveries, problems (raids, theft from within, a rival testing you), special contracts.
First front business (car wash / laundromat) for laundering.

### Boss (25 h+)
City map of districts. Hold territory through crews, protection money and bribes.
Lieutenants run districts and have their own ambitions — they can betray you.
Politics: bribe a police captain, a councilman, a judge. Rival organisations run their own AI (expand, attack, negotiate).
The player can still go into the field any time: heists, hits, high-stakes deals.

## Launch rackets

| Racket | Hands-on | Automated later |
|---|---|---|
| Chop shop | Steal cars (driving, lockpicking), strip parts, re-VIN | Thief crews, mechanics, export contracts |
| Counterfeit | Print, dry, age bills, quality control | Print shop with staff, distribution network |
| Smuggling / fencing | Buy stolen goods, haggle, delivery runs | Courier network, warehouses, port contacts |

Three different verbs: driving, crafting, trading. None is "grow and mix drugs".
Post-launch candidates: drugs, guns, gambling.

## Shared systems

- **Money** — Dirty cash pays crew and black-market goods. Clean money buys property, cars, upgrades.
  Laundering through fronts has a daily capacity. Large clean spending without cover raises tax-investigation risk.
- **Heat** — Per district and per player. Investigations progress: rumour → surveillance → informant → raid.
  Reduce by bribes, lying low, or handing the police a scapegoat.
- **Crew** — Each NPC has skills, loyalty, greed, nerve, record. Events: wants a raise, gets arrested
  (bail them out or risk them talking), poached by a rival, steals from you. The best become lieutenants.
- **Territory** — Each district has demand, police presence, rival presence. Holding it gives passive income and its contacts.
- **Reputation** — Street rep (fear/respect: contacts, crew) and city influence (corruption: unlocks the Boss layer).
- **Director** — Event system that keeps the late game alive: rival attacks, police operations, opportunities, market shifts.

## Co-op

- 1–4 players share one empire and one bank (clean + dirty).
- No fixed roles. In the Boss layer each player can personally run a district.
- Host-authoritative. Steam lobbies, invite-only.
- Networked from day one — retrofitting co-op is the classic solo-project killer.

## Tech

- Godot 4.7, GDScript, third-person camera.
- **Look: banknote print, low poly** (Martin, 2026-12-02; `scripts/world/art_style.gd`). The city is printed like
  money: each district is a denomination with its own ink (the Docks grey-blue, Old Town rust, the Suburbs green,
  Downtown gold), so rising through the city reads as rising in value. Shadows go to ink, light to cream paper;
  ink outlines, hatching in shade and guilloche lines in the sky. Dull colours fade into the print, strong ones
  (car paint, sirens, neon, signs, markers) keep theirs, so the eye goes to loot and danger.
  The city gains colour as street rank rises: a Nobody sees a drab print, a Kingpin nearly full colour.
  Cash in flashes the print to full colour with a gold glint, bigger for a bigger take.
  Loot glints: premium cars, the armoured van and shipments carry a slow gold rim.
  Night prints in moonlit blue ink, lifted enough to read the street, so warm lights and loot stand out.
  Wanted: the print's edges pulse siren red and blue, stronger with each star. Toon shading,
  palette-snapped textures, low-poly flat-shaded people (`tools/people_lowpoly.py`). Gameplay over fidelity:
  content stays cheap to make, and LOW stays light on integrated graphics.
- **The island** (Martin, 2026-12-08; plans/19-island-map.md, `scripts/world/world_map.gd`). The city stands in the
  south-east of a 3 km island with everything San Andreas loved in small: a beach and pier, a river with three
  bridges, a dam and reservoir, a mountain with a serpentine and a mast, a village, farms, woods, a harbour town
  and a dry badland with a quarry and an old airfield. Landmarks call from every road; the county keeps the
  nearest district's rules until it gets its own.
- Shared engine (`addons/engine`, extracted from Hradov '91): procedural city, cars, people, police, weather, audio.
  Everything generated in code, no bought asset packs.
- Godot high-level multiplayer over ENet (pattern from Outhold's co-op); Steam lobbies later via GodotSteam.
- **Simulation layer** in GDScript `RefCounted` classes (economy, crew, heat, territory, rival AI): runs on the host on
  a tick, unit-testable, can fast-forward. No nodes.
- **Presentation layer**: Godot scenes, NPCs, vehicles, UI read from the simulation.
- Content as data in code (rackets, items, NPC traits, events), like the engine's `CarSpecs`.
- Save = serialised simulation state (JSON), versioned from the first save.

## Scope cuts

- Not a shooter. Minimal combat: punch, intimidate, flee. Violence happens through decisions and crews.
- No more than 3–4 dense districts.
- No AI traffic in the prototype.
- No voice acting or cutscenes: text, a phone, characters.

## Roadmap (solo)

| Phase | Time | Done when |
|---|---|---|
| 0. Paper design | 2–4 wk | Economy model: income per hour per layer, break-even times (see ECONOMY.md) |
| 1. Prototype | 2–3 mo | Greybox block; steal car → strip → sell parts → money; 2 players networked |
| 2. Vertical slice | 6–9 mo | 1 district, Hustler + early Operator, chop shop + counterfeit, 3 workers, heat v1, save/load, co-op. Playtest: fun for 3 h? |
| 3. Systems | 6–9 mo | Smuggling, laundering, crew events, lieutenants, territory, 1 rival AI |
| 4. Boss layer | 4–6 mo | City map, politics, rival wars, director |
| 5. Content + polish | 6+ mo | 3–4 districts, art pass, audio, fixer tutorial |
| 6. Release | — | Steam page ~1 year before EA → demo at Next Fest → Early Access |

Realistic to Early Access: 2.5–3.5 years. Option: ship EA with Hustler + Operator, add Boss as a major update (saves ~1 year).
