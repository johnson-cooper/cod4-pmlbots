# TEST_RESULTS

(Not yet populated. No research video was watched; no claims made.)

## 2026-12-27
- Cloned refs (see PROJECT_STATE). Downloaded CoD4x server 21.3 with checksums.
- Nothing launched yet.

- T1 (server-only, baseline): CoD4x 21.3 (build 1231, rev 63f3e6ac) loopback on isolated copy of main/zone. getstatus OK. PASS.
- T2: unmodified Promod 2.20 EU (`mods/pml220`) on mp_backlot sd: loaded fastfile+mod, game init OK, only CoD4x warning 'missing asset codescripts/delete.gsx' (also present in baseline; harmless). PASS (server-side only; no client joined).
- T3: `pmlbots` (BW unmodified + shims) first launch: FAIL script compile `_weapons::maydropweapon` unknown in Promod. Fixed with `_bot_compat.gsc`; xref checker reports 0 unresolved.
- T4: `pmlbots` with bots_manage_add 3: compiles, loads, bota/botb/botc join (games_mp.log `J;` lines, getstatus shows 3 players, ping 0). No spawn/class/kill events seen yet. PARTIAL. Unverified: whether bots reach team/class/spawn.

## 2026-12-28
- User approved CoD4x client install into a COPY of the game folder (`client/`, git-ignored; robocopy of Steam folder minus Mods/PB/DirectX). Official CoD4x client release 21.8 downloaded to `server/dl/cx` (sha1 hashes.txt verified; its `mss`==installed miles32.dll; installed iw3mp.exe differs from release `core` -> use release iw3mp.exe in the COPY only).
- Server patch zone `cod4x_patchv2.ff` (from the client release) placed at `server/run/usermaps/cod4x_patchv2/` -> removes the 'could not find zone' crash for mods without mod.ff.
- T5: replaced BW added/classWatch/teamWatch with Promod menuresponse path (`team_marinesopfor`/autoassign, `changeclass_*_mw` + `changeclass_mw go`, via `_promod::verifyClassChoice`). 4 bots: 2v2, all picked `assault` (pref list order), real kill logged (ak47_mp, MOD_RIFLE_BULLET). BWDBG logging works (logprint -> games_mp.log). Waypoints: 178 loaded for mp_backlot. PASS for team/class/spawn/combat.
- T5 anomaly: at 0:49 all 4 bots quit (`Q;`) and server stayed empty; cause unknown (round end/map_restart? Promod endgame?). Needs a human client or more logging.
- Build fix: build.ps1 deploy uses robocopy /MIR and refuses to run while server is up. Lesson: never start the server from a tool call that can time out (it kills the child); start in its own short call.

- T6 (human client): 10-bot server stable across round restarts after disabling BW chat/menu/wp_editor modules (chat threw runtime errors). Server runs with `sv_noauth 1` (needed for the public CoD4x client; verified via rcon). 
- T6 FAIL: real CoD4x client (user's install, cod4x_021.dll 21.8) sends `getchallenge`, server answers `challengeResponse <n> 0 0 xproto 18` (verified with scripts/udp_proxy.py, logs in server/run/proxy.log), but client never advances: repeats getchallenge, then 'Server connection timed out'. Same on 127.0.0.1 and 127.0.0.2, direct and via proxy, copied game folder and original install. Not yet root-caused. Hypotheses: client/server protocol mismatch (server 21.3 build 1231 vs client 21.8), client ignoring loopback replies, client dvar/profile issue. Next: read client console (`~`) output with developer 1, try server on a LAN IP (user approval needed), try other server build.
- NOTE: CoD4x client data/profiles live in %LOCALAPPDATA%\CallofDuty4MW (not the Steam folder). Launching the game rewrote profile `tv` config_mp.cfg and created `tv\mods\pmlbots\mpdata`, and the updater refreshed cod4x_021.dll. Steam folder: added only `Mods\pmlbots\{mod.ff,pml220.iwd,z_c_r.iwd}`; backup of replaced-candidate files in `backup/steam_original` (git-ignored). Rollback: delete Steam\Mods\pmlbots.

- T7 (perf, server on SSD): game/server data on E: is a USB HDD (Seagate BUP Slim) -> 5-15 s map loads, 17-37 s hitches, 11 MB/s copies. Moved server runtime to `C:\pmlbots_server\run` (6.46 GB; scripts auto-use it, override with env PMLBOTS_RUN). Result: `mp_backlot` fastfile load 358 ms (was 4900-14800 ms), 10 bots up in <30 s. The user's client/Steam install is still on the USB drive (client load stalls remain until it is moved).
