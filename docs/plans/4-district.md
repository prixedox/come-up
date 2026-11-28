# 4. First district

**Goal:** replace the greybox with one procedural district of a modern city: streets with parked cars,
pedestrians, and the Hustler places (fence, shark, garage, motel, fixer) at real addresses.

**Done when**
- The game starts in the district; every Hustler activity works there; the greybox is only used by tests.
- Frame time stays under 16 ms on the dev machine with 4 players.
- Saves remember where stolen cars were left.

**Size:** 6–10 weeks (most of it is buildings that don't exist yet).

## What the engine gives
- `EstateLayout` (a district as data: roads, blocks, buildings, props), validated; `WorldBuilder.build_streamed`
  with `WorldStreamer` cells; `GroundBuilder`, `LaneGraph`, `WalkGraph`, `Population` (pedestrians, cars),
  `CarSleeper`, `DayCycle`/`GameClock`, weather.
- All of it is shaped by Hradov '91: 1980s panel blocks, an industrial estate, a tram. No modern buildings.

## Tasks

### 4.1 Decide the district
- One district, ~400 × 400 m, mixed: a main road with shops, side streets of flats, a light-industry edge
  (garages, the fence's yard), a parking lot. Sketch it on paper first, then as an `EstateLayout`.
- `[?]` Where: a generic modern European city to match the engine, or US-style grid. Ask Martin.

### 4.2 Modern buildings (engine request)
- Needed: mid-rise flats with balconies (modern, not panel), shop fronts on the ground floor, a motel,
  a car wash, a small workshop with a roller door (the garage), a scrapyard (the fence).
- Ask the engine session for builder kinds, or write them in Come Up via a registry like CarSpecs.
  Prefer the engine: Hradov and voidheim might reuse them.

### 4.3 Layout and places
- `scripts/world/district.gd` builds the `EstateLayout`; `scripts/world/places.gd` names the addresses
  (fence, shark, garage, motel, fixer, dealer) as data, replacing the `Greybox` constants.
- `Main` reads places, not `Greybox.*_AT`. Keep `Greybox` for fast tests.

### 4.4 Parked cars by neighbourhood
- Parking spots from the layout (kerbside, lots). Mix by area: flats → beaters and estates, main road →
  sedans and vans, a nicer street → SUVs and coupes. Replaces `STREET_WEIGHTS`.
- Cars far away sleep (`CarSleeper`); a stolen and abandoned car stays where it was left.

### 4.5 Pedestrians
- `Population.spawn(layout, walk, lanes, seed, cars, player, crime_log)` with Come Up's MakeHuman people.
- They hear crimes (`hear`) and witness thefts (milestone 3.2).
- 2026-11-24: open problem for witnesses. Each player has their own townspeople, and Population moves its walkers
  to wherever its one player is. So the host's walkers are never near a guest's theft. Witnesses need townspeople the
  host simulates around every player, synced or at least decided by the host.

### 4.6 Save
- Stolen cars: save `{tier, kind, seed, xform}` per car; reload parks them where they were.
- VERSION bump and migration from the "parked by the garage" save.

### 4.7 Co-op and streaming
- 2026-11-24: done without streaming. The 400 m district is built whole on every player (WorldBuilder.build,
  ~5 s); WorldStreamer's 300/360 m radii would keep it all loaded anyway, so streaming waits for a bigger
  city. `tools/coop_check.sh` now has the guest steal the car farthest from the host (~310 m) and passes.
- Each player streams cells around themselves; the host must keep cells loaded near every player
  (cars there are simulated by the host). Test with 2 players at opposite ends.

### 4.8 Performance pass
- 2026-11-23: 32 townspeople cost ~0.45 ms each per frame headless (engine `Pedestrian`, same with engine bodies);
  reported to the engine session. Engine 0b774e9 cut it to ~10 ms for the crowd here (shared, loaded
  machine); what is left is walker physics, ~35 us each. The engine offers a physics LOD for far walkers if needed.
- 2026-11-24, first windowed run on the dev machine (Intel UHD 620, 1600x900, vsync off): 60-100 ms a frame
  at every GraphicsQuality level, though LOW cuts draw calls from ~2,100 to ~600. So it was CPU-bound, but the
  machine was busy with other jobs (load 5+ on 8 cores) and on/off A/B readings swung by +-50 ms between rounds.
  Only the 32 townspeople cost something every round (10-55 ms). Redo the measurements on an idle machine before
  changing anything. Likely steps: fewer townspeople (`Population.spawn(..., pedestrians)`), and apply
  `GraphicsQuality` from `Settings` (Come Up doesn't do this yet; it needs a settings screen to choose the level).
- 2026-11-28, `tools/perf_probe.gd` (windowed, one run with A/B cases; load 4-5): HIGH 102-113 ms,
  MEDIUM 66-98, LOW 39-59 (~650 draw calls). At LOW without townspeople 17 ms, shown but frozen 20-22,
  16 walking 43. Walkers cost ~1.3 ms each per frame windowed (vs 35 us headless): reported to the engine
  session. Come Up now applies GraphicsQuality from `user://settings.cfg` (Settings), F8 cycles it.
- Profile with 4 players, rain, night. Watch body animation (see the gait-clip cache bug, 2026-11-23),
  car count, shadow casters.

### 4.9 `[?]` AI traffic
- DESIGN.md cut it from the prototype. The engine has `TrafficDriver`/`LaneGraph`. Traffic makes chases
  (milestone 3) and stealing from a running car possible. Recommend: light traffic in the slice.
- 2026-11-28: done as recommended (no answer from Martin after two asks, so the default). The engine's
  traffic builds only its 1991 kinds, so Come Up spawns its own street kinds and attaches `TrafficDriver`.
  Engine 09338d4 made the district drivable: lanes cut at + crossings, three-point turns at dead ends,
  a per-road `lane_offset`. Lanes sit far enough in that traffic passes the kerb-parked cars
  (`District.*_LANE`/`*_PARKING`; the avenue's parking moved out to 4.8 m for the wide SUVs).
  The host drives; guests get [name, transform, velocity] per car 20 times a second and keep a
  frozen copy. Engine recycling moves traffic toward the host only, so a guest far away sees less.

## Order
4.1 → 4.2 (start early, it's the long pole) → 4.3 → 4.4 → 4.6 → 4.5 → 4.7 → 4.8 → 4.9.

## Risks
- Modern buildings are new art in code: the biggest unknown in the slice.
- Host simulating cells near 4 spread-out players may cost too much; fallback: players' cells only, cars
  outside them frozen.
