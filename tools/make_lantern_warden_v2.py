"""The Lantern Warden (Chapter 4 boss), redrawn in code with tools/spritelab.py (2027-01-02). Original design.

Same idea as the first version (tools/make_lantern_warden.py, which also draws the Warden's Pool background and is
left as it was): ink that copied Lanternwick's lamplighter. A tall hooded figure of ink, a face of cracked mirror glass,
a crooked lamp-pole with a big iron lantern burning the Soul Stone's orange light, and grey ghosts of stolen lights
circling it. Hurt: the glass flashes white. Attack: it swings the lantern and the flame leaps out. Defeat: the glass
shatters and the stolen lights fly free, turning warm again as they go.

    python tools/make_lantern_warden_v2.py

Writes:
  assets/battle/sheets/lantern_warden.png     384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt, defeat)
  tools/preview/lantern_warden_big.png        the sheet at 3x
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spritelab as sl  # noqa: E402
from make_wardens_v2 import anim, two_bone  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64
CLOAK = sl.ramp('0e0b1e', '4a3f7a', 6)
CLOAK_D = sl.ramp('08061a', '2c2550', 5)
TRIM = sl.ramp('2a2248', '6a5c9e', 4)
GLASS = sl.ramp('5a7080', 'f4fbff', 6, hue_shift=False)
IRON = sl.ramp('1e1e26', '7a7a88', 5, hue_shift=False)
WOOD = sl.ramp('2a1c16', '7a5a3e', 4)
SOUL = sl.hexc('f08a2a')
SOUL_L = sl.hexc('ffe0a8')
GHOST = sl.ramp('4a4e5e', 'c8ccd8', 4, hue_shift=False)
INK = sl.hexc('0c0a18')


def frame(row, col):
    t, bob, lean, reach, alpha, sink, flash = anim(row, col)
    c = sl.Canvas(F, F)
    dying = row == 3
    hurt = row == 2
    cx = 24 + lean * 0.7
    top = 7 + bob + sink
    base = 56 + sink * 0.3

    # ghost lights of the far side of the circle
    def ghosts(front):
        for k in range(5):
            ang = t * math.tau * 0.5 + k * math.tau / 5
            if (math.sin(ang) > 0) != front:
                continue
            gx = cx + 2 + math.cos(ang) * 23
            gy = top + 30 + math.sin(ang) * 6 + math.sin(t * math.tau * 2 + k) * 1.5
            if dying:
                # freed: the lights rise away and warm up
                gy -= col * 5 + k * 2
                gx += (k - 2) * col * 1.5
                c.fill_ellipse(gx, gy, 1.6, 1.6, SOUL if col >= 2 else GHOST[3], glow=col >= 2)
                c.px(gx, gy, SOUL_L, glow=True)
                continue
            c.dome(gx, gy, 2.6, 2.4, GHOST, ambient=0.4)
            for j in range(1, 4):   # a wispy tail trailing behind the orbit
                c.px(gx - math.cos(ang) * j * 1.2, gy + 1 + j * 0.6, GHOST[3 - min(2, j)])
            c.px(gx + (1 if math.cos(ang) < 0 else -1), gy - 0.5, INK)

    ghosts(False)
    # the back arm under the cloak (a sleeve reaching down)
    c.tube(cx - 9, top + 18, cx - 14, top + 32, 3.2, 2.6, CLOAK_D)
    c.dome(cx - 14, top + 33, 2.2, 2.0, CLOAK_D)
    # the cloak: a tall hooded shape flaring out at the hem, the hem frayed into ink drips
    sway = math.sin(t * math.tau) * 1.2
    hem = []
    for k in range(9):
        x = cx - 15 + k * 3.8 + sway
        y = base - (2 if k % 2 else 0) + (1 if (k + col) % 3 == 0 else 0)
        hem.append((x, y))
    body = [(cx + 1, top - 3), (cx + 6, top + 1), (cx + 10, top + 7), (cx + 10, top + 14), (cx + 9, top + 20),
            (cx + 13, top + 32), (cx + 18, base - 6)] + hem[::-1] + [(cx - 17, base - 6), (cx - 11, top + 30),
                                                                     (cx - 8, top + 18), (cx - 7, top + 8), (cx - 3, top + 1)]
    c.poly(body, CLOAK, normal=(0.0, -0.05, 1.0), curve=0.9)
    for x, y in hem[::2]:
        c.line(x, y, x, y + 2 + (col % 2), INK)
    # cloak folds and a trim line down the front
    c.line(cx - 4, top + 22, cx - 7, base - 4, CLOAK[1], only_on=True)
    c.line(cx + 6, top + 24, cx + 9, base - 4, CLOAK[1], only_on=True)
    c.line(cx + 1, top + 20, cx + 2, base - 3, TRIM[3], only_on=True)
    # the hood opening and the mirror-glass face
    c.dome(cx + 3, top + 10, 7.5, 7.5, CLOAK_D, ambient=0.05)
    face_flash = hurt and col in (0, 1)
    shatter = dying and col >= 1
    if not shatter:
        c.dome(cx + 4, top + 10, 5.2, 5.6, GLASS if not face_flash else sl.ramp('ffffff', 'ffffff', 3, hue_shift=False),
               ambient=0.5)
        # the reflection streak and the crack
        c.line(cx + 1, top + 8, cx + 3, top + 6, GLASS[5], only_on=True)
        crack = [(cx + 5, top + 5), (cx + 4, top + 9), (cx + 7, top + 11), (cx + 5, top + 14)]
        for (x0, y0), (x1, y1) in zip(crack, crack[1:]):
            c.line(x0, y0, x1, y1, INK, only_on=True)
        if hurt:
            c.line(cx + 2, top + 10, cx + 5, top + 12, INK, only_on=True)
        # a lantern glint reflected in the glass
        c.px(cx + 6, top + 9, SOUL_L, glow=True)
    else:
        # the glass breaks apart into falling shards
        for k in range(7):
            a = k * 0.9 + 0.3
            d = 2 + col * 2.2
            sx = cx + 4 + math.cos(a) * d
            sy = top + 10 + math.sin(a) * d * 0.6 + col * 1.5
            c.plate(sx, sy, sx + 2, sy + 1.6, GLASS, bevel=0.5, round_=0.2)
    # the lamp-pole, held in the front hand, crooked at the top with the lantern hanging off it
    if row == 1:
        swing = [0.0, -0.5, -0.9, 1.0, 0.9, 0.3][col]
    elif hurt:
        swing = -0.4
    else:
        swing = math.sin(t * math.tau) * 0.15
    hand = (cx + 13, top + 28)
    if dying:
        hand = (cx + 12, top + 32 + col)
    pole_top = (hand[0] + 4 + swing * 6, hand[1] - 24 + abs(swing) * 3)
    pole_bot = (hand[0] - 2 - swing * 2, hand[1] + 16)
    if dying and col >= 2:
        pole_top = (hand[0] + 10 + col, hand[1] - 14 + col * 3)
    c.tube(pole_bot[0], pole_bot[1], pole_top[0], pole_top[1], 1.2, 1.0, WOOD)
    hook = (pole_top[0] + 6, pole_top[1] + 1)
    c.line(pole_top[0], pole_top[1], hook[0] - 2, hook[1] - 2, WOOD[2])
    c.line(hook[0] - 2, hook[1] - 2, hook[0], hook[1], WOOD[2])
    # the front arm gripping the pole
    ex, ey = two_bone(cx + 8, top + 17, hand[0], hand[1], 7, 8, bend=1)
    c.tube(cx + 8, top + 17, ex, ey, 3.0, 2.6, CLOAK)
    c.tube(ex, ey, hand[0], hand[1], 2.6, 2.2, CLOAK)
    c.dome(hand[0], hand[1], 2.2, 2.0, CLOAK_D, ambient=0.3)
    # the lantern: iron cage, glass panes, the Soul flame, swinging on its ring
    ls = math.sin(t * math.tau + 1) * 1.5 + swing * 3
    lx, ly = hook[0] + ls, hook[1] + 6
    c.line(hook[0], hook[1], lx, ly - 4, IRON[2])
    lit = not (dying and col >= 2)
    c.halo(lx, ly + 2, 11 if lit else 4, SOUL, strength=0.55 if lit else 0.15)
    c.plate(lx - 4, ly - 4, lx + 4, ly - 2, IRON, bevel=0.8, round_=1.0)
    c.plate(lx - 3.5, ly - 2, lx + 3.5, ly + 6, IRON, bevel=0.8, round_=0.5)
    if lit:
        c.fill_ellipse(lx, ly + 2, 2.4, 3.2, SOUL, glow=True)
        c.fill_ellipse(lx, ly + 2.5, 1.2, 1.8, SOUL_L, glow=True)
    c.line(lx, ly - 2, lx, ly + 6, IRON[1], only_on=True)
    c.plate(lx - 4, ly + 6, lx + 4, ly + 8, IRON, bevel=0.8, round_=1.0)
    # the attack: the flame leaps out in a fan of sparks
    if row == 1 and col in (3, 4):
        for k in range(10):
            d = 6 + k * 1.6 + (col - 3) * 4
            a = -0.5 + (k % 5) * 0.22
            sx, sy = lx + math.cos(a) * d, ly + 2 + math.sin(a) * d
            c.px(sx, sy, SOUL if k % 2 else SOUL_L, glow=True)
            c.px(sx + 1, sy, SOUL, glow=True)
        c.halo(lx + 10, ly + 2, 12, SOUL, strength=0.5)
    ghosts(True)
    return c.render(alpha=alpha, flash=((255, 255, 255), flash) if flash else None)


def main():
    sheet = sl.sheet(frame)
    prev = os.path.join(ROOT, 'tools', 'preview')
    os.makedirs(prev, exist_ok=True)
    sheet.save(os.path.join(ROOT, 'assets', 'battle', 'sheets', 'lantern_warden.png'))
    sl.big(sheet, 3).save(os.path.join(prev, 'lantern_warden_big.png'))
    print('wrote lantern_warden.png')


if __name__ == '__main__':
    main()
