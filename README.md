# PMLBots — competitive Search & Destroy bots for Promod (CoD4x)

PMLBots lets you practise **Promod LIVE 2.20** Search & Destroy on your own PC against bots that try to play it like a Promod team:
they sprint to staging positions, flash and smoke before an execute, plant late in the round, trade with a buddy, retake together,
and they use the same classes, weapons, grenades and rules as a human player. No perks, no killstreaks, no special powers.

It runs a private, loopback-only CoD4x dedicated server on your machine (`127.0.0.1`). It never connects to public servers.

> **Status: v1.1.3, early release.** Developed and tested with server-side logs on a Windows 11 PC. See [Tested / known limits](#tested--known-limits)
> before you rely on anything. Feedback and bug reports are welcome (open an issue).

## What you get

- **Bots that follow Promod rules** — class limits (2 assault / 2 specops / 1 sniper per team), Promod loadouts (AK-47, AK-74u, M40A3, Desert Eagle,
  frag + flash *or* smoke), one life per round, 1:45 rounds, plant 5 s / defuse 7 s / bomb 45 s. Classes and grenades are chosen through Promod's own menu path.
- **A team brain for S&D** (see [docs/BOT_DESIGN.md](docs/BOT_DESIGN.md)):
  - Roles from classes: two entry players (specops), support and bomb carrier (assault), and a sniper on a long angle. Staggered openings, trade-buddy spacing.
  - Round tempo varies: default build-up, delayed hit, or a fake at the other site followed by a rotate. They avoid attacking the same site three rounds in a row.
  - **Plants happen in the last 20–30 seconds of the round** (a random target each round); a big numerical advantage converts sooner, a deficit plays the clock.
  - Flash/smoke before entering the site, frags at defusers and planters, never thrown onto a teammate (friendly fire is on in Promod).
  - Defenders split between sites plus a roamer who only rotates on real sightings; after a plant they group, flash, and send one defuser behind cover.
  - After a plant the survivors spread out and hold crossfires instead of hunting the last defender.
  - Within a match the bots *learn* where enemies first showed up early in earlier rounds and throw opening stop-nades there. (Nothing is saved between matches.)
- **Map plays from the competitive playbook** (Backlot, Crash, Crossfire, Citystreets, Strike, Vacant; see [docs/MAP_PLAYS.md](docs/MAP_PLAYS.md)):
  each map has its own mix of attack plays (default foothold, fast pressure, split, fake-and-switch, delayed hit, smoke the crossing, adaptive site choice, lurk)
  and defence plays (balanced, anti-rush stop-nade, passive/slow anchor, information push, scope bait, room denial). Routes are *measured in the engine* from
  the spawns, the bombsites and the waypoint graph — nothing is hand-typed — and a play that just lost is not repeated blindly.
- **Anti-stuck:** every waypoint link is checked against the game's collision hull when a map loads and blocked ones are dropped, bots never re-issue a goal every tick
  (the cause of frozen bots near a dropped bomb), a per-bot watchdog escalates restart → side-step → give up the spot → last-resort step, and unreachable hold spots are remembered for the match.
- **Five difficulty presets** — Rookie, Club, Scrim, Veteran (default), Elite — plus **Mixed** (every bot a different level). Difficulty only changes
  *motor skill* (reaction time, aim speed, aim error, target memory, view cone). Bots never see through walls or track hidden players at any level.
- **Class rotation** — every 2 rounds the bots change classes, and when a human is on the team the bots keep one limited slot (sniper / second specops, alternating)
  open, so you can always get a class the bots would otherwise hold.
- **Fair perception** — Bot Warfare's visibility-traced vision, hearing-range limits for bombsite activity, and short memories. Bots fight from their positions
  and fall back instead of chasing across the map.

## Requirements

- Windows 10/11 (PowerShell 5.1 is built in; nothing else to install).
- **Call of Duty 4: Modern Warfare** (Steam) — you must own it.
- The **CoD4x client** installed and started at least once (https://cod4x.ovh). The installer reuses its data files.
- About 100 MB of free disk space on the same drive as your game (the server folder uses hard links to your game files; on a different drive it copies ~6 GB).

## Install (about 2 minutes)

1. Download `PMLBots-1.1.3-windows.zip` from the [Releases page](https://github.com/johnson-cooper/cod4-pmlbots/releases) and extract it somewhere that isn't
   inside your game folder, e.g. `C:\PMLBots`.
2. Double-click **`Install.bat`**. It finds your game, downloads Promod 2.20 and the CoD4x server 21.3 from their official GitHub releases
   (SHA-256 verified), builds a separate server folder, and adds `Mods\pmlbots` (Promod files only) to your CoD4 folder.
   If it can't find the game: `Install.bat -GamePath "D:\Games\Call of Duty 4"`.
3. Double-click **`Start-Server.bat`**, wait ~30 seconds.
4. Double-click **`Play.bat`** — launches CoD4x with the mod and joins the server. (Or open the console and type `connect 127.0.0.1:28961`.)

The installer does **not** modify your game's `main\` or `zone\` folders, replace any game exe/dll, or touch your profile. `Uninstall.bat` removes everything it added.

## Changing bot difficulty

| Preset | Meaning |
|---|---|
| `rookie` | Slow reactions, large aim error — learn the maps and S&D basics |
| `club` | Casual public-server level |
| `scrim` | Decent practice partner |
| `veteran` | **Default.** Strong and consistent, still beatable |
| `elite` | Fastest reactions, tightest aim the bots have |
| `mixed` | Every bot gets its own random level between Club and Elite |

- **At start:** `Start-Server.bat elite` (also `-Map mp_crash`, `-Rotation` for the six Promod maps: Backlot, Crash, Crossfire, Citystreets, Strike, Vacant).
- **While running (no restart, takes effect within ~5 s):** double-click `Set-Difficulty.bat` for a menu, or `Set-Difficulty.bat scrim`.
- **Handicap match:** `Set-Difficulty.bat veteran -Allies elite -Axis rookie`.
- **From inside the game:** open the console, `rcon login <password from config.json>`, then `rcon set pml_difficulty 5` (1–5, or 0 = mixed).
- **Your own preset:** copy a file in `presets\` and edit it — it's plain `set dvar value` lines.

Other settings (`set name value` in a preset or via rcon):

| Dvar | Default | Meaning |
|---|---|---|
| `pml_difficulty` | 4 | 1 Rookie … 5 Elite, 0 = mixed |
| `pml_difficulty_allies` / `pml_difficulty_axis` | 0 | per-team override (0 = use `pml_difficulty`) |
| `pml_class_rotate` | 2 | bots change classes every N rounds (0 = never) |
| `pml_reserve_for_humans` | 1 | keep a limited class slot free for human teammates |
| `bots_manage_fill` | 10 | total players (humans + bots); bots are kicked as humans join |

## Tested / known limits

Honest list — please read:

- **Tested:** server-side with 10 bots and via logs (kills, headshot rates, plant/defuse timing, class choices, grenade throws). Full results in
  [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md). Skill levels separate clearly in bot-vs-bot tests (e.g. Elite vs Rookie 35:5 kills) but the samples are small, and
  "feels like a human" has been judged by a single player, not measured.
- **Planting on the Promod maps (v1.1.2):** 12 runs (Backlot, Crash, Crossfire, Citystreets, Strike, Vacant at Veteran and Elite) from server logs: committed carriers started the plant in 52 of 75 cases and died on the way in 18; 41 bombs planted in 111 rounds. About one round in three ends with a plant (rounds often end by elimination first). Other stock maps were not re-tested. Details in `docs/TEST_RESULTS.md` (T15).
- **Plant / defuse hold and view (v1.1.3):** reported on Crossfire, bots reached the site, looked at the sky and spun. Fixed (see `docs/TEST_RESULTS.md`, T16). Final run: 12 server runs on the six Promod maps at Veteran and Elite, 0 script errors, 41 of 41 plant attempts started and registered, 0 spins, 0 sky-stare samples outside Crash, 2 of 23 defuse attempts failed. Bots on Crash site A still look steeply upward from below the platform (it is stable, not a spin). Nothing here was watched on screen.
- **Bomb handling (v1.1.1):** pickup, carry, plant and defuse were checked from server logs on 8 maps (92 rounds: bomb picked up in 65, 29 planted, 6 defused). Only Crash, Convoy and Overgrown ran the final bomb code; defenders deliberately start defusing late (about 8-24 s left). Details in `docs/TEST_RESULTS.md` (T14).
- **Stuck / loop testing (v1.1.0):** every stock map (all 21) was run for ~13 minutes with 10 bots and per-second movement telemetry, and the logs were scanned for
  bots standing still, walking in circles or spinning. Before the fixes the six playbook maps showed 49 such events (longest 79 s); after the fixes the same maps show
  a handful of 8-16 s stalls that the recovery logic clears, no loops and no spins that matter. Numbers per map are in TEST_RESULTS T13. This is a log-based
  check, not someone watching the screen: an occasional short hesitation (up to ~15 s) can still happen, mostly around awkward waypoint links.
- **Map plays:** `mp_backlot`, `mp_crash`, `mp_crossfire`, `mp_citystreets`, `mp_strike`, `mp_vacant` each have their own attack/defence play mix taken from the competitive
  playbook, and routes ("lanes") computed from the real spawns, bombsites and waypoint graph. Other maps use a generic S&D mix. What is **not** there: named callouts bound to
  coordinates, set smokes/flashes at hand-verified spots, wallbangs, lineups, strafe jumps, leaning. Those need positions captured in-game and verified. See [docs/MAP_PLAYS.md](docs/MAP_PLAYS.md).
- **Grenades:** thrown with a heuristic arc; where they land has not been verified in-engine, so expect some misses.
- **Humans joining:** bot fill/kick and team balancing are configured to keep 5v5, but this is less tested than bot-only play.
- English-language game installs are the tested case (the installer handles other `localized_*.iwd` packs but this is untested).
- Windows only. Loopback only (`127.0.0.1`) by design.
- Bots are named `bota`, `botb`, … (a `[BOT]` prefix is planned).
- Difficulty numbers are tuned by feel against bot-vs-bot results, not measured from real player data.

## FAQ

**Why a separate server window? Can't I just start a game from the menu?**
No. The bots rely on CoD4x server-side features (native bot input commands, and file functions to read their navigation waypoints). A game you host from the
in-game menu doesn't have them — I tried it: the CoD4x client-hosted game doesn't load the bootstrap script and fails to compile on `fs_writeline`. The dedicated
server is the same engine running without a window; `Start-Server.bat` + `Play.bat` is the one-click equivalent.

**Does it touch my normal CoD4 / online play?** No. The server uses its own folder, and the only thing added to your game folder is `Mods\pmlbots` (three Promod
files). Normal CoD4x servers are unaffected.

## Under the hood

- `src/bw/` — a fork of [Bot Warfare for CoD4](https://github.com/ineedbots/iw3_bot_warfare) (movement, perception, aim) adapted to Promod and CoD4x.
- `src/bw/maps/mp/bots/_pml_sd.gsc` — the S&D team brain (plans, roles, anti-stuck watchdog); `_pml_maps.gsc` — per-map plays and lane model; `_pml_skill.gsc` — difficulty profiles.
- `src/overlay/` — CoD4x bootstrapping override.
- `dist/` — installer, launchers and presets that go into the release zip.
- `scripts/` — developer tooling (build, log analysis, static call checker). `tools/make_release.ps1` builds the release zip.
- `docs/` — design, [map plays](docs/MAP_PLAYS.md), test results, research notes (the research is honest about what could *not* be found).

Developer build (needs the Promod/CoD4x downloads in `server/dl` as laid out in `docs/PROJECT_STATE.md`): `scripts\build.ps1 -Deploy`, then `scripts\start_local_server.ps1 -Mod mods/pmlbots`.

## Credits

- [Promod](https://github.com/promod/promod4) (Andreas Göransson, Indrek Ardel) — PModEPL license; Promod itself is downloaded, not bundled.
- [Bot Warfare for CoD4](https://github.com/ineedbots/iw3_bot_warfare) by INeedGames / ineedbots, with the CoD4x Team, PeZBot team, Ability and Salvation.
- [CoD4x](https://github.com/callofduty4x/CoD4x_Server) — server 21.3 downloaded at install time.

See [NOTICE.md](NOTICE.md) and [LICENSE.md](LICENSE.md). Not affiliated with Activision, the Promod team or the CoD4x team.
