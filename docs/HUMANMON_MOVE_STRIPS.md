# Selected move animations

The initial pass added dedicated strips for Iron Man (including War Machine Armor) and Batman (including Armoured Batsuit). Later passes complete the original nine fighters and the nine bonus Arena fighters. Animation registration does not change move stats or unlocks.

The runtime sheets are re-tiled into 8 columns to keep texture size under 4096 pixels while preserving the source frame size, transparency and detail. The default 1x display doubles the previous animation length, with contact at 0.6 seconds. Options > Combat speed > 2x restores the former attack timing (0.3-second contact). Long moves retain more recovery frames. The same technique keeps the attacker anchored on either platform. Missing or incompatible clips, other characters, and reduced motion use the existing generic row.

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

## Arena-only Arkham Batman

The original Batman entry, its art, and Story data are unchanged. Arena offers one additional Arkham Batman entry with the exact normal and armoured model pair from the final overhaul HTML. FIGHT lists its four ordinary moves. SPECIAL offers the four Batmobile moves from the same studio. The car is in those attack frames; a separate fighter or standalone Batmobile prop is not needed.

The eight attacks have 16 base/transformed clips, no duplicate model sheets, and the legacy vehicle asset filename prefix is retained for the four vehicle moves. Car Overload is a normal power attack with a one-PP cost; it does not damage the user, end the turn beyond a regular action, or force a defeat. For exact source lineage and visual verification, see BATTLE_HTML_ART_SOURCES.md.

## Arena art and timing update

- The Test Arena displays native 128-pixel HD frames on a lighter backing, rather than shrinking them to 112 pixels. In battle the authored effects are preserved; the added game flash is softer over custom effects.
- Awakened Gojo is a transform of Satoru Gojo. The Batmobile is a single-action animation under Arkham Batman's Special menu, not a character, form or replacement.
- Joker and Superman each use their supplied dedicated four-move, 24-frame effect sheets. These are native 128x128 frames rather than wide-reach strips. No transformation sheets were supplied for either fighter; neither is in Story encounters.
- Combat speed applies in Arena and Story battles only. It does not change PP, damage, or overworld timing. Confirm can queue one advance but cannot skip the impact or recovery.
- Miles Morales and Spider-Man 2099 retain their own palette-matched generic attacks; no dedicated final effects bank was supplied for them. See [the source audit](BATTLE_HTML_ART_SOURCES.md) for the exact artwork traced to HTML, linked assets and ZIPs.
