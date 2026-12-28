# PROJECT STATE (update after every milestone)

Last updated: 2026-12-27 (session 1)
Branch: `elephantfish` (worktree of promodcod4xbots). Spec: `../PROMOD_COMPETITIVE_BOTS_ORCA_MASTER_PROMPT.md`

## Milestone status
- M0 (baselines): IN PROGRESS. Refs cloned, toolchain audited, CoD4x server downloaded; server not yet launched.
- M1..M5: NOT STARTED. No bot or mod code written yet.

## Reference checkouts (read-only, `refs/`, git-ignored; shallow clones)
| Repo | Commit |
|---|---|
| promod/promod4 | d22de10b (Promod LIVE V2.20 release, 2014-05-13) |
| ineedbots/iw3_bot_warfare | 02a51534 (2026-12-12) |
| callofduty4x/CoD4x_Server | 0223d6f3 (2026-11-18) |
| callofduty4x/cod4x-docs | 54f0676d |
| promod/CoD4-Mod-Tools | 7e538c66 (only stock "modwarfare" files; NOT the linker) |

## Verified environment facts
- Game: `E:\SteamLibrary\steamapps\common\Call of Duty 4` - stock `iw3mp.exe` (3,330,048 B, no "cod4x" strings), `main/` (22 files), `zone/english`.
- **The installed client is NOT CoD4x** (no cod4x dll/strings). The spec assumed it was. A CoD4x client is needed to join a CoD4x server. Installing it modifies the Steam folder -> needs user's OK (spec: ask before invasive changes).
- No dedicated server existed. Downloaded official CoD4x server release 21.3 (GitHub `callofduty4x/CoD4x_Server`) into `server/dl/` (git-ignored):
  - `cod4x18_dedrun.exe` sha256 `fb4cb76d3f6f03e2b18c497ba88067038a73d74487652b667a9bc8dd9ed56cc4`
  - `plugins_windows.zip` sha256 `ce791a4dba54c3a0649de749e40036d3f5b8fc84fd6f620401c0c7d4d7408b00`
- Isolated server dir `server/run/` holds a COPY (robocopy) of stock `main/` and `zone/` so Steam files are never touched.
- No Promod fastfile linker (`linker_pc.exe`/mod tools) found. `compile_fastfile.bat` needs it. Without mod.ff, Promod server-side GSC/IWD can still load on a dedicated server; custom menus/strings in mod.ff will not.
- Tools: git, python, node, gh. No 7z on PATH (Promod ships 7za.exe).

## Key technical findings
- Bot Warfare on CoD4x (`scripts/mp/bots_adapter_cod4x.gsc`): usable native input is only `botaction`, `botstop`, `botmoveto`, and `setplayerangles` for aim. `botmovement` and melee lunge are no-ops on CoD4x. So movement realism is limited to waypoint steering via botmoveto plus aim by setplayerangles; aim smoothing must be done in GSC.
- Bot Warfare hooks `level.callbackplayerdamage/killed` by chaining (good for Promod).
- Promod LICENSE = PModEPL; must carry change notices and credit.

## Current blocker
1. Need CoD4x client on the user's machine to join (needs approval), or run all-bot spectate via server only.
2. Server first launch unverified.
