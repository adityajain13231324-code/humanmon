> **OUTDATED (2026-12-01):** describes the old 2v2 prototype (kept in `old_2v2_prototype/`). Current state: `HANDOFF.md`, plan: `docs/PLAN_V2.md`.

# Art handoff (for Gemini / ChatGPT images)

Style: original art in a FireRed-inspired style. Limited palette, 1 px dark outline, flat shading with 2–3 tones. Don't trace or copy existing game sprites.

## Sizes (current plan, provisional)
| Asset | Size | Notes |
|---|---|---|
| Tiles | 16×16 | not used yet |
| Overworld sprites | 16×24 | not used yet |
| **Battle sprites** | **64×64** | idle + attack pose, **side-facing**, facing RIGHT |
| **Portraits** | **48×48** | head and shoulders, facing right or 3/4 |

The game runs at a provisional 320×180, scaled up 4× to 1280×720 without smoothing. **Warning:** the current battle screen has no free space for 64×64 sprites (see IMPLEMENTATION_DECISIONS.md). The final layout will set the real sprite size. Treat the first images as an **Iron Man art test only**.

## File rules
- PNG with a transparent background. No baked shadow or background, no anti-aliased halo; hard pixel edges only.
- Keep at least 2 px of transparent padding on every side.
- **Origin:** bottom-center (feet on the bottom padding line). Keep it in the same place in idle and attack so the sprite doesn't jump when the pose changes.
- Idle and attack must be the same canvas size.
- Exact filenames (paths already listed in `data/characters/humanmons.json`):
  - `assets/battle/<id>_idle.png`, `assets/battle/<id>_attack.png`, `assets/portraits/<id>.png`
  - ids: `iron_man`, `captain_america`, `thor`, `spider_man`, `edward_elric`, `flash`
- None of these files exist yet. The game currently draws coded placeholder panels.

## Mirroring caveat
Your Humanmons face right. If one ever has to face left (enemy side, cutscenes), the cheap option is flipping the image. Flipping reverses asymmetric details: Cap's shield arm, Edward's automail arm, logos and text, Thor's hammer hand. Review each character. Where flipping looks wrong, the character needs a separate left-facing image.

## Not yet
There's no cleanup or conversion tool yet. That step comes after the Iron Man art test. When it does, keep the original images and check the output. Resizing and palette reduction can't fix poor anatomy or costume errors.
