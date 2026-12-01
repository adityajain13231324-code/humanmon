# HUMANMON: revised plan (v2, 2026-12-01)

Based on the owner's `aj folder (storing stuff)/ideas.txt`, the models in `models/`, and the 1v1 rebuild.
Where this file disagrees with `Humanmon-Game-Plan.md` (the older, bigger plan), **this file wins**.

## What ideas.txt asked for, and what we decided
| ideas.txt | Decision | Status |
|---|---|---|
| "effect of moves should not be visible" | The FIGHT menu shows only the move's Stone, uses and power. It no longer says "SUPER EFFECTIVE on X". You still see "It's super effective!" *after* the hit, like FireRed. The Tab Stone chart stays for now (say if you want it gone too). | **Done** (tests updated) |
| "need to make characters first" | Character art comes first. Use the `models/` sprite format (384×256, 4 animations) for every fighter. See CHARACTER_LIST.md and AI_PROMPTS.md. | Next |
| "make fighting system good" | Plug the real sprites into battle: idle loop, attack when using a move, hurt when hit, defeat on a knock-out. Then add sounds. Then the 6-button menu. | Next |
| "progression system": levels, not all moves unlocked | Each Humanmon has a **level** (1–50). Battles give XP to the **whole team** (no grinding with benched characters). Each level raises stats a little. **Moves unlock at set levels.** Start with 2 moves; the rest come at levels 5, 12 and 20. **Special moves are unlocked by the story.** | **Done (M3)**: 2 moves at the start, the 3rd at 5, the 4th at 12 (only 4 moves exist, so 20 is free for later). Transform uses a save flag until the story exists. |
| Transform: Iron Man changes suit, Spider-Man becomes Symbiote; costs HP, boosts power for the rest of the battle; locked at the start | **Transform** goes in the SPECIAL menu. Rules below. Palette sheets already exist: Symbiote, Mark III, Stealth, War Machine. | Planned (M2) |
| 6 menu buttons instead of Pokémon's 4: FIGHT, GUARD, YIELD, TEAM, ITEMS, SPECIAL | Adopted. Layout and the ideas for the new menus are below. | Planned (M2) |
| Next goals: map/background, music, characters and NPCs, first town | Milestones M4–M5. | Planned |

> **Changed from the old plan:** the old plan said "no experience grind, one shared Gauntlet Rank". ideas.txt asks for levels and locked moves, so levels win. Shared team XP keeps grinding low.

## The 6-button battle menu
```
+-----------+-----------+-----------+
|  FIGHT    |  GUARD    |  SPECIAL  |
+-----------+-----------+-----------+
|  TEAM     |  ITEMS    |  YIELD    |
+-----------+-----------+-----------+
```
- **FIGHT**: the 4 moves (as now).
- **TEAM**: switch (as now).
- **YIELD**: give up or run away (the current GIVE UP). In story battles you can't yield to a boss.
- **ITEMS**: see the list below.
- **GUARD** and **SPECIAL** are the new, unique menus.

### Ideas for GUARD (it becomes a small menu, unlocked step by step)
1. **Block** (have it now): take half damage this turn. Not two turns in a row.
2. **Dodge** (unlocks at level 8): take **no** damage, but only works if you are **faster** than the enemy. Then 3 turns of rest. Rewards speedy heroes like Flash and Spider-Man.
3. **Counter** (unlocks at level 15): take full damage, then hit back with **half** of what you took. Good against bosses that "gather power".
4. *Optional later:* **Taunt**: the enemy must use its strongest move next turn, so you can plan a Dodge or Counter.

No luck anywhere: each option always does exactly what it says.

### Ideas for SPECIAL (unique to HUMANMON; each one is unlocked by the story)
1. **TRANSFORM**: once per battle.
   - Costs **20% of max HP**.
   - Then **+50% attack for the rest of the battle**.
   - The sprite swaps to its transformed palette, with a flash animation.
   - Examples: Iron Man → Mark III (later War Machine armour); Spider-Man → Symbiote; Thor → Thunder God; Flash → Speed Force.
   - Every hero gets one transform eventually.
2. **SCAN**: free action, once per battle.
   - Shows the enemy's Stone, its moves and **what works on it**.
   - It's the in-game way to learn effectiveness now that the FIGHT menu hides it.
   - Flavour: Iron Man's JARVIS, Batman's detective mode.
3. **TEAM-UP**: once per battle.
   - A benched teammate jumps in for one combo hit (both attack), then leaves.
   - Named duo moves give fan-service, e.g. Iron Man + Cap "Shield Ricochet Beam", Spider-Man + Iron Man "Web Missile".
4. **ULTIMATE**: a meter fills when you take and deal damage. When full, one huge signature move.
   - Iron Man "Unibeam", Thor "Bifrost Strike", Spider-Man "Maximum Spider".
5. *Optional later:* **STONE SHIFT**: change your fighter's Stone for 3 turns to escape a bad matchup. Fits the Infinity Stone theme.

Recommended order: **Transform** first (owner idea, art exists), then **Scan**, then **Ultimate**, then **Team-Up**.

### ITEMS (simple, no luck)
- **Small Potion** +30 HP. **Big Potion** +80 HP.
- **Ether**: refill one move's uses.
- **Revive Shard**: bring back a knocked-out Humanmon at half HP.
- **Stone Charm**: +20% damage with one Stone for the rest of the battle.
- Using an item takes your turn, like in Pokémon.

## Milestones (in order)
- **M1: Characters in battle.** ✅ **Done 2026-12-01.** The sounds are original, made by `tools/make_sfx.py`, so no download was needed.
  - Load the 384×256 sheets.
  - Play idle, attack, hurt and defeat at the right moments.
  - Spider-Man and Iron Man first; boxes stay for anyone without art.
  - Add basic sounds (CC0 Kenney UI Audio, recorded in ASSET_SOURCES.md).
- **M2: The 6-button menu.** ✅ **Done 2026-12-01.** The 6 buttons, Transform, Items and Yield are in. GUARD still blocks straight away; its Dodge and Counter menu moves to M3, because those unlock by level.
  - GUARD submenu (Block now; Dodge and Counter later).
  - SPECIAL with Transform, using the palette sheets.
  - ITEMS with potions.
  - YIELD.
- **M3: Progression.** ✅ **Done 2026-12-01.** Levels 1–50, team XP, moves unlocking at 5 and 12, the GUARD menu (Block; Dodge at 8; Counter at 15), a save file, and Transform behind the `transform_unlocked` save flag.
  - Levels, team XP and move unlocks.
  - A save file.
  - Unlock Transform through a test "story flag".
- **M4: Overworld foundation.** ✅ **Done 2026-12-01**, together with most of M5. The owner asked for **2x FireRed detail**, so the game draws at 640×360 with **32×32** tiles (not 16×16). All art is original and drawn by code (`tools/make_town.py`, `make_people.py`, `make_cutscene.py`), so no tile pack was needed. Also added: a Story Mode button, the opening cutscene, all the starting dialogue, and the starter choice.
  - The player walks on a 16×16 tile grid in a placeholder town (Kenney or Ninja Adventure CC0 tiles).
  - Talk to NPCs; walk into a Blot to start a battle; return to the map after the battle.
  - Reference: GDQuest Open RPG (ideas only).
- **M5: First town, Hopewell Town.** ✅ **Done 2026-12-01.** 12 buildings (4 enterable: house, lab, Humanmon Center with healing, Mart), 17 people, the story up to the first battle, HP that carries over, town/title/battle music, a new title screen, and battle art for the Blots. Optional later: owner art.
  - Real tiles from Gemini (or approved CC0).
  - The player's house, Professor Hale's lab, 4–6 NPCs.
  - Town music; title screen.
  - The story opening up to the first battle.
- **M6: Route 1 and Spider-Man's trust battle**, then onward through the story in the old plan.

## Art pipeline (how a new character gets into the game)
1. Paste the Gemini prompt (AI_PROMPTS.md) with the character's details. Gemini makes an "Arcade Sprite Studio" HTML file.
2. Open the HTML in your browser. Check all 4 rows. Export the **PNG sheet + JSON**. Export each palette swap too.
3. Put the files in `models/` (or send them to me). I check the size (384×256), transparency and frame bottoms. Then I hook them up.
4. Reference pictures in the aj folder stay on your PC only (not on GitHub).
