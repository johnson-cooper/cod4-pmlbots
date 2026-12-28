# ORCA MASTER PROMPT — CoD4 Promod Competitive Bots

## Mission

Act as a senior Call of Duty 4 PC mod developer, IW3/GSC engineer, CoD4x server specialist, competitive Promod player, game AI programmer, and QA lead.

Modify the original **Promod LIVE 2.20 EU** source to create a working, independently packaged competitive practice variant with intelligent AI teammates and opponents (working development name: **Promod Competitive Bots**).

The finished experience must feel like playing an actual competitive 5v5 CoD4 Promod Search & Destroy scrim, not a public-server deathmatch with generic bots. Bots should exhibit the game knowledge, movement, coordination, mechanical skill, adaptation, objective decisions and individuality of experienced Promod players. The AI must be fair, rule-compliant, believable, challenging, and playable with a human on either team.

This is an implementation task, not a proposal or a documentation-only exercise. Research, implement, build, launch, test, diagnose and iterate until the acceptance criteria are met. Do not merely merge an existing bot mod or increase its aim difficulty. Preserve the original game's competitive feel and the original Promod code where possible.

All tactics in this task refer exclusively to virtual CoD4 multiplayer gameplay and maps. Use server-side AI and legitimate modding functions, not external cheats, client injection or automation against third-party servers.

## Environment and authoritative references

- Installed game (Windows): `E:\SteamLibrary\steamapps\common\Call of Duty 4`
- CoD4x client is already installed. Verify its actual version and whether a compatible Windows dedicated server is present; these are distinct components.
- Promod upstream: https://github.com/promod/promod4 (master; LIVE V2.20 EU).
- Bot Warfare reference: https://github.com/ineedbots/iw3_bot_warfare (master; CoD4x GSC AI).
- CoD4x server: https://github.com/callofduty4x/CoD4x_Server
- CoD4x script function reference: https://github.com/callofduty4x/CoD4x_Server/blob/master/scriptdocumentation/script_functions_reference.md
- CoD4x documentation: https://github.com/callofduty4x/cod4x-docs
- Promod mod tools: https://github.com/promod/CoD4-Mod-Tools
- CoD4 script API reference: https://github.com/promod/codscript-api
- Stock scripts reference: https://github.com/promod/CoD-Stock-Scripts
- Promod upstream README: https://github.com/promod/promod4/blob/master/readme.txt
- Promod license: https://github.com/promod/promod4/blob/master/LICENSE.md
- Bot Warfare README: https://github.com/ineedbots/iw3_bot_warfare/blob/master/README.md
- Bot Warfare waypoint editor: https://github.com/ineedbots/iw3_bot_warfare/blob/master/bw-assets/wpedit.md

Use the latest compatible versions as appropriate, record exact commits/tags and actual installed binaries, and never assume API availability from a different Call of Duty title. Do not install unverified binaries, use leaked assets, or disable security software. Read licenses and credit both projects; comply with Promod's PModEPL source distribution and change-notice requirements and Bot Warfare's attribution requirements. Keep original game assets in the user's legally installed game, not in distributed source or release archives.

Do not modify upstream repositories, publish anything, overwrite the Steam game files, change the user's multiplayer profile, or remotely deploy. Work in a distinct local Git project/branch, use isolated staging/build directories, and keep a rollback for any local mod deployment. If no checkout exists, clone the references into the workspace. Reference checkouts are read-only; the new practice fork is editable.

## Orca orchestration

Use the available agents rather than assuming specific model names or quotas. Assign a lead integrator and, if available, separate helpers:

1. **Lead / systems integration:** owns architecture, source integration, GSC lifecycle, build and release, decisions, and merges.
2. **AI + navigation:** bot engine integration, legal input, perception, movement, map waypoint and action validation, aim, state machines, and human-like behavior.
3. **Competitive gameplay + research:** original Promod rules, historical competitive demos and tutorials, role assignments, map-specific playbooks, round planning, economy-free S&D game sense, and data curation.
4. **QA + server tooling:** isolated CoD4x server, local client runs, automated scenarios, rule invariants, soak tests, debugging, launch/install scripts, and independent code review.

If fewer agents are available, combine roles; if usage runs out, the remaining agent continues. Assign nonoverlapping files or Git branches, then review and integrate. Do not have multiple agents edit the same file or simultaneously control the one installed client/server session. The lead owns changing shared interfaces. Preserve existing agent memory; create project-local durable status files:

- `docs/PROJECT_STATE.md`: current branch, commits, architecture decisions, known working build and current blocker.
- `docs/RESEARCH.md`: sources, map/playbook evidence, timestamps of relevant gameplay footage, applicability and uncertainty.
- `docs/RULES_MATRIX.md`: expected rules, authoritative source/code symbol, validation and tests.
- `docs/TEST_RESULTS.md`: actual runs, launch commands, observed logs, failures and fixes.
- `docs/BOT_DESIGN.md`: module boundaries and behavior configuration.
- `docs/NEXT_STEPS.md`: ordered work queue and exact continuation steps.

Keep these up to date after each milestone. Avoid infinite research or redesign loops. Use incremental working builds and small reviewable commits. If something cannot be verified, distinguish blocked/unverified from complete; never fabricate results.

## Phase 0 — Research and establish a baseline

Before changing code:

1. Inventory the current working directory, Git branches, game installation, client executable, server availability, mod toolchain, installed mods, writable locations, and relevant logs. Do not assume the game folder contains all dedicated server or linker dependencies.
2. Audit the Promod source and run an unmodified local baseline if feasible. Identify the startup, connection, spawn, disconnect, team/class selection, class preservation, ready-up, strat time, knife round, timeout, halftime, scoring, map rotation, objective, damage, bomb and ruleset code.
3. Audit Bot Warfare from its source, not just the README. Identify the real native engine input APIs and check how built-ins are exposed on this CoD4x version. Trace initialization, callback wrapping, class generation, waypoint file format, aim and target acquisition, objective scripts, bot creation/removal, skill tuning, menu and host privilege logic, and lifecycle cleanup.
4. Independently launch unmodified Bot Warfare locally if possible and observe bots. Confirm both upstream baselines actually compile/load on the chosen server. Record exact versions and limitations.
5. Produce a collision/dependency matrix before integration. Identify callbacks replaced or intercepted by both mods, stock functions Promod has rewritten, incompatible loadout systems, variable names, objective notifications, menu bindings, file precedence, runtime script limits, data ownership, and build/package conventions.

Known source entry points worth examining first (paths confirmed in upstream):

| Promod | Why |
| --- | --- |
| `maps/mp/gametypes/_class.gsc` | Legal Promod loadout grant, inventory, class persistence and grenade handling; do not use stock create-a-class to bypass it. |
| `maps/mp/gametypes/sd.gsc` | Actual S&D round/objective hooks; honor its existing game-state logic. |
| `maps/mp/gametypes/_globallogic.gsc` and `_callbacksetup.gsc` | Investigate lifetime and hook ownership; verify call sites. |
| `promod/`, `promod_ruleset/`, `ui_mp/`, `weapons/mp/` | Inspect competitive settings, configuration, menus and weapon behavior. |
| `mod.csv`, `compile.bat`, `compile_fastfile.bat`, `server.cfg` | Original mod packaging and linker workflow. Existing batch files include destructive output cleanup and write into raw/zone trees; use a safe staging copy. |

| Bot Warfare | Why |
| --- | --- |
| `scripts/mp/bots.gsc` | Startup entry point. |
| `maps/mp/bots/_bot.gsc` | Initializes waypoints, class patches, callback hooks, configuration and bot management. |
| `maps/mp/bots/_bot_internal.gsc` | Per-bot skill and low-level behavior; audit permissive initial FOV/reaction/aim defaults. |
| `maps/mp/bots/_bot_script.gsc` | Includes stock rank/class initialization and spawn/team/death watchers; must be adapted to Promod. |
| `maps/mp/bots/_bot_utility.gsc` | Built-in availability and engine wrappers. |
| `scriptdata/`, `bw-assets/wpedit.md` | Existing map waypoint data and editor workflow; validate paths and coordinates against installed maps. |

Inspect all relevant functions in full. Do not blindly trust names or code from other versions; derive exact hooks from actual checkout. Bot Warfare's README describes very broad stock multiplayer support, but its claim of mod compatibility is not proof that its class patches, callbacks or objective logic are compatible with Promod. Verify them here.

## Phase 1 — Deep research the real competitive Promod meta

Perform substantive research on PC CoD4 Promod LIVE competition, specifically 5v5 S&D. Prioritize tournament rules, original source, recognized competitive player tutorials, unedited full matches and POV demos over casual pub matches, fragmovies, console variants, or later Call of Duty games.

Starting references (validate availability and research further):
- Gamer.LK CoD4 competitive rules: https://gamer.lk/rules/cod4/ — documented example of LIVE 2.20 EU competition, maps, class limits, restrictions and match format.
- Promod project/site: https://github.com/promod and https://promod.github.io/
- phantasy channel: https://www.youtube.com/channel/UCsSNIRg5JKA9Cch5LbdP2EQ — look for original CoD4 Promod full tournament matches, game knowledge and map tutorials.
- phantasy movement tutorial: https://www.youtube.com/watch?v=hoZKl1nqdMQ
- phantasy Backlot tutorial: https://www.youtube.com/watch?v=gLeX7iUYN9A
- Crash roles and spots tutorial: https://www.youtube.com/watch?v=c1-aBrVpKNs
- Crossfire tutorial: https://www.youtube.com/watch?v=nbniHUFKc7w
- Map callout reference (community, independently validate): https://codpromod.fandom.com/wiki/Maps
- Research further historical PC tournament/VOD archives, legal scrim/demo archives, map spot/callout guides, old Promod movement tutorials and competitive rule documents. Look for full matches from major LANs, e.g. teams such as mYinsanity and H2k, and corroborate with multiple sources where practical.

For each of Backlot, Crash, Crossfire, District and Strike, collect observations about role usage, round openings, actual in-game map space, lane timing, positions and callouts, legal movement routes, team splits, midround regrouping, utility usage, safe positions, risk-taking, end-round decisions and common mistakes. Study both sides (attack and defense) across multiple matches instead of just spectacular highlights. Distinguish information the spectator has from information a real player can know. Never make up a coordinate, claim to have watched inaccessible footage, or implement banned tricks merely because a tutorial shows them.

Turn findings into an evidence-linked playbook and testable AI game decisions. Document source URL, relevant video time/chapter or demo round if actually observed, date/version, map/side/class, legality, confidence, and whether a discovery was tested in-game. Prefer measured timings and local waypoint tests to guessed map positions. Source notes should be concise paraphrases, not copied guides or redistributed footage. Research is not done until every core map has an evidence-supported plan on each side and the core decisions have been verified in the game. If a source is unavailable, use alternatives or mark the relevant detail unverified. Consult the user only for material blockers.

## Phase 2 — Make Promod the sole rules authority

Preserve the original Promod gameplay, HUD, menus, weapon tuning, movement, hit registration, round flow and settings. Bots must be legitimate test clients with the same restrictions as a human. They must have no special damage, health, recoil, speed, ammo, objective or respawn privileges.

Default profile: 5v5 Search & Destroy, classic competitive PC Promod LIVE 2.20 EU. Use an isolated LAN/private practice derivative, with a configurable supported match profile. A historic tournament reference uses MR12 knockout (first to 13, halftime at 12), 1:45 round, 45 s bomb fuse, 5 s plant and 7 s defuse. Implement these only via verified Promod settings, not by adding a second independent timer. Respect the exact selected mode, including normal/knockout, ready-up, optional knife round, strat time, timeout, score and halftime. Overtime is optional as a separate, clearly documented supported practice configuration; do not silently alter base behavior.

Default five-player roster when all bots: 2 assault, 2 specops/SMG, 1 sniper, subject to class availability. Allow different legal compositions (including demolitions/shotgun if chosen by strategy). Expected competitive caps: assault up to team size, SMG max 2, sniper max 1, demolitions max 1, no heavy gunner. Enforce actual mode-specific limits and reserve human selections, including small-team modes where Promod disables classes. Do not hardcode rules contradicted by the selected source/mode.

- **No selectable or active vanilla perks**. Never give bots custom-class perk benefits or stock rank unlocks. Audit active perks and their effects; preserve only any baked-in balancing behavior shared by human players in Promod, not extra bot powers. If actual source or historic rule terminology differs, document the difference and ensure the requested no-perk practice setting applies equally to both humans and bots.
- No stock killstreak rewards (UAV/airstrike/helicopter), banned weapons, banned attachments, equipment or stun grenades in standard competitive mode. Use Promod's legal availability data and class menu validation. Permit only the real enabled attachment and grenade options (e.g. allowed silencers or flash/smoke); no arbitrary stock weapons. Use one legal frag and one legal secondary grenade where the rules grant them. Do not spawn extra inventory.
- Typical weapon preferences: AK-47 for assault, AK-74u for SMG, M40A3/R700 for scope; other class weapons available only if actually legal. Do not arbitrarily prohibit a legal but uncommon option. Respect weapon pickups only as the active rules permit, and never create weapons to simulate a pickup.
- Implement a shared team-class reservation and release path synchronized with actual player selection, bot disconnect/spectate, halftime, killspec and round restart. Handle simultaneous claims deterministically. Human selections take precedence at a safe transition without breaking current round fairness.
- Bots use the same class selection/loadout grant code and weapon definitions as humans. Do not use Bot Warfare's default stock create-a-class patch or rank/stat generation unless proven necessary and harmless; remove/adapt such code. Add rule-checking assertions and telemetry for bots AND humans in debug mode, without mutating human profiles.
- Preserve real friendly fire behavior. Bots should avoid damaging teammates accidentally and must not be immune to friendly fire.
- Respect actual ready-up, warmup, frozen strategy periods, real bomb possession/pickup, plant/defuse progress, death/spectator restrictions, round win conditions, scorebot events and side switches.
- Bots auto-ready only when appropriately configured and initialized; humans remain in control of ready-up and timeouts. Stop bot combat/movement as required during pre-round freezes and timeout. Knife round means actual knife-only gameplay using the same restrictions.
- Don't change integrity or fair-play protections of normal Promod or CoD4x. The original README documents enforced `fs_game mods/pml220` in official match modes and integrity checks on the standard ruleset. Do not present this modified code as official tournament Promod. Use a clearly labeled private practice variant with its own packaging and approved local-only mode/config adaptation necessary to preserve the match logic. Never impersonate the official checksum/version, bypass external server checks, or connect bots to unrelated servers. Retain fair-play restrictions within the practice variant; keep an unmodified baseline.
- Honor CoD4x bot identity requirements: distinguish bot clients, prefix names with `[BOT]`, use genuine bot ping semantics (0/999 as required), no fake players/ping. The gameplay should feel human, not deceive public server users.

## Phase 3 — Integrate native IW3 Bot Warfare foundations

Do not reinvent basic test-client support. Use the Bot Warfare reference and supported CoD4x native input functions for lifecycle, view control, movement, actions, existing waypoints and map traversal. Adapt permitted code with attribution and minimal well-tested integration points.

Preferred design:
- Engine adapter: capability check and native input, reliable test-client create/remove, legal button state and input cleanup.
- Promod adapter: observes real game state, validates constraints, class/role reservation, objective events, spawn/death/ready transitions, scheduling.
- Per-bot controller: perception, memory, pathfinding, short-horizon actions, aim and mechanical execution, individual traits, watchdogs.
- Team planner: shared permitted intel, chosen round plan, role assignments, plan overrides, group coordination and objective priorities.
- Map knowledge/playbook: validated waypoints, virtual callouts, legal travel/action tags, role-appropriate choices, source provenance, alternate paths, dynamic costs and map-specific strategies.
- Telemetry and admin layer: safe configuration, performance counters, decision traces and replay-friendly debug output.

These are conceptual modules, not assumed existing APIs. Choose the simplest GSC-compatible implementation; avoid a giant constantly-running per-bot loop. Explicitly manage ownership of event callbacks (chain rather than replace without reason), threads, persistent/round-local state, input cancellations and map teardown. If built-ins are absent, fail closed with a useful diagnostic. Start with one bot joining/spawning and a full 5v5 smoke test before advanced behavior.

Audit Bot Warfare's native setup and its hook/class-patching path. Do not load both mods as separate `fs_game` values; produce one integrated mod build with no conflicting GSC script definitions. Retain useful baseline functionality but gate or replace unsuitable stock objective/killstreak/loadout/chat/menu features. No stock mod-specific conflicting callbacks or unapproved offhand/streak actions.

## Phase 4 — Competitive gameplay AI

Implement a team-aware hybrid architecture: hierarchical finite-state machine (match and round phases), utility scoring for role/objective actions, lightweight local planner, and reasoned team coordination. Choose reproducible seeded randomness so decisions vary without making debugging impossible. Avoid requiring external APIs, ongoing LLM inference, real-time internet, or huge neural models at runtime. Real-time performance and repeatability matter.

### Round planner and roles

At the start of a round, choose a legal, map- and side-appropriate team play based on the roster, prior rounds, player attributes, and actual observations. Assign multiple complementary roles such as opening SMG, second SMG/support, rifle/support, rifle/anchor, scoped overwatch, bomb carrier, objective support, and late-round flexible player. If legal demolition is selected, give it a sensible map-specific role. Roles can evolve when teammates are lost, a route is blocked, or the objective changes.

For virtual gameplay:
- Vary fast openings, balanced openings, slower defaults, coordinated multi-lane approaches, grouped site commits, fakes, midround redirections and defensive setups, rather than blindly following the nearest enemy or repeating the same opening.
- Make bots respect spacing, avoid bunching into teammate collision, share lanes, cover complementary lines, support a teammate under pressure, and avoid all bots chasing one event.
- Attackers should reason about the round clock, bomb possession, safe plant opportunity, site control, fallback options, and post-plant positions; defenders should maintain complementary objective coverage, rotate on credible information, and play the objective.
- Allow reasonable decisions in uneven player counts, losing a teammate, uncertain enemy whereabouts, a dropped bomb, time pressure, being last alive and post-plant/defuse conditions. A bot should not abandon an urgent objective for a distant encounter.
- Do not issue unrealistic simultaneous moves based on hidden world state. Assign explicit intent/state, allow delays and uncertainty, and replan when credible new information invalidates the current plan.
- Optionally provide simple server-side team callouts using known virtual map names: enemy last seen, bomb down, relevant orientation, short requests, plans and task confirmations. No spam, fabricated audio intel or messages revealing unseen opponents. Keep communication local/team-appropriate and opt-in/configurable. Do not connect to third-party voice services.
- Human teammates should affect decisions. Support player-led practice where bots fill complementary roles and respond to opt-in team commands if implemented, without requiring humans to be AI controlled.

### Fair perception and memory

A bot exists in the game server but cannot act on everything the server knows.
- Use view-constrained line-of-sight and occlusion, real smoke/flash effects, limited peripheral awareness, plausible frame/update cadence, and reaction delay. A shortcut for engine tracing must not let bots identify unseen opponents.
- Audible cues only if available through credible local engine events and within plausible detection/occlusion; infer uncertain areas rather than exact tracked targets. Do not invent footstep/audio access. If unavailable, implement a conservative fallback, not omniscience.
- Maintain timestamp, last observed location, velocity estimate, uncertainty, confidence and expiry for enemy info actually perceived or communicated by a living teammate; never silently refresh from global enemy positions. Dead bots do not provide live intel. New rounds clear old exact positions.
- Prioritize visible threats and legitimate objective information. Model forgetting, reaction variance, LOS loss, flash impairment, smoke uncertainty and incomplete knowledge.
- Allow game-legal anticipation and map knowledge (checking likely virtual positions, prefiring known common spots or legal penetration under the actual weapon/map rules) with limited confidence, chance, inventory and cooldown, never because a hidden entity is known there. Don't calculate an unseen target's exact real-time coordinates, track through opaque surfaces or shoot from impossible angles.
- Write automated visibility/knowledge integrity checks: hidden target does not trigger direct tracking/firing; smoke/flash and behind-FOV behavior is sensible; teammate reports expire; spectating/dead state cannot leak info; no globally informed rotation.

### Aim, mechanics and human-like variation

- Configurable distributions for first-contact and reacquisition latency, angular turn speed and acceleration, aim error, tracking lag, target changes, aimed/hip-fire, recoil compensation, burst/tap/spray choices, reload timing, weapon swap, scope use and moving accuracy.
- Do not use snap-to-head, perfect recoil, full-circle vision, zero reaction time, unlimited tracking or native movement overrides for impossible acceleration. Inspect stock Bot Warfare defaults and replace permissive or overly robotic values with empirically tuned profiles. Stronger profiles improve decision quality and mechanical consistency rather than gaining secret knowledge.
- Use only legitimate native server bot inputs and actual movement mechanics. Study PC Promod's strafe movement, jump/sprint management, peeking, stop/start transitions, crouching, leaning if supported, and legal map jumps/mantles. Implement timing and error characteristics comparable to skilled human players. No teleports, noclip, forbidden/out-of-bounds boosts, exploits, input macros disallowed by competitive rules or impossible jumps.
- Use appropriate in-game weapon range, stance, readiness and positioning; actual ammo, rechamber/reload/weapon draw times and fire rate. Prefer tactically chosen weapon swaps and utility use over constant random switching.
- Use plausible mistakes, hesitation, aim misses, misreads and individuality. A proficient bot should look like an experienced but fallible player, not a headshot machine. Do not artificially force kills/deaths or rubber-band scores.
- Personalities: proactive SMG, conservative rifle, supportive rifle, patient scope, adaptable flex. Preserve core traits for a match; avoid identical aim movements and synchronized decisions.
- Difficulty profiles (proposed labels): Rookie, Club, Scrim, Veteran and Elite. Tune reaction/aim parameters, utility and navigation skill, awareness update rate within fairness constraints, coordination and strategy adaptation. Default Veteran or Scrim subject to playtesting. Elite should be genuinely hard but demonstrably fair. Provide separate mechanical and strategic tuning knobs and optionally per-team skill.

### Navigation and map knowledge

Start from existing Bot Warfare waypoint CSVs and map editor. Audit coordinate format, map association, legal links, jump and ladder annotations, connectivity, spawn-to-objective pathing, and collision/stuck failures. Enhance rather than regenerate good data blindly.

For each core competitive map, build a virtual tactical graph over traversal nodes: named game-map regions/callouts, roles, cover/pause spots, chokepoints, sightline preferences, alternate movement links, bombsite approaches, legal utility candidates and round opening templates. Store data separately from AI code with a versioned schema, validate automatically, and document source/provenance. All coordinates must come from installed game telemetry, validated map data and/or first-party waypoint editor testing, not guesses from videos.

- Core map pool: `mp_backlot` (Backlot), `mp_crash` (Crash), `mp_crossfire` (Crossfire), `mp_citystreets` (District), `mp_strike` (Strike).
- Optional additional legal competitive maps (such as Vacant) only after all five core maps are validated. Unsupported/custom maps must degrade safely to baseline navigation/objective behavior or explicitly refuse unsupported playbook mode; no crashes.
- For each map and side, create multiple qualitatively different opening plans, at least one defensive fallback/retake plan and one objective-aware alternate midround plan. Account for differing player spawn positions; validate role-specific travel and line-of-sight in-engine. Measure opening path timings rather than inventing them.
- Implement local avoidance, teammate spacing and role/node reservations, map-specific traversability cost, position suitability, escape alternatives and dynamic rerouting if blocked. Do not path directly through collision. Stuck recovery should retry a valid neighbor, backtrack or replan, not teleport.
- Schedule path requests and cache route/waypoint results. Use dynamic occupancy/danger only from fair observations and friendly intent; do not use hidden enemy coordinates as graph costs.
- Validate each action/waypoint on both sides, ensure no forbidden geometry, and test every important action with realistic success/failure. Keep action tags small, reusable and maintainable.

### Adaptive game sense

Learn simple map-specific patterns from actual observed rounds (not external player data): which observed openings and site commitments recur, route outcomes, where teammates were visibly lost, plan success, own survival and objective success. Use bounded statistics and confidence-aware adjustments such as changing a play selection weight after repeated failures. Avoid overfitting one lucky round, secretly using the opponent's planned route, or globally modifying aim to create fake difficulty. Reset match-specific intel on map change. Optionally persist aggregate anonymized bot-only test statistics; no human profiling or arbitrary file writes.

## Phase 5 — Packaging, control and local execution

Provide a distinct short mod folder name (proposed `mods/pmlbots`, verify any engine name-length constraints) and an isolated server/build staging directory. Never overwrite the original `mods/pml220`, base IWDs, executables, original profile or Steam assets. Audit the original compile workflow: it builds the IWD archives and `mod.ff` using mod tools/linker. Adapt it for staging, include needed raw scripts/assets via `mod.csv` or supported server-side IWD/script paths, and prove file-resolution precedence on the actual runtime. Bundle no proprietary base-game files. If using the user's existing legally installed mod tools, verify required paths; obtain permitted tools from their authoritative source only if needed.

Build artifacts should include the complete modified mod folder or an installable ZIP of permitted mod files, versioned/source-attributed changes, dedicated private practice config, and Windows scripts or a simple launch interface. Provide reproducible commands and setup instructions. Example proposed scripts:
- `build.ps1`: reproducibly stage, build, validate and package; fail on errors; no unsafe recursive deletion.
- `install_local.ps1`: validate install path, deploy only the separate practice mod, back up any earlier practice build; no touching stock game assets.
- `start_local_server.ps1`: discover/validate CoD4x dedicated executable and config, bind loopback by default, use private test profile, capture logs, check port conflicts.
- `run_bot_tests.ps1`: local automated test scenarios, start/stop owned server process only, collect results.
- Document client launch and joining the loopback server (`connect 127.0.0.1:<actual-port>` in the multiplayer console). Use actual executable names found locally and version-compatible commands; do not assume client is a dedicated server.

Default configuration: 5 vs 5 including humans, one human on either side plus nine bots as desired, optional all-bot spectator game, legal smaller rosters, optional humans-only vanilla-equivalent practice for regression. Fill logic must distinguish actual players vs spectators, not kick a human, and add/remove bots at safe round/match boundaries. Existing Bot Warfare dvars such as `bots_main`, `bots_manage_add`, `bots_manage_fill`, `bots_team`, `bots_skill` may be retained if compatible; verify behavior and document any changed semantics. Proposed practice-specific settings (names to finalize): enable, target roster per side, skill profile, seed, auto-ready, communication, team planner, fallback behavior, debug level and playbook config.

Disable Bot Warfare automatic first-player host privileges by default (`bots_main_firstIsHost 0`); make controls local/admin-only. Keep third-party public servers entirely out of testing. Prefer CoD4x dedicated loopback server, and only touch the installed client to join verified local sessions. Do not embed personal credentials, publish server announcements or change real network/anti-cheat settings. If local dedicated server is missing, use the official documented setup, ask before unavoidable invasive system changes, and explain any blocked dependency.

## Phase 6 — QA and tuning loop

Require runtime testing; compilation alone is not completion. Use deterministic bot seeds where useful and collect concise reproducible evidence. Add GSC debug assertions, server-side telemetry and a scenario runner where supported. Do not expose debug info in normal play.

Test matrix:
- Clean build, clean install, separate `fs_game`, server launch, multiplayer client connects, no script errors or missing built-ins/assets.
- Original Promod behavior before/after with bots disabled (rules, UI, human weapon/class selection, timing, scoring and damage).
- One human + nine bots, two humans + eight bots, all-bot 5v5 with human spectator, no bots, mixed rosters on both attack and defense. Human join/leave, team swap and spectator transition.
- Every bot class through actual menus/rules, concurrent class claims, bot removal and seat replacement, halftime, disabled classes in small-team settings, validated grenade/weapon/attachment/pickup rules, zero prohibited perks, forbidden equipment and streaks.
- S&D ready-up, strat freeze, optional knife round, bomb spawn/pickup/drop, carrier death/disconnect, real plant/defuse, timeout/clock expiry, team elimination, late-round decisions, score/half switch, map end/rotation, restart, supported overtime profile if implemented.
- Each of the five competitive maps on both sides: route and objective reachability, all core role paths, spawn variation, teammate collisions, map bounds, ladder/jump/mantle reliability, temporary obstructions, stuck recovery, invalid/missing waypoint data, alternate plans.
- Fairness: hidden player, noisy event vs silence, smoke/flash, behind-FOV, expired last known position, credible limited team communication, aim latency/accuracy, non-cheating Elite behavior, no input while dead or disallowed by round state.
- Human-like behavior: observe actual matches and compare qualitative decisions and available statistics with real competitive POVs, not just impressive bot scores. Evaluate independent movement, role separation, time-aware objectives, variety, purposeful actions and mistakes. Confirm the bots do not all follow one route or get trapped in repetitive behavior.
- Performance: baseline humans-only against ten bots with AI logging off; record server frame time/tick health, CPU use, script VM variable counts if available, memory, path request/trace rate, stuck rate, bot response times and frame/tick spikes. Bound updates and amortize expensive searches. Tune to the actual machine and server tick budget without reducing fairness.
- Soak test repeated matches through all five maps and both sides, including rotation/restart and joins/leaves. Run an extended local soak (target 60+ minutes plus repeated round/window tests when feasible), check for script leaks, stale threads, orphaned state, growing memory and stuck bots. Use fail-fast logs if critical invariants break.

Set measurable initial gates before tuning (these are project targets, not claims of existing performance):
- 0 prohibited inventory/perk/class-cap/killstreak/phase violations in tested normal matches.
- 0 known bot hidden-target tracking violations in adversarial perception tests.
- 0 blocking GSC errors, crashes or uncontrolled hangs in the tested rotation/soak.
- Every core map has verified paths from both team spawns to each legal objective, and distinct runnable plans on both sides.
- Full matches complete under normal rules without admin intervention. Report stuck events and recovery; prioritize eliminating repeated failures.
- Bot teams show varied but coherent decisions, valid class mix, objective participation, meaningful human teammates and distinguishable skill profiles in observed gameplay.
- Report actual frame/tick measurements and compare against baseline; if a target is not achieved, investigate rather than hide the result.

Collect machine-readable test logs plus short human-readable QA summaries. For each failure, isolate smallest reproduction, fix root cause, rerun targeted scenario, then repeat smoke tests. If automation cannot drive the actual game UI, use supervised local in-game checks and ask the user for targeted interaction only when necessary. Do not claim to have seen footage or played a match unless you actually have observable evidence; distinguish automated testing, local client checks, and tests still required from the user.

## Development milestones and definition of done

M0: Baseline upstreams and verified build/runtime toolchain; rules/research matrix; checkpoint.
M1: Integrated practice mod starts, bots join, select legal classes, run basic S&D and are correctly recognized. No stock perks/killstreaks and no official Promod file changes.
M2: Full Promod match lifecycle, legal loadout/reservation behavior, bot team fill, all five maps navigable, fair input and perception.
M3: Competitive team planner, roles, opening variability, objective-aware midround behavior, human-like mechanics, map playbooks, tactical knowledge and difficulty profiles.
M4: Local client and server end-to-end testing; gameplay tuning against verified competitive footage, all core map tests and soak/QA evidence.
M5: Reproducible isolated installation/package, documentation, source/license attribution, known limitations and final working build.

Do not stop after merely writing a roadmap or getting bots to connect. Continue implementation and testing in priority order, maintain a known-good fallback build and update the project-state files. If a stage is genuinely blocked, record exact error and evidence, complete nonblocked work, and provide the next action.

Final report to Cooper:
1. Tested mod and server build version, branch/commit, exact artifact paths.
2. Simple Windows install, launch and local join instructions tailored to the specified game folder.
3. The actual bot feature set, supported settings and class/rule behavior, verified map coverage, strategy system and fairness safeguards.
4. Test evidence, measured performance, failures/limitations, and no unsupported claims.
5. Remaining work and precise continuation instructions if any.
6. Confirm no original Steam game files, upstream repos or user profile were overwritten; disclose any necessary practice-specific differences from standard Promod modes.

Start now: inventory the workspace and installed game, create the local project plan and baseline ref checkouts, inspect the relevant GSC and build scripts, establish actual Promod/CoD4x baselines, then implement and test the first milestone. Continue through all milestones; preserve project state on interruption.
