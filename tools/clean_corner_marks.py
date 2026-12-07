"""Finishes the Gemini sparkle clean-up on the four post-Route 1 maps.

* The fork's ground (route1_upper_day_ground.png) still had its star: it is reversed here with the same exact
  un-blend as tools/gemini_watermark.py, using the star measured on that picture.
* On every map, the first clean-up left a faint outline where the star's edge was (the reversal is least exact on
  pixels the star only partly covered). Those outline pixels are redrawn from their clean neighbours.

The star positions below were measured on the original Gemini pictures (gemini_watermark.locate with a wider size
search, because these maps are larger than the pictures that tool was tuned on).

    python tools/clean_corner_marks.py
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gemini_watermark as gw  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STARS = {
    'assets/overworld/route1/route1_upper_day_ground.png': (1375.77, 991.79, 29.71, 29.51),
    'assets/overworld/route1_destinations/kogane_crossing_ground.png': (1146.5, 826.58, 25.08, 24.96),
    'assets/overworld/route1_destinations/windline_ridge_ground.png': (917.5, 661.51, 18.98, 19.01),
    'assets/overworld/route1_destinations/sable_ink_cave_ground.png': (1031.98, 771.5, 23.1, 22.96),
}


def main():
    for rel, (cx, cy, r, ry) in STARS.items():
        path = os.path.join(ROOT, rel)
        im = Image.open(path).convert('RGBA')
        arr = np.asarray(im).astype(float)
        rgb, alpha = arr[..., :3], arr[..., 3]
        h, w, _ = rgb.shape
        cov = gw.coverage(h, w, cx, cy, r, ry=ry, power=gw.POWER)
        # still there? the mark brightens everything under it by ~30% of the way to white
        inner = cov > 0.98
        ring = ndimage.binary_dilation(cov > 0.02, iterations=6) & (cov == 0)
        lift = rgb[inner].mean() - rgb[ring].mean()
        did = []
        if lift > 18:
            rgb = gw._undo(rgb, cov * gw.STRENGTH)
            did.append('reversed the star (it was %.0f brighter)' % lift)
        band = ndimage.binary_dilation((cov > 0.02) & (cov < 0.98), iterations=2)
        rgb = gw.rebuild(np.clip(rgb, 0, 255), band)
        did.append('redrew %d outline pixels' % int(band.sum()))
        out = np.dstack([np.clip(np.rint(rgb), 0, 255), alpha]).astype(np.uint8)
        Image.fromarray(out, 'RGBA').save(path, optimize=True)
        print(rel, '-', ', '.join(did))


if __name__ == '__main__':
    main()
