"""Lanternwick: the stilt town over the Lantern Lagoon (Chapter 4).

Plank streets on stilts over black water. Every house has a lantern by its door, and half of them have gone grey: each
time one dies, someone in town forgets something. From north to south:
  - the river mouth (the way north, Chapter 5)
  - the north row: the Lantern Hall (Granny Oona), the Inn, Sedge's home
  - the clinic boat and the mart boat, moored either side of the main street that runs in from the west gate
  - the Festival Square with the Lantern Tree: six big lanterns in the Stone colours, lit for each Stone you've woken
  - the canal, crossed by one plank bridge
  - the south row: Juniper's home, a house, the Ferry House, a house; the pier east to the Lantern Lagoon
  - the south boardwalk to the Mirror Grove, under a wall of fog until Jun's memory

    python tools/chapter4_kit.py         # first, if a kit piece changed
    python tools/make_lanternwick.py

Writes data/maps/lanternwick.json (keeps hand edits to people, music and ambience), the ground and above pictures in
assets/overworld/chapter4/, and tools/preview/lanternwick.png.
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import chapter4_kit as kit
from make_mire_path import stand
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 46, 38
MAP = os.path.join(ROOT, 'data', 'maps', 'lanternwick.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'lanternwick.png')
KIT = 'res://assets/overworld/kit/chapter4/props/'
ART = 'res://assets/overworld/chapter4/'

# buildings: id, kit picture, x, y, w, h (footprint cells), room it opens (None = locked), name
BUILDINGS = [
    ('lw_lantern_hall', 'lw_lantern_hall', 3, 4, 8, 3, 'lanternwick_hall', 'Lantern Hall'),
    ('lw_inn', 'lw_inn', 18, 4, 7, 3, 'lanternwick_inn', 'The Wick Inn'),
    ('lw_sedge', 'lw_home_sedge', 34, 5, 4, 2, 'lanternwick_sedge', "Sedge's Home"),
    ('lw_clinic', 'lw_clinic_boat', 4, 10, 5, 2, 'lanternwick_clinic', 'Clinic Boat'),
    ('lw_mart', 'lw_mart_boat', 36, 10, 5, 2, 'lanternwick_mart', 'Mart Boat'),
    ('lw_juniper', 'lw_home_juniper', 4, 20, 4, 2, 'lanternwick_juniper', "Juniper's Home"),
    ('lw_house_a', 'lw_home_a', 10, 20, 4, 2, None, 'A Stilt House'),
    ('lw_ferry', 'lw_ferry_house', 18, 20, 5, 2, 'lanternwick_ferry', 'Ferry House'),
    ('lw_house_b', 'lw_home_b', 28, 20, 4, 2, None, 'A Stilt House'),
]
TREE = (22, 9, 2, 2)               # the Lantern Tree's trunk cells (x, y, w, h)
GATE_ROWS = (12, 13)               # the west gate, at the west edge, from the Mire Path
BRIDGE = (22, 23)                  # the plank bridge over the canal (columns)
CANAL = (17, 18, 19)
FOG_ROWS = (31, 32, 33)            # the fog wall over the south boardwalk
SOUTH = (22, 23)                   # the south boardwalk's columns
LAMPS = [(1, 11), (13, 11), (15, 14), (31, 14), (30, 11), (44, 11), (14, 9), (31, 9), (1, 6), (44, 6),
         (21, 16), (24, 16), (2, 24), (16, 24), (33, 24), (44, 26), (21, 27), (24, 27)]
# square furniture: (kit, picture, centre x cell, bottom row, blocked cells)
SQUARE_PROPS = [('k2', 'market_stall', 17.0, 10, [(16, 10), (17, 10)]), ('k2', 'market_stall', 29.0, 10, [(28, 10), (29, 10)]),
                ('k2', 'barrel', 15.5, 15, [(15, 15)]), ('k2', 'crates', 30.0, 15, [(29, 15), (30, 15)]),
                ('k2', 'bench', 19.0, 15, [(18, 15), (19, 15)]), ('k2', 'bench', 27.0, 15, [(26, 15), (27, 15)]),
                ('k2', 'planter_a', 15.5, 9, [(15, 9)]), ('k2', 'planter_b', 30.5, 9, [(30, 9)]),
                ('k2', 'barrel', 42.5, 8, [(42, 8)]), ('k2', 'crates', 3.0, 23, [(2, 23), (3, 23)])]
SIGNS = {'lw_town_sign': (2, 11), 'lw_tree_plaque': (24, 11), 'lw_pier_sign': (34, 24), 'lw_south_sign': (21, 29),
         'lw_river_sign': (24, 2)}
DOOR_LINES = {'lw_house_a': ['The door is shut. Through the window, someone is reading the same page over and over.'],
              'lw_house_b': ['The door is shut. A note on it says: "Back soon. (Where did I go?)"']}


def door_cell(b):
    _id, _pic, x, y, w, h = b[:6]
    return (x + w // 2, y + h - 1)


def boards():
    """Every plank cell (streets, square, platforms under the houses, bridge, pier, south boardwalk)."""
    b = set()
    for x in range(2, 44):                       # the north street
        for y in (7, 8):
            b.add((x, y))
    for x in range(15, 31):                      # the Festival Square
        for y in range(9, 17):
            b.add((x, y))
    for x in range(0, 45):                       # the main street from the west gate
        for y in GATE_ROWS:
            b.add((x, y))
    for (bid, _p, x, y, w, h, *_r) in BUILDINGS:  # boats and houses sit on their own decks
        boat = 'boat' in _p
        for xx in range(x - (0 if boat else 1), x + w + (0 if boat else 1)):
            for yy in range(y - (0 if boat else 1), y + h):
                b.add((xx, yy))
    for x in BRIDGE:                             # the plank bridge over the canal
        for y in range(16, 21):
            b.add((x, y))
    for x in range(2, 44):                       # the south street
        for y in (22, 23):
            b.add((x, y))
    for x in range(18, 45):                      # the pier east to the lagoon
        for y in (24, 25):
            b.add((x, y))
    for x in SOUTH:                              # the south boardwalk to the Mirror Grove
        for y in range(24, H):
            b.add((x, y))
    for x in (24, 25):                           # the landing stage north to the river mouth
        for y in range(1, 3):
            b.add((x, y))
    return b


def blocked_cells():
    bl = set()
    for (bid, _p, x, y, w, h, *_r) in BUILDINGS:
        for xx in range(x, x + w):
            for yy in range(y, y + h):
                bl.add((xx, yy))
    tx, ty, tw, th = TREE
    for xx in range(tx, tx + tw):
        for yy in range(ty, ty + th):
            bl.add((xx, yy))
    for c in SIGNS.values():
        bl.add(c)
    for (_k, _n, _cx, _row, cells) in SQUARE_PROPS:
        bl.update(cells)
    return bl


def walk_cells():
    return (boards() - blocked_cells()) - {(x, y) for x in (24, 25) for y in (1,)}


def build():
    b = boards()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    mt.P.update(
        grass=hexc('5e7a48'), grass_d=hexc('3e5636'), grass_l=hexc('7a9658'), grass_hi=hexc('98b072'), meadow=hexc('56723e'),
        water=hexc('1c2e30'), water_d=hexc('122022'), water_l=hexc('34504c'), foam=hexc('56746a'), bank=hexc('4a3e30'),
        plank=hexc('8a7458'), plank_d=hexc('54442f'), plank_l=hexc('a89070'),
    )
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            t.t[y][x] = '+' if (x, y) in b else '~'
    return t, b


def paint_water(img, b):
    d = ImageDraw.Draw(img)
    for y in range(H):
        for x in range(W):
            if (x, y) in b:
                continue
            r = rng('lwwater', x, y)
            roll = r.random()
            if roll < 0.06:
                img.alpha_composite(kit.prop('lily_' + 'abc'[r.randint(0, 2)]), (x * T, y * T))
            elif roll < 0.14:
                px, py = x * T + r.randint(2, 18), y * T + r.randint(6, 26)
                hline(d, px, py, 10, kit.BOG[3])
    # the river mouth in the north runs a little faster: streaks of current
    for k in range(50):
        r = rng('lwriver', k)
        x, y = r.randrange(0, W * T), r.randrange(0, 2 * T)
        hline(d, x, y, r.randint(8, 22), kit.BOG[3] if k % 3 else kit.BOG[4])


def paint_rails(img, b):
    """Short posts with rope rails along street edges over the water (every other cell)."""
    d = ImageDraw.Draw(img)
    for (x, y) in sorted(b):
        if (x, y + 1) not in b and y + 1 < H and y % 1 == 0 and x % 2 == 0:
            rect(d, x * T + 13, y * T + T - 12, 5, 14, kit.INK)
            rect(d, x * T + 14, y * T + T - 12, 3, 13, kit.OLDWOOD[2])
        for dx in (-1, 1):
            if (x + dx, y) not in b and 0 <= x + dx < W and y % 2 == 0:
                px = x * T + (1 if dx < 0 else T - 5)
                rect(d, px, y * T + 6, 4, 12, kit.INK)
                rect(d, px + 1, y * T + 6, 2, 11, kit.OLDWOOD[2])


def paint_buildings(img, above):
    for (bid, pic, x, y, w, h, *_r) in BUILDINGS:
        p = kit.prop(pic)
        boat = 'boat' in pic
        bottom = (y + h) * T + (22 if boat else 8)
        stand(img, above, p, (x + w / 2) * T, bottom, (y + 1) * T - (0 if boat else 6), shadow=not boat)
    tx, ty, tw, th = TREE
    stand(img, above, kit.prop('lantern_tree'), (tx + tw / 2) * T, (ty + th) * T + 4, ty * T + 20)


def paint_square(img, above):
    """The Festival Square: a ring of darker planks round the tree, bunting overhead, lamp posts."""
    d = ImageDraw.Draw(img)
    cx, cy = 23 * T, 11 * T + 8
    for k in range(3):
        d.ellipse([cx - 120 + k * 4, cy - 60 + k * 3, cx + 120 - k * 4, cy + 60 - k * 3], outline=kit.OLDWOOD[1], width=2)
    above.alpha_composite(kit.prop('bunting_6'), (15 * T + 8, 9 * T - 6))
    above.alpha_composite(kit.prop('bunting_6'), (25 * T - 8, 9 * T - 6))
    import chapter2_kit as k2
    for (_k, name, cx, row, _cells) in SQUARE_PROPS:
        pic = k2.prop(name)
        stand(img, above, pic, cx * T, (row + 1) * T - 2, row * T + 4)
    for (x, y) in LAMPS:
        stand(img, above, kit.prop('lamp_post_grey'), x * T + 16, (y + 1) * T - 2, y * T + 6, shadow=False)
    # rowboats tied up in the water, and reeds at the town's edges
    for (x, y) in ((12, 14), (33, 14), (28, 26), (8, 26), (40, 2), (6, 1)):
        img.alpha_composite(mt.obj_rowboat(), (x * T, y * T))
    b = boards()
    for y in range(H):
        for x in range(W):
            if (x, y) in b or (x in (0, 1, W - 2, W - 1) and y in (10, 11, 12, 13, 14)):
                continue
            edge = x < 2 or x > W - 3 or y > H - 6
            if edge and rng('lwreed', x, y).random() < 0.3:
                stand(img, above, kit.prop('reeds_' + 'abc'[(x + y) % 3]), x * T + 16, (y + 1) * T - 2, y * T + 12, shadow=False)


def paint_gates(img, above):
    # the west gate frame over the main street's west end (open: you came in this way)
    pic = kit.prop('west_gate_open').rotate(0)
    stand(img, above, pic, 1 * T, (GATE_ROWS[-1] + 1) * T + 4, GATE_ROWS[0] * T - 4, shadow=False)
    # the river landing in the north: mooring posts
    d = ImageDraw.Draw(img)
    for x in (24 * T + 2, 26 * T - 6):
        rect(d, x, 0, 6, 3 * T, kit.INK)
        rect(d, x + 1, 0, 4, 3 * T, kit.OLDWOOD[1])


FESTIVAL_BUNTING = [(16, 10), (26, 10), (17, 16), (25, 16)]
FESTIVAL_FLOATS = [(6, 31), (12, 34), (30, 30), (37, 34), (43, 29), (3, 17), (44, 17), (15, 28)]


def overlays():
    out = []
    # the Lantern Tree's six lanterns: each lights once its Stone is awake
    tx, ty, tw, th = TREE
    pic_w, pic_h = 160, 176
    ox = int((tx + tw / 2) * T - pic_w / 2)
    oy = int((ty + th) * T + 4 - pic_h)
    for stone, (lx, ly) in zip(kit.STONE_ORDER, kit.LANTERN_TREE_SPOTS):
        out.append({'texture': KIT + 'tree_light_%s.png' % stone, 'x': ox + lx - 14, 'y': oy + ly - 14,
                    'show_if': 'stone_awake_' + stone, 'front': True})
    # every street lamp lights when the town is relit
    for (x, y) in LAMPS:
        out.append({'texture': KIT + 'lamp_post_lit.png', 'x': x * T + 3, 'y': (y + 1) * T - 2 - 64, 'show_if': 'lw_relit'})
    # the Lantern Festival (every 7th night once the town is relit, LanternScenes.festival_check): bunting over the
    # square and lanterns floating on the water
    for (x, y) in FESTIVAL_BUNTING:
        out.append({'texture': KIT + 'bunting_6.png', 'x': x * T, 'y': y * T - 6, 'show_if': 'lw_festival_night', 'front': True})
    for k, (x, y) in enumerate(FESTIVAL_FLOATS):
        out.append({'texture': KIT + 'tree_light_%s.png' % kit.STONE_ORDER[k % 6], 'x': x * T - 6, 'y': y * T - 16,
                    'show_if': 'lw_festival_night', 'pulse': True})
    # the fog wall on the south boardwalk, until Jun's memory clears the way
    out.append({'texture': KIT + 'fog_wall.png', 'x': SOUTH[0] * T + T - 96, 'y': FOG_ROWS[0] * T - 16,
                'blocks': [[x, FOG_ROWS[1]] for x in SOUTH], 'hide_if': 'lw_jun_memory', 'front': True})
    return out


def write_map():
    walk = walk_cells()
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['~'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    for (x, y) in boards():
        terrain[y][x] = '+'
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    warps = [{'x': 0, 'y': y, 'kind': 'step', 'to': 'mire_path', 'spawn': 'from_lanternwick', 'quiet': True} for y in GATE_ROWS] + \
            [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'mirror_grove_maze', 'spawn': 'entrance', 'quiet': True} for x in SOUTH]
    spawns = {'entrance': [1, 12, 'right'], 'from_mire': [1, 12, 'right'], 'from_lagoon': [42, 24, 'left'], 'from_grove': [SOUTH[0], H - 2, 'up']}
    buildings = []
    for b in BUILDINGS:
        bid, _p, x, y, w, h, room, name = b
        dc = door_cell(b)
        buildings.append({'id': bid, 'name': name, 'x': x, 'y': y, 'w': w, 'h': h, 'doors': [list(dc)]})
        if room:
            warps.append({'x': dc[0], 'y': dc[1], 'kind': 'door', 'dir': 'up', 'to': room, 'spawn': 'entrance'})
            spawns['from_' + room.replace('lanternwick_', '')] = [dc[0], dc[1] + 1, 'down']
    data = {
        'id': 'lanternwick',
        'name': 'Lanternwick',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': 'lanternwick', 'music_fallback': 'town', 'ambience': 'river',
        'ground': ART + 'lanternwick_ground.png',
        'above': ART + 'lanternwick_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'buildings': buildings,
        'warps': warps,
        'spawns': spawns,
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()],
        'npcs': old.get('npcs') or default_npcs(),
        'overlays': overlays(),
    }
    for k in ('music', 'music_fallback', 'ambience', 'music_after', 'music_festival'):
        if k in old:
            data[k] = old[k]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    return data


def default_npcs():
    return [
        {'id': 'lw_oona', 'sprite': 'kogane_elder', 'x': 9, 'y': 8, 'facing': 'down', 'move': 'still'},
        {'id': 'lw_corwin', 'sprite': 'mayor', 'x': 26, 'y': 14, 'facing': 'left', 'move': 'look'},
        {'id': 'lw_marisol', 'sprite': 'kogane_fisher', 'x': 43, 'y': 24, 'facing': 'left', 'move': 'still'},
        {'id': 'lw_sedge', 'sprite': 'fisher', 'x': 40, 'y': 8, 'facing': 'down', 'move': 'still'},
        {'id': 'lw_juniper', 'sprite': 'kogane_kid2', 'x': 9, 'y': 23, 'facing': 'right', 'move': 'wander', 'radius': 2},
        {'id': 'lw_walker_baker', 'sprite': 'shopper', 'x': 17, 'y': 12, 'facing': 'right', 'move': 'wander', 'radius': 3},
        {'id': 'lw_walker_singer', 'sprite': 'girl', 'x': 27, 'y': 11, 'facing': 'down', 'move': 'wander', 'radius': 2},
        {'id': 'lw_walker_painter', 'sprite': 'kogane_painter', 'x': 33, 'y': 22, 'facing': 'left', 'move': 'still'},
        {'id': 'lw_walker_twins', 'sprite': 'kogane_student', 'x': 14, 'y': 7, 'facing': 'down', 'move': 'wander', 'radius': 2},
        {'id': 'lw_walker_guard', 'sprite': 'kogane_gate', 'x': 23, 'y': 29, 'facing': 'down', 'move': 'still'},
    ]


def main():
    t, b = build()
    ground = mt.draw_ground(t)
    above = new(W * T, H * T)
    paint_water(ground, b)
    paint_rails(ground, b)
    paint_square(ground, above)
    paint_buildings(ground, above)
    paint_gates(ground, above)
    write_map()
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'lanternwick_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'lanternwick_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    print('lanternwick drawn:', len(walk_cells()), 'walkable cells')


if __name__ == '__main__':
    main()
