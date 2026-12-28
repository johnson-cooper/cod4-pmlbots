# Notices and credits

PMLBots is an unofficial practice add-on. It is **not** made, endorsed or supported by Activision, the Promod team or the CoD4x team.
No game assets, Promod binaries or CoD4x binaries are stored in this repository or in the release zip; the installer downloads Promod
and the CoD4x server from their official GitHub releases and verifies SHA-256 checksums.

## Change notice (Promod Modder Ethical Public License, section "prominently noting the date of any changes")
Promod LIVE 2.20 is used unmodified (its `mod.ff` and IWDs). Server-side script files in this project load next to it and replace or extend
behaviour at runtime (loose GSC files override the matching rawfiles in `mod.ff`; CoD4x `.gsx` overrides are used for bootstrapping).
All changes in this repository were made on and after **2026-12-27**. See the git history for the exact changes.

## Third-party work
- **Promod LIVE 2.20** (c) 2009-2017 Andreas Goransson, Indrek Ardel - Promod Modder Ethical Public License 1.0 (full text in `LICENSE.md`).
  https://github.com/promod/promod4
- **Bot Warfare for CoD4 (iw3_bot_warfare)** by INeedGames / ineedbots - `src/bw` is a modified fork. The upstream README states:
  *"Feel free to use code, host on other sites, host on servers, mod it and merge mods with it, just give credit where credit is due!"*
  Upstream credits: CoD4x Team, INeedGames, PeZBot team, Ability, Salvation. https://github.com/ineedbots/iw3_bot_warfare
  Modifications here: Promod compatibility shims, Promod team/class/loadout menu path, S&D team brain (`_pml_sd.gsc`), difficulty profiles
  (`_pml_skill.gsc`), aim/movement realism changes in `_bot_internal.gsc`, removal of BW's stock plant/explode replacement.
- **CoD4x** (c) the CoD4x team - https://github.com/callofduty4x/CoD4x_Server (server binary downloaded at install time, not redistributed).
- Call of Duty 4: Modern Warfare is (c) Activision. You need your own copy.

## License of this project's own code
The original code in this repository is released under the **Promod Modder Ethical Public License 1.0** (same text as `LICENSE.md`),
because it is a Derived Work that combines with Promod at runtime. Bot Warfare-derived files keep Bot Warfare's credit requirement.
