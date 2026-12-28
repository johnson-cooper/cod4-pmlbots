# Strike (mp_strike) + general Promod LIVE 2.20 S&D game sense

Research date: 2026-12-28. Text sources only. No video was watched.

## 0. Read this first: how much is actually sourced

- **Strike-specific tactical text (callouts, openings, plant spots, rotations) could not be found in any retrievable text source.**
  - The community wiki (codpromod.fandom.com) returned HTTP 402 for every URL form.
  - The only Promod callout collections found (Raid archive, CyberGamer) publish Strike callouts **as images only**.
  - I have **not** invented callout names, coordinates, or openings. Section 1 says what is known and what is missing.
- **Hard numbers for rules, classes, grenades and weapons come from the Promod 2.20 source in this repo** (`refs/promod4`). I read it directly, so these are high confidence.
- **Game-sense claims in Part 2 (tempo, roles, utility habits, movement, comms) are mostly not backed by a fetched source.**
  - The fetched pages were thin, general, or not Promod.
  - Where I wrote them from general CoD4/CS-style S&D knowledge, they are tagged `PRIOR` and **UNVERIFIED**.
  - Treat `PRIOR` items as tunable defaults, not facts.

Confidence key: high / medium / low. "Corr." = corroborated by 2+ independent sources (Y/N).

## 1. PART 1 - mp_strike (Strike)

### 1.1 Verified facts

| ID | Claim | Source | Type | Date | Conf. | Corr. |
|---|---|---|---|---|---|---|
| S1 | On mp_strike, attackers = `allies` (marines), defenders = `axis` (opfor); both teams use the desert soldier type. | `refs/promod4/maps/mp/mp_strike.gsc` (lines ~14-19) | first-party game script | Promod 2.20 | high | N (single file, authoritative) |
| S2 | Strike is in the Promod LIVE competitive ("LAN") map pool: Backlot, Crash, Crossfire, District (mp_citystreets), Strike. | https://gamer.lk/rules/cod4/ (6.6) and https://help.fshost.me/games/cod4/mods/promodlive and https://uhost.gg/guides/cod4mw/promod; Scribd rules summary (fetched, truncated) | rules / host docs | undated | high | Y |
| S3 | Strike is a large urban desert town with a marketplace lined with shops, many buildings with interiors and upper levels, and heavy street action. The two roads through it are the largest open space. | https://forums.bf2s.com/viewtopic.php?id=87940 (post 2007-12-26); search-result snippet of the callofduty.fandom.com Strike minimap page | forum / wiki snippet | 2007 / undated | medium | Y (loose) |
| S4 | Vanilla item-spawn landmarks (useful only as a place-name vocabulary, not tactics): a store near a "T-intersection", a hotel at the south end, a nursery east of the store, a cafe across from a statue, a market toward the north. | search-result snippets only. The pages https://callofduty.fandom.com/wiki/Strike_(map) and `.../File:Strike_minimap_overlay_CoD4.png` returned HTTP 402 when I fetched them. | wiki snippet | undated | low | N |
| S5 | Competitive Strike callouts exist but only as an image. A Raid archive thread titled "Promod Call outs on all maps" has a "Strike;" heading followed by one image and no text. | https://archive.raid-gaming.net/topic/1413-promod-call-outs-on-all-maps/ | forum | 2015-05-02 | high that no text exists | N |

### 1.2 What I could not get (do not treat as known)

- Callout names, bomb-site (A/B) identities and locations, and spawn-to-site routes.
- Attack openings (fast/default/slow), team splits, plant spots, post-plant positions.
- Defender setups, rotations, retakes, and Strike-specific grenade lineups.
- Risky spots and typical mistakes on Strike.
- Whether Strike's bomb sites are labeled A/B in the same way as other maps. The bomb-zone label comes from the map entity data (`_gameobjects::getLabel()` in `sd.gsc`/`_gameobjects.gsc`).
- Image URL for Strike callouts: `http://i.gyazo.com/2b6845501a25d88d583293970c7f8064.png` (from the Raid archive). It now returns HTTP 503.

### 1.3 How the bot project should get Strike data

All of this follows the repo master prompt, which says coordinates must come from telemetry or the waypoint editor.

1. A human reads the callout image via the Raid archive, the CyberGamer thread, or the wiki Maps page, and transcribes the names. **Do not guess names from this document.**
2. In-engine, dump `mp_sd_spawn_attacker`, `mp_sd_spawn_defender` and the `bombzone` trigger origins for Strike. They are entities loaded by `sd.gsc` and queryable at runtime. Measure travel times spawn -> site per route.
3. Build the opening templates from measured travel times, using the generic structures in Part 2 and section 3. The shapes below are generic S&D patterns, **not Strike-specific facts**:
   - Fast split: 3-2 or 4-1 toward one site, the rest holding the lurk or cover lane.
   - Default: spread to take map control, then commit to one site. A lurk/rear player is common.
   - Slow: hold until the clock reads about 0:55-0:45 left, then commit.
   - Defense: 2-2-1, or 3-2 with a rotator. Rotate on first contact or after a utility sound cue.

## 2. PART 2 - General Promod LIVE 2.20 S&D

### 2.1 Rules and settings (first-party, high confidence)

All from `refs/promod4`, a local copy of Promod LIVE V2.20 EU, unless noted.

| ID | Claim | Source file | Conf. | Corr. |
|---|---|---|---|---|
| R1 | Comp S&D: bomb timer 45 s, plant 5 s, defuse 7 s, 1 life per round, timelimit 1.75 min (1:45), no multibomb, `scr_sd_scorelimit 0`. | `promod/comp.gsc` lines 14-24 | high | Y: https://gamer.lk/rules/cod4/ (bomb 45, defuse 7, plant 5, time limit 1.45 [sic], 13 to win, side switch at round 12) and the Scribd summary (1:45, 45 s) |
| R2 | Round limit varies by mode: `mr#` sets rounds per half, default 10. `match_mr12` = 24 rounds. Comp default is `scr_sd_roundlimit 20`, `roundswitch 10`. | `readme.txt`, `comp.gsc`; https://help.fshost.me/games/cod4/mods/promodlive | high | Y |
| R3 | Class limits per team: assault 64 (unlimited), specops 2, demolitions 1, sniper 1. gamer.lk states the same limits as 1 Sniper, 1 Demolition, 2 SMG, 5 Assault. | `promod/comp.gsc` 75-78, `_promod.gsc` 15-18; https://gamer.lk/rules/cod4/ (6.4) | high | Y |
| R4 | Allowed primaries. Assault: M16, AK-47, M4, G3, G36C, M14, MP44. SMG (specops): MP5, Uzi, AK-74u. Demolitions: Winchester 1200 or M1014 shotguns. Sniper: M40A3 or Remington 700. Sidearms: Beretta, Colt .45, USP, Desert Eagle, gold Deagle. Only the silencer attachment is allowed. Default loadouts: assault AK-47, specops AK-74u, demolitions Winchester 1200, sniper M40A3. All default to a Desert Eagle. | `promod/comp.gsc` 80-148; https://uhost.gg/guides/cod4mw/promod (assault/SMG/sniper lists) | high | Y |
| R5 | **Every player gets 1 frag grenade plus 1 special grenade, flash OR smoke, chosen per class.** The comp default in `comp.gsc` is smoke for all four classes, but the player's saved choice overrides it (`loadout_grenade`, toggled in the menu or quick messages). Each is `startAmmo 1`. | `maps/mp/gametypes/_class.gsc` `giveLoadout` lines 18-40; `_promod.gsc` 75-96, 307; `_quickmessages.gsc` 154-161; `promod/comp.gsc` 126-147 | high | N |
| R6 | Grenades are given only after strat time ends. During strat time (default 6 s; 10 s in LAN knockout) players have `moveSpeedScale 0` and the round clock has not started. | `_class.gsc` 38-43; `promod/modes.gsc` 145, 282; `promod/strattime.gsc` | high | N (uhost.gg says 8 s default, which conflicts; the local code says 6) |
| R7 | Assault class moves at 0.95x speed. Every other class is 1.0x. | `_class.gsc` line 43 | high | N |
| R8 | The stun grenade is disabled. No perks (rules page). Banned: P90, Scorpion, M21, Dragunov, Barrett, .50cal, LMGs. | https://gamer.lk/rules/cod4/ (6.3) | high | N (league rule; Promod ruleset contents match R4) |
| R9 | A plant or defuse restarts from 0 every time it begins (`curProgress = 0` in `useHoldThink`). Partial progress is not kept. While using, the player is linked to the trigger, weapons are disabled, move speed is 0 and jumping is off. The use is cancelled by releasing use, by throwing a grenade, by melee, by leaving the trigger, or by dying. | `_gameobjects.gsc` ~880-935, `_disableWeapon` ~1389 | high | N |
| R10 | Plant completion pauses the round timer (`pauseTimer`) and starts a fresh 45 s bomb timer (`setGameEndTime(now + bombTimer)`). Planting with any time left on the clock gives the full 45 s. | `sd.gsc` `bombPlanted` 453-462 | high | N |
| R11 | If the round timer reaches zero with no bomb planted, **defenders win** (`onTimeLimit`). Whether an in-progress plant at 0:00 completes is not established; `checkTimeLimit` fires at the end time. | `sd.gsc` 207-213, `_globallogic.gsc` 1138+ | high (win condition); unknown (edge case) | N |
| R12 | Round-end rules: all attackers dead before plant = defenders win. All attackers dead after plant = the round continues until defuse or explosion. All defenders dead = attackers win, even if no bomb is planted. | `sd.gsc` `onDeadEvent` 188-204 | high | N |
| R13 | Friendly-fire mode 1 is on (`scr_team_fftype 1`). A teammate **can be flashed at full duration** by your flash, and frags hurt teammates. | `comp.gsc` `scr_team_fftype`; `_flashgrenades.gsc` 55-85 | high | N |
| R14 | Flash blind duration = `amount_distance * amount_angle * 6` s. `amount_angle` is clamped to at least 0.35, and values above 0.8 become 1. Anything under 0.25 s is ignored. So looking away still gives about 35% of the potential duration. | `maps/mp/_flashgrenades.gsc` `monitorFlash` | high | N |
| R15 | Grenade weapon-file values: frag `fuseTime 3.5`, blast radius 256, inner damage 270, outer 67.5. Flash `fuseTime 1.5`, radius 800 (min 200). Smoke `fuseTime 1`. All have `maxAmmo 4`, `startAmmo 1`. Throw speeds: frag/flash 940, smoke 960 (raw units). Cook/hold-off behavior (`cookOffHold 0`) is not interpreted here; confirm in-engine. | `weapons/mp/frag_grenade_mp`, `flash_grenade_mp`, `smoke_grenade_mp` | high (the fields); medium (my reading of them) | N |
| R16 | Weapon raw numbers (damage / minDamage / minDamageRange / fireTime s / reload s): AK-47 40/30/2000/0.085/2.5 (3.25 empty); AK-74u 50/5/1500/0.078/2.5; Winchester 1200 40/10/500/0.283/0.567 per shell; M1014 30/10/600/0.2/0.567; M40A3 70/70/5000/rechamber 1 s; R700 same damage/range, clip 4; Desert Eagle 50/30/1200/0.1/1.96. Clip sizes: AK 30, AK74u 30, M40A3 5, R700 4, W1200 7, M1014 4, Deagle 7. | `weapons/mp/*` | high | N |
| R17 | Promod forces `phys_gravity -800`, `rate 25000`, `cl_maxpackets 60-100`, `com_maxfps 40-250`. Falling damage starts at 140 and maxes at 350 (`bg_fallDamageMin/MaxHeight`). There is no flinch (V2.13), no ragdolls (V2.12), and shooting is not allowed during strat time. | `readme.txt`; `promod/comp.gsc` 157-158; `promod/client.gsc` 86 | high | Y partial: uhost.gg (gravity "~75%", `com_maxfps 40-250`) and egcodclan.blogspot.com (333 fps restricted on Promod) |
| R18 | Spawn: attackers and defenders spawn at a random `mp_sd_spawn_attacker` / `mp_sd_spawn_defender` point (`getSpawnpoint_Random`), so which player starts where varies per round. | `sd.gsc` `onSpawnPlayer` | high | N |

Note: the uhost.gg page also lists perks (Stopping Power, Bandolier, Deep Impact). That is an older ruleset. It conflicts with the task statement (no perks) and the gamer.lk rules page, so treat it as stale (low confidence).

### 2.2 Round tempo - all PRIOR / UNVERIFIED unless noted

No fetched Promod source gives plant-timing statistics. The clock facts R1, R10, R11 are verified. The rest is design guidance.

| ID | Claim | Source | Conf. | Corr. |
|---|---|---|---|---|
| T1 | Round clock is 105 s of live play after strat time. Planting at any point before 0:00 gives a full 45 s post-plant. Attackers lose on time with no plant. This asymmetry (attackers need a plant, defenders only need to survive) makes late plants a normal tactic. | R1, R10, R11 | high | N |
| T2 | A plant needs 5 s of exposed, immobile, weapon-disabled time. A defuse needs 7 s. A bomb planted with 45 s left means a defuse must **start** by about 7 s before detonation, with travel time on top. | R1, R9 | high | N |
| T3 | Typical tempo buckets: **fast/early** (contact in the first ~20-30 s, plant by roughly 0:55-1:10 remaining), **default/mid** (contact 0:30-1:00 elapsed, plant around 0:35-0:55 remaining), **late/slow** (hold and win fights, plant under ~0:35 remaining). The numeric windows are **my estimates, not measured or sourced**. | PRIOR | low | N |
| T4 | A generic S&D guide recommends not committing to a plant or defuse you cannot finish: "if you can't finish a plant or defuse, don't bother... go for the kill if the enemy has someone left." | GameFAQs "Search & Destroy FAQS 101" (via search snippet; the page returned 403 on fetch), https://gamefaqs.gamespot.com/boards/939213-call-of-duty-4-modern-warfare/45176081 | low | N |
| T5 | Last-alive diversion: throw a smoke or noise at one site, then plant at the other. Prone ambush: lie in wait, then pop up when you hear the plant sound. | se7ensins thread (search snippet only; the page returned 403), https://www.se7ensins.com/forums/threads/cod-4-tips-for-search-and-destroy.58831/ | low | N |

Deadline behavior of the bomb carrier (PRIOR, UNVERIFIED): The carrier stays with the pack and does not lead entries. As the clock falls, the carrier moves toward the committed site's plant zone. If the pack is dead or stalled with the clock low, the carrier takes the closest plantable spot even if exposed, because a plant before 0:00 gives a full 45 s that defenders must still beat.

### 2.3 Roles and class composition (R3/R4 verified; roles PRIOR)

- **Hard limits (high):** at most 1 sniper, 1 demolitions (shotgun), 2 specops (SMG), and the rest assault, so 5 players have **at least 1 assault**. Typical comp lineup (PRIOR): 3-4 assault AK-47 or M4, 0-1 specops AK-74u, 0-1 sniper. The shotgun class is unusual in comp, because the repo's default of Winchester 1200 for demolitions does not imply competitive usage. UNVERIFIED.
- **Role mapping (PRIOR):**
  - Assault: entry and mid-range holds, main rifle. Takes a 5% speed penalty (R7).
  - SMG (AK-74u): fast or lurk/flank, close-range clearing. Damage falls off to 5 beyond 1500 range per the weapon file (R16).
  - Sniper (M40A3/R700): long-lane hold or opening pick. Every shot needs rechamber (1 s), and the scope drops during rechamber (uhost.gg).
  - Shotgun (W1200/M1014): close-range site hold or entry.

### 2.4 Grenade/utility doctrine (R5, R13-R15 verified; use cases PRIOR)

- **Availability (high):** every player has exactly 1 frag and 1 flash-or-smoke. There is no stun and no second flash. A bot must choose its special grenade during loadout, and it cannot have both.
- **Flash (R14/R15):**
  - It is a 1.5 s fuse with a very large radius and no damage.
  - The effect scales with distance and with how much you face it, with a floor at 0.35 of the angle factor. So a pop-flash around a corner still affects someone whose eyes are partly toward it.
  - **Team flashes hurt you**, because friendly flash applies fully with fftype 1.
- **Frag (R15):** 3.5 s fuse. Splash is lethal at close range and drops to 25% (outer 67.5 vs inner 270) at 256 units.
- **Smoke (R15):** 1 s fuse. Blocks sightlines and gives cover for plant/defuse.
- **Standard uses (PRIOR, UNVERIFIED):**
  - Flash: before entering a site; around or over cover before a peek; to take a defuser or planter off the bomb.
  - Frag: at a known held angle; onto a plant spot or on top of the bomb to block a defuse (the blast kills a defuser inside radius).
  - Smoke: to block a long lane, to cover a plant or defuse, or to fake toward the other site.
- **Cooking:** weapon fuse is 3.5 s for frag. Whether Promod allows hold-to-cook is unconfirmed in text here. If it does, a bot throw budget is "fuse - held time - flight time".
- **Common mistakes (PRIOR):**
  - Self-flash or team-flash.
  - A frag thrown into a wall and bounced back.
  - Throwing nothing.
  - Spending the flash early.
  - Throwing smoke where the team must pass.
  - Smoke thrown while you are running past.

### 2.5 Movement and mechanics (mostly PRIOR; some verified)

- **Verified or sourced:**
  - Strafe-jumping exists in Promod, and gravity is forced to -800 (R17).
  - Promod restricts `com_maxfps` to 40-250 (R17; uhost.gg). The egcodclan guide says 333 fps is restricted on Promod servers because of higher jumps. It is dated 2015-07 by URL, with comments to 2020.
  - A movement guide (https://egcodclan.blogspot.com/2015/07/a-guide-to-cod4-jumping-techniques-pc.html): strafe jumps hold W+A while rotating the mouse mid-air to gain distance. Medium confidence for PC CoD4 in general.
  - The phantasy movement video (https://www.youtube.com/watch?v=hoZKl1nqdMQ) title is "CoD4 ProMod Movement Tutorial", author phantasy (oEmbed). **Description, chapters and transcript were not retrievable.**
- **PRIOR (UNVERIFIED), habits and timings:**
  - Peeking uses a fast strafe out and back (shoulder peek) rather than a full stop.
  - Players pre-fire common angles.
  - Crouch is used for held angles. Prone is rare and mostly used by lurkers.
  - A reload is done only after a fight, out of line of sight.
  - Switching to the pistol is faster than reloading an empty rifle under close threat (an AK-47 empty reload is 3.25 s, R16; Deagle ready time is short).
  - Knife is used for fast closing runs.
  - Jump-shoot is mostly cosmetic or used for dodging, because accuracy mechanics penalize jumping.
- **Bot implication:** randomized strafe patterns during a firefight, with human-like acceleration. No perfect aimbot tracking.

### 2.6 Communication and information flow (mostly PRIOR; one source)

- Source: https://pakistanihunter.com/blog/cod4-sd-communication-and-callouts (marked "Updated 13 December 2026", no original date; SEO-style site, **low confidence**; not Promod-specific; no Strike callouts):
  - A good call has four parts: location, number of enemies, what they are doing, and health.
  - Calls are short, in a consistent order, built on shared landmark names.
  - Example calls: "Two coming A long", "One hurt, middle", "Planting B", "Rotating A", "Need cover".
  - One leader makes the call. No ghosting (calling positions after death) on that community's servers.
- **PRIOR:**
  - A teammate dying near a site is itself information. The sound of a plant, a frag, or a flash is also information. Defenders rotate on the plant sound, not only on callouts.
  - Trading: keep a teammate within the swing distance of a peek, so that a kill gets traded.
  - Clutch (1vX): isolate duels, use sound and utility, avoid pushing a lone defender's bomb unless there is time. A fake defuse (start and release) can pull enemies off an angle. In this game it is cheap, because progress restarts anyway (R9).

### 2.7 Common AI-bot mistakes (PRIOR, UNVERIFIED)

See section 3.5 for the actionable list. This is not drawn from a fetched source.

## 3. Implementable decisions for a bot

**Everything numeric below is a tunable starting default.** Clock/bomb/plant/defuse/class/grenade numbers are verified from R1-R16. Timing windows are PRIOR estimates and must be tuned from telemetry (measured spawn-to-site times on each map).

### 3.1 Clock model (seconds remaining on the 105 s round clock, strat time excluded)

| Phase | Window (remaining) | Bot behavior |
|---|---|---|
| Strat | n/a (6 s, frozen) | Do nothing; pick the plan. Grenades are not yet given. |
| Opening | 105-85 | Execute the opening template. No site entry before the first utility is ready. |
| Contact/trade | 85-45 | Take map control. Trade fights. Choose commit site by info. |
| Commit | 45-20 | If the team is not already planting, commit. |
| Hard deadline | <= 20 | Carrier goes to the nearest plantable spot with teammates. |
| Last plant start | >= 8 | **Never start a plant with less than 8 s left** (5 s plant + 3 s margin). Below that, attackers should fight for kills instead, because an unfinished plant loses to the time limit. |

- Tempo mix per round for attackers (PRIOR, randomize per round with a seed, so bots do not repeat): **fast ~25%** (plant by 70 s remaining), **default ~50%** (plant 50-30 s remaining), **late ~25%** (plant 30-12 s remaining).
- Post-plant: a defuse needs 7 s, so a defender must start by detonation minus 7 s, plus travel. A post-plant attacker holds angles until about 12 s before detonation. A defender with a defuse ETA past explosion should not attempt it. At bomb time <= 10 s, attackers should prefer a hold position that covers the bomb rather than repositioning.
- Defuse start rule: start only if no known enemy can see the bomb or if the team has cover. Re-evaluate every 0.5 s. The attempt is cancelled when taking damage. Progress resets (R9), so a half-defuse is wasted.
- Fake defuse: allowed as bait once per round per bot, only with at least 20 s of bomb time left, then repositioning. Keep it rare.
- Carrier: never entry-frag. Stay in the second wave. At < 25 s remaining without a plant, join the pack.

### 3.2 Role list (5v5, respects R3 limits)

| Slot | Class | Primary | Role |
|---|---|---|---|
| 1-3 | assault | AK-47 (default), M4 optional | entry / mid / site holds |
| 4 | specops (max 2) | AK-74u | flank / lurk / fast rotate |
| 5 | sniper (max 1) or assault | M40A3 or R700 | long-lane hold or opening pick; fall back to the pistol after a miss |
| optional | demolitions (max 1) | Winchester 1200 / M1014 | close site hold; only if the plan wants it |

- Always assign at least 1 assault. Enforce 1 sniper max, 1 demolitions max, 2 specops max.
- Default sidearm: Desert Eagle. Silencer is the only attachment.

### 3.3 Grenade rules

- Each bot has exactly 1 frag and 1 flash-or-smoke. Choose at spawn by role.
  - **Entry/assault bots: flash.**
  - **Lurk/anchor bots: smoke.**
  - The sniper takes smoke.
- **Flash:** throw it so it pops *before* the teammate commits, with a pop distance of up to ~800 units. The target should be inside the blast radius and not behind a wall. Do not run into a flash with the pop-time minus your travel time under about 1 s. Flash fuse is 1.5 s. Do not flash if a teammate is within the radius and facing it.
- **Frag:** use against a **known** enemy position (callout or last-seen), against the bomb or plant spot to deny a defuse, or into a tight angle before peeking. Fuse is 3.5 s, so a cook time up to about 1.0-1.5 s is safe if cooking exists. Never throw it if a teammate is within 256 units of the landing point.
- **Smoke:** throw to block a long lane the enemy holds, or onto a plant or defuse spot for cover. It takes about 1 s to deploy. Use it on defense to cover a retake. Do not throw it where your own team must see.
- Never throw more than one special per 5 s from the same bot, and save the frag for defuse denial if post-plant.
- Fail-safe: if the map has no tagged lineups, fall back to "throw at the last known enemy position or at a node tagged as an angle", as an abstract rule, and never throw at coordinates not validated in engine.

### 3.4 Movement rules

- Peek with a short strafe-and-return (shoulder peek), and do not stand still while shooting.
- Pre-fire common angles only when the node has been tagged as a likely holder, and add an aim delay.
- Reload when out of sight after a fight. Switch to the pistol when the magazine is empty with an enemy within about 8 m. A 3.25 s empty AK reload is long, so avoid reloading with an enemy nearby.
- Do not jump-shoot as a default. Reserve jumps for traversal.
- Crouch is fine on a held angle. Prone is rare.
- Add a human-like reaction time of about 200-350 ms for a new contact, plus a short stop-and-aim.

### 3.5 Things that make bots look fake (checklist)

1. Identical timing every round (same plant time, same route, same grenade).
2. Perfect reaction on first sight, instant tracking through smoke or flash, or shooting through blind.
3. Looking at the enemy through walls. Using information it should not have (no ghosting).
4. Throwing no utility, or all of it on spawn.
5. Self-flashing and team-flashing (R13). Frags at the wall.
6. All five players taking the same lane, or no spacing. Standing on top of each other.
7. Running straight into a site with no trade support.
8. Planting in the open with no cover, or starting a plant with enemies alive nearby.
9. Defuse with the enemy in sight, or defuse attempts that restart over and over.
10. Standing still while being shot, and no shoulder peek.
11. Never rotating on sound cues, or rotating with perfect knowledge as soon as any enemy dies.
12. Carrier leads the push.
13. Reloading in the open, or not reloading at all.
14. No difference between roles (the sniper rushes, SMG holds long).
15. Teleporting or stuck behavior (the master prompt forbids it).
16. Same class loadout every round, or breaking class limits (R3).
17. Hovering at bombsites at timer 0:00 or doing nothing with the clock low.
18. Ignoring the bomb sound or timer when deciding to defuse.

## 4. Source log (everything I attempted)

### Fetched and used
| URL | Used for | Notes |
|---|---|---|
| `E:\orca\workspaces\promodcod4xbots\elephantfish\refs\promod4\*` | R1-R18 | first-party Promod 2.20 source; `readme.txt` first line is "Promod LIVE V2.20 EU - README" |
| https://github.com/promod/promod4/blob/master/readme.txt | R2, R17 | no grenade/timer/class-limit data |
| https://gamer.lk/rules/cod4/ | R1, R3, R8, S2 | league ruleset; undated |
| https://help.fshost.me/games/cod4/mods/promodlive | R2, strat mode | host doc |
| https://uhost.gg/guides/cod4mw/promod | R4, R17, S2 | partly stale (perks) |
| https://archive.raid-gaming.net/topic/1413-promod-call-outs-on-all-maps/ | S5 | image only; post 2015-05-02 |
| https://forums.bf2s.com/viewtopic.php?id=87940 | S3 | 2007-12-26 |
| https://pakistanihunter.com/blog/cod4-sd-communication-and-callouts | 2.6 | low-quality SEO page |
| https://egcodclan.blogspot.com/2015/07/a-guide-to-cod4-jumping-techniques-pc.html | 2.5 | |
| https://forums.anandtech.com/threads/cod4-mp-games.235445/post-26807133 | no usable content | 2008 chatter |
| https://gamehostbros.com/guides/games/call-of-duty-4/promod | no usable content | |
| https://www.scribd.com/doc/74677445/COD4-Match-Rules | summary only (Promod 204 EU) | |
| https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=hoZKl1nqdMQ | title/author only | |

### Could NOT be fetched
- https://codpromod.fandom.com/wiki/Maps (HTTP 402) and the fandom `api.php` form (402). **This was the primary Strike callout source.**
- https://callofduty.fandom.com/wiki/Strike_(map), `.../Strike_(Call_of_Duty_4)` and `.../File:Strike_minimap_overlay_CoD4.png` (402).
- https://cod-esports.fandom.com/wiki/Game_Modes/Search_and_Destroy (402).
- https://breezewiki.discard.no/callofduty/wiki/Strike (bot-protection block).
- https://www.se7ensins.com/forums/threads/cod-4-tips-for-search-and-destroy.58831/ and `.../search-destroy-tips-tricks-tactics.41847/` (403).
- https://gamefaqs.gamespot.com/boards/939213-call-of-duty-4-modern-warfare/45176081 and `/42993380` (403).
- https://www.gtplanet.net/forum/threads/cod4-grenade-techniques-strategies.101467/ (403).
- https://eu.cybergamer.com/forums/thread/322248/Map-Callouts/ (host not found; callouts there are also an image).
- https://web.archive.org/... (blocked by the tool).
- https://www.reddit.com/... (blocked by the tool).
- https://www.youtube.com/watch?v=hoZKl1nqdMQ (page returned only site chrome; no description, chapters or transcript).
- The Strike callout image `http://i.gyazo.com/2b6845501a25d88d583293970c7f8064.png` (HTTP 503).

### Searched with no useful result
Searches for Promod Strike callouts, strats, role guides, plant timing and grenade doctrine returned only general or other-game material (MW2/MW3/BO4/Cold War/mobile). None of it was used, because it does not apply to Promod CoD4.
