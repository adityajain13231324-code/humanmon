"""Shared drawing for Chapter 2's floating-island maps (Skystep Haven and the Skysteps).

The islands are grass and paths drawn with the town kit (tools/make_town.py), so they match every other outdoor map.
Around them: open sky with a sea of clouds far below, rocky undersides hanging under each island, iron anchor chains,
rope bridges with plank decks, prayer flags and wind chimes.
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import detail_pass as dp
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
    # the cloud sea: rows of shaded pixel cumulus, the farther rows smaller and bluer
    base = int(PH * sea_from)
    rect(d, 0, base + 18, W * T, PH, CLOUD_D)
    rows = max(7, (PH - base) // 22 + 3)
    for row in range(rows):
        y = base + 10 + row * 22
        size = 34 + min(row, 8) * 6
        for k in range(-30 + (row % 2) * 22, W * T + 60, size - 6):
            rr = rng('sea', seed, row, k)
            dp.cumulus(d, k + rr.randint(-8, 8), y + rr.randint(-4, 4), size + rr.randint(-6, 10),
                       seed=('sea', seed, row, k))
    return img


def puffs(img, W, H, seed=2, n=10, sea_from=0.72, avoid=None):
    """Shaded pixel cumulus drifting between the islands (drawn on the sky, under the islands), and a few birds.
    `avoid` is the set of island cells: no cloud is placed within a cell of an island, so none ever looks as if it
    were sitting on the grass."""
    d = ImageDraw.Draw(img)
    r = rng('puff', seed)
    block = None
    if avoid:
        m = np.zeros((H, W), bool)
        for (x, y) in avoid:
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if 0 <= x + dx < W and 0 <= y + dy < H:
                        m[y + dy, x + dx] = True
        block = np.kron(m, np.ones((T, T), bool))
    placed = 0
    for k in range(n * 8):
        if placed >= n:
            break
        x, y = r.randint(-20, W * T), r.randint(40, int(H * T * sea_from) - 20)
        w = r.randint(50, 110)
        if block is not None:
            x0, x1 = max(0, x - 4), min(W * T, x + w + 4)
            y0, y1 = max(0, y - 44), min(H * T, y + 4)
            if x1 > x0 and block[y0:y1, x0:x1].any():
                continue
        dp.cumulus(d, x, y, w, seed=('puff', seed, k))
        placed += 1
    for k in range(3):
        dp.birds(d, r.randint(40, W * T - 80), r.randint(20, int(H * T * 0.5)), n=r.randint(2, 4), seed=(seed, k),
                 col=hexc('3e5a80'))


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
    """The rock that hangs under every island, drawn from the island's own outline: a soil band with roots under the
    grass, then layered rock strata that taper to a rounded point, lit from the left, outlined against the sky, with
    moss, vines and a few blue crystal glints. Also gives the grass a clean edge where it meets the sky."""
    m = np.zeros((H, W), bool)
    for (x, y) in islands:
        m[y, x] = True
    mask = mt.to_px(m, 6)
    PH, PW = mask.shape
    arr = np.array(img)
    rock = np.zeros((PH, PW), bool)
    shade_map = np.zeros((PH, PW), np.float32)
    band = np.full((PH, PW), -1, np.int32)
    # split into islands (connected groups of cells) so each gets its own taper
    from collections import deque
    seen, groups = set(), []
    for c in islands:
        if c in seen:
            continue
        g, q = [], deque([c])
        seen.add(c)
        while q:
            a = q.popleft()
            g.append(a)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (a[0] + dx, a[1] + dy)
                if n in islands and n not in seen:
                    seen.add(n)
                    q.append(n)
        groups.append(g)
    for gi, g in enumerate(groups):
        xs = [c[0] for c in g]
        ys = [c[1] for c in g]
        gm = np.zeros((H, W), bool)
        for (x, y) in g:
            gm[y, x] = True
        gmask = mt.to_px(gm, 6)
        px0, px1 = min(xs) * T - 6, (max(xs) + 1) * T + 6
        cx, hw = (px0 + px1) / 2, max(8, (px1 - px0) / 2)
        maxd = min(5.2 * T, 1.6 * T + (max(ys) - min(ys) + 1) * T * 0.45 + hw * 0.2)
        r = rng('und', seed, gi)
        ph = [r.uniform(0, 6.28) for _ in range(4)]
        for x in range(max(0, int(px0)), min(PW, int(px1))):
            col = np.nonzero(gmask[:, x])[0]       # this island's own pixels only
            if len(col) == 0:
                continue
            bot = col.max()
            t = (x - cx) / hw
            prof = max(0.0, 1 - t * t) ** 0.65
            wob = 0.82 + 0.1 * math.sin(x / 13 + ph[0]) + 0.06 * math.sin(x / 5.3 + ph[1]) + 0.04 * math.sin(x / 2.1 + ph[2])
            depth = int(10 + maxd * prof * wob)
            for y in range(bot + 1, min(PH, bot + depth)):
                if mask[y, x]:
                    break
                rock[y, x] = True
                k = y - bot
                band[y, x] = k
                shade_map[y, x] = t
    # colour the rock: soil, then strata bands that follow the island's bottom edge
    ramp_c = [np.array(c[:3]) for c in ROCK_RAMP]
    soil = np.array(hexc('4a3424')[:3])
    soil_d = np.array(hexc('2e2016')[:3])
    ys_, xs_ = np.nonzero(rock)
    for y, x in zip(ys_, xs_):
        k = band[y, x]
        t = shade_map[y, x]
        if k <= 3:
            c = soil if k <= 2 else soil_d
        else:
            sb = int((k + 3 * math.sin(x / 9.0)) // 9)
            base = 3 if sb % 3 == 0 else (2 if sb % 3 == 1 else 2)
            if (k + int(3 * math.sin(x / 9.0))) % 9 == 0:
                base = 1
            light = -t * 1.3 - k / 120.0
            idx = int(round(min(4, max(0, base + light))))
            c = ramp_c[idx]
        arr[y, x, :3] = c
        arr[y, x, 3] = 255
    # outline the rock against the sky
    edge = rock & ~(np.roll(rock, 1, 0) & np.roll(rock, -1, 0) & np.roll(rock, 1, 1) & np.roll(rock, -1, 1))
    edge &= ~mask
    arr[edge, :3] = np.array(INK_ROCK[:3])
    # a dark rim round the grass where it meets the sky (sides and back), the bottom gets the soil band
    grass_edge = mask & ~(np.roll(mask, 1, 0) & np.roll(mask, -1, 0) & np.roll(mask, 1, 1) & np.roll(mask, -1, 1))
    arr[grass_edge & ~rock, :3] = np.array(hexc('2f5a2a')[:3])
    img.paste(Image.fromarray(arr, 'RGBA'))
    d = ImageDraw.Draw(img)
    # vertical cracks, moss, roots, vines and crystal glints
    r = rng('underdeco', seed)
    pts = list(zip(ys_, xs_))
    for _ in range(len(pts) // 260):
        y, x = pts[r.randrange(len(pts))]
        k = band[y, x]
        if k < 8:
            continue
        roll = r.random()
        if roll < 0.35:
            d.line([(x, y), (x + r.randint(-2, 2), y + r.randint(4, 10))], fill=ROCK_RAMP[1])
        elif roll < 0.6:
            ellipse(d, x - 2, y - 1, r.randint(4, 7), 3, MOSS_C[r.randint(0, 1)])
        elif roll < 0.68:
            d.polygon([(x, y), (x + 2, y - 5), (x + 4, y)], fill=hexc('6ab4f0'))
            d.point((x + 2, y - 3), fill=hexc('dff4ff'))
    # roots and vines hanging out of the soil band under the grass
    for x in range(0, PW, 3):
        col = np.nonzero(rock[:, x])[0]
        if len(col) == 0 or r.random() > 0.22:
            continue
        top = col.min()
        L = r.randint(4, 16)
        if r.random() < 0.6:
            d.line([(x, top + 2), (x + r.randint(-2, 2), top + L)], fill=hexc('5a3e26'))
        else:
            y = top + 2
            for _ in range(L // 3):
                ellipse(d, x - 1 + r.randint(-1, 1), y, 3, 3, LEAF_C[r.randint(0, 1)])
                y += 3
    return mask


INK_ROCK = hexc('2a2230')
ROCK_RAMP = [hexc('4a4034'), hexc('6a5c48'), hexc('8a7a5e'), hexc('a8977a'), hexc('c6b694')]   # dark to light
MOSS_C = [hexc('5a8a3c'), hexc('76a84a')]
LEAF_C = [hexc('3f8a3c'), hexc('5ab84c')]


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
    """A plank bridge over open sky, assembled from the kit: deck tiles (planks with sky showing between them), a
    mooring post at each corner and two hand ropes with hangers down to the deck. cells: the walkable bridge cells."""
    import chapter2_kit as kit
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    xs = [c[0] for c in cells]
    ys = [c[1] for c in cells]
    x0, x1 = min(xs) * T, (max(xs) + 1) * T
    y0, y1 = min(ys) * T, (max(ys) + 1) * T
    post = kit.prop('mooring_post')
    rope, rope_d = hexc('d8c08a'), hexc('7a6238')
    if horizontal:
        dy0, dy1 = y0 + 8, y1 - 6                       # the deck, a little narrower than the two walking rows
        # shadow on the sky below the deck
        sh = new(img.width, img.height)
        ImageDraw.Draw(sh).rectangle([x0 - 4, dy1 + 2, x1 + 4, dy1 + 12], fill=(30, 50, 90, 70))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
        d = ImageDraw.Draw(img)
        deck = new(x1 - x0 + 16, dy1 - dy0)
        for k, xx in enumerate(range(0, deck.width, T)):
            t = kit.tile('deck_h_a' if k % 2 == 0 else 'deck_h_b')
            deck.alpha_composite(t.crop((0, 0, T, deck.height)), (xx, 0))
        img.alpha_composite(deck, (x0 - 8, dy0))
        rect(d, x0 - 8, dy0 - 2, x1 - x0 + 16, 3, rope_d)       # the stringers along both edges
        rect(d, x0 - 8, dy1 - 1, x1 - x0 + 16, 3, rope_d)
        hline(d, x0 - 8, dy0 - 2, x1 - x0 + 16, rope)
        for (yy, layer) in ((dy0 - 14, d), (dy1 - 12, a)):       # back rope behind you, front rope in front
            n = (x1 - x0 + 16) // 4
            pts = [(x0 - 8 + i * 4, yy + math.sin(i / n * math.pi) * 6) for i in range(n + 1)]
            for (px, py) in pts[::4]:
                layer.line([(px, py), (px, py + 13)], fill=rope_d)
            layer.line(pts, fill=INK_ROCK, width=3)
            layer.line(pts, fill=rope, width=1)
        for (px, py, layer) in ((x0 - 14, dy0 - 26, img), (x1 + 2, dy0 - 26, img), (x0 - 14, dy1 - 24, above), (x1 + 2, dy1 - 24, above)):
            layer.alpha_composite(post, (px, py))
    else:
        dx0, dx1 = x0 + 8, x1 - 8
        sh = new(img.width, img.height)
        ImageDraw.Draw(sh).rectangle([dx0 + 6, y0, dx1 + 8, y1], fill=(30, 50, 90, 60))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
        d = ImageDraw.Draw(img)
        deck = new(dx1 - dx0, y1 - y0 + 16)
        for k, yy in enumerate(range(0, deck.height, T)):
            t = kit.tile('deck_v_a' if k % 2 == 0 else 'deck_v_b')
            deck.alpha_composite(t.crop((0, 0, deck.width, T)), (0, yy))
        img.alpha_composite(deck, (dx0, y0 - 8))
        rect(d, dx0 - 2, y0 - 8, 3, y1 - y0 + 16, rope_d)
        rect(d, dx1 - 1, y0 - 8, 3, y1 - y0 + 16, rope_d)
        for xx in (dx0 - 4, dx1 + 2):
            n = (y1 - y0 + 16) // 4
            pts = [(xx + math.sin(i / n * math.pi) * (2 if xx < dx0 else -2), y0 - 8 + i * 4 - 10) for i in range(n + 1)]
            for (px, py) in pts[::4]:
                d.line([(px, py), (px + (3 if xx < dx0 else -3), py + 10)], fill=rope_d)
            d.line(pts, fill=INK_ROCK, width=3)
            d.line(pts, fill=rope, width=1)
        for (px, py, layer) in ((dx0 - 12, y0 - 34, img), (dx1 - 4, y0 - 34, img), (dx0 - 12, y1 - 18, above), (dx1 - 4, y1 - 18, above)):
            layer.alpha_composite(post, (px, py))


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
