> **OUTDATED (2026-12-01):** describes the old 2v2 prototype (kept in `old_2v2_prototype/`). Current state: `HANDOFF.md`, plan: `docs/PLAN_V2.md`.

# Test report — combat foundation (2026-12-01)

Godot 4.7.2.stable.official.ed1daf0bf on Windows 11. All results below are from actual runs on this machine.

| Check | How | Result |
|---|---|---|
| Import / script parse | `--headless --path . --import` | exit 0, no errors |
| Rules tests | `--headless --path . -s res://tests/run_tests.gd` | **ALL TESTS PASSED: 361 checks in 26 tests**, exit 0 |
| UI smoke (windowed) | `--path . res://tests/ui_smoke.tscn` | **24 checks, 0 failures**, exit 0, 12 screenshots in `docs/screenshots/` |
| UI smoke (headless) | same + `--headless` | 24 checks, 0 failures |
| Export pack | `--export-pack "Windows Desktop"` | Pack built. It contains the 4 game JSON files and leaves out test fixtures, tests and docs. Booted headless from another folder with no content errors. The pack was then deleted. |
| Windows .exe | — | **Not built.** No Windows export templates are installed (only Android templates are bundled). |
| Launcher | `Play-Humanmon.bat` and PowerShell `Start-Process` | Both opened the game and exited cleanly (test runs used `--quit-after`). |

## What the rules tests cover
1. Content validity, and rejection of bad data.
2. All 36 Stone chart cells and the row/column distributions.
3. Formula fixtures 69 / 63 / 26.
4. Damage math: Attunement, Neutral, off-affinity, rounding (16.6 → 17) and minimum damage.
5. Guard, statuses and Shield, including HP lost versus damage absorbed.
6. Edward's Energy gain.
7. Energy: starting value, cap, reserve gain, costs and invalid actions.
8. Guard repeat rule.
9. Switching first, and slot locking.
10. Turn order: Haste, Quick, Slow and ties.
11. Speed Lend reordering the queue.
12. Stagger and Stagger immunity.
13. Boss fixture: two actions, phases, cooldowns, charge and release, and a delayed action.
14. Status expiry and refresh, and Burn.
15. Passive triggers and their limits.
16. Charge: cap, once-per-round gain from a STRONG hit, gain on KO, and Full Gauntlet.
17. Mend and Haste.
18. KO retargeting and replacement.
19. Victory, defeat and restart.
20. Preview doesn't change the live state, and a full-plan preview matches the real resolution.
21. Determinism: the same commands produce the same events and state.
22. Stalemate at the round cap.
23. Every encounter ends.
24. The Vader scenario with corrected expectations (see IMPLEMENTATION_DECISIONS.md).
25. InputMap bindings.

Autopilot notes (a simple planner, **not** balance evidence):
- blot_pair: won in 2 rounds
- blot_trio: won in 4
- heavy_ink: won in 4
- burn_test: won in 3
- weaken_test: won in 3
- boss_fixture: won in 4

## What the UI smoke test covers
The smoke test drives the real screens with simulated key presses:
- Launch → arena → battle.
- Target selection, and Esc to go back.
- The planning order across both Humanmons.
- The review screen with a full-plan preview.
- Showing forecasts doesn't change the state.
- One confirm resolves exactly one round, even with repeated presses.
- Tab chart, L log and X close.
- Playing to a result using only the keyboard.
- Restart gives a fresh state (HP and Charge reset).
- The Esc menu, then Back to Arena.
- The boss shows two intents.
- The help screen scrolls with Up/S, and Esc closes it.

## Seen in screenshots vs. not yet verified
- **Seen (I viewed the screenshots):**
  - The layout fits without clipped key text.
  - Conditional forecasts are marked `*` and turn into exact outcomes once both actions are chosen.
  - A disabled move shows its reason.
  - KO'd panels are dimmed.
  - The victory screen appears.
- **Not verified:** your own hands-on play, feel, pacing, the readability of 6-pt text on your monitor, mouse-only play, and window resizing.
- **Known noise:** when the smoke test exits, Godot prints "RID allocations … leaked at exit" (textures, fonts, one CanvasItem). This happens after the test has finished and doesn't affect play.
