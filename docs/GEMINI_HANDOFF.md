# HUMANMON — handoff to Gemini (written 2026-12-02 by Claude)

You are taking over HUMANMON for a while. The owner will review your work, and Claude will check it before it is
merged. Read this whole file first, then `CLAUDE.md` (project rules), `HANDOFF.md` (everything that exists today,
section by section) and `docs/ART_STYLE.md` (the art plan this file builds on).

---

## 0. Who you are working for, and the ground rules

- **The owner does not code.** Explain everything you did in plain language (short sentences, no jargon). When you
  need a decision, ask one simple question with 2–3 options.
- **Work on your own branch, never on `main`.** Start with:
  ```
  git checkout main && git pull
  git checkout -b gemini/next-steps
  ```
  Commit small, one topic per commit, with a clear message. Push your branch only (`git push -u origin gemini/next-steps`).
  **Never push to `main`, never force-push, never rewrite history.** Claude will review the branch and merge it.
- **Keep a log for the review:** create `docs/GEMINI_WORKLOG.md`. For every task, write: what you changed, which files,
  how you tested it, which screenshots show it, and anything you were unsure about. This is how your work gets checked.
- **Never commit:** `models/` (the owner's sprite studio files), the pictures and zips in `aj folder (storing stuff)/`
  (gitignored; only `ideas.txt` in there is shared), secrets, or unzipped asset packs.
- **Asset packs:** the owner's Gemini zips are in `aj folder (storing stuff)/` (for example
  `humanmon_batch1_maps_bgs_core_cast.zip`). **Unzip them into a temporary folder outside the project**, never into
  the project. Only read PNG/TXT/JSON from them; never run anything inside them. Run Python on them with `python -I`.
- **Every Gemini picture must lose its watermark.** The small 4-point sparkle star near the bottom-right corner
  must be removed every time. Load Gemini pictures only through `gemini_open()` in `tools/gemini_watermark.py`
  (it reverses the 30% white star exactly; it prints "CHECK BY EYE" when unsure → look at a zoomed crop).
  The owner is upset when one is left in, so never skip this.
- **White fringes:** Gemini cuts characters/objects out of a white sheet, which leaves pale grey pixels outside the
  dark outline. Clean cut-outs with `_clean_edges()` from `tools/use_gemini_art.py` (only for Gemini cut-outs; on
  other art it can eat real white clothes). Look at a zoomed crop on a dark background before calling it done.
- **No purchases, no third-party asset packs**, and don't upload third-party packs to AI services. All art is the
  owner's (Gemini/ChatGPT made at their request) or drawn by our Python tools. Record every new asset in
  `ASSET_SOURCES.md`.
- **Owner's game rules you must keep:**
  - The FIGHT menu must **not** show whether a move is super effective before it is picked.
  - Fighting has **no luck**: the same choices always give the same result. The only dice roll in the game is catching.
  - Battles are 1 vs 1, with uses per move (like PP).
- **Look at every screen you change** (screenshot) before saying it's done. Don't just trust that the code ran.
- **Don't delete or redo the owner's own edits** without asking.
- Owner's wish list: `aj folder (storing stuff)/ideas.txt`. Read it; it's the source of truth for what they want.

## 1. The project in one page

- **Engine:** Godot **4.7.2 stable**, GL Compatibility renderer, **GDScript only**, no addons.
  Godot exe on this PC:
  `C:\Users\Yashwant Kumar Jain\Documents\Codex\2026-10-20\here-is-a-drafted-idea-im-2\work\tools\godot\Godot_v4.7.2-stable_win64.exe`
  (use this one; the `_console.exe` fails from PowerShell with error 193).
- **Screen:** 640×360 viewport, integer scaling (1280×720 window), stretch mode `canvas_items`.
  **32×32 tiles, 32×48 people, 64×64 portraits**: that's twice FireRed's detail (FireRed is 240×160 with 16 px tiles).
- **Main scene:** `res://scenes/boot/main.tscn`. Play by double-clicking `Play-Humanmon.bat`.
- **Folders:**
  - `scripts/battle/`: pure battle rules. `BattleEngine` (static) makes every combat decision. The UI only plays back
    the engine's event list.
  - `scripts/overworld/`: `overworld_screen.gd` (walking, talking, doors, wild encounters, Esc menu),
    `actor.gd` (one person on the grid; FireRed walking on fixed 1/60 s ticks), `town_map.gd` (map data, blocked
    cells, terrain), `story_text.gd`, `atmosphere.gd` (day/night tint, lights, rain, ambience).
  - `scripts/story/story_intro.gd`: name entry + opening cutscene. `scripts/game/story.gd`: the story save
    (**every map id must be listed in `Story.MAPS`**).
  - `scripts/ui/`: title, battle, arena, Esc menu (`pause_menu.gd`), dialogue box, options, and the shared gold
    look in `gauntlet_ui.gd`.
  - `data/`: all content as JSON. `data/maps/*.json` are the maps; `data/story/hopewell_dialogue.json` has all
    the talk and sign text; `data/story/wild_humanmons.json` lists wild spawns.
  - `assets/`: pictures and sounds. `tools/`: Python (Pillow + numpy) tools that build the art.
  - `tests/run_tests.gd` (rules tests), `tests/ui_smoke.tscn` (drives the real screens with fake key presses and
    saves `docs/screenshots/`).
- **Commands** (Bash, from the project folder, `G` = the Godot path above):
  ```
  "$G" --headless --path . --import                     # after adding/changing any asset
  "$G" --headless --path . -s res://tests/run_tests.gd  # rules tests (must say ALL TESTS PASSED)
  "$G" --path . res://tests/ui_smoke.tscn               # UI smoke, windowed, ~8 min, writes docs/screenshots/
  ```
  Current numbers: **1479 rules checks, 173 UI checks, all passing.** Keep them passing; add checks for new things.
- **Art rebuild tools** (point them at the unzipped pack folders):
  - `python -I tools/make_gemini_rooms.py <pack folders...>`: Gemini rooms + their hand-drawn walk grids.
  - `python -I tools/use_gemini_art.py <pack folders...>`: faces, Hale's body, the gauntlet pictures, battle
    backgrounds, the cutscene gauntlet.
  - `python -I tools/make_town.py`: draws Hopewell Town (the outdoor map) from code.
  - Delete `tools/__pycache__` afterwards.

### Map file format (`data/maps/<id>.json`)
```
id, name, width, height (in tiles), tile: 32, indoor: true (rooms only)
ground: "res://assets/overworld/....png"   # the full map picture (width*32 x height*32)
above:  "res://...png"                     # optional: parts drawn OVER the player (tree tops, roofs, arches)
lights: "res://...png"                     # optional: night light map
blocked: ["####....##", ...]               # one string per row: '#' blocked, '.' walkable
terrain: ["...,,,~~==", ...]               # one string per row (same size):
         '.' grass  ',' tall grass (wild Humanmons, hides legs)  '~' water  '=' path/street  ':' sand
         '*' flowers  '+' wooden dock  'i' indoor floor  '#' hard ground
warps:  [{x, y, kind: "door"|"step", to: "<map id>", spawn: "<spawn name>"}]
spawns: {"<name>": [x, y, "down"]}         # where you appear when arriving
npcs:   [{id, sprite, x, y, facing, move: "still"|"look"|..., after_flag, after_x, ...}]
signs:  [{id, cells: [[x, y], ...]}]       # text lives in hopewell_dialogue.json under the same id
counters: [[x, y], ...]                    # talk across these tiles to the person behind
```
A map loads only if every row has exactly `width` characters and there are exactly `height` rows.

## 2. What the game has today (short)

- Title screen, opening cutscene (wish on a star → six Stone lights → gauntlet close-up), name entry.
- **Hopewell Town** (60×46 tiles, drawn by `tools/make_town.py`) with 12 buildings. 10 can be entered (two houses,
  `house_a` and `house_b`, are still locked). The insides are Gemini pictures (your upstairs room, Riveras' house, lab,
  Center, Mart, cafe, comics, library, school, town hall), except your house's ground floor, which is still drawn by
  `make_interiors.py`.
- Starter choice in Hale's lab (Iron Man / Captain America / Thor), Blots and wild Humanmons in the North Meadow's
  tall grass, catching with the six Infinity Stones, healing at the Center, day/night + weather, Esc menu with the
  gauntlet, options, music and ambience.
- Gemini faces for the main cast, with mood faces through `[tag] ` at the start of a dialogue line
  (`[worried] Oh no...` uses `hale_worried.png`).
- FireRed walking: 16 frames per tile walking, 8 running, leg–stand–leg–stand.

## 3. The art style — study FireRed, then go further

The owner showed this FireRed screenshot as the bar to reach (a town street with a Mart, a house, a hedge and a fence).
Here is **what makes it look good**, and what our town is missing. Each point is a rule for your art.

### What FireRed does (look for these in every picture you make)
1. **The ground is never one flat colour.** The grass has a base green plus tiny 2–3 pixel tufts (a lighter "v"
   shape) spread in a loose, even pattern. The path (sand colour) has small darker speck pairs in a regular,
   calm rhythm, not random noise.
2. **Edges are soft and rounded.** Where grass meets the path there's a 1-pixel darker border, and the corners of
   grass patches are **rounded** (cut in a curve), never square boxes. Paths widen and curve smoothly.
3. **Everything has a clear dark outline** in a darker shade of its own colour (dark green around the hedge, dark
   slate around the roof, dark brown around wood), never pure black, except the darkest gaps (doorways).
4. **Light comes from the top-left.** Roofs have a lit top edge and a darker lower band; the hedge is lighter on
   top and darker at the bottom; the fence posts have a light left side and a dark right side.
5. **Buildings sit on the ground.** There is a darker band where walls meet the ground, a small step or mat at the
   door, and a soft shadow on the ground to the bottom-right of each building.
6. **Few colours per material (3–4 tones), big readable shapes.** The roof is 3 blues, the hedge 3 greens, the
   path 2–3 sands. No gradients, no blur, no anti-aliasing to the background.
7. **Repetition with rhythm.** Fence posts, windows, roof stripes and awning stripes repeat at a steady spacing.
   It looks designed, not random.
8. **Small details tell you what each place is:** the Mart's striped awning and sign, flower boxes, bikes parked
   by a building, a signpost by the fence, a mailbox by each house.
9. **Clear walkable vs blocked.** Tall things (hedges, fences, walls) have a visible front face and a top face, so
   you can tell at a glance you can't walk through them. Open ground is flat and calm.

### Our version: "bright GBA, twice the detail"
We have 32 px tiles (twice FireRed's), so use the extra pixels for **texture and depth**, not just bigger shapes.
- Same 9 rules as above, plus the five rules and the **master palette** in `docs/ART_STYLE.md` §2 (grass
  `#2f6b3a / #4f9a45 / #7cc457 / #b6e27a`, path `#9a6e45 / #c99b63 / #e2bf86 / #f3dcaa`, outline navy `#1c1f3a`, etc.).
  Snap new art to those colours.
- **Grass:** 4 short-grass tiles that look slightly different (plain, tufts, a darker patch, a tiny flower cluster),
  mixed with a fixed random seed so it never looks stamped. **Tall grass** is darker, taller, bushier on top, and
  its top half is drawn over the player (legs hidden).
- **Path edges:** a darker rim plus little grass tufts hanging over the edge; rounded corners; small pebble clusters
  and cracks inside the path (clusters, never salt-and-pepper noise).
- **Shadows:** a soft 25–30% dark oval under trees, people, signs and mailboxes; a bottom-right shadow for buildings.
- **Water:** 4-frame shimmer, a white foam line along the shore, reeds and lily pads.
- **Style match:** the new Gemini maps in `humanmon_batch1_maps_bgs_core_cast.zip` (North Meadow, Route 1) already look close to
  this. Hopewell Town (drawn by code) now looks flat next to them, and fixing that is task 3 below.
- **Pictures must be exact multiples of 32 px**, walls and doors on the 32 px grid, pure top-down 3/4 view
  (no perspective, no isometric), no text, no logos.

### Bad things to avoid (we hit all of these before)
- Walk grids from Gemini packs were **wrong** (shifted by a tile, or everything `#`). Always redraw/check the grid
  tile by tile against the picture (overlay the grid on the picture and look at it).
- The sparkle watermark and white fringes (see §0).
- The player's gauntlet must stay on the **same hand** in every walking frame (Gemini's `max_walk` sheet swaps hands;
  check frame by frame before using any walking sheet).
- Mixed styles: one soft-painted room next to a crisp pixel room looks wrong. Keep one style.

## 4. Next steps (do them in this order)

Each task has **done when** checks. Commit after each task, add it to `docs/GEMINI_WORKLOG.md`, and take screenshots.

### Task 1: North Meadow + Route 1 maps (from `humanmon_batch1_maps_bgs_core_cast.zip`)
The pack has `maps/north_meadow_{day,dusk,night}_ground.png`, `north_meadow_above.png`, `north_meadow_walkable.txt`
(40×24 tiles = 1280×768) and the same for `route1` (48×36 = 1536×1152), plus 4 battle backgrounds, 13 portraits
and 2 walking sheets.
1. Write a tool `tools/make_gemini_routes.py` (same pattern as `make_gemini_rooms.py`): load each picture with
   `gemini_open()`, copy it to `assets/overworld/routes/`, and write `data/maps/north_meadow.json` and
   `data/maps/route1.json`.
2. **Redraw the walk grids by hand in the tool** (as strings, like `make_gemini_rooms.py` does), checked against the
   picture with a grid overlay. Map `L` (ledge) cells: you can only cross them going **south**, with a little hop.
   That needs a small new rule in `town_map.gd` / `overworld_screen.gd` plus a test.
3. Terrain row strings: tall grass `,`, water `~`, path `=`.
4. Warps: town ↔ North Meadow (today the meadow is part of the town map's top area, behind Ranger Kim's gate; decide
   with the owner whether the town's meadow stays or the gate warps to the new map. **Ask first**), meadow ↔ Route 1,
   Route 1 ↔ rest cabin (needs a room picture later) and cave (later). Add both map ids to `Story.MAPS`.
5. **Day/dusk/night pictures:** `atmosphere.gd` tints the town today. For these maps, swap the ground picture by time
   of day instead (day / dusk / night) and keep the tint light.
6. `above` layer drawn over the player (tree tops, the cabin roof).
7. Wild Humanmons: add the meadow and Route 1 areas to `data/story/wild_humanmons.json` (levels: meadow 3–6, Route 1
   5–9).
8. Battle backgrounds: wire `north_meadow_day/night` for meadow fights and the cave one for later.
9. New mood faces from the pack (Hale happy/thinking, Max/player determined/sad/happy, Mom happy/worried) through
   `use_gemini_art.py` → `assets/portraits/<id>_<mood>.png` (watermark + `_clean_edges`, check Hale's coat:
   Gemini cut his white lab coat out, so `_fill_coat()` must run on every Hale face).

**Done when:** you can walk town → meadow → Route 1 and back at day, dusk and night; you can't walk through trees,
water or rocks; you can walk everywhere that looks open; ledges only work going south; wild Humanmons appear in
the grass; new screenshots in the smoke test (`story_20_north_meadow.png`, `story_21_route1.png`, plus a night one);
tests pass.

### Task 2: Pixel font for all UI text
The smooth computer font clashes with the pixel art; this is the biggest "real GBA game" change.
- Make our own pixel font with a tool (`tools/make_font.py` → a bitmap font Godot can use, e.g. a `.fnt` + PNG or
  a `FontFile` built from a glyph sheet). Two weights: a **bold** one for names, titles and menus; a **regular** one
  for dialogue. Glyph cell about 8×12 px at 640×360 (it scales up cleanly with integer scaling). Letters, digits,
  common punctuation, "é" for Pokémon-like words, and the `…` character.
- Set it in the theme / `project.godot` so every screen uses it, then check **every** screen (title, Esc menu,
  battle, dialogue, options, YES/NO box, arena, help). Text must not overflow its box. Remember the Godot rule:
  set a Label's `autowrap_mode` **before** its `text`.

**Done when:** every screenshot in the smoke test shows the pixel font, nothing overflows, tests pass.

### Task 3: Make Hopewell Town match the new style
Hopewell Town is drawn by `tools/make_town.py` and looks flat: one-green grass, speckle path, the same round bush
copied everywhere, big empty lawns, no shadows at house bases. Two ways (**ask the owner which**):
- **A (recommended):** the owner asks Gemini (image) for a full Hopewell Town picture in the North Meadow style,
  using our town layout (60×46 tiles, same building spots and doors; export a layout guide image from the current
  map for the prompt). We keep our walk grid, doors and warps, and swap the picture.
- **B:** upgrade `make_town.py` itself with the rules in §3: textured grass variants, path rims with rounded corners
  and overhanging tufts, pebble clusters, building shadows and wall bases, hedge and fence pieces with top + front
  faces, more varied bushes and trees, flower beds and small props.

**Done when:** a side-by-side screenshot of the town and the North Meadow looks like one game.

### Task 4: Game feel ("juice")
- **Tall grass:** it hides your legs (already), and now also sways for 3 frames when you step in, with a few leaves
  popping out and a rustle sound.
- **Wall bump:** walking into a wall plays a soft "thud" (already `bump` in sfx) and the player leans into the wall
  for a moment instead of doing nothing, like FireRed.
- **Battle intro:** FireRed-style flash and swirl/stripes wipe before the battle slides in.
- **Doors:** a door-open frame, then the quick fade.
- **Ledge hop** with a small shadow under the player (from task 1).

**Done when:** each one is visible in a screenshot or noted with the exact steps to see it; tests pass.

### Task 5: Story — the owner's wishes from `ideas.txt`
- **Unskippable opening talk** (like the Pokémon games): after you pick your partner, Hale explains what's going on
  (the gauntlet, the six Stones, the Blots, why wild Humanmons appear) in a few short scenes. Text in
  `hopewell_dialogue.json`. Text can be sped up, but this scene can't be skipped.
- **Town Map item** in the BAG (KEY ITEMS): opens a map of Hopewell + meadow + Route 1 with "you are here".
- **Hero Codex** (a Pokédex-style screen): every Humanmon seen/caught, with its sprite, Stone, short entry and
  where it lives. Saved in the story save. Opened from the Esc menu. Gold style from `gauntlet_ui.gd`.

**Done when:** each screen is in the smoke test with a screenshot; the save keeps Codex entries; tests pass.

### Task 6: Later (only after 1–5, and ask first)
Battle effects from the Gemini FX strips (`humanmon_cutscene_fx_ui_pack.zip`), Route 1 trainers ("!" above their
head, music sting, they walk up to you), the rest cabin interior, the cave, a real shop in the Mart.

## 5. How Claude will check your branch
Make it easy:
1. `docs/GEMINI_WORKLOG.md` lists every task, files changed, and screenshots.
2. All tests pass: rules tests and the windowed UI smoke test (paste the final lines into the worklog).
3. New screenshots in `docs/screenshots/` for every changed screen.
4. No watermark or white fringe in any new picture (say in the worklog that you checked a zoomed crop).
5. Every new map's walk grid has a grid-overlay preview picture in `tools/preview/` (`<map>_grid.png`).
6. Nothing from `models/` or the asset zips is committed. `git status` is clean when you finish.
7. `HANDOFF.md`, `CLAUDE.md` (if folders or commands changed) and `ASSET_SOURCES.md` are updated.

If something in this file is wrong or out of date, fix the file and say so in the worklog.
