# 15. Operator and Boss layers

**Goal (DESIGN.md phases 3-4):** a late game where the crew holds parts of the city against rivals, runs them through
lieutenants and buys the people who could stop it. The player still goes into the field any time.

## Systems (all in the sim, host-run, saved, unit tested)
- **Territory.** Each district (`Districts`) has the crew's control and one rival's, 0-100. The crew *holds* a
  district at control ≥ HOLD: every night it pays protection money and its deals bring less heat.
  Control rises with work done there (deals, corner dealers, shakedowns) and falls slowly without it.
- **Rivals.** Two organisations, each starting strong in one district (the Varga family at the docks, the Kings
  downtown). Once a day each acts: expand into the district where the crew is weakest, hit the crew (rob a corner
  dealer, burn stock, beat up a worker), or, when losing, offer a truce for tribute.
- **Shakedowns.** A rival's front in its district (a mark in the world): a gun on the manager for a few seconds takes
  their cash and moves control from them to the crew. Brings heat and rival anger.
- **Lieutenants.** A loyal crew member with enough days in can be put in charge of a held district: control there
  doesn't decay and protection pays more; a greedy one with low loyalty may sell the district to its rival.
- **Politics.** Bought with clean money, by the week, at City Hall downtown: the police captain (heat falls faster),
  a councillor (protection pays more), a judge (bail is free). Missing a week ends the arrangement.
- **Director.** A daily roll that keeps the late game moving, weighted by the state: a police operation in the
  hottest district, a contract worth taking, a market shift (one product's price up or down for days), rival moves.

## World and UI
- Rival fronts (a bar at the docks, a club office downtown) as marks; City Hall as a mark.
- The phone gets the city: each district's control (crew / rival), who holds it, lieutenants, bribes due.

## Tasks
- 15.1 Territory data and control, protection income, decay; save v16.
- 15.2 Rival AI: daily expand / hit / truce.
- 15.3 Shakedowns at rival fronts (world + op).
- 15.4 Lieutenants and betrayal.
- 15.5 Politics at City Hall.
- 15.6 Director events.
- 15.7 Phone city page; balance pass in ECONOMY.md.

## Progress
- 2026-11-28: 15.1-15.6 done in a first pass (`Empire`, save v16, test_empire): control per district against the
  Vargas (docks, Old Town) and the Kings (downtown, suburbs); 60 holds and pays $300-900 protection a night, -2 a
  night unled; deals move control (0.5 a unit); shakedowns at the rivals' fronts (gun out, F) take $400-1200 and 15
  control and anger them; an angry rival burns stock or robs cash; $2000 buys a week's truce (G at a front); a
  worker with loyalty 6+ and 10 days runs a held district (H to pick them, G where you stand), and a greedy,
  disloyal one may sell it; City Hall downtown sells the captain, a councillor and a judge for clean money by the
  week; the director shifts a product's price or runs a police operation. The phone lists the city.
- Rivals in the world, first pass: two armed guards at each front (FrontGuards). A gun drawn near them, or a
  rival at anger 70+, starts the fight; a shakedown needs them down; new ones come 3 minutes after the player
  leaves. Each player's guards are their own (co-op hits with 9.5).
- Raids you can fight: an angry rival now sends three armed men to the flat (else the garage) for four hours
  instead of hitting at once; the phone says where and by when. Met there and put down, they pay $200-700 off
  their bodies and calm the rival by 20; nobody home by then, they burn stock or rob cash as before. Save v18.
- Corner dealers per district: C on a worker sets them dealing in the district the player stands in. Their sales
  use that district's price, heat and undercover odds and the market, win it control like a hand-to-hand sale,
  and on a rival's held ground get robbed twice as often. Save v19 (older crews deal in Old Town).
- Not yet: truce offers
  the rival makes, the economy pass in ECONOMY.md.
