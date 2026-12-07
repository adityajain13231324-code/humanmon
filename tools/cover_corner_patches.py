"""Hides the square "patches" in the bottom-right corners of three post-Route 1 maps.

Where Gemini's sparkle used to sit, the maps had a square of trees pasted over from the left, leaving straight seams
through the trees. This stamps a few whole round trees (cut from Kogane Crossing's own art) over the seams, so the
corner reads as a dense clump of forest instead of a cut-and-paste. The corners are outside the walkable area.

    python tools/cover_corner_patches.py      (safe to run again: the same trees land on the same pixels)
"""
import os

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEST = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
TREE_FROM = (os.path.join(DEST, 'kogane_crossing_ground.png'), (214, 798, 306, 912))   # a lone round tree on grass
# map -> where the pasted square starts (its left and top seams); it runs to the right and bottom edges
PATCHES = {
    os.path.join(DEST, 'kogane_crossing_ground.png'): (1209, 889),
    os.path.join(ROOT, 'assets', 'overworld', 'route1', 'route1_upper_day_ground.png'): (1461, 1077),
    os.path.join(DEST, 'windline_ridge_ground.png'): (967, 711),
}


def tree_sprite():
    path, (x0, y0, x1, y1) = TREE_FROM
    c = np.asarray(Image.open(path).convert('RGB')).astype(int)[y0:y1, x0:x1]
    grass = (c[..., 1] > 150) & (c[..., 1] > c[..., 0] + 40)
    lab, _ = ndimage.label(grass)
    edge = set(lab[0]) | set(lab[-1]) | set(lab[:, 0]) | set(lab[:, -1])
    edge.discard(0)
    solid = ~np.isin(lab, list(edge))
    parts, n = ndimage.label(solid)
    sizes = ndimage.sum(solid, parts, range(1, n + 1))
    tree = parts == (1 + int(np.argmax(sizes)))       # only the tree itself, not the bits around it
    ys, xs = np.nonzero(tree)
    tree = tree[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    rgb = c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return rgb, tree


def stamp(img, rgb, mask, cx, cy, canopy_cy):
    """Puts the tree so its canopy centre lands on (cx, cy)."""
    h, w = mask.shape
    x0, y0 = int(cx - w / 2), int(cy - canopy_cy)
    for y in range(h):
        for x in range(w):
            X, Y = x0 + x, y0 + y
            if mask[y, x] and 0 <= X < img.shape[1] and 0 <= Y < img.shape[0]:
                img[Y, X, :3] = rgb[y, x]


def main():
    rgb, mask = tree_sprite()
    canopy_cy = int(mask.shape[0] * 0.36)      # the round crown sits in the top ~70% of the sprite
    for path, (sx, sy) in PATCHES.items():
        img = np.asarray(Image.open(path).convert('RGBA')).copy()
        # three trees: one over the corner where the seams meet, one down the left seam, one along the top seam
        for cx, cy in ((sx + 62, sy + 4), (sx + 6, sy + 10), (sx + 4, sy + 64)):
            stamp(img, rgb, mask, cx, cy, canopy_cy)
        Image.fromarray(img, 'RGBA').save(path, optimize=True)
        print(os.path.basename(path), 'covered the square at', (sx, sy))


if __name__ == '__main__':
    main()
