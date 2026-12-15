"""REPLACED: since Gemini pack 10 the three homes are drawn by tools/make_pagoda_and_kogane_rooms.py.
Don't run this any more: it would overwrite the painted rooms with the old hand-drawn ones. Kept for reference.

Kogane homes: a small tatami room in the Kogane style, the inside of three houses you can now enter.

Each home has the same room (plaster walls, dark beams, tatami mats, a wooden entry step by the door, an alcove
with a hanging scroll, a low table with cushions) plus one corner of its own:
  kogane_home_1  (House 1)  a cat asleep on a cushion by the window
  kogane_home_3  (House 3)  a kitchen corner with a clay stove and a steaming miso pot
  kogane_home_10 (House 10) a lantern maker's bench with paper lanterns drying on a line

Writes data/maps/kogane_home_<n>.json plus the ground/above pictures, and previews in tools/preview/.
The doors into them are set in tools/make_kogane_art.py (BUILDINGS).
Run: python tools/make_kogane_home.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image, ImageDraw

from pixelart import ellipse, hexc, hline, new, outline, rect, rng, shade, vline
import make_kogane_mart as km

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
RES = 'res://assets/overworld/route1_destinations/'
T = 32
W, H = 12, 10
ROOM = (1, 1, 10, 8)              # inclusive tile box of the room (walls included)
DOOR = [(5, 9), (6, 9)]

TATAMI, TATAMI_D, TATAMI_L = hexc('c8c07a'), hexc('a89e5a'), hexc('dcd498')
BORDER = hexc('3a4a3a')
ENTRY = hexc('8a5e3a')

TABLE = [(5, 5), (6, 5)]
CHEST = [(2, 3), (3, 3)]
ALCOVE_X = 7                      # the scroll alcove on the back wall (tiles 7-8)

HOMES = {
    'kogane_home_1': dict(house='house_1', name='Fumi\'s House', corner='cat',
                          npcs=[dict(id='kogane_home_fumi', sprite='lady', x=3, y=6, facing='right', move='look')]),
    'kogane_home_3': dict(house='house_3', name='Hoshi Family House', corner='kitchen',
                          npcs=[dict(id='kogane_home_hoshi', sprite='kogane_shopper', x=8, y=4, facing='left', move='still'),
                                dict(id='kogane_home_taro', sprite='kid', x=3, y=6, facing='right', move='look')]),
    'kogane_home_10': dict(house='house_10', name='Tomo\'s Workshop', corner='lanterns',
                           npcs=[dict(id='kogane_home_tomo', sprite='grandpa', x=8, y=5, facing='left', move='still')]),
}
CORNER_CELLS = {'cat': [(9, 5)], 'kitchen': [(9, 3), (9, 4)], 'lanterns': [(9, 4), (9, 5)]}


def tatami(d):
    """Mats laid in pairs, each with a dark cloth border, inside the room (below the back wall)."""
    x0, y0 = (ROOM[0] + 1) * T, (ROOM[1] + 2) * T
    x1, y1 = ROOM[2] * T, ROOM[3] * T          # the last row is the wooden entry
    rect(d, x0, y0, x1 - x0, y1 - y0, TATAMI)
    for row, y in enumerate(range(y0, y1, T)):
        off = 0 if row % 2 else T
        xs = [x0] + list(range(x0 + off, x1, 2 * T))[1 if off == 0 else 0:] + [x1]
        for xa, xb in zip(xs, xs[1:]):
            if xb - xa < 4:
                continue
            rect(d, xa, y, xb - xa, 3, BORDER)
            rect(d, xa, y, 3, T, BORDER)
            for yy in range(y + 5, y + T - 1, 3):
                hline(d, xa + 5, yy, xb - xa - 8, TATAMI_D if (yy // 3) % 2 else TATAMI_L)
    # the wooden entry step (genkan) across the bottom row, a little lower than the mats
    rect(d, x0, y1, x1 - x0, T, ENTRY)
    hline(d, x0, y1, x1 - x0, shade(ENTRY, 1.3))
    hline(d, x0, y1 + 1, x1 - x0, shade(ENTRY, 0.7))
    for x in range(x0, x1, 40):
        vline(d, x, y1 + 2, T - 2, shade(ENTRY, 0.8))
    # shoes left by the door
    for k, c in enumerate([hexc('3a3a48'), hexc('8a4a3a')]):
        ellipse(d, DOOR[0][0] * T + 10 + k * 14, y1 + 12, 10, 6, c)


def alcove(d):
    """A shallow alcove in the back wall with a hanging scroll and a small flower vase."""
    x = ALCOVE_X * T + 4
    y = ROOM[1] * T + 18
    rect(d, x, y, 2 * T - 8, 2 * T - 4, shade(km.PLASTER, 0.9))
    rect(d, x, y + 2 * T - 10, 2 * T - 8, 6, km.BEAM)
    rect(d, x + 18, y + 4, 20, 34, hexc('f4ecd8'))
    rect(d, x + 16, y + 3, 24, 3, km.BEAM_D)
    rect(d, x + 16, y + 37, 24, 3, km.BEAM_D)
    for k in range(4):                      # a few brush strokes (a mountain and a moon)
        hline(d, x + 22 + k, y + 26 - k * 3, 12 - k * 2, hexc('3a3a48'))
    ellipse(d, x + 30, y + 10, 5, 5, hexc('d84a3a'))
    ellipse(d, x + 6, y + 2 * T - 24, 8, 12, hexc('5a7a9a'))
    for k in range(3):
        ellipse(d, x + 4 + k * 3, y + 2 * T - 30 - k * 2, 4, 4, [hexc('f6b4c8'), hexc('f0f0f8'), hexc('e8c040')][k])


def chest(img):
    """A tansu chest of drawers against the wall, seen from the front."""
    s = new(2 * T, T + 20)
    d = ImageDraw.Draw(s)
    rect(d, 1, 2, 2 * T - 2, T + 16, km.BEAM_D)
    rect(d, 3, 4, 2 * T - 6, T + 12, km.BEAM)
    for row in range(3):
        by = 6 + row * 14
        rect(d, 5, by, 2 * T - 10, 11, km.BEAM_L)
        for cx in (2 * T // 2 - 14, 2 * T // 2 + 10):
            rect(d, cx, by + 4, 5, 3, hexc('2a2a32'))
    s = outline(s)
    img.alpha_composite(s, (CHEST[0][0] * T, CHEST[0][1] * T - 20 + 2))
    return s


def low_table(d):
    """A low round-cornered table with tea cups, and flat cushions around it."""
    x, y = TABLE[0][0] * T, TABLE[0][1] * T
    for cx, cy in [(x + 20, y - 20), (x + 20, y + T + 4), (x - 22, y + 6), (x + 2 * T + 6, y + 6)]:
        rect(d, cx, cy, 22, 16, hexc('b84a5a'))
        rect(d, cx + 2, cy + 2, 18, 12, hexc('d86a7a'))
    rect(d, x + 2, y + 4, 2 * T - 4, T - 6, km.BEAM_D)
    rect(d, x + 4, y + 2, 2 * T - 8, T - 10, km.BEAM_L)
    hline(d, x + 6, y + 3, 2 * T - 12, hexc('d8a070'))
    for cx in (x + 16, x + 36):
        ellipse(d, cx, y + 8, 8, 7, hexc('f0f0e8'))
        ellipse(d, cx + 2, y + 10, 4, 3, hexc('7a9a4a'))
    ellipse(d, x + 24, y + 4, 10, 10, hexc('5a6a7a'))


def cat_corner(img, d):
    x, y = CORNER_CELLS['cat'][0][0] * T, CORNER_CELLS['cat'][0][1] * T
    rect(d, x + 2, y + 6, T - 4, 22, hexc('3a6aa8'))
    rect(d, x + 4, y + 8, T - 8, 18, hexc('5a8ac8'))
    s = new(T, T)
    sd = ImageDraw.Draw(s)
    ellipse(sd, 5, 10, 22, 14, hexc('e8a050'))         # a curled-up orange cat
    ellipse(sd, 7, 12, 18, 9, hexc('f8c070'))
    ellipse(sd, 18, 8, 10, 9, hexc('e8a050'))
    sd.polygon([(19, 9), (20, 5), (22, 9)], fill=hexc('e8a050'))
    sd.polygon([(24, 9), (26, 5), (27, 9)], fill=hexc('e8a050'))
    hline(sd, 20, 12, 3, hexc('5a3a2a'))
    hline(sd, 24, 12, 3, hexc('5a3a2a'))
    for k in range(3):
        vline(sd, 10 + k * 4, 12, 4, hexc('c87a30'))
    img.alpha_composite(outline(s), (x, y + 2))
    # Z z z
    for k, (zx, zy) in enumerate([(x + 22, y - 2), (x + 27, y - 8)]):
        hline(d, zx, zy, 4 - k, hexc('f8f8ff'))
        hline(d, zx, zy + 4 - k, 4 - k, hexc('f8f8ff'))
        d.point((zx + 2 - k, zy + 2 - k // 2), fill=hexc('f8f8ff'))


def kitchen_corner(img, d):
    x, y = CORNER_CELLS['kitchen'][0][0] * T, CORNER_CELLS['kitchen'][0][1] * T
    s = new(T, 2 * T + 18)
    sd = ImageDraw.Draw(s)
    rect(sd, 1, 20, T - 2, 2 * T - 4, hexc('a8784e'))             # clay stove
    rect(sd, 3, 22, T - 6, 2 * T - 8, hexc('c89a68'))
    ellipse(sd, 9, 2 * T + 2, 14, 10, hexc('2a1a1a'))              # fire mouth
    ellipse(sd, 12, 2 * T + 4, 8, 5, hexc('f08030'))
    ellipse(sd, 3, 14, T - 6, 16, hexc('3a3a48'))                  # the pot
    ellipse(sd, 5, 14, T - 10, 8, hexc('8a6a3a'))
    for k in range(3):                                            # steam
        ellipse(sd, 8 + k * 6, 2 + (k % 2) * 4, 6, 8, (248, 248, 255, 170))
    img.alpha_composite(outline(s), (x, y - 18))
    # a shelf of bowls on the wall above
    sx = 5 * T                                                     # between the round window and the alcove
    rect(d, sx, ROOM[1] * T + 34, 2 * T - 8, 4, km.BEAM)
    for k in range(4):
        ellipse(d, sx + 3 + k * 13, ROOM[1] * T + 26, 11, 8, [hexc('f0f0e8'), hexc('3a6aa8')][k % 2])
    return s


def lantern_corner(img, d):
    x, y = CORNER_CELLS['lanterns'][0][0] * T, CORNER_CELLS['lanterns'][0][1] * T
    s = new(T, 2 * T + 8)
    sd = ImageDraw.Draw(s)
    rect(sd, 1, 14, T - 2, 2 * T - 8, km.BEAM_D)                  # work bench
    rect(sd, 3, 12, T - 6, 10, km.BEAM_L)
    for k in range(3):                                            # bamboo strips and paper
        hline(sd, 5, 30 + k * 6, T - 10, hexc('c8b47a'))
    rect(sd, 6, 2, 12, 12, hexc('f4ecd8'))                         # a lantern being glued
    for k in range(3):
        hline(sd, 6, 4 + k * 4, 12, hexc('c8b47a'))
    img.alpha_composite(outline(s), (x, y - 8))
    # finished lanterns drying on a line across the back wall
    ly = ROOM[1] * T + 30
    hline(d, 4 * T + 18, ly, 2 * T + 14, hexc('5a4a3a'))       # between the round window and the alcove
    for k, c in enumerate([hexc('d84a3a'), hexc('e8c040'), hexc('f4ecd8')]):
        lx = 4 * T + 22 + k * 28
        vline(d, lx + 6, ly, 4, hexc('5a4a3a'))
        ellipse(d, lx, ly + 4, 13, 16, c)
        rect(d, lx + 2, ly + 4, 9, 2, km.BEAM_D)
        rect(d, lx + 2, ly + 18, 9, 2, km.BEAM_D)
    return s


def build(corner):
    ground = Image.new('RGBA', (W * T, H * T), tuple(km.DARK[:3]) + (255,))
    d = ImageDraw.Draw(ground)
    km_room = km.ROOM, km.DOOR, km.T
    km.ROOM, km.DOOR = ROOM, DOOR              # reuse the mart's walls on this smaller room
    try:
        km.walls(d)
    finally:
        km.ROOM, km.DOOR, _ = km_room
    tatami(d)
    alcove(d)
    # a round paper window on the back wall, left
    ellipse(d, 3 * T + 12, ROOM[1] * T + 22, 34, 34, km.BEAM_D)
    ellipse(d, 3 * T + 15, ROOM[1] * T + 25, 28, 28, hexc('f8f0d8'))
    for k in (-7, 0, 7):
        vline(d, 3 * T + 29 + k, ROOM[1] * T + 26, 26, hexc('c8b48a'))
        hline(d, 3 * T + 16, ROOM[1] * T + 39 + k, 26, hexc('c8b48a'))
    low_table(d)
    above = new(W * T, H * T)
    c = chest(ground)
    above.alpha_composite(c.crop((0, 0, c.width, 20)), (CHEST[0][0] * T, CHEST[0][1] * T - 18))
    if corner == 'cat':
        cat_corner(ground, d)
    elif corner == 'kitchen':
        s = kitchen_corner(ground, d)
        above.alpha_composite(s.crop((0, 0, s.width, 18)), (CORNER_CELLS['kitchen'][0][0] * T, CORNER_CELLS['kitchen'][0][1] * T - 18))
    else:
        lantern_corner(ground, d)
    return ground, above


def write_map(mid, home):
    blocked = []
    for y in range(H):
        row = ''
        for x in range(W):
            inside = ROOM[0] + 1 <= x <= ROOM[2] - 1 and ROOM[1] + 2 <= y <= ROOM[3]
            row += '.' if inside or (x, y) in DOOR else '#'
        blocked.append(row)
    solid = set(TABLE) | set(CHEST) | set(CORNER_CELLS[home['corner']])
    for (x, y) in solid:
        blocked[y] = blocked[y][:x] + '#' + blocked[y][x + 1:]
    m = {
        'id': mid,
        'name': home['name'],
        'width': W, 'height': H, 'tile': T,
        'indoor': True,
        'music': 'kogane_crossing',
        'ground': RES + mid + '_ground.png',
        'above': RES + mid + '_above.png',
        'blocked': blocked,
        'terrain': ['.' * W for _ in range(H)],
        'warps': [dict(x=x, y=y, kind='step', to='kogane_crossing', spawn='from_' + home['house']) for (x, y) in DOOR],
        'spawns': {'entrance': [5, 8, 'up']},
        'signs': [
            {'id': 'kogane_home_scroll', 'cells': [[ALCOVE_X, 2], [ALCOVE_X + 1, 2]]},
            {'id': 'kogane_home_chest', 'cells': [list(c) for c in CHEST]},
            {'id': 'kogane_home_' + home['corner'], 'cells': [list(c) for c in CORNER_CELLS[home['corner']]]},
        ],
        'npcs': [dict(n) for n in home['npcs']],
        'counters': [],
    }
    with open(os.path.join(ROOT, 'data', 'maps', mid + '.json'), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(m, f, indent=1, ensure_ascii=False)
        f.write('\n')
    return m


def main():
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    for mid, home in HOMES.items():
        ground, above = build(home['corner'])
        ground.save(os.path.join(OUT, mid + '_ground.png'), optimize=True)
        above.save(os.path.join(OUT, mid + '_above.png'), optimize=True)
        write_map(mid, home)
        prev = ground.copy()
        prev.alpha_composite(above)
        prev.save(os.path.join(ROOT, 'tools', 'preview', mid + '.png'))
        print(mid, 'written')


if __name__ == '__main__':
    if '--old' not in sys.argv:
        sys.exit('Replaced by tools/make_pagoda_and_kogane_rooms.py (Gemini pack 10). Pass --old to draw the old rooms anyway.')
    main()
