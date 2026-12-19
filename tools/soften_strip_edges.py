"""Soft edges for wide move strips: an effect drawn up to the top or the far side of its 384x128 frame
(Hulk's gamma pillars, Aerith's light column) stopped in a hard straight line in battle. This fades the
last 14 rows at the top and the last 12 columns on the far side, only in the effect half of a frame and
only where art touches that edge. Run again and it changes nothing (a faded edge no longer touches).

    python3 tools/soften_strip_edges.py
"""
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CAT = os.path.join(ROOT, "scripts/ui/move_strip_catalog.gd")
DIR = os.path.join(ROOT, "assets/battle/move_strips")
FW, FH = 384, 128
TOP, SIDE, START = 14, 12, 112   # fade rows, fade columns, effect half starts here (the hero stands left of it)


def squares():
    s = open(CAT).read()
    m = re.search(r"BASE_ONLY_SQUARE_ACTORS := \[([^\]]*)\]", s)
    return set(re.findall(r'"(\w+)"', m.group(1))) if m else set()


def soften(a):
    """a: alpha of one frame, float. Returns True if changed."""
    changed = False
    eff = a[:, START:]
    if (eff[:1] > 8).any():
        ramp = np.linspace(0.0, 1.0, TOP + 1)[:TOP][:, None]
        eff[:TOP] *= ramp
        changed = True
    if (a[:, -1:] > 8).any():
        ramp = np.linspace(1.0, 0.0, SIDE + 1)[1:][None, :]
        a[:, -SIDE:] *= ramp
        changed = True
    return changed


def main():
    sq = squares()
    done = 0
    for f in sorted(os.listdir(DIR)):
        if not f.endswith(".png") or not ("_classic_" in f or "_transformed_" in f):
            continue
        actor = re.split(r"_classic_|_transformed_", f)[0]
        if actor in sq:
            continue
        p = os.path.join(DIR, f)
        im = np.array(Image.open(p).convert("RGBA"))
        if im.shape[1] % FW or im.shape[0] % FH:
            continue
        al = im[:, :, 3].astype(np.float32)
        hit = False
        for y in range(0, im.shape[0], FH):
            for x in range(0, im.shape[1], FW):
                hit |= soften(al[y:y + FH, x:x + FW])
        if hit:
            im[:, :, 3] = np.clip(np.round(al), 0, 255).astype(np.uint8)
            Image.fromarray(im).save(p)
            done += 1
            print("softened", f)
    print("%d strips softened" % done)


if __name__ == "__main__":
    sys.exit(main())
