# Research: Pokémon FireRed + the reference repos (2026-12-01)

Plain-language notes for HUMANMON. Facts marked *(source)* were checked online today; the rest is general, well-known GBA/Pokémon knowledge.

---

## 1. Who made FireRed, and when
- **Pokémon FireRed / LeafGreen**: remakes of Pokémon Red/Blue (1996) for the **Game Boy Advance (GBA)**.
- **Made by Game Freak** (Tokyo, Japan). **Published by Nintendo and The Pokémon Company.** *(Wikipedia)*
- Japan: January 2004. USA and Europe: September and October 2004. *(Wikipedia)*
- **Director:** Junichi Masuda. **Art:** Ken Sugimori. **Music:** Masuda and Go Ichinose. *(Wikipedia, Bulbapedia staff list)*
- The developers said the hardest part was fitting the game onto the cartridge. They also needed Nintendo's help for the wireless adapter. *(GamesRadar interview articles)*

## 2. How it runs so smoothly (and what that means for us)
The GBA is weak:
- A 16.8 MHz processor.
- A 240×160 screen.
- 32,768 possible colours.

It still feels smooth because the **hardware does the drawing work**, not the code:

| GBA trick | What it does | What it means for HUMANMON (Godot on PC) |
|---|---|---|
| **Tiles** (8×8 blocks; maps use 16×16 "metatiles") | Maps are built from a small set of reused blocks, so memory use stays small. | Build maps in Godot's **TileMap** from 16×16 tiles. Same idea, and it's free. |
| **Sprites ("objects")**: up to 128 at once, drawn by hardware *(gbadoc)* | Characters move without redrawing the screen. | Godot `Sprite2D`/`AnimatedSprite2D` nodes are the equivalent. |
| **Palettes**: 16 colours per sprite, colour 0 is transparent *(rh-reborn guide)* | Small files, and a shared palette gives a consistent look. Palette swaps make "new" colour variants cheaply. | Our models already do this: about 20 colours, a 1px outline, and palette swaps (Symbiote, War Machine). Keep each character to roughly 16–24 colours. |
| **Fixed 60 frames a second**, synced to the screen | Animation never stutters. | Godot already runs at 60 fps. Our battle uses small tweens, and nothing runs every frame unless needed. |
| **Very little moves at once** | In battle only two sprites, two HP bars and a text box change. | Keep battles to two fighters plus effects. A PC handles this easily. |

**Bottom line:** smoothness comes from **low resolution + reused tiles + few moving things + fixed 60 fps**. Our 320×180 screen with integer scaling already follows this, so nothing extra is needed.

## 3. Art style
- **Battle sprites: 64×64 pixels** (8×8 tiles), with transparent backgrounds *(Bulbapedia "Pokémon sprite")*.
  - The enemy is shown from the **front** (top right).
  - Your monster is shown from the **back** (bottom left).
- **Overworld:**
  - People are about **16×32** pixels.
  - Ground is made from **16×16** tiles.
  - Top-down view, with buildings drawn at a slight angle.
- **Look:**
  - Bright, soft colours.
  - Dark outlines that are coloured, not pure black.
  - Light comes from the top left.
  - Characters are short with big heads ("chibi").
- **Our models differ a bit, and that's fine:**
  - They use a 1px **black** outline, an arcade 3/4 front view, and side-facing attacks. That's closer to a Capcom arcade game than to FireRed.
  - Decision: keep them as they are. The battle screen puts your fighter bottom left **facing right** and the enemy top right, flipped to face left.
  - This "side-view FireRed" layout works with these sprites without needing back sprites.

## 4. Fighting style (what we copied, and what we changed)
| FireRed | HUMANMON now |
|---|---|
| 1 vs 1, turn-based | Same |
| FIGHT / BAG / POKéMON / RUN | FIGHT / GUARD / TEAM / GIVE UP now. Planned: **6 buttons** (see PLAN_V2.md) |
| 4 moves, each with PP | 4 moves, each with "Uses" |
| 17 types, ×2 / ×½ / ×0 | 6 Stones, ×2 / ×½, no immunities |
| Same-type bonus ×1.5 | Same ("+bonus") |
| Faster Pokémon goes first | Same (ties: you go first) |
| Random accuracy, critical hits, damage spread | **None.** Same choices always give the same result |
| Effectiveness learned by playing | **Now the same.** The FIGHT menu no longer tells you (ideas.txt) |
| Struggle when out of PP | "Wild Swing" |

## 5. Animations in FireRed (and why ours are already richer)
- **FireRed monster sprites do not animate.** Each Pokémon is a single picture. (Emerald added small front animations.)
- The feeling of motion comes from cheap tricks:
  - The sprite **slides in** at battle start.
  - Your monster **bobs up and down** while you choose a move *(Bulbapedia)*.
  - It **blinks** or **shakes** when hit.
  - It **drops down and fades** when knocked out.
  - The HP bar **drains** slowly.
  - Each move has a **separate effect animation** (fire, water and so on) drawn over the target.
- **Our models have 6-frame idle, attack, hurt and defeat animations**, which is more than FireRed. The plan:
  - Play the **idle** loop all the time (this replaces the bob).
  - Play **attack** when a fighter uses a move.
  - Play **hurt** on the target when the damage message shows.
  - Play **defeat** on a knock-out.
  - Keep the existing lunge, blink and HP-drain tweens on top.

## 6. Everything we need to make (asset list)
**Battle (needed first)**
1. A 384×256 sprite sheet per fighter: idle, attack, hurt, defeat. Spider-Man and Iron Man are done.
2. Transform versions as palette swaps: Symbiote Spider-Man is done; Iron Man suits are done (Mark III, Stealth, War Machine).
3. Enemy sheets in the same format: Blots and the Ink Warden boss.
4. Move effect sprites (small, 4–6 frames): beam, web, punch spark, lightning, ink splash, shield, guard bubble, transform flash.
5. Battle backgrounds at 320×120 (grass, city, lab, boss arena), plus the platform ellipses.
6. UI:
   - Info boxes, HP bar, text box frame and menu cursor.
   - Stone icons (6) and a pixel font.
7. Sounds:
   - Menu move, select and back.
   - Hit, super-effective hit and weak hit.
   - Faint, HP low beep, transform, guard and level up.
8. Music: battle, boss battle, victory, defeat.

**Overworld (next goals in ideas.txt)**
9. Player walk sheet: 16×32 or 32×32, 4 directions × 3–4 frames, plus run.
10. NPC sheets (same size): townsfolk, professor, rival, shopkeeper, nurse/healer.
11. A 16×16 tileset for the first town: grass, path, water, trees, fences, flowers, houses, a lab, a shop, a healing centre, signs, doors.
12. Interior tileset: floor, walls, furniture.
13. UI:
    - A dialogue box.
    - A menu with Team, Items, Save and Options.
    - Portraits (optional).
14. Music: title, first town, route, building interior.
15. Sounds: footsteps, door, bump into wall, item get.

## 7. The reference repos: how each can help us
None of these were downloaded or copied. All were read only as references, as the foundation prompt asks.

| Repo / link | What it is | Useful to us? | How we'd use it |
|---|---|---|---|
| **GDQuest Godot Open RPG** (github.com/gdquest-demos/godot-open-rpg) | MIT code; a teaching demo of a turn-based RPG in Godot 4. The README asks for **Godot 4.3** *(README via search)*; we use 4.7. | **Yes, for the overworld.** | Study how it builds the **field map, grid movement, NPC dialogue, and the switch from map to battle**. Copy *ideas*, not the whole project. Its combat is different from ours, so keep our engine. |
| **Ninja Adventure** (pixel-boy, itch.io + GitHub) | **CC0** (free for anything) pixel art: characters, tilesets, UI, effects, sounds, music. | **Yes, for placeholders.** | Use as a temporary first town, temporary sounds and music, and effect sprites. Check that the palette roughly fits our models. Swap in our own art later. Record it in ASSET_SOURCES.md. |
| **Kenney Tiny Town / Tiny Dungeon** | CC0 16×16 tiles. | **Yes, to block out maps.** | Quick first-town and building layouts before our real tileset exists. |
| **Kenney UI Audio / Sci-fi Sounds** | CC0 sounds. | **Yes, first sounds.** | Menu clicks right away. Sci-fi sounds for Iron Man, Transform and Stone moves. |
| **Kenney Particle Pack** | CC0, large 512×512 particles. | Small. | Only as inspiration, because it doesn't match pixel art. |
| **LimeZu Modern Interiors / Sunnyside** | Custom terms (credit required; Sunnyside bans AI training). Modern Interiors is paid. | Later, maybe. | Interiors and nature. **Not bought** and not needed now. Never upload them to Gemini or ChatGPT. |
| **Pokémon Showdown** (MIT) | The battle simulator used online. | **Already used.** | Its action queue (switch, then priority, then speed) and its separation of rules from screen inspired our `BattleEngine` events. Nothing more is needed from it. No randomness. |
| **Tuxemon** (GPL-3.0, Python) | An open monster-collecting game. | Ideas only. | See how a full game organises monsters, items, NPCs and maps. Don't copy code: GPL would force our game to be GPL. |
| **Pokémon Essentials** (CC BY-NC-SA, RPG Maker) | A fan-game kit. | Ideas only. | Its `PBS` text files (moves, types, trainers, encounters, items) are a good checklist for our JSON files as the game grows. |
| **PokéRogue** (AGPL) | A browser Pokémon roguelite. | Ideas only. | Good example of snappy battle animations and UI timing. Don't copy code. |
| **pret/pokeemerald** (decompilation) | Rebuilt source of Pokémon Emerald. | Ideas only. | Its `map.json` shows how a town stores connections, NPCs, walk patterns and scripts. We'll use the same idea in Godot. Never copy Nintendo maps or art. |
| **Monster Tamer** (Phaser, MIT) | A browser Pokémon-like tutorial. | Small. | Its party screen and map layers (ground, collision, encounter grass, doors) are a clear example. Different engine, so ideas only. |
| **Aseprite / Piskel** | Sprite editors. | Optional. | **Piskel (free, browser)** can fix single pixels on Gemini sheets. You don't have to learn it. |
| **Tiled / LDtk** | Map editors. | Not needed. | Godot's built-in TileMap is enough. |

**Recommended order:**
1. Ninja Adventure or Kenney sounds for battle sounds (small, CC0).
2. GDQuest Open RPG as the reference for the overworld milestone.
3. A Kenney or Ninja Adventure tileset to block out the first town until Gemini tiles are approved.

### Sources
- [Wikipedia: Pokémon FireRed and LeafGreen](https://en.wikipedia.org/wiki/Pok%C3%A9mon_FireRed_and_LeafGreen)
- [Bulbapedia: Staff of FireRed/LeafGreen](https://bulbapedia.bulbagarden.net/wiki/Staff_of_Pokemon_FireRed_and_LeafGreen)
- [Bulbapedia: Pokémon sprite](https://bulbapedia.bulbagarden.net/wiki/Pok%C3%A9mon_sprite)
- [GamesRadar: FRLG devs needed Nintendo's help](https://www.gamesradar.com/games/pokemon/pokemon-firered-and-leafgreen-devs-found-that-the-programming-sucks-in-the-original-rpgs-but-needed-nintendos-help-on-the-remakes-because-they-hadnt-gotten-any-better-at-programming-since-then/)
- [gbadoc: OAM (sprites)](https://gbadev-org.github.io/gbadoc/sprites.html) and [Graphics hardware overview](https://gbadev-org.github.io/gbadoc/graphics.html)
- [GBA/DS ROM hacking guide: palettes](https://rh-reborn.github.io/gba-and-ds-rom-hacking-guide/palettes-and-colours.html)
- [GDQuest Godot Open RPG](https://github.com/GDquest/godot-open-rpg)
- Earlier session: StrategyWiki (FireRed types), Bulbapedia (Damage), Smogon.
