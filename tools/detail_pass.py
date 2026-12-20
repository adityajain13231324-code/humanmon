"""A shared "more detail" pass for outdoor maps that were drawn flat: Windline Ridge, Skystep Haven and the Skysteps.

Every function here only repaints pixels of colours it is told to touch (plain grass, plain path, plain cliff rock,
plain sky), so walls, edges, buildings and anything already drawn stay exactly as they were, and the walk grid never
changes. All randomness is seeded, so running a map maker twice gives the same picture.

    grass(img, bases, seed)          wind-blown blade tufts, lighter and darker dithered patches, clover, tiny flowers
    path(img, bases, grass_bases)    pebbles, grit, cracks and grass tufts creeping in from the edges
    rock(img, bases, seed)           cracks, moss and little ferns on cliff faces
    sky(img, bases, seed)            pixel-art cumulus clouds with lit tops and shaded bellies, and far-off birds
    cumulus(d, x, y, w, seed)        one such cloud (also used by the ridge's mountain view)
"""
import math

import numpy as np
from PIL import Image, ImageDraw

from pixelart import hexc, mix, ellipse, rng

T = 32


def _mask(arr, cols):
    m = np.zeros(arr.shape[:2], bool)
    for c in cols:
        c = np.array(c[:3])
        m |= np.all(arr[:, :, :3] == c, axis=2) & (arr[:, :, 3] > 0)
    return m


def _apply(img, layer, mask):
    arr = np.array(img)
    lay = np.array(layer)
    m = mask & (lay[:, :, 3] > 0)
    arr[m] = lay[m]
    img.paste(Image.fromarray(arr, 'RGBA'))


def _near(mask, other, r):
    """Pixels of `mask` that have a pixel of `other` within r pixels (square)."""
    hit = np.zeros_like(mask)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            hit |= np.roll(np.roll(other, dy, 0), dx, 1)
    return mask & hit


# ================================================================== grass

def grass(img, bases, seed='g', dark=None, light=None, hi=None, density=1.0, lean=1, region=None):
    """Breaks up flat grass. `bases` are the exact grass colours that may be painted over."""
    base = bases[0]
    dark = dark or mix(base, hexc('2f6a2c'), 0.42)
    mid_d = mix(base, dark, 0.5)
    light = light or mix(base, hexc('d8f8a8'), 0.38)
    hi = hi or mix(base, hexc('f4ffd8'), 0.62)
    arr = np.array(img)
    m = _mask(arr, bases)
    if region is not None:
        m &= region
    if not m.any():
        return
    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    H, W = m.shape
    step = 14
    for by in range(0, H, step):
        for bx in range(0, W, step):
            if not m[min(H - 1, by + step // 2), min(W - 1, bx + step // 2)]:
                continue
            r = rng('dgrass', seed, bx, by)
            roll = r.random() / density
            x, y = bx + r.randint(0, step - 3), by + r.randint(3, step)
            if roll < 0.34:                                    # a tuft of blades leaning with the wind
                n = r.randint(3, 5)
                for k in range(n):
                    bxk = x + k * 2 - n
                    h = r.randint(3, 6) - abs(k - n // 2)
                    h = max(2, h)
                    for j in range(h):
                        px = bxk + (lean * j) // 3
                        d.point((px, y - j), fill=dark if j < h - 1 else mid_d)
                    d.point((bxk + (lean * (h - 1)) // 3 + lean, y - h), fill=light)
                d.point((x - 1, y + 1), fill=mid_d)
                d.point((x + 1, y + 1), fill=mid_d)
            elif roll < 0.44:                                  # a soft lighter patch, dithered at the rim
                w, h = r.randint(10, 20), r.randint(5, 9)
                for yy in range(h):
                    for xx in range(w):
                        e = ((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2
                        if e < 0.55 or (e < 1.0 and (xx + yy) % 2 == 0):
                            d.point((x + xx - w // 2, y + yy - h // 2), fill=light)
            elif roll < 0.52:                                  # a darker patch
                w, h = r.randint(8, 16), r.randint(4, 7)
                for yy in range(h):
                    for xx in range(w):
                        e = ((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2
                        if e < 0.5 or (e < 1.0 and (xx + yy) % 2 == 1):
                            d.point((x + xx - w // 2, y + yy - h // 2), fill=mid_d)
            elif roll < 0.60:                                  # clover
                for ox, oy in ((0, 0), (2, 0), (1, -1), (1, 1)):
                    d.point((x + ox, y + oy), fill=light)
                d.point((x + 1, y), fill=hi)
                d.point((x + 1, y + 2), fill=dark)
            elif roll < 0.64:                                  # a tiny flower with a stem
                col = [hexc('fff6e0'), hexc('f8e070'), hexc('f4a0b8'), hexc('b8c8f8'), hexc('f8b070')][r.randint(0, 4)]
                d.point((x, y + 1), fill=dark)
                d.point((x, y + 2), fill=dark)
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    d.point((x + ox, y + oy), fill=col)
                d.point((x, y), fill=hexc('f8d040') if col != hexc('f8e070') else hexc('e88a30'))
            elif roll < 0.82:                                  # grit: a couple of light and dark specks
                d.point((x, y), fill=light)
                d.point((x + 2, y + 1), fill=mid_d)
                if r.random() < 0.5:
                    d.point((x + 4, y - 1), fill=hi)
    _apply(img, layer, m)


# ================================================================== paths

def path(img, bases, grass_bases=(), seed='p', region=None):
    """Packed-earth paths: pebbles, grit, a few hairline cracks, and grass creeping in at the edges."""
    base = bases[0]
    dark = mix(base, hexc('6a4426'), 0.45)
    mid_d = mix(base, hexc('8a5e34'), 0.25)
    light = mix(base, hexc('fff4dc'), 0.45)
    stone, stone_d, stone_l = hexc('a49c8c'), hexc('6e6658'), hexc('d8d2c4')
    arr = np.array(img)
    m = _mask(arr, bases)
    if region is not None:
        m &= region
    if not m.any():
        return
    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    H, W = m.shape
    step = 10
    for by in range(0, H, step):
        for bx in range(0, W, step):
            if not m[min(H - 1, by + step // 2), min(W - 1, bx + step // 2)]:
                continue
            r = rng('dpath', seed, bx, by)
            roll = r.random()
            x, y = bx + r.randint(1, step - 3), by + r.randint(1, step - 3)
            if roll < 0.10:                                    # a pebble with its shadow and a glint
                w = r.randint(2, 4)
                for xx in range(w):
                    d.point((x + xx, y + 1), fill=stone_d)
                    d.point((x + xx, y), fill=stone)
                d.point((x, y), fill=stone_l)
                if w > 2:
                    d.point((x + 1, y - 1), fill=stone)
            elif roll < 0.13:                                  # a cluster of three tiny stones
                for ox, oy in ((0, 0), (3, 1), (1, 3)):
                    d.point((x + ox, y + oy), fill=stone)
                    d.point((x + ox, y + oy + 1), fill=stone_d)
            elif roll < 0.48:                                  # grit
                d.point((x, y), fill=mid_d)
                if r.random() < 0.5:
                    d.point((x + 3, y + 2), fill=light)
            elif roll < 0.51:                                  # a hairline crack
                px, py = x, y
                for _ in range(r.randint(3, 6)):
                    d.point((px, py), fill=dark)
                    px += r.choice((1, 1, 0))
                    py += r.choice((0, 1))
    # grass tufts creeping onto the path from its edges
    if grass_bases:
        g = _mask(arr, grass_bases)
        gbase = grass_bases[0]
        gd, gl = mix(gbase, hexc('2f6a2c'), 0.45), mix(gbase, hexc('d8f8a8'), 0.3)
        edge = _near(m, g, 3)
        ys, xs = np.nonzero(edge)
        r = rng('dpathedge', seed)
        for i in range(0, len(ys), 23):
            if r.random() > 0.45:
                continue
            y, x = int(ys[i]), int(xs[i])
            for k in range(r.randint(2, 3)):
                hgt = r.randint(2, 4)
                for j in range(hgt):
                    d.point((x + k * 2 - 2 + j // 3, y - j), fill=gd if j < hgt - 1 else gbase)
                d.point((x + k * 2 - 2 + (hgt - 1) // 3, y - hgt), fill=gl)
    _apply(img, layer, m)


# ================================================================== rock

def rock(img, bases, seed='r', region=None, moss=True):
    """Cliff faces: hairline cracks, moss clumps and little ferns."""
    arr = np.array(img)
    m = _mask(arr, bases)
    if region is not None:
        m &= region
    if not m.any():
        return
    crack = hexc('4e4234')
    crack_l = hexc('cbbd9c')
    moss_c = [hexc('5a8a3c'), hexc('76a84a'), hexc('94c45c')]
    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    H, W = m.shape
    step = 12
    for by in range(0, H, step):
        for bx in range(0, W, step):
            if not m[min(H - 1, by + step // 2), min(W - 1, bx + step // 2)]:
                continue
            r = rng('drock', seed, bx, by)
            roll = r.random()
            x, y = bx + r.randint(0, step - 2), by + r.randint(0, step - 2)
            if roll < 0.20:                                    # a crack with a lit lower lip
                px, py = x, y
                for _ in range(r.randint(3, 7)):
                    d.point((px, py), fill=crack)
                    d.point((px + 1, py + 1), fill=crack_l)
                    px += r.choice((-1, 0, 1))
                    py += 1
            elif roll < 0.32 and moss:                         # a moss clump
                w = r.randint(3, 6)
                for xx in range(w):
                    hh = r.randint(1, 2)
                    for yy in range(hh):
                        d.point((x + xx, y + yy), fill=moss_c[0])
                    d.point((x + xx, y - 1), fill=moss_c[1] if xx % 2 else moss_c[2])
            elif roll < 0.36 and moss:                         # a fern
                d.point((x + 2, y), fill=moss_c[1])
                for k in range(3):
                    d.point((x + k, y + 1 + k // 2), fill=moss_c[0])
                    d.point((x + 4 - k, y + 1 + k // 2), fill=moss_c[0])
                d.point((x + 2, y + 1), fill=moss_c[2])
            elif roll < 0.50:                                  # a speck of grit
                d.point((x, y), fill=crack_l if r.random() < 0.5 else crack)
    _apply(img, layer, m)


# ================================================================== sky

CLOUD = hexc('fbfdfe')
CLOUD_M = hexc('e6eef4')
CLOUD_D = hexc('c8d8e6')
CLOUD_INK = hexc('a8bed2')


def cumulus(d, x, y, w, seed=0, alpha=255):
    """A pixel-art cumulus cloud whose base sits on y: bumpy lit top, flat shaded belly, soft blue outline."""
    r = rng('cum', seed, x, y)
    blobs = []
    n = max(3, w // 18)
    for k in range(n):
        t = (k + 0.5) / n
        rad = int((0.5 - abs(t - 0.5)) * w * 0.55 + r.randint(6, 11))
        cx = x + int(t * w) + r.randint(-3, 3)
        blobs.append((cx, y - rad // 2 - r.randint(0, 4), rad))
    a = lambda c: c[:3] + (alpha,)
    for cx, cy, rad in blobs:                                  # outline first
        d.ellipse([cx - rad - 1, cy - rad - 1, cx + rad + 1, min(y + 1, cy + rad + 1)], fill=a(CLOUD_INK))
    d.rectangle([x - 2, y - 6, x + w + 2, y + 1], fill=a(CLOUD_INK))
    for cx, cy, rad in blobs:
        d.ellipse([cx - rad, cy - rad, cx + rad, min(y, cy + rad)], fill=a(CLOUD_D))
    d.rectangle([x - 1, y - 6, x + w + 1, y], fill=a(CLOUD_D))
    for cx, cy, rad in blobs:                                  # lit upper body
        d.ellipse([cx - rad + 1, cy - rad, cx + rad - 1, min(y - 4, cy + rad - 5)], fill=a(CLOUD_M))
        d.ellipse([cx - rad + 2, cy - rad + 1, cx + rad - 4, min(y - 6, cy + rad - 8)], fill=a(CLOUD))
    for cx, cy, rad in blobs:                                  # a glint on each bump
        d.line([(cx - rad // 2, cy - rad + 3), (cx - rad // 4, cy - rad + 2)], fill=a(hexc('ffffff')))
    for xx in range(x, x + w, 2):                              # dithered belly line
        d.point((xx, y - 3), fill=a(CLOUD_M))


def birds(d, x, y, n=3, seed=0, col=None):
    col = col or hexc('3e4e66')
    r = rng('birds', seed, x, y)
    for k in range(n):
        bx, by = x + k * r.randint(7, 12), y + r.randint(-5, 5)
        flap = r.random() < 0.5
        d.point((bx, by), fill=col)
        d.point((bx - 1, by - (1 if flap else 0)), fill=col)
        d.point((bx - 2, by - (1 if flap else 0) - (0 if flap else 1)), fill=col)
        d.point((bx + 1, by - (1 if flap else 0)), fill=col)
        d.point((bx + 2, by - (1 if flap else 0) - (0 if flap else 1)), fill=col)


def sky(img, bases, seed='s', clouds=6, flocks=2, region=None, ymax=None):
    """Adds clouds and birds onto plain sky pixels only (pixels whose colour is close to one of `bases`)."""
    arr = np.array(img)
    m = np.zeros(arr.shape[:2], bool)
    for c in bases:
        diff = np.abs(arr[:, :, :3].astype(int) - np.array(c[:3])).sum(axis=2)
        m |= diff < 22
    if region is not None:
        m &= region
    if not m.any():
        return
    H, W = m.shape
    ymax = ymax or H
    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    r = rng('dsky', seed)
    placed = 0
    for _ in range(clouds * 12):
        if placed >= clouds:
            break
        w = r.randint(50, 120)
        x, y = r.randint(-20, W - 40), r.randint(30, max(31, ymax - 10))
        x0, x1, y0 = max(0, x), min(W - 1, x + w), max(0, y - 30)
        if m[y0:y + 1, x0:x1 + 1].mean() < 0.97:              # only in open sky
            continue
        cumulus(d, x, y, w, seed=(seed, placed))
        placed += 1
    for k in range(flocks):
        for _ in range(30):
            x, y = r.randint(20, W - 60), r.randint(16, max(17, ymax - 20))
            if m[max(0, y - 8):y + 8, x:x + 40].mean() > 0.99:
                birds(d, x, y, n=r.randint(2, 4), seed=(seed, k))
                break
    _apply(img, layer, m)
