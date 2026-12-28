# Backlot (mp_backlot) and Crash (mp_crash): Promod S&D research

Research date: 2026-12-28. Method: text-only (web search + page fetch). No video was watched.

## 0. Bottom line (read first)

**The text web yielded almost no usable map-tactical content.** The key sources (Promod wiki, the phantasy and other tutorial videos) were either blocked or exposed only a title with no description, chapters or transcript. Everything below marked VERIFIED is limited to what was actually retrieved. Round-by-round strategy (openings, splits, plant timing, post-plant spots, rotations, pre-fires) could **not** be sourced from text. Those sections are left as explicit gaps rather than filled with guesses.

Recommendation: do not ship map-specific hard-coded tactics from this document. Use section 5 (general, rule-derived decisions) and treat the gaps in section 6 as work for a different method: human review of the tutorials, or deriving positions from the map's own geometry and waypoints.

Confidence legend: high / medium / low. "Corroborated" means 2 or more independent sources. UNVERIFIED means single-source or uncertain.

## 1. Ruleset facts (relevant to timing; VERIFIED)

| Fact | Value | Source | Confidence | Corroborated |
|---|---|---|---|---|
| Map pool includes mp_backlot and mp_crash (also crossfire, citystreet, strike) | yes | S1 | high | yes (S1, S3, S5) |
| Bomb timer / plant / defuse | 45 s / 5 s / 7 s | S1 | high | partly (task brief states the same) |
| Round time limit | listed as "1.45 minutes" (1:45) | S1 | high | matches task brief |
| Match format | 24 rounds, side switch after round 12, first to 13 wins, OT MR3 | S1 | high | no (single source) |
| Ruleset string | Promod Live 2.20 EU (promod_mode lan_knockout_mr12) | S1 | high | no |
| Classes: Assault, SMG, Sniper, Demolitions. SMG = AK-74u, MP5. Sniper = R700, M40A3. Only silencer attachment. Reduced gravity (about 75%), snipers de-scope on rechamber | | S4 | medium (describes Promod generally, not necessarily Live 2.20 EU settings) | no |
| Optional strat time at round start (default 8 s) | `promod_allow_strattime` / `promod_strattime` | S4 | medium | no |

Note: the task brief says no perks. S4 lists limited perks for some Promod configs. Defer to the server's actual config. Both are consistent with LAN rules not using perks.

Implication: with a 1:45 clock and a 5 s plant, the plant must start by roughly 1:45 minus 5 s minus travel time, and the 45 s bomb timer needs no extra margin for the round clock (the round continues until detonation once planted). This is rule arithmetic, not a sourced tactic.

## 2. Backlot

### 2.1 Callouts
Retrieved names are very sparse.

| Name | Refers to | Source | Confidence | Corroborated |
|---|---|---|---|---|
| "Construction Zone" | Heavily contested central building area of the stock map; fighting happens in front of it and along the north/south streets either side | S6 (stock-game map description from a forum copy of the manual-style text) | low (casual description, not a Promod callout) | no, UNVERIFIED |
| "Center", "Tin Building", "Market", "Main Street", "Construction Site" | Zone names used in the Modern Warfare 2019 remake (Talsik Backlot), **not** necessarily CoD4 Promod callouts | S7 (search-result snippet) | low | no, UNVERIFIED; different game, do not use |
| "Top of the middle building (garage)" | Good sniper / heavy position in the stock game | S8 (search snippet, wiki) | low | no, UNVERIFIED |

The Promod wiki (S2) reportedly has a "Map Call-Outs" section and states that teams may use different names for the same place as long as the whole team agrees. This is only a search-snippet paraphrase. The page itself returned HTTP 402. The actual callout list was **not retrieved**.

### 2.2 Attack
- Openings (fast / default / slow), splits, roles, plant spots, plant timing: **NOT FOUND in any retrieved text.**
- Only evidence of existence of such content: video titles (see section 7 index), e.g. phantasy's "Backlot - Helpful Things" (described by aggregators as showing routes and set nades to stop pushes, plus mid-round nades). Source: S9 (title via YouTube page fetch and oEmbed; description wording only via search-engine snippet of an aggregator). Confidence: medium that the video covers set nades and routes; contents unknown.

### 2.3 Defense
- Setups, anchors, rotators, mid holder, rotation triggers, retake patterns: **NOT FOUND.**
- A separate "Search and Destroy Defense Tutorial for Backlot" (channel reported as NextGenTactics) and an Offense counterpart exist as titles (S10, via aggregator snippet). That appears to be a stock-game (not Promod) video. Contents unknown.

### 2.4 Utility, pre-fires, risky spots, mistakes
- Not found. Phantasy's video is reported to demonstrate "set nades" and "tac nades". The positions are not in any retrievable text.

## 3. Crash

### 3.1 Callouts

| Name | Refers to | Source | Confidence | Corroborated |
|---|---|---|---|---|
| "Back Alley", "the Restaurant", "the Crash site" | Initial meeting areas in the stock map | S6 | low | no, UNVERIFIED |
| "Blue room" (blue building), "helicopter", "fence" | Well-known spots on CoD4 Crash | S11 (search snippet from Fandom Call of Duty wiki; page itself 402) | low | partly (StrategyWiki snippet in S12 also names a "blue building" near the terrorist start and a three-story building) |
| Three-story building, blue building | Key map places; stairs of the three-story building are a claymore spot in the stock game (claymores do not exist in Promod S&D) | S12 (snippet only; page returned 403) | low | partly, see above |
| Spawns in southwest and northeast corners; long alleyway; building overlooking alleyway covers part of middle; open area around helicopter ringed by buildings | stock map geography | S6 | low | no |

The Promod wiki "Crash" callout section (S2) is likewise unretrieved.

### 3.2 Attack
- Not found in text. Titles only: "Crash Attack" (S13), phantasy "Crash - Roles & Commentary" (S14), "Crash Roles and Spots Tutorial #3" (S15), "Crash (Nades & Wallbangs)" (S16), "Basic Wallbang Spots - Crash" (S17), "Promod Basics Crash Tutorial #1" (S18, aggregator title). Per aggregator snippets, the roles video covers the various roles on Crash and what a standard layout for a defense-sided team should look like, with many variations possible (S14, via search snippet; UNVERIFIED). Contents not retrieved.

### 3.3 Defense
- Not found. The only statement is the snippet above: a "standard five-player defense layout" exists and many variations are possible. No positions.

### 3.4 Utility, pre-fires, risky spots, mistakes
- Not found. Existence of "nades & wallbangs" and "wallbang spots" videos (S16, S17) indicates wallbangs are a standard part of Promod Crash play (low-medium confidence; titles only).

## 4. General S&D communication points (not map-specific; low value)

From S19 (a generic CoD4 S&D communication guide, undated, not Promod pro-level): attackers' calls describe the plan (site, route, bomb carrier, cover); defenders' calls describe the threat (site, count, where help is needed); a good call has where / how many / doing what / health. One leader chooses the plan at round start. Confidence: medium that this is conventional; low as evidence of pro Promod behavior. Not corroborated by a second source.

## 5. Implementable decisions for a bot

Only items derivable from verified ruleset facts or standard S&D logic are listed. Items from video titles are marked as hypotheses.

Rule-derived (high confidence, from S1 and the task brief):
1. **Plant deadline.** Compute the latest start of the plant as (round end time) minus 5 s plant minus travel time to the planting spot. If the carrier is not at a plant spot by that point, abort the exec and prioritize survival or kills, or at minimum plant at the nearest legal bomb zone edge. (Map plant-zone coordinates must come from the map data, not this document.)
2. **Post-plant clock.** Once planted, the defuse needs 7 s uninterrupted. A defuse can only be started with at least 7 s of bomb timer left. Defenders should start a defuse with at least 7 s remaining, and attackers should treat the last 7 s of the bomb timer as a hard cutoff where a defuse attempt can no longer succeed. (Standard S&D arithmetic from the 45 s / 7 s numbers.)
3. **Time-aware aggression.** Defenders with a 1:45 clock win on time if the bomb is not planted, so they can afford to hold. Attackers must commit before about the last 30-40 s. (Heuristic, UNVERIFIED as a pro convention; low confidence.)

Hypotheses from video titles (low confidence, validate with human review before use):
4. Both maps have **set nades and wallbang spots** that pros use. Support a data-driven "named utility line" table (position, aim, grenade type, trigger) per map and side, to be populated by humans.
5. Role assignment (SMG entry, rifle support, sniper, bomb carrier) is **mentioned** as the structure of the Crash roles video (S14); the specific assignment per map is unknown. Use a generic assignment: SMG or rifle with fast movement as entry; a rifleman trade/support; the sniper on a long sightline if the map has one; any alive player (preferably a support) as the carrier.
6. Teams use **agreed callout names** (S2, S19). Keep a single shared name table per map in the bot's own data; do not rely on community names since none were retrieved.

## 6. Gaps (not found; do not fill by guessing)

For each of the following, for both maps and both sides: openings and tempo, team splits, plant spots and typical plant timing (late-plant frequency), post-plant positions, defender anchors/rotators/mid holder, rotation triggers, retake patterns, grenade placement and timing, pre-fire spots, risky spots, common mistakes. None are available in any text that could be fetched.

Suggested ways to close the gaps (outside the scope of this text-only pass):
- A human reads the phantasy videos (S9, S14, S15, S16, S17) and fills in a per-map table.
- Obtain the Promod wiki pages (S2) through a non-blocked route (e.g. a browser, or the wiki's own export), then re-run.
- Derive plant zones, chokepoints and sightlines directly from the map files and the bot's waypoint graph; the repo already has refs/promod4 (map and gametype scripts).
- Ask in the community (r/CoD4 etc.) for a callout map.

## 7. Sources

Fetched = content actually read. Search-snippet = only a search-engine snippet was seen; the page was not read.

| ID | URL | Type | Date | Status | Used for |
|---|---|---|---|---|---|
| S1 | https://gamer.lk/rules/cod4/ | league rules page | unknown | fetched | map pool, S&D settings, match format |
| S2 | https://codpromod.fandom.com/wiki/Maps | community wiki | unknown | **HTTP 402, not fetched** (snippet only) | mention of Map Call-Outs section |
| S3 | https://uhost.gg/guides/cod4mw/promod | hosting guide | unknown | fetched | map names in pool |
| S4 | https://uhost.gg/guides/cod4mw/promod | hosting guide (same page as S3) | unknown | fetched | classes, weapons, strat time |
| S5 | https://codpromod.fandom.com/wiki/Maps (snippet) | wiki snippet | unknown | snippet | LAN map list: Backlot, Crash, Crossfire, District, Strike |
| S6 | https://forums.bf2s.com/viewtopic.php?id=87940 | forum thread about stock-game maps (not Promod, not S&D) | unknown | fetched | stock-map geography and names |
| S7 | https://blog.activision.com/call-of-duty/2020-04/Modern-Warfare-Tactical-Map-Intel-Talsik-Backlot | official blog about the 2019/20 remake | 2020-04 | snippet | different-game names; do not use |
| S8 | https://breezewiki.discard.no/callofduty/wiki/Backlot | wiki mirror | unknown | **blocked (Anubis access denied)**; search snippet only | garage sniper note |
| S9 | https://www.youtube.com/watch?v=gLeX7iUYN9A | YouTube, phantasy, "CoD4 ProMod Tutorial Backlot - Helpful Things" | unknown | title and author only (page and oEmbed); description/chapters/transcript not exposed | existence of video |
| S10 | https://irc.pcper.com/cod4-promod-basic-backlot-tutorial.html (and search results) | video aggregator | unknown | **HTTP 403**; snippet only | existence of other Backlot videos |
| S11 | https://callofduty.fandom.com/wiki/Crash | wiki | unknown | **HTTP 402**; snippet only | "blue room / helicopter / fence" |
| S12 | https://strategywiki.org/wiki/Call_of_Duty_4:_Modern_Warfare/Crash | wiki | unknown | **HTTP 403**; snippet only | three-story / blue building |
| S13 | https://www.youtube.com/watch?v=5RD5ruEZiPo | YouTube "[COD4 Tutorial] Crash Attack" | unknown | title only | existence |
| S14 | https://www.youtube.com/watch?v=GadUwB8JIII | YouTube "CoD4 ProMod Tutorial Crash - Roles & Commentary" | unknown | title only; description via snippet | existence, roles/defense layout |
| S15 | https://www.youtube.com/watch?v=c1-aBrVpKNs | YouTube "CoD4 Promod - CRASH Roles and Spots - Tutorial #3" | unknown | title only | existence |
| S16 | https://www.youtube.com/watch?v=1kdFvSmtkrs | YouTube "Crash (Nades & Wallbangs)" | unknown | snippet only | existence |
| S17 | https://www.youtube.com/watch?v=cyHZCA8s6hY | YouTube "Basic Wallbang Spots - Crash" | unknown | title only | existence |
| S18 | https://old.fbpe.org/cod4-promod-promod-basics-crash-tutorial-tutorial-1.html | aggregator | unknown | **HTTP 404** | title only via search |
| S19 | https://pakistanihunter.com/blog/cod4-sd-communication-and-callouts | community blog | unknown | fetched | generic callout and role communication |

### Sources that could not be fetched
- https://codpromod.fandom.com/wiki/Maps (HTTP 402, also with `?action=raw`)
- https://callofduty.fandom.com/wiki/Crash and /Backlot (HTTP 402)
- https://breezewiki.discard.no/callofduty/wiki/Backlot (bot-protection block)
- https://irc.pcper.com/* video aggregator pages (HTTP 403), https://old.fbpe.org/* pages (HTTP 404)
- https://strategywiki.org/wiki/Call_of_Duty_4:_Modern_Warfare/Crash and /Backlot (HTTP 403)
- https://www.overclock.net/threads/tips-for-improving-in-cod4-promod.929926/ (redirected to tollbit.overclock.net, HTTP 402)
- web.archive.org (fetch not permitted by the tool)
- YouTube pages for S9, S13-S15, S17: reachable but expose only the title (no description, date, chapters, transcript)
