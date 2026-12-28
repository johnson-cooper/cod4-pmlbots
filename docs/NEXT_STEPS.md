# NEXT STEPS (ordered)
1. Wait for robocopy of main/zone into server/run to finish; launch `cod4x18_dedrun.exe` loopback with `+set dedicated 2 +set net_ip 127.0.0.1`; record log in TEST_RESULTS.md.
2. Baseline: run unmodified Bot Warfare (`mods/mp_bots`) and unmodified Promod (`mods/pml220` from refs/promod4 packaged as IWD of GSC) on server; record errors.
3. Ask user: OK to install CoD4x client into the Steam folder (or a copy of the game folder)?
4. Build collision matrix (RULES_MATRIX / BOT_DESIGN): callbacks, class system, `_class.gsc`, `sd.gsc`.
5. Create `src/` mod tree (pmlbots): Promod 2.20 + minimal bot adapter, then spawn 1 bot, then 9.
6. Continue M1->M5 per spec.
