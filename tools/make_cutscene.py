"""Draws the Story Mode opening cutscene pictures (original art, made by code).

    python tools/make_cutscene.py

Writes (all 640x360, the game's screen size):
    assets/story/night_town.png      Hopewell Town at night (stars twinkle on top, drawn by the game)
    assets/story/bedroom_night.png   the boy's room at night   } the window glass is see-through, so the
    assets/story/bedroom_morning.png the same room next morning } game can draw the sky + shooting star behind it
    assets/story/gauntlet.png        close-up of the gauntlet with six empty stone sockets
    data/story/cutscene.json         where the window and the six sockets are (the game reads this)
    tools/preview/cutscene.png       all four pictures in one image, for checking by eye
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 640, 360
OUT = os.path.join(ROOT, 'assets', 'story')

# window glass (x, y, w, h): transparent in both bedroom pictures
WINDOW = (256, 52, 128, 108)
STONE_COLORS = {"soul": "e8862a", "time": "3fae5a", "mind": "e6c229",
                "space": "3c78d8", "power": "8e4fc9", "reality": "d23c3c"}


def bayer(x, y):
    m = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
    return (m[y % 4][x % 4] + 0.5) / 16.0


def gradient(img, x0, y0, w, h, top, bottom, steps=10):
    """Vertical gradient in a few bands, dithered between bands (GBA-style)."""
    px = img.load()
    for y in range(y0, y0 + h):
        t = (y - y0) / max(1, h - 1) * (steps - 1)
        base = int(t)
        frac = t - base
        for x in range(x0, x0 + w):
            k = base + (1 if frac > bayer(x, y) else 0)
            c = mix(top, bottom, min(k, steps - 1) / (steps - 1))
            px[x, y] = c


def glow(img, cx, cy, r, color, strength=0.5):
    """Soft round light, added in dithered rings."""
    px = img.load()
    for y in range(max(0, int(cy - r)), min(img.height, int(cy + r) + 1)):
        for x in range(max(0, int(cx - r)), min(img.width, int(cx + r) + 1)):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / r
            if d >= 1:
                continue
            t = (1 - d) ** 2 * strength
            t = round(t * 6) / 6           # banded
            if t <= 0:
                continue
            c = px[x, y]
            px[x, y] = mix(c, color, t)[:3] + (c[3],)


# ================================================================== night town

def night_town():
    img = new(W, H, hexc('0e1030'))
    gradient(img, 0, 0, W, 262, hexc('0b0d2a'), hexc('3c2c62'), 9)
    d = ImageDraw.Draw(img)
    r = rng('night stars')
    for _ in range(170):
        x, y = r.randrange(W), r.randrange(220)
        c = mix(hexc('8c90c8'), hexc('ffffff'), r.random())
        d.point((x, y), fill=c)
    # moon over the sea (right)
    mx, my, mr = 540, 64, 20
    glow(img, mx, my, 70, hexc('cfd2ff'), 0.35)
    for y in range(my - mr, my + mr + 1):
        for x in range(mx - mr, mx + mr + 1):
            if (x - mx) ** 2 + (y - my) ** 2 <= mr * mr and (x - mx + 9) ** 2 + (y - my + 4) ** 2 > (mr - 2) ** 2:
                d.point((x, y), fill=hexc('f4f0cf'))
    # far hills
    for x in range(W):
        import math
        hgt = 236 + int(8 * math.sin(x / 47.0) + 5 * math.sin(x / 19.0 + 1.3))
        vline(d, x, hgt, 262 - hgt, hexc('231c46'))
    # sea (right side) with moon streaks
    rect(d, 452, 262, W - 452, H - 262, hexc('16204a'))
    for i, y in enumerate(range(266, H, 6)):
        w = 46 - i * 2 + (i % 3) * 6
        if w > 4:
            hline(d, mx - w // 2 + (i % 2) * 6, y, w, hexc('8a8fd0'))
            hline(d, mx - w // 4, y + 1, w // 2, hexc('c8caf0'))
    for y in range(268, H, 9):
        for x in range(460 + (y * 7) % 23, W, 41):
            hline(d, x, y, 7, hexc('26346a'))
    # ground
    rect(d, 0, 300, 452, H - 300, hexc('141c2c'))
    rect(d, 0, 262, 452, 38, hexc('1a2236'))
    # sand edge to the sea
    for y in range(262, H):
        x = 440 + int((y - 262) * 0.25)
        hline(d, x, y, 16, hexc('3a3450'))

    body, dark, rim, roof = hexc('2a2a52'), hexc('1e1c3e'), hexc('5a5c9a'), hexc('231e46')
    lit, lit2, off = hexc('ffd27a'), hexc('ffeab0'), hexc('3a3a62')

    def windows(x, y, cols, rows, gapx=14, gapy=16, ww=8, wh=9, seed=0):
        rr = rng('win', x, y, seed)
        for cy in range(rows):
            for cx in range(cols):
                on = rr.random() < 0.55
                wx, wy = x + cx * gapx, y + cy * gapy
                rect(d, wx, wy, ww, wh, lit if on else off)
                if on:
                    rect(d, wx + 1, wy + 1, ww - 2, 2, lit2)
                    vline(d, wx + ww // 2, wy, wh, shade(lit, 0.8))

    def house(x, base, w, h, roof_h, seed, chimney=True):
        rect(d, x, base - h, w, h, body)
        vline(d, x + w - 1, base - h, h, dark)
        # roof triangle
        for i in range(roof_h):
            hline(d, x - 4 + i * (w // 2 + 4) // roof_h, base - h - i - 1, w + 8 - 2 * i * (w // 2 + 4) // roof_h, roof)
        for i in range(roof_h):
            xx = x - 4 + i * (w // 2 + 4) // roof_h
            d.point((xx, base - h - i - 1), fill=rim)
        if chimney:
            rect(d, x + w - 16, base - h - roof_h + 2, 7, roof_h - 4, dark)
            hline(d, x + w - 17, base - h - roof_h + 2, 9, rim)
        windows(x + 7, base - h + 8, max(1, (w - 10) // 14), max(1, (h - 12) // 16), seed=seed)
        rect(d, x + w // 2 - 4, base - 14, 8, 14, dark)

    # back row (smaller, further away)
    for i, (x, w, h) in enumerate([(4, 46, 34), (58, 38, 30), (196, 44, 36), (300, 40, 28), (392, 48, 32)]):
        house(x, 266, w, h, 14, i + 10, chimney=i % 2 == 0)
    # town hall with clock tower
    th = 168
    rect(d, th, 196, 58, 70, body)
    rect(d, th + 18, 150, 22, 46, body)
    for i in range(14):
        hline(d, th + 16 + i * 11 // 14, 150 - i, 26 - 2 * (i * 11 // 14), roof)
    ellipse(d, th + 21, 158, 16, 16, hexc('f2e8b8'))
    vline(d, th + 29, 161, 6, dark)
    hline(d, th + 29, 166, 4, dark)
    windows(th + 6, 206, 4, 3, gapx=13, gapy=18, seed=3)
    # the lab with a satellite dish (east)
    lx = 326
    rect(d, lx, 214, 92, 52, hexc('30345e'))
    hline(d, lx, 214, 92, rim)
    windows(lx + 6, 224, 6, 2, gapx=14, gapy=18, ww=9, seed=4)
    ellipse(d, lx + 60, 186, 26, 18, hexc('3c4072'))
    ellipse(d, lx + 63, 189, 20, 12, hexc('2a2a52'))
    vline(d, lx + 72, 202, 12, dark)
    d.point((lx + 73, 194), fill=hexc('ff5050'))
    # front row: the player's house in the middle, its upstairs window glowing
    house(84, 300, 74, 62, 22, 21)
    house(250, 300, 68, 56, 20, 22)
    hx = 160
    rect(d, hx, 226, 82, 74, hexc('2e2e5a'))
    vline(d, hx + 81, 226, 74, dark)
    for i in range(26):
        hline(d, hx - 5 + i * 46 // 26, 225 - i, 92 - 2 * (i * 46 // 26), roof)
        d.point((hx - 5 + i * 46 // 26, 225 - i), fill=rim)
    # the boy's room
    glow(img, hx + 41, 248, 34, hexc('ffd27a'), 0.45)
    rect(d, hx + 30, 238, 22, 20, lit)
    rect(d, hx + 31, 239, 20, 4, lit2)
    vline(d, hx + 40, 238, 20, shade(lit, 0.75))
    hline(d, hx + 30, 247, 22, shade(lit, 0.75))
    rect(d, hx + 28, 258, 26, 3, rim)
    rect(d, hx + 10, 268, 12, 12, off)
    rect(d, hx + 60, 268, 12, 12, lit)
    rect(d, hx + 36, 278, 12, 22, hexc('1a1834'))
    # street lamps
    for x in (60, 236, 330, 420):
        vline(d, x, 268, 32, hexc('3a3a5a'))
        rect(d, x - 2, 264, 5, 5, hexc('ffe7a0'))
        glow(img, x, 266, 18, hexc('ffd890'), 0.4)
    # front fence + bushes
    for x in range(0, 452, 10):
        vline(d, x, 318, 14, hexc('262a40'))
    hline(d, 0, 322, 452, hexc('262a40'))
    for i in range(16):
        bx = 6 + i * 28
        ellipse(d, bx, 328 + (i % 2) * 3, 30, 20, hexc('0f1a20'))
    return img


# ================================================================== bedroom

def bedroom():
    img = new(W, H, hexc('e8d8b8'))
    d = ImageDraw.Draw(img)
    wall, wall2 = hexc('d9c7a4'), hexc('cfbb96')
    rect(d, 0, 0, W, 214, wall)
    for x in range(0, W, 24):
        rect(d, x, 0, 12, 214, wall2)
        vline(d, x + 12, 0, 214, shade(wall2, 0.97))
    # ceiling trim
    rect(d, 0, 0, W, 8, hexc('b89a70'))
    hline(d, 0, 8, W, hexc('8a6c48'))
    # wainscot
    rect(d, 0, 214, W, 40, hexc('9a6a44'))
    hline(d, 0, 214, W, hexc('c08a5a'))
    hline(d, 0, 215, W, hexc('b07c50'))
    for x in range(10, W, 40):
        rect(d, x, 222, 30, 26, hexc('8c5e3c'))
        hline(d, x, 222, 30, hexc('7a5032'))
        vline(d, x, 222, 26, hexc('7a5032'))
    rect(d, 0, 252, W, 4, hexc('5e3c24'))
    # floor planks
    plank = [hexc('b98252'), hexc('ad784a'), hexc('c48c5a')]
    for row, y in enumerate(range(256, H, 13)):
        off_ = (row * 37) % 80
        for x in range(-off_, W, 80):
            rect(d, x, y, 80, 13, plank[(row + x // 80) % 3])
            vline(d, x, y, 13, hexc('7c5432'))
        hline(d, 0, y, W, hexc('8a5e38'))
        for x in range((row * 53) % 31, W, 31):
            hline(d, x, y + 6, 5, shade(plank[row % 3], 0.9))
    # rug
    ellipse(d, 196, 296, 252, 56, hexc('5a3e8a'))
    ellipse(d, 204, 300, 236, 48, hexc('7a5aae'))
    ellipse(d, 226, 308, 192, 32, hexc('5a3e8a'))
    ellipse(d, 232, 310, 180, 28, hexc('e6c229'))
    ellipse(d, 236, 312, 172, 24, hexc('7a5aae'))

    # window: frame, sill, curtains (glass left transparent)
    wx, wy, ww, wh = WINDOW
    frame, frame_d = hexc('f4f0e6'), hexc('b8b0a0')
    rect(d, wx - 10, wy - 10, ww + 20, wh + 20, frame)
    rect(d, wx - 10, wy + wh + 6, ww + 20, 4, frame_d)
    rect(d, wx - 16, wy + wh + 10, ww + 32, 8, hexc('e8e0d0'))
    hline(d, wx - 16, wy + wh + 17, ww + 32, frame_d)
    rect(d, wx, wy, ww, wh, (0, 0, 0, 0))
    rect(d, wx + ww // 2 - 3, wy, 6, wh, frame)
    rect(d, wx, wy + wh // 2 - 3, ww, 6, frame)
    vline(d, wx + ww // 2 + 2, wy, wh, frame_d)
    hline(d, wx, wy + wh // 2 + 2, ww, frame_d)
    # curtain rod
    rect(d, wx - 44, wy - 22, ww + 88, 5, hexc('8a6038'))
    ellipse(d, wx - 50, wy - 25, 10, 10, hexc('c09040'))
    ellipse(d, wx + ww + 40, wy - 25, 10, 10, hexc('c09040'))
    cur = [hexc('3c64b4'), hexc('4c78c8'), hexc('2e4e92')]
    for side in (0, 1):
        cx0 = wx - 40 if side == 0 else wx + ww + 6
        for i in range(34):
            x = cx0 + i
            c = cur[(i // 4) % 3]
            length = 152 + (6 if (i // 4) % 2 else 0)
            vline(d, x, wy - 17, length, c)
        # tie-back
        rect(d, cx0 + (4 if side == 0 else 0), wy + 84, 30, 6, hexc('e6c229'))
        # star pattern
        for sy in range(wy, wy + 140, 26):
            for sx in range(cx0 + 6 + (sy // 26 % 2) * 10, cx0 + 32, 20):
                d.point((sx, sy), fill=hexc('f4f0cf'))
                d.point((sx - 1, sy), fill=hexc('f4f0cf'))
                d.point((sx + 1, sy), fill=hexc('f4f0cf'))
                d.point((sx, sy - 1), fill=hexc('f4f0cf'))
                d.point((sx, sy + 1), fill=hexc('f4f0cf'))

    # posters (original designs: a star shield, a lightning hammer, a glowing visor)
    def poster(x, y, w, h, bg, draw):
        rect(d, x - 2, y - 2, w + 4, h + 4, hexc('5a4630'))
        rect(d, x, y, w, h, bg)
        draw(x, y, w, h)
        d.point((x + w // 2, y - 1), fill=hexc('d84838'))

    def p_star(x, y, w, h):
        cx, cy = x + w // 2, y + h // 2 - 6
        for rr, c in ((24, 'c83c3c'), (19, 'f0f0f0'), (14, 'c83c3c'), (9, '3c64b4')):
            ellipse(d, cx - rr, cy - rr, rr * 2, rr * 2, hexc(c))
        d.polygon([(cx, cy - 8), (cx + 2, cy - 2), (cx + 8, cy - 2), (cx + 3, cy + 2), (cx + 5, cy + 8),
                   (cx, cy + 4), (cx - 5, cy + 8), (cx - 3, cy + 2), (cx - 8, cy - 2), (cx - 2, cy - 2)], fill=hexc('f0f0f0'))
        rect(d, x + 6, y + h - 14, w - 12, 6, hexc('f0f0f0'))

    def p_bolt(x, y, w, h):
        d.polygon([(x + 40, y + 6), (x + 22, y + 44), (x + 34, y + 44), (x + 26, y + 80), (x + 52, y + 34),
                   (x + 38, y + 34), (x + 48, y + 6)], fill=hexc('f4e070'))
        rect(d, x + 8, y + h - 12, w - 16, 5, hexc('f0f0f0'))

    def p_visor(x, y, w, h):
        ellipse(d, x + 12, y + 14, w - 24, h - 34, hexc('c8423a'))
        ellipse(d, x + 18, y + 20, w - 36, h - 46, hexc('e6c229'))
        rect(d, x + 22, y + 36, 10, 4, hexc('dff4ff'))
        rect(d, x + w - 32, y + 36, 10, 4, hexc('dff4ff'))
        rect(d, x + 8, y + h - 12, w - 16, 5, hexc('f0f0f0'))

    poster(40, 40, 70, 96, hexc('2e3c6c'), p_star)
    poster(128, 56, 62, 88, hexc('3a3a4a'), p_bolt)
    poster(470, 44, 66, 92, hexc('343048'), p_visor)
    # shelf with figures
    rect(d, 452, 160, 150, 6, hexc('8a5e38'))
    hline(d, 452, 166, 150, hexc('5e3c24'))
    for i, c in enumerate(['c8423a', '3c64b4', 'e6c229', '3fae5a', '8e4fc9', 'e8862a']):
        fx = 462 + i * 22
        rect(d, fx, 146, 10, 14, hexc(c))
        ellipse(d, fx + 1, 138, 8, 9, hexc('f0c8a0'))
        rect(d, fx + 1, 138, 8, 3, shade(hexc(c), 0.7))
    # bed (left)
    rect(d, 24, 176, 18, 136, hexc('8a5a34'))
    rect(d, 20, 170, 26, 10, hexc('a8703f'))
    rect(d, 40, 246, 196, 46, hexc('f4f0e6'))
    rect(d, 40, 286, 196, 22, hexc('8a5a34'))
    rect(d, 230, 230, 14, 82, hexc('8a5a34'))
    rect(d, 226, 224, 22, 10, hexc('a8703f'))
    ellipse(d, 46, 230, 60, 26, hexc('ffffff'))
    hline(d, 52, 252, 48, hexc('d8d0c4'))
    rect(d, 96, 238, 134, 50, hexc('3c64b4'))
    rect(d, 96, 238, 134, 6, hexc('6a90dc'))
    for sx in range(108, 228, 22):
        for sy in range(252, 286, 16):
            d.polygon([(sx, sy - 4), (sx + 1, sy - 1), (sx + 4, sy), (sx + 1, sy + 1), (sx, sy + 4),
                       (sx - 1, sy + 1), (sx - 4, sy), (sx - 1, sy - 1)], fill=hexc('e6c229'))
    rect(d, 40, 308, 8, 10, hexc('5e3c24'))
    rect(d, 228, 308, 8, 10, hexc('5e3c24'))
    # desk (right) with comics and a lamp
    rect(d, 440, 232, 168, 10, hexc('a8703f'))
    hline(d, 440, 242, 168, hexc('6e4628'))
    rect(d, 446, 242, 10, 80, hexc('8a5a34'))
    rect(d, 592, 242, 10, 80, hexc('8a5a34'))
    rect(d, 520, 246, 72, 34, hexc('8a5a34'))
    rect(d, 548, 258, 16, 4, hexc('e6c229'))
    for i, c in enumerate(['c8423a', 'e6c229', '3c64b4', '3fae5a', 'e8862a']):
        rect(d, 452 + (i % 2) * 3, 226 - i * 5, 44, 5, hexc(c))
        hline(d, 452 + (i % 2) * 3, 226 - i * 5, 44, shade(hexc(c), 1.3))
    rect(d, 506, 222, 30, 10, hexc('f4f0e6'))
    vline(d, 521, 222, 10, hexc('b8b0a0'))
    rect(d, 508, 224, 10, 6, hexc('c8423a'))
    rect(d, 524, 224, 10, 6, hexc('3c64b4'))
    rect(d, 574, 222, 18, 10, hexc('5a5a6a'))
    vline(d, 582, 186, 36, hexc('5a5a6a'))
    d.polygon([(568, 186), (596, 186), (588, 172), (576, 172)], fill=hexc('3fae5a'))
    return img


def grade(img, mul, add=(0, 0, 0)):
    a = np.asarray(img).astype(np.float32)
    rgb = a[..., :3] * np.array(mul, dtype=np.float32) + np.array(add, dtype=np.float32)
    a[..., :3] = np.clip(rgb, 0, 255)
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


def light_patch(img, color, strength, poly):
    """A patch of light (moonlight or sunlight) through the window, in two bands."""
    mask = Image.new('L', img.size, 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    a = np.asarray(img).astype(np.float32)
    m = (np.asarray(mask).astype(np.float32) / 255.0)[..., None] * strength
    m = np.round(m * 4) / 4
    keep = a[..., 3:4] > 0
    a[..., :3] = np.where(keep, a[..., :3] * (1 - m) + np.array(color[:3], dtype=np.float32) * m, a[..., :3])
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')


def bedroom_night(base):
    img = grade(base, (0.32, 0.36, 0.62), (6, 8, 22))
    wx, wy, ww, wh = WINDOW
    img = light_patch(img, hexc('b8c4ff'), 0.32, [(wx, 256), (wx + ww, 256), (wx + ww + 70, H), (wx - 40, H)])
    img = light_patch(img, hexc('b8c4ff'), 0.18, [(wx - 12, wy - 12), (wx + ww + 12, wy - 12), (wx + ww + 12, wy + wh + 12), (wx - 12, wy + wh + 12)])
    return img


def bedroom_morning(base):
    img = grade(base, (1.0, 0.98, 0.94), (6, 4, 0))
    wx, wy, ww, wh = WINDOW
    img = light_patch(img, hexc('fff2c0'), 0.35, [(wx, 256), (wx + ww, 256), (wx + ww + 90, H), (wx - 20, H)])
    return img


# ================================================================== gauntlet close-up

def gauntlet():
    img = new(W, H, hexc('1a1030'))
    gradient(img, 0, 0, W, H, hexc('22143e'), hexc('4a2a3a'), 8)
    d = ImageDraw.Draw(img)
    cx, cy = 320, 200
    # light rays
    import math
    for i in range(16):
        a0 = i * math.pi / 8
        a1 = a0 + math.pi / 20
        pts = [(cx, cy), (cx + 600 * math.cos(a0), cy + 600 * math.sin(a0)), (cx + 600 * math.cos(a1), cy + 600 * math.sin(a1))]
        d.polygon(pts, fill=hexc('3a2450') if i % 2 == 0 else hexc('2e1c46'))
    glow(img, cx, cy, 190, hexc('ffd27a'), 0.35)

    g = new(W, H)
    gd = ImageDraw.Draw(g)
    gold, gold_l, gold_d, gold_dd = hexc('e2b034'), hexc('ffe27a'), hexc('a8741c'), hexc('7a4e14')

    def plate(x, y, w, h, rr=6):
        gd.rounded_rectangle([x, y, x + w - 1, y + h - 1], rr, fill=gold)
        gd.rounded_rectangle([x + 2, y + 2, x + w - 3, y + 7], 3, fill=gold_l)
        gd.line([(x + w - 3, y + 4), (x + w - 3, y + h - 4)], fill=gold_d, width=2)
        hline(gd, x + 3, y + h - 3, w - 6, gold_d)

    # cuff (wrist)
    gd.rounded_rectangle([222, 300, 418, 366], 10, fill=gold_d)
    gd.rounded_rectangle([228, 304, 412, 366], 8, fill=gold)
    hline(gd, 232, 310, 176, gold_l)
    for x in range(240, 410, 24):
        vline(gd, x, 316, 44, gold_d)
    # back of the hand
    gd.rounded_rectangle([236, 150, 404, 306], 24, fill=gold)
    gd.rounded_rectangle([244, 156, 396, 172], 8, fill=gold_l)
    gd.line([(400, 170), (400, 296)], fill=gold_d, width=4)
    # raised center plate for the big stone
    gd.polygon([(320, 196), (360, 222), (352, 270), (320, 286), (288, 270), (280, 222)], fill=gold_d)
    gd.polygon([(320, 202), (354, 224), (347, 266), (320, 279), (293, 266), (286, 224)], fill=gold)
    # tendon ridges
    for x in (266, 300, 340, 374):
        gd.line([(x, 176), (x + (320 - x) // 6, 200)], fill=gold_d, width=2)
    # fingers (index..pinky), pointing up, each in 3 segments
    fingers = [(248, 34, 118), (290, 36, 138), (332, 36, 130), (374, 30, 104)]
    for fx, fw, flen in fingers:
        top = 156 - flen
        segs = [(top, 36), (top + 38, 40), (top + 80, flen - 76)]
        for sy, sh in segs:
            plate(fx, sy, fw, sh, 10)
        ellipse(gd, fx + 4, top + 2, fw - 8, 12, gold_l)
    # thumb (left, angled)
    gd.polygon([(238, 236), (196, 196), (176, 160), (196, 146), (218, 168), (252, 206)], fill=gold)
    gd.polygon([(196, 150), (214, 168), (206, 174), (188, 158)], fill=gold_l)
    gd.line([(200, 180), (222, 166)], fill=gold_d, width=2)
    g = outline(g, gold_dd)
    g = outline(g, hexc('2a1808'))
    img.alpha_composite(g)

    # sockets: 4 knuckles, thumb, and the big one in the middle
    sockets = {
        "soul": (265, 168, 11), "time": (308, 166, 11), "mind": (350, 166, 11), "space": (389, 170, 10),
        "reality": (206, 168, 10), "power": (320, 240, 18),
    }
    for sid, (sx, sy, sr) in sockets.items():
        ellipse(d, sx - sr - 3, sy - sr - 3, (sr + 3) * 2, (sr + 3) * 2, gold_dd)
        ellipse(d, sx - sr - 1, sy - sr - 1, (sr + 1) * 2, (sr + 1) * 2, gold_l)
        ellipse(d, sx - sr, sy - sr, sr * 2, sr * 2, hexc('2a1a20'))
        ellipse(d, sx - sr + 2, sy - sr + 2, sr * 2 - 6, sr * 2 - 6, hexc('3a2630'))
    return img, sockets


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    town = night_town()
    base = bedroom()
    night = bedroom_night(base)
    morning = bedroom_morning(base)
    gl, sockets = gauntlet()
    # gauntlet.png + the sockets now come from tools/use_gemini_art.py (owner's Gemini gauntlet); keep them if present
    old = {}
    lp = os.path.join(ROOT, 'data', 'story', 'cutscene.json')
    if os.path.exists(lp):
        old = json.load(open(lp, encoding='utf-8'))
    if 'sockets' in old and os.path.exists(os.path.join(OUT, 'stones')):
        sockets = {k: tuple(v) for k, v in old['sockets'].items()}
        outs = (('night_town', town), ('bedroom_night', night), ('bedroom_morning', morning))
    else:
        outs = (('night_town', town), ('bedroom_night', night), ('bedroom_morning', morning), ('gauntlet', gl))
    for name, im in outs:
        im.save(os.path.join(OUT, name + '.png'))
    layout = {
        "_help": "Made by tools/make_cutscene.py. window = the see-through glass in the bedroom pictures; sockets = where each Stone sits on gauntlet.png (x, y, radius).",
        "window": list(WINDOW),
        "sockets": {k: list(v) for k, v in sockets.items()},
        "stone_order": ["soul", "time", "mind", "space", "power", "reality"],
        "colors": STONE_COLORS,
        "boy_feet": [320, 262],
    }
    with open(os.path.join(ROOT, 'data', 'story', 'cutscene.json'), 'w') as f:
        json.dump(layout, f, indent=1)
    sheet = new(W * 2, H * 2, hexc('000000'))
    sky = new(W, H, hexc('101236'))
    for i, im in enumerate((town, night, morning, gl)):
        bg = sky.copy() if i == 1 else new(W, H, hexc('9cc8f0')) if i == 2 else new(W, H, hexc('000000'))
        bg.alpha_composite(im)
        sheet.alpha_composite(bg, ((i % 2) * W, (i // 2) * H))
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'cutscene.png'))
    print('cutscene art written:', ', '.join(sorted(os.listdir(OUT))))


if __name__ == '__main__':
    main()
