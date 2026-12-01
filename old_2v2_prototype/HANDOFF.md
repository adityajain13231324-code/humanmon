# HANDOFF — where HUMANMON stands (2026-12-01)

## Done: playable combat foundation
- **Launch screen:** Test Arena, Controls & Help, Reduced motion, Quit.
- **Test Arena:**
  - Pick 1–6 of the six prototype Humanmons. The order sets who starts: L, R, then reserves.
  - Full Gauntlet indicator.
  - Six encounters / debug fixtures: Blot Pair, Blot Trio, Heavy Ink, TEST Burn, TEST Weaken + Mend, BOSS FIXTURE Ink Warden.
  - Mend and Haste toggles.
- **Battle:**
  - Deterministic 2v2 rounds, with enemy intents shown before you plan (move, Stone, target slot, forecast).
  - Per-move forecasts. Once both actions are chosen, the turn order and exact outcome come from running the real rules on a copy.
  - Actions: Energy, moves, Strike, Guard, switching, free KO replacement.
  - Stones, statuses, passives, Gauntlet Charge with Mend and Haste.
  - A boss fixture with two actions per round, phases, cooldowns and a charged move.
  - Stone chart (Tab), log with debug view (L), Esc menu.
  - Victory, defeat or stalemate, then Restart or Back to Arena.
- **Tests:** 361 rule checks and 24 UI smoke checks, all passing (`docs/TEST_REPORT.md`).
- **Docs:** `CLAUDE.md`, `docs/IMPLEMENTATION_DECISIONS.md` (rule choices plus the formula/Vader audit), `docs/ART_HANDOFF.md`.

## Not done (on purpose)
Exploration, recruitment, Archive UI, saving, dialogue, progression, equipment, final art, music, and the full boss roster. No third-party assets have been adopted, so there's no ASSET_SOURCES.md yet.

## Blockers and open decisions
- **Windows .exe:** Godot 4.7.2 Windows export templates aren't installed. To add them: Godot editor → Editor → Manage Export Templates → Download and Install. Then Project → Export → "Windows Desktop" (the preset already exists and writes `builds/windows/Humanmon.exe`). Test the exe before trusting it.
- **Screen size vs. sprites:** at 320×180 the 2v2 info fills the screen, so 64×64 sprites have nowhere to go. Decide after the playtest: bigger canvas, smaller sprites, or a battle view plus a details panel.
- Enemy and boss stats are placeholders (`prototype_stats: true`). Spider-Man's Round-2 survival in the Vader sample differs from the plan's prose (documented).

## Next milestone (after the owner's playtest)
1. Fix whatever feels confusing or slow in the playtest.
2. Choose the battle layout and resolution for art.
3. Run the Iron Man art test (idle, attack, portrait) through the import path in ART_HANDOFF.md.
4. Then begin the first slice of exploration: a town and the lab that leads into this battle system.
