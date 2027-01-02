"""Redraws the Chapter 5 and 6 battle backgrounds with more detail (2027-01-02).

The first versions (tools/make_wardens_ch5_6.py) were flat placeholders: a few blocks and one colour of floor. These
are 640 x 360 pixel-art scenes drawn by code: dithered skies, layered silhouettes, lights, steam and dust. The battle
screen draws the two fighter platforms itself and its menu covers the bottom 70 pixels, so the busy parts sit at the
sides and above the ground line (y = 232), and the middle stays calm behind the fighters.

    python3 tools/make_ch56_backgrounds_v2.py          # writes assets/battle/backgrounds/*_background.png
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
W, H = 640, 360
GROUND = 232
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


class Pic:
    def __init__(self, seed):
        self.a = np.zeros((H, W, 3), float)
        self.rng = random.Random(seed)
        self.nrng = np.random.default_rng(seed)

    # ---------------------------------------------------------------- fills
    def vgrad(self, y0, y1, stops, x0=0, x1=W, steps=10):
        """Banded, dithered vertical gradient (stops: list of (t, rgb))."""
        ys = np.arange(y0, y1)
        t = (ys - y0) / max(1, y1 - y0 - 1)
        cols = np.array([_lerp_stops(stops, v) for v in t])
        # quantize into bands with ordered dithering between neighbours
        band = t * steps
        lo = np.floor(band)
        frac = band - lo
        xs = np.arange(x0, x1)
        thr = BAYER[(ys[:, None] % 4), (xs[None, :] % 4)]
        use_hi = frac[:, None] > thr
        tl = np.clip(lo / steps, 0, 1)
        th = np.clip((lo + 1) / steps, 0, 1)
        cl = np.array([_lerp_stops(stops, v) for v in tl])
        ch = np.array([_lerp_stops(stops, v) for v in th])
        self.a[y0:y1, x0:x1] = np.where(use_hi[..., None], ch[:, None, :], cl[:, None, :])
        return cols

    def rect(self, x0, y0, x1, y1, c):
        x0, x1 = max(0, int(x0)), min(W, int(x1))
        y0, y1 = max(0, int(y0)), min(H, int(y1))
        if x1 > x0 and y1 > y0:
            self.a[y0:y1, x0:x1] = c

    def poly(self, pts, c):
        m = Image.new('L', (W, H), 0)
        ImageDraw.Draw(m).polygon([(float(x), float(y)) for x, y in pts], fill=255)
        mk = np.array(m) > 127
        self.a[mk] = c

    def ellipse(self, cx, cy, rx, ry, c, alpha=1.0):
        yy, xx = np.ogrid[:H, :W]
        mk = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1
        self.a[mk] = self.a[mk] * (1 - alpha) + np.array(c) * alpha

    def glow(self, cx, cy, r, c, strength=0.6, squash=1.0):
        yy, xx = np.ogrid[:H, :W]
        d = np.sqrt((xx - cx) ** 2 + ((yy - cy) / squash) ** 2) / r
        f = np.clip(1 - d, 0, 1) ** 2 * strength
        self.a += f[..., None] * np.array(c)

    def shade(self, x0, y0, x1, y1, k):
        x0, x1 = max(0, int(x0)), min(W, int(x1))
        y0, y1 = max(0, int(y0)), min(H, int(y1))
        self.a[y0:y1, x0:x1] *= k

    def line(self, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / max(1, n)
            x, y = int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t))
            self.rect(x - w // 2, y - w // 2, x - w // 2 + w, y - w // 2 + w, c)

    def noise(self, x0, y0, x1, y1, amount, scale=1):
        x0, x1 = max(0, int(x0)), min(W, int(x1))
        y0, y1 = max(0, int(y0)), min(H, int(y1))
        h, w = (y1 - y0 + scale - 1) // scale, (x1 - x0 + scale - 1) // scale
        n = self.nrng.normal(0, amount, (h, w))
        n = np.kron(n, np.ones((scale, scale)))[:y1 - y0, :x1 - x0]
        self.a[y0:y1, x0:x1] += n[..., None]

    def light_cone(self, x_top, w_top, x_bot, w_bot, y0, y1, c, strength):
        yy, xx = np.mgrid[y0:y1, 0:W]
        t = (yy - y0) / max(1, y1 - y0)
        cx = x_top + (x_bot - x_top) * t
        hw = (w_top + (w_bot - w_top) * t) / 2
        d = np.abs(xx - cx) / hw
        f = np.clip(1 - d, 0, 1) ** 1.5 * (1 - t * 0.6) * strength
        f *= (BAYER[yy % 4, xx % 4] * 0.35 + 0.8)
        self.a[y0:y1] += f[..., None] * np.array(c)

    def save(self, name):
        img = Image.fromarray(np.clip(self.a, 0, 255).astype(np.uint8), 'RGB')
        img.save(os.path.join(OUT, name + '_background.png'))
        return img


def _lerp_stops(stops, t):
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        if t <= t1:
            k = 0 if t1 == t0 else (t - t0) / (t1 - t0)
            return [c0[i] + (c1[i] - c0[i]) * k for i in range(3)]
    return list(stops[-1][1])


def mix(c1, c2, k):
    return [c1[i] + (c2[i] - c1[i]) * k for i in range(3)]


# ====================================================================== Ironmouth yard (dusk, scrap and smokestacks)
def ironmouth_yard():
    p = Pic(51)
    p.vgrad(0, GROUND, [(0, (46, 34, 70)), (0.45, (122, 62, 78)), (0.75, (214, 112, 70)), (1, (246, 176, 96))], steps=14)
    p.glow(470, 205, 90, (255, 190, 110), 0.55)
    p.ellipse(470, 205, 26, 26, (255, 214, 140))
    p.ellipse(470, 205, 20, 20, (255, 236, 180))
    # thin cloud bands
    for y, x0, x1 in [(54, 40, 260), (62, 90, 330), (96, 380, 620), (104, 430, 600), (150, 300, 520), (140, 10, 170)]:
        p.rect(x0, y, x1, y + 3, (174, 92, 104))
        p.rect(x0 + 20, y + 3, x1 - 30, y + 5, (150, 78, 98))
        p.rect(x0 + 10, y - 1, x1 - 50, y, (210, 130, 120))
    # far mesas
    pts = [(0, 200)]
    x = 0
    r = p.rng
    while x < W:
        w = r.randint(50, 120)
        top = r.randint(150, 185)
        pts += [(x + 8, top), (x + w - 8, top), (x + w, 200)]
        x += w + r.randint(0, 30)
    pts += [(W, 200), (W, GROUND), (0, GROUND)]
    p.poly(pts, (128, 66, 74))
    p.rect(0, 198, W, GROUND, (112, 56, 68))
    # mid: sheds, stacks, crane (left and right thirds busier)
    dark, mid, lit = (46, 30, 44), (62, 40, 56), (255, 196, 110)
    for sx, sw, sh in [(0, 92, 52), (86, 70, 38), (470, 80, 44), (560, 80, 60)]:
        top = GROUND - sh
        p.rect(sx, top, sx + sw, GROUND, mid)
        p.poly([(sx - 4, top), (sx + sw // 2, top - 14), (sx + sw + 4, top)], dark)
        for wx in range(sx + 8, sx + sw - 10, 16):
            if r.random() < 0.7:
                p.rect(wx, top + 10, wx + 7, top + 16, lit)
                p.rect(wx, top + 16, wx + 7, top + 17, (150, 90, 60))
        for yy in range(top + 2, GROUND, 4):
            p.rect(sx, yy, sx + sw, yy + 1, (54, 34, 50))
    for cx, top, wd in [(120, 92, 14), (150, 118, 11), (530, 104, 16)]:
        p.rect(cx, top, cx + wd, GROUND - 30, dark)
        p.rect(cx - 2, top, cx + wd + 2, top + 5, (80, 52, 66))
        for yy in range(top + 14, GROUND - 30, 18):
            p.rect(cx, yy, cx + wd, yy + 2, (88, 56, 62))
        p.glow(cx + wd / 2, top + 2, 10, (255, 140, 80), 0.5)
        # smoke plume drifting right
        sx, sy = cx + wd / 2, top - 4
        for i in range(14):
            rad = 6 + i * 1.9
            p.ellipse(sx + i * 7 + math.sin(i) * 3, sy - i * 6, rad, rad * 0.8, (96, 70, 92), 0.18 + 0.02 * (14 - i) / 14)
    # crane on the right: tower, truss boom, cable and hook
    tx = 600
    p.rect(tx, 70, tx + 10, GROUND - 60, (74, 48, 46))
    for yy in range(74, GROUND - 60, 12):
        p.line(tx, yy, tx + 10, yy + 12, (110, 70, 52))
        p.line(tx + 10, yy, tx, yy + 12, (110, 70, 52))
    p.rect(380, 66, tx + 30, 72, (196, 132, 46))
    for bx in range(384, tx + 26, 10):
        p.line(bx, 72, bx + 5, 66, (140, 90, 38))
    p.rect(tx - 4, 60, tx + 14, 66, (196, 132, 46))
    p.line(420, 72, 420, 150, (40, 28, 40))
    p.rect(414, 150, 427, 156, (170, 110, 40))
    p.rect(418, 156, 423, 164, (170, 110, 40))
    # scrap piles at the sides
    for cx, cy, rw, rh in [(40, GROUND, 70, 28), (610, GROUND, 60, 24)]:
        p.ellipse(cx, cy, rw, rh, (70, 44, 48))
        for _ in range(40):
            x0 = cx + r.randint(-rw + 10, rw - 14)
            y0 = cy - r.randint(2, rh - 2)
            p.rect(x0, y0, x0 + r.randint(4, 12), y0 + r.randint(2, 4), r.choice([(104, 70, 62), (134, 92, 70), (84, 56, 60), (150, 106, 80)]))
    # ground: packed sand, rails, puddles, bolts
    p.vgrad(GROUND, H, [(0, (170, 112, 74)), (1, (110, 70, 56))], steps=8)
    p.noise(0, GROUND, W, H, 7, 2)
    for ry in (246, 254):
        p.rect(0, ry, W, ry + 2, (86, 64, 62))
        p.rect(0, ry, W, ry + 1, (190, 160, 140))
    for tx0 in range(0, W, 14):
        p.rect(tx0, 244, tx0 + 6, 258, (96, 66, 52))
    p.rect(0, 246, W, 248, (200, 176, 160))
    p.rect(0, 254, W, 256, (200, 176, 160))
    for cx, cy, rw in [(110, 300, 36), (520, 318, 44), (330, 336, 26)]:
        p.ellipse(cx, cy, rw, rw * 0.28, (46, 36, 52))
        p.ellipse(cx - rw * 0.3, cy - 2, rw * 0.35, rw * 0.08, (120, 90, 140))
    for _ in range(160):
        x0, y0 = r.randint(0, W - 3), r.randint(GROUND + 30, H - 2)
        p.rect(x0, y0, x0 + r.randint(1, 3), y0 + 1, r.choice([(120, 80, 60), (200, 150, 110), (90, 64, 54)]))
    p.rect(0, GROUND, W, GROUND + 1, (226, 160, 104))
    # warm dust haze low over the ground
    p.a[GROUND - 20:GROUND + 20] = p.a[GROUND - 20:GROUND + 20] * 0.9 + np.array([250, 170, 110]) * 0.1
    return p.save('ironmouth_yard')


# ====================================================================== the Dead Foundry (dark hall, belts, a glow of molten ink)
def dead_foundry():
    p = Pic(52)
    r = p.rng
    p.vgrad(0, GROUND, [(0, (20, 16, 24)), (1, (44, 30, 38))], steps=8)
    # brick wall with varied bricks
    for row, y in enumerate(range(14, GROUND - 24, 8)):
        off = 0 if row % 2 else 12
        for x in range(-off, W, 24):
            k = r.uniform(0.75, 1.15)
            base = (74 * k, 38 * k, 36 * k)
            p.rect(x + 1, y + 1, x + 23, y + 7, base)
            p.rect(x + 1, y + 1, x + 23, y + 2, mix(base, (120, 70, 60), 0.4))
    p.shade(0, 14, W, GROUND - 24, 0.75)
    # tall arched windows with faint cold light
    for wx in [70, 250, 430]:
        p.rect(wx, 40, wx + 60, 150, (26, 30, 46))
        p.ellipse(wx + 30, 40, 30, 20, (26, 30, 46))
        for gx in range(wx + 14, wx + 60, 15):
            p.rect(gx, 24, gx + 2, 150, (54, 40, 44))
        for gy in range(64, 150, 22):
            p.rect(wx, gy, wx + 60, gy + 2, (54, 40, 44))
        p.light_cone(wx + 30, 50, wx + 70, 120, 60, GROUND, (70, 90, 130), 0.22)
    # girders across the top
    p.rect(0, 0, W, 14, (36, 30, 36))
    p.rect(0, 12, W, 16, (70, 58, 60))
    for x in range(0, W, 20):
        p.line(x, 2, x + 10, 12, (58, 48, 52))
        p.line(x + 10, 12, x + 20, 2, (58, 48, 52))
    # hanging chains with hooks
    for cx, ln in [(40, 120), (180, 80), (350, 96), (560, 136), (610, 70)]:
        for y in range(16, 16 + ln, 4):
            p.rect(cx, y, cx + 2, y + 3, (120, 110, 112) if (y // 4) % 2 else (86, 80, 84))
        p.rect(cx - 3, 16 + ln, cx + 5, 16 + ln + 2, (150, 140, 140))
        p.rect(cx + 3, 16 + ln + 2, cx + 5, 16 + ln + 8, (150, 140, 140))
        p.rect(cx - 1, 16 + ln + 7, cx + 4, 16 + ln + 9, (150, 140, 140))
    # molten vat glow at the right edge
    p.glow(620, 200, 170, (255, 120, 60), 0.55)
    p.glow(620, 200, 60, (255, 200, 120), 0.5)
    p.rect(560, 170, W, 232, (52, 36, 40))
    p.rect(556, 166, W, 172, (96, 74, 70))
    p.rect(570, 160, W, 168, (255, 150, 70))
    p.rect(570, 158, W, 160, (255, 220, 140))
    # catwalk rail behind, hazard stripe
    p.rect(0, GROUND - 24, W, GROUND - 22, (120, 104, 96))
    for x in range(0, W, 26):
        p.rect(x, GROUND - 24, x + 2, GROUND - 6, (100, 88, 84))
    p.rect(0, GROUND - 8, W, GROUND, (40, 34, 38))
    for x in range(-8, W, 16):
        p.poly([(x, GROUND), (x + 8, GROUND - 8), (x + 16, GROUND - 8), (x + 8, GROUND)], (210, 170, 50))
    # a conveyor belt on the left with rollers and a few crates
    p.rect(0, GROUND - 48, 200, GROUND - 40, (50, 46, 50))
    p.rect(0, GROUND - 49, 200, GROUND - 48, (110, 104, 104))
    for x in range(6, 200, 14):
        p.ellipse(x, GROUND - 44, 4, 4, (90, 84, 86))
        p.rect(x - 1, GROUND - 45, x + 1, GROUND - 43, (140, 130, 130))
    for x0, s in [(30, 18), (90, 14), (140, 20)]:
        p.rect(x0, GROUND - 49 - s, x0 + s, GROUND - 49, (110, 76, 50))
        p.rect(x0, GROUND - 49 - s, x0 + s, GROUND - 47 - s, (150, 110, 70))
        p.line(x0, GROUND - 49 - s, x0 + s, GROUND - 49, (80, 54, 40))
    # steel floor plates with rivets
    p.vgrad(GROUND, H, [(0, (62, 58, 66)), (1, (34, 32, 40))], steps=8)
    for y in range(GROUND, H, 26):
        p.rect(0, y, W, y + 1, (24, 22, 28))
        p.rect(0, y + 1, W, y + 2, (90, 86, 94))
        for x in range((y // 26 % 2) * 40, W, 80):
            p.rect(x, y, x + 1, y + 26, (24, 22, 28))
            for ry in (y + 5, y + 20):
                p.rect(x + 5, ry, x + 7, ry + 2, (110, 106, 112))
                p.rect(x + 73, ry, x + 75, ry + 2, (110, 106, 112))
    p.noise(0, GROUND, W, H, 4, 1)
    # floor lit orange from the vat, cold from the windows
    yy, xx = np.mgrid[GROUND:H, 0:W]
    f = np.clip(1 - np.hypot(xx - 620, (yy - GROUND) * 2) / 360, 0, 1) ** 2
    p.a[GROUND:H] += f[..., None] * np.array([120, 50, 20])
    # floating embers near the vat
    for _ in range(40):
        x0, y0 = r.randint(440, W - 2), r.randint(60, 220)
        p.rect(x0, y0, x0 + 1, y0 + 1, (255, r.randint(150, 220), 90))
    return p.save('dead_foundry')


# ====================================================================== the Crucible (the Iron Warden's chamber)
def foundry_crucible():
    p = Pic(53)
    r = p.rng
    p.vgrad(0, GROUND, [(0, (10, 6, 16)), (0.7, (34, 14, 40)), (1, (60, 22, 58))], steps=10)
    # pillars receding on both sides
    for i, (x, w) in enumerate([(0, 46), (70, 34), (126, 24), (530, 24), (572, 34), (600, 46)]):
        dk = 0.55 + 0.15 * (i in (1, 4)) + 0.3 * (i in (2, 3))
        base = (52 * dk, 34 * dk, 56 * dk)
        p.rect(x, 0, x + w, GROUND, base)
        p.rect(x, 0, x + 3, GROUND, mix(base, (140, 90, 150), 0.35))
        for y in range(20, GROUND, 30):
            p.rect(x, y, x + w, y + 2, mix(base, (0, 0, 0), 0.4))
        p.rect(x - 3, GROUND - 14, x + w + 3, GROUND, mix(base, (20, 10, 20), 0.3))
    # the great crucible hanging on chains, tipped, pouring molten ink (violet) down the middle-right
    cx, cy = 400, 78
    for chx in (cx - 40, cx + 40):
        for y in range(0, cy - 20, 4):
            p.rect(chx, y, chx + 2, y + 3, (90, 80, 96) if (y // 4) % 2 else (60, 54, 70))
    p.poly([(cx - 56, cy - 24), (cx + 56, cy - 30), (cx + 44, cy + 30), (cx - 40, cy + 34)], (56, 48, 62))
    p.poly([(cx - 56, cy - 24), (cx + 56, cy - 30), (cx + 52, cy - 20), (cx - 52, cy - 14)], (96, 86, 104))
    for k in range(-40, 44, 12):
        p.rect(cx + k, cy - 18, cx + k + 3, cy + 30, (44, 38, 50))
    p.poly([(cx + 50, cy - 24), (cx + 70, cy - 10), (cx + 62, cy - 4)], (96, 86, 104))
    # the pour
    for y in range(cy - 8, GROUND - 6):
        t = (y - cy) / (GROUND - cy)
        x = cx + 66 + t * 6
        wd = 5 + t * 3
        p.rect(x - wd / 2, y, x + wd / 2, y + 1, (190, 90, 255))
        p.rect(x - 1, y, x + 1, y + 1, (240, 200, 255))
    p.glow(cx + 70, GROUND - 6, 140, (170, 70, 230), 0.6, squash=0.5)
    p.glow(cx + 66, cy, 60, (200, 110, 255), 0.35)
    # pool of ink at the pour's foot and a glowing floor grate ring
    p.vgrad(GROUND, H, [(0, (40, 22, 46)), (1, (18, 10, 24))], steps=8)
    for y in range(GROUND, H, 12):
        p.rect(0, y, W, y + 1, (26, 14, 30))
    for x in range(0, W, 12):
        p.rect(x, GROUND, x + 1, H, (26, 14, 30))
    yy, xx = np.mgrid[GROUND:H, 0:W]
    ring = np.abs(np.hypot((xx - 320) / 280.0, (yy - 300) / 60.0) - 1) < 0.018
    p.a[GROUND:H][ring] = p.a[GROUND:H][ring] * 0.5 + np.array([130, 70, 180]) * 0.5
    p.ellipse(cx + 72, GROUND + 6, 44, 8, (120, 50, 180))
    p.ellipse(cx + 72, GROUND + 5, 30, 4, (210, 150, 255))
    f = np.clip(1 - np.hypot(xx - (cx + 72), (yy - GROUND) * 2.5) / 330, 0, 1) ** 2
    p.a[GROUND:H] += f[..., None] * np.array([90, 40, 120])
    # steam rising on the left, embers everywhere
    for i in range(18):
        x0 = 170 + r.randint(-20, 40)
        y0 = GROUND - i * 11
        p.ellipse(x0 + math.sin(i * 0.8) * 10, y0, 14 + i, 8 + i * 0.5, (120, 100, 140), 0.045)
    for _ in range(70):
        x0, y0 = r.randint(0, W - 2), r.randint(20, GROUND)
        p.rect(x0, y0, x0 + 1, y0 + 1, r.choice([(230, 160, 255), (255, 200, 120), (190, 120, 255)]))
    p.rect(0, GROUND, W, GROUND + 1, (120, 70, 140))
    return p.save('foundry_crucible')


# ====================================================================== the Echo Archive (warm library, light from high windows)
def book_wall(p, x0, x1, y0, y1, wood, palette, pale=False):
    r = p.rng
    p.rect(x0, y0, x1, y1, mix(wood, (0, 0, 0), 0.35))
    p.rect(x0, y0, x1, y0 + 6, wood)
    shelf_h = 30
    for sy in range(y0 + 6, y1 - 4, shelf_h):
        x = x0 + 3
        while x < x1 - 4:
            bw = r.choice([4, 5, 5, 6, 7])
            bh = r.randint(shelf_h - 12, shelf_h - 4)
            lean = r.random() < 0.06
            c = r.choice(palette)
            if pale:
                c = mix(c, (236, 232, 226), 0.8)
            top = sy + shelf_h - 3 - bh
            if lean:
                p.poly([(x, sy + shelf_h - 3), (x + bw, sy + shelf_h - 3), (x + bw + 4, top + 2), (x + 4, top + 2)], c)
            else:
                p.rect(x, top, x + bw, sy + shelf_h - 3, c)
                p.rect(x, top, x + 1, sy + shelf_h - 3, mix(c, (255, 255, 255), 0.25))
                p.rect(x + bw - 1, top, x + bw, sy + shelf_h - 3, mix(c, (0, 0, 0), 0.35))
                if bh > 14 and not pale:
                    p.rect(x, top + 4, x + bw, top + 5, mix(c, (240, 210, 120), 0.5))
            x += bw + (r.randint(2, 6) if r.random() < 0.08 else 0)
        p.rect(x0, sy + shelf_h - 3, x1, sy + shelf_h, wood)
        p.rect(x0, sy + shelf_h - 3, x1, sy + shelf_h - 2, mix(wood, (255, 230, 180), 0.3))
    p.rect(x0, y0, x0 + 3, y1, wood)
    p.rect(x1 - 3, y0, x1, y1, mix(wood, (0, 0, 0), 0.2))


def echo_archive():
    p = Pic(54)
    r = p.rng
    p.vgrad(0, GROUND, [(0, (40, 26, 22)), (1, (74, 50, 36))], steps=8)
    books = [(150, 52, 48), (52, 80, 128), (60, 110, 70), (150, 110, 50), (110, 60, 120), (170, 140, 90), (80, 50, 40), (40, 90, 100)]
    wood = (116, 76, 44)
    # tall shelves left and right, an arch and a high window in the middle
    book_wall(p, 0, 190, 20, GROUND, wood, books)
    book_wall(p, 450, W, 20, GROUND, wood, books)
    p.rect(190, 0, 450, GROUND, (70, 46, 34))
    for x in range(190, 450, 20):
        p.rect(x, 0, x + 1, GROUND, (60, 40, 30))
    # arch over a round window
    p.ellipse(320, 96, 92, 96, (86, 58, 40))
    p.ellipse(320, 96, 84, 88, (50, 34, 28))
    p.ellipse(320, 90, 54, 54, (120, 150, 190))
    p.ellipse(320, 90, 48, 48, (170, 200, 230))
    for a in range(0, 360, 30):
        x1, y1 = 320 + math.cos(math.radians(a)) * 48, 90 + math.sin(math.radians(a)) * 48
        p.line(320, 90, x1, y1, (86, 58, 40), 2)
    p.ellipse(320, 90, 12, 12, (86, 58, 40))
    p.light_cone(320, 80, 320, 240, 110, GROUND, (255, 230, 170), 0.35)
    # a reading lamp glow on each side and a rolling ladder on the right
    for lx in (120, 520):
        p.glow(lx, 150, 60, (255, 190, 100), 0.35)
    p.line(470, 24, 500, GROUND, (150, 104, 60), 3)
    p.line(500, 24, 530, GROUND, (150, 104, 60), 3)
    for t in range(0, 9):
        y = 40 + t * 22
        x = 470 + (y - 24) * 30 / (GROUND - 24)
        p.rect(x, y, x + 30, y + 2, (170, 120, 70))
    p.rect(460, 18, 540, 22, (90, 90, 96))
    # floating pages drifting through the light
    for _ in range(26):
        x0, y0 = r.randint(200, 440), r.randint(30, GROUND - 20)
        w, h = r.choice([(6, 4), (5, 3), (4, 5)])
        p.rect(x0, y0, x0 + w, y0 + h, (246, 238, 214))
        p.rect(x0, y0 + h - 1, x0 + w, y0 + h, (200, 188, 160))
    # marble floor, a red carpet runner down the middle
    p.vgrad(GROUND, H, [(0, (196, 178, 150)), (1, (150, 130, 106))], steps=8)
    for y in range(GROUND, H, 24):
        for x in range((y // 24 % 2) * 24, W, 48):
            p.shade(x, y, x + 24, y + 24, 0.92)
    for y in range(GROUND, H, 24):
        p.rect(0, y, W, y + 1, (140, 120, 98))
    for x in range(0, W, 24):
        p.rect(x, GROUND, x + 1, H, (160, 140, 116))
    p.noise(0, GROUND, W, H, 4, 2)
    p.poly([(276, GROUND), (364, GROUND), (420, H), (220, H)], (128, 36, 40))
    p.poly([(282, GROUND), (358, GROUND), (410, H), (230, H)], (150, 46, 48))
    p.poly([(276, GROUND), (282, GROUND), (230, H), (220, H)], (210, 170, 80))
    p.poly([(358, GROUND), (364, GROUND), (420, H), (410, H)], (210, 170, 80))
    # window light pooled on the floor
    yy, xx = np.mgrid[GROUND:H, 0:W]
    f = np.clip(1 - np.hypot((xx - 320) / 150.0, (yy - 270) / 40.0), 0, 1) ** 1.5
    p.a[GROUND:H] += f[..., None] * np.array([60, 50, 30])
    p.rect(0, GROUND, W, GROUND + 2, (110, 80, 56))
    return p.save('echo_archive')


# ====================================================================== the Silent Stacks (every book blank)
def echo_stacks():
    p = Pic(55)
    r = p.rng
    p.vgrad(0, GROUND, [(0, (60, 60, 74)), (1, (150, 150, 162))], steps=10)
    books = [(200, 196, 190), (214, 210, 204), (186, 184, 182), (226, 222, 214)]
    # three depths of pale shelves, fading into white
    book_wall(p, -20, 220, 50, GROUND, (120, 116, 122), books, pale=True)
    book_wall(p, 420, 660, 50, GROUND, (120, 116, 122), books, pale=True)
    book_wall(p, 220, 420, 80, GROUND, (140, 136, 142), books, pale=True)
    p.a[80:GROUND, 220:420] = p.a[80:GROUND, 220:420] * 0.55 + np.array([210, 210, 218]) * 0.45
    # one soft shaft of light from above onto the middle
    p.light_cone(320, 60, 320, 260, 0, GROUND, (255, 250, 236), 0.45)
    p.glow(320, 0, 120, (255, 255, 240), 0.4)
    # pages drifting down, some half faded
    for _ in range(60):
        x0, y0 = r.randint(0, W - 8), r.randint(10, GROUND)
        w, h = r.choice([(6, 4), (5, 3), (4, 5), (7, 4)])
        c = (250, 250, 248) if r.random() < 0.7 else (214, 214, 222)
        p.rect(x0, y0, x0 + w, y0 + h, c)
    # pale stone floor, the line across the floor (the Blank's mark), soft light
    p.vgrad(GROUND, H, [(0, (212, 210, 214)), (1, (160, 158, 168))], steps=8)
    for y in range(GROUND, H, 20):
        p.rect(0, y, W, y + 1, (186, 184, 190))
    for x in range(0, W, 40):
        p.rect(x + (0 if (x // 40) % 2 else 20), GROUND, x + 1 + (0 if (x // 40) % 2 else 20), H, (190, 188, 194))
    p.noise(0, GROUND, W, H, 3, 2)
    for x in range(120, 520):
        y = GROUND + 50 + int(math.sin(x / 40.0) * 3)
        p.rect(x, y, x + 1, y + 2, (70, 70, 84))
    yy, xx = np.mgrid[GROUND:H, 0:W]
    f = np.clip(1 - np.hypot((xx - 320) / 160.0, (yy - 280) / 40.0), 0, 1) ** 1.5
    p.a[GROUND:H] += f[..., None] * np.array([40, 40, 30])
    p.rect(0, GROUND, W, GROUND + 2, (130, 128, 140))
    return p.save('echo_stacks')


def main():
    for fn in (ironmouth_yard, dead_foundry, foundry_crucible, echo_archive, echo_stacks):
        fn()
        print('wrote', fn.__name__)


if __name__ == '__main__':
    main()
