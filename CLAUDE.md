# HUMANMON — notes for AI assistants

Owner does not code. Private, PC-only, no deadline. Art comes later from Gemini/ChatGPT in an original FireRed-inspired style. Keep changes small and explained in plain language.

## Project
- Godot **4.7.2 stable** (GL Compatibility), GDScript only. No addons, no third-party assets.
- Godot used for all checks: `C:\Users\Yashwant Kumar Jain\Documents\Codex\2026-10-20\here-is-a-drafted-idea-im-2\work\tools\godot\Godot_v4.7.2-stable_win64.exe`. Run it from Bash or with PowerShell `Start-Process`; the `_console.exe` failed from PowerShell with error 193.
- Main scene: `res://scenes/boot/main.tscn`. Viewport 320×180 (provisional), integer scaling, 1280×720 window.
- Design reference: `docs/PLAN_V2.md` (current) over `Humanmon-Game-Plan.md` (older, copy also in Downloads). The milestone spec `Downloads\HUMANMON_Claude_Foundation_Prompt.txt` overrides stale plan details.

## Layout
- `scripts/battle/` — pure rules. `BattleEngine` (static) owns ALL combat decisions; `BattleState`/`Fighter` are mutable; `MoveDef`/`CharacterDef`/`EncounterDef`/`ItemDef`/`ContentDB` are immutable, validated data. Battle options (`specials`, `bag`, `levels`, `enemy_level`) are passed to `create_battle`; nothing is unlocked by default. Without `levels` = free mode (level 1, all moves, all guard styles; the tests rely on it). `Progression` (static) holds level/XP/unlock rules.
- `scripts/game/save_game.gd` — `SaveGame` reads/writes `user://humanmon_save.json` (levels, XP, flags, settings). `main.gd` holds `progress` and `save_path`; the UI smoke test sets its own `save_path` so it never touches the owner's save.
- `scripts/ui/` — `main.gd` (router + launch + help + `sfx()` sounds), `arena_screen.gd`, `battle_screen.gd`, `fighter_sprite.gd` (plays 384×256 sheets), `ui_kit.gd`. UI never computes damage/order; it plays back the engine's event list (1v1, see HANDOFF.md).
- `data/` — JSON content (moves, humanmons, enemies, encounters, items + `test_bag`). Tests use inline test enemies.
- `models/` — owner's sprite studio HTML + 384×256 sheets (idle/attack/hurt/defeat rows). `old_2v2_prototype/` — old version, ignored by Godot.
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
- Record every asset in `ASSET_SOURCES.md` (owner sheets + generated sounds so far; no third-party packs).
- Sprite sheets: `assets/battle/sheets/`, referenced by `sheet` / `sheet_transform` in character JSON (see `docs/ART_HANDOFF.md`). Sounds: `assets/sfx/`, regenerate with `python tools/make_sfx.py`. The UI smoke test mutes audio.
- Git remote: https://github.com/adityajain13231324-code/humanmon (public). Push only when the owner asks. Never commit the pictures in `aj folder (storing stuff)/` (gitignored; ideas.txt is shared).
- No purchases, and no uploading third-party packs to AI services.
- Owner rule: the FIGHT menu must not reveal move effectiveness before the move is picked.
- See `HANDOFF.md` for current status and next steps.
