# BOT_DESIGN

Module: `src/bw/maps/mp/bots/_pml_sd.gsc` (replaces BW `bot_sd_attackers/defenders`). Perception, aim, movement stay in Bot Warfare. Only information a human has is used: own state, teammates, bomb state, round clock, "hearing" a site in use within range.

## Round plan (rebuilt every round)
- Attack site random per round. `deadline` random 21-30 s = round-clock remaining when the plant should COMPLETE.
- Bomb pickup: nearest attacking bot fetches a dropped bomb.
- Phases for attackers: forward staging (ring 1300-2000 from site, first 12 s) -> set positions (650-1100, repositioned every 12-25 s) -> execute at `deadline+22` s remaining: flash/smoke at the site from outside, take entry positions with LOS (120-450 from site) -> carrier commits at `deadline + 5 + eta + 1` and plants. Sniper bots hold a long-angle position (800-1500, LOS to site). If all enemies are dead, plant immediately.
- Plant aborted if threatened unless <14 s remain. Never plants into a teammate-occupied site use (`isInUse`).
- Post-plant: crossfire positions 350-800 with LOS to the bomb; a defuse heard within 1400 units makes bots contest the site and sometimes frag it.

## Defense
- Slots round-robin: site A, site B, roamer (midpoint/rotator). Hold positions 200-650 from the site with LOS (snipers 800-1500). Repositioned every 18-35 s. A plant heard within 1600 units: frag + push to stop it.
- Retake: group outside (700-1100) until bomb remaining <= 28 s, then nearest bot defuses behind one flash while others cover from angles. No defuse attempted below 7.5 s.

## Grenades
`pml_nade(target, type)`: refuses if a teammate is within 300 units (friendly fire is on), if no clear line to the aim point, or out of range (frag 300-1000, flash 200-1000). Loft is a heuristic (aim point raised by 40 + 0.3*dist); landing is not verified.

## Classes
`pml_pick_team_class`: fills shortfall against 2 assault / 2 specops / 1 sniper, validated by Promod `verifyClassChoice`; extras are assault. No perks, no killstreaks (`bots_play_killstreak 0`).

## Leash
`_bot_internal.walk_loop`: a bot with `pml_hold` set that is >450 units from its goal returns to the goal instead of chasing a target across the map.

## Difficulty (src/.../_pml_skill.gsc)
`pml_difficulty` 1 Rookie, 2 Club, 3 Scrim, 4 Veteran (default), 5 Elite; `pml_difficulty_allies/axis` override per team; `pml_legacy_skill 1` restores stock BW skill. Levels change aim_time, reaction (init/react), aim error amount and residual tracking wobble, target memory, view cone, range and target bones. Per-bot persistent jitter on timings (0.85-1.20) and aim error (0.80-1.25). No hidden info at any level. All values are tuned guesses, not measured human data.

## Playbook integration (COD4_PROMOD_COMPETITIVE_PLAYBOOK.md, user supplied)
Used: role slots E1/E2/R1/R2/S from classes, staggered openings, trade buddy spacing, tempo variants (default/delay/fake), site conditioning, numerical-advantage/deficit tempo, post-plant spread, no hunting after plant, retake with single defuser, defuse-after-wipe, belief-style team intel (sightings only, aged), opponent tendency stacking, learned stop-nades from observed early contacts, anti-bot checklist items (staggering, jitter). NOT implemented: map-specific lineups/wallbangs/routes (playbook has no coordinates; must be captured in-engine), strafe-jump routes, lurk role, comms/callouts, per-personality archetypes.

## Movement
`stance_loop`: bots with a far script goal and no target stand and sprint instead of random crouching.

## Known gaps
No named-landmark playbook binding (no verified data; plays and lanes are per-map, see MAP_PLAYS.md), no trade-awareness/comms, aim lethality not tuned to difficulty profiles, `[BOT]` naming, bot fill logic around humans.

## Map plays and anti-stuck (v1.1.0)
- `_pml_maps.gsc`: per-map play profile (weights + playbook ids) and a lane model (shortest route and alternative routes per site, computed at map load from spawns, bombzones and the waypoint graph); see `docs/MAP_PLAYS.md`.
- Anti-stuck, in layers: (1) at map load each waypoint link is traced with the player hull (`playerphysicstrace`) and blocked links are dropped if the graph stays connected; (2) goals are issued once, never per tick (the old bomb-fetch bug); (3) `pml_watchdog` per bot: stationary for 3 s -> restart walk, 6 s -> learn/cut the blocked link + side-step, 12 s -> give up the hold spot (remembered as bad for the match), 22 s -> relocate to a nearer waypoint; (4) a no-progress detector (moving but 80+ units closer to the goal not achieved in 16 s) feeds the same ladder, and a bot that gives up twice in 70 s is relocated at once; (5) ledge hop is a single jump unless the rise needs two.
- Telemetry for testing: dvar `pml_telemetry 1` prints `PMLT;` lines per bot per second; `scripts/analyze_motion.py` flags STILL / LOOP / SPIN; `scripts/motion_batch.ps1` runs maps in parallel.
