"""Kogane Mart interior: a wooden shop in the Kogane style (plaster walls, dark beams, plank floor),
with a long counter, two goods shelves, a cold-stone cabinet and a basket of Stones by the door.

Writes data/maps/kogane_mart.json plus the ground/above pictures, and a preview in tools/preview/.
Run: python tools/make_kogane_mart.py
"""
import json
import room_decor
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image, ImageDraw

from pixelart import hexc, shade, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
MAP = os.path.join(ROOT, 'data', 'maps', 'kogane_mart.json')
RES = 'res://assets/overworld/route1_destinations/'
T = 32
W, H = 14, 11
ROOM = (1, 1, 12, 9)              # inclusive tile box of the room (walls included)
DOOR = [(6, 10), (7, 10)]

PLASTER, PLASTER_D = hexc('f2e2c4'), hexc('d8c4a0')
BEAM, BEAM_D, BEAM_L = hexc('6a4630'), hexc('4a2e1e'), hexc('8a5e40')
FLOOR, FLOOR_D, FLOOR_L = hexc('a8784e'), hexc('8a5e3a'), hexc('bf8e60')
DARK = hexc('16121a')

COUNTER = [(2, 4), (3, 4), (4, 4), (4, 5)]
CLERK = (3, 3)
SHELVES = [(7, 4), (10, 4)]       # 2 wide x 2 tall free-standing shelves
CABINET = [(2, 7), (2, 8)]
BASKET = (11, 8)
PLANTS = [(5, 9), (8, 9)]
# extra pieces: (name, centre x in cells, bottom row, solid cells)
DECOR = [('crate_oranges', 10.5, 8), ('crate_apples', 9.2, 9), ('flour_sacks', 3.4, 9), ('umbrella_stand', 11.5, 9)]
DECOR_SOLID = [(10, 8), (9, 9), (2, 9), (3, 9), (11, 9)]


def floor(d):
    x0, y0 = (ROOM[0] + 1) * T, (ROOM[1] + 2) * T
    x1, y1 = ROOM[2] * T, (ROOM[3] + 1) * T
    rect(d, x0, y0, x1 - x0, y1 - y0, FLOOR)
    for y in range(y0, y1, 16):
        hline(d, x0, y, x1 - x0, FLOOR_D)
        hline(d, x0, y + 1, x1 - x0, FLOOR_L)
        off = 0 if (y // 16) % 2 else 40
        for x in range(x0 + off, x1, 80):
            vline(d, x, y + 1, 15, FLOOR_D)
        r = rng('kmf', y)
        for _ in range(6):
            d.point((r.randint(x0, x1 - 1), y + r.randint(4, 12)), fill=shade(FLOOR, 0.9))


def walls(d):
    x0, y0 = ROOM[0] * T, ROOM[1] * T
    x1, y1 = (ROOM[2] + 1) * T, (ROOM[3] + 1) * T
    # outer frame
    rect(d, x0 + 8, y0 + 8, x1 - x0 - 16, 10, BEAM)
    rect(d, x0 + 8, y0 + 8, 10, y1 - y0 - 8, BEAM)
    rect(d, x1 - 18, y0 + 8, 10, y1 - y0 - 8, BEAM)
    rect(d, x0 + 8, y1 - 10, x1 - x0 - 16, 10, BEAM)
    hline(d, x0 + 8, y0 + 8, x1 - x0 - 16, BEAM_L)
    # back wall: plaster panels between posts, a wooden wainscot below
    wx0, wx1 = x0 + 18, x1 - 18
    rect(d, wx0, y0 + 18, wx1 - wx0, 2 * T - 10, PLASTER)
    rect(d, wx0, y0 + 18 + 30, wx1 - wx0, 4, BEAM)
    rect(d, wx0, y0 + 2 * T + 2, wx1 - wx0, 22, BEAM_L)
    for x in range(wx0, wx1, 8):
        vline(d, x, y0 + 2 * T + 2, 22, BEAM)
    hline(d, wx0, y0 + 2 * T + 24, wx1 - wx0, BEAM_D)
    for x in range(wx0, wx1 + 1, 64):
        rect(d, min(x, wx1 - 6), y0 + 18, 6, 2 * T + 8, BEAM)
    # side walls (thin strips, seen from above)
    rect(d, x0 + 18, y0 + 2 * T + 26, 14, y1 - y0 - 2 * T - 36, PLASTER_D)
    rect(d, x1 - 32, y0 + 2 * T + 26, 14, y1 - y0 - 2 * T - 36, PLASTER_D)
    # the doorway gap and a stone step outside
    for (dx, dy) in DOOR:
        rect(d, dx * T, y1 - 10, T, 10, FLOOR_D)
    rect(d, DOOR[0][0] * T + 4, y1, 2 * T - 8, 16, hexc('9a948a'))
    hline(d, DOOR[0][0] * T + 4, y1, 2 * T - 8, hexc('c8c2b4'))


def wall_shelf(d, x, y, w):
    """Shelf boards on the back wall holding jars, packets and scrolls."""
    for row in range(2):
        by = y + 10 + row * 22
        rect(d, x, by + 14, w, 4, BEAM)
        hline(d, x, by + 14, w, BEAM_L)
        r = rng('wshelf', x, row)
        cx = x + 3
        while cx < x + w - 8:
            k = r.random()
            if k < 0.35:      # stone jar
                c = r.choice([hexc('5a7a9a'), hexc('8a5a3a'), hexc('5a8a5a')])
                ellipse(d, cx, by + 2, 9, 12, shade(c, 0.75))
                ellipse(d, cx + 1, by + 2, 7, 10, c)
                rect(d, cx + 3, by, 3, 3, shade(c, 0.6))
                cx += 11
            elif k < 0.7:     # paper packets
                c = r.choice([hexc('d84a3a'), hexc('e8c040'), hexc('3a7ab8'), hexc('f0e8d8')])
                rect(d, cx, by + 4, 7, 10, c)
                hline(d, cx, by + 4, 7, shade(c, 1.2))
                rect(d, cx + 2, by + 7, 3, 3, shade(c, 0.7))
                cx += 9
            else:             # rolled scrolls
                for k2 in range(3):
                    ellipse(d, cx, by + 10 - k2 * 4, 10, 5, hexc('e8dcc0'))
                    d.point((cx + 1, by + 12 - k2 * 4), fill=hexc('b84a3a'))
                cx += 12


def stand_shelf(img, x, y):
    """A free-standing two-tile shelf seen from the front, with goods on three boards."""
    s = new(2 * T, 2 * T + 18)
    d = ImageDraw.Draw(s)
    rect(d, 2, 4, 2 * T - 4, 2 * T + 12, BEAM_D)
    rect(d, 4, 6, 2 * T - 8, 2 * T + 8, BEAM)
    for row in range(3):
        by = 8 + row * 24
        rect(d, 6, by, 2 * T - 12, 18, shade(BEAM, 0.7))
        rect(d, 4, by + 18, 2 * T - 8, 4, BEAM_L)
        r = rng('sshelf', x, y, row)
        cx = 8
        while cx < 2 * T - 14:
            c = r.choice([hexc('d84a3a'), hexc('e8c040'), hexc('3a7ab8'), hexc('5a9a4a'), hexc('f0e8d8'), hexc('9a5ab8')])
            if r.random() < 0.5:
                rect(d, cx, by + 6, 7, 12, c)
                hline(d, cx, by + 6, 7, shade(c, 1.25))
                rect(d, cx + 1, by + 10, 5, 3, hexc('f8f0e0'))
                cx += 9
            else:
                ellipse(d, cx, by + 7, 9, 11, shade(c, 0.75))
                ellipse(d, cx + 1, by + 7, 7, 9, c)
                d.point((cx + 3, by + 9), fill=hexc('ffffff'))
                cx += 10
    rect(d, 0, 2 * T + 14, 2 * T, 4, (0, 0, 0, 0))
    s = outline(s)
    img.alpha_composite(s, (x * T, y * T - 18 + 2))
    return s


def counter(d):
    # an L-shaped wooden counter with a cash box, a bell and a little noren sign
    x0, y0 = COUNTER[0][0] * T, COUNTER[0][1] * T
    rect(d, x0, y0 + 2, 3 * T, T - 2, BEAM_D)
    rect(d, x0, y0, 3 * T, 12, BEAM_L)
    hline(d, x0, y0, 3 * T, hexc('d8a070'))
    rect(d, x0 + 2 * T, y0, T, 2 * T, BEAM_D)
    rect(d, x0 + 2 * T, y0, T, 2 * T - 20, BEAM_L)
    vline(d, x0 + 2 * T, y0, 2 * T, hexc('d8a070'))
    for x in range(x0 + 6, x0 + 2 * T, 12):
        vline(d, x, y0 + 14, T - 16, BEAM)
    # cash box and bell
    rect(d, x0 + 10, y0 - 4, 18, 10, hexc('3a3a48'))
    rect(d, x0 + 12, y0 - 2, 14, 3, hexc('e8c040'))
    ellipse(d, x0 + 2 * T + 10, y0 + 4, 10, 8, hexc('e8c040'))
    d.point((x0 + 2 * T + 14, y0 + 3), fill=hexc('fff4c0'))
    # a stack of wrapping cloths
    for k, c in enumerate([hexc('d84a3a'), hexc('3a7ab8'), hexc('e8c040')]):
        rect(d, x0 + 40, y0 + 6 - k * 3, 16, 4, c)


def cabinet(img):
    """A cool stone cabinet with glass doors holding bottles of tonic."""
    x, y = CABINET[0][0] * T, CABINET[0][1] * T
    s = new(T, 2 * T + 14)
    d = ImageDraw.Draw(s)
    rect(d, 1, 0, T - 2, 2 * T + 14, hexc('7a7a86'))
    rect(d, 3, 4, T - 6, 2 * T + 4, hexc('9ac8d8'))
    for row in range(3):
        by = 8 + row * 18
        hline(d, 3, by + 13, T - 6, hexc('5a6a72'))
        for k in range(3):
            c = [hexc('4aa86a'), hexc('d84a7a'), hexc('4a7ad8')][(row + k) % 3]
            rect(d, 6 + k * 8, by + 3, 5, 10, c)
            rect(d, 7 + k * 8, by + 1, 3, 3, hexc('e8e8f0'))
    vline(d, T // 2, 4, 2 * T + 4, hexc('5a6a72'))
    hline(d, 4, 6, T - 10, hexc('e0f4fa'))
    s = outline(s)
    img.alpha_composite(s, (x, y - 14))
    return s


def basket(d):
    x, y = BASKET[0] * T, BASKET[1] * T
    ellipse(d, x + 2, y + 10, T - 4, 20, hexc('8a6a3a'))
    ellipse(d, x + 4, y + 8, T - 8, 14, hexc('b8945a'))
    for k in range(5):
        r = rng('stone', k)
        cx, cy = x + 7 + k * 4, y + 9 + r.randint(0, 5)
        c = [hexc('d84a4a'), hexc('4a8ad8'), hexc('e8c040'), hexc('5ab85a'), hexc('a85ad8')][k]
        ellipse(d, cx, cy, 7, 7, shade(c, 0.7))
        ellipse(d, cx + 1, cy, 5, 5, c)
        d.point((cx + 2, cy + 1), fill=hexc('ffffff'))
    for xx in range(x + 4, x + T - 4, 4):
        d.point((xx, y + 24), fill=hexc('6a4a2a'))


def plant(img, c):
    x, y = c[0] * T, c[1] * T
    s = new(T, T + 12)
    d = ImageDraw.Draw(s)
    rect(d, 9, T - 2, 14, 12, hexc('5a5a6a'))
    hline(d, 9, T - 2, 14, hexc('8a8a9a'))
    for k in range(7):
        r = rng('kmplant', c, k)
        lx = 6 + r.randint(0, 16)
        ellipse(d, lx, 6 + r.randint(0, 18), 9, 12, hexc('3a7a3a'))
        ellipse(d, lx + 1, 6 + r.randint(0, 16), 6, 8, hexc('5aa84a'))
    s = outline(s)
    img.alpha_composite(s, (x, y - 12))
    return s


def lantern(d, x, y):
    vline(d, x + 7, y - 6, 6, BEAM_D)
    ellipse(d, x, y, 15, 18, hexc('d84a3a'))
    rect(d, x + 2, y + 2, 11, 2, hexc('f0a070'))
    rect(d, x + 3, y, 9, 2, BEAM_D)
    rect(d, x + 3, y + 16, 9, 2, BEAM_D)


def noren(d):
    """A blue half-curtain over the doorway with a white Stone crest, seen from inside."""
    x0 = DOOR[0][0] * T
    y0 = (ROOM[3] + 1) * T - 22
    for k in range(4):
        rect(d, x0 + k * 16 + 1, y0, 14, 12, hexc('2c4a8a'))
        hline(d, x0 + k * 16 + 1, y0, 14, hexc('4a6aaa'))
    ellipse(d, x0 + 26, y0 + 2, 12, 8, hexc('f0f0f8'))


def build():
    ground = Image.new('RGBA', (W * T, H * T), DARK + (255,) if len(DARK) == 3 else DARK)
    d = ImageDraw.Draw(ground)
    floor(d)
    walls(d)
    wall_shelf(d, 6 * T, 1 * T + 18, 6 * T + 12)
    wall_shelf(d, 2 * T + 4, 1 * T + 18, 2 * T)
    # a hanging scroll with the Mart's stone crest between the shelves
    rect(d, 4 * T + 22, T + 22, 26, 36, hexc('f0e8d8'))
    rect(d, 4 * T + 20, T + 20, 30, 3, BEAM_D)
    rect(d, 4 * T + 20, T + 58, 30, 3, BEAM_D)
    ellipse(d, 4 * T + 28, T + 32, 14, 14, hexc('2c4a8a'))
    ellipse(d, 4 * T + 32, T + 36, 6, 6, hexc('f0f0f8'))
    lantern(d, 2 * T + 6, 2 * T + 26)
    lantern(d, 11 * T + 10, 2 * T + 26)
    # a reed mat inside the door
    rect(d, DOOR[0][0] * T + 8, 9 * T + 2, 2 * T - 16, 20, hexc('c8b47a'))
    for x in range(DOOR[0][0] * T + 10, DOOR[0][0] * T + 2 * T - 8, 4):
        vline(d, x, 9 * T + 3, 18, hexc('a8945a'))
    counter(d)
    basket(d)
    noren(d)
    above = new(W * T, H * T)
    for (sx, sy) in SHELVES:
        s = stand_shelf(ground, sx, sy)
        above.alpha_composite(s.crop((0, 0, s.width, 18)), (sx * T, sy * T - 16))
    c = cabinet(ground)
    above.alpha_composite(c.crop((0, 0, c.width, 14)), (CABINET[0][0] * T, CABINET[0][1] * T - 14))
    for p in PLANTS:
        plant(ground, p)
    # a woven runner up the aisle and a few more things to buy (tools/room_decor.py)
    import make_haven_rooms as hr
    hr.runner(ground, 6, 6, 7, 8, room_decor.NAVY)
    room_decor.dress(ground, above, DECOR)
    return ground, above


def write_map():
    blocked = []
    for y in range(H):
        row = ''
        for x in range(W):
            inside = ROOM[0] + 1 <= x <= ROOM[2] - 1 and ROOM[1] + 2 <= y <= ROOM[3]
            row += '.' if inside or (x, y) in DOOR else '#'
        blocked.append(row)
    solid = set(COUNTER) | set(CABINET) | {BASKET} | set(PLANTS)
    for (sx, sy) in SHELVES:
        solid |= {(sx, sy), (sx + 1, sy), (sx, sy + 1), (sx + 1, sy + 1)}
    for (x, y) in solid:
        blocked[y] = blocked[y][:x] + '#' + blocked[y][x + 1:]
    # the clerk stands behind the counter
    shelf_cells = [[x, y] for (sx, sy) in SHELVES for (x, y) in [(sx, sy), (sx + 1, sy), (sx, sy + 1), (sx + 1, sy + 1)]]
    m = {
        'id': 'kogane_mart',
        'name': 'Kogane Mart',
        'width': W, 'height': H, 'tile': T,
        'indoor': True,
        'music': 'kogane_crossing',
        'ground': RES + 'kogane_mart_ground.png',
        'above': RES + 'kogane_mart_above.png',
        'blocked': blocked,
        'terrain': ['.' * W for _ in range(H)],
        'warps': [dict(x=x, y=y, kind='step', to='kogane_crossing', spawn='from_mart') for (x, y) in DOOR],
        'spawns': {'entrance': [6, 9, 'up']},
        'signs': [
            {'id': 'kogane_mart_shelf', 'cells': shelf_cells},
            {'id': 'kogane_mart_tonics', 'cells': [list(c) for c in CABINET]},
            {'id': 'kogane_mart_basket', 'cells': [list(BASKET)]},
        ],
        'npcs': [
            {'id': 'kogane_mart_clerk', 'sprite': 'clerk', 'x': CLERK[0], 'y': CLERK[1], 'facing': 'down',
             'move': 'still', 'event': 'shop', 'shop': 'kogane'},
            {'id': 'kogane_mart_shopper', 'sprite': 'lady', 'x': 9, 'y': 7, 'facing': 'up', 'move': 'look'},
        ],
        'counters': [list(c) for c in COUNTER],
    }
    with open(MAP, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(m, f, indent=1)
    return m


def main():
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    ground, above = build()
    ground.save(os.path.join(OUT, 'kogane_mart_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'kogane_mart_above.png'), optimize=True)
    write_map()
    room_decor.block_cells(MAP, DECOR_SOLID, old.get('npcs'))
    prev = ground.copy()
    prev.alpha_composite(above)
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'kogane_mart.png'))
    print('kogane_mart written')


if __name__ == '__main__':
    main()
