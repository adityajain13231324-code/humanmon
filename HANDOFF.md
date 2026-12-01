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
  - FIGHT: 4 short-named moves, each showing its uses left.
  - GUARD: half damage this turn, not two turns in a row. Pressing it blocks straight away; it becomes a small menu once Dodge and Counter exist.
  - SPECIAL → TRANSFORM:
    - Costs 20% of max HP, and you need more HP than that.
    - Attacks do ×1.5 for the rest of the battle. Once per battle; the fighter stays transformed after switching out.
    - It happens before the enemy attacks and uses your turn.
    - The sprite flashes and swaps to the transform sheet: Iron Man becomes War Machine Armor, Spider-Man becomes Symbiote Suit. Others get a gold-bordered box.
    - Each of the six has a form name in `humanmons.json` (`transform_name`).
    - In the Test Arena the top-right switch turns Transform ON or LOCKED. With no options, `BattleEngine.create_battle` keeps it locked (that's for the story).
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
- **Tests:** 220 rule checks and 52 UI checks pass. Screenshots are in `docs/screenshots/`: `06a_attack_hit.png` shows an attack, and `13`–`15` show Special, Transform and Items.

## Plan and docs (2026-12-01)
- **Revised plan:** `docs/PLAN_V2.md` (ideas.txt: 6-button menu, Transform, levels, milestones M1–M6). It overrides `Humanmon-Game-Plan.md` where they differ.
- **Characters:** `docs/CHARACTER_LIST.md`. **Prompts for Gemini/ChatGPT:** `docs/AI_PROMPTS.md`.
- **Research:** `docs/RESEARCH_FIRERED_AND_REPOS.md` (FireRed facts, asset list, how each reference repo helps).
- **Art format:** `models/` holds the owner's sprite studio files. Each sheet is 384×256 (6×4 frames of 64×64): idle, attack, hurt, defeat; pivot (0.5, 0.94); faces right. Spider-Man and Iron Man are done.
- **GitHub:** https://github.com/adityajain13231324-code/humanmon (public). The pictures in `aj folder (storing stuff)/` stay local through `.gitignore`; `ideas.txt` is shared.
- Outdated (2v2 era): `docs/IMPLEMENTATION_DECISIONS.md`, `docs/TEST_REPORT.md`, `docs/ART_HANDOFF.md`. Each has a banner.

## Next milestone: M3, progression
Levels 1–50 with team-wide XP; moves unlock at levels 5, 12 and 20; Transform and other specials unlock through story flags; a save file. Later in M3: GUARD becomes a menu (Block, Dodge at level 8, Counter at level 15). See `docs/PLAN_V2.md`.

## Notes
- Balance is a placeholder. Example: the boss knocks out Iron Man in 2 turns, because Soul beats Mind.
- No Windows .exe: Godot's export templates aren't installed.
