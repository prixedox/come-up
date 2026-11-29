# 13. More districts

**Goal (plan 9):** three districts joined by roads and drivable end to end, with streaming.

## Shape
The city grows east from the first district (x 0–400) to 800 m wide, one layout and one lane graph:
- **First district** (x 0–400): unchanged. The hustler's corner, the square, the side streets.
- **Downtown** (x 400–800, north of the main road): tall modern blocks, the bank (moved from the avenue),
  the jeweller's second branch later, offices. RICH parking mix.
- **Docks** (x 400–800, south of the main road): warehouses and sheds on concrete yards, gantry cranes and
  freight wagons by the rails, the warehouse shipment moved here. Vans and pickups at the kerbs.
- Suburbs (houses, a mall) come third, north of the first district, once two districts hold 30 fps.

The main road and both side streets run on to x = 800; a second avenue at x = 600 and side streets at x = 480
and x = 720 cut the east half into cells like the west's.

## Tasks
- 13.1 Layout: the east half's roads, cells, buildings and props; kerb parking with each district's mix;
  places checked to stand on pavement (test_district covers every address).
- 13.2 Streaming: build with `WorldBuilder.build_streamed` and a `WorldStreamer` following the player once
  the city is wider than its 300 m load radius. Co-op: each machine streams around its own player; the
  host drives traffic on lanes (no building collision needed). Engine request if the host needs
  several targets.
- 13.3 Move the bank to downtown and the warehouse shipment to the docks; a district name on the HUD.
- 13.4 District heat and prices: the police are quicker downtown, product sells dearer there, parts
  cheaper at the docks fence (later, with 10's demand by neighbourhood).
- 13.5 Perf check at LOW on the UHD 620 (the probe), with the bigger city.

## Engine requests
- Shipping containers (stackable, several colours) for the docks yards.
- Modern blocks taller than 8 floors for downtown towers.

## Risks
- Perf: twice the buildings and walkers. Streaming is what keeps it in budget; check with the probe.
- Co-op: a guest far from the host drives through cells the host hasn't built: their own car is theirs
  to simulate, so only host-driven traffic there matters, and it follows lanes.

## Progress
- 2026-11-28: 13.1 and 13.2 done: the east half (downtown's eight-floor blocks, the docks' yards with
  warehouses, sheds, gantry cranes and wagons), joined by a side street at x = 400; the city builds
  streamed around each player. 13.3: the bank stands downtown on the east avenue, the shipment truck in the
  first docks yard; the HUD names the part of town (Old Town, Downtown, The Docks).
- Perf, A/B against d78b737 back to back under the same load (~6-7, other sessions running Godot): LOW
  47 ms before, 52 ms after; physics 15 vs 12 ms and script 20 vs 19 ms a tick, 4124 vs 6286 nodes. The
  bigger, streamed city costs little; the frame is script-bound (walkers, traffic). Earlier one-off probes
  swung 30-140 ms with the load and mean nothing alone: always A/B.
- 13.4 (deals): hand-to-hand sales pay 1.4× downtown and bring 1.5× the heat and undercover chance; the docks
  pay 0.85× with 0.6× heat and half the undercover chance (`Districts`). Not yet: police response by district,
  corner dealers per district, a fence at the docks.
- Suburbs: the city is 800 × 600 now; south of a street at z = 400, two bands of houses and gardens along the
  whole width, a street through the middle at z = 480, and a three-floor mall with its car park (cell 2,4).
  Deals there pay 1.2× with 1.3× heat. Engine request still open for detached houses (TownBuilder has rows only).
