"""Skystep Haven: the town on floating islands at the top of the Windline Ropeway (Chapter 2).

Three islands joined by rope bridges, held in place by old ropeway anchor chains that hang down into the clouds:
  west    the ropeway's top station, where the car docks
  middle  the town: Pell's Workshop, the Lodge, two houses, a stone plaza with the Wind Bell pole and prayer flags,
          the healer's tent and a market stall; a rope bridge north leads out to the Skysteps
  east    Captain Wren's lookout with its big brass telescope

    python tools/make_skystep_haven.py

Writes data/maps/skystep_haven.json (keeps hand edits to people), the ground and above pictures in
assets/overworld/route1_destinations/, and tools/preview/skystep_haven.png. Uses the town kit for grass, paths and
houses (tools/make_town.py) and tools/sky_islands.py for the sky, rock and bridges.
"""
import json
import math
import os

from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
import make_kogane_art as kg
import sky_islands as sk
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 44, 30
MAP = os.path.join(ROOT, 'data', 'maps', 'skystep_haven.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'skystep_haven.png')

WEST = sk.oval(7.0, 16.0, 6.0, 5.2, W, H, 0.10, 'west')
MID = sk.oval(24.5, 15.0, 11.4, 12.0, W, H, 0.07, 'middle')
EAST = sk.oval(39.5, 17.0, 4.2, 3.8, W, H, 0.12, 'east')
BRIDGE_W = [(x, y) for x in range(13, 15) for y in (16, 17)]
BRIDGE_E = [(x, y) for x in range(35, 36) for y in (16, 17)]
BRIDGE_N = [(x, y) for x in (24, 25) for y in range(0, 4)]

HOUSE = dict(w=5, h=4, roof='gable', wall='plain', doors=[2], windows=[1, 3], flowerbox=True, pots=True, over=14)
BUILDINGS = [
    ('pell_workshop', "Pell's Workshop", 16, 6, dict(HOUSE, w=6, roof_c=hexc('4a62b0'), wall_c=hexc('f2e8d4'), doors=[2],
                                                      windows=[1, 4], door_c=hexc('7a4a2a'), curtains=hexc('f2d690'),
                                                      sign='WORKSHOP', sign_c=hexc('2e3e78'), chimney=True)),
    ('haven_house_1', 'Wren House', 28, 6, dict(HOUSE, roof_c=hexc('3e8ab0'), wall_c=hexc('f6f2e8'), door_c=hexc('5a7a3a'),
                                                curtains=hexc('c8e0f4'), shutters=hexc('3e8ab0'))),
    ('haven_lodge', 'Skystep Lodge', 27, 19, dict(HOUSE, w=6, roof_c=hexc('4a62b0'), wall_c=hexc('efe2c8'), doors=[3],
                                                  windows=[1, 4.6], door_c=hexc('8a4a3a'), curtains=hexc('f8d0c0'),
                                                  sign='LODGE', sign_c=hexc('8a4a3a'))),
    ('haven_house_2', 'Bell House', 16, 19, dict(HOUSE, roof_c=hexc('5a7ad0'), wall_c=hexc('fbf6ea'), door_c=hexc('3a5a8a'),
                                                 curtains=hexc('f4c0c8'), gable=True)),
]
PLAZA = [(x, y) for x in range(21, 29) for y in range(11, 16)]
BELL = (24, 12)                       # the Wind Bell pole in the middle of the plaza (2 wide)
STATION = (2, 11, 9, 3)               # the ropeway top station on the west island
TENT = (31, 12, 2, 2)                 # the healer's tent
STALL = (19, 13, 2, 1)                # the market stall
SCOPE = (40, 15)                      # Captain Wren's telescope
SIGNS = {'haven_sign': (23, 5), 'haven_station_sign': (10, 14), 'haven_bell': (24, 12), 'haven_scope': (40, 15),
         'haven_north_sign': (26, 5)}
BENCHES = [(21, 18), (36, 19)]
PLANTERS = [(21, 10), (28, 10), (22, 18), (27, 18)]


def paths():
    p = set()
    for x in range(3, 37):
        for y in (16, 17):
            p.add((x, y))
    for y in range(0, 17):
        for x in (24, 25):
            p.add((x, y))
    for x, y, w, h in ((18, 10, 1, 6), (30, 10, 1, 6)):
        for xx in range(x, x + w):
            for yy in range(y, y + h):
                p.add((xx, yy))
    for y in range(18, 24):                  # down between the lower houses to the lower lane
        p.add((24, y))
        p.add((25, y))
    for x in range(17, 32):                  # the lower lane in front of the Bell House and the Lodge
        p.add((x, 23))
    for x in range(36, 42):
        p.add((x, 18))
    for y in (14, 15):
        for x in range(4, 10):
            p.add((x, y))
    return p


def islands():
    return WEST | MID | EAST


def cells_of(box):
    x, y, w, h = box
    return {(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)}


def walk_grid():
    isl = islands()
    rim = {c for c in isl if any((c[0] + dx, c[1] + dy) not in isl for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    walk = (isl - rim) | set(BRIDGE_W) | set(BRIDGE_E) | set(BRIDGE_N)
    for c in BRIDGE_W + BRIDGE_E:          # the bridge heads cross the rim
        for dx in (-1, 1):
            n = (c[0] + dx, c[1])
            if n in isl:
                walk.add(n)
    for c in BRIDGE_N:
        if (c[0], c[1] + 1) in isl:
            walk.add((c[0], c[1] + 1))
    blocked = set()
    for bid, name, x, y, spec in BUILDINGS:
        blocked |= cells_of((x, y, spec['w'], spec['h']))
    blocked |= cells_of(STATION) | cells_of(TENT) | cells_of(STALL) | {SCOPE, BELL, (BELL[0] + 1, BELL[1])}
    blocked |= set(SIGNS.values()) | set(BENCHES) | set(PLANTERS)
    return walk - blocked, isl


def town():
    walk, isl = walk_grid()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    p = paths()
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if c in PLAZA:
                t.t[y][x] = '#'
            elif c in p and c in isl:
                t.t[y][x] = '='
            else:
                t.t[y][x] = '.'
    for (x, y) in [(20, 8), (31, 9), (21, 21), (28, 22), (35, 15), (6, 19), (9, 20), (38, 20), (41, 17), (17, 13), (22, 24), (27, 24)]:
        if (x, y) in walk and t.t[y][x] == '.':
            t.t[y][x] = '*'
    for bid, name, x, y, spec in BUILDINGS:
        t.building(bid, name, x, y, spec)
    for c in BENCHES:
        t.objs.append(dict(kind='bench', x=c[0], y=c[1], w=1, h=1, blocks=True))
    for c in PLANTERS:
        t.objs.append(dict(kind='planter', x=c[0], y=c[1], w=1, h=1, blocks=True))
    for sid, c in SIGNS.items():
        if sid not in ('haven_bell', 'haven_scope'):
            t.obj('sign', *c)
    # a few trees and bushes on the island edges, away from paths and doors
    used = set()
    for bid, name, x, y, spec in BUILDINGS:
        used |= cells_of((x - 1, y - 1, spec['w'] + 2, spec['h'] + 3))
    free = {c for c in isl if c not in walk and c not in used and c not in cells_of(STATION) and c not in cells_of(TENT)}
    for (x, y) in sorted(free):
        r = rng('hvtree', x, y).random()
        if r < 0.10 and (x, y + 1) in isl:
            t.objs.append(dict(kind='small_pine', x=x, y=y, w=1, h=1, blocks=True))
        elif r < 0.2:
            t.obj('bush', x, y)
    return t, walk, isl


def render(t, o):
    if o['kind'] == 'bench':
        return mt.obj_bench()
    if o['kind'] == 'planter':
        return mt.obj_planter()
    if o['kind'] == 'building':
        return mt.draw_building(o['spec'])
    return r1.render(t, o)


# ---------------------------------------------------------------- landmarks

def paint_station(img, above):
    """The ropeway's top station: a plank deck on the west island's edge, a blue-roofed frame, the drive wheel, the
    cable coming up out of the clouds and the red car docked in its berth."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    x, y, w, h = STATION
    x0, x1 = x * T + 4, (x + w) * T - 4
    y0, y1 = y * T - 10, (y + h) * T
    rect(d, x0 - 2, y1 - 4, x1 - x0 + 4, 8, (20, 50, 30, 70))
    rect(d, x0, y0 + 20, x1 - x0, y1 - y0 - 20, sk.PLANK)
    for yy in range(y0 + 20, y1, 8):
        hline(d, x0, yy, x1 - x0, sk.PLANK_D)
        hline(d, x0, yy + 1, x1 - x0, sk.PLANK_L)
    for px in range(x0 + 8, x1, 44):
        rect(d, px, y0 - 22, 7, y1 - y0 + 10, hexc('7a4422'))
        vline(d, px + 1, y0 - 22, y1 - y0 + 10, hexc('c07840'))
    # roof
    a.polygon([(x0 - 12, y0 - 8), (x0 + 20, y0 - 34), (x1 - 20, y0 - 34), (x1 + 12, y0 - 8)], fill=hexc('4a62b0'), outline=hexc('2e3e78'))
    for k in range(4):
        a.line([(x0 - 12 + k * 6, y0 - 8 - k * 7), (x1 + 12 - k * 6, y0 - 8 - k * 7)], fill=hexc('7a92d8') if k % 2 else hexc('3a52a0'))
    sk.flag_line(above, (x0 - 10, y0 - 6), (x1 + 10, y0 - 6), seed=1, sag=8)
    # drive wheel
    cx, cy = x0 + 36, y0 + 4
    d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], outline=hexc('3c3c44'), width=4)
    for ang in range(0, 360, 60):
        r = math.radians(ang)
        d.line([(cx, cy), (cx + math.cos(r) * 18, cy + math.sin(r) * 18)], fill=hexc('5c5c66'), width=2)
    ellipse(d, cx - 4, cy - 4, 8, 8, hexc('8a8a96'))
    # the cable comes up from the clouds at the bottom left and over the wheel
    for off in (-3, 3):
        a.line([(-10, 26 * T), (cx - 18, cy + off)], fill=hexc('3a3e48'), width=2)
        a.line([(-10, 26 * T - 1), (cx - 18, cy + off - 1)], fill=hexc('8a92a2'), width=1)
    # the docked car
    kx, ky = x0 + 100, y0 + 4
    a.line([(kx, ky - 16), (kx, ky)], fill=hexc('3a3e48'), width=2)
    a.rounded_rectangle([kx - 18, ky, kx + 18, ky + 26], radius=4, fill=hexc('c84a3a'), outline=hexc('5a1e18'))
    rect(a, kx - 14, ky + 4, 28, 10, hexc('cfe6f4'))
    hline(a, kx - 14, ky + 5, 28, hexc('eaf6fc'))
    vline(a, kx, ky + 4, 10, hexc('5a1e18'))
    rect(a, kx - 18, ky + 20, 36, 3, hexc('8a2a20'))
    # a sign board with the station name
    rect(d, x1 - 70, y0 + 26, 56, 14, hexc('f4e8c8'))
    rect(d, x1 - 70, y0 + 26, 56, 2, hexc('7a5430'))
    rect(d, x1 - 66, y0 + 31, 48, 3, hexc('4a62b0'))
    rect(d, x1 - 66, y0 + 35, 34, 2, hexc('7a5430'))


def paint_bell(img, above):
    """The Wind Bell: a tall red-lacquered post in the plaza with a bronze bell, and prayer flags strung from its
    top out to the houses."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    bx, by = BELL[0] * T + 32, BELL[1] * T + 28
    ellipse(d, bx - 20, by - 6, 40, 12, (30, 40, 30, 70))
    rect(d, bx - 14, by - 10, 28, 10, hexc('8e8c88'))
    hline(d, bx - 14, by - 10, 28, hexc('aeaca6'))
    top = by - 118
    for layer, y0, y1 in ((d, by - 40, by - 10), (a, top, by - 40)):
        rect(layer, bx - 4, y0, 8, y1 - y0, hexc('b8402e'))
        vline(layer, bx - 3, y0, y1 - y0, hexc('e06a50'))
        vline(layer, bx + 3, y0, y1 - y0, hexc('7a2618'))
    rect(a, bx - 26, top + 10, 52, 6, hexc('6e4626'))
    hline(a, bx - 26, top + 10, 52, hexc('b07a48'))
    a.polygon([(bx - 30, top + 12), (bx, top - 6), (bx + 30, top + 12)], fill=hexc('4a62b0'), outline=hexc('2e3e78'))
    # the bell
    ellipse(a, bx - 9, top + 14, 18, 12, hexc('c8902c'))
    a.polygon([(bx - 9, top + 20), (bx + 9, top + 20), (bx + 15, top + 46), (bx - 15, top + 46)], fill=hexc('c8902c'), outline=hexc('6a4a18'))
    rect(a, bx - 16, top + 44, 32, 4, hexc('a87420'))
    hline(a, bx - 14, top + 40, 28, hexc('e8b850'))
    hline(a, bx - 11, top + 28, 22, hexc('a87420'))
    vline(a, bx - 6, top + 18, 24, hexc('f2d080'))
    vline(a, bx - 5, top + 18, 20, hexc('fbe8b0'))
    ellipse(a, bx - 4, top + 47, 8, 6, hexc('6a4a18'))
    sk.chime(above, bx - 22, top + 18)
    sk.chime(above, bx + 22, top + 18)
    return (bx, top + 12)


def paint_tent(img, above):
    """The healer's tent: white canvas with a green leaf mark, a red pennant and a bench of jars."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    x, y, w, h = TENT
    x0, x1 = x * T + 2, (x + w) * T - 2
    y1 = (y + h) * T
    ellipse(d, x0 - 4, y1 - 8, x1 - x0 + 8, 12, (30, 50, 30, 70))
    rect(d, x0, y1 - 34, x1 - x0, 32, hexc('f4f0e4'))
    for k in range(0, x1 - x0, 8):
        vline(d, x0 + k, y1 - 34, 32, hexc('dcd6c4'))
    rect(d, (x0 + x1) // 2 - 9, y1 - 30, 18, 28, hexc('3a5a3a'))      # the open flap
    rect(d, (x0 + x1) // 2 - 7, y1 - 28, 14, 26, hexc('2a3a2a'))
    a.polygon([(x0 - 8, y1 - 30), ((x0 + x1) // 2, y1 - 66), (x1 + 8, y1 - 30)], fill=hexc('f8f4ea'), outline=hexc('a8a294'))
    a.line([((x0 + x1) // 2, y1 - 66), (x0 - 8, y1 - 30)], fill=hexc('dcd6c4'))
    # a green leaf mark on the canvas
    lx, ly = (x0 + x1) // 2, y1 - 46
    a.polygon([(lx, ly - 8), (lx + 7, ly), (lx, ly + 8), (lx - 7, ly)], fill=hexc('5ab85a'), outline=hexc('2e7a3a'))
    vline(a, lx, ly - 6, 12, hexc('2e7a3a'))
    vline(a, (x0 + x1) // 2, y1 - 84, 18, hexc('7a5028'))
    a.polygon([((x0 + x1) // 2 + 1, y1 - 84), ((x0 + x1) // 2 + 16, y1 - 80), ((x0 + x1) // 2 + 1, y1 - 76)], fill=hexc('e84a3a'))


def paint_stall(img, above):
    """A market stall with a striped awning and crates of sky-fruit."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    x, y, w, h = STALL
    x0, x1 = x * T + 2, (x + w) * T - 2
    y1 = (y + h) * T
    rect(d, x0, y1 - 22, x1 - x0, 20, hexc('9a6236'))
    hline(d, x0, y1 - 22, x1 - x0, hexc('c08a50'))
    for k, c in enumerate((hexc('f2c84a'), hexc('e84a3a'), hexc('8ad866'), hexc('f6a04a'))):
        for j in range(3):
            ellipse(d, x0 + 4 + k * 14 + j * 3, y1 - 28 + (j % 2) * 2, 6, 6, c)
    for px in (x0 + 2, x1 - 6):
        rect(d, px, y1 - 56, 4, 36, hexc('6e4626'))
    for k in range(0, x1 - x0 + 8, 8):
        rect(a, x0 - 4 + k, y1 - 62, 4, 12, hexc('4a9ae8'))
        rect(a, x0 + k, y1 - 62, 4, 12, hexc('f6f2e8'))
    hline(a, x0 - 4, y1 - 62, x1 - x0 + 8, hexc('2e6aa8'))


def paint_scope(img, above):
    """Captain Wren's lookout: a brass telescope on a tripod, pointed at the Skysteps."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    sx, sy = SCOPE[0] * T + 16, SCOPE[1] * T + 28
    for dx in (-10, 0, 10):
        d.line([(sx, sy - 22), (sx + dx, sy)], fill=hexc('5a3a22'), width=3)
    a.line([(sx - 14, sy - 16), (sx + 12, sy - 34)], fill=hexc('8a5a20'), width=7)
    a.line([(sx - 14, sy - 16), (sx + 12, sy - 34)], fill=hexc('d8a845'), width=5)
    a.line([(sx - 12, sy - 19), (sx + 10, sy - 34)], fill=hexc('f2d080'), width=1)
    ellipse(a, sx + 8, sy - 39, 9, 9, hexc('6a4a18'))
    ellipse(a, sx + 10, sy - 37, 5, 5, hexc('cfe6f4'))


def main():
    t, walk, isl = town()
    ground = mt.draw_ground(t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    above = new(W * T, H * T)
    sky = sk.sky(W, H, seed=7)
    sk.puffs(sky, W, H, seed=7, n=12)
    sk.apply_sky(ground, isl, sky, W, H)
    sk.undersides(ground, isl, W, H, seed=7)
    sk.chains(ground, [(6 * T, 22 * T + 10, 150), (20 * T, 28 * T, 80), (30 * T, 28 * T + 4, 90), (39 * T + 8, 21 * T, 140)])
    sk.rope_bridge(ground, above, BRIDGE_W)
    sk.rope_bridge(ground, above, BRIDGE_E)
    sk.rope_bridge(ground, above, BRIDGE_N, horizontal=False)
    paint_station(ground, above)
    paint_tent(ground, above)
    paint_stall(ground, above)
    paint_scope(ground, above)
    kg.render = render
    kg.W, kg.H = W, H
    kg.ABOVE = ('building', 'small_pine', 'sign', 'tree')
    objs = kg.draw_objects(ground, t)
    above.alpha_composite(objs)
    bell_top = paint_bell(ground, above)
    # prayer flags from the Wind Bell to the four buildings' roofs
    for i, (bid, name, x, y, spec) in enumerate(BUILDINGS):
        rx = x * T + spec['w'] * T // 2
        ry = y * T + 10 if y < BELL[1] else y * T + 6
        sk.flag_line(above, bell_top, (rx, ry), seed=i, sag=12)
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'skystep_haven_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'skystep_haven_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    write_map(t, walk)
    print('skystep haven drawn:', len(t.objs), 'objects,', len(walk), 'walkable cells')


def write_map(t, walk):
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    for y in range(H):
        for x in range(W):
            ch = t.t[y][x]
            terrain[y][x] = '=' if ch in '=#' else ('*' if ch == '*' else '.')
    for c in BRIDGE_W + BRIDGE_E + BRIDGE_N:
        terrain[c[1]][c[0]] = '+'
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    data = {
        'id': 'skystep_haven',
        'name': 'Skystep Haven',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': old.get('music', 'town'),
        'ambience': old.get('ambience', 'wind'),
        'ground': 'res://assets/overworld/route1_destinations/skystep_haven_ground.png',
        'above': 'res://assets/overworld/route1_destinations/skystep_haven_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [{'x': x, 'y': 0, 'kind': 'step', 'to': 'skysteps', 'spawn': 'entrance', 'quiet': True,
                   'require_flag': 'skysteps_open',
                   'blocked_line': "A girl with a rope over her shoulder blocks the bridge. \"Nope. Nobody goes out on the Skysteps until Pell says so.\""}
                  for x in (24, 25)],
        'spawns': {'entrance': [6, 15, 'down'], 'from_ropeway': [6, 15, 'down'], 'from_skysteps': [24, 1, 'down']},
        'signs': [{'id': k, 'cells': [list(v)] if k != 'haven_bell' else [list(v), [v[0] + 1, v[1]]]} for k, v in SIGNS.items()],
        'buildings': [dict(id=b['id'], name=b['name'], x=b['x'], y=b['y'], w=b['w'], h=b['h'], doors=b['doors']) for b in t.buildings],
        'npcs': old.get('npcs') or default_npcs(),
    }
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def default_npcs():
    return [
        {'id': 'haven_attendant', 'sprite': 'route1_worker', 'x': 8, 'y': 15, 'facing': 'left', 'move': 'still'},
        {'id': 'haven_pell', 'sprite': 'grandpa', 'x': 19, 'y': 11, 'facing': 'down', 'move': 'look'},
        {'id': 'haven_oona', 'sprite': 'nurse', 'x': 31, 'y': 14, 'facing': 'down', 'move': 'still'},
        {'id': 'haven_ade', 'sprite': 'kogane_vendor', 'x': 19, 'y': 14, 'facing': 'down', 'move': 'still', 'event': 'shop', 'shop': 'haven'},
        {'id': 'haven_wren', 'sprite': 'ranger', 'x': 39, 'y': 16, 'facing': 'left', 'move': 'look'},
        {'id': 'haven_tic', 'sprite': 'kid', 'x': 22, 'y': 13, 'facing': 'right', 'move': 'wander', 'radius': 2},
        {'id': 'haven_toc', 'sprite': 'kogane_kid2', 'x': 27, 'y': 14, 'facing': 'left', 'move': 'wander', 'radius': 2},
        {'id': 'haven_nell', 'sprite': 'kogane_girl', 'x': 25, 'y': 4, 'facing': 'down', 'move': 'still'},
        {'id': 'haven_jun', 'sprite': 'rival_jun', 'x': 26, 'y': 9, 'facing': 'up', 'move': 'look', 'hide_if': 'rift_warden_defeated'},
        {'id': 'haven_lou', 'sprite': 'mayor', 'x': 32, 'y': 23, 'facing': 'left', 'move': 'still'},
    ]


if __name__ == '__main__':
    main()
