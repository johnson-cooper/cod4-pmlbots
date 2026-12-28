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

## Known gaps
No per-map playbooks (no verified data), no trade-awareness/comms, aim lethality not tuned to difficulty profiles, `[BOT]` naming, bot fill logic around humans.
