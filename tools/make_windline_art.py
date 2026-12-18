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
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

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

def paint_vista(img, kind):
    """Beyond the overlook rail: sky, layers of distant blue mountains with snow, and drifting mist."""
    W, H = mt.W, mt.H
    vm = np.zeros((H, W), bool)
    for c, k in kind.items():
        if k == 'vista':
            vm[c[1], c[0]] = True
    mask = mt.to_px(vm, 4)
    sky = new(W * T, H * T)
    d = ImageDraw.Draw(sky)
    top, bot = hexc('9ccfee'), hexc('e6f0f2')
    for yy in range(0, 15 * T, 4):
        rect(d, 0, yy, W * T, 4, mix(top, bot, min(1.0, yy / (12 * T))))
    for layer, (base, snow, y0, amp, seed) in enumerate([(hexc('a8bcd4'), hexc('eef4f8'), 120, 70, 1),
                                                        (hexc('8aa2c0'), hexc('dce8f2'), 190, 60, 2),
                                                        (hexc('6c86a8'), None, 260, 50, 3)]):
        pts = [(0, H * T)]
        r = rng('peak', seed)
        x = -20
        while x < W * T + 40:
            pts.append((x, y0 - r.randint(0, amp)))
            x += r.randint(40, 90)
            pts.append((x, y0 + r.randint(0, 25)))
            x += r.randint(30, 70)
        pts.append((W * T, H * T))
        d.polygon(pts, fill=base)
        if snow:
            for i in range(1, len(pts) - 1, 2):
                px, py = pts[i]
                d.polygon([(px - 9, py + 12), (px, py), (px + 9, py + 12), (px + 3, py + 9), (px - 3, py + 13)], fill=snow)
    for k in range(6):                                            # mist bands
        r = rng('mist', k)
        my = 200 + k * 46
        for j in range(5):
            mx = r.randint(-40, 160)
            d.ellipse([mx + j * 22, my, mx + j * 22 + 90, my + 22], fill=(244, 248, 250, 150))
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
    rect(d, x0 - 4, y0, x1 - x0 + 8, y1 - y0 + 8, (20, 50, 30, 60))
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
    above0 = new(W * T, H * T)
    paint_station(ground, above0)
    t.objs.append(dict(kind='barrier', x=BARRIER[0], y=BARRIER[1], w=1, h=1, blocks=True))
    t.objs.append(dict(kind='windsock', x=WINDSOCK[0], y=WINDSOCK[1], w=1, h=1, blocks=True))

    def render(tt, o):
        if o['kind'] == 'barrier':
            return obj_barrier()
        if o['kind'] == 'windsock':
            return obj_windsock()
        return r1.render(tt, o)
    kg.render = render
    kg.W, kg.H = W, H
    kg.ABOVE = ('tree', 'small_pine', 'sign', 'windsock')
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
