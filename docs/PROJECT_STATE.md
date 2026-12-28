# PROJECT STATE (update after every milestone)

Last updated: 2026-12-27 (session 1)
Branch: `elephantfish` (worktree of promodcod4xbots). Spec: `../PROMOD_COMPETITIVE_BOTS_ORCA_MASTER_PROMPT.md`

## Milestone status
- M0 (baselines): MOSTLY DONE. Server + unmodified Promod 2.20 EU baseline verified loading on mp_backlot/sd. Standalone unmodified Bot Warfare baseline NOT run (see blocker: needs CoD4x patch zone). Rules/collision matrix not yet written.
- M1: IN PROGRESS (bots now pick Promod team+class via menu path and fight; see TEST_RESULTS T5). Integrated `pmlbots` stages, compiles, loads; 3 bots join (`bota/botb/botc`) under Promod. Bots do NOT yet pick team/class or spawn (no K;/spawn events observed); names lack `[BOT]` prefix; stock rank/class patches still active.
- M2..M5: NOT STARTED.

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

## Server location
Server runtime now lives on SSD: `C:\pmlbots_server\run` (scripts auto-detect; env `PMLBOTS_RUN` overrides). `server/run` on E: is the old USB copy and can be deleted. Server port: 28961 (client join: `connect 127.0.0.1:28961`).

## Build / run (all reproducible, isolated; nothing touches Steam folder)
- `powershell -File scripts/build.ps1 -Deploy`  -> stages `build/pmlbots`, copies to `server/run/mods/pmlbots`
- `python scripts/xref_check.py build/pmlbots refs/promod4` -> static check of `path::func` refs (0 unresolved at checkpoint)
- `powershell -File scripts/start_local_server.ps1 -Mod mods/pmlbots -Extra '+set promod_mode custom_public +set bots_manage_add 3 +set bots_main_firstIsHost 0'` (loopback 127.0.0.1:28961; PID in server/run/server.pid; kill with `taskkill /F /IM cod4x18_dedrun.exe`)
- `python scripts/status.py` -> UDP getstatus (map, players). Server console log: `server/run/mods/pmlbots/qconsole.log`; game log `games_mp.log`.
- Loose GSC files in the mod dir override mod.ff rawfiles (verified: BW scripts loaded, compile errors reported from loose files). CoD4x `.gsx` hooks (`_callbacksetup.gsx`) work.
- Binary base assets: official Promod LIVE 2.20 EU zip from promod.github.io (sha256 c53e18a3...dd5da) -> `mod.ff`, `pml220.iwd`, `z_c_r.iwd`. NOT committed (git-ignored `server/`). Real Promod linker isn't available, so mod.ff is the stock release; any new menu/string/asset work is blocked until a linker is available.
- A mod dir WITHOUT mod.ff makes CoD4x demand `usermaps/cod4x_patchv2/cod4x_patchv2.ff` (not shipped in release/repo; normally fetched from CoD4x update servers) -> that's why standalone Bot Warfare was not baselined.

## Integration findings so far
- Bot Warfare calls stock functions Promod removed (`_weapons::maydropweapon/isprimaryweapon/issidearm/ishackweapon/isgrenade`, `_rank::getrankforxp/getrankinfominxp`, `_globallogic::leaderdialog`, `_quickmessages::save/restoreheadicon`). Fixed by forking BW to `src/bw` with `_bot_compat.gsc` shims (rank/xp ones are placeholders to be removed with the rank code).
- `bots_adapter_cod4x.gsc`: debug prints now also `logprint("BWDBG;..")` -> not yet observed in games_mp.log (verify; may need developer dvar or flush).
- Promod GSC only exists compiled in mod.ff; refs/promod4 source is used for xref checking and as reference. To modify Promod scripts, copy the file into `src/overlay` (loose override) with a change notice (PModEPL).

## Current blocker
1. Installed client is stock CoD4 (not CoD4x): cannot join the CoD4x server (protocol 21) until a CoD4x client is installed. Needs user approval (modifies Steam game dir; better: install into a COPY of the game folder).
2. Bots idle after joining: need Promod-aware team/class selection (see NEXT_STEPS).
3. No GSC visibility besides logs: get debug output working.
