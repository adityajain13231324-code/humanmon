# Shinobi pack and combat pacing

**Where to play:** Test Arena or Training. Use the roster arrows, Page Up/Page Down,
or gamepad shoulders. The eight fighters are on pages 3 and 4.

Naruto, Sasuke, Kakashi, Itachi, Madara, Minato, Rock Lee and Gaara each have four
moves under Fight and one finisher under **Special → Jutsu**. All five are ready at
level 1. Training does not spend PP or write progression. In regular battles,
defensive techniques use the existing one-turn Guard or Counter rule plus a light
attack. No new random encounters, starter choices or Story placement were added.

The selected field sprite shows how each fighter looks on the 32-pixel map grid
without spawning them in the story. The zipped base battle and field sheets are
unaltered. The Studio's original actor, behind-target, front-target and stage
effect images were imported as native layers, not flattened onto a background.
The HTML preview is not part of the running game.

## Pace
- **1×** (default): twice the animation time of the previous 1×. The new studio
  moves are also doubled relative to their authored 1× pace.
- **2×**: approximately the previous 1×, or the new studio pack's original pace.
- **3×**: three times the new default speed.
- **4×**: the previous 2× pace.

Speed changes presentation, not PP, damage, turn order, or overworld time.
The chosen label persists in Options. Existing saves, manual slots and settings
remain compatible.

## Verification
- `tests/shinobi_roster_qa.gd`: all 40 actions legal, menu and field previews work,
  one action spends one PP, and no Story spawns are added.
- `tests/shinobi_studio_regressions.gd`: frame boundaries, registered textures,
  both battle orientations, Reduced Motion and all four speeds.
- `tests/shinobi_studio_live.gd`: actual Training move cards, contact, native
  sound cue dispatch, idle recovery and unchanged Training HP/PP. Set
  `HUMANMON_STUDIO_SPEED` to 1x, 2x, 3x or 4x for each run.
- `tests/full_training_render.gd`: existing 168 authored/fallback moves and
  forms at each of those speeds. `tests/combat_speed_regressions.gd` separately
  measures wall-clock contact through a real Story and Arena attack loop.
