"""Fills the see-through holes in the map ground pictures (2027-01-02).

Several map makers drew soft shadows (under a wall's edge, a terrace, a bridge, the ropeway deck) with ImageDraw on the
ground picture itself. On an RGBA picture ImageDraw replaces pixels instead of laying the colour over them, so those
strips became see-through, and in the game whatever is behind the map showed through: thin green or dark bands under
walls, props and bridges. The makers now use pixelart.shade_rect; this tool mends the pictures already made without
redrawing them: each see-through pixel takes the nearest solid pixel below it (or above, left, right) as the ground it
was meant to darken, and the shadow colour is laid over that, as it was meant to be.

    python3 tools/fill_ground_holes.py            # mends every map's ground picture in place
    python3 tools/fill_ground_holes.py --check    # only reports (exit 1 if any hole is left)
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEARCH = [(0, d) for d in range(1, 13)] + [(0, -d) for d in range(1, 9)] + \
         [(d, 0) for d in range(1, 9)] + [(-d, 0) for d in range(1, 9)]


def ground_pictures():
    out = []
    for f in sorted(glob.glob(os.path.join(ROOT, 'data', 'maps', '*.json'))):
        try:
            m = json.load(open(f, encoding='utf-8'))
        except ValueError:
            continue
        g = str(m.get('ground', ''))
        if g.startswith('res://'):
            out.append((os.path.basename(f)[:-5], os.path.join(ROOT, g[len('res://'):])))
    return out


def mend(path):
    a = np.array(Image.open(path).convert('RGBA')).astype(float)
    alpha = a[..., 3]
    holes = alpha < 255
    n = int(holes.sum())
    if n == 0:
        return 0
    h, w = alpha.shape
    base = np.zeros((h, w, 3))
    found = np.zeros((h, w), bool)
    ys, xs = np.nonzero(holes)
    for dx, dy in SEARCH:
        todo = ~found[ys, xs]
        if not todo.any():
            break
        ty = np.clip(ys + dy, 0, h - 1)
        tx = np.clip(xs + dx, 0, w - 1)
        ok = todo & (alpha[ty, tx] >= 255)
        base[ys[ok], xs[ok]] = a[ty[ok], tx[ok], :3]
        found[ys[ok], xs[ok]] = True
    k = (alpha[ys, xs] / 255.0)[:, None]
    fill = np.where(found[ys, xs][:, None], base[ys, xs], a[ys, xs, :3])
    a[ys, xs, :3] = fill * (1 - k) + a[ys, xs, :3] * k
    a[ys, xs, 3] = 255
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA').save(path, optimize=True)
    return n


def main():
    check = '--check' in sys.argv
    left = 0
    for mid, path in ground_pictures():
        if not os.path.exists(path):
            continue
        if check:
            n = int((np.array(Image.open(path).convert('RGBA'))[..., 3] < 255).sum())
            if n:
                print('%s: %d see-through pixels in the ground picture' % (mid, n))
                left += n
            continue
        n = mend(path)
        if n:
            print('%s: mended %d pixels' % (mid, n))
    if check:
        print('GROUND HOLES: %s' % ('none' if left == 0 else '%d pixels left' % left))
        sys.exit(1 if left else 0)


if __name__ == '__main__':
    main()
