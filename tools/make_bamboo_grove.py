"""The Bamboo Grove: a small wild area east of Kogane Crossing, home of the Shinobi heroes.

    python tools/make_bamboo_grove.py

Lays out the grove (walk grid, tall grass, the stream and every object) and draws it in the same pixel style as
Kogane (tools/make_town.py ground, Route 1's tall grass, Kogane's soft water), with the owner's Gemini pack 7 pieces
on top: bamboo clumps for the forest walls, rocks, training posts, a target tree, a roadside jizo shrine, a stone
lantern, an arched bridge and a ring of stones (cut out by tools/use_gemini_pack_7.py into tools/art/props/bg_*.png).

Writes:
  data/maps/kogane_bamboo_grove.json   (keeps any later hand edits to people, signs and pickups)
  assets/overworld/route1_destinations/kogane_bamboo_grove_ground.png and _above.png
  tools/preview/bamboo_grove_full.png (+ _1x)
"""
import json
import os
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import make_kogane_art as kg
import gemini_props as gp
from pixelart import hexc, shade, mix, new, rect, ellipse, rng

ROOT = r1.ROOT
MAP = os.path.join(ROOT, 'data', 'maps', 'kogane_bamboo_grove.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
RES = 'res://assets/overworld/route1_destinations/'
PROPS = os.path.join(ROOT, 'tools', 'art', 'props')
T = 32
W, H = 40, 30
P = mt.P

# ------------------------------------------------------------------ layout (cells)
OPEN = [(0, 13, 9, 16),        # the way in from Kogane (x0, y0, x1, y1 inclusive)
        (3, 5, 14, 25),        # the west glade
        (10, 8, 23, 22),       # the middle of the grove
        (15, 2, 21, 8),        # the shrine nook at the top
        (26, 6, 37, 24),       # the training clearing over the stream
        (8, 19, 22, 26)]       # the south meadow
STREAM = (24, 25)              # two columns of water, top edge to bottom edge, bending gently (stream_x)
PATHS = [(0, 14, 29, 15),      # the trail from Kogane, over the bridge to the training clearing
         (17, 4, 18, 13)]      # up to the shrine
BRIDGE = (23, 14, 26, 15)      # walkable cells on the bridge (the water under it is still drawn)
CLEARING = (30, 12, 34, 17)    # packed earth inside the ring of stones (a round patch inside this box)
# tall grass: rounded patches inside these boxes, with ragged edges
GRASS = [(4, 6, 9, 11), (4, 17, 10, 23), (13, 21, 21, 26), (28, 18, 36, 24), (30, 6, 37, 11),
         (12, 8, 15, 12), (19, 9, 22, 12)]
ENTRANCE = [(0, 14), (0, 15)]
SPAWN = [1, 14, 'right']

# objects: (kind, x, y, w, h)  footprint cells are blocked; the picture stands on the footprint's bottom edge
OBJECTS = [
    ('bg_jizo', 17, 3, 2, 1), ('bg_stone_lantern', 15, 4, 1, 1), ('bg_stone_lantern', 20, 4, 1, 1),
    ('bg_rope_post', 29, 10, 1, 1), ('bg_dummy', 35, 12, 1, 1), ('bg_stumps', 35, 16, 2, 1),
    ('bg_target_tree', 36, 19, 1, 1), ('bg_rails', 26, 8, 2, 1),
    ('bg_boulder', 5, 13, 2, 1), ('bg_boulder', 36, 6, 2, 1), ('bg_rock', 21, 7, 1, 1), ('bg_rock', 13, 25, 1, 1),
    ('bg_rock', 27, 22, 1, 1), ('bg_fallen_bamboo', 11, 17, 2, 1), ('bg_shoots', 8, 16, 1, 1),
    ('bg_shoots', 22, 20, 1, 1), ('bg_shoots', 37, 15, 1, 1),
    # little islands of bamboo out in the open, so the glades aren't one big lawn
    ('bg_bamboo', 13, 16, 1, 1), ('bg_bamboo_thin', 14, 16, 1, 1), ('bg_bamboo', 21, 17, 1, 1),
    ('bg_bamboo_thin', 27, 16, 1, 1), ('bg_bamboo', 12, 5, 1, 1), ('bg_bamboo_thin', 33, 24, 1, 1),
    ('bg_bamboo', 16, 23, 1, 1),
]
# picture height in pixels for each kind (the width follows the picture's own shape)
HEIGHT = {'bg_jizo': 50, 'bg_stone_lantern': 54, 'bg_rope_post': 58, 'bg_dummy': 60, 'bg_stumps': 46,
          'bg_target_tree': 86, 'bg_rails': 40, 'bg_boulder': 44, 'bg_rock': 34, 'bg_fallen_bamboo': 26,
          'bg_shoots': 32, 'bg_bamboo': 84, 'bg_bamboo_thin': 80, 'bg_bridge': 92, 'bg_stone_ring': 92}
TALL_OBJECTS = {'bg_jizo', 'bg_stone_lantern', 'bg_rope_post', 'bg_dummy', 'bg_target_tree', 'bg_stumps', 'bg_bamboo',
                'bg_bamboo_thin', 'bg_boulder'}   # the part above the footprint hangs over people standing behind

SIGNS = [('grove_jizo', [(17, 3), (18, 3)])]
NPCS = [dict(id='grove_hana', sprite='student', x=31, y=11, facing='down', move='look')]
PICKUPS = [dict(id='grove_shrine_ether', x=20, y=6, item='ether',
                texture='res://assets/overworld/route1/pickup_ether_32x32.png',
                lines=['Someone left an Ether at the foot of the lantern, like an offering.']),
           dict(id='grove_meadow_revive', x=9, y=25, item='revive_shard',
                texture='res://assets/overworld/route1/pickup_revive_shard_32x32.png',
                lines=['A Revive Shard, half buried in the leaves at the edge of the grass.'])]


def cells(rects):
    out = set()
    for x0, y0, x1, y1 in rects:
        out |= {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}
    return out


def stream_x(y):
    """The stream's left column on row y: it bends a cell left or right, but runs straight under the bridge."""
    if 12 <= y <= 17:
        return STREAM[0]
    import math
    return STREAM[0] + round(math.sin(y * 0.33 + 0.8) * 1.2)


def blob(box, seed):
    """The cells of a rounded patch filling box, with a ragged rim."""
    x0, y0, x1, y1 = box
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    rx, ry = (x1 - x0) / 2 + 0.5, (y1 - y0) / 2 + 0.5
    out = set()
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d <= 0.78 + rng(seed, x, y).random() * 0.4:
                out.add((x, y))
    return out


def layout():
    """The walk grid: open ground with a ragged bamboo edge, the stream, paths, tall grass and object footprints."""
    open_ = cells(OPEN)
    water = {(stream_x(y) + k, y) for k in range(2) for y in range(H)}
    path = cells(PATHS)
    bridge = cells([BRIDGE])
    clearing = blob(CLEARING, 'grove_clear') | {(x, y) for x in range(CLEARING[0] - 1, CLEARING[0] + 1) for y in (14, 15)}
    keep = path | bridge | clearing | {c for c in cells(PATHS) for c in [(c[0], c[1] - 1), (c[0], c[1] + 1)]}
    # a ragged edge: some cells on the rim of the open area become bamboo too (never next to the paths)
    rim = {c for c in open_ if any((c[0] + dx, c[1] + dy) not in open_ for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    for c in sorted(rim):
        if c not in keep and c[0] > 0 and rng('grove_rim', *c).random() < 0.35:
            open_.discard(c)
    walk = (open_ - water) | bridge
    footprint = {}
    for kind, x, y, w, h in OBJECTS:
        for cy in range(y, y + h):
            for cx in range(x, x + w):
                assert (cx, cy) in walk and (cx, cy) not in path, (kind, cx, cy)
                assert (cx, cy) not in footprint, (kind, cx, cy)
                footprint[(cx, cy)] = kind
    for (sx, sy) in [c for _, cs in SIGNS for c in cs]:
        assert footprint.get((sx, sy)) == 'bg_jizo'
    walk -= set(footprint)
    # whatever the ragged edge cut off from the entrance becomes bamboo too
    seen, todo = set(ENTRANCE), deque(ENTRANCE)
    while todo:
        x, y = todo.popleft()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n in walk and n not in seen:
                seen.add(n)
                todo.append(n)
    walk = seen
    grass = set()
    for i, box in enumerate(GRASS):
        grass |= blob(box, 'grove_grass%d' % i)
    grass = grass & walk - path - clearing
    return walk, water, path | bridge | clearing, grass, footprint


def write_map(walk, water, path, grass, footprint):
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    blocked, terrain = [], []
    for y in range(H):
        blocked.append(''.join('.' if (x, y) in walk else '#' for x in range(W)))
        terrain.append(''.join('~' if (x, y) in water and (x, y) not in path else '=' if (x, y) in path
                               else ',' if (x, y) in grass else '.' for x in range(W)))
    m = dict(
        id='kogane_bamboo_grove', name='Bamboo Grove', width=W, height=H, tile=T, indoor=False,
        music='kogane_crossing', ambience='route1_stream_wind',
        ground=RES + 'kogane_bamboo_grove_ground.png', above=RES + 'kogane_bamboo_grove_above.png',
        blocked=blocked, terrain=terrain,
        warps=[dict(x=x, y=y, kind='step', to='kogane_crossing', spawn='from_grove', quiet=True) for x, y in ENTRANCE],
        spawns={'entrance': SPAWN},
        signs=[dict(id=sid, cells=[list(c) for c in cs]) for sid, cs in SIGNS],
        npcs=[dict(n) for n in NPCS], pickups=[dict(p) for p in PICKUPS], counters=[],
    )
    for k in ('npcs', 'signs', 'pickups', 'music', 'ambience'):
        if k in old:                      # later hand edits win
            m[k] = old[k]
    with open(MAP, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(m, f, indent=1, ensure_ascii=False)
        f.write('\n')
    return m


# ------------------------------------------------------------------ drawing

def prop(kind, flip=False, dim=1.0):
    im = Image.open(os.path.join(PROPS, kind + '.png')).convert('RGBA')
    h = HEIGHT[kind]
    out = gp.shrink(im, (max(1, round(im.width * h / im.height)), h))
    if flip:
        out = out.transpose(Image.FLIP_LEFT_RIGHT)
    if dim != 1.0:
        a = np.array(out).astype(float)
        a[..., :3] *= dim
        out = Image.fromarray(a.clip(0, 255).astype('uint8'), 'RGBA')
    return out


def town_grid(walk, water, path, grass):
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    kg.W, kg.H = W, H
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            c = (x, y)
            t.t[y][x] = '~' if c in water else '=' if c in path else '.'
    r1.TALL.clear()
    r1.TALL.update(grass)
    return t


def paint_tall_grass(img):
    """Route 1's tall grass (same blades and colours), with rounder, softer patch edges than its tile-shaped ones."""
    if not r1.TALL:
        return
    m = np.zeros((H, W), bool)
    for (x, y) in r1.TALL:
        m[y, x] = True
    mask = mt.to_px(m, 10) & mt.morph(mt.to_px(m, 0), 6, True)
    rim = mask & ~mt.morph(mask, 2, False)
    arr = np.array(img)
    arr[mask] = hexc('4c9c44')
    arr[rim] = hexc('2e6a30')
    img.paste(Image.fromarray(arr, 'RGBA'))
    layer = new(img.width, img.height)
    d = ImageDraw.Draw(layer)
    cols = r1.tall_grass_cols()
    for (x, y) in sorted(r1.TALL, key=lambda c: (c[1], c[0])):
        for row in range(3):
            r = rng('tg', x, y, row)
            for k in range(3):
                cx = x * T + 5 + k * 11 + (row % 2) * 5 + r.randint(-1, 1)
                r1._clump(d, cx, y * T + 11 + row * 10, r, cols)
    lay = np.array(layer)
    keep = mt.morph(mask, 2, False) & (lay[:, :, 3] > 0)
    arr = np.array(img)
    arr[keep] = lay[keep]
    img.paste(Image.fromarray(arr, 'RGBA'))


def shade_floor(img, walk, water):
    """Deep shade under the bamboo, fading softly into the open grass."""
    mask = Image.new('L', img.size, 0)
    md = ImageDraw.Draw(mask)
    for y in range(H):
        for x in range(W):
            if (x, y) not in walk and (x, y) not in water:
                md.rectangle([x * T, y * T, x * T + T - 1, y * T + T - 1], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(10))
    arr = np.array(img).astype(float)
    a = np.array(mask).astype(float)[..., None] / 255.0 * 0.62
    floor = np.array(hexc('24502c')[:3], float)
    arr[..., :3] = arr[..., :3] * (1 - a) + floor * a
    img.paste(Image.fromarray(arr.clip(0, 255).astype('uint8'), 'RGBA'))


def bamboo_spots(walk, water, footprint):
    """One bamboo clump per wall cell, alternating thick and thin, nudged and flipped so the wall doesn't repeat.
    Clumps deeper in the wall are darker, so the edge reads as the front of a thick forest."""
    wall = [(x, y) for y in range(H) for x in range(W)
            if (x, y) not in walk and (x, y) not in water and (x, y) not in footprint]
    dist = {}
    for (x, y) in wall:
        dist[(x, y)] = min(abs(x - wx) + abs(y - wy) for wx, wy in walk) if walk else 9
    spots = []
    for (x, y) in wall:
        r = rng('bamboo', x, y)
        kind = 'bg_bamboo' if r.random() < 0.55 else 'bg_bamboo_thin'
        dim = 1.0 if dist[(x, y)] <= 1 else 0.86 if dist[(x, y)] == 2 else 0.74
        spots.append(dict(kind=kind, x=x, y=y, w=1, h=1, flip=r.random() < 0.5, dim=dim,
                          dx=r.randint(-7, 7), dy=r.randint(-3, 4)))
    return spots


def paint_clearing(img):
    """The packed-earth training circle and its ring of stones."""
    ring = prop('bg_stone_ring')
    x0, y0, x1, y1 = CLEARING
    cx, cy = (x0 + x1 + 1) * T // 2, (y0 + y1 + 1) * T // 2
    big = ring.resize((ring.width * 3 // 2, ring.height * 3 // 2), Image.NEAREST) if ring.width < 100 else ring
    img.alpha_composite(big, (cx - big.width // 2, cy - big.height // 2))


def paint_bridge(ground, above):
    br = prop('bg_bridge')
    x0, y0, x1, y1 = BRIDGE
    cx = (x0 + x1 + 1) * T // 2
    bottom = (y1 + 1) * T + 10
    ground.alpha_composite(br, (cx - br.width // 2, bottom - br.height))


def draw(walk, water, path, grass, footprint):
    t = town_grid(walk, water, path, grass)
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    kg.smooth_water(ground, t)
    paint_tall_grass(ground)
    shade_floor(ground, walk, water)
    paint_clearing(ground)
    above = new(W * T, H * T)
    paint_bridge(ground, above)
    things = bamboo_spots(walk, water, footprint)
    for kind, x, y, w, h in OBJECTS:
        r = rng('gobj', kind, x, y)
        things.append(dict(kind=kind, x=x, y=y, w=w, h=h, flip=kind not in ('bg_jizo',) and r.random() < 0.5,
                           dim=1.0, dx=0, dy=0))
    shadows = new(W * T, H * T)
    sd = ImageDraw.Draw(shadows)
    for o in things:
        if o['kind'].startswith('bg_bamboo'):
            continue
        x, y = o['x'] * T, o['y'] * T
        sd.ellipse([x + 3, y + 22, x + o['w'] * T - 3, y + 34], fill=(16, 44, 24, 70))
    ground.alpha_composite(shadows)
    for o in sorted(things, key=lambda o: (o['y'] + o['h'], o['x'])):
        img = prop(o['kind'], o['flip'], o['dim'])
        fx, fy = o['x'] * T, o['y'] * T
        fw, fh = o['w'] * T, o['h'] * T
        ix = fx + (fw - img.width) // 2 + o['dx']
        iy = fy + fh - img.height + 2 + o['dy']
        layer = new(W * T, H * T)
        layer.paste(img, (ix, iy), img)
        ground.alpha_composite(layer)
        over = fy - iy                        # rows above the footprint hang over people behind the object
        if over > 0 and o['kind'] in TALL_OBJECTS:
            top = layer.crop((0, 0, W * T, max(0, fy)))
            above.alpha_composite(top, (0, 0))
    return ground, above


def main():
    walk, water, path, grass, footprint = layout()
    m = write_map(walk, water, path, grass, footprint)
    ground, above = draw(walk, water, path, grass, footprint)
    ground.save(os.path.join(OUT, 'kogane_bamboo_grove_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'kogane_bamboo_grove_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev.resize((prev.width // 2, prev.height // 2), Image.LANCZOS).save(
        os.path.join(ROOT, 'tools', 'preview', 'bamboo_grove_full.png'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'bamboo_grove_full_1x.png'))
    print('bamboo grove: %d walkable cells, %d tall grass, %d objects' % (len(walk), len(grass), len(OBJECTS)))
    return m


if __name__ == '__main__':
    main()
