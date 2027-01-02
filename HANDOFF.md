# HANDOFF — where HUMANMON stands

## Current status (2026-12-13)

**2027-01-02 (main):** Chapter 7, the Blank (docs/CHAPTER7.md): the Tear in Comet Hollow, the Fading Road (every
power once, Gojo joins), Hollowmere (the First Hand's erased town, Jun's last fight, he breaks his crystal), the Blank
and the Unwritten, a boss whose Stone shifts five times and whose fade lowers your attack every 3rd turn. New engine
rules: `shifts` / phase `shift` and `fade_every` (see IMPLEMENTATION_DECISIONS "Bosses that change Stone"). The Iron
and Echo Warden sprites are redrawn (`tools/spritelab.py`, `tools/make_wardens_v2.py`). All Chapter 7 art, music and
sounds are made by code on the cloud machine (the owner's laptop was off). Tests: `tests/chapter7_test.gd`,
`tests/chapter7_balance.gd`. `tools/check_everything.py` on Linux needs `HUMANMON_GODOT` set to the Godot binary.
Same day, a polish pass over every map picture: see-through strips under props, walls and bridges (ImageDraw
replaces RGBA pixels, so soft shadows drawn straight onto a ground picture became holes that showed green in the game)
are mended by `tools/fill_ground_holes.py` and guarded by `tests/ground_holes_test.py`; new shadows go through
`pixelart.shade_rect`. Also new: the Clockspire rooftops (`tools/town_skyline.py`), the Old Quarter bridge, no bridge
stub by Kogane's Pagoda, the stream under the Approach's red bridge, Ironmouth's gravel, Scrap Canyon's rock layers,
the Mire Path's deep water, the Chapter 5 and 6 battle backgrounds and the Lantern Warden. Map makers that write the
map JSON too can drop hand edits when rerun (Clockspire's did): keep the JSON from git and take only the pictures.

**2026-12-24 (main):** Chapter 4, first stretch: the gap behind the Ink Warden's pool (rubble until Jun's hook, a STEP gap, the hooded writer's sketch), the Drowned Stair and the Mire Path (Reed Camp and Moss, the swinging Lantern Gate you stop with STILL, the Fog Bank with gold posts and blue wisps, two trainers, wild heroes, two STEP gaps). Then Lanternwick (the stilt town, the Lantern Tree, Granny Oona's lost-lights quest, 7 rooms with a clinic, mart and inn); then Marisol's night ferry to the Lantern Lagoon (three lost lights behind walking, STEP and STILL, Flick, Jun's fourth battle and his memory). The story stops at the Mirror Grove for now. See `docs/CHAPTER4.md` and IMPLEMENTATION_DECISIONS "Chapter 4 start". Test: `tests/chapter4_test.gd`.

**2026-12-24 (main):** Chapter 4 build started from the owner's plan (Claude Doc "HUMANMON Chapter 4 plan"). First piece: the world map v2. The TOWN MAP now has a Region view (the whole world, zoom and pan, clouds over unknown lands, your face moving live inside your place) and an Area view (Tab: the map you're on, fog of war over the parts you haven't walked, named ways out). A minimap sits in the top-right corner while walking (N or OPTIONS > GAME). See IMPLEMENTATION_DECISIONS "World map v2". Test: `tests/world_map_test.gd`.

**Branches (2026-12-20):** `main` now matches `expansion`, and from now on all HUMANMON work happens on `main`. The old main is kept as the branch `main-backup-2026-12-20`. `expansion` is left in place but is no longer the working branch. Older notes below that say "branch `expansion`" describe where that work was first built.

**Web address (2026-12-20):** the browser game's main address is now on Render (free static site `humanmon` in `render.yaml`, built from `main` by `web/vercel_build.sh`). The Vercel playtest (humanmon.vercel.app) still works and is deployed by hand.

**2026-12-20 (main):** walk grids fixed round town buildings. Kogane's house plots blocked 2-3 rows of empty grass above the low roofs (you were stopped on the road above houses 5 and 6); 49 such cells in Kogane and Hopewell are now walkable, and the town makers keep it that way (`tools/plot_walk_cells.py`). See IMPLEMENTATION_DECISIONS "Walk grids round town buildings". Also: the Grand Library's moving shelves, the Clockspire fountain and the bakery cake are sorted with people now (you pass behind them, and a shelf turns see-through while you're behind it). Behind roofs, treetops and the Clockspire tower a see-through copy of you shows (`scripts/overworld/player_ghost.gd`). Tests: `tests/walk_grid_test.py`, `tests/walk_grid_live.gd`.

**2026-12-20 (main):** smoother browser play. Fewer draw calls (shapes drawn together with `ShapeBatch`), roofs and
night lights drawn only where they show (`SparseSprite`), lighter rain and fewer needless redraws. Same look, checked
pixel for pixel by `tests/fast_draw_test.gd`. Measure with `tools/perf_bench.gd`. See IMPLEMENTATION_DECISIONS
"Smoother browser play". Options > Display > Graphics: Quality, Balanced (the old Low effects) or Performance
(draws at 640x360, fastest).

**2026-12-20 (main):** four moves per hero, like Pokemon. FIGHT moves and SPECIAL MOVES share four slots; a fifth asks
which to forget (or to give it up); forgotten moves come back at the Move Reminder (Center nurse, after healing).
Enemies and bosses know at most four. Old saves keep their default four. A catch with a full team goes to the PC box,
and ITEMS in battle opens the bag with pockets. See IMPLEMENTATION_DECISIONS "Four moves per hero". Test:
`tests/four_moves_test.gd`.

**2026-12-20 (branch `expansion`):** a hidden post-game boss, **the Creator**. Once every story boss has fallen, the
game console in your bedroom turns itself on; PRESS START to step into the Margin, a sketchbook page outside the drawn
world, and face the one who drew it: he copies your team exactly and plays it smarter, then steps in himself as a
red-eyed void form with your name (Final Draft, The End and UNDO). His 15 voice lines (and Valgrim's 10)
are spoken by voices designed in ElevenLabs (`tools/import_villain_voices.py`). See `docs/CREATOR_BOSS.md`. Test: `tests/creator_boss_test.gd`.

**2026-12-18, night (branch `expansion`):** Rooms not made with Gemini polished (`tools/room_decor.py`), door animations for every house and stepping in and out of rooms, battle game feel (hit-stop, ultimate shake, popping numbers, catch jingle), and Pokemon-style double battles (`scripts/battle/double_battle.gd`): the Plank-Eater and Tock Blots, the new Lamplighter Twins and the optional Warden Echoes boss. See `docs/CHAPTER3.md`.

**2026-12-18, latest (branch `expansion`):** Chapter 3 second pass: cutscenes (rail arrival, the frozen town, Dio, the Gear Hall, the town waking), random moments, the new Old Quarter (canal, hedge maze with hide-and-seek, Tinker's Yard over a fallen bridge), Tamsin's letter and Hob's secret side quests, a busier Clockspire. Polish: your house redrawn, Mrs. Hollis in the neighbor's house, the librarian moved, battle hit reactions (wind-up, knockback, sparks, rewind swirl) and STEP sparks. See `docs/CHAPTER3.md`.

**2026-12-18, later (branch `expansion`, not merged into main):** Chapter 3 is playable. After the Rift Warden, Kenta opens Kogane's north road to the North Rail (three broken spans: the Plank-Eater Blot, STEP across Hollow Gorge, a runaway cart), up to Clockspire, a clock town stuck at 4:17. Tamsin gives you the tower key, Dio Brando tests you at the door and joins, and the Clock Warden (winds up every 4th turn, rewinds every 5th) wakes the Time Stone. The town wakes up and Jun gives the Chapter 4 hook. New: the STEP field power and the boss rewind rule. See `docs/CHAPTER3.md`. Tests: `tests/chapter3_test.gd`, `tests/chapter3_balance.gd`.

**2026-12-18 (branch `expansion`, not merged into main):** Chapter 2 is playable. After the Pagoda, Tetsu reads Pell's kite letter and sends you along the new Windline Cable Trail to fix three towers (a gear-gulping ink blob, REVEAL on the windmill hatch, Kratos lifting the cable). Then the ropeway ride (a full animation) takes you up to Skystep Haven, a town on floating islands, and Pell opens the Skysteps, where the Rift Warden guards the Space Stone. The Fork's door now opens into the Kogane Gatehouse and out along the Kogane Approach. The Route 1 cave is blocked by a rockslide and the survey hut says it's locked. See `docs/CHAPTER2.md`. Tests: `tests/chapter2_test.gd`.

**2026-12-18 (branch `claude/story-stages`):** people now move and say new things as the story goes on (map `"stages"`, 147 new lines for 43 people, Hale visits the Route 1 pedestals). The world lore, the big world map and the Chapter 2 to 6 plan are in `docs/WORLD_AND_ROADMAP.md` and `docs/world_map.svg`. See `docs/STORY_STAGES.md`.

**Later the same day (branch `claude/feel`):** Jun's and Goku's walk-up scenes have one smooth camera move and no step judder. Jun fades out while walking away. The partner stays during scenes, steps aside, and shows mood bubbles. Ground effects (run dust, hop puff, rain splashes, grass bits), a look-ahead camera, and echo in the cave. See IMPLEMENTATION_DECISIONS "Scene walks and map feel". Test: `tests/field_feel_test.gd`.

**Then (branch `claude/ch1-feel`):** the opening and Hale's starter scene were filmed through. The first tip now matches your run setting. In Hale's lab, the chosen crystal goes dark. Doors sound like their kind and close behind you. A "Day N begins" note shows at midnight, and townsfolk show little mood bubbles. Your own sounds can now replace built-in ones: put them in `assets/sfx/gemini/` or `assets/ambience/gemini/`. The prompts are in `docs/GEMINI_SOUND_PROMPTS.txt`. See IMPLEMENTATION_DECISIONS "Chapter 1 small details". Kogane's houses are sharper, houses 1, 3 and 10 can be entered, and the white edges on cut-outs are gone. Pack 6 lanterns and cherry trees are in Kogane, the partner has its own bubbles, and pack 7's Stone burst opens battles. `docs/GEMINI_ASSET_PROMPTS_9.txt` asks for crisper Kogane houses. See IMPLEMENTATION_DECISIONS "Kogane houses, props and the summon burst".

**Then (branch `claude/kogane-sound`):** every Kogane house, the inn and the mill now use the sharp pack 9 pictures (homes 1 and 10 have their doors one step to the left, matching the new pictures). Your 49-file Gemini sound pack is in: levelled to the old sounds, trimmed to start on time, no clicks, seamless loops. A new test, `tests/white_edges_test.py`, now fails the check if any picture shows left-over white background (it found and fixed five props). See IMPLEMENTATION_DECISIONS "Sharper Kogane buildings and the owner's sound pack".
**Then (branch `claude/wild-heroes`):** a new Bamboo Grove east of Kogane (walk out of the east gate on the main street). The Shinobi heroes now live there in the wild: Naruto, Rock Lee, Sasuke, Kakashi (night only) and Itachi (rare). Built from your Gemini pack 7 grove pieces, with its own battle backdrop and Town Map pin; the Humandex lists 15 heroes. Remake the map with `python tools/make_bamboo_grove.py`. See IMPLEMENTATION_DECISIONS "The Bamboo Grove".
**Then (branch `claude/pagoda-trial`):** the Pagoda Trial. After the Ink Warden, the five-storey pagoda in Kogane opens: five guardian floors (Hulk, Boba Fett, Loki, Darth Vader, Itachi; they can't be caught) and Minato on the roof, who joins you when beaten. Once you start you climb until you win or fall; leaving, losing or reloading starts again at floor 1. Damage carries between floors, the keeper's tea heals once after floor 5, no saving inside. Kogane houses 1, 3 and 10 use your painted rooms, and the Inn, Dojo (two sparring students), Bathhouse (a free soak) and Shrine hall open. Everything comes from your Gemini pack 10; remake with `python tools/make_pagoda_and_kogane_rooms.py <unzipped pack folders>`, then `python tools/make_kogane_art.py`. Tests: `tests/pagoda_test.gd`, `tests/pagoda_live.gd`. See IMPLEMENTATION_DECISIONS "The Pagoda Trial and the Kogane rooms". Also: the Kogane Inn gives a free sleep until night or morning, a paper charm at the Pagoda door warns a team that looks too weak, and the Dojo students spar again once a day (G100 entry, G200 to the winner); see "Three Kogane extras" and `tests/kogane_extras_test.gd`.
- **Branch `claude/polish-2`** (from `chatgpt/batch-8`, with `chatgpt/batch-6` merged in): ChatGPT batches 6-8 plus
  Claude's field polish and batch 9. Faster walking (5 tiles a second) drawn smoothly between ticks, a small glass
  corner clock, doors that open onto the dark when you go in or out (`scripts/overworld/door_opening.gd`,
  `data/maps/door_frames.json`), natural window and lamp light at night, a dark cave with your own light
  (`scripts/overworld/cave_light.gd`, `data/maps/map_glows.json`), the carved Stone ring with Kratos always there,
  your lead hero following you (`scripts/overworld/partner_follower.gd`, `data/story/partner_lines.json`, OPTIONS →
  CONTROLS → Partner follows) and the Humandex "Found:" / "Seen near" lines. Decisions: "Field polish and batch 9".
  Checks: `tests/field_polish_test.gd`, `tests/partner_follower_test.gd`. Batches 6-9 are finished; ChatGPT has no
  batch left in `NEXT_SESSION_CHATGPT.txt`.

## Earlier status (2026-12-08)
- **Route 1 is done and on `main`.** Route 1, the Three-Way Fork, Kogane Crossing (with its clinic and tea stall),
  Sable Ink Cave (Ink Warden) and Windline Ridge are all playable. Goku's clearing spar, ledges, tall grass with
  wild Humanmons, trainers who spot you, and Pokémon-style level-ups are in. What changed, in plain words:
  `docs/ROUTE1_BRANCH_REVIEW.md`. Walkthrough: `docs/route1_playtest.md`, `docs/route1_destinations.md`.
- **All outdoor maps are drawn in code** (`tools/make_town.py`, `make_route1_art.py`, `make_fork_art.py`,
  `make_kogane_art.py`, `make_sable_art.py`, `make_windline_art.py`). Rooms are still Gemini pictures.
- **Also on `main`:** Comet Hollow, the west trail, save slots, the field journal, Training mode, the Shinobi and
  extra Arena fighters, four combat speeds, controller support.
- **Tests:** all 37 files in `tests/` pass. `ui_smoke.tscn` and `pose_repair_regressions.gd` need a window;
  `full_training_render.gd` takes over 5 minutes.
- **Six Stones chapter (branch `claude/six-stones`, 2026-12-09):** Kogane Crossing is now a big Japanese town
  (72x56). Money (G), Mart shops (buy, and sell at half price), a PC box offered by the nurse after healing,
  Spider-Man's trust battle on the Kogane shrine court (joins at Lv 10), Stones that wake when a Warden falls
  (the Ink Warden wakes Reality) and glow on the Route 1 pedestals, and Kratos at the pedestals (Lv 30, joins at
  Lv 20) once any Stone is awake. Rules: `docs/IMPLEMENTATION_DECISIONS.md` ("Chapter 1: Six Stones").
  Checks: `tests/six_stones_test.gd` (headless) and `tests/six_stones_live.gd` (real screens; windowed with
  `HUMANMON_TEST_ARTIFACTS=<folder>` it saves screenshots).
- **Rival and REVEAL (branch `claude/rival-reveal`, 2026-12-10):** Jun, the rival, battles you at the fork after
  Goku's spar (`scripts/story/rival_scenes.gd`; win or lose the story goes on). The Reality Stone's REVEAL melts
  five ink-fake walls with items behind them (`scripts/overworld/field_powers.gd`, maps' `"reveal_walls"`).
  Rules: `docs/IMPLEMENTATION_DECISIONS.md` ("Rival Jun and the REVEAL field power"). Check: `tests/rival_reveal_test.gd`.
  Same branch: people stay where a battle started, the Ink Warden's meeting and victory cutscenes
  (`scripts/story/warden_scenes.gd`), partner heroes joining on the map, Gemini emote bubbles, the Chapter 1 card,
  and building shadows (`scripts/overworld/building_depth.gd`). Check: `tests/cutscenes_test.gd`. Decisions:
  "Cutscene fixes, the Ink Warden scenes and town depth". Next prompts: `CHATGPT_PROMPT_4.txt`,
  `GEMINI_ASSET_PROMPTS_5.txt` (owner's copies in the project folder, not committed).
- **Check everything (2026-12-11):** double-click `Check-Everything.bat` (or `python tools/check_everything.py`,
  `--quick`, `--only <test>`) to run every test and write `check_report.txt`; a test also fails if the engine
  printed an error under it. `tests/every_scene_test.gd` plays the whole game: every map early and late in the
  story, every person, sign and exit, every Story, wild and Arena battle on the real screen, every menu and shop.
  Run it (and the full check) before every merge. Next steps: `docs/NEXT_STEPS_PLAN.md`.
- **Chapter 1 polish (2026-12-11, branch `claude/ch1-polish`):**
  - Story battles now open FireRed-style (`scripts/ui/battle_intro.gd`): the trainer stands on the field, then the
    player raises the gauntlet and the hero steps out of its Stone's light.
  - ULTIMATE moves show a Stone-coloured burst behind the fighters.
  - The SUMMARY page uses the Gemini frame.
  - Wild heroes can be shy, proud or sleepy, or only appear at night or in the rain (`scripts/game/wild_rules.gd`,
    `tests/wild_moods_test.gd`), and more of them are out at once.
  - Details: IMPLEMENTATION_DECISIONS "Chapter 1 polish". Prompts sent: `CHATGPT_PROMPT_6.txt`,
    `GEMINI_ASSET_PROMPTS_7.txt`.
- **Town rebuild (2026-12-11, branch `claude/town-rebuild`):** every Hopewell and Kogane building is now a Gemini
  pack 5 picture, with name signs, doors moved to the drawn doors, night window lights and chimney smoke. Re-cut the
  pictures with `python tools/use_gemini_pack_5.py <pack folder>`, then re-run `tools/make_town.py` and
  `tools/make_kogane_art.py`. Details: IMPLEMENTATION_DECISIONS "Town rebuild".
- **Still open:** the catch bonus for awake Stones (waits for the battle rework), Wardens for the other five
  Stones, opening the washed-out road north of Kogane, and the Windline ropeway.

The sections below are the older history (2026-12-01 onward).

## Earlier notes (2026-12-01, simple version)

## Owner decisions (2026-12-01, after trying the first version)
The first version was too complex, so it was rebuilt Pokémon-style:
- **1 vs 1** battles (FireRed-style screen).
- **Uses per move** (like PP) instead of Energy.
- **Extras hidden for now:** Gauntlet Charge/Powers, passives and statuses. Add them back one at a time later.

The old 2v2 version is kept in `old_2v2_prototype/`. Godot ignores that folder.

## What works now
- **Arena:** pick a team (#1 fights first) and one of 5 fights: First Fight, Two Blots, Three Blots, Big Blot, and BOSS: Ink Warden.
- **Each turn, pick one of 6 buttons (M2, done):**
  - FIGHT: the moves this Humanmon knows at its level (2 at first, up to 4), each showing its uses left.
  - GUARD (M3, a small menu):
    - BLOCK: half damage this turn. Not two turns in a row.
    - DODGE (level 8): no damage at all, but only if you are faster (more SPD) than the enemy. Then 3 turns of rest.
    - COUNTER (level 15): take the full hit, then hit back with half of it (rounded up). Not if you're knocked out. Shares the "not two turns in a row" rule with Block.
    - Locked buttons say why: "DODGE  Lv8", "BLOCK  rest", "DODGE  too slow".
  - SPECIAL → TRANSFORM:
    - Costs 20% of max HP, and you need more HP than that.
    - Attacks do ×1.5 for the rest of the battle. Once per battle; the fighter stays transformed after switching out.
    - It happens before the enemy attacks and uses your turn.
    - The sprite flashes and swaps to the transform sheet: Iron Man becomes War Machine Armor, Spider-Man becomes Symbiote Suit. Others get a gold-bordered box.
    - Each of the six has a form name in `humanmons.json` (`transform_name`).
    - In the Test Arena the top-right switch turns Transform ON or LOCKED. It is the save's `transform_unlocked` story flag (on in a new save until the story exists). With no options, `BattleEngine.create_battle` keeps it locked.
  - TEAM: switch (this uses your turn).
  - ITEMS: the arena bag comes from `data/items/items.json` (`test_bag`): Small Potion ×3 (+30), Big Potion ×1 (+80), Ether ×2 (refills one move of the fighter out now), Revive Shard ×1 (knocked-out member back at 50%). Using an item takes your turn and happens first.
  - YIELD (was GIVE UP).
- **The FIGHT menu** shows each move's Stone, uses left and power. It does **not** say whether a move is super effective (owner rule from ideas.txt); you find out after the hit.
- **Messages** appear one at a time ("Iron Man used Laser!", "It's super effective!", "Smudge Blot took 105 damage."). Press Z or Enter to continue.
- **Stones:** ×2 / ×½ like Pokémon types, plus ×1.5 when a move matches its user's Stone. Plain moves always do normal damage.
- **Turn order:** switch, then Guard, then the faster fighter attacks first (on a tie, yours goes first).
- **After a knock-out:** the next enemy comes out, or you pick your next Humanmon.
- **Boss:** it "gathers power", and the game tells you to GUARD before its big attack.
- **No luck in fighting:** the same choices always give the same result. The only dice roll in the game is catching a wild Humanmon (below).
- **Sprites (M1, done):** Iron Man and Spider-Man use the owner's sheets from `models/`.
  - **idle** loops all the time.
  - **attack** plays when they use a move; the enemy's HP drains at the beam's frame, like FireRed.
  - **hurt** plays when they're hit.
  - **defeat** plays on a knock-out.
  - Everyone else is still a coloured box. See `docs/ART_HANDOFF.md`.
- **Sounds (M1, done):** original 8-bit sound effects, made by `tools/make_sfx.py`, for:
  - menus (move, select, back);
  - attack, three hit strengths, guard, faint;
  - send-out, boss charge, win and lose.
  - The start screen has a **Sound: ON/OFF** button.
- **Levels and saving (M3, done):**
  - Every Humanmon has a level from 1 to 50, shown as "Lv" in the arena and in the battle boxes.
  - Win a battle and your team gets XP, Pokémon style (since 2026-12-09): 100 × each enemy's level ÷ 7, ×1.5 against a trainer, ×3 for a boss. Humanmons that fought get all of it; the rest of the team gets half. Going from level L to L+1 needs 3L² + 3L + 1 XP.
  - Stats use Pokémon formulas (the JSON numbers are base stats): HP = base × L ÷ 50 + L + 10; ATK, DEF and SPD = 14 × base × L ÷ 100 + 5. Damage = ((2L÷5 + 2) × power × ATK ÷ DEF) ÷ 50 + 2, then crit ×1.5 (1 in 24), a random 85–100% roll, same-Stone ×1.5, type ×2 / ×0.5. See "Battle rules v2" in `docs/IMPLEMENTATION_DECISIONS.md`.
  - Moves unlock by level (`move_levels` in `humanmons.json`): 2 moves at level 1, the off-Stone move at 5, the big move at 12.
  - After a win the game says "Your team got 30 XP!", "Iron Man grew to level 2!", "Iron Man learned Missiles!", with a level-up jingle.
  - In the Test Arena, enemies are your team's average level.
  - Progress saves by itself to `%APPDATA%\Godot\app_userdata\HUMANMON\humanmon_save.json` (levels, XP, story flags, sound and motion settings). A broken save is renamed `.bad` and a new one starts, with a warning on the start screen.
  - Arena **Reset levels** button (press twice) starts everyone again at level 1.
  - Rules live in `scripts/battle/progression.gd`; the file code is `scripts/game/save_game.gd`. Tests use their own save files, never yours.
- **Story Mode (M4, done):** see the section below.
- **Story Mode extras (M5, done):** see "Building insides, healing, music and the title screen" below.
- **Tests:** 579 rule checks and 122 UI checks pass. Screenshots are in `docs/screenshots/`: `06a_attack_hit.png` shows an attack, `13`–`15` show Special, Transform and Items, `07a_level_up.png` a level-up, `16_guard_menu.png` the Guard menu, and `story_01`–`story_18` walk through Story Mode (`story_11b` is inside the lab, `story_15b` the Center nurse), and `12b_options.png` shows the Options box.

## Story Mode and Hopewell Town (M4, 2026-12-01)
- **2x detail:** the game now draws at **640×360** (it was 320×180). Town tiles are **32×32** (FireRed uses 16×16) and people are 32×48, so there's twice FireRed's detail. It still scales cleanly to 1280×720, 1920×1080 and 1440p.
  - The old screens (start screen, arena, battle) were laid out at 320×180. They sit inside `main.ui_root`, which is drawn at 2x, so they look the same as before. New screens use the full 640×360 (`main._set_screen(c, true)`).
  - The default font uses MSDF (`project.godot`), so text stays sharp.
- **Start screen:** "Story Mode" (or "Continue Story" / "New Story" once a story exists) comes first. New Story asks before erasing.
- **Opening cutscene** (`scripts/story/story_intro.gd`). Esc skips it.
  1. Name entry (default "Max", up to 10 letters).
  2. Title cards, then Hopewell at night with twinkling stars.
  3. The boy at his bedroom window wishes superheroes were real.
  4. A shooting star crosses the window and splits into six coloured lights (one per Stone). They fly into his hand.
  5. A white flash, then "The next morning...".
  6. The gauntlet close-up: the six stones light up one by one.
  7. Mom calls him outside.
- **Hopewell Town** (60×46 tiles, `data/maps/hopewell_town.json`, art from `tools/make_town.py`).
  - 12 buildings: your house, the Riveras' house, Professor Hale's Lab, two more houses, the Humanmon Center, Hopewell Mart, Panel & Page Comics, Sunny Side Cafe, the school, the town hall and the library.
  - Also a plaza with a fountain, a duck pond, a beach with a dock, the sea, and the North Meadow with tall grass behind a fence.
  - Buildings can't be entered yet: walking into a door shows a short message.
- **Walking:** arrows/WASD walk tile by tile. A tap walks straight away in that direction, even if you were facing another way (owner asked for no "turn first" tap). Hold X or Shift to run, Z talks or reads signs, and Esc opens the menu.
  - The camera follows you and stops at the map edges.
  - Tall grass covers your legs. Flowers sway and the water sparkles.
- **People:** 13 townsfolk, each with their own lines (all text in `data/story/hopewell_dialogue.json`). Some stand still, some look around, and the jogger runs laps of the plaza. What people say changes after you get your partner.
- **Story so far:**
  1. Mom sends you to Professor Hale.
  2. Hale explains the stones and offers Iron Man (Mind), Captain America (Soul) or Thor (Power) on three cards.
  3. Your partner joins at level 5 with 3 Small Potions.
  4. Ranger Kim, who blocks the meadow gate, steps aside.
- **Blots:** 6 ink Blots wander the meadow's tall grass (levels 2–5). Walk into one, or let one bump into you, and you get a "!", a flash, and a battle.
  - Story battles use the story team's own levels and bag (items used are gone). Win and that Blot stays away until you go back to the title screen. Lose and you wake up at home.
  - XP goes to the story team. Arena levels are separate.
- **Menu (Esc):** TEAM (level, HP, XP, moves), BAG, SAVE (it also saves by itself), TITLE.
- **Code:**
  - `scripts/overworld/overworld_screen.gd`: the town screen.
  - `actor.gd`: one person or Blot on the grid.
  - `town_map.gd`: map data, blocked tiles and pathfinding.
  - `story_text.gd`: dialogue with flags.
  - `scripts/game/story.gd`: the story part of the save.
  - `scripts/ui/dialogue_box.gd`: the FireRed-style text box.
- **Art and sounds (all original, drawn or generated by code):**
  - `tools/make_people.py` draws the people and the Blot.
  - `tools/make_town.py` draws the town.
  - `tools/make_cutscene.py` draws the cutscene pictures.
  - `tools/make_sfx.py` adds the bump, encounter, star and flash sounds.

## Building insides, healing, music and the title screen (M5, 2026-12-01)
- **Four buildings you can walk into:** your house, Professor Hale's lab, the Humanmon Center and Hopewell Mart. Walk up into the door to go in; walk down onto the red doormat to leave. The screen fades and a door sound plays.
  - Rooms are drawn by `tools/make_interiors.py` (furniture, bookshelves, a TV, a kitchen, the Stone models, a healing machine, shop shelves). Map files: `data/maps/house_1f.json`, `lab.json`, `center.json`, `mart.json`.
  - Small rooms sit in the middle of the screen on black, like FireRed.
  - The other 8 buildings are still locked.
- **Professor Hale and the clerk moved indoors.** Hale waits in his lab (the starter choice happens there). New people: Lab Aide Remy, Nurse Hana, Grandpa Ike (resting at the Center) and Shopper Dee. 12 new signs (TV, kitchen, bookshelves, whiteboard, healing machine and more).
- **Talking across counters:** stand in front of the counter and press Z to talk to the nurse or the clerk behind it.
- **HP now carries over** from battle to battle. TEAM in the Esc menu shows "HP 21/33".
  - **Healing:** the Center nurse asks "Shall I restore your Humanmon?" and heals with a little flash. Mom also lets your team rest when you talk to her. Losing a battle sends you home with full HP.
- **The clerk's gift:** the first time you talk to Clerk Sam, you get 2 Small Potions (the shop itself comes later).
- **Music (original, made by `tools/make_music.py`):** a title fanfare, a town theme and a battle theme. They loop. Turn music off in Options.
- **Title screen:** a night sky over Hopewell with the six Stone lights falling and a gold HUMANMON logo (`tools/make_title.py`). Sound, Music and Reduced motion moved into an **Options** box (Esc closes it).
- **Blot battle art:** the four ink enemies (Smudge, Scrawl, Bulk, Ink Warden) now have animated battle sheets from `tools/make_battle_sprites.py`: idle squish, a lunge with an ink splash, a hurt flash, and a melt when beaten.

## Living town, menus and the owner's models and music (M5.5, 2026-12-01)
- **The owner's ChatGPT/Gemini models are in the battles.** `tools/import_model_sheets.py` exports every sheet from the sprite-studio pages in `models/` (headless Chrome, `tools/export_model_sheets.mjs`). The detailed models are 768×512 sheets (128×128 frames); `fighter_sprite.gd` plays both sizes. New heroes: **Batman, Black Widow and Deadpool** (9 in all; `ContentDB.ROSTER`), each with a transformation sheet.
- **Town art fixes (`tools/make_town.py`):** trees no longer clip into roofs, streets, lamps or signs. Houses have porch lights, drainpipes, curtains and roof shading. New props include hydrants, flower pots, bikes, stumps, crosswalks, manholes and stepping stones. The script also draws a **night light map** (`hopewell_lights.png`: lit windows, porch lights, lamp pools) and lists the chimney tops.
- **Clock, day/night and weather (`scripts/game/world_time.gd`, `scripts/overworld/atmosphere.gd`):**
  - A day lasts 24 real minutes (or follows the PC clock, or stays daytime: OPTIONS → Clock), with a warm dusk and a dark-blue night.
  - At night the lamps and windows glow and fireflies come out over the meadow. Chimneys smoke, and cloud shadows drift by in the day.
  - Weather changes every 6 game hours (clear, cloudy, rain, storm with lightning and thunder). The first day is always clear.
  - Saved as `story["clock"]` and `story["day"]`.
- **Sound that follows the world:** birds by day, crickets at night, wind when cloudy, rain on the roof, and waves louder near the beach (`assets/ambience/`). The music switches between town, night and rain, with one `indoors` song for every building. Footsteps match the ground.
- **Menus:**
  - New Esc menu (`pause_menu.gd`): a player card (name, day, time, weather), plus TEAM cards with the animated hero, HP/XP bars and moves, BAG with descriptions, SAVE, OPTIONS and TITLE.
  - New OPTIONS screen (`settings_screen.gd`): music, sound and world-sound volumes, text speed, clock mode, weather, on-screen clock, reduced motion, fullscreen (F11).
  - A small corner HUD (`overworld_hud.gd`) shows the time, weather and partner HP.
  - Everything works with the mouse too.
- **Dialogue:** a left or right click (or Space) always finishes or skips a line, even over the town or cutscene. Choices can be clicked. Letters make a soft blip.
- **Owner music (Google Flow, `.mp3` in `assets/music/`):** title, menu, town, indoors, battle, cutscene night and morning. An `.mp3` always wins over the built-in `.wav` of the same name. Prompts are in `docs/MUSIC_PROMPTS_GOOGLE_FLOW.md`.
- **Owner sound pack:** `gba_rpg_sfx_pack_38.zip` was extracted to `assets/sfx/gba/`, and `main.gd` → `SFX_PACK` maps game sounds onto it. The owner made it.
- **Astra (sound helper):** prompts are `docs/ASTRA_PROMPT.md` and `docs/ASTRA_PROMPT_2.md`. Its results are listed in `docs/ASTRA_REPORT.md` (ambience, jingles, extra sfx, boss/route/rain music).
- **Checks:** `tests/atmosphere_preview.tscn` saves town screenshots at 8 times and weathers to `tools/preview/atmo_*.png`. The UI smoke test only passes the "back to idle" check when run windowed (headless runs frames too fast).

## Wild Humanmons and the Infinity Stones (2026-12-01)
- **Face-to-face battles:** the enemy stands on the right and your Humanmon on the left, on the same ground line, facing each other. Both stat cards sit at the top (yours left, the enemy's right) (smaller since 2026-12-01; no VS badge; "WILD" shows on the enemy card). The bottom box is smaller and the fighters bigger. Attacks lunge sideways.
- **Battle look setting (OPTIONS → Battle look):** Gold (default) or **Neon Ring**: dark glass panels, glowing Stone-coloured platforms, and the six commands on a ring between the fighters (FIGHT on top; Left/Right cross sides, Up/Down move along a side). Code: `_show_ring`, `_draw_ring`, `_draw_button_neon` in `battle_screen.gd`. **Owner wants changes to the ring next session.**
- **Astra round 3 is wired in:** battle backgrounds per fight (`main.ARENA_BACKGROUNDS`; story = meadow / meadow at night), new face tags in `hopewell_dialogue.json`, item and Stone icons (`GauntletUI.icon_texture`), sounds (gauntlet open, pocket switch, stone socket/swap, title star/start, confirm box, crit flash, XP full, Spider-Man voice in battle).
- **Town art fixes:** swaying flower tiles are no longer drawn over houses or trees (`make_town.py` skips tiles covered by objects), the town hall tower meets its dome, and a doubled tree by the lab was removed.
- **Wild Humanmons in the grass** (`data/story/wild_humanmons.json`, `overworld_screen.gd`):
  - In the North Meadow's tall grass, up to 2 at a time appear (fade in with a hop), wander inside the grass, and leave after 70–120 seconds. A new one can show up every 10–22 seconds, never closer than 5 tiles to you.
  - Who appears is weighted: Spider-Man most often, then Black Widow, Flash, Edward, Batman, Deadpool; Iron Man, Cap and Thor are rare. Anyone already in your team never appears. Levels 3–6.
  - You can see them (glowing ring in their Stone's colour, sparkles). Walk into one or press Z facing it to battle. The first time one is near, the game explains this.
  - They're remembered while you stay in Story Mode (`session["wild"]`), including inside buildings.
- **Catching** (`BattleEngine.catch_chance` / `_try_catch`):
  - The starter comes with all six Infinity Stones (`"stones"` flag; older saves with a partner get them too). Professor Hale explains them after you pick your partner. They show in the Esc menu → BAG → STONES pocket.
  - In a wild battle, ITEMS → **Infinity Stones** opens a 3×2 grid. Each Stone says which Humanmons it's best on and gives rough odds (Very good / Good / Fair / Low / Very low) — no exact numbers.
  - Throwing a Stone uses your turn and happens before the wild one attacks. Each Stone can be used **once per battle** (it recharges after).
  - Chance = 20% × HP factor × Stone factor × level factor, kept between 5% and 95%.
    - HP factor: 1 at full HP, up to 3 when almost knocked out (FireRed formula).
    - Stone factor: same Stone as the Humanmon ×2; a Stone that beats it ×1.4; a Stone it beats ×0.6; others ×1.
    - Level factor: −6% for each level it's above your Humanmon, +4% for each level below (between ×0.5 and ×1.3).
    - Same level: full HP 40% / 28% / 20% / 12% (same / strong / neutral / weak Stone); half HP 80% / 56% / 40% / 24%.
  - Animation: the gauntlet raises, the Stone flies over, pulls the Humanmon in with a burst, shakes 0–3 times, then either "Gotcha!" with sparkles and a jingle, or a burst as it breaks free. The Humanmon says a line when it appears, escapes or is caught (`lines` in the JSON).
  - A caught Humanmon joins your team at its level with the HP it had left (max 6 in the team). Win the battle instead and it's gone from the grass; run and it stays; lose and you're sent home.
  - The roll is seeded (`seed` option + turn + Stone), so tests can repeat it. `main.wild_seed` fixes the seed for tests; `main.wild_spawns = false` stops spawns in the scripted smoke test.

## Gemini rooms, faces, gauntlet and smooth walking (2026-12-02)
- **7 new rooms** from the owner's Gemini pictures (`tools/make_gemini_rooms.py <unzipped pack folders>`): Sunny Side Cafe,
  Panel & Page Comics, Library, Hopewell School, Town Hall, the Riveras' house (doors in town) and Your Room (walk up the
  stairs in your house). The grids that came with the pack were wrong, so each walk grid is drawn by hand in the tool.
  Rooms are one picture (no "above" layer; `overworld_screen.gd` skips it when a map has none). The library and hall are
  a little taller than the screen and scroll.
- **People moved inside:** Toby (comics), Maya (school), Ms. Reed (library), Mayor Hart (Town Hall). New: Rosa the
  barista (cafe), Vic (comics). Every room has things to read (signs in `hopewell_dialogue.json`).
- **Gemini faces and bodies** (`tools/use_gemini_art.py`): faces for Hale, Mom, the player, Nurse, Clerk, Ranger, Mayor,
  Mrs. Bell, plus Route 1 faces (hiker, bug_kid, twins, old_lady) for later. Astra's faces for those people, including
  their mood faces, are in `assets/portraits/_astra_backup/` (has `.gdignore`); a missing mood now falls back to the
  Gemini face. Only Hale uses Gemini's body (owner preferred the earlier bodies for everyone else). The player keeps the Astra body
  (Gemini's walking Max swaps the gauntlet between hands).
- **Gauntlet picture** in the Esc menu (`GauntletUI.gauntlet`, pre-shrunk sizes in `assets/ui/gauntlet/`); the Stones sit
  in its six holes (`HAND_SOCKETS`). The old drawn hand stays as a fallback.
- **Neon Ring** battles use `neon_arena_background.png`. Route 1 / forest / beach / ink cave backgrounds are copied for later.
- **Walking:** FireRed timing (16 frames per tile, 8 running). The player's walk is moved every frame
  (`Actor.begin_step` / `advance`, `OverworldScreen._advance_player`): when a tile is reached and a key is still held,
  the next tile starts in the same frame, so there's no pause; positions are whole pixels. NPCs still use tweens.
- **Lab** now uses the Gemini picture too (16x12): Hale stands behind the round Stones table (a two-deep counter, you
  talk to him across it), Remy by the bench. `make_interiors.py` only makes your house now.
- Cafe: Rosa is talked to across the end of the counter (counter tiles (10,4), (11,4)) or from below.
- Text boxes: a Label must get `autowrap_mode` before its `text`, or it stretches to one line (fixed in `GoldDialog.label`).
- **Center and Mart** now use the Gemini pictures too (`make_gemini_rooms.py`; `make_interiors.py` only makes the house
  now). You talk to the nurse across the pink counter; the Mart counter is two tiles deep, so `_interact` looks
  up to two counter tiles across.
- **Cutscene gauntlet** (`tools/use_gemini_art.py` -> `assets/story/gauntlet.png`, `assets/story/stones/<id>.png`,
  `cutscene.json` sockets): Gemini's gauntlet 1:1 on a new dithered glow backdrop, Gemini gems sized to each hole. In
  `story_intro.gd` the hand rises in, each Stone ignites (ring + glow + sparkles), then all six blaze with a flash.
- **Gemini watermark** (the small star near the bottom-right): removed from every Gemini picture by
  `tools/gemini_watermark.py` (`gemini_open()`, used by both Gemini tools). It reverses the 30% white blend; the
  `CONFIRMED` table covers spots on busy furniture. Owner rule: always remove it.
- **White fringes on cut-out Gemini art** (faces, Esc-menu gauntlet, cutscene gauntlet): `_clean_edges()` in
  `tools/use_gemini_art.py` removes pale grey pixels outside the dark outline and loose specks. Only use it on
  Gemini cut-outs; on Astra's faces it would eat real white shirts. Gemini also cut out Hale's white lab coat,
  so `_fill_coat()` paints it back in.
- Art direction and game-feel plan: `docs/ART_STYLE.md`.
- What else is in the packs, and the next Gemini prompt (maps): `docs/GEMINI_PROMPT_MAPS.md`.
- **Gemini now continues the work on its own branch:** `GEMINI.md` → `docs/GEMINI_HANDOFF.md`. Claude reviews the branch before merging.

## Plan and docs (2026-12-01)
- **Revised plan:** `docs/PLAN_V2.md` (ideas.txt: 6-button menu, Transform, levels, milestones M1–M6). It overrides `Humanmon-Game-Plan.md` where they differ.
- **Characters:** `docs/CHARACTER_LIST.md`. **Prompts for Gemini/ChatGPT:** `docs/AI_PROMPTS.md`.
- **Research:** `docs/RESEARCH_FIRERED_AND_REPOS.md` (FireRed facts, asset list, how each reference repo helps).
- **Art format:** `models/` holds the owner's sprite studio files. Each sheet is 384×256 (6×4 frames of 64×64): idle, attack, hurt, defeat; pivot (0.5, 0.94); faces right. Spider-Man and Iron Man are done.
- **GitHub:** https://github.com/adityajain13231324-code/humanmon (public). The pictures in `aj folder (storing stuff)/` stay local through `.gitignore`; `ideas.txt` is shared.
- Outdated (2v2 era): `docs/IMPLEMENTATION_DECISIONS.md`, `docs/TEST_REPORT.md`, `docs/ART_HANDOFF.md`. Each has a banner.

## Old next steps (2026-12-02; the town, UI and Route 1 items are done)
1. ~~House detail pass~~ done. Outside: trees keep a 14px gap from building sides (no canopies tucked behind roofs); the lamp that stood inside the cafe's umbrella table moved; the town hall tower sits lower so its dome stays off Main Street. New details: dormer windows, ridge caps, roof vents and AC units, window lintels, stone foundations, potted plants by front doors, more windows (Greens', Parks', library, Center, Mart, comics), a cafe chimney. Inside: a bookshelf, floor lamp and coat rack at home; lab benches, a water cooler, crates and a rug in the lab; magazine tables and a poster in the Center; a drinks fridge, baskets, another shelf, a rug and a poster in the Mart. The corner clock shows a moon and says "Clear" at night. Check sheets: `tools/preview/houses_0..2.png` and `interiors.png`.
2. ~~Professional UI pass~~ done. Every screen is now drawn at the full 640×360 in one gold "gauntlet" style, using the shared kit `scripts/ui/gauntlet_ui.gd` (plates, gems, sockets, bars and the gauntlet hand).
   - **Esc menu** (`pause_menu.gd`): a big gauntlet showing the team's stones and a gliding menu cursor.
     - GAUNTLET page: the six sockets hold the team. Arrows move between them; Z, then Z on another socket, swaps two members. The detail card shows an animated sprite, HP/XP bars, stats and moves, including locked moves.
     - BAG page: MEDICINE and KEY ITEMS pockets. Potions can be used on a team member from here.
   - **Battle** (`battle_screen.gd`): Astra's painted background, and stat cards with an HP bar that drains with a trailing ghost bar. Also new:
     - typewriter text and damage/heal numbers
     - screen shake and a white flash on super-effective hits
     - an intro slide, six coloured command gems, the "YOUR GAUNTLET" team panel
     - a drawn Stone chart and battle log
     - sounds for each move and each Stone
   - **Title** (`title_menu.gd`): a gold menu with a gliding highlight, rising sparkles and shooting stars.
   - **Test Arena** (`arena_screen.gd`): the roster, the team order shown as gauntlet stones, an animated preview of the Humanmon under the cursor, and fight cards.
   - **Help page and YES/NO box** (`gold_dialog.gd`): the same style.
   - **Dialogue box**: shows Astra's portraits in a gold frame and plays each person's voice clip.
     - A line can start with a face tag like `[worried] `, which uses `<id>_worried.png`.
     - Tags in use so far: `hale_worried`, `mom_amused`, `player_startled`.
   - **Layering:** full-size screens sit under `ui_root`, so the old 2x overlays still draw on top.
   - **Mouse:** the cursor follows real mouse movement only, so a pointer resting on the screen doesn't steal the keyboard cursor.
   - **Next Astra round:** `docs/ASTRA_PROMPT_3.md` asks for battle backgrounds, more faces, menu sounds and icons.
3. Cutscene upgrade: parallax layers, camera moves, particles and depth in `story_intro.gd` and `make_cutscene.py`.
4. Then Route 1 north of the meadow, then Spider-Man's trust battle.
- A real shop in the Mart (buy potions), your upstairs bedroom, and the Center PC.
- Insides for the other buildings if the owner wants them (cafe, comics shop, library, school).
- The owner may swap the generated town, people and cutscene art for Gemini/ChatGPT art later: same sizes, same file names.

## M4 notes
- HP now carries over (M5). Heal at the Humanmon Center or by talking to Mom.
- Transform is off in Story Mode until the story unlocks it.
- The town name, Professor Hale and the other names are placeholders the owner can rename in the JSON files.

## M3 notes
- The old plan said moves unlock at "5, 12 and 20", but each Humanmon has only 4 moves (2 at the start), so level 20 has nothing to unlock yet. It's free for a 5th move or a Gauntlet power later.
- Free mode: when `create_battle` gets no `"levels"`, everyone is level 1 with all moves and all guard styles. The rules tests use this; the game always passes levels.
- Balance is still a placeholder: levels were not tuned against the boss.

## Notes
- Balance is a placeholder. Example: the boss knocks out Iron Man in 2 turns, because Soul beats Mind.
- No Windows .exe: Godot's export templates aren't installed.
- Chapter 3 third pass: 14 new heroes (see docs/CHAPTER3.md, "New heroes and staged attacks") and staged attacks for every move without an authored clip.
- Dec 21 2026 (fix/wild): new heroes roam every grass area (more up north), more wild heroes out, full-team catches to the PC quietly, browser songs stream. Next web playtest: confirm battle music in the browser (console shows "music: ...").


## Dec 21 2026: story fixes (branch fix/story)
Jun walks off after his scenes and stays gone; Clock Room scene keeps you on screen; Clock Warden Lv 29; a Rift-opens
cutscene after the Rift Warden; tighter Chapter 2 and 3 dialogue. Details in docs/IMPLEMENTATION_DECISIONS.md.

## Dec 27 2026: Chapter 5 (Iron and Sparks)
Scrap Canyon, Ironmouth, the Dead Foundry and the Iron Warden; Hulk joins; SMASH. Details in docs/CHAPTER5.md and
docs/IMPLEMENTATION_DECISIONS.md.

## Dec 27 2026: Chapter 6 (The Echo Archive)
Ms. Reed's book comes home, the library stairs open onto the Echo Archive (five wings, one power each), Jun's crystal
speaks, the Echo Warden, the Mind Stone and ECHO. All six Stones are awake; the finale is next. Details in
docs/CHAPTER6.md.

## Dec 27 2026: Chapters 5 and 6 polish

Chapter cards for Chapters 2 to 6 (ElevenLabs pictures in the style of Chapter 1's), Warden wake-up scenes in the
Crucible and the Silent Stacks, the Iron and Echo Wardens' name splashes, the six Stones ring after the Echo Warden,
Ms. Reed's storybook, golden ECHO memories, covered places (no sky in the Foundry or the Archive; embers and drifting
pages), real footsteps, six songs and four place sounds (ElevenLabs), and a busier Ironmouth. Tests: the feel checks in
`tests/chapter6_test.gd`; pictures for a person to look at: `xvfb-run -a godot --path . --rendering-driver opengl3 -s
tests/feel_preview.gd`. Still the owner's: the Gemini battle art for the two Wardens, Optimus, Sherlock, Doctor Fate and
the Chapter 5 and 6 people (plan doc G50 to G68), and the Chapter 4 heroes G30 to G38.
