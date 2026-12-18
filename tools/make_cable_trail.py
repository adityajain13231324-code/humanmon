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


def paint_gearhouse(img, above):
    """A squat stone tower house with a blue roof, a big gear window (empty: the gear is gone) and the cable
    pulley on top, the cable running over it."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    x, y, w, h = GEARHOUSE
    px, py, pw = x * T + 6, y * T + 18, w * T - 12
    bottom = (y + h) * T
    rect(d, px + 4, bottom - 4, pw, 8, (20, 50, 30, 70))          # shadow
    stone_block(d, px, py + 22, pw, bottom - py - 22)
    # the door
    dx = (x + 2) * T + 4
    rect(d, dx - 1, bottom - 40, 26, 40, STONE_D)
    rect(d, dx + 1, bottom - 38, 22, 38, hexc('6a4428'))
    for k in range(3):
        vline(d, dx + 6 + k * 6, bottom - 36, 34, hexc('553519'))
    rect(d, dx + 17, bottom - 20, 3, 3, hexc('d8b060'))
    # the gear window, empty, ink stains running down the stone
    gx, gy = px + 22, py + 42
    ellipse(d, gx - 14, gy - 14, 28, 28, STONE_D)
    ellipse(d, gx - 12, gy - 12, 24, 24, hexc('2c2a28'))
    vline(d, gx, gy - 12, 24, hexc('3c3a36'))
    hline(d, gx - 12, gy, 24, hexc('3c3a36'))
    for k in range(4):
        r = rng('gearink', k)
        sx = gx - 8 + k * 5
        vline(d, sx, gy + 12, r.randint(6, 16), INK)
    gx2 = px + pw - 26
    for k in range(3):                                              # a second, small window with a lamp
        rect(d, gx2 - 7, gy - 10, 14, 18, STONE_D)
        rect(d, gx2 - 5, gy - 8, 10, 14, hexc('f2d690'))
        vline(d, gx2, gy - 8, 14, STONE_D)
    # roof (on the above layer: it rises over people standing at the door)
    ry = py
    pts = [(px - 6, ry + 26), (px + pw // 2, ry - 6), (px + pw + 6, ry + 26)]
    a.polygon(pts, fill=ROOF, outline=ROOF_D)
    for k in range(1, 6):
        yy = ry - 6 + k * 6
        half = (yy - (ry - 6)) * (pw + 12) / 2 / 32
        a.line([(px + pw // 2 - half, yy), (px + pw // 2 + half, yy)], fill=ROOF_L if k % 2 else ROOF_D)
    # the pulley on the roof ridge, where the cable runs
    cx, cy = px + pw // 2, ry - 14
    rect(a, cx - 3, cy, 6, 10, STEEL_D)
    a.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], outline=STEEL_D, width=3)
    ellipse(a, cx - 3, cy - 3, 6, 6, STEEL_L)
    CABLE_TOPS.append((cx, cy - 8))


def paint_windmill(img, above):
    """A timber tower with a four-sailed windmill that drives the cable's brake. The brake hatch at its foot is
    sealed with hard ink (the REVEAL wall in front of it)."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    x, y, w, h = WINDMILL
    bx0, bx1 = x * T + 12, (x + w) * T - 12
    top, bottom = y * T + 4, (y + h) * T
    rect(d, bx0 + 4, bottom - 4, bx1 - bx0, 8, (20, 50, 30, 70))
    # a stone plinth
    stone_block(d, bx0 - 6, bottom - 34, bx1 - bx0 + 12, 34)
    # the brake hatch on the plinth, right above the ink wall cell
    hx = INK_WALL[0] * T + 4
    rect(d, hx, bottom - 30, 24, 28, STEEL_D)
    rect(d, hx + 2, bottom - 28, 20, 26, hexc('6e5a3a'))
    hline(d, hx + 2, bottom - 18, 20, STEEL_D)
    # timber legs tapering up, with cross braces (ground: they're behind you when you stand at the hatch)
    mid = (bx0 + bx1) // 2
    for (x0, x1) in ((bx0 + 6, mid - 14), (bx1 - 6, mid + 14)):
        d.line([(x0, bottom - 34), (x1, top + 20)], fill=WOOD_D, width=7)
        d.line([(x0, bottom - 34), (x1, top + 20)], fill=WOOD, width=4)
    for k in range(4):
        yy = bottom - 50 - k * 26
        t0 = (bottom - 34 - yy) / (bottom - 34 - top - 20)
        lx = bx0 + 6 + (mid - 14 - bx0 - 6) * t0
        rx = bx1 - 6 + (mid + 14 - bx1 + 6) * t0
        d.line([(lx, yy), (rx, yy)], fill=WOOD_D, width=4)
        d.line([(lx, yy - 1), (rx, yy - 1)], fill=WOOD_L, width=1)
    # the head house and the sails on the above layer
    hx0, hy0 = mid - 20, top
    a.rounded_rectangle([hx0, hy0, hx0 + 40, hy0 + 30], radius=3, fill=WOOD, outline=WOOD_D)
    a.polygon([(hx0 - 4, hy0 + 2), (mid, hy0 - 16), (hx0 + 44, hy0 + 2)], fill=ROOF, outline=ROOF_D)
    rect(a, hx0 + 14, hy0 + 10, 12, 12, hexc('f2d690'))
    hub = (mid, hy0 + 16)
    for k in range(4):
        ang = math.radians(20 + k * 90)
        ex, ey = hub[0] + math.cos(ang) * 58, hub[1] + math.sin(ang) * 58
        a.line([hub, (ex, ey)], fill=WOOD_D, width=3)
        nx, ny = -math.sin(ang), math.cos(ang)
        p1 = (hub[0] + math.cos(ang) * 12, hub[1] + math.sin(ang) * 12)
        quad = [p1, (ex, ey), (ex + nx * 15, ey + ny * 15), (p1[0] + nx * 9, p1[1] + ny * 9)]
        a.polygon(quad, fill=hexc('f2ead4'), outline=WOOD_D)
        for s in range(1, 4):
            f = s / 4
            qx, qy = p1[0] + (ex - p1[0]) * f, p1[1] + (ey - p1[1]) * f
            a.line([(qx, qy), (qx + nx * (9 + 6 * f), qy + ny * (9 + 6 * f))], fill=hexc('c8b890'))
    # ink smeared across two sails
    for k in range(10):
        r = rng('millink', k)
        ellipse(a, hub[0] + r.randint(-30, 30), hub[1] + r.randint(-26, 30), r.randint(4, 8), r.randint(3, 6), INK)
    ellipse(a, hub[0] - 5, hub[1] - 5, 10, 10, STEEL_D)
    ellipse(a, hub[0] - 2, hub[1] - 2, 4, 4, STEEL_L)
    # the cable sheave on top of the head house
    rect(a, mid - 3, hy0 - 26, 6, 12, STEEL_D)
    a.ellipse([mid - 8, hy0 - 34, mid + 8, hy0 - 18], outline=STEEL_D, width=3)
    CABLE_TOPS.append((mid, hy0 - 33))


def paint_anchor(img, above):
    """The Anchor Cage: an iron cage of girders holding a huge counterweight, a big sheave on top, and the cable
    hanging slack beside it where it jumped off."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    x, y, w, h = ANCHOR
    x0, x1 = x * T + 8, (x + w) * T - 8
    top, bottom = y * T - 40, (y + h) * T
    rect(d, x0 + 4, bottom - 4, x1 - x0, 8, (20, 50, 30, 70))
    stone_block(d, x0 - 4, bottom - 22, x1 - x0 + 8, 22)
    # the counterweight inside the cage
    cw0, cw1 = x0 + 34, x1 - 34
    rect(d, cw0, bottom - 74, cw1 - cw0, 50, STEEL_D)
    rect(d, cw0 + 2, bottom - 72, cw1 - cw0 - 4, 46, hexc('4a4e58'))
    for k in range(3):
        hline(d, cw0 + 2, bottom - 62 + k * 14, cw1 - cw0 - 4, STEEL_D)
    hline(d, cw0 + 2, bottom - 72, cw1 - cw0 - 4, STEEL_L)
    # girders: four posts and X braces (ground layer)
    for px in (x0 + 4, x0 + 26, x1 - 26, x1 - 4):
        rect(d, px - 3, top + 30, 6, bottom - 22 - top - 30, hexc('7a4636'))
        vline(d, px - 3, top + 30, bottom - 22 - top - 30, hexc('a35a42'))
    for yy in range(top + 34, bottom - 30, 22):
        d.line([(x0 + 4, yy), (x0 + 26, yy + 22)], fill=hexc('5a3426'), width=2)
        d.line([(x1 - 4, yy), (x1 - 26, yy + 22)], fill=hexc('5a3426'), width=2)
    # top beam and the big sheave (above layer)
    rect(a, x0 - 6, top + 24, x1 - x0 + 12, 9, hexc('7a4636'))
    hline(a, x0 - 6, top + 24, x1 - x0 + 12, hexc('b86a4e'))
    hline(a, x0 - 6, top + 32, x1 - x0 + 12, hexc('4a2a1e'))
    cx, cy = (x0 + x1) // 2, top + 8
    a.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], outline=STEEL_D, width=5)
    for ang in range(0, 360, 45):
        r = math.radians(ang)
        a.line([(cx, cy), (cx + math.cos(r) * 19, cy + math.sin(r) * 19)], fill=STEEL, width=2)
    ellipse(a, cx - 5, cy - 5, 10, 10, STEEL_L)
    rect(a, cx - 4, cy + 18, 8, 10, STEEL_D)
    CABLE_TOPS.append((cx, cy - 20))
    # the slipped cable: a slack loop hanging down the cage's side (ground layer, behind the winch)
    pts = [(cx + 20, cy - 4)]
    for k in range(1, 12):
        t = k / 11
        pts.append((cx + 26 + t * 14, cy + t * 86 + math.sin(t * math.pi) * 10))
    d.line(pts, fill=STEEL_D, width=3)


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
        'music': old.get('music', 'windline_ridge'),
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
    data = write_map()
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
    paint_gearhouse(ground, above0)
    paint_windmill(ground, above0)
    paint_anchor(ground, above0)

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
