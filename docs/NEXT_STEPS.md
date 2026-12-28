# NEXT STEPS (ordered)
1. **Ask user** whether to install the CoD4x client (into a copy of the game folder preferred). Until then all testing is server-only via logs/getstatus.
2. Get GSC debug output visible (verify `logprint` BWDBG lines; add a `pmlbots_debug` dvar).
3. Make bots act under Promod: read `refs/promod4/maps/mp/gametypes/_menus.gsc`, `_class.gsc`, `promod/readyup.gsc`; replace BW `_bot_script.gsc` class/team code (`classWatch`, `teamWatch`, create-a-class, rank stats) with calls into Promod's menu response path (`menuAllies/menuAxis`, `promod_class` flow). Add `[BOT]` name prefix.
4. Strip: BW rank/xp, killstreak, perk, stock class patches (`_bot.gsc` class hooks), chat, menu; keep only bot lifecycle, waypoints, aim/move basics.
5. Write docs: RULES_MATRIX (Promod caps, perks, sd settings), collision matrix; docs/ATTRIBUTION.md (Promod PModEPL change notices; BW credit per README 'give credit').
6. Smoke test: 1 bot, then 5v5 all-bot S&D round with ready-up/auto-ready, check round completes (watch games_mp.log for scorebot/round events).
7. Waypoint validation for the 5 core maps (CSV in src/bw/scriptdata/waypoints), then team planner, perception limits, difficulty profiles (spec Phase 4).
8. Research (Phase 1): populate docs/RESEARCH.md with only sources actually opened; mark video time-stamps only when watched.
9. Tests, soak, perf (Phase 6), packaging scripts (install_local/run_bot_tests), final report.
