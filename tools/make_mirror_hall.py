"""The Mirror Grove, floor 2 (Chapter 4): the Mirror Hall (30 x 22).

A long hall split down the middle by a wall of glass. You walk the west half; your Reflection walks the east half, as
a mirror would: up is up, but left is right. Three rooms, one above the other. Each has a pressure plate on your side
and one on the Reflection's side, and the glass gate north opens only while you both stand on your plates.

  Room 1 (bottom)  the plates face each other across the glass: just stand on yours.
  Room 2 (middle)  the Reflection's plate is one step off. A pillar on its side holds it back while you walk on.
                   The Glass Duo (Lv 32, a double battle) stand by the north wall.
  Room 3 (top)     no pillars help. Face the glass and use STILL (Time Stone): the Reflection holds still while you
                   walk to your plate.

Facing the glass also lets you MATCH: your Reflection steps back across from you. Stepping into a gateway does the
same, so you can never get stuck. Logic: scripts/overworld/mirror_twin.gd, the map's "mirror" field.

    python tools/make_mirror_hall.py
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter4_kit as kit
import make_route1_art as r1
from pixelart import hexc, shade, mix, new, rect, hline, vline, rng


def ellipse(d, cx, cy, rx, ry, c):
    """An ellipse by its middle and radii."""
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)

ROOT = r1.ROOT
T = 32
W, H = 30, 22
ART = 'res://assets/overworld/chapter4/'
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
GLASS_X = (14, 15)
SUM = 29                       # the Reflection stands at x' = 29 - x
DIVIDERS = (7, 14)             # wall rows between the rooms
GATE_X = (6, 7)
ENTRY_X = (6, 7)


def mx(x):
    return SUM - x


PLATES = [   # [your plate, the Reflection's plate, flag]
    {'id': 'mh_plate_1', 'you': [4, 17], 'twin': [mx(4), 17], 'flag': 'mh_plate_1'},
    {'id': 'mh_plate_2', 'you': [3, 10], 'twin': [mx(5), 10], 'flag': 'mh_plate_2'},
    {'id': 'mh_plate_3', 'you': [8, 2], 'twin': [16, 5], 'flag': 'mh_plate_3'},
]
# Pillars: room 2's one stands on the Reflection's side only (it holds the Reflection back). Room 3's are in pairs,
# one each side, so they never help: only STILL does.
PILLARS = [(mx(4), 10), (3, 4), (mx(3), 4), (11, 2), (mx(11), 2)]
SIGNS = [
    {'id': 'mh_sign_1', 'cells': [[2, 20]]},
    {'id': 'mh_sign_3', 'cells': [[12, 6]]},
    {'id': 'mh_ink_sketch', 'cells': [[10, 7]]},   # on the wall: the hooded writer's second sketch
]
INK_SKETCH = (10, 7)
SPIRIT_AT = (9, 20)            # by the way in: its spirit lantern (GLOW)
KIT = 'res://assets/overworld/kit/chapter4/props/'
GATES = [   # (row, flag): your gate and the Reflection's both open with the plate below them
    (14, 'mh_plate_1'), (7, 'mh_plate_2'), (0, 'mh_plate_3'),
]


def floor_cells():
    f = set()
    for y in range(1, H - 1):
        if y in DIVIDERS:
            continue
        for x in list(range(1, 14)) + list(range(16, W - 1)):
            f.add((x, y))
    for (x, y) in PILLARS:
        f.discard((x, y))
    for s in SIGNS:
        for c in s['cells']:
            f.discard(tuple(c))
    f.discard(SPIRIT_AT)
    for (row, _) in GATES:                     # gateways (blocked by the glass gate overlays until they open)
        for x in GATE_X:
            f.add((x, row))
            if row > 0:
                f.add((mx(x), row))
    for x in ENTRY_X:
        f.add((x, H - 1))
    return f


def paint(floor):
    img = new(W * T, H * T)
    above = new(W * T, H * T)
    d = ImageDraw.Draw(img)
    base = hexc('1a1c26')
    rect(d, 0, 0, W * T, H * T, base)
    # floor: dark polished stone with a silver grid, a soft sheen
    for (x, y) in floor:
        r = rng('mhf', x, y)
        c = mix(hexc('2a2e3c'), hexc('323848'), r.random() * 0.6)
        rect(d, x * T, y * T, T, T, c)
        hline(d, x * T, y * T, T, hexc('3c4254'))
        vline(d, x * T, y * T, T, hexc('3c4254'))
        if r.random() < 0.18:
            ellipse(d, x * T + r.randint(6, 24), y * T + r.randint(6, 24), 3, 1, hexc('5a6478'))
    # walls: silver panels with a dark top
    for y in range(H):
        for x in range(W):
            if (x, y) in floor or x in GLASS_X:
                continue
            c = hexc('3e4250')
            rect(d, x * T, y * T, T, T, c)
            rect(d, x * T, y * T, T, 10, hexc('22242e'))
            hline(d, x * T, y * T + 10, T, hexc('8a90a2'))
            vline(d, x * T + T - 1, y * T + 10, T - 10, hexc('2a2c36'))
    # the wall of glass down the middle: a tall pane that shimmers
    gx = GLASS_X[0] * T
    for y in range(H * T):
        t = (y % 96) / 96.0
        for i in range(2 * T):
            edge = min(i, 2 * T - 1 - i)
            c = mix(hexc('6a8296'), hexc('d6e6ee'), max(0.0, 0.55 - abs(t - 0.5)) + (0.25 if edge < 3 else 0.0))
            img.putpixel((gx + i, y), (*tuple(c)[:3], 255))
    for y in range(0, H * T, 64):                  # streaks of light across the glass
        for i in range(2 * T):
            yy = y + i // 2
            if yy < H * T:
                img.putpixel((gx + i, yy), (246, 252, 255, 255))
    vline(d, gx, 0, H * T, hexc('c4ccd8'))
    vline(d, gx + 2 * T - 1, 0, H * T, hexc('c4ccd8'))
    # pillars: silver columns, their tops go over people
    for (x, y) in PILLARS:
        col = new(T, 64)
        cd = ImageDraw.Draw(col)
        rect(cd, 6, 6, 20, 56, hexc('84848e'))
        rect(cd, 6, 6, 6, 56, hexc('acacb4'))
        rect(cd, 22, 6, 4, 56, hexc('5a5a66'))
        rect(cd, 3, 0, 26, 8, hexc('d4d4da'))
        rect(cd, 3, 56, 26, 8, hexc('5a5a66'))
        img.alpha_composite(col, (x * T, (y + 1) * T - 64))
        above.alpha_composite(col.crop((0, 0, T, 40)), (x * T, (y + 1) * T - 64))
    # plates: silver rings set in the floor
    for p in PLATES:
        for c in (p['you'], p['twin']):
            cx, cy = c[0] * T + 16, c[1] * T + 16
            ellipse(d, cx, cy, 13, 11, hexc('22242e'))
            ellipse(d, cx, cy, 11, 9, hexc('a6bccc'))
            ellipse(d, cx, cy, 8, 6, hexc('3a4a5a'))
    # the hooded writer's second sketch, in ink on the wall: two little figures facing across a line
    sx, sy = INK_SKETCH[0] * T, INK_SKETCH[1] * T
    ink = (30, 24, 60, 230)
    vline(d, sx + 16, sy + 12, 18, ink)
    for fx in (sx + 8, sx + 24):
        ellipse(d, fx, sy + 16, 3, 3, ink)
        vline(d, fx, sy + 19, 7, ink)
        hline(d, fx - 3, sy + 22, 7, ink)
    # signs: small silver plaques on posts
    for s in SIGNS:
        if s['id'] == 'mh_ink_sketch':
            continue
        for (x, y) in s['cells']:
            rect(d, x * T + 14, y * T + 14, 4, 16, hexc('5a5a66'))
            rect(d, x * T + 5, y * T + 4, 22, 13, hexc('acacb4'))
            rect(d, x * T + 7, y * T + 6, 18, 9, hexc('3a4a5a'))
    # the way in (south) and the steps on (north)
    for x in ENTRY_X:
        rect(d, x * T, (H - 1) * T, T, T, hexc('2a2e3c'))
    img.alpha_composite(kit.prop('stair_down'), (GATE_X[0] * T, -6))
    return img, above


def gate_pic():
    """A pane of glass across a two-tile gateway, with a silver frame."""
    g = new(2 * T, 44)
    d = ImageDraw.Draw(g)
    for y in range(6, 44):
        c = mix(hexc('7a98b0'), hexc('d6e6ee'), 0.35 + 0.45 * ((y % 14) / 14.0))
        hline(d, 3, y, 2 * T - 6, c)
    for i in range(4, 2 * T - 4, 10):           # diagonal glints
        for k in range(10):
            if 10 + k * 3 < 42:
                g.putpixel((min(2 * T - 4, i + k), 10 + k * 3), (246, 252, 255, 255))
    rect(d, 3, 40, 2 * T - 6, 4, hexc('5a6a7a'))
    rect(d, 0, 0, 2 * T, 6, hexc('acacb4'))
    rect(d, 0, 0, 3, 44, hexc('84848e'))
    rect(d, 2 * T - 3, 0, 3, 44, hexc('84848e'))
    g.putalpha(Image.eval(g.getchannel('A'), lambda a: min(a, 240)))
    return g


def plate_glow():
    g = new(T + 16, T + 16)
    d = ImageDraw.Draw(g)
    for r, a in ((22, 40), (17, 90), (13, 170)):
        ellipse(d, 24, 24, r, int(r * 0.85), (168, 236, 255, a))
    ellipse(d, 24, 24, 8, 6, hexc('f6fcff'))
    return g.filter(ImageFilter.GaussianBlur(1))


def spirit(id_, cell, flag, where):
    """A spirit lantern (GLOW): light it and the Rift can bring you to this floor."""
    return {'id': id_, 'cells': [list(cell)], 'flag': flag, 'x': cell[0] * 32, 'y': (cell[1] + 1) * 32 - 48,
            'texture': KIT + 'spirit_lantern_cold.png', 'lit_texture': KIT + 'spirit_lantern_lit.png',
            'cold': ['A glass lantern on a stone post, cold and empty. The glass is warm to the touch, as if waiting.'],
            'ask': 'Light the spirit lantern with GLOW?',
            'lit': ['The Soul Stone\'s light pours into the glass. The lantern burns orange, and stays lit.',
                    '(The Rift can find ' + where + ' now: open the Town Map anywhere and travel straight here.)'],
            'done': ['The spirit lantern burns steady and orange. The Rift knows the way here now.']}


def write(floor):
    path = os.path.join(ROOT, 'data', 'maps', 'mirror_grove_hall.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    blocked = [['#'] * W for _ in range(H)]
    for (x, y) in floor:
        blocked[y][x] = '.'
    overlays = []
    for (row, flag) in GATES:
        for xs in ([GATE_X[0], GATE_X[1]], [mx(GATE_X[1]), mx(GATE_X[0])]):
            if row == 0 and xs[0] > 14:
                continue
            overlays.append({'texture': ART + 'mirror_gate.png', 'x': xs[0] * T, 'y': row * T - 10,
                             'blocks': [[xs[0], row], [xs[1], row]], 'hide_if': flag})
    for p in PLATES:
        for c in (p['you'], p['twin']):
            overlays.append({'texture': ART + 'mirror_plate_lit.png', 'x': c[0] * T - 8, 'y': c[1] * T - 8,
                             'show_if': p['flag']})
    sync = [[x, y] for x in GATE_X for (y, _) in GATES if y > 0] + [[x, H - 2] for x in ENTRY_X]
    data = {
        'id': 'mirror_grove_hall', 'name': 'Mirror Grove: Mirror Hall',
        'width': W, 'height': H, 'tile': T, 'indoor': True,
        'music': 'mirror_grove', 'music_fallback': 'sable_ink_cave',
        'ground': ART + 'mirror_grove_hall_ground.png', 'above': ART + 'mirror_grove_hall_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': ['.' * W for _ in range(H)],
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'mirror_grove_maze', 'spawn': 'from_hall', 'quiet': True}
                  for x in ENTRY_X] +
                 [{'x': x, 'y': 0, 'kind': 'step', 'to': 'mirror_grove_pool', 'spawn': 'entrance', 'quiet': True}
                  for x in GATE_X],
        'spawns': {'entrance': [ENTRY_X[0], H - 2, 'up'], 'from_pool': [GATE_X[0], 1, 'down']},
        'signs': SIGNS,
        'glow_spots': [spirit('mh_spirit_lantern', SPIRIT_AT, 'mh_spirit_lit', 'the Mirror Hall')],
        'overlays': overlays,
        'npcs': old.get('npcs') or [
            {'id': 'mh_glass_duo', 'sprite': 'kogane_kiku', 'x': 11, 'y': 9, 'facing': 'left', 'move': 'still',
             'event': 'route_battle', 'encounter': 'mh_glass_duo', 'level': 28, 'flag': 'mh_glass_duo_won',
             'background': 'deep_forest'}],
        'mirror': {'sum_x': SUM, 'glass': list(GLASS_X), 'plates': PLATES, 'sync': sync,
                   'start': [mx(ENTRY_X[0]), H - 2]},
    }
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def main():
    floor = floor_cells()
    img, above = paint(floor)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, 'mirror_grove_hall_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'mirror_grove_hall_above.png'), optimize=True)
    gate_pic().save(os.path.join(OUT, 'mirror_gate.png'), optimize=True)
    plate_glow().save(os.path.join(OUT, 'mirror_plate_lit.png'), optimize=True)
    write(floor)
    prev = img.copy()
    prev.alpha_composite(above)
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'mirror_grove_hall.png'))
    print('mirror hall: %d floor tiles, %d plates' % (len(floor), len(PLATES)))


if __name__ == '__main__':
    main()
