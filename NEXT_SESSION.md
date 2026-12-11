# Next session brief (written 2026-12-12)

## Owner decision: ChatGPT continues the work while Claude is away
- The owner pastes **`NEXT_SESSION_CHATGPT.txt`** into ChatGPT (Codex). ChatGPT does **batch 7**, reports, then
  batch 8 and batch 9 when the owner says "continue". Each batch is on its own branch, stacked:
  `chatgpt/batch-7` (from main + `chatgpt/batch-6` merged in), `chatgpt/batch-8` (from 7), `chatgpt/batch-9` (from 8).
- The whole plan, in order: **`docs/MASTER_PLAN.md`**.
- The owner also makes the Gemini pack 7 pictures from `GEMINI_ASSET_PROMPTS_7.txt` and puts them in
  `aj folder (storing stuff)/gemini_pack_7/`.

## When Claude is back: review the ChatGPT batches, one at a time
For each batch, in order (6, 7, 8, 9):
1. Read the owner's copy of ChatGPT's report and its `docs/IMPLEMENTATION_DECISIONS.md` section.
2. `git diff main...chatgpt/batch-N --stat`, then read the diff. Look for:
   - files it was told to stay out of
   - `models/` or pack pictures committed
   - .import/.uid churn
   - old-save repair for the new `box_slots` / `box_names`
   - anything that shows move effectiveness
3. Run the full check (`python tools/check_everything.py`) in that worktree. Run `ui_smoke` windowed and **look at
   every new screen**, and compare with `docs/ui_before/`. Restore `docs/screenshots` afterwards.
4. Check the hero icons (`assets/ui/hero_icons/`) zoomed in. Every hero should be recognisable, with no blur and no
   white fringes.
5. Fix what's off on the branch. Then tell the owner in plain words what's good and what was fixed, and ask before
   merging. Push only when asked.

Batch 6 contents (not reviewed yet):
- Shinobi Story heroes (move_levels and ultimates)
- the awake-Stone catch bonus
- wild moods in battle: `start_wild_battle(..., mood)`, with the shy escape result
- SPECIAL menu icons
- the Arena level choice

The moods may overlap with Claude's Chapter 1 polish moods (already in main). Check that the map side and the battle
side agree. Batch 6 only conflicts with main in `docs/IMPLEMENTATION_DECISIONS.md`.

## Then Claude's own work (MASTER_PLAN phase 3)
- Put the Gemini pack 6 town props and Kogane ground tiles into Hopewell and Kogane, the same way as the pack 5
  buildings:
  - cut out through `gemini_open()`
  - check placement and walk grid
  - do the white-edge scan (`LEAKS`/`trim_halo` in `tools/use_gemini_pack_5.py`)
  - Reference sheets: `aj folder (storing stuff)/gemini_refs/ref_pack6_*`. The originals come from the owner's
    pack 6 download, like `tools/use_gemini_pack_6.py`.
- Cutscene frame check: the opening and Professor Hale's starter scene.
- Gemini pack 7: the Kogane Bamboo Grove map (the Shinobi heroes' home), cave props, Route 1 props and the ropeway
  station.
- Chapter 1 final sweep, then Chapter 2.

## Where we stopped (2026-12-12)
- `main` = `origin/main` at 3646b6d (town rebuild merged and pushed). The full check had 45 of 46 passing, and the
  one fix (`route1_destinations_test`) passes on its own.
- Owner's own uncommitted edits in the main folder (never touch them):
  - `aj folder/ideas.txt`, `models/*`, `project.godot`, `tools/use_gemini_art.py`
  - the mom portraits, `CHATGPT_PROMPT*.txt`, `GEMINI_ASSET_PROMPTS*.txt`, `IMPROVEMENTS.txt`,
    `LORE_AND_OVERHAUL_PLAN.txt`
- Open owner decisions: `docs/MASTER_PLAN.md` section 6.
