"""The Unwritten (Chapter 7's boss), drawn in code with tools/spritelab.py. Original design.

The thing behind the ink has no shape, because shape is something stories give. What you see is the last thing the
Echo Warden's lectern showed: a blank page with one line drawn across it, grown huge. A torn white page taller than a
house, one ink line across its face where an eye should be, a tear in its chest full of the dark between stars, and two
long paper ribbons for arms that end in ink-dipped claws. The bottom of it never finishes: it frays into loose scraps.
When it's hurt, the six Stones' colours leak out of the tear. On the attack the line opens into an eye.

    python tools/make_unwritten.py

Writes:
  assets/battle/sheets/unwritten.png     384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt, defeat), facing right
  tools/preview/unwritten_big.png        the sheet at 3x
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spritelab as sl  # noqa: E402
from make_wardens_v2 import anim, two_bone  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64
PAGE = sl.ramp('8a8c9c', 'ffffff', 6, hue_shift=False)
PAGE_D = sl.ramp('5c5e70', 'd8dae6', 5, hue_shift=False)
INK = sl.hexc('0c0a16')
VOIDC = sl.ramp('05040c', '2a2450', 4)
STAR = sl.hexc('e8e4ff')
STONES = [sl.hexc(c) for c in ('e83a3a', '3a6ae8', '3fae5a', 'f08a28', 'a050e0', 'f0c43a')]


def ragged(cx, top, base, half_top, half_mid, seed, t):
    """The outline of a torn page: wider at the shoulders, frayed at the bottom, the edges wobbling slowly."""
    r = np.random.default_rng(seed)
    left, right = [], []
    n = 12
    for i in range(n + 1):
        y = top + (base - top) * i / n
        k = i / n
        half = half_top + (half_mid - half_top) * math.sin(min(1, k * 1.6) * math.pi / 2) - max(0, k - 0.62) * 26
        half = max(3.0, half)
        wob = math.sin(t * math.tau + i * 0.9) * 0.8
        left.append((cx - half - r.uniform(0, 1.6) + wob, y))
        right.append((cx + half + r.uniform(0, 1.6) + wob, y))
    # a torn corner at the top right
    right[0] = (right[0][0] - 3, right[0][1] + 2)
    return [(cx - half_top + 2, top - 2)] + left + right[::-1]


def frame(row, col):
    t, bob, lean, reach, alpha, sink, flash = anim(row, col)
    c = sl.Canvas(F, F)
    dying = row == 3
    float_y = [0, -1, -1, 0, 1, 1][col]
    cx = 30 + lean * 0.8
    top = 6 + float_y + sink
    base = 52 + float_y + sink
    # loose scraps falling away under it
    for k in range(6):
        ph = (t + k / 6.0) % 1.0
        sx = cx - 10 + (k * 7) % 22 + math.sin(ph * 6 + k) * 2
        sy = base - 4 + ph * 12
        sz = 2.2 - ph * 1.2
        c.plate(sx, sy, sx + sz * 2, sy + sz * 1.6, PAGE_D, bevel=0.6, round_=0.3)
    # scribbles of unwritten words circling it, far side first
    for k in range(7):
        ang = t * math.tau * 0.5 + k * math.tau / 7
        if math.sin(ang) > 0:
            continue
        ox, oy = cx + math.cos(ang) * 24, top + 26 + math.sin(ang) * 6
        c.line(ox, oy, ox + 3, oy - 1, INK)
    # fraying strips under it
    for k in range(4):
        sx = cx - 7 + k * 4
        ln = [9, 12, 8, 11][k] + math.sin(t * math.tau + k) * 2
        sw = math.sin(t * math.tau + k * 1.7) * 2
        c.poly([(sx, base - 4), (sx + 3, base - 4), (sx + 2 + sw, base - 4 + ln), (sx + 1 + sw, base - 3 + ln)], PAGE_D,
               normal=(0.2, 0, 1))
    # the back arm: a long paper ribbon hanging down, behind the body, ink claws
    sw = math.sin(t * math.tau) * 2
    c.tube(cx - 13, top + 19, cx - 20, top + 31 + sw, 2.4, 1.8, PAGE_D)
    c.tube(cx - 20, top + 31 + sw, cx - 22, top + 43, 1.8, 1.1, PAGE_D)
    for k in range(3):
        c.line(cx - 22, top + 43, cx - 24 + k * 2, top + 48, INK)
    # the body: a tall torn page that stands like a hooded figure
    pts = [(cx + 9, top), (cx + 14, top + 5), (cx + 11, top + 10), (cx + 17, top + 16), (cx + 16, top + 24),
           (cx + 12, top + 31), (cx + 10, top + 41), (cx + 7, base - 5), (cx + 3, base), (cx, base - 5), (cx - 3, base + 1),
           (cx - 6, base - 4), (cx - 10, base - 7), (cx - 12, top + 33), (cx - 17, top + 22), (cx - 14, top + 14),
           (cx - 8, top + 6), (cx - 1, top + 1)]
    pts = [(x + math.sin(t * math.tau + i) * 0.5, y) for i, (x, y) in enumerate(pts)]
    c.poly(pts, PAGE, normal=(0.0, -0.1, 1.0), curve=0.8)
    # the hood's shadow, where a face should be
    c.dome(cx + 4, top + 10, 6.5, 5.5, PAGE_D, ambient=0.1)
    # fold lines and the ink border it was drawn with
    c.line(cx - 9, top + 14, cx - 7, top + 38, PAGE[2], only_on=True)
    c.line(cx + 10, top + 18, cx + 7, top + 38, PAGE[3], only_on=True)
    c.line(cx - 4, top + 40, cx + 5, top + 42, PAGE[2], only_on=True)
    # the tear in the chest, the dark between stars
    tear = [(cx - 1, top + 20), (cx + 4, top + 18), (cx + 6, top + 25), (cx + 3, top + 29), (cx + 5, top + 35),
            (cx, top + 38), (cx - 4, top + 31), (cx - 2, top + 27)]
    leak = row == 2 or (dying and col >= 1)
    c.poly(tear, VOIDC, normal=(0, 0, 1))
    for k in range(4):
        sx = cx - 2 + (k * 3 + col) % 6
        sy = top + 25 + (k * 5 + col * 2) % 11
        c.px(sx, sy, STAR, glow=True)
    if leak:
        # the six Stones' colours leak out of the tear
        for k in range(6):
            a = -2.2 + k * 0.55 + col * 0.2
            d = 3 + (col % 3) * 2 + (k % 2) * 2
            c.px(cx + 1 + math.cos(a) * d, top + 30 + math.sin(a) * d, STONES[k], glow=True)
            if dying:
                c.px(cx + 1 + math.cos(a) * (d + 3), top + 30 + math.sin(a) * (d + 3), STONES[k], glow=True)
    # the face: one ink line across it, which opens into an eye on the attack
    ey = top + 10
    opened = row == 1 and col in (2, 3, 4)
    if opened:
        c.fill_ellipse(cx + 4, ey, 6.5, 2.4 if col != 3 else 3.4, INK)
        c.fill_ellipse(cx + 5, ey, 4.5, 1.4 if col != 3 else 2.4, VOIDC[1])
        c.fill_ellipse(cx + 6, ey, 1.4, 1.4, STAR, glow=True)
    else:
        for x in range(int(cx - 2), int(cx + 11)):
            y = ey + math.sin((x - cx) * 0.35 + t * 2) * 0.6
            c.px(x, y, INK)
            if (x + col) % 5 == 0:
                c.px(x, y + 1, INK)   # the line is hand-drawn: it thickens here and there
    # ink drips off the line's right end
    c.line(cx + 10, ey, cx + 10, ey + 3 + col % 3, INK, only_on=True)
    # the front arm: a long ribbon that lashes out, ending in ink claws
    sx, sy = cx + 15, top + 18
    if reach >= 0:
        hx, hy = cx + 24 + reach * 10, top + 30 - reach * 10
    else:
        hx, hy = cx + 18 + reach * 3, top + 14 + reach * 6
    if row == 2:
        hx, hy = cx + 20, top + 36
    if dying:
        hx, hy = cx + 18, top + 40 + col
    mx, my = two_bone(sx, sy, hx, hy, 9, 10, bend=-1)
    c.tube(sx, sy, mx, my, 2.6, 2.0, PAGE)
    c.tube(mx, my, hx, hy, 2.0, 1.2, PAGE)
    for k in range(4):
        a = -0.5 + k * 0.42 + (0.4 if reach > 0.5 else 0.2)
        c.line(hx, hy, hx + math.cos(a) * 6, hy + math.sin(a) * 6, INK)
    # near-side scribbles
    for k in range(7):
        ang = t * math.tau * 0.5 + k * math.tau / 7
        if math.sin(ang) <= 0:
            continue
        ox, oy = cx + math.cos(ang) * 24, top + 26 + math.sin(ang) * 6
        c.line(ox, oy, ox + 3, oy - 1, INK)
    # the attack's stroke: a black ink slash across the space in front of it
    if row == 1 and col in (3, 4):
        for k in range(14):
            x = hx + 2 + k * 1.3
            y = hy - 10 + k * 1.5 + (col - 3) * 2
            c.px(x, y, INK)
            c.px(x + 1, y, INK)
            if k % 3 == 0:
                c.px(x, y - 1, STAR, glow=True)
    if dying and col >= 3:
        for k in range(col * 2):
            px = cx - 12 + (k * 11) % 26
            py = top + (k * 9) % 36 + col * 2
            c.px(px, py, STONES[k % 6], glow=True)
    c.halo(cx, top + 24, 20, sl.hexc('e8ecff'), strength=0.28 if not dying else max(0.0, 0.28 - col * 0.05))
    return c.render(alpha=alpha, flash=((255, 255, 255), flash) if flash else None)


def main():
    sheet = sl.sheet(frame)
    prev = os.path.join(ROOT, 'tools', 'preview')
    os.makedirs(prev, exist_ok=True)
    sheet.save(os.path.join(ROOT, 'assets', 'battle', 'sheets', 'unwritten.png'))
    sl.big(sheet, 3).save(os.path.join(prev, 'unwritten_big.png'))
    print('wrote unwritten.png')


if __name__ == '__main__':
    main()
