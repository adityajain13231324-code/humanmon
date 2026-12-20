"""Skystep Haven: the town on floating islands at the top of the Windline Ropeway (Chapter 2).

Three islands joined by rope bridges and held in place by old anchor chains:
  west    the ropeway's Haven Station, where the car docks
  middle  the town: a flagstone plaza with the Wind Bell, Pell's Workshop and Wren House to the north, the Bell House
          and the Skystep Lodge to the south, the healer's tent and Ade's market stall; a rope bridge north leads out
          to the Skysteps
  east    Captain Wren's lookout deck with the brass telescope

    python tools/chapter2_kit.py      # first, if a kit piece changed
    python tools/make_skystep_haven.py

Every building, prop, deck and paving stone is a separate picture from the Chapter 2 kit
(assets/overworld/kit/chapter2/, made by tools/chapter2_kit.py), placed here on a grid with room around each one.
Grass and paths come from the town kit (tools/make_town.py) so the Haven matches the rest of the game.

Writes data/maps/skystep_haven.json (keeps the people already in it), the ground and above pictures in
assets/overworld/route1_destinations/, and tools/preview/skystep_haven.png.
"""
import json
import math
import os

from PIL import ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import sky_islands as sk
import detail_pass as dp
import chapter2_kit as kit
from pixelart import hexc, shade, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 48, 31
MAP = os.path.join(ROOT, 'data', 'maps', 'skystep_haven.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'skystep_haven.png')

WEST = sk.oval(6.0, 15.5, 5.3, 5.2, W, H, 0.08, 'west')
MID = sk.oval(26.0, 15.0, 11.6, 13.2, W, H, 0.05, 'middle')
EAST = sk.oval(43.5, 16.5, 3.9, 3.7, W, H, 0.10, 'east')
ROAD_Y = (16, 17)                    # the main road, west to east
NS_X = (25, 26)                      # the north road out to the Skysteps
BRIDGE_W = [(x, y) for x in range(11, 15) for y in ROAD_Y]
BRIDGE_E = [(x, y) for x in range(37, 40) for y in ROAD_Y]
BRIDGE_N = [(x, y) for x in NS_X for y in range(0, 3)]

# buildings: map id, name, kit picture, footprint x, y, w, h, door column, the room the door leads to (or None)
BUILDINGS = [
    ('pell_workshop', "Pell's Workshop", 'haven_workshop', 18, 5, 6, 4, 2, 'haven_workshop'),
    ('haven_house_1', 'Wren House', 'haven_house_wren', 29, 5, 5, 4, 2, None),
    ('haven_house_2', 'Bell House', 'haven_house_bell', 18, 19, 5, 4, 1, None),
    ('haven_lodge', 'Skystep Lodge', 'haven_lodge', 29, 19, 6, 4, 3, 'haven_lodge'),
]
STATION = (1, 11, 9, 3)              # the Haven Station footprint on the west island
PLAZA = (20, 10, 12, 6)              # x, y, w, h of the flagstones
BELL = [(25, 11), (26, 11)]          # the Wind Bell pavilion
TENT = (33, 11, 2, 2)
STALL = (18, 12, 2, 1)
SCOPE = (44, 15)
LAMPS = [(19, 10), (32, 10), (19, 15), (32, 15), (10, 15), (36, 15)]
BENCHES = [(28, 10), (25, 26)]
PLANTERS = [(21, 15), (29, 15), (22, 26), (28, 26), (23, 21)]
BARRELS = [(17, 8), (35, 22)]
CRATES = [(24, 8)]
BOLLARDS = [(3, 19), (20, 26), (31, 26), (44, 19)]
FLAGPOLES = [(46, 16)]
SIGNS = {'haven_sign': (16, 15), 'haven_station_sign': (11, 14), 'haven_bell': BELL, 'haven_scope': SCOPE,
         'haven_north_sign': (24, 4)}
DECK = [(x, y) for x in range(41, 47) for y in (14, 15)]   # the lookout's plank deck


def islands():
    return WEST | MID | EAST


def cells_of(box):
    x, y, w, h = box
    return {(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)}


def paths():
    p = set()
    for x in range(1, 47):
        for y in ROAD_Y:
            p.add((x, y))
    for y in range(0, 25):
        for x in NS_X:
            p.add((x, y))
    for x in range(18, 34):           # the lower lane in front of the Bell House and the Lodge
        p.add((x, 24))
    for y in range(14, 16):           # from the station door down to the road
        p.add((5, y))
        p.add((6, y))
    return p


def walk_grid():
    isl = islands()
    rim = {c for c in isl if any((c[0] + dx, c[1] + dy) not in isl for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    walk = (isl - rim) | set(BRIDGE_W) | set(BRIDGE_E) | set(BRIDGE_N)
    for c in BRIDGE_W + BRIDGE_E:
        for dx in (-1, 1):
            if (c[0] + dx, c[1]) in isl:
                walk.add((c[0] + dx, c[1]))
    for c in BRIDGE_N:
        if (c[0], c[1] + 1) in isl:
            walk.add((c[0], c[1] + 1))
    blocked = set()
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        blocked |= cells_of((x, y, w, h))
    blocked |= cells_of(STATION) | cells_of(TENT) | cells_of(STALL) | {SCOPE} | set(BELL)
    blocked |= set(LAMPS) | set(BOLLARDS) | set(FLAGPOLES) | set(BARRELS) | set(CRATES)
    blocked |= {c for b in BENCHES for c in (b, (b[0] + 1, b[1]))}
    blocked |= {c for b in PLANTERS for c in (b, (b[0] + 1, b[1]))}
    blocked |= {v for k, v in SIGNS.items() if isinstance(v, tuple)}
    return walk - blocked, isl


def town():
    walk, isl = walk_grid()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    p = paths()
    plaza = cells_of(PLAZA)
    for y in range(H):
        for x in range(W):
            c = (x, y)
            t.t[y][x] = '=' if (c in p and c in isl and c not in plaza) else '.'
    r = rng('hvflowers')
    for c in sorted(walk - p - plaza):
        if r.random() < 0.07:
            t.t[c[1]][c[0]] = '*'
    return t, walk, isl


def soft_shadow(img, box, alpha=80, blur=2):
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).ellipse(box, fill=(20, 50, 30, alpha))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(blur)))


def place(img, pic, cx, bottom, above=None, above_from=None):
    """Put a kit picture with its bottom centre at (cx, bottom). If above is given, the part of it higher than
    above_from is also drawn on the above layer, so people walking behind it are hidden by its top."""
    x, y = int(cx - pic.width / 2), int(bottom - pic.height)
    img.alpha_composite(pic, (x, y))
    if above is not None and above_from is not None and above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, int(above_from) - y)), (x, y))
    return x, y


def plaza_stones(img):
    """Flagstones from the kit, a kerb of long stones around them, and a brass compass rose in front of the bell."""
    x0, y0, w, h = PLAZA
    names = ['flagstone_a', 'flagstone_b', 'flagstone_c', 'flagstone_d']
    for yy in range(y0, y0 + h):
        for xx in range(x0, x0 + w):
            img.alpha_composite(kit.tile(names[(xx * 7 + yy * 3) % 4]), (xx * T, yy * T))
    d = ImageDraw.Draw(img)
    px0, py0, px1, py1 = x0 * T, y0 * T, (x0 + w) * T, (y0 + h) * T
    for (ax, ay, bx, by) in ((px0 - 4, py0 - 4, px1 + 4, py0), (px0 - 4, py1, px1 + 4, py1 + 4)):
        rect(d, ax, ay, bx - ax, by - ay, kit.STONE[2])
        hline(d, ax, ay, bx - ax, kit.STONE[3])
        hline(d, ax, by - 1, bx - ax, kit.STONE[0])
        for k in range(ax + 12, bx, 18):
            vline(d, k, ay, 4, kit.STONE[1])
    for (ax, ay, bx, by) in ((px0 - 4, py0, px0, py1), (px1, py0, px1 + 4, py1)):
        rect(d, ax, ay, bx - ax, by - ay, kit.STONE[2])
        vline(d, ax, ay, by - ay, kit.STONE[3])
        vline(d, bx - 1, ay, by - ay, kit.STONE[0])
    # where the roads meet the plaza the kerb opens
    for xx in NS_X:
        rect(d, xx * T, py0 - 4, T, 4, mt.P['path'])
        rect(d, xx * T, py1, T, 4, mt.P['path'])
    for yy in ROAD_Y:
        if y0 <= yy < y0 + h:
            rect(d, px0 - 4, yy * T, 4, T, mt.P['path'])
            rect(d, px1, yy * T, 4, T, mt.P['path'])
    # a compass rose inlaid in front of the bell
    cx, cy = 26 * T, 13 * T + 18
    for a in range(0, 360, 45):
        rr = math.radians(a)
        ln = 24 if a % 90 == 0 else 13
        d.polygon([(cx + math.cos(rr) * ln, cy + math.sin(rr) * ln * 0.55),
                   (cx + math.cos(rr + 1.3) * 4, cy + math.sin(rr + 1.3) * 3),
                   (cx + math.cos(rr - 1.3) * 4, cy + math.sin(rr - 1.3) * 3)],
                  fill=kit.BRASS[2] if a % 90 == 0 else kit.STONE[1], outline=kit.INK)
    ellipse(d, cx - 5, cy - 3, 10, 6, kit.BRASS[3])


def lookout_deck(img):
    xs = [c[0] for c in DECK]
    ys = [c[1] for c in DECK]
    x0, y0, x1, y1 = min(xs) * T, min(ys) * T, (max(xs) + 1) * T, (max(ys) + 1) * T
    d = ImageDraw.Draw(img)
    rect(d, x0 - 2, y0 - 2, x1 - x0 + 4, y1 - y0 + 8, kit.INK)
    for xx in range(x0, x1, T):
        for yy in range(y0, y1, T):
            img.alpha_composite(kit.tile('station_deck'), (xx, yy))
    rect(d, x0, y1, x1 - x0, 5, kit.PLANK[0])
    for xx in range(x0 + 4, x1, 16):
        vline(d, xx, y1, 5, kit.INK)


def door_steps():
    """The cells between each door and the plaza or lane: paved with flagstones, not sand, so a one-cell walk looks
    laid rather than worn."""
    out = set()
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        for yy in range(y + h, PLAZA[1] if y < PLAZA[1] else 24):
            out.add((x + dc, yy))
    return out


def door_mats(img):
    for (cx, cy) in sorted(door_steps()):
        img.alpha_composite(kit.tile('flagstone_%s' % 'abcd'[(cx + cy) % 4]), (cx * T, cy * T))
    d = ImageDraw.Draw(img)
    for (cx, cy) in door_steps():
        rect(d, cx * T, cy * T, 1, T, kit.STONE[0])
        rect(d, cx * T + T - 1, cy * T, 1, T, kit.STONE[0])
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        mx, my = (x + dc) * T + 4, (y + h) * T + 2
        col = hexc('b0503c') if to else hexc('8a7a5a')
        rect(d, mx, my, 24, 10, kit.INK)
        rect(d, mx + 1, my + 1, 22, 8, col)
        for k in range(mx + 3, mx + 22, 3):
            vline(d, k, my + 2, 6, shade(col, 0.8))


def chain_anchors(isl):
    """One anchor chain under each bollard, hanging from the bottom of the island's rock."""
    out = []
    for (bx, by) in BOLLARDS:
        col = [y for (x, y) in isl if x == bx]
        bottom = (max(col) + 1) * T
        out.append((bx * T + 16, bottom + 40, 220))
    return out


def main():
    t, walk, isl = town()
    ground = mt.draw_ground(t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    dp.grass(ground, [mt.P['grass']], seed='sky7', lean=1)
    dp.path(ground, [mt.P['path_l']], grass_bases=[mt.P['grass']], seed='skyp7')
    dp.path(ground, [mt.P['path']], seed='skyq7')
    above = new(W * T, H * T)
    sky = sk.sky(W, H, seed=7)
    sk.puffs(sky, W, H, seed=7, n=12, avoid=isl)
    sk.apply_sky(ground, isl, sky, W, H)
    sk.undersides(ground, isl, W, H, seed=7)
    sk.chains(ground, chain_anchors(isl))
    sk.rope_bridge(ground, above, BRIDGE_W)
    sk.rope_bridge(ground, above, BRIDGE_E)
    sk.rope_bridge(ground, above, BRIDGE_N, horizontal=False)
    plaza_stones(ground)
    lookout_deck(ground)
    door_mats(ground)
    # everything standing up, drawn back to front so nearer things overlap farther ones
    items = []   # (sort row, picture, centre x, bottom y, kind, above-from y)
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        items.append(((y + h) * T, kit.prop(spr), x * T + w * T / 2, (y + h) * T, 'building', (y + 1) * T))
    sx, sy, sw, sh_ = STATION
    items.append(((sy + sh_) * T, kit.prop('ropeway_station_haven'), sx * T + sw * T / 2, (sy + sh_) * T, 'building', (sy + 1) * T))
    by = BELL[0][1]
    items.append(((by + 1) * T, kit.prop('wind_bell'), 26 * T, (by + 1) * T + 6, 'prop', by * T + 8))
    items.append(((TENT[1] + TENT[3]) * T, kit.prop('healer_tent'), (TENT[0] + 1) * T, (TENT[1] + TENT[3]) * T, 'prop', (TENT[1] + 1) * T))
    items.append(((STALL[1] + 1) * T, kit.prop('market_stall'), (STALL[0] + 1) * T, (STALL[1] + 1) * T, 'prop', STALL[1] * T + 4))
    items.append(((SCOPE[1] + 1) * T, kit.prop('telescope'), SCOPE[0] * T + 16, (SCOPE[1] + 1) * T, 'prop', SCOPE[1] * T))
    for c in LAMPS:
        items.append(((c[1] + 1) * T, kit.prop('lamp_post'), c[0] * T + 16, (c[1] + 1) * T, 'prop', c[1] * T + 4))
    for i, c in enumerate(FLAGPOLES):
        items.append(((c[1] + 1) * T, kit.prop('flag_pole_%d' % (i + 2)), c[0] * T + 16, (c[1] + 1) * T, 'prop', c[1] * T + 4))
    for c in BENCHES:
        items.append(((c[1] + 1) * T, kit.prop('bench'), c[0] * T + T, (c[1] + 1) * T, 'small', None))
    for i, c in enumerate(PLANTERS):
        items.append(((c[1] + 1) * T, kit.prop('planter_a' if i % 2 == 0 else 'planter_b'), c[0] * T + T, (c[1] + 1) * T, 'small', None))
    for c in BARRELS:
        items.append(((c[1] + 1) * T, kit.prop('barrel'), c[0] * T + 16, (c[1] + 1) * T, 'small', c[1] * T + 4))
    for c in CRATES:
        items.append(((c[1] + 1) * T, kit.prop('crates'), c[0] * T + 16, (c[1] + 1) * T, 'small', c[1] * T + 4))
    for c in BOLLARDS:
        items.append(((c[1] + 1) * T, kit.prop('anchor_bollard'), c[0] * T + 16, (c[1] + 1) * T, 'small', None))
    sign = kit.prop('signpost')
    for k, c in SIGNS.items():
        if k in ('haven_bell', 'haven_scope'):
            continue
        items.append(((c[1] + 1) * T, sign, c[0] * T + 16, (c[1] + 1) * T, 'small', c[1] * T))
    items.sort(key=lambda it: it[0])
    for (_, pic, cx, bottom, kind, above_from) in items:
        x0 = int(cx - pic.width / 2)
        if kind == 'building':
            # the shadow falls down and to the right, onto the grass beside the wall
            soft_shadow(ground, [x0 + 10, bottom - 14, x0 + pic.width + 14, bottom + 12], alpha=70, blur=4)
        else:
            soft_shadow(ground, [x0 + 3, bottom - 8, x0 + pic.width - 1, bottom + 5])
        place(ground, pic, cx, bottom, above=above, above_from=above_from)
    # prayer flags: from the plaza's north lamps up to the Wind Bell's roof, and across the front of the plaza
    lamp_top = lambda c: (c[0] * T + 16, (c[1] + 1) * T - 80 + 12)
    bell_top = (26 * T, (by + 1) * T + 6 - 112 + 6)
    sk.flag_line(above, lamp_top(LAMPS[0]), bell_top, seed=0, sag=10)
    sk.flag_line(above, bell_top, lamp_top(LAMPS[1]), seed=2, sag=10)
    sk.flag_line(above, lamp_top(LAMPS[2]), lamp_top(LAMPS[3]), seed=4, sag=16)
    pole_top = (FLAGPOLES[0][0] * T + 16, (FLAGPOLES[0][1] + 1) * T - 96 + 8)
    sk.flag_line(above, (DECK[0][0] * T, DECK[0][1] * T - 8), pole_top, seed=1, sag=8)
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'skystep_haven_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'skystep_haven_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    write_map(t, walk)
    print('skystep haven drawn:', len(walk), 'walkable cells')


def write_map(t, walk):
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    plaza = cells_of(PLAZA)
    for y in range(H):
        for x in range(W):
            ch = t.t[y][x]
            terrain[y][x] = '=' if (ch == '=' or (x, y) in plaza or (x, y) in door_steps()) else ('*' if ch == '*' else '.')
    for c in BRIDGE_W + BRIDGE_E + BRIDGE_N + DECK:
        terrain[c[1]][c[0]] = '+'
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    warps = [{'x': x, 'y': 0, 'kind': 'step', 'to': 'skysteps', 'spawn': 'entrance', 'quiet': True,
              'require_flag': 'skysteps_open',
              'blocked_line': "A girl with a rope over her shoulder blocks the bridge. \"Nope. Nobody goes out on the Skysteps until Pell says so.\""}
             for x in NS_X]
    for w in old.get('warps', []):            # keep the west exit to the ropeway exactly as it was
        if w.get('to') not in ('skysteps', 'haven_workshop', 'haven_lodge'):
            warps.append(w)
    buildings = []
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        door = [x + dc, y + h - 1]
        buildings.append(dict(id=bid, name=name, x=x, y=y, w=w, h=h, doors=[door]))
        if to == 'haven_lodge':        # the Lodge opens once the islands stop drifting
            warps.append({'x': door[0], 'y': door[1], 'kind': 'door', 'dir': 'up', 'to': to, 'spawn': 'entrance',
                          'require_flag': 'rift_warden_defeated',
                          'blocked_line': "A sign on the door: 'CLOSED WHILE THE ISLANDS DRIFT. GUESTS WOULD ROLL AWAY. - Big Lou'"})
        elif to:
            warps.append({'x': door[0], 'y': door[1], 'kind': 'door', 'dir': 'up', 'to': to, 'spawn': 'entrance'})
    data = dict(old)
    data.update({
        'id': 'skystep_haven', 'name': old.get('name', 'Skystep Haven'),
        'width': W, 'height': H,
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': warps,
        'spawns': {'entrance': [6, 15, 'down'], 'from_ropeway': [6, 15, 'down'], 'from_skysteps': [NS_X[0], 1, 'down'],
                   'from_workshop': [20, 9, 'down'], 'from_lodge': [32, 23, 'down']},
        'signs': [{'id': k, 'cells': [list(v)] if isinstance(v, tuple) else [list(c) for c in v]} for k, v in SIGNS.items()],
        'buildings': buildings,
        'npcs': place_npcs(old.get('npcs', [])),
        # a small secret: a sightseer's tonic left under the south lookout, past the end of the lane
        'pickups': [{'id': 'haven_lookout_tonic', 'x': 30, 'y': 26, 'item': 'power_tonic',
                     'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
                     'lines': ['A Power Tonic was wedged under the lookout rail. Someone dropped it admiring the view.']}],
    })
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


# where each person stands in the new layout; everything else about them (lines, flags, events) is kept
SPOTS = {
    'haven_attendant': (8, 15, 'left'), 'haven_pell': (22, 10, 'down'), 'haven_oona': (34, 13, 'down'),
    'haven_ade': (19, 13, 'down'), 'haven_wren': (43, 15, 'right'), 'haven_tic': (22, 13, 'right'),
    'haven_toc': (29, 13, 'left'), 'haven_nell': (27, 3, 'left'), 'haven_jun': (23, 9, 'up'),
    'haven_lou': (31, 23, 'right'),
}


def place_npcs(old_npcs):
    out = []
    for n in old_npcs:
        if n['id'] == 'haven_lou':          # Big Lou waits outside his shut Lodge, then goes in once it opens
            n = dict(n, hide_if='rift_warden_defeated')
        if n['id'] in SPOTS:
            x, y, f = SPOTS[n['id']]
            n = dict(n, x=x, y=y, facing=f)
        out.append(n)
    return out


if __name__ == '__main__':
    main()
