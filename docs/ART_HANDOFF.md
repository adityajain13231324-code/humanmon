# Art handoff: how a character's art gets into the game (2026-12-01)

## The format (same as the files in `models/`)
- **One PNG sprite sheet per look:** 384×256 pixels, a transparent background, and 6 columns × 4 rows of **64×64** frames.
  | Row | Animation | In the game |
  |---|---|---|
  | 0 | idle | Loops all the time |
  | 1 | attack | Plays once when the fighter uses a move. The hit lands at frame 3 (0.3 s) |
  | 2 | hurt | Plays once when the fighter is hit. Frame 0 is the white hit-flash |
  | 3 | defeat | Plays once on a knock-out and holds the last frame, then fades out |
- The character **faces right**. The game flips enemies automatically so they face left.
- The feet stand on the line at y ≈ 60–61 in every frame (pivot 0.5, 0.94).
- Make the sheets with the Gemini prompt in `docs/AI_PROMPTS.md`. Export with **Export PNG sheet**.

## Adding a sheet (Claude does this; listed here so it's clear)
1. Copy the PNG to `assets/battle/sheets/<character_id>.png`. Transform looks are named `<character_id>_<look>.png`.
2. In `data/characters/*.json`, add `"sheet": "res://assets/battle/sheets/<character_id>.png"` to the character. Add `"sheet_transform"` too if there's one.
3. Run the tests. They check that each sheet is 384×256 with a transparent background. A wrong path gives a clear error on the start screen.

## Done so far
| Character | Sheet | Transform sheet |
|---|---|---|
| Iron Man | `iron_man.png` (from `models/iron man model (2).png`) | `iron_man_war_machine.png` (from `models/war machine model (1).png`) |
| Spider-Man | `spider_man.png` (from `models/spider_hero_classic_384x256.png`) | `spider_man_symbiote.png` (from `models/spider_hero_symbiote_384x256.png`) |

The transform sheets are stored but not used until the SPECIAL → Transform milestone (M2).
Everyone else shows a coloured box with initials and "(no art yet)".

## Still needed
See `docs/CHARACTER_LIST.md` ("Art order") and the asset list in `docs/RESEARCH_FIRERED_AND_REPOS.md`.
