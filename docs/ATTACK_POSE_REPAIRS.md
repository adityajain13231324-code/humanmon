# Targeted authored attack pose repairs

The frame order, impact, move data, and existing effect colors remain unchanged. For base Kamehameha and Chaos Spin the original PNGs also remain unchanged: the sprite renderer applies a temporary drawing material and removes it at the end of the move or on interruption. Arkham Batman's Batarang Volley has a separate transparency-only atlas retouch.

- Goku, Kamehameha: the 22 original frames map to the six model-sheet attack poses. Twenty frames draw dark, opaque reference hair into the original fully transparent gaps. The two aura frames remain unchanged. The complete original beam and every existing visible pixel are preserved.
- Kratos, Chaos Spin: all twenty poses registered against the original model-sheet attack row; 1,970 audited lower-body texels are drawn from the cleaned poses. The original alpha gate protects every baked effect. The mask deliberately omits borderline areas and known overlaid flames.
- Arkham Batman, Batarang Volley: the cleaned idle sheet does not match the attack poses. Retouched the original pose silhouettes directly. The audit checked all 16 frames: exactly 862 transparent pixels gained opaque shadow color inside the selected lower-body regions, and no existing visible RGBA pixel changed. The original cape, projectile, and contact timing remain unchanged.

Kratos source hashes for the verified mask:
- Authored atlas: 2873777976fade3517c9d7c6dbb7429d457a1b99677fa974fd48385dd1da4212
- Clean model donor: 4f1db4e3e0653ae7cf762dcaf96942b76041d85553229411ea89b26aa14fa8ee

Run a rendered Godot session with res://tests/pose_repair_regressions.gd to compare both directions of every affected frame. The check rejects any change outside the authorized silhouette areas or to any already-visible original pixel.

## Roster playback and fast transformation regression

Training runs preserve the dummy's HP and every move's PP. The rendered test exercises the actual Fight, Special, Transform, and Batmobile buttons at both battle speeds, checks that each authored move reaches contact, and confirms the correct idle form returns. It presses through text immediately to catch the transform race: an outstanding form swap used to cancel the first move after transforming.

Run with a disposable user profile:
- 1x: godot --path . --max-fps 60 --script res://tests/full_training_render.gd -- --1x
- 2x: godot --path . --max-fps 60 --script res://tests/full_training_render.gd -- --2x
- Optionally set HUMANMON_MATRIX_ARTIFACTS to an existing directory for authored contact captures.

Arkham's before/after SHA256:
- Before: b7d2c7d22cbf9e705166a752b5522a67eca820859bae678911d25f8be565c90a
- After: d690daa5156f54f551c64d606c49ca2235cc8c63ec744167f4b7b678635a3230
## Additional visual fixes found in the full playtest
- Goku: registered the original body poses and used the cleaned matching hair silhouettes for the other seven dedicated strips. Base Kamehameha retains its earlier rendered repair. The Super Saiyan sheet includes idle, attack, hurt, and defeat restorations; the intact aura and white hit flash remain unchanged. Missing gold pixels use a palette constrained to the existing highlight and shadow colors.
- Arkham: matched additional base and alternate-form leg poses to the original body contours, including the close-up impact frames. This changes only missing body pixels; the projectile and cape effects, vehicle moves and all data are unchanged.
- All fifteen additional images retained their size and every existing visible pixel in the decoded RGBA comparison. There is no edited collision, hit timing, animation length, or balance data in this follow-up.
- Kratos: the previously audited Chaos Spin leg repair also provides a donor for registered poses in seven more clips. The transfer only adds pixels from that known mask where the pose and alignment can be confirmed; unmatched effect-covered frames are left as authored. Existing flames, particles, hit behavior, and timing are unchanged.
## Gemini repaired-strip review

The separately delivered 32-strip pack was compared to the active atlases.
- Kratos: accepted both complete Frost Throw clips, and the non-flagged frames in both forms of Leviathan Cleave and Spartan Shield Bash. The six strips were repacked into the runtime's 8-column layout without changing dimensions, frame indices, contact settings, or any pixel with authored alpha in the v7 source. Leviathan frames 8–11 and Shield Bash frames 7–9 (one-based) retain the installed art because the repair report flags effect overlaps.
- Goku and Chaos Spin retain the installed repairs: the broader alternative fill on these clips did not justify replacing the closer existing silhouettes. The referenced Batman v2 clips are different animations, not a lossless patch to the installed Batman/vehicle art; those are unchanged.
