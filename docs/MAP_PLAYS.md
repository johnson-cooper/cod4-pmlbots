# Map plays: how the playbook is built into the bots

Source: `COD4_PROMOD_COMPETITIVE_PLAYBOOK.md` chapters 9-14 (Backlot, Crash, Crossfire, Citystreets/District,
Strike, Vacant) plus the general chapters (2 roles, 3 movement, 5 utility, 6-7 round anatomy and patterns, 15
decision trees, 16.8 anti-bot checklist).

## What is and is not map-specific

The playbook is explicit that its landmark names (construction, blue house, B rooms, cycle, market, statue...)
must be bound to the real map **in the game**, and that coordinates must never be invented from overhead images.
This project has no human-verified callout data, so:

| Thing | Status |
|---|---|
| Spawn, bombsite and route geometry of each map | **Measured in the engine at map load** from the stock S&D spawn entities, the bombzone triggers and Bot Warfare's waypoint graph (`src/bw/maps/mp/bots/_pml_maps.gsc`). Nothing hand-typed. |
| Lanes (shortest route and up to two routes that really use other streets, per site and side) | Computed; the log prints one `pml: lanes ...` line per site with lane lengths and how different each lane is. |
| Which playbook plays exist on each map and how often they are picked | From the playbook text (the table below). The weights are a design choice, not a measured pro distribution. |
| Named landmarks (construction, B rooms, cycle, statue ...) | **Not bound.** A play says "E1 takes lane 0 foothold", not "E1 takes the construction doorway". Binding names needs human callout data (`NEXT_STEPS.md`). |
| Wallbangs, exact lineups, strafe jumps, leaning, pre-fire at learned spots | **Not implemented** (need verified in-game data / unsafe to guess). Stop-nades are chosen from geometry plus what the bots saw earlier in the match. |

So each map gets its own mix of plays and its own lanes, but the play *shapes* are the generic ones the playbook
describes on every map ("default foothold", "fast pressure", "split", "fake and switch", ...).

## The lane model

At map load (once per match, results kept in `game[]` across rounds):

1. Attacker and defender spawn = nearest waypoint to the centre of the stock spawn entities.
2. Dijkstra over the waypoint graph from each spawn. **Lane 0** = shortest route to the site.
3. **Lane 1 / lane 2** = the shortest route after the edges of the earlier lanes are penalised (x4, retried x14 if
   the result is too similar). A lane only counts as separate when at least 25 % of its waypoints are more than
   220 units from the earlier lanes (`pml_lane_count`).
4. The defenders get lane 0 and lane 1 from their own spawn.
5. **Contact point** of a lane = the first waypoint the defenders can reach no later than the attackers (path
   distance from each spawn). Used for smokes, aim points and information pushes.

Every position a play uses is a waypoint on a lane, so it is reachable by construction. Fractions below are
fractions of the lane length measured from the spawn end.

## Attack plays

| Play | What the bots do | Playbook ids |
|---|---|---|
| `default` | E1 lane 0 foothold (f 0.55 then 0.74), E2 lane 1 (0.50 / 0.70), R1 behind E1 on lane 0 (0.45 / 0.62), R2 and the bomb carrier further back (0.38 / 0.56, carrier -0.08), S long hold on the site. Execute at 22 s above the plant deadline: flash + smoke the site, take entry positions from the lane ends. Per-bot personality offset of -0.05..+0.06. | BL-A1, CR-A1, CF-A1, DI-A1, ST-A1, VA-A1 |
| `fast` | Same lanes, every fraction +0.10, forward phase 7 s instead of 12 s, execute 34 s above the deadline (the site is taken early; the plant still happens at the requested 20-30 s window). | BL-A2, CR-A2, ST-A2 |
| `split` | E1+R1 on lane 0, E2+R2 on lane 1. Neither group executes until both are in place (latched), unless the round clock forces it. | BL-A3, CR-A3, DI-A2, ST-A3, VA-A2, CF-A3 |
| `fake` | E2 and R1 show pressure on lane 0 of the other site (f 0.80) and smoke it at about 28 s; the rest stage for the real site; the fakers rotate for the execute. | CR-A4, CF-A4, ST-A4, VA-A3, BL-A4b |
| `delay` | Hold the forward positions until 24 s so the usual opening stop-nades expire, then take the ground; execute 14 s above the deadline. | BL-A4, DI-A4 |
| `smoke` | R1 smokes the contact point of lane 0 once in place; E1 waits for it (max 16 s). | CF-A2 |
| `adaptive` | Go for the middle first; at 20 s, if the team has seen an enemy at the planned site, switch to the other site. | DI-A3 |
| lurk (modifier, 35 % of default/split/fast) | R2 (if not carrying the bomb) watches the third lane at f 0.5 until the execute. | playbook 7 table "Lurk" |

Plant timing is unchanged: the carrier commits so that the plant completes in the last 20-30 s (adjusted for
player advantage / deficit).

## Defence plays

Site responsibility (stack / other / roamer) is unchanged. Inside a site the entry roles (E1, E2) hold the forward
end of the defenders' own lane to that site (the first contact), R1/R2 hold rings around the site, S holds a long
line (shorter on Citystreets and Vacant).

| Play | What the bots do | Playbook ids |
|---|---|---|
| `balanced` | E1 lane 0 at f 0.62, E2 lane 1 at 0.62, rifles on the site, scope long. | BL-D1, CR-D1, CF-D1, DI-D1, ST-D1, VA-D1 |
| `antirush` | E roles wait further back (f 0.80) for 14 s, one opening frag at the attackers' lane-0 point they should reach about 3 s after the throw (only if 450-950 units away and safe), then step up to 0.62. | BL-D2, CR-D2, DI-D2, ST-D2, VA-D2 |
| `passive` | E roles at f 0.88 (near the site), scope a bit further back: give up the wide early peeks. | BL-D3, ST-D3, VA-D3 |
| `denial` | E1, E2 and R1 all take forward lane positions (0.58) on both lanes; the other rifle holds the site. | CF-D2 |
| `bait` | Balanced setup; the scope relocates after contact. | CR-D3, CF-D3 |
| `push` | Balanced; at 25-70 s, if nothing has been seen for 20 s and 4+ defenders are alive, E1 takes the lane-0 contact point for 10 s and falls back on any sighting or a teammate's death. | DI-D3 |

All snipers (both sides) relocate to a different line, at least 300 units away, after an exchange in which they
had an enemy in sight (not more often than every 14 s).

## Per-map weights

(percent; map profile in `_pml_maps.gsc`; maps without a profile use a generic mix)

| Map | Attack | Defence |
|---|---|---|
| Backlot (vertical) | default 28, fast 14, split 24, delay 22, fake 12 | balanced 40, antirush 30, passive 30 |
| Crash (vertical) | default 28, fast 24, split 24, fake 24 | balanced 30, antirush 30, bait 40 |
| Crossfire | default 28, smoke 22, split 22, fake 28 | balanced 30, denial 30, bait 40 |
| Citystreets (short scope lines) | default 26, split 26, adaptive 24, delay 24 | balanced 35, antirush 30, push 35 |
| Strike | default 28, fast 26, split 24, fake 22 | balanced 35, antirush 35, passive 30 |
| Vacant (interior, short scope lines) | default 36, split 34, fake 30 | balanced 40, antirush 30, passive 30 |

Vertical maps (Backlot, Crash) let teammates share a spot's footprint when they are on different floors (more
than 70 units apart in height), so holds stack floors instead of everyone watching the same level.

## Conditioning (playbook 7.3, 16.8)

The play used each round is remembered. If that team lost the round, the same play is half as likely next time;
after two failures in a row it is excluded for a round. Site choice still avoids attacking the same site three
rounds in a row, and defenders weight the site the attackers hit most often.

## Other playbook items and their status

| Item | Status |
|---|---|
| Roles E1/E2/R1/R2/S, trade buddies, staggered starts | done (earlier work) |
| Stop nades from learned hot spots | done (match-local learning) |
| Stop nade from geometry (antirush) | done, landing accuracy unverified |
| Flash / smoke / late frag, utility staggered | done |
| Numerical advantage / deficit changes the plant deadline | done |
| Post-plant spread, contest only on heard defuse | done |
| Retake: group, flash, one defuser, finish even if all attackers are dead | done |
| Leave sprint before the contested threshold | done: sprint is only forced while a hold is more than 650 units away |
| Scope relocation after a revealing shot | done (both sides) |
| Personalities (more / less forward) | done (positional offset only) |
| Vertical exposure on Backlot / Crash | partial (floor stacking only) |
| Pre-fire at learned spots, wallbangs, lineups | not implemented (need verified data) |
| Strafe jumps, jump shots, leaning, drop-shots | not implemented |
| Reload discipline | stock Bot Warfare behaviour |
| Binding landmark names to coordinates | not possible without verified callouts |

## Test evidence
Every map ran 13 minutes with 10 bots under movement telemetry (TEST_RESULTS T13): no script errors, no loops or spins, short stalls only. That test proves bots keep moving and plays execute; it does not measure how good or human the plays look.
