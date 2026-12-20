"""The Windline Cable Trail: the maintenance path under the ropeway cable, with its three towers (Chapter 2).

East of the Windline Ridge station a narrow trail follows the cable up the mountain. The night the Pagoda lit, ink
rode the wind down the cable and broke the three towers that hold it up:
  1. the Gearhouse    - an ink blob swallowed the drive gear and sits on the doorstep (a fight)
  2. the Windmill     - ink set hard over the brake hatch with little Pip still inside (REVEAL melts it)
  3. the Anchor Cage  - the cable jumped off its sheave; only real strength can lift it back (Kratos)
Fix all three, then tell Tetsu, and the ropeway runs to Skystep Haven.

    python tools/make_cable_trail.py

Writes:
  data/maps/windline_cable_trail.json (walk grid, terrain, exits, people, signs; keeps hand edits to people)
  assets/overworld/route1_destinations/windline_cable_trail_ground.png
  assets/overworld/route1_destinations/windline_cable_trail_above.png
  tools/preview/windline_cable_trail.png
Same kit as Windline Ridge (tools/make_windline_art.py), so the two maps join without a seam.
"""
import json
import math
import os

from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
import make_kogane_art as kg
import make_windline_art as wl
import chapter2_kit as kit
from PIL import ImageFilter
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 40, 20
MAP = os.path.join(ROOT, 'data', 'maps', 'windline_cable_trail.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'windline_cable_trail.png')

GEARHOUSE = (7, 7, 5, 4)           # x, y, w, h of the stone tower house (blocked)
WINDMILL = (20, 2, 6, 4)           # the windmill tower base
ANCHOR = (33, 8, 5, 4)             # the iron anchor cage
INK_WALL = (23, 7)                 # ink set hard over the windmill's brake hatch (REVEAL)
PIP = (23, 6)
WINCH = (35, 12)                   # the anchor winch (a thing you talk to)
SIGNS = {'cable_trail_sign': (3, 12), 'cable_trail_gear_sign': (6, 11), 'cable_trail_mill_sign': (19, 7),
         'cable_trail_anchor_sign': (32, 12), 'cable_trail_end': (39, 12)}
BENCH = (17, 10)
POTION = (38, 14)


def walk_cells():
    w = set()
    for x in range(0, 16):
        for y in (13, 14):
            w.add((x, y))
    for x in range(6, 13):
        for y in (11, 12):
            w.add((x, y))
    for y in range(8, 15):
        for x in (14, 15):
            w.add((x, y))
    for x in range(14, 31):
        for y in (8, 9):
            w.add((x, y))
    for c in ((16, 10), (18, 10), (16, 11)):     # a little lookout bay with a bench
        w.add(c)
    w.add(INK_WALL)
    w.add(PIP)
    for y in range(8, 15):
        for x in (29, 30):
            w.add((x, y))
    for x in range(29, 40):
        for y in (13, 14):
            w.add((x, y))
    for x in range(31, 39):
        w.add((x, 12))
    for x, y in SIGNS.values():
        w.discard((x, y))
    gx, gy, gw, gh = GEARHOUSE
    for x in range(gx, gx + gw):
        for y in range(gy, gy + gh):
            w.discard((x, y))
    w.discard(WINCH)
    w.add(WINCH)                                 # the winch stands on the trail: it's an object you talk to
    return w


def is_vista(x, y):
    return y <= 1 or (y <= 3 and x >= 27)


def build():
    walk = walk_cells()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            t.t[y][x] = '=' if (x, y) in walk else '.'
    t.t[BENCH[1]][BENCH[0]] = '.'
    kind = {}
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if c in walk:
                continue
            if c in SIGNS.values():
                kind[c] = 'sign'
            elif is_vista(x, y):
                kind[c] = 'vista'
            elif in_box(c, GEARHOUSE):
                kind[c] = 'gearhouse'
            elif in_box(c, WINDMILL):
                kind[c] = 'windmill'
            elif in_box(c, ANCHOR):
                kind[c] = 'anchor'
            else:
                kind[c] = 'slope'
    return t, kind, walk


def in_box(c, box):
    x, y, w, h = box
    return x <= c[0] < x + w and y <= c[1] < y + h


def place(t, kind, walk):
    used = set(SIGNS.values()) | {BENCH}
    for c in SIGNS.values():
        t.obj('sign', *c)
    t.objs.append(dict(kind='bench', x=BENCH[0], y=BENCH[1], w=1, h=1, blocks=True))
    near = lambda c, r: any((c[0] + dx, c[1] + dy) in walk for dx in range(-r, r + 1) for dy in range(-r, r + 1))
    slope = {c for c, k in kind.items() if k == 'slope'}
    face = {c for c in slope if (c[0], c[1] + 1) not in slope}
    keep_clear = set()
    for box in (GEARHOUSE, WINDMILL, ANCHOR):            # room around each tower so it reads clearly
        x, y, w, h = box
        for xx in range(x - 1, x + w + 1):
            for yy in range(y - 2, y + h):
                keep_clear.add((xx, yy))
    cand = {c for c in slope - face - keep_clear if not near(c, 1)}
    for y in range(-1, H):
        for x in range(-1, W):
            cells = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
            inside = [c for c in cells if 0 <= c[0] < W and 0 <= c[1] < H]
            if len(inside) < 4 and not (y + 1 >= H or x < 0 or x + 1 >= W):
                continue
            if len(inside) < 2 or not all(c in cand and c not in used for c in inside):
                continue
            if rng('ctree', x, y).random() < 0.5:
                t.objs.append(dict(kind='tree', x=x, y=y, w=2, h=2, blocks=True,
                                   variant='round' if rng('ctv', x, y).random() < 0.35 else 'pine'))
                used.update(inside)
    for c in sorted(slope - face - used - keep_clear):
        r = rng('csmall', *c).random()
        if near(c, 1):
            if r < 0.12:
                t.obj('rock', *c)
            elif r < 0.2:
                t.obj('bush', *c)
        elif r < 0.55:
            t.objs.append(dict(kind='small_pine', x=c[0], y=c[1], w=1, h=1, blocks=True))


# ---------------------------------------------------------------- the three towers

STONE, STONE_D, STONE_L = hexc('9a968c'), hexc('5e5a52'), hexc('c4c0b4')
WOOD, WOOD_D, WOOD_L = hexc('b07a48'), hexc('6e4626'), hexc('d8a068')
STEEL, STEEL_D, STEEL_L = hexc('5c6270'), hexc('34383f'), hexc('8a92a2')
ROOF, ROOF_L, ROOF_D = hexc('4a62b0'), hexc('7a92d8'), hexc('2e3e78')
INK = hexc('2a2350')
CABLE_TOPS = []                       # (x, y) pixel points the cable passes over, filled by the tower painters


def stone_block(d, x, y, w, h):
    rect(d, x, y, w, h, STONE_D)
    rect(d, x + 1, y + 1, w - 2, h - 2, STONE)
    row = 0
    for yy in range(y + 2, y + h - 2, 9):
        off = 0 if row % 2 == 0 else 9
        hline(d, x + 1, yy + 8, w - 2, STONE_D)
        for xx in range(x + 4 + off, x + w - 4, 18):
            vline(d, xx, yy, 8, STONE_D)
            hline(d, xx + 1, yy, 15, STONE_L)
        row += 1


OVERLAYS = []                         # story pictures: the fixed gear, the clean sails (filled by the painters)
KIT_DIR = 'res://assets/overworld/kit/chapter2/props/'


def stand(img, above, pic, x, bottom, above_from):
    """Put a kit picture with its bottom-left at (x, bottom), a soft shadow under it, and the part higher than
    above_from on the above layer so people walking behind it are hidden."""
    y = bottom - pic.height
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).ellipse([x + 8, bottom - 12, x + pic.width + 10, bottom + 10], fill=(20, 50, 30, 70))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(4)))
    img.alpha_composite(pic, (x, y))
    if above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, above_from - y)), (x, y))
    return y


def paint_gearhouse(img, above):
    """Tower one (kit picture): a stone tower house with a slate roof. The round gear window shows an empty hole
    with ink running down until the gear is fixed (a story overlay swaps in the brass gear), and the cable pulley
    sits on the roof ridge."""
    x, y, w, h = GEARHOUSE
    pic = kit.prop('gearhouse')
    px, bottom = x * T - 6, (y + h) * T
    top = stand(img, above, pic, px, bottom, (y + 1) * T)
    # the gear window on the wall, left of the door
    gw = kit.prop('gear_window_broken')
    wx, wy = px + 6 + 16, bottom - 52
    img.alpha_composite(gw, (wx, wy))
    OVERLAYS.append({'texture': KIT_DIR + 'gear_window_fixed.png', 'x': wx, 'y': wy, 'show_if': 'tower_gear_fixed'})
    # the pulley on the ridge, where the cable runs
    a = ImageDraw.Draw(above)
    cx, cy = px + pic.width // 2, top - 4
    rect(a, cx - 3, cy, 6, 12, kit.IRON[1])
    a.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], outline=kit.INK, width=5)
    a.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], outline=kit.IRON[2], width=3)
    ellipse(a, cx - 3, cy - 3, 6, 6, kit.BRASS[3])
    CABLE_TOPS.append((cx, cy - 9))


def paint_windmill(img, above):
    """Tower two (kit picture): a timber windmill on a stone plinth. Its sails are their own picture: inked and still
    until the brake is fixed, then a clean set turns slowly (a story overlay). The brake hatch at its foot is sealed
    with hard ink, the reveal wall in front of it."""
    x, y, w, h = WINDMILL
    pic = kit.prop('windmill_low')
    px, bottom = x * T, (y + h) * T
    top = stand(img, above, pic, px, bottom, (y + 1) * T)
    mid = px + pic.width // 2
    # the brake hatch on the plinth, right above the ink wall cell
    d = ImageDraw.Draw(img)
    hx = INK_WALL[0] * T + 4
    rect(d, hx - 1, bottom - 33, 26, 31, kit.INK)
    rect(d, hx, bottom - 32, 24, 29, kit.IRON[1])
    rect(d, hx + 2, bottom - 30, 20, 25, kit.PLANK[1])
    for k in range(3):
        vline(d, hx + 6 + k * 6, bottom - 29, 23, kit.PLANK[0])
    hline(d, hx + 2, bottom - 20, 20, kit.IRON[1])
    ellipse(d, hx + 16, bottom - 18, 4, 4, kit.BRASS[3])
    # the sails are story overlays: inked and still until the brake is fixed, then clean and turning
    hub = (mid, top + 50 + 18)
    clean = kit.prop('windmill_sails_clean')
    OVERLAYS.append({'texture': KIT_DIR + 'windmill_sails_inked.png', 'x': hub[0] - clean.width // 2,
                     'y': hub[1] - clean.height // 2, 'hide_if': 'tower_windmill_fixed', 'front': True})
    OVERLAYS.append({'texture': KIT_DIR + 'windmill_sails_clean.png', 'x': hub[0] - clean.width // 2,
                     'y': hub[1] - clean.height // 2, 'show_if': 'tower_windmill_fixed', 'spin': 24, 'front': True})
    CABLE_TOPS.append((mid, top + 50 - 46))


def paint_anchor(img, above):
    """Tower three (kit picture): an iron girder cage over the nine-tonne counterweight, the big sheave on top. The
    cable hanging slack down its side (and the same cable back in the sheave once Kratos lifts it) are story overlays
    drawn by tools/make_anchor_lift.py, which also has the lifting cutscene's pictures."""
    x, y, w, h = ANCHOR
    pic = kit.prop('anchor_cage')
    px, bottom = x * T, (y + h) * T
    top = stand(img, above, pic, px, bottom, (y + 1) * T)
    cx, cy = px + pic.width // 2, top + 42
    CABLE_TOPS.append((cx, cy - 26))
    for name, cond in (('anchor_cable_slack', 'hide_if'), ('anchor_cable_seated', 'show_if')):
        OVERLAYS.append({'texture': 'res://assets/overworld/kit/chapter2/props/%s.png' % name, 'x': 1132, 'y': 194,
                         cond: 'tower_anchor_fixed', 'front': True})


def paint_cable(above):
    """The ropeway cable: in from the ridge on the left, over each tower, and off into the clouds at the top right."""
    a = ImageDraw.Draw(above)
    pts = [(-8, 5 * T)] + sorted(CABLE_TOPS) + [(W * T + 8, -20)]
    for off in (-3, 3):
        for (p0, p1) in zip(pts, pts[1:]):
            seg = []
            for k in range(13):
                t = k / 12
                seg.append((p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t + math.sin(t * math.pi) * 8 + off))
            a.line(seg, fill=STEEL_D, width=2)
            a.line([(x, y - 1) for x, y in seg], fill=STEEL_L, width=1)


def obj_winch():
    """The anchor winch: a drum with a crank and a ratchet, on an iron frame (also the map person's sprite)."""
    img = new(T, 48)
    d = ImageDraw.Draw(img)
    rect(d, 3, 30, 26, 16, STEEL_D)
    rect(d, 5, 32, 22, 12, hexc('4a4e58'))
    ellipse(d, 6, 12, 20, 20, hexc('7a4636'))
    ellipse(d, 9, 15, 14, 14, hexc('a35a42'))
    for k in range(3):
        hline(d, 9, 18 + k * 3, 14, STEEL_D)
    rect(d, 14, 6, 3, 10, STEEL_D)
    rect(d, 14, 5, 10, 3, STEEL)
    rect(d, 22, 3, 4, 6, hexc('d8b060'))
    return outline(img)


def winch_sheet():
    """A 3x4 walking-sheet layout with the winch in every frame, so the map can show it as a person you talk to."""
    one = obj_winch()
    sheet = new(3 * T, 4 * 48)
    for row in range(4):
        for col in range(3):
            sheet.alpha_composite(one, (col * T, row * 48))
    return sheet


def write_map():
    walk = walk_cells()
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
        terrain[y][x] = '='
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    npcs = old.get('npcs') or [
        {'id': 'cable_mina', 'sprite': 'kogane_student', 'x': 12, 'y': 12, 'facing': 'left', 'move': 'look'},
        {'id': 'cable_gear_blot', 'sprite_path': 'res://assets/battle/sheets/bulk_blot.png', 'actor_kind': 'hero',
         'x': 9, 'y': 11, 'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'cable_gear_blot',
         'level': 15, 'flag': 'tower_gear_fixed', 'hide_if': 'tower_gear_fixed', 'background': 'windline_ridge'},
        {'id': 'cable_pip', 'sprite': 'kid', 'x': PIP[0], 'y': PIP[1], 'facing': 'down', 'move': 'still',
         'show_if': 'revealed_windmill_brake_ink'},   # inside the hatch until you melt the ink
        {'id': 'cable_winch', 'sprite_path': 'res://assets/overworld/people/cable_winch.png', 'x': WINCH[0], 'y': WINCH[1],
         'facing': 'down', 'move': 'still'},
        {'id': 'cable_dagny', 'sprite': 'route1_worker', 'x': 33, 'y': 13, 'facing': 'right', 'move': 'look'},
    ]
    data = {
        'id': 'windline_cable_trail',
        'name': 'Windline Cable Trail',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': old.get('music', 'cable_trail'), 'music_fallback': old.get('music_fallback', 'windline_ridge'),
        'ambience': old.get('ambience', 'ridge_wind'),
        'ground': 'res://assets/overworld/route1_destinations/windline_cable_trail_ground.png',
        'above': 'res://assets/overworld/route1_destinations/windline_cable_trail_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [{'x': 0, 'y': yy, 'kind': 'step', 'to': 'windline_ridge', 'spawn': 'from_cable_trail', 'quiet': True}
                  for yy in (13, 14)],
        'spawns': {'entrance': [1, 13, 'right']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()],
        'npcs': npcs,
        'reveal_walls': [{'id': 'windmill_brake_ink', 'x': INK_WALL[0], 'y': INK_WALL[1]}],
        'overlays': list(OVERLAYS),
        'pickups': [{'id': 'cable_trail_potion', 'x': POTION[0], 'y': POTION[1], 'item': 'big_potion',
                     'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
                     'lines': ['A Big Potion was tucked in a toolbox at the end of the trail.']}],
    }
    for k in ('music', 'ambience'):
        if k in old:
            data[k] = old[k]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    return data


def main():
    t, kind, walk = build()
    place(t, kind, walk)
    ground = mt.draw_ground(t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    slope = {c for c, k in kind.items() if k in ('slope', 'sign', 'gearhouse', 'windmill', 'anchor')}
    fk.paint_cliffs(ground, slope, 'grass')
    wl.is_vista = is_vista
    mt.W, mt.H = W, H
    wl.paint_vista(ground, kind)
    wl.paint_rails(ground, kind, walk)
    above0 = new(W * T, H * T)
    CABLE_TOPS.clear()
    OVERLAYS.clear()
    paint_gearhouse(ground, above0)
    paint_windmill(ground, above0)
    paint_anchor(ground, above0)
    write_map()

    def render(tt, o):
        if o['kind'] == 'bench':
            return mt.obj_bench()
        return r1.render(tt, o)
    kg.render = render
    kg.W, kg.H = W, H
    kg.ABOVE = ('tree', 'small_pine', 'sign')
    above = kg.draw_objects(ground, t)
    above0.alpha_composite(above)
    paint_cable(above0)
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'windline_cable_trail_ground.png'), optimize=True)
    above0.save(os.path.join(OUT, 'windline_cable_trail_above.png'), optimize=True)
    winch_sheet().save(os.path.join(ROOT, 'assets', 'overworld', 'people', 'cable_winch.png'))
    prev = ground.copy()
    prev.alpha_composite(above0)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    print('cable trail drawn:', len(t.objs), 'objects')


if __name__ == '__main__':
    main()
