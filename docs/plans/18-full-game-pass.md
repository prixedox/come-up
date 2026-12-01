# 18. Full-game pass

Researched and planned 2026-12-01 (genre research plus code, UX, progression and activity audits).
Each task is one agent's work in its own worktree, merged into main one at a time.
Wave 0 is the two frameworks (sim modules, world job registry); later waves build on them.

## Vision

After these 50 tasks, Come Up is a 40+ hour co-op crime sandbox with an arc from debt to running the city. Two framework pieces let content grow as new files instead of edits to the 100 KB main.gd: a sim module registry (SimModule, with its state saved under state.ext) and a world job registry (WorldJob plus ExtraPlaces). A street rep ladder of 10 ranks runs across the whole game. Heat is tracked per district. Each player keeps a profile and skills that grow with use. A director deals a deck of timed opportunities and threats every day. Heists have quiet, loud and con approaches with rolled modifiers, crew in driver, hacker and gunman roles, stealth guards and shared host-run enemies that every co-op player fights. The world gets a minimap, a full map, a tracked objective with an edge marker and a GPS route, and a phone with apps: Messages, Jobs, Crew, Bank, City, Customers, Loans and Heists. The drug loop gets regular customers with cravings, stacked mixes with traits, market saturation, lab upgrades and fires. New rackets: gun running, protection rounds, loan-sharking, a fight ring, street cons, driving gigs and business upgrades. New heists: a pharmacy, a cargo truck, a rebuilt bank, quiet jeweller and club finales, a showroom convoy and a cash depot. The late game fights back with rivals that have named bosses (they can be broken and replaced), turf wars fought in person, a slow task-force case file, a paper trail and audits, informants, and owned safehouses as raid targets. Garages, mods and outfits give money somewhere to go. Act 2 of the story ends in one of three endings. Kingpin goals, achievements and prestige restarts follow it. The game finishes with onboarding, toasts and a morning report, compact HUD widgets, input glyphs, accessibility options and rebinding, denser traffic, a full balance pass and current docs.

## Wave 1

### sim-modules: Sim module registry, ext save block and generic gigs

Goal: new sim systems become new files with one registration line, not edits to hustler_sim/ops/state.
1) scripts/sim/sim_module.gd: class_name SimModule extends RefCounted with overridable methods and empty defaults: key()->String, fresh()->Dictionary, read(d: Dictionary)->bool (validate a loaded block, true if usable), ops()->Array[String], apply(sim: HustlerSim, name: String, op: Dictionary)->String ("" applied, else reason), on_op(sim, op) (after ANY applied op), minute(sim), new_day(sim), view(sim)->Dictionary. Helper: static func data(sim, key)->Dictionary returns sim.state.ext[key], creating it from fresh() if missing.
2) scripts/sim/sim_modules.gd: class_name SimModules. static func all()->Array[SimModule] returns a cached list built from one function body `[Gigs.new()]`; later tasks add one entry each. Also ops(), owner_of(op_name), new_day(sim), minute(sim), on_op(sim, op), view(sim)->{key: module.view(sim)}, read_ext(d)->Dictionary (drop blocks whose read() fails, push_warning).
3) Hooks (only these lines): hustler_state.gd: `var ext := {}`; to_dict adds `ext = ext.duplicate(true)`; from_dict: `if not d.has("ext"): d.ext = {}` then `s.ext = SimModules.read_ext(d.ext)` if it is a Dictionary. Do NOT bump VERSION. hustler_sim.gd advance(): call SimModules.minute(self) once per minute. _start_new_day(): call SimModules.new_day(self) after Empire.new_day. hustler_ops.gd: in apply(), when the op name is not in OPS but is in SimModules.ops(), route it to the owning module. After a successful apply, call SimModules.on_op(sim, op) beside Empire.on_op. main.gd _sim_view(): add `ext = SimModules.view(sim)`.
4) First module, scripts/sim/gigs.gd (class_name Gigs extends SimModule, key "gigs"). A data-driven side job: const LIST := {} that later tasks fill. Each entry: {name, pay_min, pay_max, pay_clean: bool, heat, cooldown_minutes, rep, racket (for _earn), needs (optional state predicate name)}. Ops: gig_start {gig} records {gig, started} and refuses on cooldown or if another gig is active. gig_finish {gig, clean 0..1, extra: Dictionary} pays roll(pay_min,pay_max)*clean dirty (or clean cash if pay_clean), adds heat via sim._add_heat, emits {ev="gig_done", gig, pay}, and sets cooldown_until. gig_fail {gig} emits gig_failed. Add one test entry "test_gig" behind a const flag only in tests (inject via a static var LIST override, not shipped data).
Co-op: ops already go host-only through Net.request_op.

New files: `scripts/sim/sim_module.gd`, `scripts/sim/sim_modules.gd`, `scripts/sim/gigs.gd`, `tests/unit/test_sim_modules.gd`, `tests/unit/test_gigs.gd`
Touches: `scripts/sim/hustler_state.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`, `scripts/main.gd`

### world-job-registry: WorldJob registry and ExtraPlaces for new activities

Goal: a new activity becomes one new *_job.gd plus one register line in main.gd.
1) scripts/world/world_job.gd: class_name WorldJob extends Node. var main: Main. Virtuals with defaults: setup(game: Main), spot(at: Vector3)->String (a job-local spot id or ""), act(spot_id), second(spot_id) (G), prompt(spot_id)->String, busy()->bool (mid-job: blocks saving/sleep like _tense), phone_lines(view: Dictionary)->Array[String], event_text(e: Dictionary)->String ("" if not ours), on_net_event(e: Dictionary)->bool (replicated events from apply_event fallthrough).
2) main.gd: `var jobs: Array[WorldJob] = []` and func register_job(job: WorldJob) (add_child, setup). _spot(): ask jobs first in registration order and return "job:%d:%s" % [index, id]. Parse that prefix in the act() match, the second_action() match and the _prompt() match. _tense()/the busy line near 2260: OR with jobs.any(busy). phone_jobs(): append each job's phone_lines(view). _show_sim_events(): in the default branch, ask jobs' event_text and then EventTexts. apply_event(): unknown ev goes to jobs' on_net_event.
3) scripts/world/event_texts.gd: class_name EventTexts, const LIST := {ev_name: "format string with {key} placeholders"}, static func text(e)->String using String.format(e). Modules without a world job add their message lines here.
4) scripts/world/extra_places.gd: class_name ExtraPlaces, const LIST := {id: {district, kind ("shopfront"|"yard"|"kerb"|"door"), label, mark: bool}}. Places gets `var extra := {}` (id -> Vector3). district.gd _make_places resolves each entry deterministically: a seeded pick from that district's facades or lots, never within 12 m of an existing place. greybox.gd puts them on a 40 m ring. HustleDressing.add marks entries with mark=true using their label.
5) As proof, migrate MallJob and GalleryJob to extend WorldJob and register them. Remove their 4-5 special branches each from main.gd. Behaviour must stay identical.
No sim changes.

New files: `scripts/world/world_job.gd`, `scripts/world/event_texts.gd`, `scripts/world/extra_places.gd`, `tests/unit/test_world_jobs.gd`
Touches: `scripts/main.gd`, `scripts/world/places.gd`, `scripts/world/district.gd`, `scripts/world/greybox.gd`, `scripts/world/hustle_dressing.gd`, `scripts/world/mall_job.gd`, `scripts/world/gallery_job.gd`

### district-heat: Heat per district with police response by district

Make heat per district, as the docs already claim.
State: hustler_state.gd adds `var heat_by := {}` (district -> int 0..100). Save it as heat_by. For old saves without it, fill every Districts.LIST key with the old `heat`. Keep `heat` as a derived field: after every change, set heat = max(heat_by values) so investigation, bribe_price and existing tests keep working. No VERSION bump.
Sim: add `var op_district := ""` to HustlerSim. HustlerOps.apply sets sim.op_district = op.get("district", "") when that is a valid Districts key. Change the signature to `_add_heat(amount, district := "")`: an empty district uses op_district, else "old_town". The district gets the full amount. Investigation steps on the max. Daily decay in _start_new_day runs per district: decay% x 1.0, but 1.5x in a district with no crime that day, so track `crime_in := {}` per day. bribe() lowers every district by the current amount. _raid() sets every district to heat_after_raid. Districts.LIST gains `police`: old_town 1.0, downtown 1.4, docks 0.6, suburbs 1.2. Scale _add_heat by it: amount * police, rounded, at least 1.
Presentation: main.gd host_op stamps op.district = District.district_at(peer position, or the host player's position) if missing. The greybox uses "old_town". The HUD heat bar shows the heat of the district the local player stands in: view.heat_by[district]. The label reads "Heat 34 (Downtown)". _add_police / wanted handling in main.gd: in a district with police factor f, wanted stars decay f times slower (scale the existing timer).
Do not edit empire.gd. The director keeps calling _add_heat(8), which now lands on op_district/old_town; a W2 task retargets it.

New files: `tests/unit/test_district_heat.gd`
Touches: `scripts/sim/hustler_state.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`, `scripts/sim/districts.gd`, `scripts/main.gd`

### player-profiles: Lasting player identity and per-player profile block

Ground work for per-player skills, outfits and stats. Each install gets a stable id: a random 16-hex string kept in user://settings.cfg under [player] id=..., created on first launch. It also has a display name, default "Player" plus the last 4 hex characters, editable later.
Net: when joining, the guest sends {id, name} in a 'hello' rpc. The host keeps `Net.profiles: {peer_id: {id, name}}` and its own entry for peer 1. Main.host_op stamps op.player = profile id of the requesting peer before HustlerOps.apply (never trust a guest-provided player field: overwrite it).
Sim: hustler_state.gd adds `var profiles := {}` (id -> {name, joined_day}). Save it as profiles, default {} for old saves, no VERSION bump. Add HustlerSim.profile(id)->Dictionary that creates the entry on first use. HustlerOps.apply calls sim.profile(op.player) when op has a valid player (String, 1..32 chars).
View: main._sim_view adds players = {id: name} for connected peers. Main exposes `my_profile_id`.
The co-op status line in the HUD shows partner names instead of peer numbers.
The offline host uses its own id.

New files: `scripts/net/profile.gd`, `tests/unit/test_profiles.gd`
Touches: `scripts/net/net.gd`, `scripts/main.gd`, `scripts/sim/hustler_state.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`

### street-rep: Street rep and 10 ranks with unlocks

New scripts/sim/rep.gd (class_name Rep, static only). state.rep is an int on hustler_state.gd, saved as rep, default 0, no VERSION bump.
Ranks (const RANKS, thresholds -> title): 0 Nobody, 100 Lookout, 300 Runner, 700 Hustler, 1500 Earner, 3000 Fixer's pick, 6000 Shot caller, 12000 Underboss, 24000 Boss, 50000 Kingpin. Add Rep.rank(sim)->int (0-9), title, and next_at.
Gains, in Rep.on_op(sim, op), called from HustlerOps.apply beside Empire.on_op on success:
- every applied op that earns money: the hook reads sim.state.earned before and after, so it wraps around the apply. Gain is +1 rep per $100 earned.
- heist_finish: +40 + take/250.
- shakedown: +30. raid_beaten: +60. contract_done: +50. race_won: +20. contraband_drop: +10. story mission completion: +25 x (mission index + 1); listen for the story_done event in sim.events.
Losses: busted -50, hospital -20, job_failed and contraband seized -10.
Rank up emits {ev="rank_up", rank, title}.
Unlocks (const UNLOCKS, rank -> list of keys), checked through Rep.allows(sim, key):
- rank 2: crew_slot_2
- rank 3: weapons_tier_2 (smg, shotgun)
- rank 4: crew_slot_3, halo needs rank 4 besides unlock_cooks
- rank 5: weapons_tier_3 (rifles, sniper)
- rank 6: lmg, crew_slot_4
- rank 7: tier2_heists
Wire the gates with one line each: buy_weapon refuses "You need to be known as X first" via a Rep.weapon_rank(id) table; buy_crew_slot caps by rank; start_cook halo. hustler_sim.story_met accepts met strings of the form "rank:N".
Presentation: main._sim_view adds rep, rank, rank_title and next_at. The HUD shows a status line "Runner 412/700". EventTexts are not available yet, so add a 'rank_up' branch in _show_sim_events: "Word on the street: you're a Runner now."

New files: `scripts/sim/rep.gd`, `tests/unit/test_rep.gd`
Touches: `scripts/sim/hustler_state.gd`, `scripts/sim/hustler_ops.gd`, `scripts/sim/hustler_sim.gd`, `scripts/main.gd`

### director-deck: Director as a weighted deck of cards and timed opportunities

Replace Empire._director's body with one call: Director.deal(sim). New scripts/sim/director.gd (class_name Director). state.director = {cooldowns: {card: day}, live: [opportunity...], seen: int} on hustler_state, saved, default for old saves, no VERSION bump.
CARDS const: id -> {weight, min_day, cooldown_days, needs (a string key checked in Director.eligible: "layer_won", "has_flat", "dealer", "rival_angry", "heat_low", "heat_high"), kind}. Kinds:
- market (the existing market shift)
- heat (the existing police op +8)
- opportunity: a timed job matched like Story missions: {op, when, count, pay, hours}. Reuse Story.counts(m, op) for matching.
- event: emits an ev and an optional state flag for modules.
Ship 14 cards:
- market shift (20)
- police operation (12)
- quiet day (20)
- festival downtown: neon and halo x1.4 in downtown for 2 days (6)
- ingredient shortage: cook ingredients x1.5 for 3 days; store it in state.director.mods, read by start_cook with one line (6)
- VIP order: sell 20 neon units in downtown within 18 h for +$2,500 (8, needs has_flat)
- rush crate: 2 contraband drops in 12 h, +$1,200 (6, needs met dorn)
- collector's car: export_car within 24 h, +$1,500 (6)
- witness job: contract_done within 24 h, +$2,000 (5)
- street race purse: race_won within 12 h, +$800 (6)
- hot tip: heist_finish of any heist within 3 days, +20% of take as bonus (4)
- clean-up: no crime for 24 h (track crime_today) pays heat -15 (5, needs heat_high)
- crew family debt: pay $800 via op director_pay within 2 days or the worker's loyalty -0.15 (5)
- stolen car flagged: one stolen car loses 20% value unless sold within 24 h (5)
Opportunity completion: Director.on_op from HustlerOps.apply (one line) emits {ev="opportunity_done", card, pay} and pays. Expiry runs in a Director.minute(sim) call from advance (one line), emits opportunity_expired. At most 3 live at once.
Add op director_pay to HustlerOps.OPS.
View: main._sim_view adds opportunities = live list with card name, brief, pay and due minute. phone_jobs lists them. _show_sim_events texts for opportunity_new, opportunity_done and opportunity_expired.
Later tasks append cards to CARDS.

New files: `scripts/sim/director.gd`, `tests/unit/test_director.gd`
Touches: `scripts/sim/empire.gd`, `scripts/sim/hustler_state.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`, `scripts/main.gd`

### heist-approaches: Heist approaches, rolled modifiers and target hardening (sim)

heists.gd adds per heist `approaches` (missing means only "loud"). Each approach is {name, take_mult, heat_mult, extra_preps: [], optional_preps: []}.
- jewels: quiet {take 1.0, heat 0.5, extra_preps ["photos"]}, loud {take 0.85, heat 1.0}
- club: quiet {1.0, 0.6}, loud {0.8, 1.3}
- gallery: quiet {1.0, 0.6}, loud {0.6, 1.2}
- bank: quiet {1.0, 0.6, extra ["back_door"]}, loud {0.9, 1.4}, con {1.1, 0.4, extra ["inspector_papers"]}
- van, store, shipment, mall: loud only for now
New PREPS:
- photos: "Photograph the camera, back door and safe"
- back_door: $1,500, "The cleaner's key to the staff door"
- inspector_papers: $4,000
Optional preps with effects: getaway_tuned (keep heat x0.8); guard_bribe ($1,000, mods: no extra_guard); long_timer ($800, timer x1.3).
MODIFIERS const, rolled on planning, 0-2 per run: extra_guard (25%), short_timer x0.75 (20%), bonus_haul take x1.25 (15%), rain (15%, police slower), patrol (15%, +1 star at start), jumpy_crew (10%, a crew member may bolt).
New op heist_plan {heist, approach}. It refuses an approach not listed, refuses the same approach as last_approach ("They'll expect that. Try it another way.") unless only one exists, and refuses while preps are in progress. It stores state.heists[id] = {..., approach, mods: [...], last_approach}. The plan defaults to "loud" when the finale runs unplanned.
next_prep and heist_blocker include extra_preps for the chosen approach. finish_heist multiplies the take by approach take_mult * mods, heat by heat_mult, then clears approach and mods. Hardening: state.heists[id].hits counts finishes in the last 14 days. Each repeat raises take_max by 15% (cap +60%) and lowers min_heat_free by 5, decaying back 1 step per 7 quiet days.
View: main._sim_view adds heist_plans = {id: {approach, mods}}.
UI hook (small): G at a heist's mark with no prep started cycles the approach by sending heist_plan. Add this as one branch in main.second_action keyed by the existing heist spot names. The prompt shows "G: plan it quiet".
World jobs keep their current behaviour; W2 tasks read the plan.

New files: `tests/unit/test_heist_approaches.gd`
Touches: `scripts/sim/heists.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`, `scripts/main.gd`

### rival-ai-moves: Rival AI: truce offers, hits on dealers and workers, pushes into your ground

empire.gd, only _rival_turn, _hit and new helper functions.
1) Truce offer: when a rival's control is below 30 in every district it contests, and no truce is live, 25%/day it emits {ev="truce_offer", rival, tribute}. The tribute is $1,500 clean that THEY pay you: op truce_accept {rival} adds clean cash and sets truce_until +7 days. Ignored, the offer lapses in 2 days (state.rivals[r].offer_until).
2) _hit picks among 4 moves by weight:
- raid (existing, 40)
- rob a corner dealer: a crew member on task deal in a district the rival contests. Reuse the dealer_robbed event/logic at hustler_sim _corner_sale. Loses the dealer's carried units and up to $400 (25).
- beat a worker: a random worker is benched (benched_until = now + 2 days, skips _work), loyalty -0.05; event worker_beaten (20).
- loot (existing fallback, 15).
3) Push: if a crew-held district (Empire.holds) has no lieutenant, a rival with anger >= 30 pushes there instead of its own weakest, moving RIVAL_EXPAND+2 from crew to rival.
add benched_until to crew dicts via Crew.from_save with default -1, so no migration is needed. hustler_sim._work: one-line early return when benched.
Ops: add truce_accept to HustlerOps.OPS (one line plus a match branch calling Empire.truce_accept).
main: texts for truce_offer ("The Kings want peace: $1,500 and a week's quiet. Answer at their front, G."), worker_beaten and dealer_robbed (if missing). G at the rival's front while an offer is live sends truce_accept: a small branch in second_action.

New files: `tests/unit/test_rival_moves.gd`
Touches: `scripts/sim/empire.gd`, `scripts/sim/crew.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`, `scripts/main.gd`

### host-enemies: Host-run shared enemies and shared hits (co-op 9.5)

New scripts/world/host_enemies.gd: class_name HostEnemies extends Node, created once by main (main.enemies).
API:
- spawn(spec: {id: String, seed, at: Vector3, weapon: StringName, tough: bool, health: float, group: String}) -> Pedestrian, host only. Guests get a replicated puppet.
- group(name) -> Array
- clear(group)
- alive(group) -> int
- signal downed(id, group, by_peer)
Replication: the host broadcasts {ev="enemy_spawn", spec} and, at 10 Hz, {ev="enemy_states", list: [[id, pos, yaw, aiming, health]]} through Net.broadcast. It also broadcasts enemy_down and enemy_clear. Guests interpolate puppets at 10 Hz (lerp 0.1 s) and show the aim and the down pose.
Hits: on a guest, the local hitscan on a puppet sends op {op="hit", enemy, damage} via Net.request_op. main.host_op handles "hit" before HustlerOps, like "shot": it checks the enemy exists, is alive and is within 120 m of that peer's last state, clamps damage to the weapon's WeaponSpecs damage, then applies it. Extend _on_fired/_relay_shot (main.gd ~914-944) so a guest's result collider that is an enemy puppet routes to the 'hit' op.
Enemies on the host target the nearest player body: the host player or a puppet.
Convert FrontGuards, RaidJob and HitJob to spawn through HostEnemies (group per job), and remove their 'shortcut:' per-player comments. A late joiner gets the live enemies in Main.snapshot().
Add a coop_check step in tools/coop_driver.gd/coop_probe.gd: the host spawns a test enemy, the guest shoots it via a 'hit' op, and the host and the guest both see it down.

New files: `scripts/world/host_enemies.gd`, `tests/unit/test_host_enemies.gd`
Touches: `scripts/main.gd`, `scripts/world/front_guards.gd`, `scripts/world/raid_job.gd`, `scripts/world/hit_job.gd`, `tools/coop_driver.gd`, `tools/coop_probe.gd`

### stealth-kit: Reusable stealth kit: guards with view cones, cameras, detection meter

New presentation helpers, with no sim changes and no edits to existing jobs. Later heists use them.
1) scripts/world/stealth_guard.gd (class_name StealthGuard extends Node3D). It builds a BodyMesh(seed) and walks a list of patrol points at PACE 1.3 m/s, pausing 2 s at each. View: SIGHT 8 m, a 55-degree half cone, a ray check against a supplied PhysicsDirectSpaceState for walls. A detection meter 0..1 rises 0.6/s in plain view, 1.5/s within 3 m and 0.3/s when the target is crouched or in shadow (a flag passed in). It decays 0.25/s. States: idle, suspicious (>0.35: turns toward the last seen point), searching (>0.7: walks there), alarm (1.0: emits signal alarm).
2) scripts/world/stealth_camera.gd (class_name StealthCamera): it sweeps +-50 degrees over 6 s, SIGHT 12 m, and feeds the same meter at 0.8/s. disable() comes from a hack or cut-wire prompt.
3) scripts/world/stealth_run.gd (class_name StealthRun extends Node): it owns the guards and cameras of one heist, sums the alarm, and holds `radio_answers := 2`. When a guard is taken down quietly (melee knock_down while his state is not alarm), his radio check comes 20 s later. Answering with F within 6 s uses one answer; failing raises the alarm. It also tracks undetected_seconds for skills and the clean score, and setup_random(candidates: Array, rng) picks 2-of-4 camera spots and guard routes so each run differs.
4) scripts/world/detect_meter.gd: a small Control arc above the HUD action line that shows the highest meter value with colours: white, then yellow, then red.
Co-op: StealthRun runs on the host. The meter and alarm state are broadcast via Net as {ev="stealth", run, meter, alarm}, and guests render them.

New files: `scripts/world/stealth_guard.gd`, `scripts/world/stealth_camera.gd`, `scripts/world/stealth_run.gd`, `scripts/world/detect_meter.gd`, `tests/unit/test_stealth.gd`

### city-map: Minimap and full city map with icons and territory

1) scripts/world/map_data.gd (class_name MapData, RefCounted): it builds once from District.layout() (or Greybox.places() in the greybox): road polylines from Main.lanes (LaneGraph) and block rects. ICONS const: Places field -> {glyph letter, colour, category}. Categories: contacts (fixer, shark, dorn, payphone, agent), shops (guns, dealer, store, fence, motel), rackets (garage, flat, front, chop, export, race), heists (store, jewels, warehouse, club, mall, gallery, bank), city (city_hall, fronts). Add static func add_source(c: Callable) for later tasks: c(view) -> Array of {pos, glyph, colour, category, label}.
2) scripts/world/minimap.gd (Control, 200x200, bottom-left, 120 m radius, rotates with the camera yaw). It draws roads into a cached ImageTexture (1 px = 1 m, built once), then icons within the radius, clamped to the rim for the tracked target if one is set. It also draws the player arrow, partners (Main.puppets, cyan), police cars (Main.dispatch, red blink), and stolen cars (meta 'stolen', orange). It refreshes at 15 Hz.
3) scripts/world/city_map.gd (full screen, opens on action 'map' = KEY_M and on pad Select; add both to Main.GAME_KEYS and Pad.bind). It pauses offline like PauseMenu, never online. It shows the whole city with pan (drag or right stick) and zoom (wheel, 0.5-4x). Districts are shaded by view.territory: crew green, rival red, alpha by control/100, with a legend of the 5 categories that toggle. A click sets main.custom_pin (Vector3) with a pin icon; a second click on it clears it.
Add the minimap and city map to main.overlay in _ready (a few lines). Read the view only; no sim changes.

New files: `scripts/world/map_data.gd`, `scripts/world/minimap.gd`, `scripts/world/city_map.gd`, `tests/unit/test_map_data.gd`
Touches: `scripts/main.gd`, `scripts/world/pad.gd`

### objective-tracker: Tracked objective, screen-edge waypoint marker and beacon

1) scripts/world/objective.gd (class_name Objective, RefCounted, static). candidates(main, view) -> Array of {pos: Vector3, label, kind (job|hit|heist|story|pin), due: int minute or -1}, built in priority order:
- active package (main._drop())
- contraband (main._crate_drop())
- contract (HitJob spot)
- raid target (RaidJob spot)
- live director opportunities with a pos, if present in view
- the next heist prep's place: a const map prep -> Places field, e.g. van_route -> bank, casing -> jewels, inside_info -> warehouse, disguise/keycard -> club, alarm_code/box_van -> mall, floor_plan -> gallery, getaway_car -> garage, inside_man/thermal_drill -> bank
- the next story mission's place: a const map contact -> Places field (ruth -> flat, kovac -> payphone, dorn -> dorn)
- main.custom_pin if set
Also add static func add_source(c: Callable) for later tasks.
main.tracked_index cycles with a new action 'track' (KEY_T / pad d-pad right). If unset, use the first candidate.
2) scripts/world/waypoint_marker.gd (Control on main.overlay): it projects the tracked pos with camera.unproject_position, clamps to a 40 px screen margin and flips when behind the camera, then draws a chevron with the distance ("230 m"). A top-centre line shows "Drop the package  230 m NE  by 14:00" with a compass direction from the bearing.
3) scripts/world/beacon.gd (class_name Beacon, Node3D): a tall unshaded additive cylinder 0.6 m x 60 m. Colour by kind: job yellow, hit red, heist blue, story green, pin white. It fades in under 30 m. Place one at the tracked objective. Do NOT edit hit_job.gd; it keeps its own beacon for now.
Presentation only.

New files: `scripts/world/objective.gd`, `scripts/world/waypoint_marker.gd`, `scripts/world/beacon.gd`, `tests/unit/test_objective.gd`
Touches: `scripts/main.gd`, `scripts/world/pad.gd`

### phone-apps: Interactive phone with apps and a saved inbox

Rebuild scripts/world/phone.gd as an app phone. Tab opens it. While it is open it frees the mouse (Input.MOUSE_MODE_VISIBLE), takes pad focus and blocks player look. It does not pause online.
Layout: an app bar on top and a ScrollContainer body.
API: Phone.add_app(id, title, build: Callable(view) -> Array of rows). A row is {text, colour?, op?: Dictionary, button?: String, track?: Vector3}. A row with op shows a button that calls Net.request_op(op), so co-op stays host-authoritative. A row with track sets main.custom_pin.
Built-in apps:
- Messages: the saved inbox grouped by sender, newest first.
- Jobs: main.phone_jobs() lines.
- Crew: view.crew rows with task and corner, plus buttons 'Bail', 'Raise' and 'Assign next task' that send the same ops as crew_action and hire_action.
- Bank: dirty, clean, debt and due day, wash capacity, laundering, and a 'Launder $500' button (op launder).
- City: BossDesk.city_lines(view).
Saved inbox: hustler_state.gd gets `var inbox: Array = []` of {minute, sender, text}, capped at 60 and saved, with default [] for old saves. No VERSION bump. Add an op 'note'? No: the inbox is filled on the host in main._show_sim_events. Wherever an event becomes text, also call sim.state.inbox.append({minute, sender, text}) through a helper main._log(sender, text), and replicate it via the view (last 60). Senders: 'Fixer', 'Shark', 'Ruth', 'Kovac', 'Dorn', 'Street' (default). Main.inbox (the in-memory list) is replaced by view.inbox.
Keep a pure static Phone.format_rows for tests.

New files: `tests/unit/test_phone.gd`
Touches: `scripts/world/phone.gd`, `scripts/main.gd`, `scripts/sim/hustler_state.gd`

### crew-bodies: Crew as bodies in the world

New scripts/world/crew_bodies.gd (Node, built like HustleDressing.stand). It reads view.crew. Extend main._sim_view's crew entries with seed and benched (benched defaults false when the key is missing) and corner (already there).
Placement:
- strip/steal workers: at the garage door, offset 1.5 m per worker
- print: beside places.printer
- deal: at a corner spot per district. Add Places.corners: {district: Vector3}, chosen in district.gd at a busy pavement node near each district centre; greybox puts them 25 m from the fixer.
- lieutenants (view.territory[d].lieutenant_name): at the corner of the held district, 3 m from the dealer
- unassigned: on the motel steps
Hide a body while its worker is jailed, benched or on a heist (task heist*). The body is a Pedestrian (not hostile) with BodyMesh seed = the crew seed, idle with a slight sway, facing the street. A Label3D name tag shows within 15 m.
Interaction: _spot returns 'crew_body' within 2 m of one. F shows that worker's line ("Nico: 12 units left, $340 on me") and selects them as main._shown_worker. C at the body then cycles their task, the same as the fixer's crew_action. Keep this to a small branch in main.gd act/prompt/_spot.
All players see the same bodies because the view is synced. Rebuild only when the crew list or tasks change: compare a hash.

New files: `scripts/world/crew_bodies.gd`, `tests/unit/test_crew_bodies.gd`
Touches: `scripts/main.gd`, `scripts/world/places.gd`, `scripts/world/district.gd`, `scripts/world/greybox.gd`

### coop-check-fix: Make tools/coop_check.sh reliable after the full suite

LOOP_PROMPT.md 'Where it stopped' item 1: coop_check fails at random when run straight after tools/test.sh but passes alone. Investigate first, then fix. Check:
- user:// saves and settings left by tests beside the probe saves: give the probes their own user data dir via --user-data-dir or a save_path override
- the ENet port reuse or TIME_WAIT: use a random port in 24000-24999 passed by argument to host and guest
- leftover godot processes: kill by pid from the script, plus a trap on EXIT
- stale session logs
- ordering races in host/guest/rejoin: poll for readiness markers in the logs with a timeout instead of sleeping
Scope: tools/coop_check.sh, tools/coop_driver.gd, tools/coop_probe.gd, and scripts/net/net.gd only if a port parameter is needed. Add tools/coop_soak.sh: it runs tools/test.sh then coop_check.sh N times (default 5) and prints pass/fail counts.
Done when the soak passes 5/5 locally. Record the result in docs/LOOP_PROMPT.md 'Where it stopped'.

New files: `tools/coop_soak.sh`
Touches: `tools/coop_check.sh`, `tools/coop_driver.gd`, `tools/coop_probe.gd`, `scripts/net/net.gd`, `docs/LOOP_PROMPT.md`

## Wave 2

### customers: Regular customers with cravings, orders, trust and referrals

scripts/sim/customers.gd (class_name Customers extends SimModule, key "customers"; one line in SimModules). The pool is 24 generated townspeople, 6 per district. Names come from Crew.FIRST_NAMES plus a surname list in this file (original, 20 surnames). Each is {id, name, seed, district, fav product, min_quality 0.2-0.7, budget units 3-12, craving 0..1, trust 0..1, regular: false, lost: false, next_order_minute}.
Meeting: a hand-to-hand deal with a customer's body makes them a regular (op customer_deal {customer, product, units}; the units come from stock). Pay is street price x (1.1 + 0.3 x trust).
Each deal: craving +0.25. Trust +0.1 if the quality is >= min_quality, -0.2 otherwise. Craving fades 0.08 per day.
Orders: in new_day, each regular with craving >= 0.5 schedules an order at a random hour. It emits {ev="customer_order", customer, product, units, place (an ExtraPlaces-free spot: one of places.drops index), due = now + 120 min} and stores it in the block. Fulfilling it on time pays x1.3 and trust +0.1. Missing it gives trust -0.25. At trust < 0.1 the customer is lost.
Referral: trust >= 0.75 and 5 deals unlock a new customer in another district, emitting customer_referral. Suburban halo buyers have budget 6-10.
Undercover heat: a deal with a customer is never undercover. That is the reward for regulars.
Corner dealers: op customer_assign {customer, crew_id} gives the customer to a deal worker. That worker's _corner_sale then sells +20% units, via a one-line hook in hustler_sim._corner_sale calling Customers.dealer_bonus.
World: scripts/world/customer_job.gd (WorldJob) spawns the ordering customer's Pedestrian at the drop place during the window. F there sends customer_deal. The phone app 'Customers' (Phone.add_app) lists the regulars with craving bars, trust and fav product, plus an 'Assign to dealer' button. Objective.add_source adds live orders. EventTexts: customer_order, customer_lost, customer_referral.

New files: `scripts/sim/customers.gd`, `scripts/world/customer_job.gd`, `tests/unit/test_customers.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, phone-apps, objective-tracker

### player-skills: Per-player skills that grow by use

scripts/sim/skills.gd (class_name Skills extends SimModule, key "skills"). Stored per profile id: {id: {skill: count}}. Practice comes from on_op using op.player:
- cooking: +1 per cook
- haggling: +1 per push
- driving: +1 per race_won, contraband_drop or export_car
- stealth: +1 per heist_finish with clean >= 0.9
- shooting: +1 per shakedown, raid_beaten or contract_done
- dealing: +1 per sell_drug op
Levels 1-5 at counts 0/10/30/70/150 (cooking: 0/5/15/35/70). Effects, read through Skills.level(sim, player, skill):
- cooking: the cook minigame window widens 6% per level above 1. Main passes the level to CookMinigame.new via a new optional param `assist := 0.0`, one line in cook_minigame.gd scaling its window.
- haggling: the fence walk-off chance x(1 - 0.1 x (lvl-1)) and offer +2% per level, via a one-line hook in hustler_sim.push_fence/offer taking sim.op_player. Add `var op_player := ""` set in HustlerOps.apply.
- driving: race_job time bonus +1.5 s per level (read in race_job.gd).
- stealth: StealthGuard and GalleryJob sight -0.5 m per level (pass a mult).
- dealing: undercover chance x(1 - 0.08 x (lvl-1)) in sell_drug.
- shooting: if the engine Arsenal exposes spread or sway publicly, scale it from main. Otherwise add an engine request line in docs/plans/8-engine-requests.md and show the level only.
Event skill_up {player, skill, level}, with text via EventTexts. View: ext.skills is returned only for the viewer's profile? No: the view holds all profiles, and the HUD/phone shows main.my_profile_id's levels. Add a Phone app 'Me' listing the skills with bars.

New files: `scripts/sim/skills.gd`, `tests/unit/test_skills.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_ops.gd`, `scripts/world/cook_minigame.gd`, `scripts/world/race_job.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, player-profiles, stealth-kit

### crew-roles: Heist crew roles (driver, hacker, gunman), skill growth and crew at the finale

crew.gd: SKILLS adds "hack" and "shoot". from_save defaults missing ones to 0.5, and generate rolls them like the others. TASKS replaces "heist" with "heist_driver", "heist_hacker" and "heist_gunman"; from_save maps old "heist" to "heist_gunman".
hustler_sim.heist_crew returns a role-keyed dict, and finish_heist applies it per role instead of the flat (drive+nerve)/2 bonus:
- driver: heat x(1 - 0.35 x drive), and the getaway_car prep counts as done when a driver is assigned with drive >= 0.6
- hacker: no sim effect beyond the cut. The world reads the timer mult 1 - 0.4 x hack for drills, keycards and alarms.
- gunman: on a loud approach, the take x(1 + 0.15 x shoot). With nerve < 0.3, 20% bolt (event crew_bolted: no effect, no cut, loyalty -0.1).
The cut per role is 10% + 15% x role skill of the take, paid as wages. Growth: each finished heist gives +0.03 to the role skill (cap 0.95). Each day on a task gives +0.005 to that task's skill in _work (cap 0.95). Crew dicts get a 'days' counter; at 10, 30 and 60 days emit crew_milestone.
View: main._sim_view adds heist_roles = {role: {name, skill, seed}}. Static helper scripts/world/heist_roles.gd with timer_mult(view) for jobs. Use it in ClubJob.DRILL_S, BankJob.VAULT_S and the MallJob alarm clock (one line each).
At the finale, the gunman's body spawns beside the player as an ally Pedestrian armed with a pistol that attacks HostEnemies in the job's group. Do it in heist_roles.gd: spawn_ally(main, view), called from bank, club and van jobs (one line each).
The C order cycles the new tasks.

New files: `scripts/world/heist_roles.gd`, `tests/unit/test_crew_roles.gd`
Touches: `scripts/sim/crew.gd`, `scripts/sim/hustler_sim.gd`, `scripts/main.gd`, `scripts/world/club_job.gd`, `scripts/world/bank_job.gd`, `scripts/world/mall_job.gd`, `scripts/world/van_job.gd`
Depends on: heist-approaches, host-enemies

### safehouses: Buyable safehouses across districts

scripts/sim/properties.gd (class_name Properties extends SimModule, key "props"). LIST:
- bedsit (old_town, $3,000 dirty, stash 40)
- container_loft (docks, $2,500 dirty, stash 60, lie-low x1.5)
- house (suburbs, $9,000 clean, stash 80, garage slot 1)
- apartment (downtown, $15,000 clean, stash 60, garage slot 1, rep +5/day)
Op buy_property {id}. Owned: {id: {stash_units: 0, locker: [], cameras: false, hidden: false}}. Upgrades via op property_upgrade {id, what}: cameras $1,200 (raid warning 2 h earlier); hidden compartment $2,000 (a police raid seizes half of the stashed units).
Ops stash_put / stash_take {id, product, units} move units between state.stock and the property stash, up to the stash cap. Stashed units are invisible to HustlerSim._raid and Empire._loot. The Empire._hit target becomes Properties.raid_target(sim): a random owned safehouse holding stock, else flat/garage as today. That is a 2-line change in empire.gd.
Sleep: hustler_sim.sleep(place := "motel") accepts an owned property id. main._everyone_at_the_motel becomes _everyone_at_a_bed: each player must be at the motel or at any owned safehouse door. Different beds for different players are allowed.
Per-district heat: sleeping at a safehouse marks its district for lie-low, x1.5 decay that night.
World: ExtraPlaces entries safehouse_<id> (kind door, mark when owned). Doors use the Interiors 'motel' room template as a copy: add ROOMS.safehouse, one entry. scripts/world/safehouse_job.gd (WorldJob): F buy/sleep, G stash menu (cycle product), H weapon locker (no-op cosmetic for now).
Map icons via MapData.add_source. Saves go in the ext block.

New files: `scripts/sim/properties.gd`, `scripts/world/safehouse_job.gd`, `tests/unit/test_properties.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/empire.gd`, `scripts/world/extra_places.gd`, `scripts/world/interiors.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry, district-heat

### lab-upgrades: Lab upgrades, visible plants, cook fires and a cook crew task

scripts/sim/lab.gd (class_name Lab extends SimModule, key "lab"). Upgrades bought with dirty cash at the flat via op lab_buy {what}:
- lamp $600: grow time x0.75, plant quality +0.1
- rack $1,200: plant cap 4 -> 8; read by plant() in one line
- pro_bench $2,500: cook quality cap +0.1 and a second bench, so state.cook gains cook2 handled by Lab.minute
- fan $900: fire chance x0.5
- press $3,000: unlocks product 'tabs'. Add it to Drugs.PRODUCTS: price 90, units 30, ingredients 700, unlock_cooks 5, heat 1, cooked with the print minigame instead of the needle.
Fire: start_cook with a quality score < 0.25 has a 50% chance (25% with fan) to set state ext lab.fire_until = now + 20 game min. op fire_out at the bench within the window ends it. Otherwise the batch is lost, 30% of that product's stock burns, heat +5, and event lab_fire.
Crew task 'cook': add it to Crew.TASKS. A worker cooks chalk (or neon if cooks_done >= 3) every 4 game hours at quality 0.35 + 0.4 x print skill, paying the ingredients. Lab.minute handles it; hustler_sim._work skips the cook task (one line).
Presentation: interiors.gd _furniture('flat') gets pot meshes. Add plant stage to main._sim_view flat.plants_stage (0..1 per plant). scripts/world/grow_room.gd scales each pot's foliage box 0.2-1.0 by stage and tints it yellow when thirsty. With the lamp, a hanging emissive quad appears. Fire: orange flicker particles at the bench plus the prompt 'F: put it out'.

New files: `scripts/sim/lab.gd`, `scripts/world/grow_room.gd`, `tests/unit/test_lab.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/drugs.gd`, `scripts/sim/crew.gd`, `scripts/world/interiors.gd`, `scripts/main.gd`
Depends on: sim-modules

### business-depth: Business upgrades, specials, damage and hand washing

scripts/sim/biz.gd (class_name Biz extends SimModule, key "biz"). Per owned business: {level 1-3, damaged_until}. Op biz_upgrade {id}: level 2 costs 50% of the base price clean, level 3 costs 100%. Each level gives capacity x1.4 and income x1.3. The hook goes in hustler_sim.wash_capacity and the daily income: multiply by Biz.mult(sim, id), 2 one-line hooks. A damaged business gives 0 capacity and income until repaired: op biz_repair costs 20% of the price, or it heals after 3 days.
Specials:
- taxi: corner dealers' heat x0.8
- nightclub: neon demand downtown x1.15, via a Districts price hook through Biz.demand_mult
- pizzeria: unlocks the gig 'pizza_drop'. Add it to Gigs.LIST: pay $250-600 dirty + $120 clean, heat 2, cooldown 120 min. Deliver a box to a random drop within 8 game min.
- laundromat: unlocks hand washing
Director card 'business_torched' (weight 5, needs a rival with anger >= 40 and a business owned): damages a random business. Append it to Director.CARDS.
Hand wash: scripts/world/wash_minigame.gd, a 3-step timing bar (spray, scrub, rinse) modelled on print_minigame.gd (marker/window/target, testable static step). Played at the car wash front (places.front) or the laundromat. Op hand_wash {score} adds 200 + 400 x score to tonight's wash capacity, max 4 per night, reset at midnight in Biz.new_day.
scripts/world/biz_job.gd (WorldJob) handles the F/G spots at front and business ExtraPlaces. Add ExtraPlaces entries biz_laundromat, biz_pizzeria, biz_taxi and biz_nightclub (mark when owned).

New files: `scripts/sim/biz.gd`, `scripts/world/wash_minigame.gd`, `scripts/world/biz_job.gd`, `tests/unit/test_biz.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/gigs.gd`, `scripts/sim/director.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry, director-deck

### driving-gigs: Driving gigs: getaway driver for hire and hot fares

Two WorldJobs on Gigs.LIST entries.
1) Getaway: Gigs 'getaway' {pay 1500-4000 dirty, heat 10, cooldown 360 min, rep 30}. Offered as a payphone ring (Director card 'getaway_call', weight 6, append) or by G at the payphone. scripts/world/getaway_job.gd:
- pickup at a random store/bank-side kerb within 10 game min
- arrive in any car; 2 crew Pedestrians (pistols, seeds 900+) run out
- seat them hidden as passengers: hide the bodies and set a counter, since the engine has no passenger seats here
- Wanted.report(ASSAULT) twice for 2 stars and a PoliceDispatch chase
- reach a random Places.drops point with 0 stars
- clean = 1.0 - 0.5 x (1 - car health); 0.5 if over 6 game min
- if the car is wrecked before the drop: gig_fail
2) Hot fares: Gigs 'fare' {pay 80-400 dirty, heat 0, cooldown 20 min}. Available when the taxi business is owned or at the race organiser. scripts/world/fare_job.gd: F next to a waiting Pedestrian (spawned at a random kerb with a yellow ring) seats the fare (hidden). The destination is a random WalkGraph node in another district, shown with RaceJob's ring mesh and Objective.add_source. One modifier rolled from a FARE_MODS table:
- timed: under 90 s real, pay x1.5
- careful: car health drop < 10%, pay x1.4
- tailed: a TrafficDriver car follows; lose it by > 120 m for 20 s, pay x1.8
- plain: x1.0
In the taxi firm's own car (meta 'firm'), the pay goes clean (an extra field on gig_finish: clean_pay true, and Gigs honours it when the taxi is owned).
Phone lines via WorldJob.phone_lines.

New files: `scripts/world/getaway_job.gd`, `scripts/world/fare_job.gd`, `tests/unit/test_driving_gigs.gd`
Touches: `scripts/sim/gigs.gd`, `scripts/sim/director.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry, director-deck, objective-tracker

### case-file: Task-force case file, paper trail audits and a lawyer

scripts/sim/case_file.gd (class_name CaseFile extends SimModule, key "case"). {case 0-100, paper 0-100, covered: [7 daily ints], spent: [7], lawyer_until, accountant_until, indictment_due}.
Case sources, via on_op and event scans in minute:
- heist take > $10k: +5
- police raid: +10
- busted: +8
- crew 'talked' event: +6
- paper trail overflow: +1 per $1k
Decay -1 per 3 days. With the lawyer retainer (op case_retain {who='lawyer'}, $1,500 clean/week) all gains x0.7.
Steps:
- 25 wiretap: sell_drug and corner sales have a 10% seizure of that sale; hook in sell_drug via CaseFile.seize(sim)
- 50 frozen business: a random business frozen 3 days through Biz damaged_until if present, else capacity -30%
- 75 witness: emits case_witness, and gig 'silence_witness' (Gigs.LIST, pay $0, clean case -15) opens, or op case_pay_witness costs $5,000 dirty for -10
- 100 indictment: due in 5 days. Pay the lawyer $25,000 clean (op case_defend) or finish gig 'lose_evidence' (a break-in at the police station records room, pay $0, case -40). Otherwise a bust: 50% dirty cash, all unstashed stock and 2 days' garage seal, then case -> 40.
Paper trail: covered = laundered + business income per day. spent = clean spent on buy_business, property, upgrades and officials, detected by diffing clean_cash on on_op for ops that spend clean. Weekly, spent - covered over 7 days adds paper += overflow/500. At paper >= 100: audit (fine 20% of clean, or freeze a business 2 days), then paper -> 30. The accountant (case_retain who='accountant', $1,000 clean/week) halves paper gains.
World: scripts/world/evidence_job.gd (WorldJob) runs 'lose_evidence': night, F at ExtraPlaces 'precinct_back' door, a 30 s search clock, a StealthRun with 2 guards (stealth kit). Detection = fail plus 2 stars. HUD: a 'Case' line in the phone City app. EventTexts for case_step, audit and indictment.

New files: `scripts/sim/case_file.gd`, `scripts/world/evidence_job.gd`, `tests/unit/test_case_file.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/gigs.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, stealth-kit

### informant-hunt: Informant hunt and scapegoat

scripts/sim/informant.gd (class_name Informant extends SimModule, key "snitch"). When state.investigation reaches 3 (checked in minute), it picks a source. Candidates are crew with loyalty < 0.5 (greed-weighted). If there are none, a 'customer' or 'outsider' stand-in. It stores {source_kind, source_id, suspects: [3 ids, one real], found: false}. Clue messages come daily: event snitch_clue with one true and one false hint from a CLUES table ("seen by the station at night", "bought a new car", "asked where the garage keys are").
Ops:
- informant_handle {suspect, how}, how in silence | pay | frame:
  - silence: if correct, investigation -1 and heat -10 in all districts. If wrong, all crew loyalty -0.15 and +15 heat. The crew member is removed either way.
  - pay: $1,500 dirty, investigation -1, a 30% chance they talk again in 7 days.
  - frame: needs 5 units of stock, investigation -1, rep +20. If wrong, as silence-wrong.
- scapegoat {crew_id}, at the shark's cop (main's bribe spot): heat -30 in all districts, investigation -1, the worker is removed, other crew loyalty -0.1 (-0.05 if the judge is bought). Refused if heat < 20.
World: scripts/world/snitch_job.gd (WorldJob). The 3 suspects appear as beacons (Beacon) in different districts from 20:00 to 23:00. The real one walks a WalkGraph route to ExtraPlaces 'meet_spot', where an unmarked car is parked. Tailing within 8-40 m for 30 s without being spotted (a VanJob-style near/far check) reveals the suspect. Then F on the suspect picks how via G cycling silence/pay/frame. Silence by gunfire also reports MURDER.

New files: `scripts/sim/informant.gd`, `scripts/world/snitch_job.gd`, `tests/unit/test_informant.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, district-heat, objective-tracker

### rival-bosses: Rival bosses and lieutenants, breaking a rival, new outfits, stash-house hits

scripts/sim/rivals.gd (class_name Rivals extends SimModule, key "rivals"). For each Empire.RIVALS key it generates {display_name, boss: {name, seed}, lieutenants: [3 {name, seed, alive}], strength 100, style: "classic", broken_day: -1}. Names come from original syllable lists in this file.
Strength:
- shakedown -10
- raid_beaten -10
- contract_done on a lieutenant -25: op rival_target {rival} turns the next contract into a lieutenant (Rivals sets state.contract.target='lt:<rival>:<i>')
- stash_hit -20
- boss_down -60, only with all 3 lieutenants down
At strength 0 the rival is broken: their territory rival -> 0 in every district they contest, Empire._rival_turn skips them (one-line guard `if Rivals.broken(sim, rival): return`), and their anger is frozen.
After 10 days a new outfit takes the slot, with style rolled from:
- cheap: undercuts, so RIVAL_GROUND_PRICE becomes 0.75 through Rivals.price_mult
- violent: hits at anger >= 35
- bent: +3 heat a day in your held districts
It gets a new generated name, strength 80, and territory start 20 in its districts. Event rival_rises.
Stash houses: per rival, one stash at ExtraPlaces 'stash_<rival>' (yard in their home district). scripts/world/stash_job.gd (WorldJob): 4-5 HostEnemies (pistol or SMG, tough). With all down, F at the door for 6 s sends op stash_hit {rival}: +product 15-30 units of a random Drugs product at quality 0.4-0.7 (via _add_stock), rival territory -20 in that district, anger +30, strength -20. Cooldown 3 days per rival.
Boss finale: scripts/world/boss_job.gd. Available when all lieutenants are down: at the rival's front, 3 waves of 3 HostEnemies, then the boss (health x3). Op boss_down {rival}.
Phone City app lines: "The Varga family: strength 55, 2 lieutenants left" (use display_name).

New files: `scripts/sim/rivals.gd`, `scripts/world/stash_job.gd`, `scripts/world/boss_job.gd`, `tests/unit/test_rivals.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/empire.gd`, `scripts/sim/hustler_sim.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, host-enemies, rival-ai-moves

### turf-war: Turf wars: defend corners and take districts in person

scripts/sim/turf.gd (class_name Turf extends SimModule, key "turf").
Defend: Director card 'corner_contested' (append to Director.CARDS, weight 8, needs a deal worker in a district whose rival anger >= 40): kind event. Turf.on the event stores {district, due = now + 180 game min}. Op turf_done {district, won}:
- won: Empire.gain(+15), rep +40, the dealer is safe
- lost or expired: the dealer is robbed (reuse the rival-ai dealer robbery helper) and control -15
Attack: at a rival's front with crew control >= 45 in that district, op turf_start {district} (cooldown 2 days per district). Winning: crew +25, rival -25, anger +20.
World: scripts/world/turf_job.gd (WorldJob). Defend: a beacon on Places.corners[district]. On arrival, 3 waves of 2/3/4 HostEnemies from 2 directions 25 m out, for 180 s real. Survive or clear every wave = won; leaving 60 m = lost. Attack: the same at the rival's front with waves 3/4/5 and the front guards first.
Also: retarget the director's police operation to the hottest district. In director.gd, the heat card calls sim._add_heat(8, Turf.hottest(sim)) using state.heat_by.
EventTexts: turf_contested ("Kings are moving on your corner in {district_name}. Hold it."), turf_won, turf_lost.

New files: `scripts/sim/turf.gd`, `scripts/world/turf_job.gd`, `tests/unit/test_turf.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/director.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, host-enemies, director-deck, district-heat, rival-ai-moves, crew-bodies

### protection-loans: Protection rounds and loan-sharking

scripts/sim/protection.gd (class_name Protection extends SimModule, key "protect"). Each held district has 4 payers (generated shop names; ExtraPlaces payer_<district>_<i> as shopfront marks shown only when held). Each owes weekly = Empire.DISTRICTS[d].protection x 7 / 4 x 0.35, collected in person with op collect {district, i}; refused if already collected this week. The refusal chance is 10% + rival control/200. On refusal the payer state becomes 'refused', and op collect_force {district, i, how} follows:
- how 'aim' (presentation held a gun on them for 5 s): pays x1.2, heat +4, the district's goodwill -5
- how 'forgive': nothing paid, goodwill +10
Goodwill (0-100, default 50) scales the refusal chance.
Unvisited at week end: that district's nightly Empire protection x0.75 for the next week, via a one-line hook in Empire.new_day: `pay *= Protection.mult(sim, district)`. A lieutenant collects automatically at 70%.
Loans: op loan_make {borrower} lends from 3 weekly generated borrowers {name, seed, amount 500-5,000, rate 0.2-0.4, risk 0.1-0.5, district, due = +5 days}. On the due day: paid with chance 1 - risk (dirty cash in, event loan_paid). Otherwise a defaulter: event loan_default, and the debtor appears in the world for 2 days. op loan_collect {id, how} with 'scare' (aimed 3 s): 100%. Then written off with rep -10.
World: scripts/world/collect_job.gd (WorldJob): payers' F/aim, the debtor's Pedestrian with a Beacon. The phone app 'Loans' lists borrowers with 'Lend' buttons and open loans.

New files: `scripts/sim/protection.gd`, `scripts/world/collect_job.gd`, `tests/unit/test_protection.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/empire.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, phone-apps

### arms-trafficking: Gun running: crates, buyers, ambushes

scripts/sim/arms.gd (class_name Arms extends SimModule, key "arms"). CRATES:
- pistols: buy $1,800, sell $3,200, heat 6, rank 3
- shotguns: $2,600 / $4,600, heat 8, rank 4
- rifles: $5,000 / $9,500, heat 12, rank 5 (Rep.allows)
Op arms_buy {crate} at the gun dealer (refuse without a stolen van/pickup within 15 m: main stamps op.vehicle_ok like other car checks). It stores {crate, buyer_district (random, never the gun dealer's), due = +240 game min}, one at a time.
Op arms_sell {}: pays sell x Districts price-ish mult (downtown 1.1, docks 0.9, others 1.0). Selling in a district whose rival is not broken gives +20% price, that rival's anger +15, and Rivals strength +10 if Rivals exists (guard with SimModules lookup). Expired: crate lost, emits arms_expired.
World: scripts/world/arms_job.gd (WorldJob): G at the guns mark cycles the crate type and F buys. The buyer is a Beacon at a random kerb in buyer_district. Ambush roll at the meet: 25% + anger/4%, spawning 2-3 HostEnemies 20 m away. Delivering requires the van within 10 m and the buyer alive.
Crew task 'run_guns' is NOT in scope (later).
Map icon via MapData.add_source and the objective via Objective.add_source.

New files: `scripts/sim/arms.gd`, `scripts/world/arms_job.gd`, `tests/unit/test_arms.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/main.gd`, `scripts/world/event_texts.gd`
Depends on: sim-modules, world-job-registry, host-enemies, street-rep, objective-tracker

### pharmacy-heist: Pharmacy break-in for precursors

heists.gd: LIST 'pharmacy' {name "Pharmacy back room", preps ["back_door_key"], take_min 0, take_max 0, heat 10, cooldown_days 2, needs_gun false, min_heat_free 80}. PREPS back_door_key {price 500, brief "Buy a copy of the back door key from the night cleaner, by day ($500)."}.
scripts/sim/precursors.gd (class_name Precursors extends SimModule, key "precursors": {units}). on_op of heist_finish pharmacy: units += round(6 x clean); the finale's clean is the shelf share.
Op use_precursor arms the next cook: Precursors.cook_bonus(sim) returns {cost_mult 0.5, quality_add 0.15} once. One line in hustler_sim.start_cook applies it.
World: scripts/world/pharmacy_job.gd (WorldJob, MallJob clock pattern). At night (20:00-05:00), F at ExtraPlaces 'pharmacy' (shopfront, old_town or suburbs) enters Interiors 'pharmacy' (add a ROOMS entry 8x6 m with 6 shelf boxes via _furniture). A 35 s silent alarm clock starts. F at each shelf takes 1 of 6 (1.2 s each). On exit or at the clock end: heist_finish with clean = shelves/6, and if the clock ran out, 1 wanted star.
Story: Ruth's chain gets no new mission; instead a Director opportunity card 'pharmacy_tip' (weight 4) pays +$500 for doing it.

New files: `scripts/sim/precursors.gd`, `scripts/world/pharmacy_job.gd`, `tests/unit/test_pharmacy.gd`
Touches: `scripts/sim/heists.gd`, `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/director.gd`, `scripts/world/interiors.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry, director-deck

### truck-hijack: Cargo truck hijack

Gigs.LIST 'hijack' {pay_min 0, pay_max 0 (cargo pays), heat 14, cooldown_minutes 720, rep 50}. Data in scripts/sim/cargo.gd (class_name Cargo, static) with CARGO:
- cigarettes: value 4,000, premium buyer 'dorn' x1.25
- spirits: 3,000, 'fence' x1.1
- electronics: 6,000, 'fence' x1.2
- tyres: 2,500, 'chop' x1.3
Offered by a Director card 'cargo_tip' (weight 6) or G at the payphone once Kovac's 'Armoured' mission is done.
scripts/world/hijack_job.gd (WorldJob, van_job spawn pattern): the host spawns a &"box_truck" with TrafficDriver on a random lane (meta 'cargo' = kind) and a beacon above it. Stop it in either of two ways:
- health < 70%
- block it: speed < 0.5 m/s for 4 s with the player's car within 6 m. This is a clean box-in, clean bonus 1.0.
The driver Pedestrian flees_from the player. The player takes the truck (existing carjack path). A 90 s real tracker clock starts: 1 wanted star at its end unless the truck is at a buyer. Delivery spots are places.dorn, places.fence and places.chop.
Pay: gig_finish {gig 'hijack', clean = (box-in ? 1.0 : 0.8) x truck health, extra: {cargo, buyer}}. Gigs computes value x premium x clean. Extend Gigs.gig_finish to call an optional pay_fn for entries with 'pay_by': 'Cargo' (a small generic hook: if the entry has a pay_by script, call its pay(extra, clean)).

New files: `scripts/sim/cargo.gd`, `scripts/world/hijack_job.gd`, `tests/unit/test_hijack.gd`
Touches: `scripts/sim/gigs.gd`, `scripts/sim/director.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry, director-deck

### bank-finale: Bank finale: lobby interior, quiet route and scripted siege

interiors.gd: ROOMS 'bank' (20x14 m): lobby, counter (box row), a vault door (a big grey box with an emissive rim), a staff door at the back. Furniture branch.
bank_job.gd rework, reading view.heist_plans.bank.approach:
- quiet (night 22:00-04:00, needs back_door): the staff door opens with LockPick (reuse lock_pick.gd, 3 pins). Inside, a StealthRun with 2 guards plus 2 cameras from 4 candidate spots (setup_random). The quiet drill at the vault takes 90 s x HeistRoles.timer_mult(view); the player must stay within 3 m. Detected: switch to loud mid-run (clean cap 0.75).
- loud (any time, opening hours 09:00-17:00 preferred): entering the lobby with a gun out starts the drill (60 s x timer mult) and the siege. Waves of armed responders via HostEnemies: 3 waves of 3/4/5 at the doors, every 20 s. Wanted goes to 2 stars at the start.
- con (needs inspector_papers, daytime): walk in unarmed, F at the counter, a 20 s 'inspection' standing near the vault, then the vault opens with no drill. Drawing a gun converts to loud.
clean = quiet 1.0, con 1.0, loud 0.6 + 0.4 x waves cleared/3; a bolted gunman -0.1. On exit beyond 40 m with the take, heist_finish {heist bank, clean}. Interiors already ejects wanted players; keep that.
Keep the Story gate as is. Bank must stay finishable solo. Use the gunman ally from heist_roles if present.

New files: `tests/unit/test_bank_finale.gd`
Touches: `scripts/world/bank_job.gd`, `scripts/world/interiors.gd`
Depends on: heist-approaches, stealth-kit, host-enemies, crew-roles

### jewel-club-finales: Jeweller quiet route with casing photos; club staff who fight back

Jeweller (jewel_job.gd):
- prep 'photos' (from heist-approaches): F while unarmed within 2 m of 3 spots in the jeweller room (camera, back door, safe), each a 2 s hold. Then heist_prep photos.
- quiet finale, night 23:00-04:00: the back door via LockPick (2 pins). A StealthRun with 1 patrol guard plus 1 camera. Each case takes 2.5 s of F to empty quietly (6 cases). There is an 80 s patrol timer, after which the guard enters the case aisle.
- clean = cases/6, x0.7 if detected (the alarm switches to loud: glass smash, 1 star).
- the loud path stays as today.
Also sync smashed cases in co-op (the 'shortcut' at jewel_job.gd:110): the host broadcasts {ev="jewel_case", i}, and guests hide that case's loot. Use WorldJob.on_net_event if jewel_job is migrated to WorldJob (do migrate it: extend WorldJob and register, removing its main.gd branches).
Club (club_job.gd): when loud trips, spawn 3 bouncers (HostEnemies group 'club', bat or pistol, tough) in the club room. Move the drill spot into Interiors 'club' (the safe at the back wall). Downing all bouncers before the drill ends restores the take from 0.6 to 0.85. Quiet: the existing disguise/keycard route plus a StealthRun with 1 staff guard; detection makes it loud.

New files: `tests/unit/test_jewel_club.gd`
Touches: `scripts/world/jewel_job.gd`, `scripts/world/club_job.gd`, `scripts/world/interiors.gd`, `scripts/main.gd`
Depends on: heist-approaches, stealth-kit, host-enemies, world-job-registry

### docks-depth: Police tails on Dorn's crates and a fence at the docks

1) Tail. In hustler_sim.contraband_pickup at heat_by[docks] or overall heat >= 60: instead of the hidden 25% seizure roll, mark contraband.tailed = true when online in a world. Keep the roll when headless or in balance runs: config flag `tail_in_world` set by main, default false in HustlerConfig. Op contraband_shaken {} clears tailed. contraband_drop with tailed still set seizes the crate, +1 star (event crate_seized).
scripts/world/tail_job.gd (WorldJob): when view.contraband.tailed is set, spawn an unmarked sedan (CityCars 'sedan', dark grey) with TrafficDriver steered toward the player via a follow target, 30 m behind. Losing it (> 120 m for 20 s, or its health < 40%) sends contraband_shaken.
2) Docks fence. hustler_state gets `var fences := {}` (fence id -> closed_until). Saved, default {} for old saves, no VERSION bump. Keep fence_closed_until for 'old_town'. sell_to_fence(fence := "old_town"): the docks fence pays 0.8x, never walks off (no haggle push), and gives 0.5x heat. Districts.LIST gains parts (old_town 1.0, docks 0.8, downtown 1.1, suburbs 1.0), used as the parts price mult. ExtraPlaces 'fence_docks' (yard next to the chop yard, mark 'FENCE'). HustleDressing.stand a body there. The op 'sell' accepts fence:'docks'. main routes F at fence_docks to sell with fence 'docks' (small WorldJob fence_docks_job.gd).

New files: `scripts/world/tail_job.gd`, `scripts/world/fence_docks_job.gd`, `tests/unit/test_docks_depth.gd`
Touches: `scripts/sim/hustler_sim.gd`, `scripts/sim/hustler_config.gd`, `scripts/sim/hustler_state.gd`, `scripts/sim/hustler_ops.gd`, `scripts/sim/districts.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`
Depends on: world-job-registry, district-heat

### garage-mods: Kept cars, a mod shop and respray

scripts/sim/garage.gd (class_name Garage extends SimModule, key "garage": {cars: [{kind, seed, mods: {engine 0-3, armour bool, tyres bool, colour int}}]}). Slots: 2 with has_garage, +1 per safehouse with a garage slot (Properties, if present), max 6.
Op keep_car {car}: a re-VINned stolen car at the garage moves out of stolen_cars into kept, refused when full. Op unkeep {i}. Kept cars respawn at the garage on load, and Main parks them. Op buy_mod {i, mod, level} at the mod shop: engine 1/2/3 $800/$1,800/$3,500 clean, armour $2,500, tyres $900, paint $300. Op respray {} costs $300 dirty and clears wanted stars when no police car is within 60 m (main checks and stamps op.unseen), plus heat -5 in the current district.
Applying mods in the world: scripts/world/car_mods.gd sets public Car tuning (engine force x1.1/1.2/1.3, damage taken x0.6 for armour) only through properties the engine Car exposes. If one isn't exposed, add a request line to docs/plans/8-engine-requests.md and skip that effect. Never edit addons/engine.
Heists: in heist_blocker, getaway_car counts as done if a kept car with engine >= 2 exists, and finish_heist take x1.1 if that car was used (main stamps op.kept_getaway). One hook line each in hustler_sim.
World: ExtraPlaces 'mod_shop' (old_town shopfront, mark 'MODS'). scripts/world/mod_shop_job.gd (WorldJob): drive in, G cycles the mod, F buys, H resprays.

New files: `scripts/sim/garage.gd`, `scripts/world/car_mods.gd`, `scripts/world/mod_shop_job.gd`, `tests/unit/test_garage.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`, `docs/plans/8-engine-requests.md`
Depends on: sim-modules, world-job-registry, district-heat

### wardrobe: Outfits, disguises and being recognised

scripts/sim/wardrobe.gd (class_name Wardrobe extends SimModule, key "wardrobe": {owned: {player: [ids]}, wearing: {player: id}, known: {player: id}}). OUTFITS (8, original):
- street (free)
- tracksuit $150
- work_overalls $250 (disguise for mall box_van)
- hi_vis $200 (docks: witness heat x0.7 in docks)
- suit $1,200 (counts as bank con 'inspector_papers' half: inspector_papers price -50%)
- bouncer_jacket $400 (the club 'disguise' prep satisfied when worn)
- designer $3,000 (+2 rep/day while worn)
- hoodie_dark $120 (night witness range x0.8)
Ops buy_outfit {id}, wear {id} (only at the motel or a safehouse: main stamps op.at_bed).
Recognition: when a witnessed crime event occurs (the 'seen' event), set known[player] = wearing. While wearing the known outfit, witness heat is x1.5: a hook via Wardrobe.heat_mult(sim, player) in hustler_sim._after_theft, plus a sell_drug undercover chance x1.3. Changing outfit clears it.
World: ExtraPlaces 'clothes' (downtown shopfront, mark 'CLOTHES'). scripts/world/clothes_job.gd (WorldJob): G cycles, F buys. Visual: if the engine Player exposes a body seed or MakeHuman variant setter, use it via a Main.PEOPLE spec per outfit. Otherwise log an engine request in docs/plans/8-engine-requests.md and show the outfit name on the HUD status only.

New files: `scripts/sim/wardrobe.gd`, `scripts/world/clothes_job.gd`, `tests/unit/test_wardrobe.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`, `docs/plans/8-engine-requests.md`
Depends on: sim-modules, world-job-registry, player-profiles

### fight-ring: Underground fight ring with a ladder and bets

scripts/sim/fight_ring.gd (class_name FightRing extends SimModule, key "fights": {rank 0-8, wins, losses, last_night}). LADDER: 8 opponents {name (original), seed, health_mult 0.8..2.4, damage_mult 0.8..1.8, purse 200, 400, 700, 1,100, 1,700, 2,500, 3,800, 6,000}.
Op fight_start {stake 0..2000}, at night 21:00-04:00 once per night. It takes the stake into an escrow. Op fight_result {won}: won pays 2x stake + purse, rank +1 (max 8), rep +15 + 5 x rank, heat +1. Lost: the stake is gone, player health stays (non-lethal).
Co-op: op fight_bet {stake, on: player} from other players pays 1.8x if their fighter wins. Escrow and results are host-side.
World: ExtraPlaces 'ring_door' (docks door, mark 'BASEMENT' at night only). Interiors ROOMS 'basement' (12x12, a ring of 4 low rope boxes, 6 spectator Pedestrians standing). scripts/world/fight_job.gd (WorldJob): F at the door enters. F at the ring with stake selection (G cycles $0/250/500/1000/2000) refuses if a gun is out (arsenal current is a firearm). The opponent Pedestrian is spawned tough with fists, health x health_mult, attack(player). Win when he is_down. Lose when player health < 20%: stop the fight, heal the player to 30%, and send fight_result false. Spectators cheer (Sfx).

New files: `scripts/sim/fight_ring.gd`, `scripts/world/fight_job.gd`, `tests/unit/test_fight_ring.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/world/interiors.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry

### street-cons: Street cons: pickpocketing, ATM skimming, passing fake bills

scripts/sim/cons.gd (class_name Cons extends SimModule, key "cons").
1) Pickpocket: op pickpocket {success}. Success pays $10-80, capped at 15 per day, with a 5% chance of a 'keys' item (cons.keys += 1). Failure adds heat 3. Op use_keys {car} unlocks a parked non-premium car without the lockpick (main marks it hacked). World: behind a Pedestrian within 1.2 m and outside its can_see cone, F opens a one-pin LockPick sweep (reuse lock_pick.gd with pins=1). Failure makes the ped shout and flee_from, and runs the witness check.
2) Mugging: aim at a ped within 6 m for 2 s and they drop $20-150. Op mug, with ASSAULT reported if seen.
3) ATM skimming: ExtraPlaces atm_0..atm_9 (kerb, mark false; small box mesh dressing). Op skim_buy costs $150 at the fence. Op skim_install {atm} (4 s hold, witness check: seen gives +6 heat, skimmer lost). After 360 game min, op skim_collect {atm} gives cards 3-8 depending on district crowd. Op skim_cashout {atm} pays $120 per card, max 3 per ATM per day, with a 15% camera roll per card for heat +4.
4) Passing fakes: op pass_fake {shop} at any store, payer or pharmacy mark. It spends one stack (state.fake_cash lot, face 500) and pays 1.6x the bulk fence price for that quality. Catch chance = (1 - quality) x district police (Districts.LIST police). Caught: lot lost, 1 star. The same shop twice a day doubles the chance (store per-shop last day).
scripts/world/cons_job.gd (WorldJob) handles all the spots.

New files: `scripts/sim/cons.gd`, `scripts/world/cons_job.gd`, `tests/unit/test_cons.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`
Depends on: sim-modules, world-job-registry, district-heat

### onboarding: Opening card and first-hour hints

1) On a new game (main._load_or_new_game creating a fresh state), show an intro card. Reuse SummaryPanel with a new static builder: 3 lines (you owe the shark $X, he gave you a week, the fixer has work). Then emit two inbox messages (Shark: the debt and due day; Fixer: "Come see me, I'm by the [district] noodle bar", i.e. text naming places.fixer's district). Set the tracked objective to the fixer (Objective custom source until the first job is taken).
2) Hints: scripts/world/hints.gd (class_name Hints, RefCounted). A HINTS table of 14 first-time triggers -> text, e.g.:
- first locked car within 3 m: "E picks the lock. Better lockpicking comes with practice."
- first stolen car: "Strip it in the garage (F) or sell it whole at the dealer."
- first part off; first heat > 0 ("Heat fades by the day. Lie low or bribe the shark's cop.")
- first wanted star; first night; first fake cash; first flat; first crew hire; first heist ready; first contract; first raid_coming; first territory; first rank_up
Hints check against view and local state each 0.5 s and show via main._say, with a sender 'Tip' in the inbox.
The seen set is per save: the ext module 'hints' (scripts/sim/hints_state.gd extends SimModule, op hint_seen {id}) so co-op guests share the progress. A settings toggle 'Tutorial hints' (on by default) goes in main's settings section [comeup] hints=true, and pause_menu.gd gets one CheckButton.

New files: `scripts/world/hints.gd`, `scripts/sim/hints_state.gd`, `tests/unit/test_hints.gd`
Touches: `scripts/main.gd`, `scripts/sim/sim_modules.gd`, `scripts/world/summary_panel.gd`, `scripts/world/pause_menu.gd`
Depends on: sim-modules, objective-tracker, phone-apps

### notifications: Toast feed, money popups, wasted/busted screens and a morning report

1) hud.gd: replace the single 4 s message with a right-side stack of up to 3 toasts {sender, kind (contact|threat|money|info), text}. Display time is 3 s + 0.05 s/char. Threats (raid_coming, case steps, turf_contested, indictment) stay pinned until the phone is opened. Low-value events (part_off) become a progress tick on the status line, not a toast. main._say(text, sender := "", kind := "info"): keep the old signature working.
2) Money popups: hud compares view.cash and view.clean each refresh and floats +$X (green) or -$X (red) beside the money label for 1.5 s. Counters tween up over 0.6 s. Takes >= $5,000 show a centred banner with the heist or racket name for 3 s (use the heist_done take).
3) scripts/world/down_screen.gd: on main._on_died and _on_busted, 1.2 s of desaturation plus a vignette (ColorRect shader), the text HOSPITALISED or BUSTED, then a card listing what was lost (cash, car, heat change) from the result event's numbers. Input is blocked until respawn.
4) Morning report: scripts/sim/ledger.gd (Ledger extends SimModule, key "ledger"). It snapshots state.earned, dirty, clean and heat at day start. In new_day it emits {ev="day_report", income: {racket: delta}, costs (rent, wages, bribes from cash deltas minus income), heat_delta, due: [installment, live raids, opportunities]}. main shows it as a SummaryPanel card on the first frame after 07:00 or on waking, once a day, and stores it in the phone Bank app.

New files: `scripts/world/down_screen.gd`, `scripts/sim/ledger.gd`, `tests/unit/test_ledger.gd`, `tests/unit/test_toasts.gd`
Touches: `scripts/world/hud.gd`, `scripts/main.gd`, `scripts/sim/sim_modules.gd`, `scripts/world/summary_panel.gd`
Depends on: sim-modules, phone-apps

### gps-route: GPS route on minimap and city map, custom pin wiring

scripts/world/gps.gd (class_name Gps, Node). It reads the tracked objective (Objective plus main.tracked_index) and, in a city build, uses the engine's LaneRoute.find(main.lanes, from, to) read-only to get a polyline from the lane nearest the player (or player's car) to the lane nearest the target. Recompute every 2 s or when the player is > 20 m from the route. On foot or in the greybox (main.lanes null), use a straight segment.
The minimap draws the route as a 4 px yellow line, and the city map as a 3 px line. Add draw hooks: Minimap.set_route(points) and CityMap.set_route(points), small edits to both files.
Custom pin: clicking the city map already sets main.custom_pin. Make Objective include it, track it immediately, and add pin-clear via the phone or a second click.
Arrival: within 15 m of a pin, clear it and play a soft chime (Sfx).
Perf: route calls stay under 1 ms on the 800x600 lane graph; cache by (from lane, to lane).

New files: `scripts/world/gps.gd`, `tests/unit/test_gps.gd`
Touches: `scripts/world/minimap.gd`, `scripts/world/city_map.gd`, `scripts/main.gd`
Depends on: city-map, objective-tracker

### drug-market: Drug market depth: stacked mixes with traits, named recipes, saturation

drugs.gd: TRAITS const (calm, wired, euphoric, edgy, hungry, dreamy, sharp), each {price_mult 0.9-1.35}. Base trait per product: moss calm, chalk wired, neon euphoric, halo dreamy. MIXES gains `adds` and `turns` (from -> to):
- soda adds none
- rush adds wired, turns calm -> edgy
- syrup adds calm, turns wired -> dreamy
Add 3 new corner-shop mixes (original): salt_tabs (cost 0.06, adds sharp, turns dreamy -> edgy), menthol (0.08, adds hungry, turns euphoric -> sharp), cocoa (0.1, adds euphoric, turns edgy -> calm).
Lots keep `mixes: []` (max 3, in order) and `traits: []` (max 4). The old `mix` field migrates on read: in Drugs helpers, treat lot.mix as [mix].
mix_drug allows up to 3 stacked mixes. Price = unit price x stretch etc. x product of trait price_mults (cap 2.2).
Recipes: op name_recipe {product, name} saves {name, product, mixes} in ext 'recipes' (scripts/sim/recipes.gd extends SimModule). Op mix_recipe {recipe} applies the stack in one go at the corner shop.
Saturation (same module): sat[district][product] += 0.015 per unit sold (sell_drug and _corner_sale), recovers 0.12/day, and the price is x max(0.6, 1 - sat). One hook line each in sell_drug and _corner_sale via Recipes.sat_mult(sim, district, product).
Customers' favourite traits: if the Customers module exists, a lot carrying the customer's trait (pick one per customer on fresh) pays x1.15. Guard by module presence.
The phone gets a 'Market' app with prices per district x product, including saturation.

New files: `scripts/sim/recipes.gd`, `tests/unit/test_drug_market.gd`
Touches: `scripts/sim/drugs.gd`, `scripts/sim/hustler_sim.gd`, `scripts/sim/sim_modules.gd`, `scripts/main.gd`
Depends on: sim-modules, phone-apps

## Wave 3

### story-act-two: Act 2: three new contacts, Boss-layer spine and three endings

story.gd: add 3 contacts (original names and voices):
- 'Mara' (councillor), met = "rank:6"
- 'Teodor' (out-of-town supplier), met = "docks" and rank 5: met string "rank:5", plus a docks check in story_met
- 'Ines' (lawyer), met when case >= 25 (new met kind "case:25" handled in story_met)
Chains (5-6 missions each) built from existing and new ops:
- Mara: appoint a lieutenant, bribe_official captain, hold a second district (op 'district_taken' event matching: add a Story count for when={held: 2} via a small extension), stash_hit, boss_down on one rival, then the FINALE
- Teodor: arms_buy, arms_sell x3, customer_deal x10, cook tabs, hijack gig
- Ines: case_retain lawyer, informant_handle, scapegoat or case_defend
Move FINALE from kovac to 'mara'. Her last mission branches by `when` into 3 endings, chosen with op story_choice {ending}:
- 'legit': clean_cash >= $250k and all 4 businesses at level 2
- 'crown': hold all 4 districts and break both rivals
- 'vanish': $500k dirty+clean, then a last getaway gig
Each emits story_end {ending}. SummaryPanel shows ending-specific text. Free play continues after.
Kovac's 'The big one' still pays but no longer ends the story. Update any test_story expectations for FINALE. Add phone Jobs lines automatically (they come from view.story).

New files: `tests/unit/test_story_act_two.gd`
Touches: `scripts/sim/story.gd`, `scripts/sim/hustler_sim.gd`, `scripts/world/summary_panel.gd`, `scripts/main.gd`, `tests/unit/test_story.gd`
Depends on: street-rep, case-file, rival-bosses, arms-trafficking, customers, business-depth, lab-upgrades, truck-hijack, driving-gigs, informant-hunt

### career-endgame: Career stats, 50 achievements, kingpin goals and prestige

scripts/sim/career.gd (Career extends SimModule, key "career"): counters fed from on_op and event scans:
- cars_stolen, parts_stripped, heists_by_id, heists_quiet, units_sold, units_cooked, contracts
- peak_heat, busts, hospital, districts_held_days, rivals_broken, biggest_take, km? (skip)
- fights_won, fares, gigs_by_id, days_played
Also fix the unsaved HustlerSim._burgled and _races_staked: move them into this block (small hustler_sim edit) so reloads can't game them.
scripts/sim/achievements.gd: a LIST of 50 {id, name (original), counter or flag, threshold}, e.g. 'First Wheels' cars_stolen 1, 'Ghost' a quiet heist with clean 1.0, 'Night Owl' fights_won 8, 'Full House' every business owned. It emits achievement event once per id.
Kingpin goals (shown after the story_end of any ending): hold all 4 districts for 7 days, break both rivals, own every business at level 3, $1M clean, every heist on every approach. Progress lines go in the phone.
Prestige: op retire {} after any ending writes user://prestige.cfg (outside the save, so not in the sim; done by main after the op succeeds) with a chosen perk from PERKS (start_hacking_tool, extra_crew_slot, cheap_first_property -50%, known_recipe, start_cash +$2,000) and a cosmetic stars count. HustlerSim.new_game applies the stored perks via a param `perks: Array` (main passes it; one line in new_game). Then return to title.
Phone app 'Stats' with counters, the rank line, and achievements (n/50).

New files: `scripts/sim/career.gd`, `scripts/sim/achievements.gd`, `tests/unit/test_career.gd`
Touches: `scripts/sim/sim_modules.gd`, `scripts/sim/hustler_sim.gd`, `scripts/main.gd`, `scripts/title.gd`
Depends on: sim-modules, street-rep, rival-bosses, business-depth, story-act-two

### heist-board: Heist planning board app

scripts/world/heist_board.gd: a Phone app 'Heists' (Phone.add_app) plus an optional full-screen view on the planning spot at the payphone (G).
One card per Heists.LIST id:
- status: locked by story, cooldown with the days left, too hot, or ready
- approach selector buttons sending heist_plan (disabled for last_approach)
- the rolled modifiers with icons
- a prep checklist (required, plus approach extra_preps, plus optional preps with prices) where each row has a Track button setting the objective via Objective's prep->place map
- the take range with the hardening applied
- crew roles assigned: driver, hacker and gunman names and skills from view.heist_roles, with an 'Assign' button cycling suitable crew (op assign with the role task)
- in co-op, the online players' names
The data comes from the view (heist_blockers, heist_next, heist_plans, heist_roles). Add to main._sim_view the extra fields needed (take_now range, last_approach) via one small block.

New files: `scripts/world/heist_board.gd`, `tests/unit/test_heist_board.gd`
Touches: `scripts/main.gd`
Depends on: heist-approaches, crew-roles, phone-apps, objective-tracker

### big-scores: Tier-2 scores: showroom convoy and cash depot

Both gated by Rep.allows('tier2_heists') (rank 7) via a heists.gd `rank` field checked in heist_blocker (one line).
1) 'showroom': take 30,000-60,000. preps:
- key_cabinet: steal the sales manager's car (CityCars 'exec' spawned at ExtraPlaces 'showroom' kerb at night)
- carrier: a stolen box_truck left at the showroom
heat 30, cooldown 7, approaches loud/quiet. scripts/world/showroom_job.gd: at night F at the door starts a 60 s clock, and 4 premium cars (sports, roadster, exec, coupe) spawn unlocked in the lot. Each delivered within 10 game min to places.export or the docks chop yard counts. clean = delivered/4. In solo, crew drivers deliver the rest at drive-skill odds (sim side in finish via a clean bonus 0.2 x driver drive per missing car, capped at 1.0).
2) 'depot': cash depot at the docks. take 80,000-150,000. preps:
- uniform: $3,000, needs the captain official bought
- armoured_truck: stop an armoured van; reuse VanJob's spawn with meta 'depot_truck'
- hacker: a crew member with hack >= 0.6 assigned heist_hacker
heat 50, cooldown 14, approaches quiet (uniform walk-in with a StealthRun of 3 guards and 3 cameras, then a 120 s vault hack x timer_mult) and loud (HostEnemies waves 4/5/6 for 120 s).
scripts/world/depot_job.gd. Interiors ROOMS 'depot' (24x16, cages and pallets). CaseFile: +15 case on finish (via on_op if present). Kovac gets no new missions; Mara's chain (story-act-two) is not edited here.

New files: `scripts/world/showroom_job.gd`, `scripts/world/depot_job.gd`, `tests/unit/test_big_scores.gd`
Touches: `scripts/sim/heists.gd`, `scripts/sim/hustler_sim.gd`, `scripts/world/interiors.gd`, `scripts/world/extra_places.gd`, `scripts/main.gd`
Depends on: heist-approaches, crew-roles, street-rep, stealth-kit, host-enemies, world-job-registry, case-file

### hud-compact: Compact HUD widgets and input-aware key glyphs

1) scripts/world/keys.gd (class_name Keys): glyph(action: StringName) -> String reads InputMap.action_get_events and the last-used device. main._input records the device: a joypad event versus a key or mouse event. Keyboard gives the key label ('F'); pad gives the button name ('X', 'Y', 'LB'...) from a table in Pad. Keys.fill(text) replaces tokens like {act}, {second}, {crew}, {hire}, {phone}, {map}, {track}, {interact}.
2) Sweep: replace hard-coded 'F ', 'G ', 'H ', 'C ', 'E ' letters in main._prompt, second_action/_say texts, every scripts/world/*_job.gd prompt(), and EventTexts with the tokens, and pass them through Keys.fill in Hud. Grep for '"F ' and ' F at' patterns.
3) The HUD status column becomes widgets: a money row (dirty, clean), a debt chip, and a racket chip row. The chips are printer progress ring, cook timer, ripe plants count, crew count with a red dot if anyone is jailed or benched, and heat in the current district. Built from the same data as _hud_sections, whose text form stays for tests. While driving above 15 m/s or wanted, hide everything except money, clock and stars. Panels fade (0.3 s) on change.
4) Timing bars: scripts/world/timing_bar.gd (Control with _draw: track, window, needle, step dots, flash). Use it for LockPick, CookMinigame and PrintPanel, which expose marker/window/target. Keep PrintPanel.bar for tests.

New files: `scripts/world/keys.gd`, `scripts/world/timing_bar.gd`, `tests/unit/test_keys.gd`
Touches: `scripts/world/hud.gd`, `scripts/main.gd`, `scripts/world/pad.gd`, `scripts/world/event_texts.gd`, `scripts/world/lock_pick.gd`, `scripts/world/cook_minigame.gd`, `scripts/world/print_panel.gd`
Depends on: world-job-registry, notifications

### settings-title: Accessibility, rebinding, help pages and title polish

pause_menu.gd gets these pages:
- Controls: every action from Main.GAME_KEYS, Pad and engine actions, with the current bindings and a Rebind button that listens for the next key or joypad event, replaces it in InputMap and warns on conflicts per context. Bindings persist in user://settings.cfg [bindings] (Come Up's own section; never change addons/engine/save/settings.gd) and apply after Main registers GAME_KEYS and Pad.bind.
- How to play: 9 short entries (chop, counterfeit, drugs, heists, laundering, heat, crew, territory, co-op). Each unlocks when the matching hint id is seen, if the hints module is present; otherwise all are shown.
- Accessibility: UI scale 0.8-1.5 (overlay content scale or theme font sizes), colour-blind palette (swaps Hud.MONEY/DANGER, beacons and map categories to a blue/orange set), minigame assist (LockPick/CookMinigame window x1.3, needle x0.8), aim hold/toggle, message time 1x/1.5x/2x.
- Quit to title.
main.act's 'nothing to do here' text becomes 'Esc: help'.
title.gd: a backdrop of a slow camera orbit (0.02 rad/s) over District.build() at dusk, or the tools/title_shot.gd image if the quality is LOW. Add a version label (from project.godot application/config/version), a How to play button, save-slot cards (day, cash, rank title, playtime from the save), and a Join panel remembering the last 5 hosts in settings.cfg. The Host screen shows the local IP.

New files: `scripts/world/rebind.gd`, `scripts/world/help_pages.gd`, `tests/unit/test_rebind.gd`
Touches: `scripts/world/pause_menu.gd`, `scripts/title.gd`, `scripts/main.gd`, `scripts/world/hud.gd`
Depends on: onboarding, city-map, objective-tracker

### traffic-density: Traffic refill, density by district and guest smoothing

main.gd only, in the traffic region:
1) _take_from_town: when a traffic car is carjacked or stolen, spawn a replacement within 10 s on a lane 80-150 m from every player, out of camera view (dot with the camera forward < 0.2), reusing the _add_traffic placement.
2) Scale TRAFFIC by district: a base 8 plus 4 per streamed cell weighted by Districts.LIST crowd (downtown 1.0 -> +4, docks 0.3 -> +1), capped by quality (LOW 10, MED 16, HIGH 22). Despawn cars > 220 m from every player when over the cap.
3) Guests: on_traffic keeps the last 2 snapshots per car and interpolates the transform with a 100 ms buffer instead of snapping (slerp the basis, lerp the origin), extrapolating up to 150 ms from velocity.
4) Perf: run tools/perf_probe.gd at LOW against the previous commit and record both frame times in docs/plans/13-districts.md. If LOW is worse by > 1.5 ms, lower the LOW cap until it is not.

New files: `scripts/world/traffic_buffer.gd`, `tests/unit/test_traffic_buffer.gd`
Touches: `scripts/main.gd`, `docs/plans/13-districts.md`
Depends on: coop-check-fix

### balance-pass: Balance rows for every racket, old and new

tools/balance.gd _late_rackets plus new sections, all run headless on seeded sims:
- Existing gaps: Dorn's export orders (export_car), business payback with laundering and upgrades (Biz), corner dealers with and without syrup, races at a measured win rate (assume 55%).
- Retire the stale printer-at-worst FAIL as INFO (accepted 2026-11-23).
- New rows: $ per real hour for each gig (getaway, fare, hijack, pizza_drop), arms crates per tier, fight ring at a 60% win rate, street cons (pickpocket cap, ATM cycle, passing at quality 0.6), protection rounds versus passive, customers versus street sales, saturation impact on a downtown-only seller, lab upgrades payback, safehouse payback, mods as sinks, tier-2 scores per real hour, rep hours per rank (target: rank 5 at ~12 h, rank 7 at ~25 h, rank 9 at ~45 h), case file growth for a heist-heavy player (an indictment should not come before ~20 h), and paper trail for a big clean spender.
Add checks with the targets: no gig above $9k/real h before rank 5. Late-game money sinks should total at least 3x the income of 10 h of play after the Hustler layer (to avoid the 'nothing to buy' cliff).
Tune numbers only in data files (hustler_config.gd, gigs LIST, arms CRATES, etc.) where a check fails. Update the docs/ECONOMY.md tables.

Touches: `tools/balance.gd`, `docs/ECONOMY.md`, `scripts/sim/hustler_config.gd`, `scripts/sim/gigs.gd`, `scripts/sim/arms.gd`, `scripts/sim/rep.gd`, `scripts/sim/case_file.gd`
Depends on: business-depth, driving-gigs, truck-hijack, arms-trafficking, fight-ring, street-cons, protection-loans, customers, drug-market, lab-upgrades, safehouses, garage-mods, case-file, street-rep

### docs-tasks: Update TASKS.md, plans and LOOP_PROMPT for the full-game pass

docs/TASKS.md: add milestone 18 'Full game: depth and long play' with a sub-list mirroring every task id of this plan, ticked for the ones merged (check git log on main). Rewrite the stale items: milestone 3 'witnesses' line (done in milestone 4), plan 17's 'Not yet' (slot delete and title settings are done), plan 15's economy pass, and 9.5 'shared hits' (now done via HostEnemies). Update the overview table states for milestones 9, 11, 15, 16 and 17.
docs/ARCHITECTURE.md: document SimModule/SimModules (state.ext), Gigs, WorldJob/ExtraPlaces/EventTexts, HostEnemies, StealthRun, Director cards, Objective/MapData sources, and the rule 'new state goes in an ext block, no VERSION bump per feature; the integrator bumps once'.
docs/DESIGN.md: a short 'Systems added' section (rep ranks, per-district heat, case file, rivals' lifecycle, endings).
docs/LOOP_PROMPT.md: point 'next' at the remaining open items.
Run the whole test suite and record the count.

Touches: `docs/TASKS.md`, `docs/ARCHITECTURE.md`, `docs/DESIGN.md`, `docs/LOOP_PROMPT.md`, `docs/plans/9-full-game.md`, `docs/plans/15-boss.md`, `docs/plans/17-release.md`
Depends on: story-act-two, career-endgame, heist-board, big-scores, hud-compact, settings-title, traffic-density, balance-pass

## Progress

2026-12-01: waves 0-2 built by parallel agents (one git worktree and `feat/<id>` branch per task, merged
one at a time into main, then a static integration sweep per wave). 40 of 49 coding tasks are merged; main
was at `a2d9e82` after the wave 2 sweep, then `e770555` fixed a parse error in `scripts/sim/customers.gd`.
Martin asked for code only in this pass: no tests were written or run.

- Wave 0 (frameworks): sim-modules, world-job-registry.
- Wave 1: district-heat, player-profiles, street-rep, director-deck, heist-approaches, rival-ai-moves,
  host-enemies, stealth-kit, city-map, objective-tracker, phone-apps, crew-bodies.
- Wave 2: customers, player-skills, crew-roles, safehouses, lab-upgrades, business-depth, driving-gigs,
  case-file, informant-hunt, rival-bosses, turf-war, protection-loans, arms-trafficking, pharmacy-heist,
  truck-hijack, bank-finale, jewel-club-finales, docks-depth, garage-mods, wardrobe, fight-ring,
  street-cons, onboarding, notifications, gps-route, drug-market.
- Dropped: coop-check-fix (test tooling only).
- Not started (wave 3): story-act-two, career-endgame, heist-board, big-scores, hud-compact,
  settings-title, traffic-density, balance-pass, docs-tasks.

Checked so far: `godot --headless --import` reports no script errors, and the main scene runs headless and
starts in a window. Not checked: gameplay of the new features, the GUT suite, `tools/balance.gd`, co-op.

Notes for the next run:
- street-rep, objective-tracker and rival-ai-moves were coded before the SimModule registry was merged
  (their worktrees forked from `origin/main`); worktrees must branch from the local main.
- A git guard hook blocks `git add -A`; agents stage by path.
- `docs/plans/18-build-workflow.js` is the orchestration script (waves, worktree agents, serial merges,
  sweeps). To run wave 3, set `DONE` to every merged id and keep only the wave 3 run and the docs step.
- Run it first: `tools/test.sh res://tests` and `godot --headless -s tools/balance.gd`, then fix what fails.
