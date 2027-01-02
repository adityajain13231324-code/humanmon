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
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, shade_rect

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
SHRINE = dict(cx=8 * T, cy=6 * T + 12, rx=150, ry=86)   # the round stone dais the six pedestals stand on
SHRINE_LANTERNS = [(4, 8), (5, 8)]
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


# worn dirt trails (drawn like the main path): to the cave, and from the main trail into the pedestal clearing
TRAILS = [(39, 13), (40, 13), (40, 14), (40, 15), (40, 16), (40, 17), (40, 18)] + \
         [(x, 10) for x in range(12, 20)] + [(x, 9) for x in range(9, 13)]
TALL = set()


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
            t.t[y][x] = {':': '=', '~': '~'}.get(c, '.')     # tall grass is painted later (paint_tall_grass)
            if c == ',' and blocked[y][x] == '.':
                TALL.add((x, y))
    for x in range(BRIDGE['x0'], BRIDGE['x1'] + 1):          # the bridge is drawn on top: water under the span only
        for y in range(BRIDGE['y0'], BRIDGE['y1'] + 1):
            t.t[y][x] = '~' if 31 <= x <= 34 else '.'
    for (x, y) in FLOWERS:
        if walk(x, y) and t.t[y][x] == '.' and (x, y) not in TALL:
            t.t[y][x] = '*'
    for (x, y) in TRAILS:
        if walk(x, y) and (x, y) not in TALL:
            t.t[y][x] = '='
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
    for (x, y) in SHRINE_LANTERNS:         # two stone lanterns on the ring's south-west edge (were pines over the floor)
        if kind.get((x, y)) == 'forest':
            t.obj('shrine_lantern', x, y)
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
    """A carved stone pillar on a stepped plinth, with three claws holding a cut gem. The gem's centre stays where
    scripts/overworld/pedestal_glow.gd draws the awake glow (8 px above the pedestal's tile)."""
    H = T + 24
    img = new(w * T, H)
    d = ImageDraw.Draw(img)
    cx = w * T // 2
    st, sd, sdd, sl = hexc('bdb8a8'), hexc('8f8a7b'), hexc('6c685c'), hexc('e2ddcc')
    gy = H - 40                                      # gem centre in this picture
    # plinth: two steps
    rect(d, cx - 15, H - 9, 30, 8, sd)
    hline(d, cx - 15, H - 9, 30, st)
    hline(d, cx - 14, H - 2, 28, sdd)
    rect(d, cx - 12, H - 14, 24, 6, st)
    hline(d, cx - 12, H - 14, 24, sl)
    hline(d, cx - 12, H - 9, 24, sdd)
    # column with carved grooves, lit from the left
    rect(d, cx - 8, gy + 14, 16, H - 14 - (gy + 14), st)
    vline(d, cx - 8, gy + 14, H - 14 - (gy + 14), sl)
    vline(d, cx + 7, gy + 14, H - 14 - (gy + 14), sd)
    for gx in (cx - 4, cx, cx + 4):
        vline(d, gx, gy + 17, H - 20 - (gy + 17), sd)
        vline(d, gx - 1, gy + 17, H - 20 - (gy + 17), sl)
    # a band of the Stone's colour round the column (the "socket" it belongs to)
    rect(d, cx - 8, gy + 20, 16, 2, shade(col, 0.55))
    hline(d, cx - 8, gy + 20, 16, shade(col, 0.8))
    # capital
    rect(d, cx - 11, gy + 10, 22, 5, st)
    hline(d, cx - 11, gy + 10, 22, sl)
    hline(d, cx - 11, gy + 14, 22, sdd)
    # three claws holding the gem
    for x0, x1 in ((cx - 9, cx - 6), (cx + 6, cx + 9)):
        d.polygon([(x0, gy + 10), (x1, gy + 10), (x1 - (1 if x0 < cx else -1), gy + 2)], fill=sd)
    rect(d, cx - 1, gy + 7, 3, 4, sd)
    # the gem: a cut stone with a light top facet, two side facets and a dark point
    dk, md, lt = shade(col, 0.52), shade(col, 0.85), shade(col, 1.35)
    d.polygon([(cx, gy - 10), (cx - 8, gy - 2), (cx - 6, gy + 6), (cx, gy + 9), (cx + 6, gy + 6), (cx + 8, gy - 2)], fill=md)
    d.polygon([(cx, gy - 10), (cx - 8, gy - 2), (cx, gy - 1)], fill=lt)              # top-left facet
    d.polygon([(cx, gy - 10), (cx + 8, gy - 2), (cx, gy - 1)], fill=col)             # top-right facet
    d.polygon([(cx + 8, gy - 2), (cx + 6, gy + 6), (cx, gy + 9), (cx, gy - 1)], fill=dk)  # shaded right side
    d.polygon([(cx - 8, gy - 2), (cx - 6, gy + 6), (cx, gy + 9), (cx, gy - 1)], fill=md)
    hline(d, cx - 7, gy - 2, 15, shade(col, 1.15))                                     # the girdle
    rect(d, cx - 4, gy - 6, 2, 2, (255, 255, 255, 230))                                 # glint
    d.point((cx + 3, gy + 3), fill=shade(col, 1.6))
    return outline(img)


def obj_shrine_lantern():
    """A small stone lantern (moss on the cap) at the edge of the pedestal ring."""
    img = new(T, T + 22)
    d = ImageDraw.Draw(img)
    st, sd, sl, sdd = hexc('b4af9f'), hexc('878274'), hexc('d8d3c2'), hexc('66625a')
    cx, H = 16, T + 22
    rect(d, cx - 8, H - 6, 16, 5, sd)
    hline(d, cx - 8, H - 6, 16, st)
    rect(d, cx - 3, H - 18, 6, 12, st)
    vline(d, cx - 3, H - 18, 12, sl)
    vline(d, cx + 2, H - 18, 12, sd)
    rect(d, cx - 7, H - 24, 14, 6, sd)              # the light box
    rect(d, cx - 4, H - 23, 8, 4, hexc('3a3228'))
    rect(d, cx - 3, H - 22, 6, 2, hexc('f2c46a'))     # a faint flame inside
    d.polygon([(cx - 11, H - 24), (cx + 11, H - 24), (cx + 6, H - 30), (cx - 6, H - 30)], fill=st)   # cap
    hline(d, cx - 11, H - 24, 22, sdd)
    hline(d, cx - 6, H - 30, 12, sl)
    rect(d, cx - 2, H - 33, 4, 3, st)
    rect(d, cx - 6, H - 29, 5, 2, hexc('7cae5a'))     # moss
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
    if o['kind'] == 'shrine_lantern':
        return obj_shrine_lantern()
    return mt.render_obj(t, o)


# ================================================================== ground extras

def paint_meadow(img, t):
    """Breaks up the open grass the way Hopewell's meadow does: soft darker patches, tiny flower clusters, pebbles
    and clover. Only plain grass pixels are touched, so paths, water and edges stay clean."""
    arr = np.array(img)
    base = np.all(arr[:, :, :3] == np.array(P['grass'][:3]), axis=2)
    layer = new(img.width, img.height)
    d = ImageDraw.Draw(layer)
    patch = mix(P['grass'], P['grass_d'], 0.28)
    for y in range(mt.H):
        for x in range(mt.W):
            if t.t[y][x] != '.' or (x, y) in TALL:
                continue
            r = rng('meadow', x, y)
            x0, y0 = x * T, y * T
            roll = r.random()
            if roll < 0.22:                                       # a soft darker patch with a dithered rim
                w, h = r.randint(12, 22), r.randint(8, 13)
                px, py = x0 + r.randint(0, T - w), y0 + r.randint(0, T - h)
                ellipse(d, px, py, w, h, patch)
                for k in range(0, w, 2):
                    d.point((px + k, py - 1 + (k // 2) % 2), fill=patch)
                    d.point((px + k + 1, py + h + (k // 2) % 2), fill=patch)
            elif roll < 0.34:                                     # a tiny flower cluster
                col = [hexc('fff6e0'), hexc('f8e070'), hexc('f4a0b8'), hexc('b8c8f8')][r.randint(0, 3)]
                fx, fy = x0 + r.randint(6, 22), y0 + r.randint(8, 22)
                for ox, oy in ((0, 0), (3, 2), (-2, 3), (2, -2)):
                    d.point((fx + ox, fy + oy + 1), fill=P['grass_d'])
                    d.point((fx + ox, fy + oy), fill=col)
            elif roll < 0.40:                                     # pebbles
                px, py = x0 + r.randint(5, 22), y0 + r.randint(8, 24)
                ellipse(d, px, py, 5, 4, hexc('8e9088'))
                d.point((px + 1, py + 1), fill=hexc('c4c6bc'))
                ellipse(d, px + 6, py + 2, 3, 3, hexc('a2a49c'))
            elif roll < 0.50:                                     # clover
                px, py = x0 + r.randint(6, 22), y0 + r.randint(6, 22)
                for ox, oy in ((0, 0), (2, 0), (1, -1), (1, 1)):
                    d.point((px + ox, py + oy), fill=P['grass_l'])
                d.point((px + 1, py), fill=P['grass_hi'])
    lay = np.array(layer)
    m = base & (lay[:, :, 3] > 0)
    arr[m] = lay[m]
    img.paste(Image.fromarray(arr, 'RGBA'))


def _clump(d, cx, base_y, r, cols):
    """One clump of tall grass: 3-5 blades of different heights, darker at the back."""
    dark, mid, light = cols
    n = r.randint(3, 5)
    for i in range(n):
        bx = cx + (i - n // 2) * 3 + r.randint(-1, 1)
        h = r.randint(9, 15)
        lean = r.randint(-2, 2)
        d.polygon([(bx - 2, base_y), (bx + lean, base_y - h), (bx + 2, base_y)], fill=mid if i % 2 else light)
        d.line([(bx + lean, base_y - h), (bx + 2, base_y)], fill=dark)
    hline(d, cx - 7, base_y, 14, dark)


def tall_grass_cols():
    return (hexc('357a34'), hexc('5aae4c'), hexc('8ad866'))


def paint_tall_grass(img):
    """Route 1's tall grass: rounded patches with a dark rim, filled with clumps of blades of mixed heights."""
    if not TALL:
        return
    m = np.zeros((mt.H, mt.W), bool)
    for (x, y) in TALL:
        m[y, x] = True
    mask = mt.to_px(m, 4)
    rim = mask & ~mt.morph(mask, 2, False)
    arr = np.array(img)
    arr[mask] = hexc('4c9c44')
    arr[rim] = hexc('2e6a30')
    img.paste(Image.fromarray(arr, 'RGBA'))
    layer = new(img.width, img.height)
    d = ImageDraw.Draw(layer)
    cols = tall_grass_cols()
    for (x, y) in sorted(TALL, key=lambda c: (c[1], c[0])):
        for row in range(3):
            r = rng('tg', x, y, row)
            for k in range(3):
                cx = x * T + 5 + k * 11 + (row % 2) * 5 + r.randint(-1, 1)
                _clump(d, cx, y * T + 11 + row * 10, r, cols)
    lay = np.array(layer)
    keep = mask & (lay[:, :, 3] > 0)
    arr = np.array(img)
    arr[keep] = lay[keep]
    img.paste(Image.fromarray(arr, 'RGBA'))


def grass_front_tile():
    """The blades drawn over a person's legs while they stand in tall grass (the lower rows of the clumps)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    cols = tall_grass_cols()
    for k in range(3):
        _clump(d, 5 + k * 11, 31, rng('tgf', k), cols)
    mask = new(T, T)
    rect(ImageDraw.Draw(mask), 0, 17, T, T - 17, (255, 255, 255, 255))
    out = new(T, T)
    out.paste(img, (0, 0), mask)
    return out


def paint_forest_floor(img, kind):
    """Under the trees the grass is in shade, so the tree wall reads as one dense forest. The shade is blurred, so
    it fades out towards the open grass instead of stopping in hard tile squares."""
    from PIL import ImageFilter
    floor, floor_d = mix(P['grass_d'], P['grass'], 0.78), mix(P['grass_d'], P['grass'], 0.4)
    mask = Image.new('L', img.size, 0)
    md = ImageDraw.Draw(mask)
    marks = []
    for (x, y), k in kind.items():
        near = [kind.get((x + dx, y + dy), 'edge' if not (0 <= x + dx < 48 and 0 <= y + dy < 36) else 'open')
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        if k == 'forest' and 'open' not in near:
            md.rectangle([x * T, y * T, x * T + T - 1, y * T + T - 1], fill=255)
            r = rng('ff', x, y)
            for _ in range(3):
                marks.append((x * T + r.randint(2, 26), y * T + r.randint(2, 26)))
    mask = mask.filter(ImageFilter.GaussianBlur(9))
    # only grass is shaded (paths, water, ledges painted earlier keep their colour)
    arr = np.array(img)
    grassy = np.all(np.abs(arr[:, :, :3].astype(int) - np.array(P['grass'][:3])) < 40, axis=2)
    a = (np.array(mask).astype(float) / 255.0) * grassy
    arr[:, :, :3] = (arr[:, :, :3] * (1 - a[..., None]) + np.array(floor[:3]) * a[..., None]).astype(np.uint8)
    img.paste(Image.fromarray(arr))
    d = ImageDraw.Draw(img)
    for px, py in marks:
        hline(d, px, py, 3, floor_d)


def paint_clearing(img, blocked):
    """The six-pedestal shrine: a round stone dais of curved flagstones in three rings, a carved medallion with a
    hexagon of six sockets in the middle, and an engraved channel from the medallion to each pedestal, inlaid with that
    Stone's colour. Moss in the joints, grass creeping over a slightly broken rim."""
    cx, cy, rx, ry = SHRINE['cx'], SHRINE['cy'], SHRINE['rx'], SHRINE['ry']
    x0, y0 = int(cx - rx - 4), int(cy - ry - 4)
    w, h = int(rx * 2 + 8), int(ry * 2 + 8)
    arr = np.array(img)
    yy, xx = np.mgrid[0:h, 0:w]
    px, py = xx + x0 + 0.5, yy + y0 + 0.5
    u, v = (px - cx) / rx, (py - cy) / ry
    k = np.sqrt(u * u + v * v)
    ang = np.arctan2(v, u)                                   # angle on the (round) dais itself
    rnd = np.random.default_rng(611)
    edge = 1.0 + 0.035 * np.sin(ang * 7 + 1.3) + 0.02 * np.sin(ang * 13)
    inside = k < edge
    # rings and segments -> one id per slab
    ring = np.select([k < 0.30, k < 0.56, k < 0.80], [0, 1, 2], 3)
    segs = np.array([1, 12, 18, 26])[ring]
    off = np.array([0.0, 0.13, 0.0, 0.07])[ring]
    seg = np.floor(((ang / (2 * np.pi)) + 0.5 + off) * segs).astype(int) % segs
    slab = ring * 100 + seg
    joint = np.zeros_like(inside)
    joint[:, :-1] |= slab[:, :-1] != slab[:, 1:]
    joint[:-1, :] |= slab[:-1, :] != slab[1:, :]
    below_joint = np.zeros_like(inside)
    below_joint[1:, :] = joint[:-1, :]
    above_joint = np.zeros_like(inside)
    above_joint[:-1, :] = joint[1:, :]
    # colours
    base = np.array(hexc('bab6a6')[:3], float)
    tone = rnd.uniform(0.93, 1.05, 400)[slab]                # every slab a touch different
    shade_k = 1.0 - 0.10 * np.clip(k - 0.5, 0, 1)            # a little darker towards the rim
    col = base[None, None, :] * (tone * shade_k)[..., None]
    col[ring == 0] = np.array(hexc('a49f8f')[:3], float) * shade_k[ring == 0, None]      # the medallion
    grain = rnd.uniform(-5, 5, (h, w))
    col += grain[..., None]
    col[below_joint & ~joint] += 18                           # lit top edge of each slab
    col[above_joint & ~joint] -= 16                           # shaded bottom edge
    col[joint] = np.array(hexc('7c786a')[:3], float)
    # the medallion: a thin carved ring, a hexagon joining six small sockets, and a round boss in the middle
    carve = np.abs(k - 0.285) < 0.012
    star = np.zeros_like(inside)
    hexpts = [(np.cos(a) * 0.20, np.sin(a) * 0.20) for a in (np.arange(6) * np.pi / 3 + np.pi / 6)]
    for i in range(6):
        (ax, ay), (bx, by) = hexpts[i], hexpts[(i + 1) % 6]
        ex, ey = bx - ax, by - ay
        t = np.clip(((u - ax) * ex + (v - ay) * ey) / (ex * ex + ey * ey), 0, 1)
        dx, dy = (u - ax - t * ex) * rx, (v - ay - t * ey) * ry
        star |= np.sqrt(dx * dx + dy * dy) < 0.9
        star |= np.hypot((u - ax) * rx, (v - ay) * ry) < 2.6        # a socket at each corner
    star |= np.abs(np.hypot(u * rx, v * ry) - 6.5) < 1.0              # the boss
    col[carve | star] = np.array(hexc('6e6a5e')[:3], float)
    # channels to each pedestal, inlaid with the Stone's colour (dim until the Stone wakes; the glow is in the game)
    inlay = np.zeros((h, w, 3))
    has_inlay = np.zeros_like(inside)
    for (gx, gyy), pw, c in PEDESTALS:
        tx, ty = (gx + pw / 2) * T, (gyy + 1) * T - 4             # the foot of the pedestal
        ex, ey = tx - cx, ty - cy
        L = np.hypot(ex, ey)
        ex, ey = ex / L, ey / L
        along = (px - cx) * ex + (py - cy) * ey
        across = np.abs(-(px - cx) * ey + (py - cy) * ex)
        start = 0.31 * np.hypot(ex * rx, ey * ry)
        m = (along > start) & (along < L - 10) & (across < 2.2)
        groove = m & (across >= 1.0)
        mid = m & (across < 1.0)
        col[groove] = np.array(hexc('686458')[:3], float)
        inlay[mid] = np.array(shade(c, 0.62)[:3], float)
        has_inlay |= mid
    col[has_inlay] = inlay[has_inlay]
    # moss in the joints and on the outer ring, a few cracks
    moss_n = rnd.random((h // 6 + 2, w // 6 + 2))
    moss_n = np.kron(moss_n, np.ones((6, 6)))[:h, :w]
    mossy = ((joint | above_joint) & (moss_n > 0.62) & (k > 0.35)) | ((ring == 3) & (moss_n > 0.86) & (rnd.random((h, w)) < 0.5))
    col[mossy] = np.array(hexc('6f9e4e')[:3], float) + rnd.uniform(-8, 12, (int(mossy.sum()), 1))
    # the broken rim: grass shows through a few outer slabs
    gone = (ring == 3) & (rnd.random(400)[slab] < 0.12) & (k > 0.9)
    paint = inside & ~gone & ~(has_inlay & ~inside)
    col = np.clip(col, 0, 255)
    reg = arr[y0:y0 + h, x0:x0 + w]
    reg[paint, :3] = col[paint].astype(np.uint8)
    # a soft dark rim where the stone meets the grass
    rim = (~inside) & (k < edge + 0.03)
    reg[rim, :3] = (reg[rim, :3] * 0.78).astype(np.uint8)
    arr[y0:y0 + h, x0:x0 + w] = reg
    img.paste(Image.fromarray(arr))
    # grass tufts creeping over the rim
    d = ImageDraw.Draw(img)
    r = rng('dais')
    for i in range(70):
        a = r.random() * 2 * np.pi
        kk = 0.93 + r.random() * 0.09
        tx, ty = int(cx + np.cos(a) * rx * kk), int(cy + np.sin(a) * ry * kk)
        for ox, oy in ((0, 2), (1, 1), (2, 2), (3, 0), (4, 2)):
            d.point((tx + ox, ty + oy), fill=P['grass_d'] if i % 3 else P['grass'])


def paint_ledges(img, m):
    """FireRed ledges: the grass bulges into a rounded lip, then an earth drop with a dark base and a shadow on the
    grass below. You hop down over it, never up."""
    d = ImageDraw.Draw(img)
    face, face_d, face_l = hexc('a87a4c'), hexc('6e4a2c'), hexc('c89a64')
    lip, lip_d = hexc('6cbc4c'), hexc('3e8a3a')
    cells = ledge_cells(m) | {(30, 25)}
    for (x, y) in cells:
        x0, y0 = x * T, y * T
        rect(d, x0, y0 + 4, T, 8, lip)                        # the grass lip
        hline(d, x0, y0 + 4, T, P['grass_l'])
        for k in range(0, T, 8):                              # scalloped edge
            ellipse(d, x0 + k - 1, y0 + 7, 10, 8, lip)
            d.point((x0 + k + 3, y0 + 14), fill=lip_d)
        rect(d, x0, y0 + 13, T, 15, face)                    # the earth drop
        hline(d, x0, y0 + 13, T, face_l)
        hline(d, x0, y0 + 12, T, lip_d)
        for k in range(0, T, 5):
            r = rng('ledge', x, y, k)
            vline(d, x0 + k + r.randint(0, 3), y0 + 15 + r.randint(0, 3), r.randint(4, 8), face_d)
            if r.random() < 0.3:
                rect(d, x0 + k + 1, y0 + 20 + r.randint(0, 4), 3, 2, face_l)
        rect(d, x0, y0 + 28, T, 3, face_d)
        rect(d, x0, y0 + 31, T, 5, shade(P['grass'], 0.74))  # shadow on the grass below
        for side in (-1, 1):                                   # rounded ends
            if (x + side, y) not in cells:
                ex = x0 - 3 if side < 0 else x0 + T - 7
                ellipse(d, ex, y0 + 4, 10, 27, lip)
                vline(d, ex + (2 if side < 0 else 7), y0 + 10, 18, lip_d)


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
        if (x, y + 1) not in cells:                              # south face: a stone cliff, a tile and a half tall
            y0 -= 16
            rect(d, x0, y0 + 4, T, 44, rock)
            for row in range(5):
                for k in range(-6, T, 12):
                    off = (row % 2) * 6
                    bx = x0 + k + off
                    rr = rng('cliff', x, y, row, k)
                    c = rock_l if rr.random() < 0.6 else rock
                    rect(d, max(x0, bx), y0 + 6 + row * 9, min(10, x0 + T - max(x0, bx)), 7, c)
                    hline(d, max(x0, bx), y0 + 13 + row * 9, min(10, x0 + T - max(x0, bx)), rock_d)
            rect(d, x0, y0 + 2, T, 3, top_d)
            hline(d, x0, y0 + 1, T, top_l)
            for k in range(0, T, 6):                             # grass hanging over the cliff top
                rect(d, x0 + k, y0 + 4, 4, 2 + (k // 6) % 2, top)
            y0 += 16
        if (x - 1, y) not in cells:                              # west side: a rock face
            rect(d, x0, y0, 9, T, rock)
            for k in range(0, T, 8):
                rect(d, x0 + 1, y0 + k + 1, 6, 5, rock_l)
                hline(d, x0 + 1, y0 + k + 6, 6, rock_d)
            vline(d, x0, y0, T, rock_d)
            vline(d, x0 + 9, y0, T, top_d)
        if (x, y - 1) not in cells:                              # north rim
            hline(d, x0, y0, T, top_d)
            hline(d, x0, y0 + 1, T, top_l)
    # the cave: a dark arch in the cliff
    cx = (CAVE[0][0] + CAVE[1][0] + 1) * T // 2
    yb = CAVE[0][1] * T + T
    d.rounded_rectangle([cx - 20, yb - 36, cx + 20, yb + 2], radius=17, fill=rock_d)
    d.rounded_rectangle([cx - 17, yb - 33, cx + 17, yb + 2], radius=15, fill=hexc('1c1a22'))
    rect(d, cx - 17, yb - 8, 34, 10, hexc('2c2832'))
    for k in (-21, 17):                                          # boulders flanking the mouth
        ellipse(d, cx + k, yb - 10, 8, 10, rock_l)
        ellipse(d, cx + k + 1, yb - 7, 6, 6, rock)
    paint_rockslide(d, cx, yb, hexc('9c9ba4'), hexc('686672'), hexc('c9c8d0'))   # grey fallen stone, like the loose boulders


def paint_rockslide(d, cx, yb, rock, rock_d, rock_l):
    """Fallen boulders that fill the Lower Hollow's mouth, so it reads as closed (owner, 2026-12-18).
    Big stones at the back, smaller ones in front, a few pebbles spilled onto the trail."""
    deep = hexc('3e3c48')
    d.rounded_rectangle([cx - 17, yb - 33, cx + 17, yb + 2], radius=15, fill=deep)   # rubble packed to the roof
    # (x offset, y offset from the cave floor, half width, half height), back to front
    stones = [(-8, -24, 11, 9), (9, -23, 10, 9), (0, -30, 8, 5),
              (-12, -10, 11, 10), (10, -10, 11, 10), (-1, -15, 9, 8),
              (-3, -1, 12, 7), (14, 0, 7, 5), (-17, 0, 6, 5)]
    def blob(x, y, rx, ry, c):
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=c)
    for ox, oy, rx, ry in stones:
        x, y = cx + ox, yb + oy
        blob(x, y + 1, rx + 1, ry + 1, deep)                   # dark outline and contact shadow
        blob(x, y, rx, ry, rock)
        blob(x - rx // 4, y + ry // 3, rx * 3 // 4, ry // 2, rock_d)   # shaded lower half
        blob(x, y - 1, rx - 1, ry - 2, rock)
        blob(x - rx // 3, y - ry // 3, max(2, rx // 2), max(1, ry // 3), rock_l)   # light from the upper left
        d.point((x - rx // 2, y - ry // 2), fill=hexc('eeeef2'))  # one bright glint
    for ox, oy in ((-11, 7), (-3, 9), (6, 8), (14, 6), (1, 12)):   # pebbles on the trail
        ellipse(d, cx + ox - 1, yb + oy - 1, 3, 3, rock_d)
        d.point((cx + ox - 1, yb + oy - 1), fill=rock_l)


def paint_bridge(img):
    """A wooden footbridge over the stream with rope rails and posts at both ends."""
    d = ImageDraw.Draw(img)
    x0, x1 = BRIDGE['x0'] * T, (BRIDGE['x1'] + 1) * T
    y0, y1 = BRIDGE['y0'] * T + 4, (BRIDGE['y1'] + 1) * T - 4
    shade_rect(d, x0, y1, x1 - x0, 5, (30, 60, 90, 120))               # shadow on the water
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
    paint_meadow(ground, t)
    paint_tall_grass(ground)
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
        elif o['kind'] in ('rock', 'bush', 'barrel', 'small_pine', 'pedestal', 'tablet', 'shrine_lantern'):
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
        if over > max(0, -iy) and o['kind'] in ('tree', 'building', 'small_pine', 'pedestal', 'tablet', 'sign', 'shrine_lantern'):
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
    grass_front_tile().save(os.path.join(OUT, 'grass_front_route1.png'))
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
