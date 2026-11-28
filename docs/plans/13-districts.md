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
- Perf not measured cleanly yet: other sessions were running Godot during every probe (load 7); redo on a
  quiet machine.
