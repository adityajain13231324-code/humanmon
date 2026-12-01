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
- **Tests:** 329 rule checks and 66 UI checks pass. Screenshots are in `docs/screenshots/`: `06a_attack_hit.png` shows an attack, and `13`–`15` show Special, Transform and Items, `07a_level_up.png` a level-up and `16_guard_menu.png` the Guard menu.

## Plan and docs (2026-12-01)
- **Revised plan:** `docs/PLAN_V2.md` (ideas.txt: 6-button menu, Transform, levels, milestones M1–M6). It overrides `Humanmon-Game-Plan.md` where they differ.
- **Characters:** `docs/CHARACTER_LIST.md`. **Prompts for Gemini/ChatGPT:** `docs/AI_PROMPTS.md`.
- **Research:** `docs/RESEARCH_FIRERED_AND_REPOS.md` (FireRed facts, asset list, how each reference repo helps).
- **Art format:** `models/` holds the owner's sprite studio files. Each sheet is 384×256 (6×4 frames of 64×64): idle, attack, hurt, defeat; pivot (0.5, 0.94); faces right. Spider-Man and Iron Man are done.
- **GitHub:** https://github.com/adityajain13231324-code/humanmon (public). The pictures in `aj folder (storing stuff)/` stay local through `.gitignore`; `ideas.txt` is shared.
- Outdated (2v2 era): `docs/IMPLEMENTATION_DECISIONS.md`, `docs/TEST_REPORT.md`, `docs/ART_HANDOFF.md`. Each has a banner.

## Next milestone: M4, overworld foundation
Walk on a 16×16 tile grid in a placeholder town, talk to NPCs, walk into a Blot to start a battle and come back to the map afterwards. See `docs/PLAN_V2.md`.

## M3 notes
- The old plan said moves unlock at "5, 12 and 20", but each Humanmon has only 4 moves (2 at the start), so level 20 has nothing to unlock yet. It's free for a 5th move or a Gauntlet power later.
- Free mode: when `create_battle` gets no `"levels"`, everyone is level 1 with all moves and all guard styles. The rules tests use this; the game always passes levels.
- Balance is still a placeholder: levels were not tuned against the boss.

## Notes
- Balance is a placeholder. Example: the boss knocks out Iron Man in 2 turns, because Soul beats Mind.
- No Windows .exe: Godot's export templates aren't installed.
