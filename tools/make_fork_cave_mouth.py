"""Turns the thin crack above the fork's west sand path into a readable cave mouth (Sable Ink Cave).

Paints a dark arched opening over the bottom of the existing crack, centred on the doorway tile (4, 5), with a dark
rock rim, a pale lip along the top of the arch, and the sand fading into shadow where it runs inside. The rest of the
picture is left alone.

    python tools/make_fork_cave_mouth.py      -> edits assets/overworld/route1/route1_upper_day_ground.png

Running it twice is safe: it checks for the finished opening first.
"""
import math
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GROUND = os.path.join(ROOT, 'assets', 'overworld', 'route1', 'route1_upper_day_ground.png')
CX = 138.5          # centre of the opening (px): over the doorway tile (4, 5, x 128-160) and the old crack
HALF = 14           # half width of the opening at the arch
FLARE = 3           # it widens by this much toward the bottom, like a real cave mouth
TOP = 131           # top of the arch
SPRING = 147        # where the arch's curve meets the sides
BOTTOM = 181        # the opening runs down into the sand
DEEP = (19, 19, 25)
FLOOR = (40, 39, 47)
RIM = (38, 39, 49)
LIP = (101, 105, 120)
JAG = [0, 0, 0, 1, 1, 1, 1, 0, 0, 0, -1, -1, 0, 0, 0, 1, 1, 0, 0, 0, 0, -1, -1, -1, 0, 0, 1, 1, 1, 0, 0, 0, 0,
       -1, 0, 0, 1, 1, 0, 0]     # a fixed rock-edge wobble (left side; right uses it reversed)


def inside(x, y):
    if y < TOP or y >= BOTTOM:
        return False
    side = JAG[(y - TOP) % len(JAG)] if x < CX else JAG[(BOTTOM - y) % len(JAG)]
    dx = abs(x + .5 - CX)
    if y >= SPRING:
        return dx <= HALF + FLARE * (y - SPRING) / (BOTTOM - SPRING) + side
    ry = SPRING - TOP
    k = (SPRING - (y + .5)) / ry
    return k <= 1 and dx <= HALF * math.sqrt(max(0.0, 1 - k * k)) + (side if k < .7 else 0)


def main():
    img = np.asarray(Image.open(GROUND).convert('RGBA')).copy()
    if tuple(img[150, int(CX), :3]) == DEEP:
        print('the cave mouth is already painted')
        return
    x0, x1, y0, y1 = int(CX - HALF - FLARE - 5), int(CX + HALF + FLARE + 6), TOP - 3, BOTTOM + 4
    mask = np.zeros((y1 - y0, x1 - x0), bool)
    for y in range(y0, y1):
        for x in range(x0, x1):
            mask[y - y0, x - x0] = inside(x, y)
    out = img.copy()
    for y in range(y0, y1):
        for x in range(x0, x1):
            m = mask[y - y0, x - x0]
            if m:
                # deep shadow inside; the last rows lighten in two flat steps into a floor (no dither: it read as a grid)
                t = (y - (BOTTOM - 10)) / 10.0
                if t > .55:
                    out[y, x, :3] = FLOOR
                elif t > 0:
                    out[y, x, :3] = tuple((a + b) // 2 for a, b in zip(DEEP, FLOOR))
                else:
                    out[y, x, :3] = DEEP
                continue
            near = [mask[yy - y0, xx - x0] for yy in (y - 1, y, y + 1) for xx in (x - 1, x, x + 1)
                    if y0 <= yy < y1 and x0 <= xx < x1]
            if any(near) and y < BOTTOM - 4:
                above_only = y < SPRING and not any(mask[min(y1 - y0 - 1, y + 1 - y0), max(0, x - 1 - x0):x + 2 - x0])
                out[y, x, :3] = LIP if above_only else RIM
    # the sand runs into the dark: shade the sand just below the opening
    for y in range(BOTTOM - 6, BOTTOM + 5):
        f = .35 + .13 * (y - (BOTTOM - 6))
        for x in range(int(CX - HALF - FLARE + 2), int(CX + HALF + FLARE - 1)):
            p = out[y, x, :3].astype(int)
            if p[0] > p[2] + 40:              # sand pixels only
                out[y, x, :3] = (p * min(1.0, f)).astype(np.uint8)
    Image.fromarray(out, 'RGBA').save(GROUND, optimize=True)
    print('painted the cave mouth at', (int(CX), TOP, BOTTOM))


if __name__ == '__main__':
    main()
