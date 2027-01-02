"""Windline Ridge redrawn as crisp pixel art, in the same style as Route 1, the fork and Kogane.

Laid out from the ridge's walk grid in data/maps/windline_ridge.json: the switchback trail is exactly the walkable
cells, so nothing about walking changes. Around it: terraced grassy slopes (a stone face wherever the slope rises above
the trail), a railed overlook with a misty mountain view at the top left, and the unfinished ropeway station (timber
frame, pylon, cable car, a closed barrier) at the top right.

    python tools/make_windline_art.py

Writes:
  assets/overworld/route1_destinations/windline_ridge_ground.png
  assets/overworld/route1_destinations/windline_ridge_above.png
  tools/preview/windline_full.png (+ _1x)
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
import make_kogane_art as kg
import detail_pass as dp
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, shade_rect

ROOT = r1.ROOT
MAP = os.path.join(ROOT, 'data', 'maps', 'windline_ridge.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
T = 32
P = mt.P

STATION = (range(19, 27), range(3, 10))         # the ropeway station site (blocked cells)
PYLON = (12, 1)                                  # a lattice pylon out over the drop
BARRIER = (18, 9)                                # "ropeway closed" sign cell: a striped barricade
OVERLOOK_SIGN = (7, 2)
CABLE_SIGN = (29, 9)                             # the Cable Trail signpost by the east gate
SWITCHBACK_SIGN = (10, 13)
WINDSOCK = (19, 5)
CAIRN = (9, 4)                                   # on the summit meadow's blocked bits (no walking changes)
HOKORA = (12, 4)
PINWHEELS = [(5, 6)]
CAMPFIRE = (12, 8)                               # the game draws a flickering fire here (route_life)


def is_vista(x, y):
    return y <= 2 or (x <= 4 and y <= 14)


def build(m):
    W, H = m['width'], m['height']
    blocked, terrain = m['blocked'], m['terrain']
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    walk = {(x, y) for y in range(H) for x in range(W) if blocked[y][x] == '.'}
    for y in range(H):
        for x in range(W):
            if (x, y) in walk:
                top = y <= 10 and x <= 17                      # the summit meadow keeps grass between its paths
                t.t[y][x] = '=' if (not top or terrain[y][x] == '=') else '.'
            else:
                t.t[y][x] = '.'
    kind = {}
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if c in walk:
                continue
            if c in (OVERLOOK_SIGN, SWITCHBACK_SIGN, CABLE_SIGN):
                kind[c] = 'sign'
            elif c == BARRIER:
                kind[c] = 'barrier'
            elif is_vista(x, y):
                kind[c] = 'vista'
            elif x in STATION[0] and y in STATION[1]:
                kind[c] = 'station'
            elif 7 <= x <= 17 and 4 <= y <= 10:
                kind[c] = 'island'                 # blocked bits inside the summit meadow: a tree, rocks, a bush
            else:
                kind[c] = 'slope'
    for y in range(H):
        for x in range(W):
            if (x, y) in walk and y <= 10 and t.t[y][x] == '.' and rng('wflower', x, y).random() < 0.2:
                t.t[y][x] = '*'
    return t, kind, walk


def place(t, kind, walk, W, H):
    used = set()
    near = lambda c, r: any((c[0] + dx, c[1] + dy) in walk for dx in range(-r, r + 1) for dy in range(-r, r + 1))
    slope = {c for c, k in kind.items() if k == 'slope'}
    face = {c for c in slope if (c[0], c[1] + 1) not in slope}
    for c in (OVERLOOK_SIGN, SWITCHBACK_SIGN, CABLE_SIGN):
        t.obj('sign', *c)
        used.add(c)
    island = {c for c, k in kind.items() if k == 'island'}
    if {(10, 6), (11, 6), (10, 7), (11, 7)} <= island:
        t.objs.append(dict(kind='tree', x=10, y=6, w=2, h=2, blocks=True, variant='round'))
        used.update({(10, 6), (11, 6), (10, 7), (11, 7)})
    used.add(CAMPFIRE)
    for kind_, c in (('cairn', CAIRN), ('hokora', HOKORA)):     # a climbers' cairn and a travellers' shrine
        if c in island:
            t.objs.append(dict(kind=kind_, x=c[0], y=c[1], w=1, h=1, blocks=True))
            used.add(c)
    for i, c in enumerate(PINWHEELS):
        if kind.get(c) == 'slope' and c not in walk:
            t.objs.append(dict(kind='pinwheel', x=c[0], y=c[1], w=1, h=1, blocks=True, seed=i))
            used.add(c)
    for c in sorted(island - used):
        t.obj('rock' if rng('wisl', *c).random() < 0.5 else 'bush', *c)
        used.add(c)
    # trees and pines further from the trail; rocks and bushes along it (never on a stone face)
    cand = {c for c in slope - face if not near(c, 1)}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside = [c for c in cells if 0 <= c[0] < W and 0 <= c[1] < H]
            if len(inside) < 4 and not (y + 1 >= H or x < 0 or x + 1 >= W):
                continue
            if len(inside) < 2 or not all(c in cand and c not in used for c in inside):
                continue
            if rng('wtree', x, y).random() < 0.55:
                t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                                   variant='round' if rng('wtv', x, y).random() < 0.5 else 'pine'))
                used.update(inside)
    for c in sorted(slope - face - used):
        r = rng('wsmall', *c).random()
        if near(c, 1):
            if r < 0.14:
                t.obj('rock', *c)
            elif r < 0.24:
                t.obj('bush', *c)
        elif r < 0.5:
            t.objs.append(dict(kind='small_pine', x=c[0], y=c[1], w=1, h=1, blocks=True))


# ================================================================== drawing

def vista_mask(kind):
    W, H = mt.W, mt.H
    vm = np.zeros((H, W), bool)
    for c, k in kind.items():
        if k == 'vista':
            vm[c[1], c[0]] = True
    return mt.to_px(vm, 4)


def _range(seed, y0, amp, PW, step=(40, 90), dip=(30, 70)):
    """A mountain range's ridge line: alternating peaks and saddles, left to right."""
    r = rng('peak', seed)
    pts, x = [], -40
    while x < PW + 60:
        pts.append((x, y0 - r.randint(amp // 3, amp)))
        x += r.randint(*step)
        pts.append((x, y0 + r.randint(0, 22)))
        x += r.randint(*dip)
    return pts


def _mountains(d, pts, bottom, base, shadow, light, snow=None, snow_s=None, snow_depth=0.32, seed=0):
    """Fills a range, then shades every peak: the right flank in shadow, a lit edge down the left ridge, rock
    streaks, and a jagged snow cap that is bluer on its shadow side."""
    d.polygon([(pts[0][0], bottom)] + pts + [(pts[-1][0], bottom)], fill=base)
    r = rng('mshade', seed)
    for i in range(0, len(pts) - 1, 2):
        (px, py) = pts[i]
        lx, ly = pts[i - 1] if i > 0 else (px - 60, py + 40)
        rx, ry = pts[i + 1]
        foot = max(ly, ry) + 46
        # shadow flank: the right half of the peak, from its tip down to the saddle and the foot below the tip
        d.polygon([(px, py), (rx, ry), (rx - (rx - px) // 4, foot), (px + (rx - px) // 6, foot), (px + 1, py + 6)],
                  fill=shadow)
        # a lit edge down the left ridge
        for k in range(0, 18, 2):
            t = k / 18
            d.point((int(px + (lx - px) * t * 0.5), int(py + (ly - py) * t * 0.5)), fill=light)
        # rock streaks
        for _ in range(3):
            sx = px + r.randint(-10, 8)
            sy = py + r.randint(8, 22)
            d.line([(sx, sy), (sx - r.randint(2, 6), sy + r.randint(6, 14))], fill=shadow if sx < px else base)
        if snow:
            h = (min(ly, ry) - py) * snow_depth + r.randint(4, 10)
            sl = (px + (lx - px) * h / max(1, ly - py), py + h)
            sr = (px + (rx - px) * h / max(1, ry - py), py + h)
            teeth = [sl]
            n = 5
            for k in range(1, n):
                tx = sl[0] + (sr[0] - sl[0]) * k / n
                teeth.append((tx, py + h + (r.randint(3, 9) if k % 2 else -r.randint(0, 4))))
            teeth.append(sr)
            d.polygon([(px, py)] + teeth, fill=snow)
            d.polygon([(px, py)] + [t for t in teeth if t[0] >= px] + [(px + 1, py + h)], fill=snow_s)
            d.point((px, py), fill=hexc('ffffff'))


def _pines(d, pts, seed, dark, mid):
    """A fringe of tiny pine silhouettes along a near ridge line."""
    r = rng('vpine', seed)
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        steps = max(1, int(abs(bx - ax) // 5))
        for k in range(steps):
            t = k / steps
            x = int(ax + (bx - ax) * t) + r.randint(-1, 1)
            y = int(ay + (by - ay) * t) + 2
            h = r.randint(7, 13)
            d.polygon([(x - h // 3, y), (x, y - h), (x + h // 3, y)], fill=dark)
            d.line([(x, y - h + 2), (x - h // 4, y - 1)], fill=mid)


def _haze(img, y0, y1, rgb, a0, a1):
    """A band of mist that thickens downwards, dithered so it stays crisp pixel art."""
    layer = new(img.width, img.height)
    d = ImageDraw.Draw(layer)
    for yy in range(y0, y1):
        f = (yy - y0) / max(1, y1 - y0)
        a = int(a0 + (a1 - a0) * f)
        for xx in range((yy % 2), img.width, 2):
            d.point((xx, yy), fill=rgb + (a,))
        if f > 0.5:
            for xx in range(1 - (yy % 2), img.width, 2):
                d.point((xx, yy), fill=rgb + (a // 2,))
    img.alpha_composite(layer)


def paint_vista(img, kind):
    """Beyond the overlook rail: a deep sky with drifting cumulus and birds, three layers of mountains (snow caps
    lit from the left, shadowed flanks), a pine-fringed near ridge, and a sea of cloud far below the drop."""
    W, H = mt.W, mt.H
    PW = W * T
    mask = vista_mask(kind)
    sky = new(W * T, H * T)
    d = ImageDraw.Draw(sky)
    top, midc, bot = hexc('6fb6e6'), hexc('9ccfee'), hexc('e6f0f2')
    for yy in range(0, H * T, 2):                       # a smooth gradient, dithered between bands
        f = yy / (15 * T)
        c = mix(top, midc, min(1.0, f / 0.3)) if f < 0.3 else mix(midc, bot, min(1.0, (f - 0.3) / 0.6))
        rect(d, 0, yy, PW, 2, c)
    for k in range(5, -1, -1):                          # a soft glow round the sun, top left
        glow = new(W * T, H * T)
        ellipse(ImageDraw.Draw(glow), 63 - 16 - k * 12, 17 - 16 - k * 10, 32 + k * 24, 32 + k * 20, (255, 252, 228, 34))
        sky.alpha_composite(glow)
    ellipse(d, 52, 6, 22, 22, (255, 250, 220, 255))
    ellipse(d, 55, 9, 16, 16, (255, 255, 246, 255))
    for (cx, cy, cw, s) in ((120, 44, 90, 1), (360, 30, 70, 2), (610, 50, 110, 3), (860, 26, 80, 4),
                            (6, 150, 80, 5), (40, 212, 60, 6)):
        dp.cumulus(d, cx, cy, cw, seed=('wv', s))
    dp.birds(d, 250, 22, n=3, seed=1, col=hexc('4a5e7a'))
    dp.birds(d, 70, 120, n=2, seed=2, col=hexc('4a5e7a'))
    dp.birds(d, 700, 16, n=4, seed=3, col=hexc('4a5e7a'))
    # far range: pale, snowy, its peaks rising above the ridge's whole top edge
    far = _range(1, 92, 56, PW)
    _mountains(d, far, H * T, hexc('b4c6dc'), hexc('98aec8'), hexc('d4e0ee'), hexc('f4f8fc'), hexc('d6e2f0'), seed=1)
    _haze(sky, 100, 136, (236, 244, 250), 40, 150)      # haze sitting in the far valleys
    mid_ = _range(2, 176, 64, PW, step=(50, 100))
    _mountains(d, mid_, H * T, hexc('8aa2c0'), hexc('6e88aa'), hexc('aec2da'), hexc('eef4f8'), hexc('c8d6e8'),
               snow_depth=0.26, seed=2)
    _haze(sky, 190, 240, (232, 242, 248), 30, 170)
    near = _range(3, 262, 44, PW, step=(36, 70), dip=(26, 50))
    d.polygon([(near[0][0], H * T)] + near + [(near[-1][0], H * T)], fill=hexc('56708c'))
    _mountains(d, near, H * T, hexc('56708c'), hexc('465e78'), hexc('7088a4'), seed=3)
    _pines(d, near, 3, hexc('3c5468'), hexc('5c7890'))
    # the sea of cloud far below the drop
    rect(d, 0, 300, PW, H * T, hexc('dbe6f0'))
    for row in range(7):
        y = 296 + row * 30
        for k in range(-30 + (row % 2) * 20, PW + 60, 40):
            rr = rng('vsea', row, k)
            dp.cumulus(d, k + rr.randint(-8, 8), y + rr.randint(-5, 5), rr.randint(34, 52), seed=('vs', row, k))
    arr = np.array(img)
    sa = np.array(sky)
    arr[mask] = sa[mask]
    img.paste(Image.fromarray(arr, 'RGBA'))
    # a rocky lip where the land drops away into the view
    d = ImageDraw.Draw(img)
    rock, rock_d, rock_l = hexc('9a8a6c'), hexc('5c4e3c'), hexc('bcac8a')
    for (x, y), k in kind.items():
        if k != 'vista':
            continue
        x0, y0 = x * T, y * T
        if not is_vista(x, y + 1) and y + 1 < mt.H:              # rough rock where the land drops into the view
            for kk in range(-4, T, 7):
                r = rng('lip', x, y, kk)
                w, h = r.randint(9, 13), r.randint(8, 16)
                ellipse(d, x0 + kk, y0 + T - h + 2, w, h + 4, rock_d)
                ellipse(d, x0 + kk, y0 + T - h, w, h + 2, rock)
                ellipse(d, x0 + kk + 2, y0 + T - h + 1, w // 2, 3, rock_l)
        if not is_vista(x + 1, y) and x + 1 < mt.W:
            for kk in range(-4, T, 7):
                r = rng('lipx', x, y, kk)
                w, h = r.randint(8, 15), r.randint(9, 13)
                ellipse(d, x0 + T - w + 2, y0 + kk, w + 4, h, rock_d)
                ellipse(d, x0 + T - w, y0 + kk, w + 2, h, rock)
                vline(d, x0 + T - w + 2, y0 + kk + 2, h // 2, rock_l)


def paint_rails(img, kind, walk):
    """A wooden rail along every edge where the trail meets the drop."""
    d = ImageDraw.Draw(img)
    wood, wood_d = hexc('b07a48'), hexc('6e4626')
    for (x, y) in walk:
        x0, y0 = x * T, y * T
        if kind.get((x, y - 1)) in ('vista', 'sign') and is_vista(x, y - 1):
            for py in (y0 - 6, y0 + 1):
                hline(d, x0, py, T, wood)
                hline(d, x0, py + 1, T, wood_d)
            for px in (x0 + 2, x0 + 18):
                rect(d, px, y0 - 12, 4, 16, wood)
                vline(d, px + 3, y0 - 12, 16, wood_d)
        if kind.get((x - 1, y)) == 'vista':
            for px in (x0 - 3, x0 + 2):
                vline(d, px, y0, T, wood)
                vline(d, px + 1, y0, T, wood_d)
            for py in (y0 + 4, y0 + 20):
                rect(d, x0 - 4, py - 8, 4, 14, wood)
                vline(d, x0 - 1, py - 8, 14, wood_d)


def paint_station(img, above):
    """The ropeway station, half built: a plank deck, timber frame, lumber, cable spools and a wind sock."""
    d = ImageDraw.Draw(img)
    plank, plank_d, plank_l = P['plank'], P['plank_d'], P['plank_l']
    wood, wood_d, wood_l = hexc('c07840'), hexc('7a4422'), hexc('e09a5a')
    x0, x1 = 20 * T, 27 * T
    y0, y1 = 5 * T, 10 * T - 8
    shade_rect(d, x0 - 4, y0, x1 - x0 + 8, y1 - y0 + 8, (20, 50, 30, 60))
    rect(d, x0, y0, x1 - x0, y1 - y0, plank)
    for yy in range(y0, y1, 8):
        hline(d, x0, yy, x1 - x0, plank_d)
        hline(d, x0, yy + 1, x1 - x0, plank_l)
    rect(d, x0, y1 - 4, x1 - x0, 4, plank_d)
    # timber frame: posts, beams and braces (drawn on the "above" layer above the deck so people pass under)
    a = ImageDraw.Draw(above)
    fx0, fx1, ftop, fbot = x0 + 16, x1 - 16, 2 * T, y1 - 12
    for px in range(fx0, fx1 + 1, 48):
        rect(d, px - 3, ftop, 7, fbot - ftop, wood)
        vline(d, px + 3, ftop, fbot - ftop, wood_d)
        vline(d, px - 3, ftop, fbot - ftop, wood_l)
    for by in (ftop, ftop + 44, ftop + 88):
        rect(a, fx0 - 6, by, fx1 - fx0 + 12, 6, wood)
        hline(a, fx0 - 6, by + 5, fx1 - fx0 + 12, wood_d)
        hline(a, fx0 - 6, by, fx1 - fx0 + 12, wood_l)
    for px in range(fx0, fx1, 48):
        d.line([(px, ftop + 50), (px + 48, ftop + 88)], fill=wood_d, width=3)
        d.line([(px, ftop + 50), (px + 48, ftop + 88)], fill=wood, width=1)
    # the half-built roof: a few rafters and a first row of blue tiles
    for px in range(fx0 - 6, fx1 + 8, 16):
        rect(a, px, ftop - 18, 4, 18, wood_d)
    rect(a, fx0 - 10, ftop - 22, 70, 8, hexc('4a62b0'))
    hline(a, fx0 - 10, ftop - 22, 70, hexc('7a92d8'))
    # the drive wheel the cable runs round
    cx, cy = (fx0 + fx1) // 2, ftop + 70
    d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], outline=hexc('3c3c44'), width=4)
    for ang in range(0, 360, 60):
        t = math.radians(ang)
        d.line([(cx, cy), (cx + math.cos(t) * 16, cy + math.sin(t) * 16)], fill=hexc('5c5c66'), width=2)
    ellipse(d, cx - 4, cy - 4, 8, 8, hexc('8a8a96'))
    # lumber stacks and cable spools on the deck's edge
    for (lx, ly) in ((x0 + 8, y1 - 30), (x1 - 52, y1 - 34)):
        for k in range(3):
            rect(d, lx, ly + k * 7, 40, 6, wood if k % 2 else wood_l)
            rect(d, lx, ly + k * 7 + 5, 40, 1, wood_d)
            ellipse(d, lx + 36, ly + k * 7, 6, 6, wood_l)
    for (sx, sy) in ((x0 + 64, y1 - 26), (x1 - 92, y1 - 22)):
        ellipse(d, sx, sy, 20, 20, hexc('8a5a32'))
        ellipse(d, sx + 4, sy + 4, 12, 12, hexc('3c3c44'))
        ellipse(d, sx + 7, sy + 7, 6, 6, hexc('8a5a32'))


def paint_ropeway(above):
    """The cable leaves the station's drive wheel and climbs north-east over the forest toward the Cable Trail
    and its three towers (off the map), with the red cable car parked at the station."""
    a = ImageDraw.Draw(above)
    steel, steel_d, steel_l = hexc('5c6270'), hexc('3a3e48'), hexc('8a92a2')
    sx, sy = 25 * T + 4, 2 * T + 2                 # where the cable leaves the station frame
    ex, ey = mt.W * T + 8, -26                     # and runs off the top-right corner
    for off in (-5, 5):
        pts = []
        for k in range(21):
            t = k / 20
            x = sx + (ex - sx) * t
            y = sy + (ey - sy) * t + math.sin(t * math.pi) * 10    # a little sag
            pts.append((x, y + off))
        a.line(pts, fill=steel_d, width=2)
        a.line([(x, y - 1) for x, y in pts], fill=steel_l, width=1)
    # the cable car, docked under the frame
    cx, cy = 22 * T + 8, 2 * T + 30
    a.line([(cx, cy - 14), (cx, cy)], fill=steel_d, width=2)
    rect(a, cx - 6, cy - 16, 12, 4, steel)
    a.rounded_rectangle([cx - 17, cy, cx + 17, cy + 24], radius=4, fill=hexc('c84a3a'), outline=hexc('5a1e18'))
    rect(a, cx - 13, cy + 4, 26, 9, hexc('cfe6f4'))
    vline(a, cx, cy + 4, 9, hexc('5a1e18'))
    hline(a, cx - 13, cy + 5, 26, hexc('eaf6fc'))
    rect(a, cx - 17, cy + 18, 34, 3, hexc('8a2a20'))
    hline(a, cx - 15, cy + 2, 30, hexc('e27060'))


def obj_cairn():
    """A stacked-stone cairn left by climbers, lightly mossed."""
    img = new(T, T + 14)
    d = ImageDraw.Draw(img)
    stones = [(4, 34, 24, 10), (7, 26, 18, 9), (10, 19, 13, 8), (12, 12, 9, 7), (14, 6, 6, 6)]
    for i, (x, y, w, h) in enumerate(stones):
        c = [hexc('9a968a'), hexc('a8a294'), hexc('8e8a7e'), hexc('b0aa9c'), hexc('9c988c')][i]
        ellipse(d, x, y + 1, w, h, hexc('5c584e'))
        ellipse(d, x, y, w, h - 1, c)
        hline(d, x + 2, y + 1, w // 2, shade(c, 1.25))
    for (x, y) in ((6, 38), (8, 37), (22, 38), (9, 29)):
        d.point((x, y), fill=hexc('76a84a'))
        d.point((x + 1, y), fill=hexc('5a8a3c'))
    return outline(img)


def obj_hokora():
    """A tiny roadside shrine for travellers: a stone plinth, a little wooden house with a dark tiled roof, a
    paper streamer and an offering cup."""
    img = new(T + 6, T + 22)
    d = ImageDraw.Draw(img)
    stone, stone_d, stone_l = hexc('a8a294'), hexc('6e6a5e'), hexc('cac4b4')
    rect(d, 4, 40, 30, 12, stone_d)
    rect(d, 4, 39, 30, 11, stone)
    hline(d, 5, 39, 28, stone_l)
    wood, wood_d = hexc('b86a3a'), hexc('6e3a1e')
    rect(d, 9, 22, 20, 18, wood)
    rect(d, 12, 26, 14, 12, hexc('3a2418'))
    rect(d, 14, 28, 10, 8, hexc('f4ecd8'))             # a paper charm inside
    vline(d, 19, 28, 8, hexc('c84a3a'))
    vline(d, 9, 22, 18, wood_d)
    vline(d, 28, 22, 18, wood_d)
    roof, roof_d, roof_l = hexc('3a4256'), hexc('242a38'), hexc('5e6a84')
    d.polygon([(2, 24), (19, 10), (36, 24), (33, 26), (5, 26)], fill=roof)
    d.line([(2, 24), (19, 10), (36, 24)], fill=roof_l)
    hline(d, 4, 26, 31, roof_d)
    for k in range(6, 33, 4):
        d.line([(k, 25), (19, 13)], fill=roof_d)
    rect(d, 17, 8, 5, 3, roof_d)
    # zigzag paper streamer hanging from the eave
    for k, (sx, sy) in enumerate(((8, 27), (30, 27))):
        for j in range(4):
            rect(d, sx - 1 + (j % 2) * 2, sy + j * 3, 3, 3, hexc('fbfbf4'))
    ellipse(d, 16, 41, 6, 4, hexc('d8d0bc'))           # offering cup
    d.point((18, 41), fill=hexc('6ab4f0'))
    return outline(img)


def obj_pinwheel(seed=0):
    """A paper pinwheel on a bamboo stick, turning in the ridge wind."""
    img = new(T, T + 16)
    d = ImageDraw.Draw(img)
    cols = [(hexc('e84a3a'), hexc('f2c84a')), (hexc('4a9ae8'), hexc('f6f2e8')), (hexc('f2c84a'), hexc('5ab85a'))][seed % 3]
    vline(d, 16, 14, 32, hexc('8aa84a'))
    vline(d, 17, 14, 32, hexc('5e7a30'))
    for k in (22, 30, 38):
        d.point((16, k), fill=hexc('d4e4a0'))
    cx, cy = 16, 12
    for i in range(4):
        a = math.radians(i * 90 + seed * 20)
        b = math.radians(i * 90 + 70 + seed * 20)
        c = cols[i % 2]
        d.polygon([(cx, cy), (cx + math.cos(a) * 10, cy + math.sin(a) * 10), (cx + math.cos(b) * 7, cy + math.sin(b) * 7)],
                  fill=c)
    ellipse(d, cx - 1, cy - 1, 3, 3, hexc('3a3a44'))
    return outline(img)


def paint_shide(img, kind, walk):
    """A rope of zigzag paper streamers tied along the overlook's top rail, flicking in the wind."""
    d = ImageDraw.Draw(img)
    rope, rope_d = hexc('e2cc94'), hexc('9a7a44')
    for (x, y) in sorted(walk):
        if not (kind.get((x, y - 1)) in ('vista', 'sign') and is_vista(x, y - 1)):
            continue
        x0, y0 = x * T, y * T - 7
        for k in range(T):
            sag = int(2 * math.sin(math.pi * k / T))
            d.point((x0 + k, y0 + sag), fill=rope)
            d.point((x0 + k, y0 + sag + 1), fill=rope_d)
        for k in (7, 23):
            sx, sy = x0 + k, y0 + 3
            r = rng('shide', x, y, k)
            lean = r.choice((0, 1))
            for j in range(4):
                rect(d, sx + (j % 2) * 2 + lean * j // 2, sy + j * 3, 3, 3, hexc('fbfbf4'))
                d.point((sx + (j % 2) * 2 + lean * j // 2, sy + j * 3 + 2), fill=hexc('d4d6cc'))


def paint_lip_grass(img, kind):
    """Grass tufts and hanging roots along the rocky lip where the land drops into the view."""
    d = ImageDraw.Draw(img)
    g, gd, gl = hexc('82d458'), hexc('46943c'), hexc('c4f29c')
    for (x, y), k in kind.items():
        if k != 'vista' or is_vista(x, y + 1) or y + 1 >= mt.H:
            continue
        x0, y0 = x * T, y * T
        r = rng('lipgrass', x, y)
        for kk in range(0, T, 5):
            if r.random() < 0.5:
                bx, by = x0 + kk + r.randint(0, 3), y0 + T - r.randint(10, 15)
                for j in range(r.randint(3, 5)):
                    d.point((bx + j // 2, by - j), fill=gd if j < 2 else g)
                d.point((bx + 2, by - 4), fill=gl)
            if r.random() < 0.18:                           # a root dangling down the rock
                bx = x0 + kk + r.randint(0, 4)
                for j in range(r.randint(3, 7)):
                    d.point((bx + (j // 3), y0 + T - 12 + j), fill=hexc('5a3e26'))


def obj_barrier():
    img = new(T + 8, T + 6)
    d = ImageDraw.Draw(img)
    for px in (3, T + 1):
        rect(d, px, 14, 4, 22, hexc('7a7a84'))
    for k in range(0, T + 8, 8):
        rect(d, k, 12, 4, 9, hexc('d83a32'))
        rect(d, k + 4, 12, 4, 9, hexc('f8f4ec'))
    hline(d, 0, 12, T + 8, hexc('fbfbf6'))
    return outline(img)


def obj_windsock():
    img = new(T + 16, T + 30)
    d = ImageDraw.Draw(img)
    vline(d, 6, 6, T + 22, hexc('8a8a96'))
    vline(d, 7, 6, T + 22, hexc('5c5c66'))
    for k in range(5):
        col = hexc('e84a3a') if k % 2 == 0 else hexc('f8f4ec')
        d.polygon([(8 + k * 7, 6 + k), (15 + k * 7, 7 + k), (15 + k * 7, 17 - k), (8 + k * 7, 18 - k)], fill=col)
    return outline(img)


def main():
    m = json.load(open(MAP, encoding='utf-8'))
    W, H = m['width'], m['height']
    t, kind, walk = build(m)
    place(t, kind, walk, W, H)
    ground = mt.draw_ground(t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    slope = {c for c, k in kind.items() if k in ('slope', 'station', 'barrier') or (k == 'sign' and c in (SWITCHBACK_SIGN, CABLE_SIGN))}
    fk.paint_cliffs(ground, slope, 'grass')
    paint_vista(ground, kind)
    paint_rails(ground, kind, walk)
    gd = ImageDraw.Draw(ground)                                 # a ring of stones and two logs under the fire
    fx, fy = CAMPFIRE[0] * T + 12, CAMPFIRE[1] * T + 22
    ellipse(gd, fx - 13, fy - 6, 26, 13, hexc('5c4a36'))
    for a in range(0, 360, 45):
        sx, sy = fx + math.cos(math.radians(a)) * 13, fy + math.sin(math.radians(a)) * 6
        ellipse(gd, int(sx) - 3, int(sy) - 2, 6, 5, hexc('8e9088'))
        gd.point((int(sx) - 1, int(sy) - 1), fill=hexc('c4c6bc'))
    gd.line([(fx - 8, fy + 2), (fx + 8, fy - 2)], fill=hexc('6e4626'), width=3)
    gd.line([(fx - 8, fy - 2), (fx + 8, fy + 2)], fill=hexc('8a5a32'), width=3)
    paint_lip_grass(ground, kind)
    land = ~vista_mask(kind)
    dp.grass(ground, [hexc('90d860')], seed='wl1', region=land)
    dp.grass(ground, [P['grass']], seed='wl2', region=land)
    dp.path(ground, [P['path_l']], grass_bases=[hexc('90d860'), P['grass']], seed='wl3', region=land)
    dp.path(ground, [P['path']], seed='wl4', region=land)
    dp.rock(ground, [hexc('9a8a6c')], seed='wl5', region=land)
    dp.rock(ground, [hexc('bcac8a')], seed='wl6', region=land)
    paint_shide(ground, kind, walk)
    above0 = new(W * T, H * T)
    paint_station(ground, above0)
    t.objs.append(dict(kind='barrier', x=BARRIER[0], y=BARRIER[1], w=1, h=1, blocks=True))
    t.objs.append(dict(kind='windsock', x=WINDSOCK[0], y=WINDSOCK[1], w=1, h=1, blocks=True))

    def render(tt, o):
        if o['kind'] == 'barrier':
            return obj_barrier()
        if o['kind'] == 'windsock':
            return obj_windsock()
        if o['kind'] == 'cairn':
            return obj_cairn()
        if o['kind'] == 'hokora':
            return obj_hokora()
        if o['kind'] == 'pinwheel':
            return obj_pinwheel(o.get('seed', 0))
        return r1.render(tt, o)
    kg.render = render
    kg.W, kg.H = W, H
    kg.ABOVE = ('tree', 'small_pine', 'sign', 'windsock', 'hokora', 'pinwheel')
    above = kg.draw_objects(ground, t)
    above0.alpha_composite(above)
    paint_ropeway(above0)
    ground.save(os.path.join(OUT, 'windline_ridge_ground.png'), optimize=True)
    above0.save(os.path.join(OUT, 'windline_ridge_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above0)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev.resize((prev.width // 2, prev.height // 2), Image.LANCZOS).save(os.path.join(ROOT, 'tools', 'preview', 'windline_full.png'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'windline_full_1x.png'))
    counts = {}
    for o in t.objs:
        counts[o['kind']] = counts.get(o['kind'], 0) + 1
    print('windline redrawn:', counts)


if __name__ == '__main__':
    main()
