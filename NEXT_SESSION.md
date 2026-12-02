# Next session brief (written 2026-12-02)

## Owner decision: Gemini continues the work for now
- Gemini works on its own branch (`gemini/...`) from **`docs/GEMINI_HANDOFF.md`** (start file: `GEMINI.md`).
- When it's done, Claude **reviews that branch** before anything is merged: read `docs/GEMINI_WORKLOG.md`, diff the
  branch, run both test suites, look at the new screenshots, check for watermarks/white fringes and wrong walk grids,
  and make sure no `models/` or pack files were committed. Then tell the owner in plain words what's good and what to fix.

## Where we stopped
- Everything is committed and pushed to `main`. Tests: 1479 rules checks, 173 UI checks, all passing.
- Walking is fixed-tick FireRed style (2 px a frame walking, 4 running). White fringes removed from Gemini
  cut-outs (`_clean_edges`, `_fill_coat` for Hale's coat).
- **Gemini watermark removed from every Gemini picture in the game** (9 rooms + 6 battle backgrounds), and it now
  happens automatically: all Gemini art is loaded through `gemini_open()` in `tools/gemini_watermark.py`.
  It reverses the 30% white star exactly. Two busy spots are in its `CONFIRMED` table (Mart: undo, Town Hall: rebuild,
  because Gemini colour-reduced that picture). It prints "CHECK BY EYE" when unsure. Always look at a before/after crop.
- Art + game-feel plan: **`docs/ART_STYLE.md`** (rules, palette, grass/path/water depth, juice list, recommended order).
- Owner ideas added to `aj folder (storing stuff)/ideas.txt`: Town Map in the bag, unskippable story dialogue at
  the start, a Humanmon "dex" (Hero Codex), plus Claude's suggestions.
- Earlier today: 7 Gemini rooms, Gemini Center + Mart, rebuilt cutscene gauntlet, FireRed walking, Gemini faces.

## New Gemini pack checked (not wired in yet): `humanmon_batch1_maps_bgs_core_cast.zip`
Unzipped copy: scratchpad `packs/batch1` (re-unzip into a new scratchpad folder if it's gone). No watermark found in it.
- **North Meadow** 1280x768 (40x24) and **Route 1** 1536x1152 (48x36): `_day/_dusk/_night` ground + `_above` layer +
  walk grid text. Good quality, richer than our town. Grids must be checked tile by tile against the picture before
  use (Gemini grids were wrong before). Route 1 has ledges (`L`), a stream with a bridge, rest cabin (door `D`),
  cave mouth, six-pedestal clearing.
- Battle backgrounds 640x360: North Meadow day/night, Rest Cabin inside, Route 1 cave (flat colour bands top and
  bottom; the bottom one sits under the menu).
- `max_walk_128x192` (4x4 walking Max) and `plaza_jogger_walk_128x192`: check frame by frame that the gauntlet stays
  on the same hand before using.
- Portraits 64x64: Hale (normal/happy/thinking/worried), Max (normal/happy/determined/sad/startled),
  Mom (normal/happy/worried/amused). These fill the moods we were missing.

## Next (recommended order, see docs/ART_STYLE.md)
1. North Meadow + Route 1 from the pack (grids, day/dusk/night, above layer, warps, wild areas, new battle backgrounds, new mood faces).
2. Pixel font for all UI text (our own, made by a tool).
3. Tall grass hides your legs + sway + rustle; wall-bump sound; battle intro swirl; door animation.
4. Gemini prompt for a Hopewell Town map in the North Meadow style + a style sheet picture, so the town stops looking flat.
5. Story: unskippable opening dialogue (Hale explains the gauntlet, Stones, Blots), Town Map item, Hero Codex screen.
6. Battle effects from the Gemini FX strips; Route 1 trainers.

## Rules
- Look at every changed screen (screenshots) before saying it's done.
- **Every Gemini picture loses its watermark** (`gemini_open`), every time.
- Don't commit `models/` or `aj folder (storing stuff)/` pictures. Push only when the owner asks.
- Unzip packs into the scratchpad, never into the project; run nothing from inside them.
