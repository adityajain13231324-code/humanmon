# Gemini prompt — Route 1 + North Meadow maps, and the next assets (2026-12-02)

Paste the block below into Gemini as one message. It builds on `ideas.txt` ("generating the map, the background,
characters (players) and npcs, first town") and on what the earlier Gemini packs already gave us.

---

You are making game-ready pixel art for HUMANMON, an original top-down monster-catching RPG in the style of the
GBA era (FireRed-like look, but our own designs). The game runs at 640x360 with 32x32 pixel tiles and 32x48 people.
Keep the exact same art style, palette and outline weight as your earlier HUMANMON packs (the Sunny Side Cafe,
Library, Town Hall interiors and the Hopewell town people).

IMPORTANT RULES FOR EVERY MAP
- Draw on an exact 32 px grid. Every wall, fence, tree trunk, building edge and doorway lines up with the grid.
  The picture width and height must be exact multiples of 32.
- Pure top-down 3/4 view like the interiors you made. No perspective tilt, no isometric angle.
- No text, no logos, no watermark, no sparkle mark in a corner.
- Leave paths at least 2 tiles wide. Tall grass patches must be clearly darker and bushier than short grass.
- For each map ALSO give a walkable grid as plain text (one character per tile): `#` blocked, `.` walkable,
  `,` tall grass (walkable, wild Humanmons live here), `D` door / exit, `W` water, `L` ledge you can jump down (south only).
  Check the grid against the picture tile by tile: last time several grids were shifted by one tile and the
  lab grid was all `#`. Furniture, trees, rocks, fences and walls are `#`.
- Give each map in two layers if anything can stand in front of the player (tree tops, roofs, arches):
  `<name>_ground.png` (everything) and `<name>_above.png` (only the parts drawn over the player, rest transparent).

MAP 1 — NORTH MEADOW (40 x 24 tiles = 1280 x 768 px)
- The grassy field just north of Hopewell Town. South edge: a 2-tile gap in a wooden fence that leads back to
  town (centre of the bottom row). North edge: a 2-tile path leading on to Route 1 (centre of the top row).
- Three big tall-grass patches (each about 8x5 tiles), a small pond with reeds, a fallen log, wild flowers,
  a few boulders, a wooden signpost by the south gate, and a sunny clearing with one large old tree in the middle.
- Mood: bright morning, soft and friendly. This is where the first wild Humanmons appear.

MAP 2 — ROUTE 1 (48 x 36 tiles = 1536 x 1152 px)
- Runs north from the North Meadow (entry: 2-tile path in the centre of the bottom row) to Brightwater City
  (exit: 2-tile path in the centre of the top row).
- A winding dirt road, two one-way ledges (jump down toward the south), tall grass patches, a small stream with
  a wooden bridge, a rest cabin (5x4 tiles, door on the south side, centre), a rocky hill with a cave mouth
  (2 tiles wide, dark inside) on the east side, berry bushes, and a hidden clearing in the north-west corner with
  six coloured stone pedestals in a ring (a puzzle: soul orange, time green, mind yellow, space blue,
  power purple, reality red).
- Mark where trainers stand with nothing special (we place people in code), just leave open spots by the road.

MAP 3 — DAY / DUSK / NIGHT versions
- Give North Meadow and Route 1 each as `_day`, `_dusk` and `_night` pictures with the same layout
  (only the light and colours change; windows of the cabin glow at night).

NEXT CHARACTERS (same style as your Hopewell people sheets)
- For EVERY person below: a walking sheet 128x192 = 4 columns x 4 rows of 32x48 frames.
  Rows top to bottom: facing DOWN, UP, LEFT, RIGHT. Columns: stand, left foot forward, stand, right foot forward.
  The same person must look identical in every frame (same hand holds the same item, same colours).
- Plus a 64x64 dialogue portrait facing right, in 3 moods: normal, happy, worried (or the mood named).
1. Max (the player): blue zip jacket, dark t-shirt, jeans, red sneakers, brown spiky hair, a golden gauntlet on
   his RIGHT hand only, in every frame. Portrait moods: normal, happy, determined, sad, startled.
2. Mom: moods normal, happy, worried, amused (match your Mom portrait).
3. Professor Hale: moods normal, happy, thinking, worried.
4. Nurse Hana: normal, happy. 5. Ranger Kim: normal, stern. 6. Lab Aide Remy: normal, excited.
7. Grandpa Ike, Shopper Dee, Plaza Jogger, Pond Girl, Cafe Barista Rosa, Comic Shop Owner Vic: normal + happy.
8. Route 1: Bug-Catcher Leo, Twins Mia & Pia, Hiker Bram, Old Lady Ines: walking sheets (you already made faces).

NEXT BATTLE BACKGROUNDS (640 x 360, no text, no corner mark)
- North Meadow day and North Meadow night, Route 1 cave inside, Rest Cabin inside.
- Keep the bottom 70 px simple (a flat ground band), the battle menu covers it.

Return everything as one ZIP with a `MANIFEST.json` listing every file, its size and what it is.

---

## What else in the Gemini packs we can use (not wired in yet)

| From the packs | Use | Notes |
|---|---|---|
| `fx_capture_vortex`, `fx_guard_shield`, `fx_transform_aura`, `04_rising_heal_glow`, `02_ink_splash_hit`, `03_electric_zap_hit`, `01_white_sparkle_burst`, `fx_dimensional_rift_loop` (512x64, 8 frames) | Battle effects: catch, GUARD, TRANSFORM, potions, Blot hits, lightning moves | Good quality. Next battle-polish task. |
| `cutscene_01_bedroom_starfall`, `cutscene_02_gauntlet_awakening`, `cutscene_epilogue_sunrise_pier` | Opening and ending cutscene pictures | The opening uses its own gauntlet picture with stone positions, so swapping needs the cutscene redone. Good for the "cutscene upgrade" task. |
| `01_title_backdrop` (lighthouse + rainbow star) | Title screen | The current title is already good. Your choice. |
| `02_route1_day/dusk`, `04_deep_forest`, `05_beach`, `06_ink_cave` | Battle backgrounds | Copied into `assets/battle/backgrounds/`, ready for Route 1 / beach / cave. |
| Region backgrounds (Rustbelt, Mirewood, Clockspire, The Blank) and region maps | Later regions | Blueprints only (not on a 32 px grid). |
| `boss_ink_warden`, `bulk_blot`, `scrawl_blot`, `smudge_blot`, `final_boss_the_unwritten` | Enemy battle sprites | Single still pictures. Our battle sprites are 6-frame sheets (idle/attack/hurt/defeat), so these need sheets made from them first. |
| Stone gems 32x32, key items, town props (bench, mailbox, lamp...), emotes (! ? ...) | Bag icons, overworld props, "!" when a trainer spots you | Emotes are the quickest win. |
| Town NPC walking sheets (14 people) | Townspeople | Only 1 frame per direction, so they slide when walking. Used for people who stand still. |
| `08_route1_rest_cabin`, Center and Mart interiors | Rooms | The cabin waits for Route 1. Our Center/Mart already work with the nurse/shop counters. |
| `hopewell_town_full_map` | Town layout idea | Painted picture, not a tile map. |
| `world_graph.json`, `route1_logic.json`, `boss_scripts.json`, `mart_shop_and_quests.json` | Design ideas (shop stock, quests, boss patterns, Route 1 trainers) | Read as notes, not code. Fits Route 1 planning. |
| Gemini walking Max (red and blue) | Player | Not used: the gauntlet jumps between hands across frames, and the left/right rows are swapped. Asked again above. |

Note: Gemini puts a small sparkle mark in the bottom-right corner of its pictures. In the Gold battle look it's
hidden under the menu box; in the Neon Ring look you can see it on the arena floor. The prompt above asks for no mark.
