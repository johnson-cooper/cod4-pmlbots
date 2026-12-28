# TEST_RESULTS

(Not yet populated. No research video was watched; no claims made.)

## 2026-12-27
- Cloned refs (see PROJECT_STATE). Downloaded CoD4x server 21.3 with checksums.
- Nothing launched yet.

- T1 (server-only, baseline): CoD4x 21.3 (build 1231, rev 63f3e6ac) loopback on isolated copy of main/zone. getstatus OK. PASS.
- T2: unmodified Promod 2.20 EU (`mods/pml220`) on mp_backlot sd: loaded fastfile+mod, game init OK, only CoD4x warning 'missing asset codescripts/delete.gsx' (also present in baseline; harmless). PASS (server-side only; no client joined).
- T3: `pmlbots` (BW unmodified + shims) first launch: FAIL script compile `_weapons::maydropweapon` unknown in Promod. Fixed with `_bot_compat.gsc`; xref checker reports 0 unresolved.
- T4: `pmlbots` with bots_manage_add 3: compiles, loads, bota/botb/botc join (games_mp.log `J;` lines, getstatus shows 3 players, ping 0). No spawn/class/kill events seen yet. PARTIAL. Unverified: whether bots reach team/class/spawn.
