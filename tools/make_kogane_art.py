"""Kogane Crossing redrawn as crisp pixel art, in the same style as Route 1, the fork and Hopewell.

Everything is placed from Kogane's walk grid in data/maps/kogane_crossing.json, so no wall, door, bridge or sign moves.
The map's terrain rows mark the roads and bridges; the river's exact course was traced once from the old Gemini
picture and is written out below (RIVER), so this script no longer needs that picture.

    python tools/make_kogane_art.py

Writes:
  assets/overworld/route1_destinations/kogane_crossing_ground.png   ground, river, houses, trees (under people)
  assets/overworld/route1_destinations/kogane_crossing_above.png    roofs and tree tops that hang over people
  tools/preview/kogane_full.png (+ _1x)                             previews for checking by eye
"""
import json
import os

from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
MAP = os.path.join(ROOT, 'data', 'maps', 'kogane_crossing.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
T = 32
P = mt.P

ROOF = hexc('4a62b0')
WOOD = hexc('c8986a')
BUILDINGS = [
    # id, x, y, spec  (doors with a warp keep their doormat)
    ('kogane_inn', 9, 3, dict(w=6, h=5, roof='gable', roof_c=ROOF, wall='siding', wall_c=WOOD, doors=[3],
                              door_c=hexc('6a4426'), windows=[1, 5], curtains=hexc('f4e2b0'), over=24,
                              awning=(hexc('c8483a'), hexc('f8ecd8')), sign='INN', sign_c=hexc('8a3428'), pots=True)),
    ('kogane_mill', 16, 1, dict(w=5, h=5, roof='gable', roof_c=ROOF, wall='plain', wall_c=hexc('f2ead8'), doors=[1],
                                door_c=hexc('6a4426'), windows=[3], curtains=hexc('e8dcc0'), over=20, chimney=True)),
    ('kogane_house_a', 28, 6, dict(w=5, h=5, roof='gable', roof_c=ROOF, wall='siding', wall_c=WOOD, doors=[2],
                                   door_c=hexc('6a4426'), windows=[0.9, 3.6], curtains=hexc('f8e2b8'), over=20,
                                   flowerbox=True)),
    ('kogane_house_b', 33, 6, dict(w=5, h=5, roof='gable', roof_c=ROOF, wall='siding', wall_c=hexc('d6a878'),
                                   doors=[2], door_c=hexc('5a3a22'), windows=[0.9, 3.6], curtains=hexc('e8d8f0'),
                                   over=20, pots=True)),
    ('kogane_clinic', 6, 13, dict(w=6, h=5, roof='gable', roof_c=hexc('3e8ac8'), wall='plain', wall_c=hexc('fbfbf6'),
                                  stripe=hexc('d84a4a'), doors=[3], door_style='glass', windows=[1, 5],
                                  window_style='wide', sign='CLINIC', sign_c=hexc('c83a3a'), over=20)),
    ('kogane_tea_stall', 15, 21, dict(w=5, h=5, roof='gable', roof_c=ROOF, wall='siding', wall_c=hexc('b88a5a'),
                                      doors=[2], door_c=hexc('6a4426'), windows=[0.8, 4.2], curtains=hexc('f8e8c8'),
                                      awning=(hexc('3a7a5a'), hexc('f4f0e0')), sign='TEA', sign_c=hexc('2e6a48'),
                                      over=20, pots=True)),
]
WHEEL = (676, 167)                  # centre (pixels) of the mill's water wheel; the game lays its turning rim
                                    # (route_life 'wheel' at cell 21,5) over the right side of it
WHEEL_CLEAR = {(x, y) for x in range(19, 24) for y in range(2, 8)}   # no trees in front of the wheel
FIELD = (range(9, 15), range(20, 26))
CLIFFS = [(range(0, 7), range(2, 4)), (range(24, 40), range(4, 6)), (range(26, 40), range(22, 24))]
FENCES = {(x, 21) for x in range(31, 37)}
GARDEN = (range(30, 38), range(15, 21))
# the river, row by row (x ranges), as it runs from the north-east corner past the mill, under both bridges, south
RIVER = {0: [(30, 32)], 1: [(30, 32)], 2: [(29, 31)], 3: [(28, 31)], 4: [(21, 23), (27, 30)], 5: [(21, 29)], 6: [(21, 27)],
         7: [(20, 24)], 8: [(20, 23)], 9: [(19, 23)], 10: [(20, 23)], 11: [(19, 23)], 12: [(19, 23)], 13: [(20, 24)],
         14: [(21, 25)], 15: [(22, 27)], 16: [(24, 28)], 17: [(24, 28)], 18: [(24, 29)], 19: [(24, 29)],
         20: [(25, 28)], 21: [(25, 28)], 22: [(25, 28)], 23: [(24, 28)], 24: [(25, 29)], 25: [(26, 30)],
         26: [(27, 31)], 27: [(28, 32)], 28: [(29, 33)], 29: [(30, 34)]}


def in_box(c, xs, ys):
    return c[0] in xs and c[1] in ys


def build(m):
    W, H = m['width'], m['height']
    blocked, terrain = m['blocked'], m['terrain']
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    walk = lambda x, y: 0 <= x < W and 0 <= y < H and blocked[y][x] == '.'
    foot = {}
    for bid, bx, by, spec in BUILDINGS:
        for x in range(bx, bx + spec['w']):
            for y in range(by, by + spec['h']):
                foot[(x, y)] = bid
    bridges = []
    river = {(x, y) for y, spans in RIVER.items() for a, b in spans for x in range(a, b)}
    for y in range(H):
        for x in range(W):
            c = terrain[y][x]
            if c == '+':
                bridges.append((x, y))
                t.t[y][x] = '~' if (x, y) in river else '.'
            elif (x, y) in river and not walk(x, y) and (x, y) not in foot:
                t.t[y][x] = '~'
            elif c == '=' and walk(x, y):
                t.t[y][x] = '='
            else:
                t.t[y][x] = '.'
    signs = {(c[0], c[1]): s['id'] for s in m['signs'] for c in s['cells']}
    kind = {}
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if blocked[y][x] != '#' or t.t[y][x] == '~':
                continue
            if c in foot:
                kind[c] = 'building'
            elif c in signs:
                kind[c] = 'sign_' + signs[c]
            elif c in FENCES:
                kind[c] = 'fence'
            elif c in WHEEL_CLEAR:
                kind[c] = 'clear'
            elif in_box(c, *FIELD):
                kind[c] = 'crops'
            elif any(in_box(c, xs, ys) for xs, ys in CLIFFS):
                kind[c] = 'cliff'
            else:
                kind[c] = 'forest'
    kind[(12, 17)] = 'board'               # the welcome board is two tiles wide (its sign cell is the right half)
    for (x, y), k in list(kind.items()):
        if k != 'forest':
            continue
        n = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and kind.get((x + dx, y + dy)) == 'forest')
        open_n = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if walk(x + dx, y + dy))
        if n <= 2 and open_n >= 2:
            r = rng('ksmall', x, y).random()
            kind[(x, y)] = 'rock' if r < 0.4 else 'bush'
    kind[(4, 18)] = 'lamp_base'
    kind[(4, 19)] = 'lamp'
    # flowers here and there, stepping stones in the river garden
    for y in range(H):
        for x in range(W):
            if walk(x, y) and t.t[y][x] == '.' and (x, y) not in bridges:
                r = rng('kflower', x, y).random()
                if in_box((x, y), *GARDEN):
                    if r < 0.45:
                        t.decals.append(('stones', x, y))
                    elif r < 0.6:
                        t.t[y][x] = '*'
                elif r < 0.04:
                    t.t[y][x] = '*'
    return t, kind, bridges


def place(t, kind, m):
    W, H = m['width'], m['height']
    warp_doors = {(w['x'], w['y']) for w in m['warps'] if w['kind'] == 'door'}
    stone_decals = [d for d in t.decals if d[0] == 'stones']
    t.decals.clear()
    for bid, bx, by, spec in BUILDINGS:
        t.building(bid, bid, bx, by, spec)
    t.decals[:] = [d for d in t.decals if (d[1], d[2] - 1) in warp_doors] + stone_decals
    used = {c for c, k in kind.items() if k == 'building'}
    for c, k in kind.items():
        if k in ('rock', 'bush', 'lamp'):
            t.obj(k, *c)
            used.add(c)
        elif k == 'board':
            t.obj('board', c[0], c[1], 2, 1)
            used.update({c, (c[0] + 1, c[1])})
        elif k.startswith('sign_') and c not in used:
            t.obj('sign', *c)
            used.add(c)
        elif k in ('fence', 'lamp_base', 'crops', 'cliff', 'clear'):
            used.add(c)
    for c in FENCES:
        if kind.get(c) == 'fence':
            t.obj('fence', *c, style='wood')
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
            r = rng('kgtree', x, y)
            t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                               variant='round' if r.random() < 0.55 else 'pine'))
            used.update(inside)
    for c in sorted(forest - used):
        t.objs.append(dict(kind='small_pine' if rng('kgsp', *c).random() < 0.5 else 'bush', x=c[0], y=c[1],
                           w=1, h=1, blocks=True))


# ================================================================== objects

def obj_wheel():
    """A wooden water wheel: rim, spokes and paddles, half in the water."""
    img = new(2 * T + 8, 2 * T + 8)
    d = ImageDraw.Draw(img)
    cx, cy, R = img.width // 2, img.height // 2, 32
    wood, wood_d, wood_l = hexc('a0643a'), hexc('6a3e22'), hexc('c8864e')
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=wood_d, width=5)
    d.ellipse([cx - R + 2, cy - R + 2, cx + R - 2, cy + R - 2], outline=wood, width=2)
    import math
    for i in range(8):
        a = i * math.pi / 4
        x1, y1 = cx + math.cos(a) * (R - 3), cy + math.sin(a) * (R - 3)
        d.line([(cx, cy), (x1, y1)], fill=wood_d, width=3)
        d.line([(cx, cy), (x1, y1)], fill=wood, width=1)
        px, py = cx + math.cos(a) * (R + 1), cy + math.sin(a) * (R + 1)
        d.rectangle([px - 3, py - 3, px + 3, py + 3], fill=wood_l, outline=wood_d)
    ellipse(d, cx - 6, cy - 6, 12, 12, wood_d)
    ellipse(d, cx - 3, cy - 3, 6, 6, wood_l)
    rect(d, cx - 30, cy + 20, 60, 6, (220, 240, 255, 150))         # white water churned by the paddles
    return outline(img)


def render(t, o):
    return r1.render(t, o)


def paint_crops(img, kind):
    """The tea-stall's field: neat rows of leafy crops on tilled earth."""
    d = ImageDraw.Draw(img)
    soil, soil_d = hexc('9a7048'), hexc('76522e')
    leaf, leaf_d, leaf_l = hexc('4e9a3c'), hexc('2e6a2a'), hexc('7cc456')
    for (x, y), k in kind.items():
        if k != 'crops':
            continue
        x0, y0 = x * T, y * T
        rect(d, x0, y0, T, T, soil)
        for row in range(2):
            hline(d, x0, y0 + 14 + row * 16, T, soil_d)
            for k2 in range(3):
                cx = x0 + 5 + k2 * 11
                cy = y0 + 4 + row * 16
                r = rng('crop', x, y, row, k2)
                ellipse(d, cx - 4, cy + 2, 10, 9, leaf_d)
                ellipse(d, cx - 4, cy, 10, 8, leaf)
                d.point((cx - 1, cy + 2), fill=leaf_l)
                d.point((cx + 2, cy + 1), fill=leaf_l)
                if r.random() < 0.2:
                    d.point((cx, cy - 1), fill=hexc('f8e070'))


def draw_objects(ground, t, above_kinds):
    above = new(mt.PW, mt.PH)
    shadows = new(mt.PW, mt.PH)
    gd = ImageDraw.Draw(shadows)
    for o in t.objs:
        x, y = o['x'] * T, o['y'] * T
        if o['kind'] == 'tree':
            gd.ellipse([x + 4, y + 40, x + 62, y + 66], fill=(20, 60, 30, 70))
        elif o['kind'] == 'building':
            gd.rectangle([x + 6, y + o['h'] * T, x + o['w'] * T - 2, y + o['h'] * T + 5], fill=(20, 50, 30, 60))
        elif o['kind'] not in ('wheel', 'fence'):
            gd.ellipse([x + 4, y + 24, x + o['w'] * T - 4, y + 32], fill=(20, 60, 30, 60))
    ground.alpha_composite(shadows)
    for o in sorted(t.objs, key=lambda o: (o['y'] + o['h'], o['x'])):
        img = render(t, o) if o['kind'] != 'fence' else mt.render_obj(t, o)
        fx, fy = o['x'] * T, o['y'] * T
        fw, fh = o['w'] * T, o['h'] * T
        ix = fx + (fw - img.width) // 2
        iy = fy + fh - img.height
        if o['kind'] == 'wheel':
            iy = fy + (fh - img.height) // 2
        src = img
        if iy < 0:
            src = img.crop((0, -iy, img.width, img.height))
        if ix < 0:
            src = src.crop((-ix, 0, src.width, src.height))
        gx, gy = max(0, ix), max(0, iy)
        ground.alpha_composite(src, (gx, gy))
        over = fy - iy
        if over > max(0, -iy) and o['kind'] in above_kinds:
            part = img.crop((0, max(0, -iy), img.width, over))
            if ix < 0:
                part = part.crop((-ix, 0, part.width, part.height))
            above.alpha_composite(part, (gx, gy))
    return above


def main():
    m = json.load(open(MAP, encoding='utf-8'))
    t, kind, bridges = build(m)
    place(t, kind, m)
    ground = mt.draw_ground(t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    r1.paint_forest_floor(ground, kind)
    paint_crops(ground, kind)
    fk.paint_cliffs(ground, {c for c, k in kind.items() if k == 'cliff'}, 'grass')
    fk.paint_bridges(ground, bridges)
    wheel = obj_wheel()
    ground.alpha_composite(wheel, (WHEEL[0] - wheel.width // 2, WHEEL[1] - wheel.height // 2))
    above = draw_objects(ground, t, ('tree', 'building', 'small_pine', 'sign', 'board', 'lamp'))
    assert ground.size == (m['width'] * T, m['height'] * T)
    ground.save(os.path.join(OUT, 'kogane_crossing_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'kogane_crossing_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev.resize((prev.width // 2, prev.height // 2), Image.LANCZOS).save(os.path.join(ROOT, 'tools', 'preview', 'kogane_full.png'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'kogane_full_1x.png'))
    counts = {}
    for o in t.objs:
        counts[o['kind']] = counts.get(o['kind'], 0) + 1
    print('kogane redrawn:', counts)


if __name__ == '__main__':
    main()
