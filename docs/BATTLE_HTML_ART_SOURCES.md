# Battle art source audit

Scope: the project’s supplied `models/organized/animation_packs` and authorized `models` / `aj folder (storing stuff)` trees. This audit distinguishes self-contained final HTML, linked preview assets, and the adjacent authored attack bank. It does not assume an earlier studio or plain character sheet is a final move.

| Source | Roster / material | Runtime match |
| :-- | :-- | :-- |
| `batch_01_pro_moves/battle_move_previewer.html` | Black Widow, Captain America, Iron Man, Spider-Man, Thor. Each move/form appears in the HTML’s `ENTRIES`. | 40 external FX-bearing strips, 740 frames. Exact decoded pixels. |
| `batch_02_pro_moves/battle_move_previewer_batch2.html` | Original Batman, Deadpool, Edward Elric, the Flash. Each move/form appears in the HTML’s `MANIFEST`. | 32 external FX-bearing strips, 580 frames. Exact decoded pixels. |
| `batch_03_character_animations_v6/humanmon_batch3_animations_studio.html` | Aerith, Boba Fett, Darth Vader, Dio, Goku, Hulk, Kratos, Loki. `ROSTER` embeds both forms of each generic four-row model. | 16 model PNGs byte-for-byte. This studio does not contain named move strips. |
| `batch_03_pro_moves_v7/pro_moves_manifest_batch3.json` | Exact same eight characters; each fighter entry lists four named attacks, both forms, source timing and individual strip names. Includes Kratos’s Leviathan Cleave and Goku’s Kamehameha. | 64 adjacent authored FX-bearing strips, 1,108 frames. Exact decoded pixels. No final HTML for the v7 bank was found in scope. |
| `batman_8_moves_overhaul/humanmon_batman_8moves_overhaul_studio.html` | Arkham Batman. `MOVES` embeds four standard and four vehicle attacks, both forms. `SHEETS` embeds two Arkham models. | 16 strips, 312 frames byte-exact as decoded pixels, plus both model PNGs byte-for-byte. |
| `gojo_overhaul/humanmon_gojo_overhaul_studio.html` | Satoru Gojo (`gojo_satoru`). `MOVES` embeds Lapse Blue, Reversal Red, Hollow Purple and Unlimited Void in both forms. | 8 strips, 192 frames exact as decoded pixels, plus `gojo.png` / `gojo_six_eyes.png` byte-for-byte, including the Awakened Gojo outfit. |

The dedicated move FX are in the art the studios draw with `drawImage()`. The additional canvas layers in these final move previews are framing, ground or target guides (and target flash feedback), not a missing particle system. Those guides do not belong in the game. The older procedural Sprite Studio pages and the audio-only Ink Monster draft are not replacements for any of these final clips. Across 12 supplied ZIPs (364 entries), the only HTML entry was a duplicate of the first batch previewer.

Each installed atlas uses an eight-column grid of 384×128 frames. The validator reverses the packing and compares decoded ARGB checksums rather than comparing encoded PNG bytes after packing. It verifies 160 move atlases (2,932 attack frames) and 20 model PNGs. It does not copy art, run HTML scripts, require a browser, or alter the project. The optional `-ShowCatalog` argument lists the matched source and runtime file for each frame set.

```powershell
.\tools\audit_battle_html_art.ps1 -AssetRoot '<organized animation_packs path>' -ProjectRoot . -ShowCatalog
```

An exact asset comparison does not guarantee the game displays every visible pixel or source frame. In particular, the older Arena preview scaled 128-pixel art down to 112 with nearest-neighbor filtering, and old battle timings compressed wide source clips. Those are presentation, not extraction, issues.

## Downloads candidates

The authorized Downloads search also found two earlier Batch 3A/3B HTML previewers inside humanmon_batch3_group_a_kratos_aerith_goku_loki.zip and humanmon_batch3_group_b_boba_vader_dio_hulk.zip. Both manifests call the moves proposed_until_added_to_game_data; their ZIP members are dated Dec 2, 15:54 IST, earlier than the explicitly named humanmon_batch3_pro_moveset_all8_v7_final.zip manifest (20:06 IST). The 32 older strips have only base palettes, 12 are proposed utility/heal/buff actions, and just six move IDs overlap the current bank. Representative old Kratos and Goku silhouettes and impact frames visibly use a different, flatter art style. They do not replace the later final visual set. The older Spider-Hero studio has generic Miles and future2099 palette sheets, not a matching final per-move effects bank; no canonical effects were borrowed for these palettes.

## Joker and Superman: independent native authoring packs

The supplied Joker and Superman ZIPs contain one six-column by four-row fighter sheet and four dedicated 24-frame attack sheets each. Their 768×512 RGBA PNGs are imported byte-for-byte: 128×128 frame, six columns, no stretching or padding, and no alternate forms. Effects occupy the authored square, not an invented reach extension. These two packs have no matching HTML or timing manifest: the contact frames (zero-based) were picked from visible effect peaks in the native frames rather than attributed to an HTML source.

- Joker: Razor Cards 12, Joy Buzzer 9, Laughing Gas 14, Bang Cannon 13.
- Superman: Heat Vision 10, Arctic Breath 10, Super Dash Punch 9, Solar Flare 10.

| Archive basename | Entry | Previous runtime path | Bytes | SHA-256 |
|---|---|---|---:|---|
| joker_humanmon_pack.zip | joker.png | assets/battle/sheets/joker.png | 273179 | 6784f38fb22ca0a4b9bf9415a5b1973c7f4d1159454dd806ef68829b8c063138 |
| joker_humanmon_pack.zip | joker_attack1_razor_cards_24f.png | assets/battle/move_strips/joker_classic_razor_cards.png | 290283 | 2458c09b84ca82b863f4cd6a10c041e916d7248e395b935f63949ced2651525f |
| joker_humanmon_pack.zip | joker_attack2_joy_buzzer_24f.png | assets/battle/move_strips/joker_classic_joy_buzzer.png | 301727 | 83b3eb29e927aff4bdb664a9d68e91cb7d6e20fcfd172af612068af2869e8a87 |
| joker_humanmon_pack.zip | joker_attack3_laughing_gas_24f.png | assets/battle/move_strips/joker_classic_laughing_gas.png | 344065 | bcc676f60c4cae2da7e2dafa18d7791ea348036dbdd9406a386e6f90b64dd512 |
| joker_humanmon_pack.zip | joker_attack4_bang_cannon_24f.png | assets/battle/move_strips/joker_classic_bang_cannon.png | 338890 | ec56207b364d63019947cdf385fa18f9adeeeb6c4a4ac19c1d12d21b02791cad |
| superman_humanmon_pack.zip | superman.png | assets/battle/sheets/superman.png | 299883 | 05aca8680a1c6c0c82d4c3aa47f55b2efd3f5c81007ceb9f888c837b6fe81717 |
| superman_humanmon_pack.zip | superman_attack1_heat_vision_24f.png | assets/battle/move_strips/superman_classic_heat_vision.png | 370800 | 99b35bb934bc1bf7631b2745b679114380ec24bece39a3fc5c07ba96ae3969e8 |
| superman_humanmon_pack.zip | superman_attack2_arctic_breath_24f.png | assets/battle/move_strips/superman_classic_arctic_breath.png | 383340 | a136b61a45ba712876f08168344d227fe3e2881f6389fea3968f8d25dad53266 |
| superman_humanmon_pack.zip | superman_attack3_super_dash_punch_24f.png | assets/battle/move_strips/superman_classic_super_dash_punch.png | 319326 | 97c1026044d736016899c0eaa1efa12feef6c6d8b4f89c887bb891704c42fc99 |
| superman_humanmon_pack.zip | superman_attack4_solar_flare_24f.png | assets/battle/move_strips/superman_classic_solar_flare.png | 427368 | 1c0e1262efa507f9d0ca265965f196c754ad70ea5eb38dd5e8e5bf82a8fa8570 |
## Corrected matching poses

The cleaned Goku, Kratos and Arkham Batman base sheets from the supplied
humanmon_all_characters_clean_pack.zip replace the original model plates. They
restore interior alpha that was absent in the preview source, particularly
Goku's hair, Kratos's legs and Arkham Batman's boots. The dedicated wide
attack strips, classic Batman and all transformed sheets still use their
original matching sources. The audit verifies the three replacement digests.
