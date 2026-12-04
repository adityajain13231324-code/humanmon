# Selected move animations

The initial pass added dedicated strips for Iron Man (including War Machine Armor) and Batman (including Armoured Batsuit). Later passes complete the original nine fighters and the nine bonus Arena fighters. Animation registration does not change move stats or unlocks.

The runtime sheets are re-tiled into 8 columns to keep texture size under 4096 pixels while preserving the source frame size, transparency and detail. The attack uses the existing hit point at 0.3 seconds; long moves retain more recovery frames. The same technique keeps the attacker anchored on either platform. Missing or incompatible clips, other characters, and reduced motion use the existing generic row.

Source: the owner's supplied, organized Batch 1 (Iron Man) and Batch 2 (Batman) Pro Wide-Reach Fighting Move packs. The Batch 2 art matches the current Batman idle palette; the newer Batman overhaul uses a different look and is not included. Only selected PNG frame data is integrated, not the raw packs, previews or source files. This private-project provenance does not establish commercial distribution rights.

## Phase one: all nine existing battle fighters

The seven additional fighters have four dedicated moves each in both forms (56 new runtime PNGs; 72 total including the previously integrated Iron Man and Batman).
- Batch 1: Black Widow, Captain America, Spider-Man, and Thor.
- Batch 2: Deadpool, Edward Elric, and the Flash.

Clip metadata is taken from the corresponding declared first impact. Multi-hit accents in artwork do not add damage events. The staged BattleScreen helper already picks the texture using the displayed form, so an action that plays before the transform visual still uses the base palette. No balance, unlock, or roster data changed in this integration.

Existing test command: run Godot editor import on an isolated copy, then run `--headless --path . -s res://tests/move_strips.gd`. This checks all catalogued moves in both forms and on both sides, as well as unsupported and reduced-motion fallback paths.

The raw generator and review HTML are not part of the runtime.

## Phase two: bonus Arena fighters

Batch 3 Pro Wide-Reach v7 supplies 64 clips (Aerith, Boba Fett, Darth Vader, Dio, Goku, Hulk, Kratos, and Loki). The owner's Gojo Overhaul supplies 8 more. Both are paired with the matching runtime base/transformed character records from the separate Arena roster changes. The catalog uses those exact fighter and move IDs. Gojo's art filenames use the prefix gojo; its combat registration and runtime atlas filenames use gojo_satoru.

Atlases use the same eight-column frame grid as the prior packs, preserving decoded ARGB pixels during retiling, including translucent effect edges. Only runtime atlases and Godot metadata are present. The source packs and their standalone preview tools remain outside the game.

The targeted regression covers every base/transformed move on both sides for all 18 fighters in both phases. This validates actual battle dispatch, not the presentation or sound of all 144 distinct clips.

## Arena-only Batman variants

The original Batman entry, its art, and Story data are unchanged. Page 3 in the Test Arena offers two new entries with unique IDs. Arkham Batman uses the same four ordinary move IDs as the original, but the darker base and armoured art and the matching attack tiles from the owner's Arkham overhaul. Batman (Batmobile) shares the same two character sheets and uses the four vehicle-specific move IDs. The vehicle itself is in the attack frames; the standalone Batmobile prop is not needed at runtime.

Each move has a base and an armoured atlas, so the variants add 16 dedicated clips plus two shared model sheets. The vehicle kit unlocks Car Overload at level 12. It is a normal power attack with 1 PP; no self-destruction, forced defeat, recoil, or special status mechanic is applied. An Ether can refill it as it can other moves. Neither variant is available as a Story starter or wild catch.
