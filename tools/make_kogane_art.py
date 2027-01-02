"""Kogane Crossing: the big river town east of Route 1's fork, laid out and drawn entirely in code.

The town's plan lives here (streets, river, bridges, buildings, people, signs). From that one plan this script
writes both the map file the game walks on and the pictures, so a wall in the picture is always a wall in the game.

    python tools/make_kogane_art.py

Writes:
  data/maps/kogane_crossing.json                                     walk grid, ground codes, doors, people, signs
  assets/overworld/route1_destinations/kogane_crossing_ground.png   ground, river, houses, trees (under people)
  assets/overworld/route1_destinations/kogane_crossing_above.png    roofs, gates and tree tops that hang over people
  assets/overworld/route1_destinations/kogane_crossing_lights.png   night glow (lanterns, windows)
  tools/preview/kogane_full.png (+ _1x)                             previews for checking by eye

Districts: the west gate and town square (Center, Mart, inn), the old residential lanes and the mill on the
river, the market lane and tea stall, rice paddies, the red bridge, the shrine with its torii walk and pagoda,
the dojo, and the koi garden. The washed-out north road stays fenced (Chapter 2).
"""
import json
import math

import numpy as np
import os

from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
import kogane_objects as ko
import gemini_buildings as gb
import gemini_props as gp
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
MAP = os.path.join(ROOT, 'data', 'maps', 'kogane_crossing.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
T = 32
W, H = 72, 56
RES = 'res://assets/overworld/route1_destinations/'

# ================================================================== the plan

RIVER_PTS = [(0, 50), (10, 49), (18, 45), (26, 41), (36, 40), (46, 38), (55, 35)]
MILL_RACE = [(45, 7), (46, 7), (45, 8), (46, 8), (45, 9), (46, 9)]
WHEEL_CELL = (46, 8)          # route_life draws the turning rim here; the baked wheel sits 20 px left of it
WHEEL_OFS = (8, -9)


def river_x(y):
    for (y0, x0), (y1, x1) in zip(RIVER_PTS, RIVER_PTS[1:]):
        if y0 <= y <= y1:
            return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return RIVER_PTS[-1][1]


ROADS = [
    # (x0, y0, x1, y1, code)  inclusive rectangles; '#' is paved stone, '=' is a packed-earth lane
    (0, 34, 71, 35, '='),            # Kogane-dori, the main street, from the west gate across the red bridge to the
                                     # east gate and the Bamboo Grove
    (3, 32, 36, 35, '#'),            # the town square and the paved part of the main street
    (20, 1, 21, 31, '='),            # the north avenue, up to the washout
    (4, 13, 50, 14, '='),            # the mill lane and the north bridge
    (4, 22, 36, 23, '='),            # the back lane
    (27, 36, 28, 46, '='),           # the market lane
    (4, 47, 62, 48, '='),            # the south lane and the south bridge
    (51, 14, 52, 48, '='),           # the east lane
    (58, 19, 59, 33, '#'),           # the shrine walk
    (53, 14, 66, 18, '#'),           # the shrine court
    (29, 46, 34, 46, '#'),           # the Pagoda's stone forecourt, down to the south lane (it stops at the
                                     # river bank: reaching x 36 made a stub of bridge poke up off the south bridge)
]
OPEN = [(3, 4, 68, 51)]              # the walkable town area; everything outside is forest
EXTRA_OPEN = [(0, 34, 2, 35), (20, 2, 21, 3), (69, 34, 71, 35)]

BLUE_ROOF = hexc('3e5a8a')
BROWN_ROOF = hexc('6a4c3e')
GREEN_ROOF = hexc('46645a')
WARM_PLASTER = hexc('f2e2c4')
DARK_WOOD = hexc('6a4630')
BUILDINGS = [
    # id, x, y, w, h, renderer, spec, warp target (None = a closed door that has something to say)
    ('kogane_clinic', 10, 26, 7, 6, 'machiya', dict(doors=[3], roof_c=hexc('b8483a'), noren=hexc('d84a4a'),
                                                     sign='CENTER', sign_c=hexc('c83a3a'), windows=[0.5, 5.5],
                                                     lantern_c=hexc('f8f0e0')), ('kogane_clinic', 'entrance')),
    ('kogane_mart', 22, 26, 6, 6, 'machiya', dict(doors=[2], roof_c=BLUE_ROOF, noren=hexc('2c4a8a'), sign='MART',
                                                   sign_c=hexc('2c4a8a'), shop=True, plants=True, windows=[0.5, 4.5]),
     ('kogane_mart', 'entrance')),
    ('kogane_inn', 29, 26, 7, 6, 'machiya', dict(doors=[3], noren=hexc('6a3a8a'), sign='INN', sign_c=hexc('6a3a8a'),
                                                  balcony=True, windows=[0.5, 2.5, 5.5]), ('kogane_inn', 'entrance')),
    ('kogane_house_1', 5, 5, 5, 6, 'machiya', dict(doors=[2], windows=[0.5, 3.5], plants=True), ('kogane_home_1', 'entrance')),
    ('kogane_house_2', 11, 5, 6, 6, 'machiya', dict(doors=[3], windows=[0.5, 4.5], balcony=True, roof_c=BROWN_ROOF, plaster=WARM_PLASTER), None),
    ('kogane_house_3', 23, 5, 5, 6, 'machiya', dict(doors=[2], windows=[0.5, 3.5], roof_c=BLUE_ROOF), ('kogane_home_3', 'entrance')),
    ('kogane_house_4', 29, 5, 6, 6, 'machiya', dict(doors=[2], windows=[0.5, 4.5], plants=True, plaster=WARM_PLASTER), None),
    ('kogane_mill', 39, 5, 6, 6, 'machiya', dict(doors=[1], windows=[3.5], lantern=False), None),
    ('kogane_house_5', 5, 15, 5, 6, 'machiya', dict(doors=[2], windows=[0.5, 3.5], roof_c=BLUE_ROOF), None),
    ('kogane_house_6', 11, 15, 6, 6, 'machiya', dict(doors=[3], windows=[0.5, 4.5], plants=True, roof_c=GREEN_ROOF), None),
    ('kogane_house_7', 23, 15, 5, 6, 'machiya', dict(doors=[2], windows=[0.5, 3.5], balcony=True), None),
    ('kogane_house_8', 29, 15, 6, 6, 'machiya', dict(doors=[3], windows=[0.5, 4.5], roof_c=BROWN_ROOF, lattice=DARK_WOOD), None),
    ('kogane_tea_stall', 19, 41, 5, 5, 'machiya', dict(doors=[2], noren=hexc('2e6a48'), sign='TEA',
                                                       sign_c=hexc('2e6a48'), shop=True, windows=[0.5, 3.5]),
     ('kogane_tea_stall', 'entrance')),
    ('kogane_house_9', 13, 41, 5, 5, 'machiya', dict(doors=[2], windows=[0.5, 3.5], plants=True, roof_c=BROWN_ROOF), None),
    ('kogane_dojo', 42, 38, 8, 6, 'machiya', dict(doors=[4], noren=hexc('2a2a2a'), sign='DOJO', sign_c=hexc('2a2a2a'),
                                                   roof_c=hexc('3a3a48'), windows=[0.5, 2.5, 6.5]),
     ('kogane_dojo', 'entrance')),
    ('kogane_house_10', 62, 27, 6, 6, 'machiya', dict(doors=[3], windows=[0.5, 4.5], balcony=True), ('kogane_home_10', 'entrance')),
    ('kogane_house_11', 44, 23, 6, 5, 'machiya', dict(doors=[3], windows=[0.5, 4.5], roof_c=BROWN_ROOF,
                                                       plaster=WARM_PLASTER, plants=True), None),
    ('kogane_bathhouse', 44, 29, 6, 5, 'machiya', dict(doors=[3], noren=hexc('3a7ab8'), sign='BATH', sign_c=hexc('3a7ab8'),
                                                       windows=[0.5, 4.5], plaster=WARM_PLASTER, lattice=DARK_WOOD),
     ('kogane_bathhouse', 'entrance')),
    ('kogane_shrine', 54, 6, 9, 8, 'shrine', dict(doors=[4], over=40), ('kogane_shrine_hall', 'entrance')),
    # The Pagoda Trial (scripts/game/pagoda.gd): its door opens once the Ink Warden in the Sable Ink Cave is beaten.
    # It stands in the middle of town, just south of the main street, so it rises over Kogane-dori as you walk in.
    ('kogane_pagoda', 30, 36, 6, 10, 'pagoda', dict(doors=[3], over=70, sign='PAGODA', sign_c=hexc('b8483a')),
     ('pagoda_floor_1', 'entrance', dict(require_flag='sable_ink_warden_defeated', blocked_line=
         'The Pagoda doors are barred. A paper charm reads: "Only those who have faced a Warden may climb."'))),
]

# Every building is a Gemini pack 5 picture (tools/gemini_buildings.py), shrunk onto its plot. Fitting moves each
# door to where Gemini drew it. Houses pick a picture by roof colour, and every other one is mirrored for variety.
GEMINI = {'kogane_clinic': ('kg_lantern_machiya', False, 'red_roof'), 'kogane_mart': ('kg_market', False, None),
          'kogane_tea_stall': ('kg_tea_stall', False, None), 'kogane_dojo': ('kg_dojo', False, None),
          'kogane_bathhouse': ('kg_bathhouse', False, None), 'kogane_shrine': ('kg_shrine', False, None),
          'kogane_pagoda': ('kg10_pagoda', False, None),   # pack 10: five storeys, one per floor of the Trial
          # Gemini pack 9: a sharp picture of its own for the inn, the mill and every house. The four extra houses
          # reuse one mirrored, never next to its twin. Homes you can enter: 1 (cat), 3 (kitchen), 10 (lanterns).
          'kogane_inn': ('kg9_inn', False, None), 'kogane_mill': ('kg9_mill', False, None),
          'kogane_house_1': ('kg9_house_slate', False, None), 'kogane_house_2': ('kg9_house_corner', False, None),
          'kogane_house_3': ('kg9_house_indigo', False, None), 'kogane_house_4': ('kg9_house_lantern', True, None),
          'kogane_house_5': ('kg9_house_indigo', True, None), 'kogane_house_6': ('kg9_house_garden', False, None),
          'kogane_house_7': ('kg9_house_slate', True, None), 'kogane_house_8': ('kg9_house_corner', True, None),
          'kogane_house_9': ('kg9_house_potter', False, None), 'kogane_house_10': ('kg9_house_lantern', False, None),
          'kogane_house_11': ('kg9_house_fisher', False, None), 'kogane_house_12': ('kg9_house_small', False, None)}
HOUSE_BY_ROOF = {BLUE_ROOF: 'kg_noren_machiya', BROWN_ROOF: 'kg_lantern_machiya', GREEN_ROOF: 'kg_green_machiya'}
FITTED = {}
for _i, (_bid, _x, _y, _w, _h, _rend, _spec, _warp) in enumerate(BUILDINGS):
    _pic, _flip, _recolor = GEMINI.get(_bid) or (HOUSE_BY_ROOF.get(_spec.get('roof_c'), 'kg_dark_machiya'), _i % 2 == 1, None)
    _extra = 30 if _bid == 'kogane_bathhouse' else _spec.get('over', 0) + 56   # its chimney stays clear of house 11
    FITTED[_bid] = gb.fit(_pic, _w, _h, extra=_extra, flip=_flip, sign=_spec.get('sign'),
                          sign_c=_spec.get('sign_c'), recolor=_recolor)
    if _spec.get('doors'):
        _spec['doors'] = FITTED[_bid].doors[:1]

# 2x2 cherry trees around the shrine walk and the koi garden
SAKURA = [(54, 20), (54, 23), (54, 27), (54, 30), (61, 20), (61, 23), (3, 24),
          (53, 45), (65, 40), (65, 45), (36, 9), (17, 9), (36, 26), (66, 21), (64, 49), (44, 45),
          (48, 18), (42, 32), (14, 49), (24, 49), (41, 49), (56, 36), (8, 24), (3, 16),
          (64, 6), (66, 9), (64, 11)]                    # where the Pagoda used to stand by the shrine
TORII = [(57, 31), (57, 25), (57, 19)]                      # 4-wide gates over the shrine walk (posts at x and x+3)
LANTERNS = [(57, 22), (60, 22), (57, 28), (60, 28), (53, 17), (66, 17), (55, 15), (64, 15)]
LANTERN_POSTS = [(9, 31), (19, 31), (29, 45), (37, 33), (50, 36), (8, 46), (50, 46), (17, 12), (44, 12)]
STALLS = [(24, 37, hexc('d89a2a')), (24, 43, hexc('d84a3a'))]   # the market lane's west side; the Pagoda took the east
BAMBOO = [(x, y) for x in range(3, 9) for y in (49, 50, 51) if (x + y) % 3 != 0]
PADDIES = (range(4, 12), range(38, 45))
POND = [(x, y) for y in range(40, 47) for x in range(56, 64)
        if ((x - 59.5) / 4.2) ** 2 + ((y - 43) / 3.6) ** 2 <= 1.0]
FIELD = (range(36, 42), range(16, 21))
FENCES = [(20, 1), (21, 1)] + [(x, 37) for x in range(4, 12)] + [(x, 45) for x in range(4, 12)]
WELL = (17, 37)
NOTICE = (34, 32)           # 2 wide
BENCHES = [(55, 47), (61, 38), (14, 33)]
SIGNS = [
    ('kogane_welcome', [(6, 31), (7, 31)], 'board'),
    ('kogane_mill', [(38, 12)], 'sign'),
    ('kogane_river_garden', [(55, 39)], 'sign'),
    ('kogane_north_rail', [(19, 2)], 'sign'),
    ('kogane_shrine_walk', [(57, 33)], 'sign'),
    ('kogane_market', [(26, 36)], 'sign'),
    ('kogane_dojo_sign', [(41, 43)], 'sign'),
    ('kogane_notices', [(34, 32), (35, 32)], 'notice'),
    ('kogane_paddies', [(12, 36)], 'sign'),
    ('kogane_pagoda_board', [(28, 33), (29, 33)], 'board'),   # on the square, facing the Pagoda across the street
]
NPCS = [
    dict(id='kogane_ren', sprite='route1_caretaker', x=42, y=12, facing='down', move='still'),
    dict(id='kogane_haru', sprite='clerk', x=26, y=38, facing='left', move='still'),
    dict(id='kogane_sora', sprite='kid', x=55, y=43, facing='right', move='still'),
    dict(id='kogane_kiku', sprite='lady', x=62, y=48, facing='down', move='look'),
    dict(id='kogane_gate', sprite='ranger', x=5, y=33, facing='right', move='still'),
    dict(id='kogane_monk', sprite='grandpa', x=55, y=16, facing='down', move='look'),
    dict(id='kogane_fisher', sprite='fisher', x=37, y=30, facing='right', move='still'),
    dict(id='kogane_elder', sprite='mayor', x=17, y=33, facing='down', move='look'),
    dict(id='kogane_student', sprite='student', x=26, y=33, facing='left', move='look'),
    dict(id='kogane_jogger', sprite='jogger', x=45, y=36, facing='left', move='look'),
    dict(id='kogane_shopper', sprite='shopper', x=29, y=47, facing='up', move='look'),
    dict(id='kogane_girl', sprite='girl', x=8, y=12, facing='down', move='look'),
    dict(id='kogane_worker', sprite='route1_worker', x=21, y=4, facing='up', move='still'),
    dict(id='kogane_kaito', sprite='student', x=47, y=45, facing='left', move='still',
         event='route_battle', encounter='kogane_kaito', level=12, victory_flag='kogane_kaito_won', prize=240),
    dict(id='kogane_spider_man', sprite='spider_man', x=62, y=16, facing='down', move='still',
         sprite_path='res://assets/overworld/people/spider_man.png', event='trust_battle', encounter='trust_spider_man',
         level=10, hero='spider_man', join_level=10, hide_if='spider_man_trusted', show_if='has_starter',
         victory_flag='spider_man_trusted', background='route1_shaded'),
]
WARPS_EXTRA = [dict(x=0, y=34, kind='step', to='route1_fork', spawn='from_kogane', quiet=True),
               dict(x=0, y=35, kind='step', to='route1_fork', spawn='from_kogane', quiet=True),
               dict(x=71, y=34, kind='step', to='kogane_bamboo_grove', spawn='entrance', quiet=True),
               dict(x=71, y=35, kind='step', to='kogane_bamboo_grove', spawn='entrance', quiet=True)]
SPAWNS = {'entrance': [1, 34, 'right'], 'from_grove': [70, 34, 'left']}


def inside(c):
    return 0 <= c[0] < W and 0 <= c[1] < H


OVERLAPS = []


def build_plan():
    walk = [[False] * W for _ in range(H)]
    ter = [['.'] * W for _ in range(H)]
    kind = {}
    for x0, y0, x1, y1 in OPEN + EXTRA_OPEN:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                walk[y][x] = True
    for x0, y0, x1, y1, code in ROADS:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                walk[y][x] = True
                ter[y][x] = code
    water = set()
    for y in range(H):
        cx = int(round(river_x(y)))
        for x in range(cx - 2, cx + 2):
            water.add((x, y))
    water.update(MILL_RACE)
    water.update(POND)
    bridges = []
    for (x, y) in sorted(water):
        if not inside((x, y)):
            continue
        on_road = ter[y][x] in '=#' and walk[y][x] and (x, y) not in POND and (x, y) not in MILL_RACE
        if on_road:
            ter[y][x] = '+'
            bridges.append((x, y))
        else:
            ter[y][x] = '~'
            walk[y][x] = False
            kind[(x, y)] = 'water'
    # a road crossing a bend gets one straight bridge: every road row of the crossing spans the same columns
    groups = []
    for b in bridges:
        for g in groups:
            if any(abs(b[0] - o[0]) <= 1 and abs(b[1] - o[1]) <= 1 for o in g):
                g.append(b)
                break
        else:
            groups.append([b])
    for g in groups:
        x0, x1 = min(c[0] for c in g), max(c[0] for c in g)
        for y in {c[1] for c in g}:
            for x in range(x0, x1 + 1):
                if (x, y) not in g:
                    ter[y][x] = '+'
                    walk[y][x] = True
                    kind.pop((x, y), None)
                    bridges.append((x, y))
    # the stone banks of the pond are part of the garden; the paddies are flooded fields behind low fences
    for x in PADDIES[0]:
        for y in PADDIES[1]:
            walk[y][x] = False
            kind[(x, y)] = 'paddy'
    for x in FIELD[0]:
        for y in FIELD[1]:
            walk[y][x] = False
            kind[(x, y)] = 'crops'
    objs = []

    def solid(c, k):
        if kind.get(c) in ('water', 'paddy', 'crops', 'building', 'tree', 'stall'):
            OVERLAPS.append('%s at %s sits on %s' % (k, c, kind[c]))
        walk[c[1]][c[0]] = False
        kind[c] = k

    for bid, bx, by, bw, bh, rend, spec, warp in BUILDINGS:
        empty = set(FITTED[bid].empty_cells) if bid in FITTED else set()
        for x in range(bx, bx + bw):
            for y in range(by, by + bh):
                if (x - bx, y - by) in empty:
                    continue       # the Gemini picture leaves this cell empty (grass above a low roof): walkable
                solid((x, y), 'building')
        objs.append(dict(kind=rend, x=bx, y=by, w=bw, h=bh, spec=dict(spec, w=bw, h=bh), bid=bid, warp=warp))
    for (x, y) in SAKURA:
        for c in [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]:
            solid(c, 'tree')
        objs.append(dict(kind='sakura', x=x, y=y, w=2, h=2))
    for (x, y) in TORII:
        solid((x, y), 'torii')
        solid((x + 3, y), 'torii')
        objs.append(dict(kind='torii', x=x, y=y, w=4, h=1))
    for c in LANTERNS:
        solid(c, 'lantern')
        objs.append(dict(kind='stone_lantern', x=c[0], y=c[1], w=1, h=1))
    for c in LANTERN_POSTS:
        solid(c, 'lantern')
        objs.append(dict(kind='lantern_post', x=c[0], y=c[1], w=1, h=1))
    for (x, y, col) in STALLS:
        for c in [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]:
            solid(c, 'stall')
        objs.append(dict(kind='stall', x=x, y=y, w=2, h=2, color=col))
    for c in BAMBOO:
        solid(c, 'bamboo')
        objs.append(dict(kind='bamboo', x=c[0], y=c[1], w=1, h=1))
    for c in FENCES:
        solid(c, 'fence')
        objs.append(dict(kind='fence', x=c[0], y=c[1], w=1, h=1, blocks=True, style='wood'))
    solid(WELL, 'well')
    objs.append(dict(kind='well', x=WELL[0], y=WELL[1], w=1, h=1))
    for (x, y) in BENCHES:
        solid((x, y), 'bench')
        solid((x + 1, y), 'bench')
        objs.append(dict(kind='bench_jp', x=x, y=y, w=2, h=1))
    for sid, cells, sk in SIGNS:
        for c in cells:
            solid(c, 'sign')
        if sk == 'board':
            objs.append(dict(kind='board', x=cells[0][0], y=cells[0][1], w=2, h=1))
        elif sk == 'notice':
            objs.append(dict(kind='noticeboard', x=cells[0][0], y=cells[0][1], w=2, h=1))
        else:
            objs.append(dict(kind='sign', x=cells[0][0], y=cells[0][1], w=1, h=1))
    # every other blocked cell is forest
    for y in range(H):
        for x in range(W):
            if not walk[y][x] and (x, y) not in kind:
                kind[(x, y)] = 'forest'
    return walk, ter, kind, objs, bridges


def door_cells():
    out = {}
    for bid, bx, by, bw, bh, rend, spec, warp in BUILDINGS:
        for dc in spec.get('doors', []):
            out[bid] = (bx + dc, by + bh - 1)
    return out


def write_map(walk, ter, objs):
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    doors = door_cells()
    warps = [dict(w) for w in WARPS_EXTRA]
    spawns = dict(SPAWNS)
    buildings = []
    for bid, bx, by, bw, bh, rend, spec, warp in BUILDINGS:
        if bid not in doors:
            continue
        dx, dy = doors[bid]
        if warp:
            warps.append(dict(x=dx, y=dy, kind='door', to=warp[0], spawn=warp[1], **(warp[2] if len(warp) > 2 else {})))
            spawns['from_' + bid.replace('kogane_', '')] = [dx, dy + 1, 'down']
        else:
            buildings.append(dict(id=bid, name=bid.replace('kogane_', '').replace('_', ' ').title(),
                                  x=bx, y=by, w=bw, h=bh, doors=[[dx, dy]]))
    m = dict(
        id='kogane_crossing', name='Kogane Crossing', width=W, height=H, tile=T, indoor=False,
        music=old.get('music', 'kogane_crossing'),
        ground=RES + 'kogane_crossing_ground.png', above=RES + 'kogane_crossing_above.png',
        lights=RES + 'kogane_crossing_lights.png',
        # Wooden railings cross tile edges, including the posts over dry ground.
        horizontal_rails=[{'row': row, 'from': first, 'to': last}
                          for row, first, last in [(12, 45, 49), (14, 45, 49),
                                                   (46, 35, 39), (48, 35, 39)]],
        blocked=[''.join('.' if walk[y][x] else '#' for x in range(W)) for y in range(H)],
        terrain=[''.join(ter[y]) for y in range(H)],
        warps=warps, spawns=spawns,
        signs=[dict(id=sid, cells=[list(c) for c in cells]) for sid, cells, _ in SIGNS],
        npcs=[dict(n) for n in NPCS], buildings=buildings, counters=[],
        baked_depth=True,     # the buildings are shaded pictures with baked shadows: no BuildingDepth overlay
    )
    for k in ('ambience',):
        if k in old:
            m[k] = old[k]
    if old:
        # The map file also holds later hand edits (people's sprites, battle backgrounds, ...). Keep all of that and
        # update only the building parts: the buildings, their door warps and the spots you appear at when leaving.
        doors_to = {w['to'] for w in warps if w.get('kind') == 'door'}
        old['warps'] = [w for w in old.get('warps', []) if not (w.get('kind') == 'door' and w.get('to') in doors_to)] + \
            [w for w in warps if w.get('kind') == 'door']
        old.setdefault('spawns', {}).update({k: v for k, v in spawns.items() if k.startswith('from_')})
        old['buildings'] = buildings
        old['baked_depth'] = True
        old.setdefault('horizontal_rails', m['horizontal_rails'])
        grid = [list(r) for r in old['blocked']]
        for bid, bx, by, bw, bh, rend, spec, warp in BUILDINGS:
            for y in range(by, by + bh):
                for x in range(bx, bx + bw):
                    grid[y][x] = m['blocked'][y][x]
        old['blocked'] = [''.join(r) for r in grid]
        # The Pagoda moved to the middle of town: refresh the old shrine-corner plot, the market block, the stalls,
        # the forecourt and the new board from the plan too, and the signs by id.
        ter = [list(r) for r in old['terrain']]
        for (x0, y0, x1, y1) in [(62, 4, 68, 14), (22, 35, 37, 47), (28, 33, 29, 33)]:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    grid[y][x] = m['blocked'][y][x]
                    ter[y][x] = m['terrain'][y][x]
        old['blocked'] = [''.join(r) for r in grid]
        old['terrain'] = [''.join(r) for r in ter]
        plan_signs = {sg['id']: sg for sg in m['signs']}
        kept = [sg for sg in old.get('signs', []) if sg['id'] not in plan_signs]
        old['signs'] = [plan_signs[k] for k in plan_signs] + kept
        moved = {n['id']: n for n in NPCS if n['id'] in ('kogane_haru', 'kogane_shopper')}
        for n in old.get('npcs', []):
            if n['id'] in moved:
                n['x'], n['y'], n['facing'] = moved[n['id']]['x'], moved[n['id']]['y'], moved[n['id']]['facing']
            if n['id'] == 'kogane_vendor':
                n['x'], n['y'] = 26, 41
        m = old
    with open(MAP, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(m, f, indent=1, ensure_ascii=False)
        f.write('\n')
    return m


def check_plan(walk, m):
    """Every door, sign and person must be reachable from the west gate (a quick flood fill)."""
    start = tuple(m['spawns']['entrance'][:2])
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            c = (x + dx, y + dy)
            if inside(c) and walk[c[1]][c[0]] and c not in seen:
                seen.add(c)
                todo.append(c)
    problems = []

    def near(c):
        return any((c[0] + dx, c[1] + dy) in seen for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    for w in m['warps']:
        if w['kind'] == 'door' and (w['x'], w['y'] + 1) not in seen:
            problems.append('door %s unreachable' % w['to'])
    for s in m['signs']:
        if not any(near(tuple(c)) for c in s['cells']):
            problems.append('sign %s unreachable' % s['id'])
    for n in m['npcs']:
        c = (n['x'], n['y'])
        if not walk[c[1]][c[0]] or not near(c):
            problems.append('npc %s blocked/unreachable' % n['id'])
    for b in m['buildings']:
        dx, dy = b['doors'][0]
        if (dx, dy + 1) not in seen:
            problems.append('door of %s unreachable' % b['id'])
    for name, sp in m['spawns'].items():
        if tuple(sp[:2]) not in seen:
            problems.append('spawn %s unreachable' % name)
    problems += OVERLAPS
    return problems, len(seen)


# ================================================================== drawing

def to_town(ter, kind, walk):
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            c = ter[y][x]
            t.t[y][x] = c if c in '=#~+' else '.'
            if c == '.' and walk[y][x] and rng('kflower', x, y).random() < 0.035:
                t.t[y][x] = '*'
    for (x, y) in POND:
        t.decals.append(('pond', x, y))
    return t


def place_forest(t, kind, objs):
    used = set()
    forest = {c for c, k in kind.items() if k == 'forest'}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside_ = [c for c in cells if inside(c)]
            if not inside_ or not all(c in forest and c not in used for c in inside_):
                continue
            if len(inside_) < 4 and not (x < 0 or y < 0 or x + 1 >= W or y + 1 >= H):
                continue
            if len(inside_) < 2:
                continue
            r = rng('kgtree', x, y)
            v = r.random()
            objs.append(dict(kind='tree', x=x, y=y, w=2, h=2,
                             variant='round' if v < 0.5 else 'pine'))
            used.update(inside_)
    for c in sorted(forest - used):
        r = rng('kgsp', *c).random()
        objs.append(dict(kind='small_pine' if r < 0.45 else ('bamboo' if r < 0.6 else 'bush'), x=c[0], y=c[1], w=1, h=1))


# Gemini pack 6 props (tools/gemini_props.py) replace these code-drawn objects when their cut-outs exist. Each keeps
# the old picture's size and bottom edge, so footprints and walk cells do not move; every other one is mirrored.
# (kg_bench reads as a red slab at bench size and kg_bamboo comes out thin and speckled: the drawn ones stay)
PACK6 = {'stone_lantern': 'kg_stone_lantern', 'lantern_post': 'kg_lantern_post', 'sakura': 'kg_sakura'}


def render(t, o):
    img = _render(t, o)
    name = PACK6.get(o['kind'])
    if name and gp.available(name):
        img = gp.swap(name, img, flip=(o['x'] + o['y']) % 2 == 1)
        if o['kind'] in ('stone_lantern', 'lantern_post'):
            o['_lamp'] = lamp_spot(img, o['kind'])
    return img


def lamp_spot(img, kind):
    """Where the light sits in a lantern picture (pixels from its top-left), so the night glow lands on it:
    the red paper lantern of a post, or the dark fire box of a stone lantern."""
    a = np.array(img).astype(int)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    if kind == 'lantern_post':
        m = (al > 0) & (r > 160) & (g < 120) & (b < 120)
    else:
        m = (al > 0) & ((r + g + b) < 210)
        m[:int(img.height * 0.2)] = False
        m[int(img.height * 0.55):] = False
    ys, xs = np.nonzero(m)
    if len(xs) < 4:
        return img.width // 2, int(img.height * 0.38)
    return int(xs.mean()), int(ys.mean())


def _render(t, o):
    k = o['kind']
    seed = (o['x'], o['y'])
    if o.get('bid') in FITTED:
        return FITTED[o['bid']].img
    if k == 'machiya':
        return ko.machiya(o['spec'])
    if k == 'shrine':
        return ko.shrine(o['spec'])
    if k == 'pagoda':
        return ko.pagoda(o['spec'])
    if k == 'sakura':
        return ko.sakura(seed)
    if k == 'torii':
        return ko.torii(o['w'])
    if k == 'stone_lantern':
        return ko.stone_lantern()
    if k == 'lantern_post':
        return ko.lantern_post()
    if k == 'stall':
        return ko.market_stall(seed, o.get('color'))
    if k == 'bamboo':
        return ko.bamboo(seed)
    if k == 'well':
        return ko.well()
    if k == 'noticeboard':
        return ko.noticeboard()
    if k == 'bench_jp':
        return ko.bench_jp()
    if k == 'small_pine':
        return r1.obj_small_pine(seed)
    if k == 'fence':
        return mt.render_obj(t, o)
    return mt.render_obj(t, o)


ABOVE = ('tree', 'machiya', 'shrine', 'pagoda', 'sakura', 'torii', 'stone_lantern', 'lantern_post', 'stall',
         'bamboo', 'small_pine', 'sign', 'board', 'noticeboard', 'well')


def draw_objects(ground, t):
    above = new(W * T, H * T)
    shadows = new(W * T, H * T)
    gd = ImageDraw.Draw(shadows)
    for o in t.objs:
        x, y = o['x'] * T, o['y'] * T
        if o['kind'] in ('tree', 'sakura'):
            gd.ellipse([x + 4, y + 40, x + 62, y + 66], fill=(20, 60, 30, 70))
        elif o.get('bid') in FITTED:
            f = FITTED[o['bid']]
            shadows.alpha_composite(f.shadow, (x + (o['w'] * T - f.img.width) // 2, y + o['h'] * T - f.img.height))
        elif o['kind'] in ('machiya', 'shrine', 'pagoda'):
            gd.rectangle([x + 6, y + o['h'] * T, x + o['w'] * T - 2, y + o['h'] * T + 6], fill=(20, 50, 30, 60))
        elif o['kind'] not in ('fence', 'torii'):
            gd.ellipse([x + 4, y + 24, x + o['w'] * T - 4, y + 32], fill=(20, 60, 30, 55))
    ground.alpha_composite(shadows)
    for o in sorted(t.objs, key=lambda o: (o['y'] + o['h'], o['x'])):
        img = render(t, o)
        fx, fy = o['x'] * T, o['y'] * T
        fw, fh = o['w'] * T, o['h'] * T
        ix = fx + (fw - img.width) // 2
        iy = fy + fh - img.height
        src, gx, gy = img, ix, iy
        if iy < 0:
            src = src.crop((0, -iy, src.width, src.height))
            gy = 0
        if ix < 0:
            src = src.crop((-ix, 0, src.width, src.height))
            gx = 0
        ground.alpha_composite(src, (gx, gy))
        # the part of the picture that rises above the footprint's top row hangs over people walking behind it
        over = fy - iy
        if o['kind'] == 'torii':
            over = fy + fh - 10 - iy          # people walk under a torii: its whole height above the plinths
        if over > max(0, -iy) and o['kind'] in ABOVE:
            part = img.crop((0, max(0, -iy), img.width, over))
            if ix < 0:
                part = part.crop((-ix, 0, part.width, part.height))
            above.alpha_composite(part, (gx, gy))
    return above


def paint_water_features(img, t, kind, bridges):
    """Pond stones, rice paddies, crops, the stone embankment along the town river and the red main bridge."""
    d = ImageDraw.Draw(img)
    # rice paddies: two flooded fields with an earth ridge between them, sky glints and rows of young rice
    px0, py0 = PADDIES[0][0] * T, PADDIES[1][0] * T
    px1, py1 = (PADDIES[0][-1] + 1) * T, (PADDIES[1][-1] + 1) * T
    mid = (PADDIES[0][0] + len(PADDIES[0]) // 2) * T
    rect(d, px0, py0, px1 - px0, py1 - py0, hexc('8a6a44'))
    for fx0, fx1 in ((px0 + 5, mid - 4), (mid + 4, px1 - 5)):
        fy0, fy1 = py0 + 5, py1 - 5
        rect(d, fx0, fy0, fx1 - fx0, fy1 - fy0, hexc('6fa6b4'))
        hline(d, fx0, fy0, fx1 - fx0, hexc('4e7e88'))
        vline(d, fx0, fy0, fy1 - fy0, hexc('4e7e88'))
        r = rng('paddysky', fx0)
        for _ in range((fx1 - fx0) * (fy1 - fy0) // 900):
            gx, gy = r.randint(fx0 + 4, fx1 - 20), r.randint(fy0 + 4, fy1 - 4)
            hline(d, gx, gy, r.randint(6, 16), hexc('a8d4dc'))
        for gy in range(fy0 + 6, fy1 - 4, 9):
            for gx in range(fx0 + 5 + (gy // 9 % 2) * 4, fx1 - 4, 8):
                rr = rng('shoot', gx, gy).random()
                g1 = hexc('4e9a3c') if rr < 0.5 else hexc('5aa844')
                vline(d, gx, gy - 4, 5, g1)
                d.point((gx - 1, gy - 3), fill=g1)
                d.point((gx + 1, gy - 2), fill=hexc('8ad060'))
                d.point((gx, gy + 1), fill=hexc('5a8e98'))
    # the ridge and rim: packed earth with a lighter top and grass creeping in
    for (rx, ry, rw, rh) in ((mid - 4, py0, 8, py1 - py0), (px0, py0, px1 - px0, 5), (px0, py1 - 5, px1 - px0, 5),
                             (px0, py0, 5, py1 - py0), (px1 - 5, py0, 5, py1 - py0)):
        rect(d, rx, ry, rw, rh, hexc('9a7a52'))
    hline(d, px0, py0, px1 - px0, hexc('b8966a'))
    vline(d, mid - 3, py0, py1 - py0, hexc('b8966a'))
    r = rng('ridgegrass')
    for _ in range(40):
        gx = r.choice([mid - 4 + r.randint(0, 7), px0 + r.randint(0, 4), px1 - r.randint(1, 5)])
        gy = r.randint(py0, py1 - 3)
        vline(d, gx, gy, 3, hexc('5aa844'))
    for (x, y), k in kind.items():
        x0, y0 = x * T, y * T
        if k == 'paddy':
            continue
        if k == 'crops':
            rect(d, x0, y0, T, T, hexc('9a7048'))
            for row in range(2):
                hline(d, x0, y0 + 14 + row * 16, T, hexc('76522e'))
                for k2 in range(3):
                    cx, cy = x0 + 5 + k2 * 11, y0 + 4 + row * 16
                    ellipse(d, cx - 4, cy + 2, 10, 9, hexc('2e6a2a'))
                    ellipse(d, cx - 4, cy, 10, 8, hexc('4e9a3c'))
                    d.point((cx - 1, cy + 2), fill=hexc('7cc456'))
    # the main street's red bridge: vermilion rails along both edges
    for (x, y) in bridges:
        if y not in (34, 35):
            continue
        x0, y0 = x * T, y * T
        if y == 34:
            rect(d, x0, y0, T, 5, ko.VERMILION)
            hline(d, x0, y0, T, ko.VERMILION_L)
            hline(d, x0, y0 + 4, T, ko.VERMILION_D)
            rect(d, x0 + 13, y0 - 6, 6, 11, ko.VERMILION_D)
            rect(d, x0 + 13, y0 - 8, 6, 3, hexc('e8c040'))
        else:
            rect(d, x0, y0 + T - 6, T, 6, ko.VERMILION)
            hline(d, x0, y0 + T - 6, T, ko.VERMILION_L)
            hline(d, x0, y0 + T - 1, T, ko.VERMILION_D)
            rect(d, x0 + 13, y0 + T - 10, 6, 10, ko.VERMILION_D)
            rect(d, x0 + 13, y0 + T - 12, 6, 3, hexc('e8c040'))


def smooth_water(ground, t):
    """Repaint the river, mill race and pond with soft, curving banks instead of tile-shaped steps."""
    import copy
    import numpy as np
    wt = mt.tile_mask(t, '~')
    if not wt.any():
        return None
    # the same ground with every water tile turned to grass: the texture the new banks reveal
    t2 = copy.copy(t)
    t2.t = [['.' if c == '~' else c for c in row] for row in t.t]
    t2.decals = [d for d in t.decals if d[0] != 'pond']
    grass = np.array(mt.draw_ground(t2))
    src = mt.tile_mask(t, '~+')
    pad = 3
    big = np.pad(src, pad, mode='edge')
    img = Image.fromarray((big * 255).astype('uint8')).resize((big.shape[1] * T, big.shape[0] * T), Image.NEAREST)
    img = img.filter(ImageFilter.GaussianBlur(13))
    soft = (np.array(img) >= 128)[pad * T:-pad * T, pad * T:-pad * T]
    wpx = mt.to_px(wt, 0)
    keep = mt.to_px(mt.tile_mask(t, '=#+'), 0)
    region = mt.morph(wpx, 14, True) & ~keep
    soft = soft & mt.morph(wpx, 7, True)
    # never shrink water inside a tile that is two tiles from land: only the banks move
    soft |= mt.morph(wpx, 20, False)
    arr = np.array(ground)
    arr[region] = grass[region]
    wm = soft & region

    def paint(mask, c):
        arr[mask & region] = c
    P = mt.P
    paint(mt.morph(wm, 4, True) & ~wm, P['bank'])
    paint(mt.morph(wm, 2, True) & ~wm, shade(P['bank'], 0.82))
    paint(wm, P['water'])
    e1 = mt.morph(wm, 2, False)
    paint(wm & ~e1, P['foam'])
    e2 = mt.morph(wm, 5, False)
    paint(e1 & ~e2, P['water_l'])
    out = Image.fromarray(arr, 'RGBA')
    d = ImageDraw.Draw(out)
    H_, W_ = e2.shape
    for y in range(H):
        for x in range(W):
            if wt[y, x]:
                rr = rng('kwave', x, y)
                for _ in range(2):
                    px, py = x * T + rr.randint(2, 22), y * T + rr.randint(4, 26)
                    if e2[min(py, H_ - 1), min(px, W_ - 1)] and e2[min(py, H_ - 1), min(px + 8, W_ - 1)]:
                        hline(d, px, py, 6, P['water_l'])
                        hline(d, px + 2, py + 1, 4, P['water_d'])
    ground.paste(out)
    return wm


def pond_rim(img, wm):
    """Grey garden stones set along the pond's curving edge."""
    import numpy as np
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = (min(x for x, _ in POND) - 1) * T, (min(y for _, y in POND) - 1) * T,         (max(x for x, _ in POND) + 2) * T, (max(y for _, y in POND) + 2) * T
    sub = wm[y0:y1, x0:x1]
    edge = mt.morph(sub, 3, True) & ~sub
    ys, xs = np.nonzero(edge)
    cx, cy = xs.mean(), ys.mean()
    ang = np.arctan2(ys - cy, xs - cx)
    order = np.argsort(ang)
    last = None
    for i in order:
        px, py = int(xs[i]) + x0, int(ys[i]) + y0
        if last and (px - last[0]) ** 2 + (py - last[1]) ** 2 < 81:
            continue
        r = rng('prim', px, py)
        w, h = 8 + r.randint(0, 3), 7 + r.randint(0, 2)
        ellipse(d, px - w // 2, py - h // 2, w, h, hexc('7a7468'))
        ellipse(d, px - w // 2 + 1, py - h // 2, w - 2, h - 3, hexc('b8b2a6'))
        last = (px, py)


def paint_paths_extra(img, ter):
    """Stepping stones across the koi garden lawn and a granite border and rosette on the town square."""
    d = ImageDraw.Draw(img)
    sq = [r for r in ROADS if r[4] == '#' and r[0] == 3][0]
    x0, y0, x1, y1 = sq[0] * T + 6, sq[1] * T + 6, (sq[2] + 1) * T - 6, (sq[3] + 1) * T - 6
    band, band_l = hexc('a49c8c'), hexc('c4bcac')
    for (bx, by, bw, bh) in ((x0, y0, x1 - x0, 4), (x0, y1 - 4, x1 - x0, 4)):
        rect(d, bx, by, bw, bh, band)
        hline(d, bx, by, bw, band_l)
    for xx in range(x0 + 48, x1 - 48, 96):
        cx, cy = xx, (y0 + y1) // 2
        if sq[0] * T + 17 * T <= cx <= sq[0] * T + 19 * T:
            continue                      # leave the avenue crossing plain
        if any(bx * T - 16 <= cx <= (bx + 2) * T + 16 and by * T - 16 <= cy <= by * T + 48 for bx, by in BENCHES):
            continue
        d.polygon([(cx, cy - 14), (cx + 14, cy), (cx, cy + 14), (cx - 14, cy)], fill=band)
        d.polygon([(cx, cy - 9), (cx + 9, cy), (cx, cy + 9), (cx - 9, cy)], fill=hexc('d8d0c0'))
        d.point((cx, cy), fill=hexc('8a8478'))
    for (x, y) in [(55, 44), (55, 45), (56, 47), (58, 48), (60, 48), (62, 47), (64, 46), (64, 44)]:
        r = rng('step', x, y)
        ellipse(d, x * T + 8, y * T + 9, 16, 12, hexc('8a8478'))
        ellipse(d, x * T + 9, y * T + 9, 13, 9, hexc('c8c2b4'))


pool = mt.pool


def lights_layer(t, objs):
    glow = Image.new('RGBA', (W * T, H * T), (0, 0, 0, 0))
    halo = Image.new('RGBA', (W * T, H * T), (0, 0, 0, 0))
    g, hd = ImageDraw.Draw(glow), ImageDraw.Draw(halo)
    warm = (255, 206, 120)
    for o in objs:
        x, y = o['x'] * T, o['y'] * T
        if o.get('bid') in FITTED:
            f, spec = FITTED[o['bid']], o['spec']
            ix = x + (o['w'] * T - f.img.width) // 2
            iy = y + o['h'] * T - f.img.height
            for dc in spec.get('doors', [])[:1]:
                cx, gy = x + dc * T + T // 2, y + o['h'] * T - 40
                pool(halo, cx, gy + 3, 34, 30, warm, 140)     # light spilling out of the doorway
            for lx, ly in f.lamps:
                g.ellipse([ix + lx - 4, iy + ly - 6, ix + lx + 4, iy + ly + 6], fill=(255, 220, 160, 255))
                pool(halo, ix + lx, iy + ly + 4, 26, 26, warm, 190)
            for n, (x0, y0, x1, y1) in enumerate(f.windows):
                if rng('win', o['x'], o['y'], n).random() < 0.8:
                    # light through the lattice gaps and paper only (not a flat box over the window)
                    core = gb.window_light(f.img, (x0, y0, x1, y1), seed=o['x'] * 97 + o['y'] * 13 + n)
                    tone = (255, 196, 112) if n % 2 else (255, 210, 135)
                    lit = Image.new('RGBA', (core.shape[1], core.shape[0]), tone + (0,))
                    lit.putalpha(Image.fromarray((core * 235).astype('uint8')))
                    glow.alpha_composite(lit, (int(ix + x0), int(iy + y0)))
                    # a soft spill of light on the wall and ground around the window
                    hl = Image.new('RGBA', lit.size, warm + (0,))
                    hl.putalpha(Image.fromarray((np.clip(core * 1.6, 0, 1) * 60).astype('uint8')))
                    halo.alpha_composite(hl, (int(ix + x0), int(iy + y0)))
            if o['kind'] == 'shrine':
                cx = x + o['w'] * T // 2
                pool(halo, cx, y + o['h'] * T - 25, 92, 48, warm, 125)
        elif o['kind'] == 'machiya':
            spec = o['spec']
            bw, bh = o['w'] * T, o['h'] * T
            for dc in spec.get('doors', [])[:1]:
                cx = x + dc * T + T // 2
                gy = y + bh - 4 - 2 * T + 14
                pool(halo, cx, gy + 15, 34, 28, warm, 140)
                if spec.get('lantern', True):
                    g.ellipse([cx + 15, gy + 1, cx + 23, gy + 12], fill=(255, 220, 160, 255))
                    pool(halo, cx + 19, gy + 6, 24, 24, warm, 190)
            for col in spec.get('windows', []):
                wx = x + int(col * T + T // 2) - 9
                wy = y + bh - (2 * T + 6) - 12
                if rng('win', o['x'], o['y'], col).random() < 0.8:
                    g.rectangle([wx + 1, wy + 1, wx + 16, wy + 12], fill=warm + (200,))
                    hd.rectangle([wx - 4, wy - 4, wx + 22, wy + 18], fill=warm + (70,))
        elif o['kind'] in ('stone_lantern',) and '_lamp' in o:
            lx, ly = x + o['_lamp'][0], y + T - 54 + o['_lamp'][1]
            g.rectangle([lx - 3, ly - 2, lx + 3, ly + 2], fill=(255, 232, 170, 255))
            pool(halo, lx, ly + 6, 40, 34, warm, 185)
        elif o['kind'] in ('stone_lantern',):
            g.rectangle([x + 12, y + T - 54 + 19, x + 19, y + T - 54 + 24], fill=(255, 232, 170, 255))
            pool(halo, x + 16, y + 6, 40, 34, warm, 185)
        elif o['kind'] == 'lantern_post':
            lx, ly = (x + o['_lamp'][0], y + T - 64 + o['_lamp'][1]) if '_lamp' in o else (x + 24, y + T - 64 + 20)
            g.ellipse([lx - 4, ly - 6, lx + 4, ly + 6], fill=(255, 220, 160, 255))
            pool(halo, lx, ly, 26, 26, warm, 200)            # around the lamp head
            pool(halo, x + 16, y + 28, 56, 26, warm, 150)    # and a wide pool on the ground below
        elif o['kind'] == 'shrine':
            cx = x + o['w'] * T // 2
            pool(halo, cx, y + o['h'] * T - 25, 92, 48, warm, 125)
    halo = halo.filter(ImageFilter.GaussianBlur(4))
    halo.alpha_composite(glow)
    return halo


def main():
    walk, ter, kind, objs, bridges = build_plan()
    m = write_map(walk, ter, objs)
    problems, reach = check_plan(walk, m)
    t = to_town(ter, kind, walk)
    place_forest(t, kind, objs)
    t.objs = objs
    ground = mt.draw_ground(t)
    wm = smooth_water(ground, t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    r1.paint_forest_floor(ground, kind)
    fk.paint_bridges(ground, [b for b in bridges if b[1] not in (34, 35)])
    paint_water_features(ground, t, kind, bridges)
    pond_rim(ground, wm)
    paint_paths_extra(ground, ter)
    wheel = mt_wheel()
    wx = WHEEL_CELL[0] * T + 16 + WHEEL_OFS[0] - 20
    wy = WHEEL_CELL[1] * T + 16 + WHEEL_OFS[1]
    ground.alpha_composite(wheel, (wx - wheel.width // 2, wy - wheel.height // 2))
    above = draw_objects(ground, t)
    ground.save(os.path.join(OUT, 'kogane_crossing_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'kogane_crossing_above.png'), optimize=True)
    lights_layer(t, objs).save(os.path.join(OUT, 'kogane_crossing_lights.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev.resize((prev.width // 2, prev.height // 2), Image.LANCZOS).save(os.path.join(ROOT, 'tools', 'preview', 'kogane_full.png'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'kogane_full_1x.png'))
    print('kogane: %dx%d, %d walkable reachable tiles, %d objects' % (W, H, reach, len(objs)))
    for p in problems:
        print('  PROBLEM:', p)


def mt_wheel():
    """A wooden water wheel: rim, spokes and paddles, half in the water."""
    img = new(2 * T + 8, 2 * T + 8)
    d = ImageDraw.Draw(img)
    cx, cy, R = img.width // 2, img.height // 2, 32
    wood, wood_d, wood_l = hexc('a0643a'), hexc('6a3e22'), hexc('c8864e')
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=wood_d, width=5)
    d.ellipse([cx - R + 2, cy - R + 2, cx + R - 2, cy + R - 2], outline=wood, width=2)
    for i in range(8):
        a = i * math.pi / 4
        x1, y1 = cx + math.cos(a) * (R - 3), cy + math.sin(a) * (R - 3)
        d.line([(cx, cy), (x1, y1)], fill=wood_d, width=3)
        d.line([(cx, cy), (x1, y1)], fill=wood, width=1)
        px, py = cx + math.cos(a) * (R + 1), cy + math.sin(a) * (R + 1)
        d.rectangle([px - 3, py - 3, px + 3, py + 3], fill=wood_l, outline=wood_d)
    ellipse(d, cx - 6, cy - 6, 12, 12, wood_d)
    ellipse(d, cx - 3, cy - 3, 6, 6, wood_l)
    rect(d, cx - 30, cy + 20, 60, 6, (220, 240, 255, 150))
    return outline(img)


if __name__ == '__main__':
    main()
