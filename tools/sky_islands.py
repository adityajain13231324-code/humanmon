"""Shared drawing for Chapter 2's floating-island maps (Skystep Haven and the Skysteps).

The islands are grass and paths drawn with the town kit (tools/make_town.py), so they match every other outdoor map.
Around them: open sky with a sea of clouds far below, rocky undersides hanging under each island, iron anchor chains,
rope bridges with plank decks, prayer flags and wind chimes.
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

T = 32
SKY_TOP, SKY_MID, SKY_BOT = hexc('6cb4e8'), hexc('a6d6f2'), hexc('e2f2f8')
CLOUD, CLOUD_D, CLOUD_S = hexc('fbfdfe'), hexc('dbe8f0'), hexc('bccfdc')
ROCK, ROCK_D, ROCK_L, ROCK_DD = hexc('9a8a6c'), hexc('6a5c48'), hexc('bcac8a'), hexc('4a4034')
PLANK, PLANK_D, PLANK_L = hexc('c08a50'), hexc('7a5028'), hexc('dcaa6e')
ROPE, ROPE_D = hexc('d8c08a'), hexc('8a6e40')
FLAGS = [hexc('e84a3a'), hexc('f2c84a'), hexc('4a9ae8'), hexc('5ab85a'), hexc('f6f2e8')]


def oval(cx, cy, rx, ry, W, H, wobble=0.0, seed='isl'):
    """Cells inside a wobbly oval."""
    out = set()
    for y in range(H):
        for x in range(W):
            ang = math.atan2(y - cy, x - cx)
            r = 1.0 + wobble * math.sin(ang * 3 + len(seed)) * 0.5 + wobble * math.cos(ang * 5 + len(seed) * 0.7) * 0.5
            if ((x - cx) / (rx * r)) ** 2 + ((y - cy) / (ry * r)) ** 2 <= 1.0:
                out.add((x, y))
    return out


def sky(W, H, seed=1, sea_from=0.72):
    """Open sky: a soft gradient, high wispy clouds, distant islands and a sea of clouds along the bottom."""
    img = new(W * T, H * T)
    d = ImageDraw.Draw(img)
    PH = H * T
    for yy in range(0, PH, 4):
        f = yy / PH
        c = mix(SKY_TOP, SKY_MID, min(1.0, f / 0.55)) if f < 0.55 else mix(SKY_MID, SKY_BOT, min(1.0, (f - 0.55) / 0.45))
        rect(d, 0, yy, W * T, 4, c)
    r = rng('skywisp', seed)
    for k in range(W // 3):                                   # high, thin streaks
        x, y = r.randint(-40, W * T), r.randint(10, int(PH * 0.5))
        w = r.randint(40, 120)
        hline(d, x, y, w, (255, 255, 255, 110))
        hline(d, x + 10, y + 1, w - 20, (255, 255, 255, 70))
    for k in range(5):                                        # far-off floating islands, pale with distance
        x, y = r.randint(0, W * T), r.randint(int(PH * 0.15), int(PH * 0.6))
        s = r.randint(10, 20)
        rock_c, grass_c = mix(ROCK_D, SKY_MID, 0.6), mix(hexc('6fbf54'), SKY_MID, 0.55)
        d.polygon([(x - s, y), (x + s, y), (x + s // 2, y + s // 2), (x + 2, y + s + 4), (x - s // 2, y + s // 2)], fill=rock_c)
        ellipse(d, x - s - 1, y - 4, 2 * s + 2, 7, grass_c)
        if s > 14:
            rect(d, x - 4, y - 9, 7, 6, mix(hexc('f2e8d4'), SKY_MID, 0.5))
            d.polygon([(x - 6, y - 9), (x, y - 14), (x + 5, y - 9)], fill=mix(hexc('4a62b0'), SKY_MID, 0.5))
    # the cloud sea: overlapping puffs, darker underneath
    base = int(PH * sea_from)
    rect(d, 0, base + 30, W * T, PH, CLOUD_D)
    for row in range(4):
        y = base + row * 22
        for k in range(0, W * T + 60, 34):
            rr = rng('sea', seed, row, k)
            rad = rr.randint(16, 30)
            cx = k + rr.randint(-10, 10)
            ellipse(d, cx - rad, y + 4, rad * 2, rad, CLOUD_S if row < 2 else CLOUD_D)
            ellipse(d, cx - rad, y, rad * 2, rad, CLOUD)
    return img


def puffs(img, W, H, seed=2, n=10):
    """A few soft clouds drifting between the islands (drawn on the sky, under the islands)."""
    d = ImageDraw.Draw(img)
    r = rng('puff', seed)
    for k in range(n):
        x, y = r.randint(-20, W * T), r.randint(20, H * T - 80)
        w = r.randint(50, 110)
        rect(d, x, y + 8, w, 10, CLOUD_D)
        for j in range(4):
            rad = r.randint(9, 15)
            ellipse(d, x + j * w // 4, y + 10 - rad, rad * 2, rad * 2 - 4, CLOUD)


def apply_sky(ground, islands, sky_img, W, H):
    """Keep the drawn ground only where the islands are; everywhere else shows the sky."""
    m = np.zeros((H, W), bool)
    for (x, y) in islands:
        m[y, x] = True
    mask = mt.to_px(m, 6)
    arr = np.array(ground)
    sa = np.array(sky_img)
    arr[~mask] = sa[~mask]
    ground.paste(Image.fromarray(arr, 'RGBA'))
    return mask


def undersides(img, islands, W, H, seed=3):
    """A rocky underside hanging below every island, and a rock lip along every edge where the grass ends."""
    d = ImageDraw.Draw(img)
    isl = set(islands)
    # undersides: for each column, from the lowest island cell down a few tiles, tapering
    cols = {}
    for (x, y) in isl:
        if (x, y + 1) not in isl:
            cols.setdefault(x, []).append(y)
    shadow = new(W * T, H * T)
    sd = ImageDraw.Draw(shadow)
    for x, ys in cols.items():
        for y in ys:
            r = rng('under', seed, x, y)
            # how deep the rock hangs: deeper under the middle of the island (count cells above)
            depth_cells = sum(1 for yy in range(y, -1, -1) if (x, yy) in isl)
            depth = int(min(4.5, 1.2 + depth_cells * 0.28) * T) + r.randint(-8, 8)
            x0, y0 = x * T, (y + 1) * T - 6
            pts = [(x0 - 2, y0), (x0 + T + 2, y0)]
            k = 0
            while k <= T:
                pts.append((x0 + T - k, y0 + depth - abs(k - T // 2) // 2 + r.randint(-6, 4)))
                k += 8
            d.polygon(pts, fill=ROCK_D)
            d.polygon([(x0 + 4, y0), (x0 + T - 4, y0), (x0 + T // 2, y0 + depth - 10)], fill=ROCK)
            for s in range(3):
                yy = y0 + 6 + s * (depth // 4)
                hline(d, x0 + 6 + s * 2, yy, T - 14 - s * 4, ROCK_L if s == 0 else ROCK_DD)
            sd.rectangle([x0, y0 + depth - 10, x0 + T, y0 + depth + 30], fill=(40, 60, 90, 30))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(6)))
    d = ImageDraw.Draw(img)
    # the rock lip: where the island meets sky on the bottom and sides
    for (x, y) in sorted(isl):
        x0, y0 = x * T, y * T
        if (x, y + 1) not in isl:
            for kk in range(-4, T, 7):
                r = rng('ulip', x, y, kk)
                w, h = r.randint(9, 13), r.randint(8, 14)
                ellipse(d, x0 + kk, y0 + T - h + 2, w, h + 4, ROCK_D)
                ellipse(d, x0 + kk, y0 + T - h, w, h + 2, ROCK)
                ellipse(d, x0 + kk + 2, y0 + T - h + 1, w // 2, 3, ROCK_L)
        for side in (-1, 1):
            if (x + side, y) not in isl:
                ex = x0 + (T - 10 if side == 1 else -2)
                for kk in range(-2, T, 7):
                    r = rng('slip', x, y, kk, side)
                    w, h = r.randint(8, 12), r.randint(9, 13)
                    ellipse(d, ex + 2, y0 + kk, w, h, ROCK_D)
                    ellipse(d, ex, y0 + kk, w, h, ROCK)
        if (x, y - 1) not in isl:
            for kk in range(0, T, 6):
                r = rng('tlip', x, y, kk)
                ellipse(d, x0 + kk - 1, y0 - 3, r.randint(7, 10), 6, hexc('4f9a3c'))
                ellipse(d, x0 + kk, y0 - 4, r.randint(6, 9), 5, hexc('6fbf54'))


def chains(img, anchors):
    """Iron anchor chains hanging down from an island's underside into the clouds: they hold the island in place."""
    d = ImageDraw.Draw(img)
    for (x, y, length) in anchors:
        for k in range(0, length, 7):
            yy = y + k
            if (k // 7) % 2 == 0:
                d.ellipse([x - 3, yy, x + 3, yy + 9], outline=hexc('3a3e48'), width=2)
            else:
                rect(d, x - 1, yy, 3, 9, hexc('5c6270'))
        ellipse(d, x - 8, y - 6, 16, 10, hexc('3a3e48'))
        ellipse(d, x - 5, y - 4, 10, 6, hexc('8a92a2'))


def rope_bridge(img, above, cells, horizontal=True):
    """A plank bridge with rope rails over open sky. cells: the walkable bridge cells."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    xs = [c[0] for c in cells]
    ys = [c[1] for c in cells]
    x0, x1 = min(xs) * T, (max(xs) + 1) * T
    y0, y1 = min(ys) * T, (max(ys) + 1) * T
    if horizontal:
        rect(d, x0 - 6, y0 + 4, x1 - x0 + 12, y1 - y0 - 4, PLANK_D)
        for px in range(x0 - 4, x1 + 4, 8):
            r = rng('plank', px, y0)
            rect(d, px, y0 + 6, 7, y1 - y0 - 10, PLANK if r.random() < 0.7 else PLANK_L)
            vline(d, px + 6, y0 + 6, y1 - y0 - 10, PLANK_D)
            d.point((px + 3, y0 + 8), fill=PLANK_D)
        rect(d, x0 - 6, y1 - 4, x1 - x0 + 12, 6, (30, 40, 60, 60))       # shadow under the deck
        for yy, layer in ((y0 + 2, a), (y1 - 6, d)):
            pts = []
            for k in range(0, x1 - x0 + 13, 4):
                sag = math.sin(k / (x1 - x0 + 12) * math.pi) * 5
                pts.append((x0 - 6 + k, yy + sag))
            layer.line(pts, fill=ROPE_D, width=3)
            layer.line([(p[0], p[1] - 1) for p in pts], fill=ROPE, width=1)
        for px in (x0 - 8, x1 + 2):
            for yy, layer in ((y0 - 10, a), (y1 - 14, d)):
                rect(layer, px, yy, 6, 16, hexc('6e4626'))
                vline(layer, px + 1, yy, 16, hexc('b07a48'))
    else:
        rect(d, x0 + 4, y0 - 6, x1 - x0 - 8, y1 - y0 + 12, PLANK_D)
        for py in range(y0 - 4, y1 + 4, 8):
            r = rng('plankv', x0, py)
            rect(d, x0 + 6, py, x1 - x0 - 12, 7, PLANK if r.random() < 0.7 else PLANK_L)
            hline(d, x0 + 6, py + 6, x1 - x0 - 12, PLANK_D)
        for xx in (x0 + 2, x1 - 6):
            pts = [(xx + math.sin(k / (y1 - y0 + 12) * math.pi) * (3 if xx < x0 + 10 else -3), y0 - 6 + k)
                   for k in range(0, y1 - y0 + 13, 4)]
            d.line(pts, fill=ROPE_D, width=3)
            d.line([(p[0] + 1, p[1]) for p in pts], fill=ROPE, width=1)
        for py in (y0 - 12, y1 - 2):
            for xx in (x0 + 1, x1 - 7):
                rect(d, xx, py, 6, 14, hexc('6e4626'))
                vline(d, xx + 1, py, 14, hexc('b07a48'))


def flag_line(layer, p0, p1, seed=0, sag=10):
    """A string of prayer flags between two points."""
    d = ImageDraw.Draw(layer)
    n = max(4, int(math.dist(p0, p1) / 9))
    pts = []
    for k in range(n + 1):
        t = k / n
        pts.append((p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t + math.sin(t * math.pi) * sag))
    d.line(pts, fill=hexc('6e5a3a'), width=1)
    for k, (x, y) in enumerate(pts[1:-1]):
        c = FLAGS[(k + seed) % len(FLAGS)]
        rect(d, int(x) - 3, int(y) + 1, 6, 8, c)
        hline(d, int(x) - 3, int(y) + 8, 6, shade(c, 0.7))


def flag_pole(img, above, x, y, h=70, seed=0):
    """A tall wooden pole with a pennant; returns the top point (for stringing flags)."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    bx, by = x * T + 15, y * T + 26
    rect(d, bx - 4, by - 2, 10, 6, hexc('6e5a48'))
    top = by - h
    rect(d, bx - 1, by - 34, 4, 34, hexc('7a5028'))
    rect(a, bx - 1, top, 4, h - 34, hexc('7a5028'))
    vline(a, bx, top, h - 34, hexc('b07a48'))
    c = FLAGS[seed % len(FLAGS)]
    a.polygon([(bx + 3, top + 2), (bx + 22, top + 7), (bx + 3, top + 12)], fill=c, outline=shade(c, 0.6))
    return (bx + 1, top + 4)


def chime(above, x, y):
    """A wind chime hanging from a little bracket (pure decoration, on the above layer)."""
    a = ImageDraw.Draw(above)
    rect(a, x - 6, y, 12, 2, hexc('6e4626'))
    for k, l in enumerate((10, 14, 8, 12)):
        vline(a, x - 5 + k * 3, y + 2, l, hexc('c8c0a8'))
        rect(a, x - 6 + k * 3, y + 2 + l, 3, 2, hexc('e0d8c0'))
