"""Clockspire: the old clock city at the top of the North Rail, stopped at 4:17 for thirty years (Chapter 3).

A walled city of honey sandstone round a cobbled plaza. The great clock tower (the Stopped Tower) stands at the top
of the plaza; its hands haven't moved since the night the star split, and neither has anything else that should:
the fountain's water hangs in the air like glass, pigeons hang mid-flap. The people still move, but they live the
same minute over and over, and only slowly notice.

  north    two townhouses on a lane in front of the tower
  plaza    the frozen fountain, four street clocks, Gus's flower-and-supplies cart, benches
  west     Tamsin's clock shop (a room inside) and the post office
  east     Matteo's bakery (a room inside) and the Mend House (Nurse Clementine)
  south    the avenue down to the rail halt (where the North Rail arrives), the Clock Garden (wild heroes) and the
           rose garden

    python tools/chapter3_kit.py      # first, if a kit piece changed
    python tools/make_clockspire.py

Writes data/maps/clockspire.json (keeps the people already in it), the ground and above pictures in
assets/overworld/route1_destinations/, and tools/preview/clockspire.png.
Once the Clock Warden is beaten, story overlays swap the frozen pictures for running ones: the hands turn, the
fountain flows and the pigeons land.
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import chapter3_kit as kit
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 44, 36
MAP = os.path.join(ROOT, 'data', 'maps', 'clockspire.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'clockspire.png')
KIT = 'res://assets/overworld/kit/chapter3/props/'

WEST_GATE = (12, 13)                     # rows of the west gate to the Old Quarter
TOWER = (18, 6, 8, 7)                    # x, y, w, h: the Stopped Tower (blocked)
TOWER_DOOR = [(21, 12)]   # one door cell, so Dio (standing just below it) really blocks the way in
PLAZA = (13, 13, 18, 10)                 # the cobbled plaza with its dark granite ring
FOUNTAIN = [(x, y) for x in range(20, 24) for y in (17, 18)]
STREET_CLOCKS = [(14, 14), (29, 14), (14, 21), (29, 21)]
# buildings: id, name, kit picture, x, y, w, h, door column, the room the door leads to (or None)
BUILDINGS = [
    ('cs_clockshop', "Tamsin's Clocks", 'cs_clockshop', 5, 13, 6, 4, 2, 'clockspire_clockshop'),
    ('cs_post', 'Clockspire Post', 'cs_post', 5, 23, 5, 4, 2, None),
    ('cs_bakery', "Matteo's Bakery", 'cs_bakery', 33, 13, 6, 4, 3, 'clockspire_bakery'),
    ('cs_mend', 'The Mend House', 'cs_mend', 33, 23, 5, 4, 2, None),
    ('cs_house_a', 'Verity House', 'cs_house_a', 5, 4, 5, 4, 1, None),
    ('cs_library', 'Grand Library', 'cs_library', 33, 4, 6, 4, 3, 'library_atrium'),   # tools/make_grand_library.py
    ('cs_station', 'Clockspire Halt', 'cs_station', 13, 29, 6, 3, 2, None),
]
AVENUE = (20, 23, 4, 13)                 # x, y, w, h: from the plaza down to the south gate
TRACK = [(x, y) for x in (24, 25) for y in range(30, 36)]
BUMPER = [(24, 29), (25, 29)]
GARDEN_SW = (2, 28, 10, 6)               # the Clock Garden (wild heroes in the long grass)
GARDEN_SE = (27, 28, 15, 6)              # the rose garden
TALL = [(3, 29, 6, 3)]
# grass verges inside the walls and little lawns, with trees on them (x, y, w, h), and the trees (2x2, top-left)
VERGES = [(2, 2, 3, 26), (39, 2, 3, 26), (12, 2, 5, 4), (27, 2, 5, 4), (12, 24, 6, 4), (26, 24, 6, 4)]
TREES = [(2, 3), (2, 9), (2, 15), (2, 21), (40, 3), (40, 9), (40, 15), (40, 21), (13, 2), (29, 2), (12, 25), (29, 25)]
BARRELS = [(39, 17), (32, 17), (4, 17), (11, 22)]
PLANTERS = [(20, 27), (22, 30), (16, 10), (26, 10)]                   # x, y, w, h of the long grass
LAMPS = [(19, 24), (24, 24), (19, 27), (12, 19), (31, 19), (12, 10), (31, 10)]
BENCHES = [(16, 15), (26, 20), (30, 30), (35, 30)]
CART = (25, 14)                          # Gus's cart (2 wide)
TOPIARIES = [(17, 13), (26, 13), (28, 33), (39, 29), (11, 33)]
POSTBOX = (10, 26)
NOTICE = (11, 29)
SIGNS = {'clockspire_sign': (19, 33), 'clockspire_tower_plaque': (24, 13), 'clockspire_garden_sign': (9, 28),
         'clockspire_notice': NOTICE}
# pigeons held still in the air over the plaza (px, py, pose), and where they land once time runs again
PIGEONS_AIR = [(500, 470, 0), (560, 430, 1), (836, 452, 0), (880, 520, 1), (612, 560, 0), (740, 410, 1)]
PIGEONS_GROUND = [(470, 592, 1), (512, 660, 0), (860, 612, 1), (900, 690, 0), (420, 700, 1)]


def cells_of(box):
    x, y, w, h = box
    return {(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)}


def town_area():
    """Everything inside the city walls (walkable unless something stands on it)."""
    inside = {(x, y) for x in range(2, W - 2) for y in range(2, H - 2)}
    inside |= {(x, y) for x in range(AVENUE[0], AVENUE[0] + AVENUE[2]) for y in (H - 2, H - 1)}
    inside |= set(TRACK)
    inside |= {(x, y) for x in (0, 1) for y in WEST_GATE}    # the west gate into the Old Quarter
    return inside


def blocked_cells():
    b = set()
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        b |= cells_of((x, y, w, h))
    b |= cells_of(TOWER) | set(FOUNTAIN) | set(STREET_CLOCKS) | set(LAMPS) | set(BUMPER)
    b |= {c for bb in BENCHES for c in (bb, (bb[0] + 1, bb[1]))}
    b |= {CART, (CART[0] + 1, CART[1])}
    b |= set(TOPIARIES) | {POSTBOX} | set(SIGNS.values()) | set(BARRELS)
    b |= {c for p in PLANTERS for c in (p, (p[0] + 1, p[1]))}
    b |= {(x + dx, y + dy) for (x, y) in TREES for dx in (0, 1) for dy in (0, 1)}
    return b


def walk_grid():
    return town_area() - blocked_cells()


def cobble_cells():
    """Cobbles everywhere in town except the two gardens and the track."""
    gardens = cells_of(GARDEN_SW) | cells_of(GARDEN_SE)
    for v in VERGES:
        gardens |= cells_of(v)
    return {c for c in town_area() if c not in gardens and c not in TRACK}


def town():
    walk = walk_grid()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    r = rng('csflowers')
    garden = cells_of(GARDEN_SW) | cells_of(GARDEN_SE)
    for y in range(H):
        for x in range(W):
            c = (x, y)
            t.t[y][x] = '*' if (c in garden and c in walk and r.random() < 0.12) else '.'
    for (gx, gy, gw, gh) in TALL:
        for x in range(gx, gx + gw):
            for y in range(gy, gy + gh):
                r1.TALL.add((x, y))
                t.t[y][x] = '.'
    return t, walk


def paint_cobbles(img):
    cob = cobble_cells()
    plaza = cells_of(PLAZA)
    names = ['cobble_a', 'cobble_b', 'cobble_c']
    for (x, y) in sorted(cob):
        img.alpha_composite(kit.tile(names[(x * 7 + y * 3) % 3]), (x * T, y * T))
    d = ImageDraw.Draw(img)
    # the plaza: a ring of dark granite setts, and a sunburst of them round the fountain
    px0, py0, pw, ph = PLAZA
    for (x, y) in plaza:
        if x in (px0, px0 + pw - 1) or y in (py0, py0 + ph - 1):
            img.alpha_composite(kit.tile('cobble_dark'), (x * T, y * T))
    cx, cy = 22 * T, 18 * T
    for a in range(0, 360, 15):
        rr = math.radians(a)
        if (a // 15) % 2:
            continue
        for k in range(72, 140, 9):
            x, y = cx + math.cos(rr) * k, cy + math.sin(rr) * k * 0.62
            ellipse(d, x - 3, y - 2, 6, 4, kit.GRANITE[3])
            d.point((x - 1, y - 1), fill=kit.GRANITE[4])
    # kerbs where the cobbles meet the gardens
    garden = cells_of(GARDEN_SW) | cells_of(GARDEN_SE)
    for v in VERGES:
        garden |= cells_of(v)
    for (x, y) in cob:
        for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) in garden:
                if dx:
                    ex = x * T + (T - 3 if dx > 0 else 0)
                    rect(d, ex, y * T, 3, T, kit.SAND[1])
                    vline(d, ex + (0 if dx > 0 else 2), y * T, T, kit.SAND[4])
                else:
                    ey = y * T + (T - 3 if dy > 0 else 0)
                    rect(d, x * T, ey, T, 3, kit.SAND[1])
                    hline(d, x * T, ey + (0 if dy > 0 else 2), T, kit.SAND[4])


def paint_walls(img, above):
    """The city wall: a sandstone rampart along the sides and the south, with a gate arch over the avenue,
    and the rooftops of the old town showing over the north wall."""
    d = ImageDraw.Draw(img)
    a = ImageDraw.Draw(above)

    def wall_block(dd, x0, y0, w, h):
        rect(dd, x0, y0, w, h, kit.SAND[2])
        for yy in range(y0, y0 + h, 10):
            hline(dd, x0, yy, w, kit.SAND[1])
            off = 0 if (yy // 10) % 2 == 0 else 12
            for xx in range(x0 + off, x0 + w, 24):
                vline(dd, xx, yy, 10, kit.SAND[1])
                hline(dd, xx + 1, yy + 1, min(22, x0 + w - xx - 2), kit.SAND[4])

    # north: rooftops beyond the wall, then the wall itself
    for y in range(0, 2 * T):
        hline(d, 0, y, W * T, mix(hexc('8ec0ea'), hexc('d4eaf8'), y / (2 * T)))
    for k in range(-20, W * T, 44):
        r = rng('roofs', k)
        h = r.randint(26, 50)
        pal = [kit.SLATE, kit.COPPER, kit.RUST][r.randrange(3)]
        d.polygon([(k - 6, 2 * T), (k + 30, 2 * T - h), (k + 70, 2 * T)], fill=pal[2])
        d.polygon([(k + 30, 2 * T - h), (k + 70, 2 * T), (k + 50, 2 * T)], fill=pal[1])
        rect(d, k + 4, 2 * T - h // 2, 8, 12, kit.SAND[3])
        if r.random() < 0.5:
            rect(d, k + 44, 2 * T - h - 6, 8, 14, kit.SAND[1])
    wall_block(d, 0, 2 * T - 14, W * T, 16)
    # sides
    for x0 in (0, (W - 2) * T):
        wall_block(d, x0, 2 * T, 2 * T, (H - 2) * T)
        hline(d, x0 + (2 * T - 1 if x0 == 0 else 0), 2 * T, 1, kit.SAND[0])
        rect(d, x0 + (2 * T - 6 if x0 == 0 else 0), 2 * T, 6, (H - 2) * T, kit.SAND[1])
        for yy in range(2 * T, H * T, 20):
            rect(d, x0 + (8 if x0 == 0 else 20), yy, 36, 8, kit.SAND[3])
            hline(d, x0 + (8 if x0 == 0 else 20), yy, 36, kit.SAND[4])
    # the west gate: a gap in the wall with an arch over it (you walk under it into the Old Quarter)
    for y in WEST_GATE:
        for x in (0, 1):
            img.alpha_composite(kit.tile('cobble_dark'), (x * T, y * T))
    gy = WEST_GATE[0] * T - 30
    wall_block(a, 0, gy, 2 * T, 24)
    a.arc([2, gy + 6, 2 * T - 2, gy + 50], 180, 360, fill=kit.SAND[0], width=3)
    # south wall with the gate
    gx0, gx1 = AVENUE[0] * T, (AVENUE[0] + AVENUE[2]) * T
    for (x0, x1) in ((0, gx0), (gx1 + 2 * T, W * T)):
        wall_block(d, x0, (H - 2) * T, x1 - x0, 2 * T)
        for xx in range(x0, x1, 24):
            rect(d, xx, (H - 2) * T - 10, 14, 10, kit.SAND[3])
            hline(d, xx, (H - 2) * T - 10, 14, kit.SAND[4])
    # the gate arch (drawn on the above layer so you walk under it)
    ay = (H - 2) * T - 44
    rect(a, gx0 - 12, ay, gx1 - gx0 + 2 * T + 24, 26, kit.INK)
    wall_block(a, gx0 - 11, ay + 1, gx1 - gx0 + 2 * T + 22, 24)
    a.arc([gx0 - 4, ay + 4, gx1 + 2 * T + 4, ay + 64], 180, 360, fill=kit.SAND[0], width=4)
    kit.clock_face(above, (gx0 + gx1 + 2 * T) // 2, ay + 12, 9, 4, 17)
    for x in (gx0 - 12, gx1 + 2 * T + 4):
        rect(d, x, ay + 20, 8, 2 * T + 24, kit.SAND[1])
        vline(d, x + 1, ay + 20, 2 * T + 24, kit.SAND[4])


def stand(img, above, pic, cx, bottom, above_from=None, shadow=True, big=False):
    x, y = int(cx - pic.width / 2), int(bottom - pic.height)
    if shadow:
        sh = new(img.width, img.height)
        if big:
            ImageDraw.Draw(sh).ellipse([x + 10, bottom - 14, x + pic.width + 14, bottom + 12], fill=(40, 30, 20, 70))
            img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(4)))
        else:
            ImageDraw.Draw(sh).ellipse([x + 3, bottom - 8, x + pic.width - 1, bottom + 5], fill=(40, 30, 20, 80))
            img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
    if y < 0:
        pic = pic.crop((0, -y, pic.width, pic.height))
        y = 0
    img.alpha_composite(pic, (x, y))
    if above is not None and above_from is not None and above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, int(above_from) - y)), (x, y))
    return x, y


def door_mats(img):
    d = ImageDraw.Draw(img)
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        mx, my = (x + dc) * T + 4, (y + h) * T + 2
        col = hexc('b0503c') if to else hexc('8a7a5a')
        rect(d, mx, my, 24, 10, kit.INK)
        rect(d, mx + 1, my + 1, 22, 8, col)
        for k in range(mx + 3, mx + 22, 3):
            vline(d, k, my + 2, 6, shade(col, 0.8))


OVERLAYS = []


def main():
    t, walk = town()
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    r1.paint_tall_grass(ground)
    above = new(W * T, H * T)
    paint_cobbles(ground)
    # the track and the buffer stop at the halt
    for y in range(30, H):
        ground.alpha_composite(kit.prop('track_v1'), (24 * T, y * T))
    paint_walls(ground, above)
    door_mats(ground)
    OVERLAYS.clear()
    items = []   # (sort, picture, centre x, bottom, kind, above-from)
    tx, ty, tw, th = TOWER
    tower = kit.prop('clock_tower')
    items.append(((ty + th) * T, tower, (tx + tw / 2) * T, (ty + th) * T, 'big', (ty + 1) * T))
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        items.append(((y + h) * T, kit.prop(spr), (x + w / 2) * T, (y + h) * T, 'big', (y + 1) * T))
    for c in STREET_CLOCKS:
        items.append(((c[1] + 1) * T, kit.prop('street_clock'), c[0] * T + 16, (c[1] + 1) * T, 'prop', c[1] * T + 4))
    for c in LAMPS:
        items.append(((c[1] + 1) * T, kit.prop('lamp_iron'), c[0] * T + 16, (c[1] + 1) * T, 'prop', c[1] * T + 4))
    for c in BENCHES:
        items.append(((c[1] + 1) * T, kit.prop('bench_iron'), c[0] * T + T, (c[1] + 1) * T, 'small', None))
    items.append(((CART[1] + 1) * T, kit.prop('flower_cart'), CART[0] * T + T, (CART[1] + 1) * T, 'small', CART[1] * T + 6))
    for c in TOPIARIES:
        items.append(((c[1] + 1) * T, kit.prop('topiary_a'), c[0] * T + 16, (c[1] + 1) * T, 'small', c[1] * T + 4))
    items.append(((POSTBOX[1] + 1) * T, kit.prop('postbox'), POSTBOX[0] * T + 16, (POSTBOX[1] + 1) * T, 'small', POSTBOX[1] * T + 4))
    items.append(((NOTICE[1] + 1) * T, kit.prop('notice_board'), NOTICE[0] * T + 16, (NOTICE[1] + 1) * T, 'small', NOTICE[1] * T + 4))
    items.append(((BUMPER[0][1] + 1) * T, kit.prop('rail_bumper'), 25 * T, (BUMPER[0][1] + 1) * T, 'small', None))
    for c in BARRELS:
        items.append(((c[1] + 1) * T, kit.k2.prop('barrel'), c[0] * T + 16, (c[1] + 1) * T, 'small', c[1] * T + 4))
    for i, c in enumerate(PLANTERS):
        items.append(((c[1] + 1) * T, kit.k2.prop('planter_a' if i % 2 else 'planter_b'), c[0] * T + T, (c[1] + 1) * T, 'small', None))
    for (x, y) in TREES:
        pic = mt.obj_tree('round' if (x + y) % 3 else 'pine', (x, y))
        items.append(((y + 2) * T, pic, (x + 1) * T, (y + 2) * T, 'tree', y * T + 8))
    sign = kit.k2.prop('signpost')
    for k, c in SIGNS.items():
        if k in ('clockspire_notice',):
            continue
        items.append(((c[1] + 1) * T, sign, c[0] * T + 16, (c[1] + 1) * T, 'small', c[1] * T))
    items.sort(key=lambda it: it[0])
    for (_, pic, cx, bottom, kind, above_from) in items:
        stand(ground, above, pic, cx, bottom, above_from, big=(kind in ('big', 'tree')))
    # the great clock's hands: stopped at 4:17 until the Warden falls, then turning
    tpx = int((tx + tw / 2) * T - tower.width / 2)
    tpy = (ty + th) * T - tower.height
    hcx, hcy = tpx + kit.CLOCK_AT[0], tpy + kit.CLOCK_AT[1]
    size = 2 * kit.CLOCK_R + 12
    OVERLAYS.append({'texture': KIT + 'tower_hands_stopped.png', 'x': hcx - size // 2, 'y': hcy - size // 2,
                     'hide_if': 'clock_warden_defeated', 'front': True})
    OVERLAYS.append({'texture': KIT + 'tower_hand_hour.png', 'x': hcx - size // 2, 'y': hcy - size // 2,
                     'show_if': 'clock_warden_defeated', 'spin': 0.5, 'front': True})
    OVERLAYS.append({'texture': KIT + 'tower_hand_minute.png', 'x': hcx - size // 2, 'y': hcy - size // 2,
                     'show_if': 'clock_warden_defeated', 'spin': 6, 'front': True})
    # the fountain: frozen glass water, or running water
    fpic = kit.prop('fountain_frozen')
    fx, fy = 22 * T - fpic.width // 2, 19 * T - fpic.height + 4
    sh = new(W * T, H * T)
    ImageDraw.Draw(sh).ellipse([fx + 6, fy + fpic.height - 20, fx + fpic.width + 2, fy + fpic.height + 6], fill=(40, 30, 20, 70))
    ground.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
    OVERLAYS.append({'texture': KIT + 'fountain_frozen.png', 'x': fx, 'y': fy, 'hide_if': 'clock_warden_defeated'})
    OVERLAYS.append({'texture': KIT + 'fountain_running.png', 'x': fx, 'y': fy, 'show_if': 'clock_warden_defeated', 'pulse': True})
    # pigeons: hung in the air, then landed
    for (px, py, pose) in PIGEONS_AIR:
        OVERLAYS.append({'texture': KIT + 'pigeon_frozen_%d.png' % pose, 'x': px, 'y': py,
                         'hide_if': 'clock_warden_defeated', 'front': True})
    for (px, py, pose) in PIGEONS_GROUND:
        OVERLAYS.append({'texture': KIT + 'pigeon_%d.png' % (pose % 2), 'x': px, 'y': py, 'show_if': 'clock_warden_defeated'})
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'clockspire_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'clockspire_above.png'), optimize=True)
    write_map(t, walk)
    prev = ground.copy()
    for o in OVERLAYS:
        if 'show_if' not in o and not o.get('front'):
            p = os.path.join(ROOT, o['texture'].replace('res://', ''))
            prev.alpha_composite(Image.open(p).convert('RGBA'), (o['x'], o['y']))
    prev.alpha_composite(above)
    for o in OVERLAYS:
        if 'show_if' not in o and o.get('front'):
            p = os.path.join(ROOT, o['texture'].replace('res://', ''))
            prev.alpha_composite(Image.open(p).convert('RGBA'), (o['x'], o['y']))
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    r1.TALL.clear()
    print('clockspire drawn:', len(walk), 'walkable cells')


def write_map(t, walk):
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    cob = cobble_cells()
    for (x, y) in walk:
        blocked[y][x] = '.'
    for y in range(H):
        for x in range(W):
            if (x, y) in cob:
                terrain[y][x] = '='
            elif (x, y) in TRACK:
                terrain[y][x] = '='
            elif t.t[y][x] == '*':
                terrain[y][x] = '*'
    for (gx, gy, gw, gh) in TALL:
        for x in range(gx, gx + gw):
            for y in range(gy, gy + gh):
                terrain[y][x] = ','
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    warps = [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'north_rail', 'spawn': 'from_clockspire', 'quiet': True}
             for x in range(AVENUE[0], AVENUE[0] + AVENUE[2])]
    warps += [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'north_rail', 'spawn': 'from_clockspire', 'quiet': True}
              for x in (24, 25)]
    warps += [{'x': 0, 'y': y, 'kind': 'step', 'to': 'clockspire_old_quarter', 'spawn': 'from_plaza', 'quiet': True}
              for y in WEST_GATE]
    for (x, y) in TOWER_DOOR:
        warps.append({'x': x, 'y': y, 'kind': 'door', 'dir': 'up', 'to': 'stopped_tower', 'spawn': 'entrance',
                      'require_flag': 'tower_key',
                      'blocked_line': "The great door is locked. A brass plate says: 'KEEPER'S KEY ONLY. T. T.'"})
    buildings = [dict(id='cs_tower', name='The Stopped Tower', x=TOWER[0], y=TOWER[1], w=TOWER[2], h=TOWER[3],
                      doors=[list(c) for c in TOWER_DOOR])]
    for (bid, name, spr, x, y, w, h, dc, to) in BUILDINGS:
        door = [x + dc, y + h - 1]
        buildings.append(dict(id=bid, name=name, x=x, y=y, w=w, h=h, doors=[door]))
        if to:
            warps.append({'x': door[0], 'y': door[1], 'kind': 'door', 'dir': 'up', 'to': to, 'spawn': 'entrance'})
    data = dict(old)
    data.update({
        'id': 'clockspire', 'name': 'Clockspire', 'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': old.get('music', 'clockspire'), 'music_fallback': old.get('music_fallback', 'town'),
        'ambience': old.get('ambience', 'town'),
        'ground': 'res://assets/overworld/route1_destinations/clockspire_ground.png',
        'above': 'res://assets/overworld/route1_destinations/clockspire_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': warps,
        'spawns': {'entrance': [21, 34, 'up'], 'from_rail': [21, 34, 'up'], 'from_tower': [21, 13, 'down'],
                   'from_clockshop': [7, 17, 'down'], 'from_bakery': [36, 17, 'down'], 'from_library': [36, 8, 'down'],
                   'from_old_quarter': [2, 12, 'right']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()] +
                 [{'id': 'cs_street_clock', 'cells': [list(c) for c in STREET_CLOCKS]},
                  {'id': 'cs_fountain', 'cells': [list(c) for c in FOUNTAIN]}],
        'buildings': buildings,
        'npcs': default_npcs(),
        'overlays': list(OVERLAYS),
        'pickups': [{'id': 'clockspire_garden_salve', 'x': 3, 'y': 33, 'item': 'star_salve',
                     'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
                     'lines': ['A Star Salve was buried under a sundial in the Clock Garden. Its shadow points at 4:17.']}],
    })
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def default_npcs():
    WAKE = 'clock_warden_defeated'
    return [
        {'id': 'cs_lark', 'sprite': 'kogane_traveller', 'x': 11, 'y': 27, 'facing': 'down', 'move': 'still',
         'stages': [{'if': [WAKE], 'x': 10, 'y': 25, 'move': 'wander'}]},
        {'id': 'cs_pippa', 'sprite': 'girl', 'x': 18, 'y': 20, 'facing': 'right', 'move': 'still',
         'stages': [{'if': [WAKE], 'move': 'wander'}]},
        {'id': 'cs_verity', 'sprite': 'lady', 'x': 26, 'y': 17, 'facing': 'left', 'move': 'still',
         'stages': [{'if': [WAKE], 'move': 'look'}]},
        {'id': 'cs_gus', 'sprite': 'kogane_vendor', 'x': 25, 'y': 15, 'facing': 'down', 'move': 'still', 'event': 'shop',
         'shop': 'clockspire'},
        {'id': 'cs_clementine', 'sprite': 'nurse', 'x': 36, 'y': 27, 'facing': 'down', 'move': 'still'},
        {'id': 'cs_ferris', 'sprite': 'mayor', 'x': 19, 'y': 32, 'facing': 'right', 'move': 'still',
         'stages': [{'if': [WAKE], 'x': 18, 'y': 16, 'facing': 'down', 'move': 'look'}]},
        {'id': 'cs_dio', 'sprite_path': 'res://assets/battle/sheets/dio_brando.png', 'actor_kind': 'hero',
         'x': 21, 'y': 13, 'facing': 'down', 'move': 'still', 'event': 'trust_battle', 'hero': 'dio_brando',
         'encounter': 'trust_dio_brando', 'level': 30, 'join_level': 23, 'victory_flag': 'dio_trusted',
         'show_if': 'tower_key', 'hide_if': 'dio_trusted',
         'background': 'clockspire'},
        {'id': 'cs_jun', 'sprite': 'rival_jun', 'x': 19, 'y': 15, 'facing': 'down', 'move': 'still',
         'show_if': 'clock_warden_defeated', 'event': 'route_battle', 'encounter': 'clockspire_jun', 'level': 23,
         'flag': 'rival_jun_2_won', 'background': 'clockspire'},
        {'id': 'cs_bram', 'sprite': 'ranger', 'x': 22, 'y': 31, 'facing': 'left', 'move': 'still',
         'show_if': 'clock_warden_defeated'},
        # more townsfolk: stuck mid-moment before the Warden falls, up and about after
        {'id': 'cs_tag_a', 'sprite': 'kid', 'x': 15, 'y': 17, 'facing': 'right', 'move': 'still',
         'stages': [{'if': [WAKE], 'move': 'wander'}]},
        {'id': 'cs_tag_b', 'sprite': 'kogane_kid2', 'x': 17, 'y': 17, 'facing': 'left', 'move': 'still',
         'stages': [{'if': [WAKE], 'move': 'wander'}]},
        {'id': 'cs_painter', 'sprite': 'kogane_painter', 'x': 31, 'y': 26, 'facing': 'up', 'move': 'still'},
        {'id': 'cs_jogger', 'sprite': 'kogane_jogger', 'x': 27, 'y': 22, 'facing': 'left', 'move': 'still',
         'stages': [{'if': [WAKE], 'move': 'wander'}]},
        {'id': 'cs_shopper', 'sprite': 'shopper', 'x': 27, 'y': 15, 'facing': 'left', 'move': 'still'},
        {'id': 'cs_student', 'sprite': 'student', 'x': 6, 'y': 21, 'facing': 'right', 'move': 'still',
         'stages': [{'if': [WAKE], 'move': 'look'}]},
        {'id': 'cs_florian', 'sprite': 'kogane_monk', 'x': 26, 'y': 12, 'facing': 'down', 'move': 'still',
         'show_if': 'clock_warden_defeated'},
        {'id': 'cs_tamsin_out', 'sprite': 'librarian', 'x': 8, 'y': 18, 'facing': 'down', 'move': 'look',
         'show_if': 'clock_warden_defeated'},
        # Collector Viktor and his three villains (tools/add_new_heroes.py): a double battle after the wake
        {'id': 'cs_viktor', 'sprite': 'mayor', 'x': 38, 'y': 20, 'facing': 'left', 'move': 'look',
         'event': 'route_battle', 'encounter': 'cs_viktor', 'level': 26, 'flag': 'cs_viktor_won',
         'show_if': 'clock_warden_defeated', 'background': 'clockspire'},
    ]


if __name__ == '__main__':
    main()
