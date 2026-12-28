# NEXT_STEPS (updated 2026-12-28, v1.1.1)


1. **Landmark binding for the playbook.** Plays are map-specific in lane/timing/role terms, but named spots (e.g. "Backlot A-site window", set smokes, wallbangs, lineups) are not bound to coordinates, because the playbook says they must be verified in-game. Capture positions with `pml_telemetry` + a human walking the map, then add them to `_pml_maps.gsc`.
2. **Not implemented from the playbook:** wallbangs, pixel-perfect lineups, strafe jumps, leaning / peek-shot mechanics, deliberate pre-fire.
3. **Remaining short stalls.** The motion test still reports 8-15 s STILL events on some maps (Carentan, Bloc, Pipeline, Creek); each recovers through the watchdog but a human would notice. Use `scripts/bot_trace.py` on the hot spots in `build/motion/*` logs and fix the offending waypoint links (`PMLX`/`PMLV` log lines name them).
4. User playtest of the difficulty profiles; tune Rookie (too weak?) and Elite headshot rate.
5. Grenade trajectory verification (log landing position vs target); friendly-flash incidents.
6. `[BOT]` names, fill logic around humans, remove leftover BW rank/killstreak code, perk verification.
