"""The Kogane Approach: the short walk between the Fork's gatehouse and Kogane Crossing (owner, 2026-12-18).

Before, the gatehouse door on the Three-Way Fork dropped you straight into Kogane. Now the door leads into the
gatehouse room (data/maps/kogane_gatehouse.json), its back door opens onto this path, and the path's east end runs
into Kogane's west gate. Walk under a torii, past stone lanterns and cherry trees, over a red bridge, and into town.

    python tools/make_kogane_approach.py

Writes:
  data/maps/kogane_approach.json (walk grid, terrain, exits, people, signs; keeps any hand edits to people/signs text)
  assets/overworld/route1_destinations/kogane_approach_ground.png   ground, trees, lanterns, bridge (under people)
  assets/overworld/route1_destinations/kogane_approach_above.png    tree tops, the torii beam and lantern caps
  tools/preview/kogane_approach.png                                 a preview for checking by eye
It reuses the Fork's grass and forest (tools/make_fork_art.py) and Kogane's objects and Gemini pack 6 props
(tools/make_kogane_art.py), so it matches both maps it joins.
"""
import json
import os

from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
import make_kogane_art as ka
import gemini_props as gp
from pixelart import hexc, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 30, 16
MAP = os.path.join(ROOT, 'data', 'maps', 'kogane_approach.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')

PATH_V = [(x, y) for x in (4, 5) for y in range(7, 16)]          # up from the gatehouse
PATH_H = [(x, y) for x in range(4, 30) for y in (7, 8)]          # east to Kogane
STREAM = (14, 15)
BRIDGE = [(x, y) for x in STREAM for y in (7, 8)]
TORII = dict(x=3, y=11, w=4)                                      # posts on (3, 11) and (6, 11); walk under it
SAKURA = [(8, 3), (24, 3), (17, 10), (10, 12), (21, 11)]          # top-left of a 2x2 tree
STONE_LANTERNS = [(7, 6), (7, 9), (12, 6), (12, 9), (18, 6), (18, 9), (24, 6), (24, 9)]
LANTERN_POSTS = [(27, 6), (27, 9)]
SHRINE = (20, 4)                                                  # a tiny roadside shrine (readable)
SIGN = (8, 10)                                                    # the signboard by the corner (readable)
BENCH = [(9, 10), (10, 10)]
FLOWERS = [(x, y) for x in range(2, 7) for y in range(4, 6)] + [(x, y) for x in range(19, 24) for y in range(13, 14)] + \
          [(x, y) for x in range(25, 28) for y in range(11, 13)]


def grid():
    """Walk grid and terrain, made from the layout above."""
    path = set(PATH_V) | set(PATH_H)
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for y in range(3, 14):                     # the clearing, with a wavy forest edge
        for x in range(1, 29):
            edge = rng('apedge', x, y).random()
            if (y == 3 and edge < 0.35) or (y == 13 and edge < 0.3) or (x == 1 and edge < 0.4) or (x == 28 and edge < 0.4):
                continue
            blocked[y][x] = '.'
    for c in path:
        blocked[c[1]][c[0]] = '.'
        terrain[c[1]][c[0]] = '='
    for y in range(H):
        for x in STREAM:
            terrain[y][x] = '~'
            blocked[y][x] = '#'
    for x, y in BRIDGE:
        terrain[y][x] = '+'
        blocked[y][x] = '.'
    for x, y in FLOWERS:
        if blocked[y][x] == '.' and terrain[y][x] == '.':
            terrain[y][x] = '*'
    solid = [(TORII['x'], TORII['y']), (TORII['x'] + TORII['w'] - 1, TORII['y'])] + STONE_LANTERNS + LANTERN_POSTS + \
            [SHRINE, SIGN] + BENCH + [(x + i, y + j) for x, y in SAKURA for i in (0, 1) for j in (0, 1)]
    for x, y in solid:
        blocked[y][x] = '#'
    return [''.join(r) for r in blocked], [''.join(r) for r in terrain]


def make_map():
    blocked, terrain = grid()
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    m = {
        'id': 'kogane_approach',
        'name': 'Kogane Approach',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': 'kogane_approach', 'music_fallback': 'kogane_crossing', 'ambience': 'route1_stream_wind',
        'ground': 'res://assets/overworld/route1_destinations/kogane_approach_ground.png',
        'above': 'res://assets/overworld/route1_destinations/kogane_approach_above.png',
        'spawns': {'entrance': [4, 14, 'up'], 'from_kogane': [28, 7, 'left']},
        'warps': [{'x': x, 'y': 15, 'kind': 'step', 'to': 'kogane_gatehouse', 'spawn': 'from_approach', 'quiet': True} for x in (4, 5)] +
                 [{'x': 29, 'y': y, 'kind': 'step', 'to': 'kogane_crossing', 'spawn': 'entrance', 'quiet': True} for y in (7, 8)],
        'npcs': old.get('npcs', [
            {'id': 'approach_pilgrim', 'sprite': 'kogane_traveller', 'x': 11, 'y': 11, 'facing': 'left', 'move': 'look'},
            {'id': 'approach_sweeper', 'sprite': 'kogane_elder', 'x': 21, 'y': 5, 'facing': 'down', 'move': 'wander', 'radius': 1},
            {'id': 'approach_angler', 'sprite': 'kogane_kid2', 'x': 13, 'y': 11, 'facing': 'right', 'move': 'still'},
        ]),
        'signs': [{'id': 'kogane_approach_sign', 'cells': [list(SIGN)]}, {'id': 'kogane_approach_shrine', 'cells': [list(SHRINE)]},
                  {'id': 'kogane_approach_bench', 'cells': [list(c) for c in BENCH]}],
        'pickups': old.get('pickups', []),
        'blots': [],
        'blocked': blocked,
        'terrain': terrain,
    }
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(m, f, indent=1, ensure_ascii=False)
        f.write('\n')
    return m


def kind_map(m):
    """What stands on each blocked land cell: forest, or one of the placed things."""
    kind = {}
    placed = {(TORII['x'], TORII['y']), (TORII['x'] + TORII['w'] - 1, TORII['y']), SHRINE, SIGN, *BENCH, *STONE_LANTERNS,
              *LANTERN_POSTS, *[(x + i, y + j) for x, y in SAKURA for i in (0, 1) for j in (0, 1)]}
    for y in range(H):
        for x in range(W):
            if m['blocked'][y][x] == '#' and m['terrain'][y][x] != '~' and (x, y) not in placed:
                kind[(x, y)] = 'forest'
    return kind


def place(t, kind):
    t.objs.append(dict(kind='torii', x=TORII['x'], y=TORII['y'], w=TORII['w'], h=1, blocks=False))
    for x, y in SAKURA:
        t.objs.append(dict(kind='sakura', x=x, y=y, w=2, h=2, blocks=True))
    for x, y in STONE_LANTERNS:
        t.objs.append(dict(kind='stone_lantern', x=x, y=y, w=1, h=1, blocks=True))
    for x, y in LANTERN_POSTS:
        t.objs.append(dict(kind='lantern_post', x=x, y=y, w=1, h=1, blocks=True))
    t.objs.append(dict(kind='bench_jp', x=BENCH[0][0], y=BENCH[0][1], w=2, h=1, blocks=True))
    t.objs.append(dict(kind='noticeboard', x=SIGN[0], y=SIGN[1], w=1, h=1, blocks=True))
    t.objs.append(dict(kind='roadside_shrine', x=SHRINE[0], y=SHRINE[1], w=1, h=1, blocks=True))
    # the forest: 2x2 trees where they fit, small pines in the gaps (the Fork's way)
    used = set()
    forest = {c for c, k in kind.items() if k == 'forest'}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside = [c for c in cells if 0 <= c[0] < W and 0 <= c[1] < H]
            if len(inside) < 2 or not all(c in forest and c not in used for c in inside):
                continue
            if len(inside) < 4 and not (x < 0 or y < 0 or x + 1 >= W or y + 1 >= H):
                continue
            r = rng('aptree', x, y)
            t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True, variant='round' if r.random() < 0.35 else 'pine'))
            used.update(inside)
    for c in sorted(forest - used):
        t.objs.append(dict(kind='small_pine', x=c[0], y=c[1], w=1, h=1, blocks=True))


def roadside_shrine():
    """The Gemini pack 6 hokora (kg_shrine_post) at one-tile size, with an offering in front."""
    base = new(T, 56)
    art = gp._art('kg_shrine_post')
    if art is None:
        return ka.ko.stone_lantern()
    img = gp.swap('kg_shrine_post', base)
    d = ImageDraw.Draw(img)
    ellipse(d, 10, 50, 12, 5, hexc('f4f0e4'))        # a rice ball on a leaf
    return img


def paint_red_bridge(img):
    """Kogane's flat red bridge (the same build as the main street's): a plank deck from bank to bank, vermilion
    rails along both edges and gold-capped posts at every tile."""
    span = [(x, y) for x in range(STREAM[0] - 1, STREAM[1] + 2) for y in (7, 8)]
    # the stream runs on under the bridge: the ground drawer treats the bridge rows as road and rounds the water off
    # on both sides, as if the stream stopped there; lay a straight stretch from upstream over rows 6 to 10 first
    # (2027-01-02)
    sx0, sx1 = (STREAM[0] - 1) * T, (STREAM[1] + 2) * T
    straight = img.crop((sx0, 1 * T, sx1, 6 * T))
    img.paste(straight, (sx0, 6 * T))
    fk.paint_bridges(img, set(span))
    d = ImageDraw.Draw(img)
    x0, x1 = (STREAM[0] - 1) * T, (STREAM[1] + 2) * T
    top, bot = 7 * T + 2, 9 * T - 8
    for y0, light, dark in ((top, ka.ko.VERMILION_L, ka.ko.VERMILION_D), (bot, ka.ko.VERMILION_L, ka.ko.VERMILION_D)):
        rect(d, x0, y0, x1 - x0, 6, ka.ko.VERMILION)
        hline(d, x0, y0, x1 - x0, light)
        hline(d, x0, y0 + 5, x1 - x0, dark)
        for px in range(x0, x1 + 1, T):
            cx = min(px, x1 - 6)
            rect(d, cx, y0 - 6, 6, 12, dark)
            rect(d, cx, y0 - 8, 6, 3, hexc('e8c040'))
            d.point((cx + 1, y0 - 8), fill=hexc('fff0a0'))


_KA_RENDER = ka.render


def render(t, o):
    if o['kind'] == 'roadside_shrine':
        return roadside_shrine()
    return _KA_RENDER(t, o)


def compose(t, m):
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    fk.paint_meadow_tufts(ground, {(x, y) for y in range(H) for x in range(W) if m['terrain'][y][x] == '*'})
    paint_red_bridge(ground)
    ka.W, ka.H = W, H
    old_render = ka.render
    ka.render = render
    try:
        above = ka.draw_objects(ground, t)
    finally:
        ka.render = old_render
    return ground, above


def main():
    m = make_map()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            c = m['terrain'][y][x]
            t.t[y][x] = {'~': '~', '=': '=', '+': '=', '*': '*'}.get(c, '.')
    r1.TALL.clear()
    place(t, kind_map(m))
    ground, above = compose(t, m)
    ground.save(os.path.join(OUT, 'kogane_approach_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'kogane_approach_above.png'), optimize=True)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'kogane_approach.png'))
    print('kogane approach drawn:', len(t.objs), 'objects')


if __name__ == '__main__':
    main()
