# HANDOFF — where HUMANMON stands (2026-12-01, simple version)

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
- **No luck:** the same choices always give the same result.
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
  - Win a battle and the **whole team** gets XP: 10 × each enemy's level (bosses ×3). Going from level L to L+1 needs 20 × L XP.
  - Each level adds 10% of the level-1 HP, ATK and SPD (DEF stays the same). Level 1 = the numbers in the JSON.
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
- **Walking (FireRed-style):** arrows/WASD walk tile by tile (a quick tap just turns you), hold X or Shift to run, Z talks or reads signs, and Esc opens the menu.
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

## Plan and docs (2026-12-01)
- **Revised plan:** `docs/PLAN_V2.md` (ideas.txt: 6-button menu, Transform, levels, milestones M1–M6). It overrides `Humanmon-Game-Plan.md` where they differ.
- **Characters:** `docs/CHARACTER_LIST.md`. **Prompts for Gemini/ChatGPT:** `docs/AI_PROMPTS.md`.
- **Research:** `docs/RESEARCH_FIRERED_AND_REPOS.md` (FireRed facts, asset list, how each reference repo helps).
- **Art format:** `models/` holds the owner's sprite studio files. Each sheet is 384×256 (6×4 frames of 64×64): idle, attack, hurt, defeat; pivot (0.5, 0.94); faces right. Spider-Man and Iron Man are done.
- **GitHub:** https://github.com/adityajain13231324-code/humanmon (public). The pictures in `aj folder (storing stuff)/` stay local through `.gitignore`; `ideas.txt` is shared.
- Outdated (2v2 era): `docs/IMPLEMENTATION_DECISIONS.md`, `docs/TEST_REPORT.md`, `docs/ART_HANDOFF.md`. Each has a banner.

## Next steps (M6)
- Route 1 north of the meadow, then Spider-Man's trust battle.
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
