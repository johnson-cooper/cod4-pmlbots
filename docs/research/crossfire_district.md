# Crossfire (mp_crossfire) and District (mp_citystreets): Promod S&D text research

Research date: 2026-12-28. Method: WebSearch and WebFetch only. No video was watched.

## Bottom line

**The text research found almost no map-specific tactical content.** Competitive CoD4 map knowledge lives in three places:
- YouTube tutorials (phantasy's series, among others).
- Image-only callout diagrams.
- Team Discords.

None of these could be read as text with the tools available. Everything below is either:
- a verified rule or fact,
- a thin map-level fact from a weak source, or
- a clearly labelled gap.

**Nothing here is a callout list, a default, a plant spot or a rotation pattern.** I found no named callouts, plant timings, splits, grenade lineups or pre-fire spots for either map or side, and I have not invented any. Bot behaviour for these maps must be derived from the map geometry in the repo (waypoints and bombsite entities) plus the generic S&D principles in section 4, not from this research.

Confidence key: H = high, M = medium, L = low. "Corr." means corroborated by 2 or more independent sources.

---

## 1. Verified ruleset facts (map-independent)

| # | Claim | Source (see table 6) | Type | Conf. | Corr. |
|---|-------|----------------------|------|-------|-------|
| R1 | Map pool is mp_backlot, mp_crash, mp_crossfire, mp_citystreet and mp_strike. The page spells it `mp_citystreet`, without the `s`; this is probably the same map, but it does not say so. | S1 | Rules page | H | No |
| R2 | S&D bomb settings: bomb timer 45s, defuse 7s, plant 5s. | S1 | Rules page | H | No (matches the task brief) |
| R3 | 24 rounds, half-time side switch after round 12, first to 13 wins. Overtime is MR3 with teams keeping current sides at the start. | S1 | Rules page | H | No |
| R4 | Matches use `promodlive2.20 EU (promod_mode lan_knockout_mr12)`. | S1 | Rules page | H | No |
| R5 | Class limits per 5-player team: max 1 sniper, 1 demolition, 2 SMG, and up to 5 assault. | S1 | Rules page | H | No |
| R6 | Banned weapons: P90, Scorpion, M21, Dragunov, Barrett, .50cal, LMG. Only silencer attachments allowed. Perks off. Stun grenade disabled. | S1 | Rules page | H | No |
| R7 | Attack and defense are assigned by the team that did not pick the map choosing the side. A knife round on the last map decides sides in BO3 and BO5. | S1 | Rules page | H | No |
| R8 | Promod has an optional strat time before rounds (default 8s via `promod_strattime`) and tactical timeouts. | S4 | Hosting guide | M | No |
| R9 | The Promod wiki says the LAN map pool is Backlot, Crash, Crossfire, District and Strike. It also notes "lamp bugs" on Backlot and Crossfire. This came through a search-engine snippet; the page itself returned HTTP 402. | S2 (snippet) | Wiki | M | Partly, with S1 |
| R10 | "District" and "Citystreets" are the same map (mp_citystreets). | S2 snippet, S3 | Wiki and forum | M | Yes (2 sources) |

---

## 2. Crossfire (mp_crossfire)

### 2.1 Map-level facts found

| Claim | Source | Type | Conf. | Corr. |
|-------|--------|------|-------|-------|
| Small desert town, US Forces vs OpFor, split by an S-shaped road, with many accessible buildings. | S5 | Forum post (a stock CoD4 map list, not Promod) | M | Partly. The Prima listing and the Call of Duty wiki describe it the same way, but only in search snippets. |
| Two main overwatch buildings sit at opposite ends of the street, and the street buildings link the two ends. | S5 | Forum post | L | No. UNVERIFIED, and not Promod-specific. |

### 2.2 Callouts

UNAVAILABLE as text.
- The Promod wiki Maps page has a "Map Call-Outs" section with a Crossfire heading (S2). The page itself returned HTTP 402. I only saw the heading in a search snippet, not the names.
- A Raid-Gaming archive thread (S3) and a CyberGamer thread (S6) host Crossfire callout images, credited to "phantasy". All of the images are image-only.
- No callout name has been verified, so none is listed here.
- S3 does give a general point: some teams name map areas by colour, and the team's shared naming matters more than which names are used. It is a single forum source, so treat it as L.

### 2.3 Attack

| Item | Finding |
|------|---------|
| Common openings (fast, default, slow) | NOT FOUND. A video titled "crossfire promod tutorial attack commentary" exists (listed on an aggregator, S7), but the page returned HTTP 403 and no description was retrievable. |
| Team splits and roles | NOT FOUND. |
| Plant spots and timing, late plants | NOT FOUND. |
| Post-plant positions | NOT FOUND. |
| Grenade use, pre-fire spots, risky spots, mistakes | NOT FOUND. |

### 2.4 Defense

| Item | Finding |
|------|---------|
| Setups, anchors, rotators, mid holder | NOT FOUND. |
| Rotation triggers, retake patterns | NOT FOUND. |
| Grenade use, pre-fires, mistakes | NOT FOUND. |

---

## 3. District (mp_citystreets)

### 3.1 Map-level facts found

| Claim | Source | Type | Conf. | Corr. |
|-------|--------|------|-------|-------|
| Large urban map with many enterable buildings, US Forces vs OpFor. | S8 (search snippet only) | Guide listing | L | No |
| District is the competitive name for mp_citystreets. | S2 snippet, S3 | Wiki and forum | M | Yes (2 sources) |

### 3.2 Callouts

UNAVAILABLE as text. The sources are the same as for Crossfire:
- the Promod wiki Maps page with a District heading (S2),
- the Raid-Gaming image (S3),
- the CyberGamer image (S6).

### 3.3 Attack and defense

NOT FOUND for any item: openings, splits, plant spots, plant timing, post-plant positions, defender setups, rotations, retakes, grenade use, pre-fires, risky spots and mistakes.

Only the titles of three videos on the aggregator S9 are known:
- "CoD4 Promod Tutorial - District (mp_citystreets) (Helpful Things)"
- "CoD4 ProMod Tutorial - Citystreets Nades & Wallbangs"
- one District defense video.

The title of the third was inferred from a search snippet, and the page returned HTTP 403, so its exact title is unconfirmed. There is no content for any of them. The existence of a "Nades & Wallbangs" video does suggest that grenade lineups and wall-bangs are part of the map's competitive play, but that is an inference from the title alone.

---

## 4. Generic S&D principles found (not map-specific, low value)

These come from generic or other-game sources. They are consistent with common S&D practice, but I did not verify them against Promod play.

| # | Claim | Source | Type | Conf. | Corr. |
|---|-------|--------|------|-------|-------|
| G1 | Callouts and shared naming matter more than the specific names. | S2 (snippet), S3 | Wiki and forum | M | Yes (2 sources) |
| G2 | On a planted bomb in CoD4 S&D, grenades are used to hold the defuser off. "Three grenades buy about 15 seconds" is a rule of thumb. | S10 | Forum FAQ | L | No. UNVERIFIED for Promod; it comes from a stock S&D FAQ that may not apply with Promod's rules. |
| G3 | Varying the attack route each round stops defenders from predicting it. | search snippet (other-game guide) | Generic guide | L | No |

---

## 5. Implementable decisions for a bot

None of this is a map-specific strategy from the sources. Every item is a design suggestion derived from the verified rules (section 1) and standard S&D logic. Treat all of it as defaults to tune. Map-specific data (positions, routes, plant spots) must come from the bot's own waypoint and entity data, not from this document.

**General (not map-specific)**
1. **Role assignment:** respect the class limits (R5), which cap the team at 1 sniper and 1 demolition. On attack, assign one carrier plus entry players; on defense, assign anchors and one flexible rotator. This is a design choice.
2. **Timing windows:** the round is 1:45, the plant takes 5s, the bomb timer is 45s and the defuse takes 7s (R2). A bot should therefore plant with enough clock for the full defuse to be possible only if the defenders are willing to rotate. Attackers who plant early gain more time to set up a post-plant crossfire. Choose a plant-by time as a tunable parameter, for example start committing to a site by about 0:50 to 1:00 remaining. This is not sourced; it is a starting guess to test.
3. **Defuse math:** a defuser needs 7s of uninterrupted time. Post-plant, attackers should cover the bomb from at least two angles rather than stand on it. The grenade rule of thumb in G2 is L-confidence.
4. **Grenades:** use flashes to enter a site or clear an angle for a teammate, frags to deny a planted bomb or flush a defuser, and keep at least one frag for the post-plant. This is general S&D practice, not found in the sources.
5. **Callouts:** have the bot name positions using its own waypoint labels. There is no verified community name list to adopt (G1).
6. **Verifying anything map-specific:** contact a human competitive player, or watch the videos listed in section 7 and transcribe by hand.

**Crossfire**: no sourced decisions. If a design choice is needed, base it on the two ends of the map and the waypoint graph, not on community lore.

**District**: no sourced decisions. The map is large and urban, so the bot should expect long rotations. This follows from S8 but is L confidence, and it should be checked against the actual waypoint distances.

---

## 6. Sources table

| ID | URL | Type | Date | Fetched? | Used for |
|----|-----|------|------|----------|----------|
| S1 | https://gamer.lk/rules/cod4/ | Rules page | unknown | Yes | R1-R7 |
| S2 | https://codpromod.fandom.com/wiki/Maps | Wiki | unknown | **No (HTTP 402).** Search snippets only. | R9, R10, G1 |
| S3 | https://archive.raid-gaming.net/topic/1413-promod-call-outs-on-all-maps/ | Forum archive | unknown | Yes; images unreadable | R10, G1, colour naming |
| S4 | https://uhost.gg/guides/cod4mw/promod | Hosting guide | unknown | Yes | R8 |
| S5 | https://forums.bf2s.com/viewtopic.php?id=87940 | Forum post (stock CoD4) | unknown | Yes | Crossfire layout |
| S6 | https://eu.cybergamer.com/forums/thread/322248/Map-Callouts/ | Forum thread | unknown | **No (DNS failure).** Snippet only. | Callout image existence |
| S7 | https://irc.pcper.com/crossfire-promod-tutorial-attack-commentary.html | Video aggregator | unknown | **No (HTTP 403).** Title only from search results. | Video existence |
| S8 | https://primagames.com/eguides/call-of-duty-infinite-warfare-eguide/call-of-duty-modern-warfare-multiplayer/map-tactics/district | Guide | unknown | **No (HTTP 403).** Snippet only. | District description |
| S9 | https://irc.pcper.com/cod4-promod-tutorial-citystreets-helpful-things.html | Video aggregator | unknown | **No (HTTP 403).** Titles only from search results. | Video titles |
| S10 | https://gamefaqs.gamespot.com/boards/939213-call-of-duty-4-modern-warfare/45176081 | Forum FAQ | unknown | **No (HTTP 403).** Snippet only. | G2 |

---

## 7. Sources that could not be fetched, and leads for a human

**Could not be fetched:**
- https://codpromod.fandom.com/wiki/Maps (HTTP 402; the fandom API URL also returned 402)
- https://www.youtube.com/watch?v=nbniHUFKc7w (the fetch returned only site navigation: the title "CoD4 Promod - CROSSFIRE Tutorial - Tutorial #2" was visible, but no description, chapters or transcript)
- https://www.youtube.com/results (search page, no content)
- https://irc.pcper.com/* pages (HTTP 403), including the Crossfire attack commentary and the Citystreets tutorial pages
- https://primagames.com/... Crossfire and District pages (HTTP 403)
- https://eu.cybergamer.com/forums/thread/322248/Map-Callouts/ (DNS failure)
- https://gamefaqs.gamespot.com/boards/939213-call-of-duty-4-modern-warfare/45176081 (HTTP 403)
- https://www.se7ensins.com/forums/threads/search-destroy-tips-tricks-tactics.41847/ (HTTP 403)
- https://www.gtplanet.net/forum/threads/cod4-map-insight-crossfire.101474 (HTTP 403)
- https://callofduty.fandom.com/wiki/Crossfire (HTTP 402)
- https://www.reddit.com (blocked by the fetch tool)
- web.archive.org (blocked by the fetch tool)

**Leads worth a human check** (video or image content; not readable by me):
- The Promod wiki Maps page callout images.
- The phantasy callout images on Raid-Gaming and CyberGamer.
- phantasy's Promod tutorial videos for Crossfire (attack commentary, tactical nades) and District (Helpful Things, Nades & Wallbangs, defense).
