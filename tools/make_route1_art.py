"""Route 1 (Windbreak Trail) redrawn as crisp pixel art in Hopewell Town's style.

The old Route 1 picture was a Gemini painting that only looked like pixel art (soft, blurry "pixels" and big flat
areas). This draws the same route from code with Hopewell's own drawing kit (tools/make_town.py). Everything is
placed from Route 1's walk grid in data/maps/route1.json, so every wall, ledge, sign, bridge and grass patch is
exactly where it was: nothing about walking changes, only the picture.

    python tools/make_route1_art.py

Writes (same files the map already uses):
  assets/overworld/route1/legacy_route1_day_ground.png   the ground, trees, cabin, hill (under people)
  assets/overworld/route1/route1_lower_above.png        tree tops and the cabin roof that hang over people
  assets/overworld/route1/grass_front_route1.png        tall-grass blades drawn over a person's legs
  tools/preview/route1_full.png                         a half-size preview for checking by eye
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw

import make_town as mt
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAP = os.path.join(ROOT, 'data', 'maps', 'route1.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1')
T = 32
P = mt.P

# the six Stones on the pedestals, in the Gemini picture's order (sign cells of route1_pedestals)
PEDESTALS = [((5, 5), 1, hexc('f08a3a')),      # orange
             ((7, 4), 2, hexc('f2cf52')),      # yellow, two tiles wide
             ((10, 5), 1, hexc('62d0f0')),     # cyan
             ((5, 7), 1, hexc('5ccc5c')),      # green
             ((10, 7), 1, hexc('b46ae8')),     # purple
             ((7, 8), 2, hexc('4a78f0'))]      # blue, two tiles wide
CABIN = dict(x=14, y=16, spec=dict(w=6, h=5, roof='gable', roof_c=hexc('a8643a'), wall='siding', wall_c=hexc('c8925a'),
                                   doors=[3], door_c=hexc('6a4426'), windows=[1, 5], curtains=hexc('f4e2b0'),
                                   chimney=True, over=30, flowerbox=True, pots=True))
HILL_X = range(38, 44)                          # the grassy hill with the Lower Hollow cave (x 38-43, rows 6-12);
                                                # the stepped corner west of it (x 35-37) is woods
HILL_Y = range(6, 13)
CAVE = [(39, 12), (40, 12)]
BRIDGE = dict(x0=30, x1=37, y0=19, y1=20)
FLOWERS = [(5, 16), (6, 16), (13, 17), (12, 18), (13, 19), (21, 17), (21, 18), (12, 4), (13, 4), (11, 9),
           (5, 26), (6, 26), (7, 27), (8, 26), (11, 28), (12, 30), (11, 31), (15, 28), (16, 29), (16, 31),
           (40, 16), (41, 16), (39, 22), (40, 22), (43, 20), (43, 22), (36, 25), (37, 26), (43, 28), (43, 31),
           (27, 4), (28, 4), (33, 5), (25, 30), (26, 31), (36, 14)]


def load():
    m = json.load(open(MAP, encoding='utf-8'))
    return m, [list(r) for r in m['blocked']], [list(r) for r in m['terrain']]


def ledge_cells(m):
    out = set()
    for L in m['ledges']:
        for x in range(L['from'], L['to'] + 1):
            out.add((x, L['row']))
    return out


def build(m, blocked, terrain):
    W, H = m['width'], m['height']
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T     # make_town's helpers read these
    t = mt.Town()
    walk = lambda x, y: 0 <= x < W and 0 <= y < H and blocked[y][x] == '.'
    signs = {(c[0], c[1]): s['id'] for s in m['signs'] for c in s['cells']}
    ledges = ledge_cells(m)
    # ---- ground characters (what make_town.draw_ground paints)
    for y in range(H):
        for x in range(W):
            c = terrain[y][x]
            t.t[y][x] = {':': '=', ',': ',', '~': '~'}.get(c, '.')
    for x in range(BRIDGE['x0'], BRIDGE['x1'] + 1):          # the bridge is drawn on top: water under the span only
        for y in range(BRIDGE['y0'], BRIDGE['y1'] + 1):
            t.t[y][x] = '~' if 31 <= x <= 34 else '.'
    for (x, y) in FLOWERS:
        if walk(x, y) and t.t[y][x] == '.':
            t.t[y][x] = '*'
    # ---- what stands on each blocked cell
    kind = {}
    for y in range(H):
        for x in range(W):
            if blocked[y][x] != '#' or terrain[y][x] == '~':
                continue
            if (x, y) in ledges or (x == 30 and y == 25):
                kind[(x, y)] = 'ledge'
            elif x in HILL_X and y in HILL_Y:
                kind[(x, y)] = 'hill'
            elif CABIN['x'] <= x < CABIN['x'] + CABIN['spec']['w'] and CABIN['y'] <= y < CABIN['y'] + CABIN['spec']['h']:
                kind[(x, y)] = 'cabin'
            elif (x, y) in signs:
                kind[(x, y)] = signs[(x, y)]
            elif (x, y) in ((29, 19), (38, 19), (29, 21), (38, 21)):
                kind[(x, y)] = 'post'
            else:
                kind[(x, y)] = 'forest'
    # forest cells that are really small things standing in the open (rocks, bushes): few blocked neighbours
    for (x, y), k in list(kind.items()):
        if k != 'forest':
            continue
        n = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and kind.get((x + dx, y + dy)) == 'forest')
        open_n = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if walk(x + dx, y + dy))
        if n <= 2 and open_n >= 2:
            kind[(x, y)] = 'rock' if rng('small', x, y).random() < 0.55 else 'bush'
    kind[(20, 20)] = 'barrel'      # by the cabin wall (a rock there sat right behind Mara's head)
    return t, kind


def place(t, kind, W, H):
    used = set()
    # the cabin, the pedestals, signs
    t.building('route1_cabin', 'Survey Cabin', CABIN['x'], CABIN['y'], CABIN['spec'])
    t.decals.clear()      # no doormat: the cabin door is locked
    for (x, y) in [c for c, k in kind.items() if k == 'cabin']:
        used.add((x, y))
    for (x, y), w, col in PEDESTALS:
        t.obj('pedestal', x, y, w, 1, color=col)
        used.update({(x + i, y) for i in range(w)})
    for (x, y), k in kind.items():
        if k in ('route1_trailhead', 'route1_survey_cabin'):
            t.obj('sign', x, y)
            used.add((x, y))
        elif k == 'route1_lower_hollow':
            t.obj('tablet', x, y)
            used.add((x, y))
        elif k == 'post':
            used.add((x, y))
        elif k in ('rock', 'bush', 'barrel'):
            t.obj(k, x, y)
            used.add((x, y))
    for (x, y) in ((39, 7), (42, 8), (41, 10)):
        if kind.get((x, y)) == 'hill':
            t.objs.append(dict(kind='bush', x=x, y=y, w=1, h=1, blocks=True))
    t.objs.append(dict(kind='small_pine', x=43, y=9, w=1, h=1, blocks=True))
    # forest: 2x2 trees packed like FireRed's tree walls (pines, with a few round trees), then small pines in gaps
    forest = {c for c, k in kind.items() if k == 'forest' and c not in used}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside = [c for c in cells if 0 <= c[0] < W and 0 <= c[1] < H]
            if not inside or not all(c in forest and c not in used for c in inside):
                continue
            # off-map halves are fine at the edges (the forest carries on past the map)
            if len(inside) < 4 and not (x < 0 or y < 0 or x + 1 >= W or y + 1 >= H):
                continue
            if len(inside) < 2:
                continue
            r = rng('r1tree', x, y)
            t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                               variant='round' if r.random() < 0.22 else 'pine'))
            used.update(inside)
    for c in sorted(forest - used):
        t.objs.append(dict(kind='small_pine', x=c[0], y=c[1], w=1, h=1, blocks=True))
        used.add(c)


# ================================================================== new objects (same palette and outline as Hopewell)

def obj_pedestal(w, col):
    img = new(w * T, T + 18)
    d = ImageDraw.Draw(img)
    cx = w * T // 2
    stone, sd, sl = hexc('b8b2a2'), hexc('857f72'), hexc('dcd6c6')
    rect(d, cx - 13, 30, 26, 14, sd)                 # base
    rect(d, cx - 13, 30, 26, 3, stone)
    rect(d, cx - 10, 20, 20, 12, stone)              # column
    vline(d, cx - 10, 20, 12, sl)
    vline(d, cx + 9, 20, 12, sd)
    rect(d, cx - 12, 17, 24, 4, sl)                  # cap
    # the Stone: a faceted gem
    ellipse(d, cx - 8, 1, 16, 18, shade(col, 0.62))
    ellipse(d, cx - 7, 1, 13, 15, col)
    ellipse(d, cx - 4, 3, 5, 6, shade(col, 1.45))
    d.point((cx + 3, 12), fill=shade(col, 1.3))
    return outline(img)


def obj_small_pine(seed):
    img = new(T, T + 12)
    d = ImageDraw.Draw(img)
    leaf = shade(P['leaf'], 0.95 + rng('sp', seed).random() * 0.1)
    rect(d, 14, 34, 5, 8, P['trunk'])
    for (x0, y0, x1, hh) in [(3, 24, 29, 11), (6, 14, 26, 11), (9, 5, 23, 10)]:
        d.polygon([(x0, y0 + hh), (16, y0 - 4), (x1, y0 + hh)], fill=shade(leaf, 0.82))
        d.polygon([(x0 + 2, y0 + hh - 2), (16, y0 - 4), (x1 - 5, y0 + hh - 2)], fill=leaf)
        d.polygon([(x0 + 5, y0 + hh - 4), (15, y0 - 1), (17, y0 + hh - 6)], fill=P['leaf_l'])
    return outline(img, hexc('24442c'))


def obj_tablet():
    img = new(T, T + 8)
    d = ImageDraw.Draw(img)
    g = hexc('a6a49a')
    rect(d, 6, 8, 20, 30, shade(g, 0.8))
    rect(d, 6, 8, 18, 28, g)
    ellipse(d, 6, 2, 20, 14, g)
    for yy in (16, 21, 26):
        hline(d, 10, yy, 11, shade(g, 0.7))
    ellipse(d, 3, 34, 26, 6, P['leaf'])
    return outline(img)


def render(t, o):
    seed = (o['x'], o['y'])
    if o['kind'] == 'pedestal':
        return obj_pedestal(o['w'], o['color'])
    if o['kind'] == 'small_pine':
        return obj_small_pine(seed)
    if o['kind'] == 'tablet':
        return obj_tablet()
    return mt.render_obj(t, o)


# ================================================================== ground extras

def paint_forest_floor(img, kind):
    """Under the trees the grass is in shade, so the tree wall reads as one dense forest."""
    d = ImageDraw.Draw(img)
    floor, floor_d = mix(P['grass_d'], P['grass'], 0.78), mix(P['grass_d'], P['grass'], 0.4)
    for (x, y), k in kind.items():
        near = [kind.get((x + dx, y + dy), 'edge' if not (0 <= x + dx < 48 and 0 <= y + dy < 36) else 'open')
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        if k == 'forest' and 'open' not in near:
            rect(d, x * T, y * T, T, T, floor)
            r = rng('ff', x, y)
            for _ in range(3):
                px, py = x * T + r.randint(2, 26), y * T + r.randint(2, 26)
                hline(d, px, py, 3, floor_d)


def paint_clearing(img, blocked):
    """The six-pedestal clearing: mossy flagstones."""
    d = ImageDraw.Draw(img)
    base, dk, lt, moss = hexc('b4b4a0'), hexc('8c8c78'), hexc('d2d2bc'), hexc('7cae5a')
    for y in range(4, 10):
        for x in range(3, 12):
            if y == 9 and x not in (6, 9, 10, 11):
                continue
            for sy in (0, 16):
                for sx in ((0, 16) if (sy // 16 + x + y) % 2 == 0 else (-8, 8, 24)):
                    r = rng('flag', x, y, sx, sy)
                    x0, y0 = x * T + max(0, sx), y * T + sy
                    w = min(16, T - max(0, sx)) if sx >= 0 else 8
                    if sx < 0:
                        w = 8
                    rect(d, x0, y0, w, 16, shade(base, 0.93 + r.random() * 0.12))
                    hline(d, x0, y0, w - 1, lt)
                    hline(d, x0, y0 + 15, w, dk)
                    vline(d, x0 + w - 1, y0, 16, dk)
                    if r.random() < 0.3:
                        rect(d, x0 + r.randint(1, max(1, w - 5)), y0 + r.randint(2, 10), 4, 3, moss)
    # a soft grass fringe along the clearing's open edges
    for x in range(3, 12):
        for k in range(0, T, 4):
            d.point((x * T + k + 1, 4 * T), fill=P['grass_d'])


def paint_ledges(img, m):
    """FireRed ledges: the grass bulges into a rounded lip, then a short earth drop with a dark base and a shadow
    on the grass below. You hop down over it, never up."""
    d = ImageDraw.Draw(img)
    face, face_d, face_l = hexc('a87a4c'), hexc('6e4a2c'), hexc('c89a64')
    lip, lip_d = hexc('6cbc4c'), hexc('3e8a3a')
    cells = ledge_cells(m) | {(30, 25)}
    for (x, y) in cells:
        x0, y0 = x * T, y * T
        rect(d, x0, y0 + 8, T, 6, lip)                       # the grass lip
        hline(d, x0, y0 + 8, T, P['grass_l'])
        for k in range(0, T, 8):                             # scalloped edge
            ellipse(d, x0 + k - 1, y0 + 10, 10, 7, lip)
            d.point((x0 + k + 3, y0 + 16), fill=lip_d)
        rect(d, x0, y0 + 15, T, 11, face)                   # the earth drop
        hline(d, x0, y0 + 15, T, face_l)
        for k in range(0, T, 6):
            r = rng('ledge', x, y, k)
            vline(d, x0 + k + r.randint(0, 4), y0 + 17 + r.randint(0, 2), r.randint(3, 6), face_d)
        hline(d, x0, y0 + 14, T, lip_d)
        rect(d, x0, y0 + 26, T, 2, face_d)
        rect(d, x0, y0 + 28, T, 3, shade(P['grass'], 0.74))  # shadow on the grass below
        for side in (-1, 1):                                  # rounded ends
            if (x + side, y) not in cells:
                ex = x0 - 2 if side < 0 else x0 + T - 6
                ellipse(d, ex, y0 + 8, 8, 21, lip)
                vline(d, ex + (1 if side < 0 else 6), y0 + 12, 14, lip_d)


def paint_hill(img, kind):
    """The grassy hill north-east of the stream: a raised top with a stone cliff face and the Lower Hollow cave."""
    d = ImageDraw.Draw(img)
    cells = {c for c, k in kind.items() if k == 'hill'}
    top, top_l, top_d = hexc('90d860'), hexc('b2ea84'), hexc('5aa648')
    rock, rock_d, rock_l = hexc('9a8a6c'), hexc('5c4e3c'), hexc('bcac8a')
    for (x, y) in cells:
        rect(d, x * T, y * T, T, T, top)
        r = rng('hilltop', x, y)
        for _ in range(r.randint(2, 4)):                         # the same grass tufts as the rest of the route
            px, py = x * T + r.randint(3, 24), y * T + r.randint(4, 24)
            for ox, oy in ((0, 2), (1, 1), (2, 2), (3, 0), (4, 2)):
                d.point((px + ox, py + oy), fill=top_d)
            d.point((px + 3, py + 1), fill=top_l)
        if r.random() < 0.18:
            fx, fy = x * T + r.randint(6, 22), y * T + r.randint(6, 20)
            for ox, oy in ((0, 0), (4, 2), (2, -3)):
                d.point((fx + ox, fy + oy), fill=hexc('fff6e0'))
    for (x, y) in cells:
        x0, y0 = x * T, y * T
        if (x, y + 1) not in cells:                              # south face: a stone cliff
            rect(d, x0, y0 + 4, T, 28, rock)
            for row in range(3):
                for k in range(-6, T, 12):
                    off = (row % 2) * 6
                    bx = x0 + k + off
                    rr = rng('cliff', x, y, row, k)
                    c = rock_l if rr.random() < 0.6 else rock
                    rect(d, max(x0, bx), y0 + 6 + row * 9, min(10, x0 + T - max(x0, bx)), 7, c)
                    hline(d, max(x0, bx), y0 + 13 + row * 9, min(10, x0 + T - max(x0, bx)), rock_d)
            rect(d, x0, y0 + 2, T, 3, top_d)
            hline(d, x0, y0 + 1, T, top_l)
        if (x - 1, y) not in cells:                              # west side: a rock edge going down
            rect(d, x0, y0, 5, T, rock)
            vline(d, x0, y0, T, rock_d)
            vline(d, x0 + 5, y0, T, top_d)
        if (x, y - 1) not in cells:                              # north rim
            hline(d, x0, y0, T, top_d)
            hline(d, x0, y0 + 1, T, top_l)
    # the cave: a dark arch in the cliff
    cx = (CAVE[0][0] + CAVE[1][0] + 1) * T // 2
    yb = CAVE[0][1] * T + T
    d.rounded_rectangle([cx - 19, yb - 27, cx + 19, yb + 2], radius=15, fill=rock_d)
    d.rounded_rectangle([cx - 16, yb - 24, cx + 16, yb + 2], radius=13, fill=hexc('1c1a22'))
    rect(d, cx - 16, yb - 6, 32, 8, hexc('2c2832'))


def paint_bridge(img):
    """A wooden footbridge over the stream with rope rails and posts at both ends."""
    d = ImageDraw.Draw(img)
    x0, x1 = BRIDGE['x0'] * T, (BRIDGE['x1'] + 1) * T
    y0, y1 = BRIDGE['y0'] * T + 4, (BRIDGE['y1'] + 1) * T - 4
    rect(d, x0, y1, x1 - x0, 5, (30, 60, 90, 120))               # shadow on the water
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


def compose(t, kind, m):
    ground = mt.draw_ground(t)
    paint_forest_floor(ground, kind)
    paint_clearing(ground, None)
    paint_hill(ground, kind)
    paint_ledges(ground, m)
    paint_bridge(ground)
    above = new(mt.PW, mt.PH)
    shadows = new(mt.PW, mt.PH)
    gd = ImageDraw.Draw(shadows)
    for o in t.objs:
        x, y = o['x'] * T, o['y'] * T
        if o['kind'] == 'tree':
            gd.ellipse([x + 4, y + 40, x + 62, y + 66], fill=(20, 60, 30, 70))
        elif o['kind'] == 'building':
            gd.rectangle([x + 6, y + o['h'] * T, x + o['w'] * T - 2, y + o['h'] * T + 5], fill=(20, 50, 30, 60))
        elif o['kind'] in ('rock', 'bush', 'barrel', 'small_pine', 'pedestal', 'tablet'):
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
        over = fy - iy                       # the part above the footprint hangs over people standing behind it
        if over > max(0, -iy) and o['kind'] in ('tree', 'building', 'small_pine', 'pedestal', 'tablet', 'sign'):
            part = img.crop((0, max(0, -iy), img.width, over))
            if ix < 0:
                part = part.crop((-ix, 0, part.width, part.height))
            above.alpha_composite(part, (gx, gy))
    return ground, above


def main():
    m, blocked, terrain = load()
    t, kind = build(m, blocked, terrain)
    place(t, kind, m['width'], m['height'])
    ground, above = compose(t, kind, m)
    assert ground.size == (m['width'] * T, m['height'] * T)
    ground.save(os.path.join(OUT, 'legacy_route1_day_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'route1_lower_above.png'), optimize=True)
    mt.tall_grass_tile(front_only=True).save(os.path.join(OUT, 'grass_front_route1.png'))
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    prev.resize((prev.width // 2, prev.height // 2), Image.LANCZOS).save(os.path.join(ROOT, 'tools', 'preview', 'route1_full.png'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'route1_full_1x.png'))
    counts = {}
    for o in t.objs:
        counts[o['kind']] = counts.get(o['kind'], 0) + 1
    print('route1 redrawn:', counts)


if __name__ == '__main__':
    main()
