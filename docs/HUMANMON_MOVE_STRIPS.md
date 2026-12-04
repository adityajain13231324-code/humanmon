# Selected move animations

HUMANMON now plays dedicated strips for Iron Man (including War Machine Armor) and Batman (including Armoured Batsuit). This covers the four moves already defined for each fighter. No moves, stats, or unlocks were added.

The runtime sheets are re-tiled into 8 columns to keep texture size under 4096 pixels while preserving the source frame size, transparency and detail. The attack uses the existing hit point at 0.3 seconds; long moves retain more recovery frames. The same technique keeps the attacker anchored on either platform. Missing or incompatible clips, other characters, and reduced motion use the existing generic row.

Source: the owner's supplied, organized Batch 1 (Iron Man) and Batch 2 (Batman) Pro Wide-Reach Fighting Move packs. The Batch 2 art matches the current Batman idle palette; the newer Batman overhaul uses a different look and is not included. Only selected PNG frame data is integrated, not the raw packs, previews or source files. This private-project provenance does not establish commercial distribution rights.

## Phase one: all nine existing battle fighters

The seven additional fighters have four dedicated moves each in both forms (56 new runtime PNGs; 72 total including the previously integrated Iron Man and Batman).
- Batch 1: Black Widow, Captain America, Spider-Man, and Thor.
- Batch 2: Deadpool, Edward Elric, and the Flash.

Clip metadata is taken from the corresponding declared first impact. Multi-hit accents in artwork do not add damage events. The staged BattleScreen helper already picks the texture using the displayed form, so an action that plays before the transform visual still uses the base palette. No balance, unlock, or roster data changed in this integration.

Existing test command: run Godot editor import on an isolated copy, then run `--headless --path . -s res://tests/move_strips.gd`. This checks all catalogued moves in both forms and on both sides, as well as unsupported and reduced-motion fallback paths.

Not included: Batch 3 or Gojo, which require additional combat registrations; the alternate Batman overhaul, which does not share the current bank's matching idle look; or the generator/review HTML.
