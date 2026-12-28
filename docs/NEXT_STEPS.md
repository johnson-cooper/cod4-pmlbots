# NEXT_STEPS (updated 2026-12-28)

1. User playtest of the S&D planner build; collect what looks fake (plant timing, nades, class mix).
2. Verify plant timing after the commit-estimate tightening (target: plant completes with 20-30 s remaining in most rounds); add a per-round summary log line.
3. Grenade trajectory verification (log landing position vs target) and tune loft; check friendly-flash incidents.
4. Aim/reaction/difficulty profiles (Rookie..Elite) - bots currently land headshot-heavy fights and rounds end by elimination before plants at default skill.
5. Per-map data: dump bombzone/spawn origins and waypoint graph stats for the 5 maps (in-engine), validate waypoints; human-sourced callouts needed for playbooks.
6. `[BOT]` names, fill logic around humans, remove leftover BW rank/killstreak code, perk verification.
7. Packaging/install scripts, soak/perf tests, final report (spec section "Final report").
