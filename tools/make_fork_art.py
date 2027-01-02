"""Route 1's Three-Way Fork redrawn as crisp pixel art, in the same style as Route 1 and Hopewell.

Like tools/make_route1_art.py, everything is placed from the fork's walk grid in data/maps/route1_fork.json, so no
wall, stair, bridge, sign or door moves: only the picture changes. It reuses Route 1's grass, trees and ledges.

    python tools/make_fork_art.py

Writes:
  assets/overworld/route1/route1_upper_day_ground.png   the ground, cliffs, river, trees and gatehouse (under people)
  assets/overworld/route1/route1_fork_above.png         tree tops and the gatehouse roof that hang over people
  tools/preview/fork_full.png (+ fork_full_1x.png)      previews for checking by eye
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, shade_rect

ROOT = r1.ROOT
MAP = os.path.join(ROOT, 'data', 'maps', 'route1_fork.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1')
T = 32
P = mt.P

# the gatehouse on the road to Kogane Crossing (its door at (41, 8) is the warp)
GATE = dict(x=38, y=4, spec=dict(w=8, h=5, roof='gable', roof_c=hexc('4a6cb8'), wall='plain', wall_c=hexc('f4e6c8'),
                                 doors=[3], door_c=hexc('6a4426'), windows=[1, 5.5, 6.5], curtains=hexc('f8e2b8'),
                                 sign='KOGANE', sign_c=hexc('3a4e8a'), over=30, pots=True, flowerbox=True))
CAVE = (4, 5)                                     # Sable Ink Cave's door, in the mountain's cliff
STAIRS = [((23, 4), 2, 2), ((23, 24), 2, 2), ((23, 29), 2, 1)]   # (top-left, width, height) stone steps
GARDEN = (range(1, 11), range(17, 28))            # the standing-stone garden west of the field


def in_box(c, xs, ys):
    return c[0] in xs and c[1] in ys


def build(m):
    W, H = m['width'], m['height']
    blocked, terrain = m['blocked'], m['terrain']
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    walk = lambda x, y: 0 <= x < W and 0 <= y < H and blocked[y][x] == '.'
    water = lambda x, y: 0 <= x < W and 0 <= y < H and terrain[y][x] == '~'
    r1.TALL.clear()
    meadow = set()
    bridges = []
    for y in range(H):
        for x in range(W):
            c = terrain[y][x]
            if c == '+':                       # bridge: water under the span, bank at the ends
                under = any(water(x, yy) for yy in (y - 1, y + 1, y - 2, y + 2) if 0 <= yy < H and terrain[yy][x] != '+')
                t.t[y][x] = '~' if under else '.'
                bridges.append((x, y))
            else:
                t.t[y][x] = {':': '=', '=': '=', '~': '~'}.get(c, '.')
            if (x, y) in ((11, 22), (11, 23)):        # old steps with nothing to climb: plain grass
                t.t[y][x] = '.'
            if c == '*' and blocked[y][x] == '.':
                meadow.add((x, y))
    stairs = {(x + i, y + j) for (x, y), w, h in STAIRS for i in range(w) for j in range(h)}
    signs = {(c[0], c[1]): s for s in m['signs'] for c in s['cells']}
    kind = {}
    for y in range(H):
        for x in range(W):
            if blocked[y][x] != '#' or terrain[y][x] == '~':
                continue
            c = (x, y)
            if GATE['x'] <= x < GATE['x'] + GATE['spec']['w'] and GATE['y'] <= y < GATE['y'] + GATE['spec']['h']:
                kind[c] = 'gate'
            elif x <= 11 and y <= 12:
                kind[c] = 'mountain'
            elif (y in (4, 5) and 12 <= x <= 32) or (24 <= y <= 29 and 12 <= x <= 36) or \
                    (27 <= y <= 29 and x >= 33) or (28 <= y <= 30 and x <= 12 and not (y == 30 and x <= 11 and False)):
                kind[c] = 'cliff'
            elif c in signs and signs[c]['id'] == 'route1_stone_garden':
                kind[c] = 'garden_stone'
            elif c in signs:
                kind[c] = 'board'          # the game draws the post and board on this cell
            else:
                kind[c] = 'forest'
    # the west cliff: rows 28-29 of the garden's terrace plus the row-30 wall below it are one cliff band
    for x in range(0, 13):
        if kind.get((x, 30)) == 'forest' or kind.get((x, 30)) == 'cliff':
            kind[(x, 30)] = 'cliff'
    for (x, y), k in list(kind.items()):
        if k != 'forest':
            continue
        n = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and kind.get((x + dx, y + dy)) == 'forest')
        open_n = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if walk(x + dx, y + dy))
        if n <= 2 and open_n >= 2:
            if in_box((x, y), *GARDEN):
                kind[(x, y)] = 'menhir'
            else:
                kind[(x, y)] = 'rock' if rng('fsmall', x, y).random() < 0.55 else 'bush'
    # flowers: thick in the stone garden, scattered elsewhere
    for y in range(H):
        for x in range(W):
            if not walk(x, y) or t.t[y][x] != '.' or (x, y) in meadow or (x, y) in bridges:
                continue
            r = rng('fflower', x, y).random()
            if (in_box((x, y), *GARDEN) and r < 0.32) or r < 0.025:
                t.t[y][x] = '*'
    return t, kind, meadow, stairs, bridges


def place(t, kind, W, H):
    used = set()
    t.building('kogane_gate', 'Kogane Gatehouse', GATE['x'], GATE['y'], GATE['spec'])
    used.update(c for c, k in kind.items() if k == 'gate')
    for c, k in kind.items():
        if k in ('rock', 'bush'):
            t.obj(k, *c)
            used.add(c)
    # standing stones: two cells stacked up and down are one tall stone; the readable stone takes the cell below it
    for c in sorted((c for c, k in kind.items() if k in ('menhir', 'garden_stone')), key=lambda c: (c[1], c[0])):
        if c in used:
            continue
        below = (c[0], c[1] + 1)
        h = 2 if kind.get(below) == 'menhir' and below not in used else 1
        t.objs.append(dict(kind=kind[c], x=c[0], y=c[1], w=1, h=h, blocks=True))
        used.update({c, below} if h == 2 else {c})
    forest = {c for c, k in kind.items() if k == 'forest' and c not in used}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside = [c for c in cells if 0 <= c[0] < W and 0 <= c[1] < H]
            if not inside or not all(c in forest and c not in used for c in inside):
                continue
            if len(inside) < 4 and not (x < 0 or y < 0 or x + 1 >= W or y + 1 >= H):
                continue
            if len(inside) < 2:
                continue
            r = rng('fktree', x, y)
            t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                               variant='round' if r.random() < 0.3 else 'pine'))
            used.update(inside)
    for c in sorted(forest - used):
        t.objs.append(dict(kind='small_pine', x=c[0], y=c[1], w=1, h=1, blocks=True))


# ================================================================== objects

def obj_menhir(seed, cells=1):
    """A standing stone: tall, weathered, with moss at its foot."""
    r = rng('menhir', *seed)
    h = (40 if cells == 1 else 66) + r.randint(0, 10)
    img = new(T, h + 4)
    d = ImageDraw.Draw(img)
    g, gd, gl = hexc('a4a094'), hexc('76726a'), hexc('c8c4b6')
    d.rounded_rectangle([8, 2, 24, h], radius=6, fill=g)
    rect(d, 19, 6, 5, h - 8, gd)
    vline(d, 10, 6, h - 12, gl)
    for _ in range(2):
        yy = r.randint(10, h - 12)
        hline(d, 12, yy, 6, gd)
    if r.random() < 0.6:                           # a faint carved swirl
        ellipse(d, 12, 12, 8, 8, gd)
        ellipse(d, 14, 14, 4, 4, g)
    rect(d, 9, h - 6, 6, 4, hexc('7cae5a'))
    ellipse(d, 5, h - 2, 22, 6, P['grass_d'])
    return outline(img)


def obj_garden_stone(cells=1):
    """The garden's readable stone: the broadest standing stone, with lines of carving on its face."""
    hh = 44 if cells == 1 else 72
    img = new(T + 12, hh + 4)
    d = ImageDraw.Draw(img)
    g, gd, gl = hexc('aaa69a'), hexc('76726a'), hexc('d0ccbe')
    d.rounded_rectangle([5, 2, 38, hh], radius=10, fill=g)
    rect(d, 31, 8, 7, hh - 10, gd)
    vline(d, 8, 8, hh - 14, gl)
    for yy in range(14, hh - 14, 7):                  # carved lines
        hline(d, 12, yy, 16, gd)
        hline(d, 12, yy + 1, 16, gl)
    ellipse(d, 15, 6, 10, 6, gd)
    rect(d, 7, hh - 6, 8, 4, hexc('7cae5a'))
    rect(d, 28, hh - 5, 6, 3, hexc('7cae5a'))
    ellipse(d, 2, hh - 2, 40, 6, P['grass_d'])
    return outline(img)


def render(t, o):
    seed = (o['x'], o['y'])
    if o['kind'] == 'menhir':
        return obj_menhir(seed, o['h'])
    if o['kind'] == 'garden_stone':
        return obj_garden_stone(o['h'])
    return r1.render(t, o)


# ================================================================== ground extras

def paint_meadow_tufts(img, cells):
    """The fork's long-grass patches: low tufts of grass and wildflowers (no wild Humanmons live here)."""
    d = ImageDraw.Draw(img)
    dark, mid, light = hexc('3f8a3c'), hexc('5aae4c'), hexc('8ad866')
    for (x, y) in sorted(cells, key=lambda c: (c[1], c[0])):
        for row in range(2):
            r = rng('ftuft', x, y, row)
            for k in range(3):
                cx = x * T + 5 + k * 11 + row * 5 + r.randint(-2, 2)
                by = y * T + 14 + row * 13
                n = r.randint(3, 4)
                for i in range(n):
                    bx = cx + (i - n // 2) * 3
                    h = r.randint(6, 10)
                    d.polygon([(bx - 2, by), (bx + r.randint(-1, 1), by - h), (bx + 2, by)], fill=mid if i % 2 else light)
                hline(d, cx - 6, by, 12, dark)
                if r.random() < 0.25:
                    col = [hexc('fff6e0'), hexc('f8e070'), hexc('f4a0b8')][r.randint(0, 2)]
                    d.point((cx, by - 9), fill=col)
                    d.point((cx + 1, by - 9), fill=col)


def paint_cliffs(img, cells, style):
    """Raised ground with a rock face where it drops to the level below (no hopping: these are walls).
    style 'grass' = grassy terrace with an earth-and-stone face; 'rock' = the bare grey mountain."""
    d = ImageDraw.Draw(img)
    if style == 'rock':
        top, top_l, top_d = hexc('8e8c88'), hexc('aeaca6'), hexc('6a6862')
        face, face_d, face_l = hexc('7a766e'), hexc('4a4640'), hexc('9c978c')
    else:
        top, top_l, top_d = hexc('90d860'), hexc('b2ea84'), hexc('5aa648')
        face, face_d, face_l = hexc('9a8a6c'), hexc('5c4e3c'), hexc('bcac8a')
    for (x, y) in cells:
        x0, y0 = x * T, y * T
        rect(d, x0, y0, T, T, top)
        r = rng('ctop', style, x, y)
        if style == 'rock':
            for _ in range(r.randint(1, 3)):                     # cracks and loose stones
                px, py = x0 + r.randint(2, 24), y0 + r.randint(2, 24)
                if r.random() < 0.5:
                    d.line([(px, py), (px + r.randint(3, 7), py + r.randint(2, 6))], fill=top_d)
                else:
                    ellipse(d, px, py, 7, 5, top_d)
                    ellipse(d, px + 1, py, 5, 3, top_l)
            if y % 4 == 0:                                       # lighter higher up, darker lower down
                rect(d, x0, y0, T, 3, top_l)
            if (y % 3 == 2) and (x, y + 1) in cells and (x, y + 2) in cells:   # rocky steps in the mountain side
                rect(d, x0, y0 + 18, T, 14, face)
                for k in range(-4, T, 10):
                    bx = x0 + k + (x % 2) * 5
                    lx = max(x0, bx)
                    w = min(8, x0 + T - lx)
                    if w > 0:
                        rect(d, lx, y0 + 20, w, 9, face_l if rng('mstep', x, y, k).random() < 0.6 else face)
                        hline(d, lx, y0 + 29, w, face_d)
                hline(d, x0, y0 + 17, T, top_l)
                rect(d, x0, y0 + 30, T, 2, face_d)
            if r.random() < 0.3:                                 # a boulder
                bx, by = x0 + r.randint(2, 16), y0 + r.randint(0, 6)
                ellipse(d, bx, by + 3, 14, 10, face_d)
                ellipse(d, bx, by, 14, 11, face_l)
                ellipse(d, bx + 2, by + 1, 6, 4, top_l)
        else:
            for _ in range(r.randint(2, 4)):
                px, py = x0 + r.randint(3, 24), y0 + r.randint(4, 24)
                for ox, oy in ((0, 2), (1, 1), (2, 2), (3, 0), (4, 2)):
                    d.point((px + ox, py + oy), fill=top_d)
                d.point((px + 3, py + 1), fill=top_l)
    for (x, y) in cells:
        x0, y0 = x * T, y * T
        if (x, y + 1) not in cells:
            tall = (x, y - 1) in cells
            fy = y0 - 16 if tall else y0 + 5
            fh = y0 + T - fy
            rect(d, x0, fy + 3, T, fh - 3, face)
            rows = (fh - 6) // 9
            for row in range(rows):
                for k in range(-6, T, 12):
                    bx = x0 + k + (row % 2) * 6
                    rr = rng('cface', style, x, y, row, k)
                    c = face_l if rr.random() < 0.6 else face
                    lx = max(x0, bx)
                    w = min(10, x0 + T - lx)
                    if w > 0:
                        rect(d, lx, fy + 5 + row * 9, w, 7, c)
                        hline(d, lx, fy + 12 + row * 9, w, face_d)
            rect(d, x0, y0 + T - 3, T, 3, face_d)
            rect(d, x0, fy + 1, T, 3, top_d)
            hline(d, x0, fy, T, top_l)
            for k in range(0, T, 6):
                rect(d, x0 + k, fy + 3, 4, 2 + (k // 6) % 2, top)
            if y + 1 < mt.H:
                shade_rect(d, x0, y0 + T, T, 4, (20, 50, 30, 60))
        for side in (-1, 1):                                       # side faces where the terrace meets open ground
            if (x + side, y) in cells:
                continue
            sx = x0 if side < 0 else x0 + T - 8
            rect(d, sx, y0, 8, T, face)
            for k in range(0, T, 8):
                rect(d, sx + 1, y0 + k + 1, 6, 5, face_l)
                hline(d, sx + 1, y0 + k + 6, 6, face_d)
            vline(d, sx if side < 0 else sx + 7, y0, T, face_d)
        if (x, y - 1) not in cells:
            hline(d, x0, y0, T, top_d)
            hline(d, x0, y0 + 1, T, top_l)


def paint_cave(img):
    d = ImageDraw.Draw(img)
    rock_d, rock, rock_l = hexc('4a4640'), hexc('7a766e'), hexc('aeaca6')
    cx = CAVE[0] * T + T // 2
    yb = CAVE[1] * T + T
    d.rounded_rectangle([cx - 21, yb - 40, cx + 21, yb + 2], radius=18, fill=rock_d)
    d.rounded_rectangle([cx - 17, yb - 36, cx + 17, yb + 2], radius=16, fill=hexc('16141c'))
    rect(d, cx - 17, yb - 8, 34, 10, hexc('24202c'))
    for k in (-24, 18):
        ellipse(d, cx + k, yb - 12, 9, 12, rock_l)
        ellipse(d, cx + k + 1, yb - 8, 7, 7, rock)
    for k in range(-14, 15, 7):                                    # a few ink drips on the lintel (it is the Ink Cave)
        vline(d, cx + k, yb - 37, 3 + (k % 3), hexc('2a2440'))


def paint_stairs(img):
    d = ImageDraw.Draw(img)
    st, st_d, st_l = hexc('b8b2a2'), hexc('7e786a'), hexc('dcd6c6')
    for (x, y), w, h in STAIRS:
        x0, y0, pw, ph = x * T, y * T - (12 if h == 2 else 0), w * T, h * T + (12 if h == 2 else 0)
        rect(d, x0 + 2, y0, pw - 4, ph, st_d)
        for yy in range(y0 + 2, y0 + ph - 2, 7):
            rect(d, x0 + 4, yy, pw - 8, 5, st)
            hline(d, x0 + 4, yy, pw - 8, st_l)
        rect(d, x0, y0, 4, ph, st_d)
        rect(d, x0 + pw - 4, y0, 4, ph, st_d)


def paint_waterfalls(img, kind, terrain):
    d = ImageDraw.Draw(img)
    cliff = {c for c, k in kind.items() if k == 'cliff'}
    for y in (29,):
        for x in range(36, 44):
            if terrain[y][x] != '~':
                continue
            x0, y0 = x * T, y * T
            fy = y0 - 16
            rect(d, x0, fy, T, y0 + T - fy, P['water'])
            for k in range(0, T, 4):
                r = rng('fall', x, y, k)
                vline(d, x0 + k + r.randint(0, 1), fy + r.randint(0, 8), r.randint(14, 30), P['water_l'])
                if r.random() < 0.4:
                    vline(d, x0 + k + 2, fy + r.randint(4, 20), 8, P['foam'])
            for k in range(0, T, 5):                               # foam where it lands
                ellipse(d, x0 + k - 2, y0 + T - 6, 9, 8, P['foam'])
            hline(d, x0, fy, T, P['foam'])


def paint_bridges(img, bridges):
    """Plank footbridges with rope rails (over the stream at row 11 and the river at rows 21-22)."""
    d = ImageDraw.Draw(img)
    rows = {}
    for (x, y) in bridges:
        rows.setdefault(y, []).append(x)
    spans = []
    seen = set()
    for (x, y) in sorted(bridges, key=lambda c: (c[1], c[0])):
        if (x, y) in seen:
            continue
        xs = [xx for xx in range(x, mt.W) if (xx, y) in bridges]
        xs = xs[:next((i for i in range(1, len(xs)) if xs[i] != xs[i - 1] + 1), len(xs))]
        y1 = y
        while all((xx, y1 + 1) in bridges for xx in xs):
            y1 += 1
        for yy in range(y, y1 + 1):
            for xx in xs:
                seen.add((xx, yy))
        spans.append((xs[0], xs[-1], y, y1))
    for (bx0, bx1, by0, by1) in spans:
        x0, x1 = bx0 * T, (bx1 + 1) * T
        y0, y1 = by0 * T + 4, (by1 + 1) * T - 4
        shade_rect(d, x0, y1, x1 - x0, 5, (30, 60, 90, 120))
        rect(d, x0, y0, x1 - x0, y1 - y0, P['plank'])
        for k in range(x0, x1, 8):
            vline(d, k, y0, y1 - y0, P['plank_d'])
            vline(d, k + 1, y0, y1 - y0, P['plank_l'])
            d.point((k + 4, y0 + 3), fill=P['plank_d'])
            d.point((k + 4, y1 - 4), fill=P['plank_d'])
        rect(d, x0, y0, x1 - x0, 3, P['plank_d'])
        rect(d, x0, y1 - 3, x1 - x0, 3, P['plank_d'])
        for px in (x0 - 4, x1 - 4):
            for py in (y0 - 10, y1 - 6):
                rect(d, px, py, 8, 16, P['trunk'])
                rect(d, px, py, 8, 3, shade(P['trunk'], 1.3))
                rect(d, px + 5, py + 3, 3, 13, shade(P['trunk'], 0.7))
        for py in (y0 - 6, y1 - 2):
            hline(d, x0 + 4, py, x1 - x0 - 8, hexc('d8c08a'))
            hline(d, x0 + 4, py + 1, x1 - x0 - 8, hexc('9a7a4a'))


def compose(t, kind, meadow, bridges, terrain):
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    paint_meadow_tufts(ground, meadow)
    r1.paint_forest_floor(ground, kind)
    paint_cliffs(ground, {c for c, k in kind.items() if k == 'mountain'}, 'rock')
    paint_cliffs(ground, {c for c, k in kind.items() if k == 'cliff'}, 'grass')
    paint_cave(ground)
    paint_waterfalls(ground, kind, terrain)
    paint_stairs(ground)
    paint_bridges(ground, bridges)
    above = new(mt.PW, mt.PH)
    shadows = new(mt.PW, mt.PH)
    gd = ImageDraw.Draw(shadows)
    for o in t.objs:
        x, y = o['x'] * T, o['y'] * T
        if o['kind'] == 'tree':
            gd.ellipse([x + 4, y + 40, x + 62, y + 66], fill=(20, 60, 30, 70))
        elif o['kind'] == 'building':
            gd.rectangle([x + 6, y + o['h'] * T, x + o['w'] * T - 2, y + o['h'] * T + 5], fill=(20, 50, 30, 60))
        else:
            gd.ellipse([x + 4, y + 24, x + o['w'] * T - 4, y + 32], fill=(20, 60, 30, 60))
    ground.alpha_composite(shadows)
    for o in sorted(t.objs, key=lambda o: (o['y'] + o['h'], o['x'])):
        img = render(t, o)
        fx, fy = o['x'] * T, o['y'] * T
        fw, fh = o['w'] * T, o['h'] * T
        ix = fx + (fw - img.width) // 2
        iy = fy + fh - img.height
        src = img
        if iy < 0:
            src = img.crop((0, -iy, img.width, img.height))
        if ix < 0:
            src = src.crop((-ix, 0, src.width, src.height))
        gx, gy = max(0, ix), max(0, iy)
        ground.alpha_composite(src, (gx, gy))
        over = fy - iy
        if over > max(0, -iy) and o['kind'] in ('tree', 'building', 'small_pine', 'menhir', 'garden_stone'):
            part = img.crop((0, max(0, -iy), img.width, over))
            if ix < 0:
                part = part.crop((-ix, 0, part.width, part.height))
            above.alpha_composite(part, (gx, gy))
    return ground, above


def main():
    m = json.load(open(MAP, encoding='utf-8'))
    t, kind, meadow, stairs, bridges = build(m)
    place(t, kind, m['width'], m['height'])
    ground, above = compose(t, kind, meadow, bridges, m['terrain'])
    assert ground.size == (m['width'] * T, m['height'] * T)
    ground.save(os.path.join(OUT, 'route1_upper_day_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'route1_fork_above.png'), optimize=True)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    prev.resize((prev.width // 2, prev.height // 2), Image.LANCZOS).save(os.path.join(ROOT, 'tools', 'preview', 'fork_full.png'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'fork_full_1x.png'))
    counts = {}
    for o in t.objs:
        counts[o['kind']] = counts.get(o['kind'], 0) + 1
    print('fork redrawn:', counts)


if __name__ == '__main__':
    main()
