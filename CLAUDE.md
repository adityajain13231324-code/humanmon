# HUMANMON — notes for AI assistants

Owner does not code. Private, PC-only, no deadline. Art comes later from Gemini/ChatGPT in an original FireRed-inspired style. Keep changes small and explained in plain language.

## Project
- Godot **4.7.2 stable** (GL Compatibility), GDScript only. No addons, no third-party assets.
- Godot used for all checks: `C:\Users\Yashwant Kumar Jain\Documents\Codex\2026-10-20\here-is-a-drafted-idea-im-2\work\tools\godot\Godot_v4.7.2-stable_win64.exe`. Run it from Bash or with PowerShell `Start-Process`; the `_console.exe` failed from PowerShell with error 193.
- Main scene: `res://scenes/boot/main.tscn`. Viewport 320×180 (provisional), integer scaling, 1280×720 window.
- Design reference: `Humanmon-Game-Plan.md` (copy also in Downloads). The milestone spec `Downloads\HUMANMON_Claude_Foundation_Prompt.txt` overrides stale plan details.

## Layout
- `scripts/battle/` — pure rules. `BattleEngine` (static) owns ALL combat decisions; `BattleState`/`Combatant` are mutable; `MoveDef`/`CharacterDef`/`EncounterDef`/`ContentDB` are immutable, validated data.
- `scripts/ui/` — `main.gd` (router + launch + help), `arena_screen.gd`, `battle_screen.gd`, `ui_kit.gd`. UI never computes damage/order; it asks the engine (`preview_plan` runs the real resolver on a clone).
- `data/` — JSON content. `data/fixtures/test_content.json` is test-only (Kratos/Boba/Vader fixtures, formula examples) and is excluded from export.
- `tests/run_tests.gd` — headless rules tests (exit 1 on failure). `tests/ui_smoke.tscn` — drives the real screens with simulated keys; writes `docs/screenshots/` when run windowed.

## Commands (Bash, from the project folder; `G` = path above)
- Import/parse: `"$G" --headless --path . --import`
- Rules tests: `"$G" --headless --path . -s res://tests/run_tests.gd`
- UI smoke: `"$G" --path . res://tests/ui_smoke.tscn` (add `--headless` to skip screenshots)
- Play: double-click `Play-Humanmon.bat`

## Rules of the road
- Add content via JSON; ContentDB rejects bad data with explicit errors instead of guessing.
- New rule ambiguity → minimal rule + entry in `docs/IMPLEMENTATION_DECISIONS.md` + a focused test.
- Never tune numbers to make prose examples "pass"; record discrepancies instead.
- Record any third-party asset in `ASSET_SOURCES.md` before use (none adopted yet).
- No pushes, remotes, purchases or uploads of third-party packs to AI services.
- See `HANDOFF.md` for current status and next steps.
