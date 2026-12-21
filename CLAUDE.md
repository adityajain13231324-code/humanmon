# HUMANMON — notes for AI assistants

Owner does not code. Private, PC-only, no deadline. Art comes later from Gemini/ChatGPT in an original FireRed-inspired style. Keep changes small and explained in plain language.

## Project
- Godot **4.7.2 stable** (GL Compatibility), GDScript only. No addons, no third-party assets.
- Godot used for all checks: `C:\Users\Yashwant Kumar Jain\Documents\Codex\2026-10-20\here-is-a-drafted-idea-im-2\work\tools\godot\Godot_v4.7.2-stable_win64.exe`. Run it from Bash or with PowerShell `Start-Process`; the `_console.exe` failed from PowerShell with error 193.
- Main scene: `res://scenes/boot/main.tscn`. Viewport **640×360** ("2x FireRed detail": 32×32 tiles, 32×48 people), integer scaling, 1280×720 window. Every screen is now added at full size with `_set_screen(c, true)`. `main.ui_root` (320×180 at scale 2) only holds leftovers such as the content-error screen. Use `set_anchors_and_offsets_preset` for full-screen Controls (`set_anchors_preset` alone leaves size 0).
- Design reference: `docs/PLAN_V2.md` (current) over `Humanmon-Game-Plan.md` (older, copy also in Downloads). The milestone spec `Downloads\HUMANMON_Claude_Foundation_Prompt.txt` overrides stale plan details.

## Layout
- `scripts/battle/` — pure rules. `BattleEngine` (static) owns ALL combat decisions; `BattleState`/`Fighter` are mutable; `MoveDef`/`CharacterDef`/`EncounterDef`/`ItemDef`/`ContentDB` are immutable, validated data. Battle options (`specials`, `bag`, `levels`, `enemy_level`) are passed to `create_battle`; nothing is unlocked by default. Without `levels` = free mode (level 1, all moves, all guard styles; the tests rely on it). `Progression` (static) holds level/XP/unlock rules.
- `scripts/game/save_game.gd` — `SaveGame` reads/writes `user://humanmon_save.json` (levels, XP, flags, settings). `main.gd` holds `progress` and `save_path`; the UI smoke test sets its own `save_path` so it never touches the owner's save.
- `scripts/ui/` — `main.gd` (router + launch + help + `sfx()` sounds), `arena_screen.gd`, `battle_screen.gd`, `fighter_sprite.gd` (plays 384×256 sheets), `ui_kit.gd`. UI never computes damage/order; it plays back the engine's event list (1v1, see HANDOFF.md).
- `scripts/overworld/` — Story Mode map: `overworld_screen.gd` (walking, talking, Blot encounters, starter choice, Esc menu), `actor.gd`, `town_map.gd` (blocked tiles + BFS path), `story_text.gd` (dialogue with flags). `scripts/story/story_intro.gd` — name entry + opening cutscene. `scripts/game/story.gd` — the `"story"` part of the save (separate levels, party, bag, flags). `scripts/ui/dialogue_box.gd` — FireRed text box (the mouse is handled in `_input` so clicks always skip). `scripts/game/world_time.gd` (clock + weather rules) and `scripts/overworld/atmosphere.gd` (day/night tint, lights, smoke, rain, ambience, music choice). `pause_menu.gd` (Esc menu), `overworld_hud.gd` (corner clock), and `scripts/ui/settings_screen.gd` (OPTIONS) are drawn with `_draw()` at 640×360. All menus share the gold look from `scripts/ui/gauntlet_ui.gd` (static drawing kit). The screens use a hybrid pattern: real Buttons (made invisible with `GoldDialog.ghost()`) handle keys, mouse and the tests, and `_draw()` paints them. The title (`title_menu.gd`), arena, battle, help and YES/NO box (`gold_dialog.gd`) are full-size screens. Full-size screens are placed under `ui_root`, so the 2x overlays still draw on top. Dialogue portraits come from `assets/portraits/<id>.png` (id = NPC id, or `player`) and voices from `assets/sfx/dialogue/<id>.wav` via `main.voice()`. A `[tag] ` at the start of a line picks `<id>_<tag>.png`. Settings live in `main.settings` (volumes, text_speed, clock, weather, hud, fullscreen).
- Audio: `main.music(track, fade)` prefers `assets/music/<track>.ogg/.mp3` (owner's Google Flow files) over the built-in `.wav`. Battles start their song with `main.battle_music([own song, ..., "battle"])` (first file that is in; the browser build picks again when its music file arrives). `main.ambience(slot, track)` handles background loops, `main.jingle()` short tunes, and `main.sfx()` sounds. The `SFX_PACK` table maps sound names onto the owner's pack in `assets/sfx/gba/`, and missing optional sounds are skipped quietly. With Sound style "cute" (default) the names in `assets/sfx/cute/` play those ElevenLabs files instead (`tools/make_cute_sfx.py`, levels `cute/<name>` in `data/audio/sfx_levels.json`).
- Journal, Town Map, Hero Codex: `scripts/game/journal.gd` (`Journal`: next story step, side quests, visited areas) reads `data/story/journal.json` + `world_map.json`; `scripts/game/hero_codex.gd` (`HeroCodex`: Humandex species list, Hale's field notes and rewards from `data/story/codex.json`). Screens: `scripts/overworld/journal_screen.gd`, `world_map_screen.gd` (Town Map key item), `humandex_screen.gd`. New chapters add steps to `journal.json` and places to `world_map.json`. Test: `tests/journal_codex_test.gd`.
- Wild Humanmons + catching: `data/story/wild_humanmons.json` (areas, pool weights, lines), spawning in `overworld_screen.gd` (`_update_wild`, `spawn_wild_at`), the roll in `BattleEngine.catch_chance` / `_try_catch` (the only random rule; seeded), the Stones menu and catch animation in `battle_screen.gd`, results in `main._wild_done`. Battles are face-to-face (cards at the top).
- `scripts/net/` — online play (friends on the same maps, each with their own story): `OnlineClient`, `OnlineLayer`, `OnlineScreen`; room server in `tools/online_server/`. See `docs/ONLINE.md`.
- `data/` — JSON content (moves, humanmons, enemies, encounters, items + `test_bag`). `data/maps/` (town + rooms; every map id must be in `Story.MAPS`), `data/story/` (all Story Mode text; `cutscene.json` made by `tools/make_cutscene.py`). Tests use inline test enemies.
- Gemini art: `tools/make_gemini_rooms.py` (rooms + hand-drawn walk grids) and `tools/use_gemini_art.py` (faces, bodies, gauntlet, backgrounds) read the owner's unzipped packs (unzip into the scratchpad, never the project). Every Gemini picture is loaded through `gemini_open()` in `tools/gemini_watermark.py`, which removes Gemini's sparkle mark (owner rule: always). Art direction: `docs/ART_STYLE.md`.
- Town buildings: the owner's Gemini pack 5 pictures in `tools/art/buildings/` (cut by `tools/use_gemini_pack_5.py`), fitted onto the plots by `tools/gemini_buildings.py` (door columns, name plates, night windows) and baked in by `make_town.py` / `make_kogane_art.py`. Both makers update only the building parts of an existing map JSON.
- `tools/` — art/sound generators (Python + Pillow/numpy): `make_town.py` (town + door warps), `make_interiors.py` (your house only), `make_people.py`, `make_cutscene.py`, `make_battle_sprites.py` (Blot sheets), `make_title.py`, `make_sfx.py`, `make_music.py` (loops in `assets/music/`), shared `pixelart.py`. Previews go to `tools/preview/`.
- `models/` — owner's sprite studio HTML + 384×256 sheets (idle/attack/hurt/defeat rows). `old_2v2_prototype/` — old version, ignored by Godot.
- `tests/run_tests.gd` — headless rules tests (exit 1 on failure). `tests/ui_smoke.tscn` — drives the real screens with simulated keys; writes `docs/screenshots/` when run windowed.

## Commands (Bash, from the project folder; `G` = path above)
- Import/parse: `"$G" --headless --path . --import`
- Rules tests: `"$G" --headless --path . -s res://tests/run_tests.gd`
- UI smoke: `"$G" --path . res://tests/ui_smoke.tscn` (add `--headless` to skip screenshots)
- Whole-game sweep: `"$G" --headless --max-fps 60 --path . -s res://tests/every_scene_test.gd` (about 4 minutes)
- Frame-time check (busy maps and a battle; numbers depend on the PC): `"$G" --path . --max-fps 0 -s res://tools/perf_bench.gd`
- Everything: `python tools/check_everything.py` (all tests, about 30 minutes; writes `check_report.txt`). Run before every merge.
- Play: double-click `Play-Humanmon.bat`

## Rules of the road
- Add content via JSON; ContentDB rejects bad data with explicit errors instead of guessing.
- New rule ambiguity → minimal rule + entry in `docs/IMPLEMENTATION_DECISIONS.md` + a focused test.
- Never tune numbers to make prose examples "pass"; record discrepancies instead.
- Record every asset in `ASSET_SOURCES.md` (owner sheets + art/sounds generated by `tools/`; no third-party packs).
- Sprite sheets: `assets/battle/sheets/`, referenced by `sheet` / `sheet_transform` in character JSON (see `docs/ART_HANDOFF.md`). Sounds: `assets/sfx/`, regenerate with `python tools/make_sfx.py`. The UI smoke test mutes audio.
- Git remote: https://github.com/adityajain13231324-code/humanmon (public). Push only when the owner asks. Never commit the pictures in `aj folder (storing stuff)/` (gitignored; ideas.txt is shared).
- No purchases, and no uploading third-party packs to AI services.
- Owner rule: the FIGHT menu must not reveal move effectiveness before the move is picked.
- See `HANDOFF.md` for current status and next steps.
