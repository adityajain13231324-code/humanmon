# Attack strip V3 intake

Source: `humanmon_repaired_strips_v3_all32.zip` (SHA-256 `fb2bdcfc6f1938633b3db4936423e7dc5eb8c40a5e5e32e5c8d375ad412c8c99`). Compared to the installed art at `75e1b8e`, the prior separately delivered repair pack, and the original Gemini move strips for each candidate (v7 for Goku and Kratos, Batman overhaul v2 for the Batman candidates). The ZIP report's “changed” counts are relative to the originating studio art, not the installed build.

## What shipped

Donor pixels from the V3 Kratos pack only, not replacement atlases:

| Move | Classic new visible pixels | Spartan Rage new visible pixels | Frames untouched on purpose |
| --- | ---: | ---: | --- |
| Frost Throw | 83 | 72 | None excluded |
| Leviathan Cleave | 103 | 88 | 8–11, where the charge and axe effects cross the body |
| Spartan Shield Bash | 158 | 141 | 7–9, where the shield effect crosses the body |

The 645 new pixels were transparent in the installed PNGs. They are opaque, from matching coordinates in both V3 forms, and on the dark leg and lower-skirt contours confirmed in frame-by-frame contact sheets. Requiring both forms to agree at the same coordinate rules out additions specific to the Spartan Rage flame effect. Where the candidates disagree or the donor is not on the verified contour, the installed art remains. This is a small edge repair, not a new look for Kratos.

## What did not ship

- Goku (8 candidates): the installed hair work is closer to the model-sheet silhouette. V3 adds broader opaque outlines in both forms, including during the dash and beam. The installed textures, including base Kamehameha’s render-time repair, remain.
- Kratos Chaos Spin (2 candidates): the installed base rendering has a deliberately bounded mask, and the transformed V3 alternative replaces broader edge shapes around already-reviewed flames and motion smear. Kept both installed versions.
- Arkham Batman and Batmobile (16 candidates): they use a different Gemini studio export from the installed attack strips. A matching cell count did not imply matching poses or FX. For example, after regridding, the V3 armoured Batarang alone would clear 78,851 currently visible texels and change another 30,306 (RGB or alpha). Kept both installed suit kits and vehicle effects.

## Checks

All 32 source strips were matched to a catalog entry and counted as 384×128 frames. The six shipped atlases retained the original eight-column layout, dimensions, frame order, empty padding, and every already-visible RGBA pixel. The excluded full frames compare exactly in decoded RGBA. The original v7 opaque and semitransparent pixels were unchanged. No attack catalog, contact frame index, renderer, or effect code changed.
