"""The Iron Warden (Chapter 5) and the Echo Warden (Chapter 6), redrawn with real volume (Jan 2027).

Replaces the blocky stand-ins from tools/make_wardens_ch5_6.py (that script still makes the chapters' battle
backgrounds). Drawn with tools/spritelab.py: lit shapes snapped to colour ramps, then a coloured outline.

The Iron Warden: ink poured into mismatched scrap armour. A hulking knight with a dented bucket helm, a purple visor
slit, one broken horn, two exhaust stacks that puff smoke, a rusty shoulder plate, a scrap shield and a huge riveted
fist. Its three plates (shoulder, chest, shield) are the ones that halve damage in the fight, and the furnace glows
through the chest grille.

The Echo Warden: ink and torn book pages shaped like a young adventurer (it copies you). Spiky ink hair, a smooth
blank paper face, a long gold scarf, a coat that ends in a hem of pages, and an open book that throws your own move
back. A faint golden echo of it always trails one step behind.

    python tools/make_wardens_v2.py

Writes:
  assets/battle/sheets/iron_warden.png, echo_warden.png   384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt,
                                                          defeat), facing right, like every other battle sheet
  tools/preview/iron_warden_big.png, echo_warden_big.png  the sheets at 4x
"""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spritelab as sl  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64

STEEL = sl.ramp('2c2a3a', 'b4b0c8', 6)
STEEL_D = sl.ramp('211f2c', '7e7896', 5)
RUST = sl.ramp('3a1c18', 'c47a4c', 5)
RUSTP = sl.ramp('2e1e3c', '9a6cb8', 5)        # the mismatched purple-painted shoulder plate
INKR = sl.ramp('0f0c1e', '4a3f78', 4)
BONE = sl.ramp('4a4036', 'e8dcc0', 4)
SMOKE = sl.ramp('4a4858', 'c8c6d4', 4)
FURN = sl.hexc('ff8ae8')
FURN_L = sl.hexc('ffe0fa')
VIS = sl.hexc('c070ff')
VIS_L = sl.hexc('f4e0ff')
RIVET_L, RIVET_D = sl.hexc('e6e2f4'), sl.hexc('1c1a28')

PAPER = sl.ramp('6e6452', 'fffaf0', 5)
PAPER_D = sl.ramp('4a4234', 'd8ccb0', 4)
COAT = sl.ramp('100d22', '4c4488', 5)
GOLD = sl.ramp('5a3a10', 'ffe690', 5)
MIND = sl.hexc('ffd84a')
MIND_L = sl.hexc('fff6c8')
INKLINE = sl.hexc('2a2440')


def anim(row, col):
    """Shared timing: bob, lean, attack reach (-1 wound up .. 1 full punch), alpha, sink, flash."""
    t = col / 6.0
    bob = [0, 0, 1, 1, 1, 0][col] if row == 0 else 0
    lean, reach, alpha, sink, flash = 0, 0.0, 1.0, 0, 0.0
    if row == 1:
        lean = [0, -2, -3, 5, 6, 2][col]
        reach = [0.0, -0.6, -1.0, 1.0, 0.95, 0.35][col]
    elif row == 2:
        lean = [-4, -5, -4, -2, -1, 0][col]
        flash = [0.85, 0.35, 0.0, 0.0, 0.0, 0.0][col]
    elif row == 3:
        sink = [0, 2, 6, 12, 19, 27][col]
        alpha = [1.0, 0.95, 0.82, 0.64, 0.42, 0.2][col]
    return t, bob, lean, reach, alpha, sink, flash


def two_bone(sx, sy, tx, ty, l1, l2, bend=1):
    dx, dy = tx - sx, ty - sy
    d = min(math.hypot(dx, dy), l1 + l2 - 0.01)
    a = math.atan2(dy, dx)
    cosb = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    b = math.acos(max(-1, min(1, cosb)))
    ex = sx + l1 * math.cos(a + bend * b)
    ey = sy + l1 * math.sin(a + bend * b)
    return ex, ey


def rivets(c, pts):
    for x, y in pts:
        c.px(x, y, RIVET_L)
        c.px(x + 1, y + 1, RIVET_D)


# ---------------------------------------------------------------- Iron Warden
def iron_frame(row, col):
    t, bob, lean, reach, alpha, sink, flash = anim(row, col)
    c = sl.Canvas(F, F)
    cx = 27 + lean
    top = 5 + bob + sink
    base = 61 + sink
    dying = row == 3
    # smoke puffs from the stacks (idle and hurt)
    if row in (0, 2):
        for k in range(2):
            ph = (t + k * 0.5) % 1.0
            c.dome(cx - 19 - ph * 4, top + 2 - ph * 9, 2 + ph * 2.2, 2 + ph * 2, SMOKE, ambient=0.4)
    # exhaust stacks behind the back shoulder
    c.tube(cx - 12, top + 22, cx - 16, top + 6, 3.0, 2.6, RUST)
    c.tube(cx - 7, top + 21, cx - 9, top + 9, 2.2, 2.0, RUST)
    c.dome(cx - 16, top + 5, 3.2, 1.6, STEEL_D)
    c.dome(cx - 9, top + 8, 2.4, 1.3, STEEL_D)
    c.px(cx - 16, top + 5, sl.hexc('1a1020'))
    # the scrap shield on the back arm (plate 3)
    sh_y = top + 24 + (1 if row == 2 else 0)
    if not (dying and col >= 3):
        c.plate(cx - 25, sh_y, cx - 11, sh_y + 24, RUST, bevel=2.2, round_=3)
        c.plate(cx - 22, sh_y + 3, cx - 14, sh_y + 21, STEEL_D, bevel=1.5, round_=2)
        rivets(c, [(cx - 24, sh_y + 2), (cx - 13, sh_y + 2), (cx - 24, sh_y + 21), (cx - 13, sh_y + 21)])
        c.line(cx - 21, sh_y + 8, cx - 16, sh_y + 14, sl.hexc('2a1418'))        # a deep scratch
    # legs
    c.tube(cx - 5, top + 40, cx - 8, base - 6, 5.2, 4.2, STEEL_D)
    c.tube(cx + 6, top + 40, cx + 9, base - 6, 5.6, 4.6, STEEL)
    c.dome(cx + 8, top + 47, 4.2, 3.4, STEEL)                                      # knee cop
    c.plate(cx - 15, base - 7, cx - 1, base, STEEL_D, bevel=1.6, round_=2)
    c.plate(cx + 2, base - 7, cx + 18, base, STEEL, bevel=1.6, round_=2)
    rivets(c, [(cx + 5, base - 5), (cx + 14, base - 5)])
    # ink oozing at the waist
    c.dome(cx, top + 40, 13, 5, INKR)
    for k in range(4):
        x = cx - 8 + k * 5
        ln = 3 + (k * 7 + col) % 4
        c.line(x, top + 43, x, top + 43 + ln, sl.hexc('1a1530'))
    # the torso barrel and the chest plate (plate 2)
    c.dome(cx, top + 30, 16, 14, STEEL_D)
    chest_drop = (col - 2) * 3 if dying and col >= 2 else 0
    c.plate(cx - 10, top + 20 + chest_drop, cx + 12, top + 38 + chest_drop, STEEL, bevel=2.5, round_=3)
    # the furnace grille
    dim = 1.0 if not dying else max(0.0, 1 - col * 0.22)
    flick = [1.0, 0.85, 1.0, 0.75, 0.95, 0.8][col]
    core = sl.hexc('ff8ae8') * (0.55 + 0.45 * flick * dim)
    c.plate(cx - 4, top + 26 + chest_drop, cx + 8, top + 34 + chest_drop, sl.ramp('120a18', '3a1830', 3), bevel=1, round_=1)
    for k in range(4):
        gx = cx - 2 + k * 3
        c.line(gx, top + 27 + chest_drop, gx, top + 32 + chest_drop, core, glow=True)
        if flick * dim > 0.9:
            c.px(gx, top + 29 + chest_drop, FURN_L, glow=True)
    rivets(c, [(cx - 8, top + 22 + chest_drop), (cx + 9, top + 22 + chest_drop),
               (cx - 8, top + 35 + chest_drop), (cx + 9, top + 35 + chest_drop)])
    # helm
    hy = top - 2 + (1 if row == 2 and col < 2 else 0)
    c.tube(cx - 2, hy + 6, cx - 8, hy - 3, 2.2, 0.8, BONE)                           # the good horn
    c.tube(cx + 9, hy + 5, cx + 11, hy + 2, 1.8, 1.4, BONE)                          # the broken one
    c.plate(cx - 5, hy + 2, cx + 12, hy + 20, STEEL, bevel=2.4, round_=4)
    c.dome(cx + 3, hy + 5, 7.5, 3.5, STEEL)
    c.line(cx + 6, hy + 2, cx + 8, hy + 6, sl.hexc('2a2838'))                        # the dent
    c.plate(cx - 1, hy + 9, cx + 12, hy + 13, sl.ramp('0c0812', '281a38', 3), bevel=0.8, round_=1)
    eye = VIS_L if (row == 1 and col >= 2) else VIS
    if dying:
        eye = VIS * max(0.0, 1 - col * 0.25) + sl.hexc('281a38') * min(1.0, col * 0.25)
    for ex in (cx + 4, cx + 8):
        c.px(ex, hy + 11, eye, glow=True)
        c.px(ex + 1, hy + 11, eye, glow=True)
    if row == 1 and col in (2, 3, 4):
        c.line(cx - 0, hy + 11, cx + 11, hy + 11, VIS_L, glow=True)
    rivets(c, [(cx - 3, hy + 16), (cx + 8, hy + 16)])
    # the front arm and the huge fist
    sx, sy = cx + 9, top + 23
    if reach >= 0:
        fx = cx + 20 + reach * 17
        fy = top + 34 - reach * 6
    else:
        fx = cx + 20 + reach * 14
        fy = top + 32 + reach * 4
    if row == 2:
        fx, fy = cx + 17, top + 37
    if dying:
        fx, fy = cx + 16, top + 40 + min(col, 3)
    ex, ey = two_bone(sx, sy, fx, fy, 10, 10, bend=1)
    c.tube(sx, sy, ex, ey, 4.2, 3.6, STEEL_D)
    c.dome(ex, ey, 3.6, 3.6, STEEL)
    c.tube(ex, ey, fx, fy, 4.0, 4.6, STEEL)
    c.plate(fx - 5, fy - 7, fx + 6, fy + 7, STEEL, bevel=2.6, round_=3.5)                # back of the hand
    for k in range(4):                                                               # four knuckle blocks
        ky = fy - 6 + k * 3.5
        c.plate(fx + 4, ky, fx + 10, ky + 3.4, STEEL, bevel=1.2, round_=1.2)
    c.plate(fx - 3, fy + 3, fx + 4, fy + 8, STEEL_D, bevel=1.2, round_=1.5)           # the thumb
    rivets(c, [(fx - 3, fy - 5), (fx + 1, fy - 5)])
    # the rusty purple shoulder plate (plate 1), over everything
    if not (dying and col >= 4):
        pop = (col - 1) * 2 if dying and col >= 2 else 0
        c.dome(cx + 11 + pop, top + 23 - pop, 7.0, 5.2, RUSTP)
        c.line(cx + 6 + pop, top + 25 - pop, cx + 17 + pop, top + 25 - pop, sl.hexc('24163a'), only_on=True)
        rivets(c, [(cx + 7 + pop, top + 21 - pop), (cx + 14 + pop, top + 21 - pop)])
    # punch impact
    if row == 1 and col in (3, 4):
        ix, iy = int(fx + 11), int(fy)
        rr = 3 if col == 3 else 6
        for a in range(0, 360, 30):
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            c.line(ix + ca * rr, iy + sa * rr, ix + ca * (rr + 3), iy + sa * (rr + 3), VIS_L if a % 60 else VIS, glow=True)
        for k in range(3):
            c.line(fx - 16 - k * 3, fy - 4 + k * 4, fx - 8 - k * 3, fy - 4 + k * 4, sl.hexc('e6e2f4'), glow=True)
    if row == 2 and col in (0, 1):
        for k in range(5):
            a = k * 1.3 + col
            c.px(cx + 6 + math.cos(a) * 14, top + 26 + math.sin(a) * 12, sl.hexc('ffd080'), glow=True)
    # loose plates falling when it dies
    if dying and col >= 2:
        for k in range(col - 1):
            px = cx - 16 + (k * 11) % 30
            py = top + 30 + k * 5 + col * 2
            c.plate(px, py, px + 6, py + 4, STEEL, bevel=1, round_=1)
    c.halo(cx + 2, top + 30, 11 if not dying else 11 * dim, sl.hexc('ff8ae8'), strength=0.35 * dim)
    return c.render(alpha=alpha, flash=((255, 255, 255), flash) if flash else None)


# ---------------------------------------------------------------- Echo Warden
def echo_body(c, row, col, cx, top, base, reach, ghost=False):
    t = col / 6.0
    dying = row == 3
    wave = math.sin(t * math.tau)
    # scarf tail flowing behind (left)
    tail = [(cx - 2, top + 17), (cx - 12, top + 19 + wave * 2), (cx - 21, top + 17 + wave * 3),
            (cx - 24, top + 22 + wave * 3), (cx - 14, top + 24 + wave), (cx - 3, top + 21)]
    c.poly(tail, GOLD, normal=(0, -0.3, 1), curve=0.5)
    # back arm
    c.tube(cx - 4, top + 21, cx - 8, top + 34, 2.4, 2.0, COAT)
    c.dome(cx - 8, top + 35, 2.2, 2.2, PAPER)
    # the coat: dark ink, cut long at the back, that ends in torn pages
    flare = wave * 1.5
    coat = [(cx - 4, top + 17), (cx + 6, top + 17), (cx + 8, top + 30), (cx + 10 + flare * 0.5, base - 5),
            (cx + 4, base - 7), (cx - 2, base - 6), (cx - 8 + flare, base - 5), (cx - 14 + flare, base - 8),
            (cx - 9, top + 32), (cx - 6, top + 24)]
    c.poly(coat, COAT, normal=(0, 0, 1), curve=0.9)
    for k in range(6):
        sx = cx - 13 + k * 4.0 + flare * (1 - k / 6)
        ln = [7, 5, 8, 4, 6, 5][k] + int(round(math.sin(t * math.tau + k) * 1.2))
        sy = base - 7 + (k % 2)
        c.poly([(sx, sy), (sx + 3.4, sy), (sx + 3.0 + (k % 2), sy + ln), (sx + 0.6, sy + ln - 1)],
               PAPER if k % 2 else PAPER_D, normal=(0.15, -0.1, 1), curve=0.4)
        c.px(sx + 1, sy + 2, INKLINE)
        c.px(sx + 2, sy + 2, INKLINE)
    # the seam of light down the coat
    c.line(cx + 2, top + 20, cx + 3, base - 9, MIND, glow=True)
    for k in range(3):
        c.px(cx + 2, top + 24 + k * 7, MIND_L, glow=True)
    # belt and satchel (adventurer)
    c.plate(cx - 7, top + 30, cx + 10, top + 32, sl.ramp('2a1a10', '8a6030', 3), bevel=0.6, round_=0.5)
    c.px(cx + 3, top + 31, sl.hexc('ffe690'), glow=True)
    # legs under the hem
    c.tube(cx - 3, base - 6, cx - 4, base - 1, 2.0, 2.0, COAT)
    c.tube(cx + 5, base - 6, cx + 6, base - 1, 2.0, 2.0, COAT)
    c.plate(cx - 7, base - 2, cx, base + 1, INKR, bevel=0.6, round_=1)
    c.plate(cx + 3, base - 2, cx + 10, base + 1, INKR, bevel=0.6, round_=1)
    # scarf around the neck
    c.tube(cx - 5, top + 17, cx + 7, top + 17, 2.6, 2.6, GOLD)
    # head: ink hair swept back, a smooth blank paper face
    hx, hy = cx + 2, top + 8
    hair = [(hx - 3, hy - 9), (hx - 16, hy - 8), (hx - 9, hy - 4), (hx - 17, hy), (hx - 8, hy + 1), (hx - 14, hy + 7),
            (hx - 4, hy + 6), (hx - 2, hy + 8)]
    c.poly(hair, COAT, normal=(-0.2, -0.3, 1), curve=0.5)
    c.dome(hx - 1, hy - 1, 8.0, 8.0, COAT)
    c.dome(hx + 3.0, hy + 1.8, 5.4, 6.4, PAPER, spec=False, ambient=0.35)
    c.poly([(hx - 3, hy - 9), (hx + 7, hy - 7), (hx + 9, hy - 3), (hx + 5, hy - 4), (hx + 3, hy - 2), (hx + 1, hy - 4),
            (hx - 2, hy)], COAT, normal=(0, -0.6, 1))
    c.px(hx + 7, hy + 6, PAPER_D[1])                      # the chin line
    if row == 1 and col in (2, 3, 4) and not ghost:
        c.px(hx + 5, hy + 1, MIND_L, glow=True)            # a single eye opens as it copies you
        c.px(hx + 6, hy + 1, MIND, glow=True)
    # front arm and the book
    sx, sy = cx + 5, top + 21
    bx = cx + 13 + max(0.0, reach) * 7 + min(0.0, reach) * 3
    by = top + 29 - max(0.0, reach) * 6
    if dying:
        by += col
    ex, ey = two_bone(sx, sy, bx - 4, by + 2, 6, 6, bend=1)
    c.tube(sx, sy, ex, ey, 2.4, 2.1, COAT)
    c.tube(ex, ey, bx - 4, by + 2, 2.1, 1.9, COAT)
    open_ = 1.0 if row == 1 and col >= 2 else 0.4
    w = 6 + int(open_ * 3)
    c.plate(bx - w - 1, by - 3, bx + w + 1, by + 4, GOLD, bevel=1.0, round_=0.8)      # the cover
    c.plate(bx - w, by - 3, bx, by + 3, PAPER, bevel=1.2, round_=0.8)
    c.plate(bx, by - 3, bx + w, by + 3, PAPER, bevel=1.2, round_=0.8)
    if open_ > 0.9:
        for k in range(3):
            c.px(bx - 3 + k * 3, by - 5 - (col + k) % 3, MIND, glow=True)
    c.line(bx - w, by + 3, bx + w, by + 3, sl.hexc('8a6030'))
    c.line(bx, by - 2, bx, by + 3, sl.hexc('5a3a10'))
    for k in range(2):
        c.line(bx - w + 1, by + k * 2, bx - 1, by + k * 2, INKLINE, only_on=True)
        c.line(bx + 1, by + k * 2, bx + w - 1, by + k * 2, INKLINE, only_on=True)
    c.dome(bx - 2, by + 2, 2, 1.8, PAPER)                  # the hand holding it


def echo_frame(row, col):
    t, bob, lean, reach, alpha, sink, flash = anim(row, col)
    cx = 26 + lean
    top = 8 + bob + sink
    base = 60 + sink
    dying = row == 3
    # the golden echo one step behind (its own canvas, tinted and faint)
    g = sl.Canvas(F, F)
    lag = [4, 5, 6, 5, 4, 4][col]
    echo_body(g, row, (col + 5) % 6, cx - lag, top, base, reach * 0.6, ghost=True)
    ghost = g.render(outline=False)
    ga = np.array(ghost).astype(float)
    m = ga[..., 3] > 0
    ga[m, 0:3] = ga[m, 0:3] * 0.25 + np.array([255, 214, 90]) * 0.75
    ga[m, 3] = 110 if not dying else max(0, 110 - col * 22)
    ghost = Image.fromarray(ga.astype(np.uint8), 'RGBA')
    c = sl.Canvas(F, F)
    # loose pages behind it
    for k in range(3):
        a = t * math.tau + k * 2.1
        px = cx - 21 - k * 2 + math.sin(a) * 2 - (col * 3 if dying else 0)
        py = top + 28 + k * 8 + math.cos(a) * 2 - (col * 2 if dying else 0)
        c.poly([(px, py), (px + 6, py - 2), (px + 7, py + 5), (px + 1, py + 7)], PAPER if k % 2 else PAPER_D,
               normal=(math.sin(a) * 0.5, -0.3, 1))
        c.line(px + 2, py + 2, px + 5, py + 1, INKLINE, only_on=True)
        c.line(px + 2, py + 4, px + 5, py + 3, INKLINE, only_on=True)
    echo_body(c, row, col, cx, top, base, reach)
    # the move it throws back: a burst of glowing pages
    if row == 1 and col in (3, 4):
        bx = cx + 20 + (col - 3) * 8
        by = top + 22
        for k in range(6):
            a = -0.9 + k * 0.36
            d = 6 + (col - 3) * 6 + (k % 2) * 3
            px, py = bx + math.cos(a) * d, by + math.sin(a) * d
            c.poly([(px, py), (px + 4, py - 1), (px + 4, py + 3), (px, py + 4)], PAPER, normal=(0.3, -0.2, 1))
            c.px(px + 2, py + 1, MIND, glow=True)
        for a in range(-60, 61, 20):
            r = 9 + (col - 3) * 5
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            c.px(bx - 4 + ca * r, by + 2 + sa * r, MIND_L, glow=True)
    if row == 1 and col == 2:
        for k in range(8):
            a = k * math.tau / 8
            c.px(cx + 19 + math.cos(a) * 4, top + 24 + math.sin(a) * 3, MIND, glow=True)
    if dying and col >= 2:
        for k in range(col * 2):
            px = cx - 14 + (k * 13) % 30
            py = top + 2 + (k * 7) % 40 - col * 2
            c.plate(px, py, px + 4, py + 3, PAPER, bevel=0.8, round_=0.5)
    c.halo(cx + 2, top + 30, 14, sl.hexc('ffd84a'), strength=0.22 if not dying else max(0.0, 0.22 - col * 0.04))
    body = c.render(alpha=alpha, flash=((255, 255, 255), flash) if flash else None)
    out = Image.new('RGBA', (F, F), (0, 0, 0, 0))
    if row != 2 or col > 1:
        out.alpha_composite(ghost)
    out.alpha_composite(body)
    return out


def main():
    prev = os.path.join(ROOT, 'tools', 'preview')
    os.makedirs(prev, exist_ok=True)
    for name, fn in (('iron_warden', iron_frame), ('echo_warden', echo_frame)):
        sheet = sl.sheet(fn)
        path = os.path.join(ROOT, 'assets', 'battle', 'sheets', name + '.png')
        if '--preview' not in sys.argv:
            sheet.save(path)
        sl.big(sheet, 3).save(os.path.join(prev, name + '_big.png'))
        print('wrote', path)


if __name__ == '__main__':
    main()
