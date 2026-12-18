"""The North Rail: the half-built line from Kogane up to Clockspire (Chapter 3).

Kenta's crew has laid rail north from Kogane for months, but ink eats the fresh planks every night and three spans
are still broken. Foreman Bram runs the railhead camp at the south end. Going north:
  1. the Creek Span   - a Plank-Eater Blot sits on the fresh planks of the little creek bridge, eating them (a fight)
  2. the Gorge Span   - the trestle over the Hollow River fell. Someone has to carry the guide line to the far bank:
                        STEP across (the Space Stone's power) and hand it to Sumi, and the crew can bridge it
  3. the Cutting      - the crew's handcar ran away and jammed in the rock cutting, inked to the wheels. It takes
                        someone faster than the cart rolls back: a Time hero in your team pushes it up to the siding
Past the cutting the line climbs to Clockspire's south gate.

    python tools/chapter3_kit.py         # first, if a kit piece changed
    python tools/make_north_rail.py

Writes data/maps/north_rail.json (keeps hand edits to people), the ground and above pictures in
assets/overworld/route1_destinations/, and tools/preview/north_rail.png.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
import make_kogane_art as kg
import chapter3_kit as kit
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 36, 40
MAP = os.path.join(ROOT, 'data', 'maps', 'north_rail.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'north_rail.png')
KIT = 'res://assets/overworld/kit/chapter3/props/'

TRACK_X = (17, 18)
RIVER_Y = (11, 12)                 # the Hollow River in its gorge, right across the map
CREEK_Y = 27                       # the little creek under span 1
CREEK_BRIDGE = (18, 27)            # span 1: one plank-wide bridge (the Plank-Eater sits on it)
GAP = [(x, y) for x in TRACK_X for y in RIVER_Y]     # span 2: the fallen trestle (STEP across)
CART = (18, 4)                     # span 3: the runaway handcar jammed in the cutting
CUT_ROCK = (17, 4)                 # a fallen boulder beside it, so the cart blocks the way
SIDING = (20, 2)                   # where the cart is parked once it's pushed clear
SIGNAL_BOX = (22, 14, 3, 3)        # x, y, w, h (blocked)
CAMP_TENTS = [(7, 31, 2, 2), (10, 33, 2, 2)]
CAMPFIRE = (10, 30)
PILES = [(20, 34), (21, 31), (14, 24)]
GRASS = [[4, 15, 5, 4], [25, 19, 6, 4], [5, 21, 4, 3]]   # wild hero patches (x, y, w, h)
SIGNS = {'north_rail_sign': (15, 37), 'north_rail_creek_sign': (15, 28), 'north_rail_gorge_sign': (15, 13),
         'north_rail_mileboard': (20, 6)}
PICKUPS = [('north_rail_ether', (4, 14), 'ether', 'An Ether was left in a crew lunch tin by the long grass.'),
           ('north_rail_tonic', (23, 8), 'guard_tonic', 'A Guard Tonic sat on a ledge above the cutting, out of the wind.')]


def walk_cells():
    w = set()
    # the railhead camp at the south end
    for x in range(5, 25):
        for y in range(29, 38):
            w.add((x, y))
    for x in TRACK_X:
        w.add((x, 38))
        w.add((x, 39))
    # the track north through the camp to the creek
    for y in range(13, 40):
        for x in TRACK_X:
            w.add((x, y))
    # the valley meadow between the creek and the gorge
    for x in range(3, 33):
        for y in range(14, 26):
            w.add((x, y))
    for x in range(5, 30):
        w.add((x, 13))
    for x in range(4, 31):
        w.add((x, 26))
    # span 1: the creek row is water except the one-plank bridge
    for x in range(W):
        w.discard((x, CREEK_Y))
    w.add(CREEK_BRIDGE)
    w.discard((17, 28))                     # a stone pier at the bridge's south end on the track's left rail
    # span 2: the gorge (open air over the river: walkable in the file, blocked by the game until bridged)
    for c in GAP:
        w.add(c)
    # the north bank: a ledge along the cliff top where Sumi waits, then the rock cutting up to the city
    for x in range(15, 22):
        w.add((x, 10))
    for x in range(15, 20):
        w.add((x, 9))
    for y in range(0, 9):
        for x in TRACK_X:
            w.add((x, y))
    w.discard(CUT_ROCK)
    for x in range(19, 25):                 # a little terrace east of the cutting (the siding and a ledge)
        for y in (7, 8):
            w.add((x, y))
    w.add((19, 6))
    w.add((19, 2))
    w.add((19, 3))
    w.add(SIDING)
    # take out everything that stands on the ground
    sx, sy, sw, sh = SIGNAL_BOX
    for x in range(sx, sx + sw):
        for y in range(sy, sy + sh):
            w.discard((x, y))
    for (x, y, ww, hh) in CAMP_TENTS:
        for xx in range(x, x + ww):
            for yy in range(y, y + hh):
                w.discard((xx, yy))
    w.discard(CAMPFIRE)
    for c in PILES:
        w.discard(c)
        w.discard((c[0] + 1, c[1]))
    for c in SIGNS.values():
        w.discard(c)
    w -= DECOR_CELLS
    return w


def kind_of(walk):
    kind = {}
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if c in walk:
                continue
            if y in RIVER_Y or y == CREEK_Y:
                kind[c] = 'water'
            elif y <= 10 and any((x + dx, y) in walk and (x + dx) in TRACK_X for dx in (-1, 1, -2, 2)) and y <= 8:
                kind[c] = 'rock'          # the walls of the rock cutting
            elif c in DECOR_CELLS or c in PROP_CELLS:
                kind[c] = 'decor'
            else:
                kind[c] = 'slope'
    return kind


# trees, rocks and bushes standing in the open valley and around the camp (kind, x, y): off the walkable cells
DECOR = [('tree', 11, 17), ('tree', 27, 15), ('tree', 13, 21), ('tree', 30, 24), ('tree', 3, 31), ('tree', 23, 36),
         ('bush', 7, 14), ('bush', 20, 22), ('bush', 26, 25), ('rock', 23, 19), ('rock', 10, 25), ('bush', 30, 16),
         ('rock', 5, 36), ('bush', 13, 36), ('rock', 24, 29), ('bush', 6, 29)]
PROP_CELLS = set([CAMPFIRE] + [c for p in PILES for c in (p, (p[0] + 1, p[1]))] + list(SIGNS.values()) +
                 [(x, y) for (tx, ty, tw, th) in CAMP_TENTS for x in range(tx, tx + tw) for y in range(ty, ty + th)] +
                 [(x, y) for x in range(SIGNAL_BOX[0], SIGNAL_BOX[0] + SIGNAL_BOX[2])
                  for y in range(SIGNAL_BOX[1], SIGNAL_BOX[1] + SIGNAL_BOX[3])])
DECOR_CELLS = set()
for (_k, _x, _y) in DECOR:
    for _dx in range(2 if _k == 'tree' else 1):
        for _dy in range(2 if _k == 'tree' else 1):
            DECOR_CELLS.add((_x + _dx, _y + _dy))


def build():
    walk = walk_cells()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    kind = kind_of(walk)
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if kind.get(c) == 'water' or c in GAP:
                t.t[y][x] = '~'
            elif c in walk and x in TRACK_X:
                t.t[y][x] = '=' 
            else:
                t.t[y][x] = '.'
    t.t[CREEK_BRIDGE[1]][CREEK_BRIDGE[0]] = '~'
    # camp paths: from the tents round the campfire and over to the track; and a trail to the signal box
    for (x, y) in [(xx, 33) for xx in range(9, 17)] + [(9, 31), (11, 31), (9, 30), (11, 29), (10, 29), (9, 29)] + \
                  [(xx, 17) for xx in range(19, 21)] + [(19, 18), (20, 18)]:
        if (x, y) in walk:
            t.t[y][x] = '='
    for (gx, gy, gw, gh) in GRASS:
        for x in range(gx, gx + gw):
            for y in range(gy, gy + gh):
                if (x, y) in walk:
                    r1.TALL.add((x, y))
    r = rng('nrflowers')
    for c in sorted(walk):
        if t.t[c[1]][c[0]] == '.' and c not in r1.TALL and r.random() < 0.05:
            t.t[c[1]][c[0]] = '*'
    return t, kind, walk


def place(t, kind, walk):
    used = set(SIGNS.values())
    for c in SIGNS.values():
        t.obj('sign', *c)
    near = lambda c, r: any((c[0] + dx, c[1] + dy) in walk for dx in range(-r, r + 1) for dy in range(-r, r + 1))
    slope = {c for c, k in kind.items() if k == 'slope'}
    face = {c for c in slope if (c[0], c[1] + 1) not in slope}
    cand = {c for c in slope - face if not near(c, 0)}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside = [c for c in cells if 0 <= c[0] < W and 0 <= c[1] < H]
            if len(inside) < 2 or not all(c in cand and c not in used for c in inside):
                continue
            if rng('nrtree', x, y).random() < 0.62:
                t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                                   variant='round' if rng('nrtv', x, y).random() < 0.3 else 'pine'))
                used.update(inside)
    for c in sorted(slope - face - used):
        r = rng('nrsmall', *c).random()
        if near(c, 1):
            if r < 0.12:
                t.obj('rock', *c)
            elif r < 0.24:
                t.obj('bush', *c)
        elif r < 0.5:
            t.objs.append(dict(kind='small_pine', x=c[0], y=c[1], w=1, h=1, blocks=True))
    for (k, x, y) in DECOR:
        if k == 'tree':
            t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                               variant='round' if rng('nrdv', x, y).random() < 0.5 else 'pine'))
        else:
            t.obj(k, x, y)
    rk = {c for c, kk in kind.items() if kk == 'rock'}
    for c in sorted(rk):
        if rng('nrrock', *c).random() < 0.18:
            t.obj('rock', *c)


OVERLAYS = []


def stand(img, above, pic, cx, bottom, above_from=None, shadow=True):
    x, y = int(cx - pic.width / 2), int(bottom - pic.height)
    if shadow:
        sh = new(img.width, img.height)
        ImageDraw.Draw(sh).ellipse([x + 4, bottom - 8, x + pic.width - 2, bottom + 6], fill=(20, 50, 30, 80))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
    img.alpha_composite(pic, (x, y))
    if above is not None and above_from is not None and above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, int(above_from) - y)), (x, y))
    return x, y


def paint_track(img):
    """The rail line: two cells wide down the middle of the map, with a broken stretch at each span."""
    x0 = TRACK_X[0] * T
    for y in range(0, H):
        if y in RIVER_Y or y == CREEK_Y:
            continue
        piece = kit.prop('track_v1_broken' if y in (26, 29, 13, 10) else 'track_v1')
        img.alpha_composite(piece, (x0, y * T))
    # the siding to where the cart ends up
    d = ImageDraw.Draw(img)
    for k in range(3):
        img.alpha_composite(kit.prop('track_v1'), (19 * T + k * 4, (3 - k) * T)) if False else None


def paint_gorge(img, above):
    """The Hollow River's gorge: dark fast water far below, a rock lip on both banks, white water round the fallen
    trestle's legs, and the track ending in splintered sleepers on each side. The new deck (an overlay) covers it once
    span 2 is fixed."""
    d = ImageDraw.Draw(img)
    y0, y1 = RIVER_Y[0] * T, (RIVER_Y[-1] + 1) * T
    # deep water: darker towards the middle, with streaks of current
    for y in range(y0, y1):
        t = abs((y - y0) / (y1 - y0) - 0.5) * 2
        hline(d, 0, y, W * T, mix(hexc('1c3a5c'), hexc('2e5e8a'), t))
    for k in range(60):
        r = rng('cur', k)
        x, y = r.randrange(0, W * T), r.randrange(y0 + 6, y1 - 6)
        hline(d, x, y, r.randint(8, 26), hexc('5a8cb8') if k % 3 else hexc('a8d0ec'))
    # rock lips on both banks
    for (yy, down) in ((y0, True), (y1, False)):
        for x in range(0, W * T, 6):
            r = rng('lip', x, down)
            h = 6 + r.randint(0, 5)
            top = yy - (2 if down else h - 2)
            col = kit.GRANITE[2] if r.random() < 0.6 else kit.GRANITE[1]
            d.rectangle([x, top, x + 5, top + h], fill=col)
            hline(d, x, top, 6, kit.GRANITE[4] if down else kit.GRANITE[3])
            hline(d, x, top + h, 6, kit.GRANITE[0])
    # the trestle's broken legs in the water, with white water round them
    for lx in (TRACK_X[0] * T + 8, TRACK_X[1] * T + 18):
        for k in range(3):
            ellipse(d, lx - 8 + k * 3, y1 - 18 + k, 18, 6, hexc('e4f2fa'))
        rect(d, lx - 1, y0 + 10, 7, y1 - y0 - 14, kit.INK)
        rect(d, lx, y0 + 10, 5, y1 - y0 - 14, kit.TIMBER[2])
        vline(d, lx, y0 + 10, y1 - y0 - 14, kit.TIMBER[4])
        d.polygon([(lx - 1, y0 + 10), (lx + 2, y0 + 4), (lx + 6, y0 + 10)], fill=kit.TIMBER[3])
    # the track breaks off at both banks: splintered sleepers and bent rails hanging over the edge
    for (yy, dirn) in ((y0, 1), (y1, -1)):
        for rx in (TRACK_X[0] * T + 18, TRACK_X[0] * T + 2 * T - 22):
            pts = [(rx + 2, yy - dirn * 2), (rx + 2 + dirn * 3, yy + dirn * 10), (rx + 6 * dirn, yy + dirn * 16)]
            d.line(pts, fill=kit.INK, width=5)
            d.line(pts, fill=kit.IRON[3], width=3)
        for k in range(3):
            sx = TRACK_X[0] * T + 8 + k * 16
            d.line([(sx, yy + dirn * 2), (sx + 10, yy + dirn * (6 + k * 2))], fill=kit.INK, width=5)
            d.line([(sx, yy + dirn * 2), (sx + 10, yy + dirn * (6 + k * 2))], fill=kit.TIMBER[3], width=3)
    # posts for the guide line on each bank
    for (px, py) in ((16 * T + 20, y0 - 2), (19 * T + 8, y1 + 8)):
        rect(d, px, py - 22, 5, 24, kit.TIMBER[1])
        vline(d, px + 1, py - 22, 24, kit.TIMBER[3])
        rect(d, px - 2, py - 24, 9, 3, kit.IRON[2])
    OVERLAYS.append({'texture': KIT + 'bridge_deck.png', 'x': TRACK_X[0] * T - 4, 'y': y0 - 16, 'show_if': 'rail_span2_fixed'})


def paint_creek(img):
    """Span 1: a one-plank bridge over the creek, its fresh planks half eaten. New planks show once it's fixed."""
    d = ImageDraw.Draw(img)
    bx, by = CREEK_BRIDGE[0] * T, CREEK_Y * T
    # stone piers
    for px in (bx - 6, bx + T - 2):
        rect(d, px, by - 4, 8, T + 8, kit.GRANITE[1])
        vline(d, px + 1, by - 4, T + 8, kit.GRANITE[3])
    # the eaten deck: a few planks with ink bite marks
    for k in range(0, T, 7):
        if k in (7, 21):
            continue
        rect(d, bx, by + k, T, 5, kit.PLANK[2])
        hline(d, bx, by + k, T, kit.PLANK[4])
        ellipse(d, bx + 6 + (k % 3) * 5, by + k + 1, 7, 4, kit.k2.INK)
    # the fixed deck (an overlay) and the track over it
    fixed = new(T + 8, T + 8)
    fd = ImageDraw.Draw(fixed)
    for k in range(0, T + 2, 6):
        rect(fd, 4, k + 2, T, 5, kit.PLANK[3])
        hline(fd, 4, k + 2, T, kit.PLANK[4])
        hline(fd, 4, k + 6, T, kit.PLANK[1])
    for rx in (4 + 4, 4 + T - 8):
        rect(fd, rx - 1, 0, 5, T + 8, kit.INK)
        rect(fd, rx, 0, 3, T + 8, kit.IRON[3])
    path = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter3', 'props', 'creek_span_fixed.png')
    fixed.save(path)
    OVERLAYS.append({'texture': KIT + 'creek_span_fixed.png', 'x': bx - 4, 'y': by - 4, 'show_if': 'rail_span1_fixed'})


def paint_camp(img, above):
    for (x, y, w, h) in CAMP_TENTS:
        pic = kit.prop('tent_a' if x < 9 else 'tent_b')
        stand(img, above, pic, (x + w / 2) * T, (y + h) * T, (y + 1) * T)
    stand(img, None, kit.prop('campfire'), CAMPFIRE[0] * T + 16, (CAMPFIRE[1] + 1) * T, None)
    for i, (x, y) in enumerate(PILES):
        stand(img, above, kit.prop('plank_pile_a' if i % 2 == 0 else 'plank_pile_b'), (x + 1) * T, (y + 1) * T, y * T + 4)
    sx, sy, sw, sh = SIGNAL_BOX
    stand(img, above, kit.prop('signal_box'), (sx + sw / 2) * T, (sy + sh) * T, (sy + 1) * T)
    # the buffer stop at the south end of the line, past the camp
    stand(img, None, kit.prop('rail_bumper'), (TRACK_X[0] + 1) * T, 39 * T + 30, None, shadow=False) if False else None


def paint_cutting(img, above):
    """The rock cutting: the fallen boulder beside the jammed cart, and the cart parked on the siding once pushed."""
    d = ImageDraw.Draw(img)
    bx, by = CUT_ROCK
    pic = kit.k2.prop('boulder_a')
    stand(img, above, pic.resize((40, 33), Image.NEAREST), bx * T + 16, (by + 1) * T, by * T + 6)
    # a short siding: rails from the main line to the parking spot
    for k in range(3):
        rect(d, (19 + k) * T, 2 * T + 10, T, 4, kit.IRON[2])
        rect(d, (19 + k) * T, 2 * T + 22, T, 4, kit.IRON[2])
    OVERLAYS.append({'texture': KIT + 'handcar.png', 'x': SIDING[0] * T - 16, 'y': SIDING[1] * T - 20,
                     'show_if': 'rail_span3_fixed'})


def write_map():
    walk = walk_cells()
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
        terrain[y][x] = '=' if x in TRACK_X else '.'
    for (gx, gy, gw, gh) in GRASS:
        for x in range(gx, gx + gw):
            for y in range(gy, gy + gh):
                if (x, y) in walk and x not in TRACK_X:
                    terrain[y][x] = ','
    for y in range(H):
        for x in range(W):
            if y in RIVER_Y or y == CREEK_Y:
                terrain[y][x] = '~'
    for c in GAP + [CREEK_BRIDGE]:
        terrain[c[1]][c[0]] = '+'
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    npcs = old.get('npcs') or default_npcs()
    data = {
        'id': 'north_rail',
        'name': 'North Rail',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': old.get('music', 'north_rail'), 'music_fallback': old.get('music_fallback', 'windline_ridge'),
        'ambience': old.get('ambience', 'river'),
        'ground': 'res://assets/overworld/route1_destinations/north_rail_ground.png',
        'above': 'res://assets/overworld/route1_destinations/north_rail_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [{'x': x, 'y': 39, 'kind': 'step', 'to': 'kogane_crossing', 'spawn': 'from_north_rail', 'quiet': True}
                  for x in TRACK_X] +
                 [{'x': x, 'y': 0, 'kind': 'step', 'to': 'clockspire', 'spawn': 'from_rail', 'quiet': True}
                  for x in TRACK_X],
        'spawns': {'entrance': [17, 38, 'up'], 'from_clockspire': [17, 1, 'down']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()],
        'npcs': npcs,
        'step_gaps': [{'id': 'hollow_gorge', 'cells': [list(c) for c in GAP], 'bridged_if': 'rail_span2_fixed'}],
        'overlays': list(OVERLAYS),
        'pickups': [{'id': pid, 'x': c[0], 'y': c[1], 'item': item,
                     'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png', 'lines': [line]}
                    for (pid, c, item, line) in PICKUPS],
    }
    for k in ('music', 'ambience'):
        if k in old:
            data[k] = old[k]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    return data


def default_npcs():
    return [
        {'id': 'rail_bram', 'sprite': 'ranger', 'x': 15, 'y': 33, 'facing': 'right', 'move': 'look'},
        {'id': 'rail_mags', 'sprite': 'barista', 'x': 11, 'y': 30, 'facing': 'left', 'move': 'still'},
        {'id': 'rail_wim', 'sprite': 'kogane_jogger', 'x': 8, 'y': 35, 'facing': 'up', 'move': 'wander', 'radius': 2},
        {'id': 'rail_plank_blot', 'sprite_path': 'res://assets/battle/sheets/scrawl_blot.png', 'actor_kind': 'hero',
         'x': CREEK_BRIDGE[0], 'y': CREEK_BRIDGE[1], 'facing': 'down', 'move': 'still', 'event': 'route_battle',
         'encounter': 'rail_plank_blot', 'level': 20, 'flag': 'rail_span1_fixed', 'hide_if': 'rail_span1_fixed',
         'background': 'north_rail', 'event_if': 'rail_quest_started'},
        {'id': 'rail_rosa', 'sprite': 'jogger', 'x': 9, 'y': 24, 'facing': 'right', 'move': 'still', 'event': 'route_battle',
         'encounter': 'rail_rosa', 'level': 20, 'flag': 'rail_rosa_won', 'background': 'north_rail'},
        {'id': 'rail_otto', 'sprite': 'grandpa', 'x': 21, 'y': 17, 'facing': 'left', 'move': 'still', 'event': 'route_battle',
         'encounter': 'rail_otto', 'level': 19, 'flag': 'rail_otto_won', 'background': 'north_rail'},
        {'id': 'rail_sumi', 'sprite': 'kogane_girl', 'x': 20, 'y': 10, 'facing': 'left', 'move': 'still'},
        {'id': 'rail_cart', 'sprite_path': 'res://assets/overworld/people/rail_cart.png', 'x': CART[0], 'y': CART[1],
         'facing': 'down', 'move': 'still', 'hide_if': 'rail_span3_fixed'},
        {'id': 'rail_pike', 'sprite': 'route1_worker', 'x': 19, 'y': 6, 'facing': 'left', 'move': 'still'},
    ]


def main():
    t, kind, walk = build()
    place(t, kind, walk)
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    r1.paint_tall_grass(ground)
    slope = {c for c, k in kind.items() if k == 'slope'}
    rock = {c for c, k in kind.items() if k == 'rock'}
    fk.paint_cliffs(ground, slope | rock, 'grass')
    fk.paint_cliffs(ground, rock, 'rock')
    OVERLAYS.clear()
    above0 = new(W * T, H * T)
    paint_track(ground)
    paint_creek(ground)
    paint_gorge(ground, above0)
    paint_camp(ground, above0)
    paint_cutting(ground, above0)
    write_map()

    def render(tt, o):
        return r1.render(tt, o)
    kg.render = render
    kg.W, kg.H = W, H
    kg.ABOVE = ('tree', 'small_pine', 'sign')
    above = kg.draw_objects(ground, t)
    above.alpha_composite(above0)
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'north_rail_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'north_rail_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    r1.TALL.clear()
    print('north rail drawn:', len(t.objs), 'objects,', len(walk), 'walkable cells')


if __name__ == '__main__':
    main()
