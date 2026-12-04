# Targeted authored attack pose repairs

This update does not alter the original move PNGs, frame order, impact, move data, or effect colors. The sprite renderer uses a temporary drawing material for the following two base-form clips, and restores the previous material when the move ends or is interrupted.

- Goku, Kamehameha: the 22 original frames map to the six model-sheet attack poses. Twenty frames draw dark, opaque reference hair into the original fully transparent gaps. The two aura frames remain unchanged. The complete original beam and every existing visible pixel are preserved.
- Kratos, Chaos Spin: all twenty poses registered against the original model-sheet attack row; 1,970 audited lower-body texels are drawn from the cleaned poses. The original alpha gate protects every baked effect. The mask deliberately omits borderline areas and known overlaid flames.
- Arkham Batman, Batarang Volley: no runtime patch. The supplied clean plate uses different leg poses and scale, and none aligned reliably to the original attack. The already-fixed base/idle art and original attack remain in use. No transformed clip was approved by this comparison.

Kratos source hashes for the verified mask:
- Authored atlas: 2873777976fade3517c9d7c6dbb7429d457a1b99677fa974fd48385dd1da4212
- Clean model donor: 4f1db4e3e0653ae7cf762dcaf96942b76041d85553229411ea89b26aa14fa8ee

Run a rendered Godot session with res://tests/pose_repair_regressions.gd to compare both directions of every affected frame. The check rejects any change outside the authorized silhouette areas or to any already-visible original pixel.
