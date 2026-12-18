"""Small furniture and decor for the code-drawn rooms (original pixel art, drawn by code, no outside material).

The Chapter 2 and 3 kits have the big pieces (counters, ovens, beds, shelves). These are the small things that make a
room look lived in: chairs and stools, lamps, baskets, sacks, plants, chests, pictures and shelves on the walls.
Every piece is drawn in the same style as the kits: a dark ink outline, flat colour ramps lit from the top left,
seen from slightly above.

    import room_decor
    pic = room_decor.prop('chair_down')      # a PIL RGBA picture, or None if the name isn't a decor piece

Used by tools/make_haven_rooms.py (and through it tools/make_clockspire_rooms.py), tools/make_kogane_mart.py and
tools/make_kogane_gatehouse.py.
"""
from PIL import Image, ImageDraw

import chapter2_kit as k
from pixelart import hexc, new, rect, hline, vline, rng

INK = k.INK
WOOD = k.TIMBER
OAK = k.PLANK
RED = k.ramp('4a161a', '7a2428', 'a83a3a', 'd05a50', 'ec8a7a')
GREEN = k.LEAF
CREAM = k.ramp('8a7a5a', 'b8a67e', 'dccca2', 'f0e4c4', 'fff8e4')
NAVY = k.ramp('161c36', '24305a', '384a86', '5670b0', '86a0d4')
PLUM = k.ramp('2c1830', '4a2850', '6a3c74', '8e5a98', 'b88cc0')
OCHRE = k.ramp('4a3210', '7a5418', 'a8782c', 'd0a048', 'ecca7c')
SACK = k.ramp('5a4a32', '86704c', 'b09a6e', 'd4c094', 'ece0bc')
TERRA = k.ramp('4a2014', '7a3620', 'a8522e', 'cc7444', 'e8a070')


def _img(w, h):
    im = new(w, h)
    return im, ImageDraw.Draw(im)


def _box(d, x, y, w, h, pal):
    k.bevel(d, x, y, w, h, pal)


# ------------------------------------------------------------------ seats and tables

def chair_down():
    """A wooden chair seen from the front (its back towards the wall)."""
    im, d = _img(24, 36)
    _box(d, 3, 0, 18, 18, WOOD)                    # back rest
    for x in (7, 11, 15):
        vline(d, x, 4, 11, WOOD[1])
    _box(d, 1, 16, 22, 8, OAK)                     # seat
    for x in (2, 19):
        _box(d, x, 23, 3, 13, WOOD)
    return im


def chair_up():
    """A chair facing the wall: its back is towards you, low."""
    im, d = _img(24, 30)
    for x in (2, 19):
        _box(d, x, 18, 3, 12, WOOD)
    _box(d, 1, 12, 22, 7, OAK)
    _box(d, 3, 0, 18, 14, WOOD)
    hline(d, 5, 4, 14, WOOD[3])
    return im


def stool():
    im, d = _img(22, 26)
    d.ellipse([1, 0, 20, 9], fill=INK)
    d.ellipse([2, 1, 19, 8], fill=OAK[3])
    d.ellipse([4, 2, 15, 6], fill=OAK[4])
    for x in (3, 10, 17):
        _box(d, x, 7, 3, 19, WOOD)
    hline(d, 4, 18, 14, WOOD[1])
    return im


def side_table_lamp():
    """A little round table with a lamp, shade lit."""
    im, d = _img(30, 50)
    _box(d, 4, 30, 22, 6, OAK)
    _box(d, 13, 35, 4, 15, WOOD)
    _box(d, 7, 46, 16, 4, WOOD)
    _box(d, 13, 18, 4, 13, k.BRASS)
    d.polygon([(6, 18), (24, 18), (20, 3), (10, 3)], fill=INK)
    d.polygon([(8, 17), (22, 17), (19, 5), (11, 5)], fill=CREAM[3])
    vline(d, 11, 6, 10, CREAM[4])
    hline(d, 8, 16, 14, CREAM[1])
    return im


def nightstand():
    im, d = _img(28, 38)
    _box(d, 1, 12, 26, 26, WOOD)
    hline(d, 2, 24, 24, WOOD[0])
    for y in (18, 30):
        rect(d, 12, y, 4, 2, k.BRASS[3])
    _box(d, 4, 6, 9, 7, RED)                        # a book
    _box(d, 17, 2, 5, 11, CREAM)                    # a candle
    rect(d, 19, 0, 1, 2, k.LAMP[2])
    return im


def bench_long(w=80):
    im, d = _img(w, 26)
    _box(d, 0, 6, w, 8, OAK)
    for x in (4, w - 10):
        _box(d, x, 13, 6, 13, WOOD)
    hline(d, 2, 8, w - 4, OAK[4])
    return im


def dining_table(w=88):
    """A long table with a runner, plates and a jug."""
    im, d = _img(w, 44)
    _box(d, 0, 4, w, 24, OAK)
    rect(d, w // 2 - 10, 5, 20, 22, CREAM[3])        # runner
    vline(d, w // 2 - 10, 5, 22, CREAM[1])
    for px in (10, w - 22):
        d.ellipse([px, 9, px + 12, 17], fill=INK)
        d.ellipse([px + 1, 10, px + 11, 16], fill=k.CLOTH_W[3])
    _box(d, w // 2 - 4, 0, 8, 12, TERRA)            # jug
    _box(d, 0, 27, w, 6, WOOD)
    for x in (3, w - 9):
        _box(d, x, 32, 6, 12, WOOD)
    return im


# ------------------------------------------------------------------ storage

def trunk():
    im, d = _img(40, 30)
    _box(d, 0, 8, 40, 22, WOOD)
    d.rectangle([0, 2, 39, 12], fill=INK)
    d.rectangle([1, 3, 38, 11], fill=WOOD[3])
    hline(d, 1, 3, 38, WOOD[4])
    for x in (6, 31):
        rect(d, x, 3, 3, 26, k.IRON[2])
    _box(d, 17, 10, 6, 7, k.BRASS)
    return im


def suitcases():
    im, d = _img(34, 36)
    _box(d, 0, 18, 34, 18, RED)
    _box(d, 4, 4, 26, 15, NAVY)
    for (x, y) in ((14, 0), (14, 15)):
        d.rectangle([x, y, x + 6, y + 4], outline=INK)
    hline(d, 1, 26, 32, RED[1])
    rect(d, 6, 22, 5, 3, CREAM[3])                  # a luggage tag
    return im


def tool_chest():
    im, d = _img(40, 44)
    _box(d, 0, 0, 40, 44, RED)
    for y in range(6, 40, 9):
        hline(d, 2, y, 36, RED[1])
        rect(d, 16, y + 3, 8, 2, k.IRON[3])
    _box(d, 4, -2 + 2, 14, 4, k.IRON)
    return im


def parts_bins():
    """Little drawers full of springs and cogs."""
    im, d = _img(48, 44)
    _box(d, 0, 0, 48, 44, WOOD)
    r = rng('bins')
    for row in range(4):
        for col in range(4):
            x, y = 3 + col * 11, 3 + row * 10
            _box(d, x, y, 10, 9, OAK)
            rect(d, x + 3, y + 3, 4, 2, [k.BRASS[3], k.IRON[3], RED[3]][r.randrange(3)])
    return im


def crate_open(kind='apples'):
    im, d = _img(36, 30)
    fill = {'apples': RED, 'pears': GREEN, 'parts': k.IRON, 'oranges': OCHRE}[kind]
    r = rng('crate', kind)
    for i in range(10):
        x, y = 3 + r.randrange(26), 2 + r.randrange(8)
        d.ellipse([x, y, x + 7, y + 7], fill=INK)
        d.ellipse([x + 1, y + 1, x + 6, y + 6], fill=fill[3])
        rect(d, x + 2, y + 2, 2, 1, fill[4])
    _box(d, 0, 10, 36, 20, OAK)
    for y in (15, 21):
        hline(d, 1, y, 34, OAK[1])
    return im


def flour_sacks():
    im, d = _img(48, 36)
    for (x, y, w) in ((2, 8, 22), (22, 10, 24), (12, 0, 22)):
        d.rounded_rectangle([x, y, x + w, y + 26], 6, fill=INK)
        d.rounded_rectangle([x + 1, y + 1, x + w - 1, y + 25], 5, fill=SACK[3])
        vline(d, x + 3, y + 4, 18, SACK[4])
        vline(d, x + w - 3, y + 4, 18, SACK[1])
        rect(d, x + w // 2 - 4, y + 11, 8, 6, CREAM[4])
        hline(d, x + w // 2 - 3, y + 13, 6, SACK[1])
    return im


def basket(kind='bread'):
    im, d = _img(30, 22)
    if kind == 'bread':
        for x in (4, 13):
            d.ellipse([x, 0, x + 12, 9], fill=INK)
            d.ellipse([x + 1, 1, x + 11, 8], fill=OCHRE[3])
            hline(d, x + 3, 3, 6, OCHRE[4])
    elif kind == 'yarn':
        for (x, c) in ((3, RED), (11, NAVY), (19, GREEN)):
            d.ellipse([x, 2, x + 9, 11], fill=INK)
            d.ellipse([x + 1, 3, x + 8, 10], fill=c[3])
    else:
        for (x, c) in ((3, k.ramp('6a1a3a', '9a2a5a', 'd04a80', 'ec7ea8', 'ffb8d0')), (11, OCHRE), (19, k.LEAF)):
            d.ellipse([x, 0, x + 8, 8], fill=c[3])
            rect(d, x + 3, 3, 2, 2, c[4])
    d.polygon([(0, 8), (29, 8), (26, 21), (3, 21)], fill=INK)
    d.polygon([(2, 9), (27, 9), (24, 20), (5, 20)], fill=OCHRE[2])
    for x in range(5, 26, 4):
        vline(d, x, 10, 9, OCHRE[1])
    hline(d, 2, 9, 26, OCHRE[4])
    return im


def book_pile():
    im, d = _img(24, 20)
    for i, (c, w) in enumerate(((NAVY, 22), (RED, 18), (GREEN, 20), (OCHRE, 16))):
        y = 15 - i * 5
        _box(d, 1 + (22 - w) // 2, y, w, 5, c)
        hline(d, 3 + (22 - w) // 2, y + 2, w - 6, CREAM[4])
    return im


# ------------------------------------------------------------------ plants and lights

def fern_tall():
    im, d = _img(32, 58)
    _box(d, 8, 40, 16, 18, TERRA)
    hline(d, 9, 43, 14, TERRA[4])
    r = rng('fern')
    for i in range(14):
        a = -1.2 + i * 0.18
        x0, y0 = 16, 42
        x1, y1 = 16 + int(15 * a), 4 + r.randrange(10) + int(abs(a) * 14)
        d.line([x0, y0, x1, y1], fill=GREEN[1], width=3)
        d.line([x0, y0 - 1, x1, y1], fill=GREEN[3 if i % 2 else 2], width=1)
    return im


def flower_pot():
    im, d = _img(24, 34)
    _box(d, 5, 20, 14, 14, TERRA)
    for (x, y) in ((8, 14), (12, 10), (15, 15), (11, 17)):
        d.line([12, 21, x + 2, y + 2], fill=GREEN[2], width=1)
    for (x, y, c) in ((6, 12, RED), (11, 7, OCHRE), (15, 13, PLUM), (9, 16, k.CLOTH_W)):
        d.ellipse([x, y, x + 5, y + 5], fill=INK)
        d.ellipse([x + 1, y + 1, x + 4, y + 4], fill=c[3])
    return im


def hanging_plant():
    """Hangs on the back wall (drawn with the wall props)."""
    im, d = _img(26, 34)
    vline(d, 13, 0, 10, k.IRON[1])
    d.polygon([(5, 10), (21, 10), (18, 20), (8, 20)], fill=INK)
    d.polygon([(6, 11), (20, 11), (17, 19), (9, 19)], fill=TERRA[3])
    for x in (4, 8, 13, 18, 22):
        d.line([x + 1, 12, x - 1 + (x % 3), 24 + (x * 7) % 10], fill=GREEN[2], width=2)
        rect(d, x - 1 + (x % 3), 22 + (x * 7) % 10, 3, 3, GREEN[3])
    return im


def floor_lantern():
    im, d = _img(20, 44)
    _box(d, 8, 18, 4, 26, k.IRON)
    _box(d, 3, 0, 14, 20, k.IRON)
    rect(d, 5, 3, 10, 13, k.LAMP[2])
    rect(d, 6, 4, 4, 6, k.LAMP[3])
    return im


def wall_sconce():
    im, d = _img(14, 24)
    _box(d, 4, 12, 6, 10, k.BRASS)
    d.ellipse([2, 0, 11, 13], fill=k.LAMP[1])
    d.ellipse([3, 2, 10, 12], fill=k.LAMP[2])
    d.ellipse([5, 4, 8, 9], fill=k.LAMP[3])
    return im


# ------------------------------------------------------------------ on the walls

def frame(w=30, h=24, scene='hills', pal=None):
    pal = pal or OCHRE
    im, d = _img(w, h)
    _box(d, 0, 0, w, h, pal)
    x0, y0, x1, y1 = 3, 3, w - 4, h - 4
    if scene == 'hills':
        rect(d, x0, y0, x1 - x0 + 1, y1 - y0 + 1, hexc('a8d4f0'))
        d.polygon([(x0, y1), (x0 + (x1 - x0) // 3, y0 + 6), (x1 - 6, y1)], fill=GREEN[2])
        d.polygon([(x0 + 8, y1), (x1 - 5, y0 + 8), (x1, y1)], fill=GREEN[3])
        rect(d, x1 - 6, y0 + 2, 3, 3, hexc('fff4b0'))
    elif scene == 'sea':
        rect(d, x0, y0, x1 - x0 + 1, (y1 - y0) // 2, hexc('f4c890'))
        rect(d, x0, y0 + (y1 - y0) // 2, x1 - x0 + 1, (y1 - y0) // 2 + 1, hexc('4a88c4'))
        hline(d, x0 + 2, y0 + (y1 - y0) // 2 + 3, x1 - x0 - 4, hexc('9ac8ec'))
    elif scene == 'portrait':
        rect(d, x0, y0, x1 - x0 + 1, y1 - y0 + 1, hexc('6a5a7a'))
        d.ellipse([w // 2 - 5, y0 + 3, w // 2 + 4, y0 + 12], fill=hexc('f0c8a0'))
        rect(d, w // 2 - 7, y0 + 13, 14, y1 - y0 - 12, hexc('3a4a8a'))
    elif scene == 'ropeway':
        rect(d, x0, y0, x1 - x0 + 1, y1 - y0 + 1, hexc('b8dcf4'))
        d.line([x0, y0 + 4, x1, y1 - 6], fill=INK)
        _box(d, w // 2 - 4, y0 + (y1 - y0) // 2 - 3, 8, 7, RED)
    return im


def wall_shelf(kind='jars', w=60):
    im, d = _img(w, 22)
    r = rng('shelf', kind, w)
    x = 3
    while x < w - 8:
        if kind == 'jars':
            c = [OCHRE, RED, GREEN, TERRA, k.GLASS][r.randrange(5)]
            ww, hh = 7 + r.randrange(3), 9 + r.randrange(5)
            _box(d, x, 16 - hh, ww, hh, c)
            rect(d, x + 1, 15 - hh, ww - 2, 2, CREAM[3])
        elif kind == 'books':
            c = [RED, NAVY, GREEN, OCHRE, PLUM][r.randrange(5)]
            ww, hh = 4 + r.randrange(2), 10 + r.randrange(5)
            _box(d, x, 16 - hh, ww, hh, c)
        elif kind == 'plates':
            ww, hh = 12, 12
            d.ellipse([x, 4, x + ww, 4 + hh], fill=INK)
            d.ellipse([x + 1, 5, x + ww - 1, 3 + hh], fill=k.CLOTH_W[3])
            d.ellipse([x + 3, 7, x + ww - 3, 1 + hh], fill=[NAVY, RED, GREEN][r.randrange(3)][3])
        else:  # cogs
            ww = 9 + r.randrange(4)
            d.ellipse([x, 16 - ww, x + ww, 16], fill=INK)
            d.ellipse([x + 1, 17 - ww, x + ww - 1, 15], fill=k.BRASS[3])
            d.ellipse([x + ww // 2 - 1, 16 - ww // 2 - 1, x + ww // 2 + 1, 16 - ww // 2 + 1], fill=INK)
        x += ww + 2
    _box(d, 0, 16, w, 5, WOOD)
    for bx in (4, w - 8):
        d.polygon([(bx, 21), (bx + 4, 21), (bx + 4, 22)], fill=INK)
    return im


def cuckoo_clock():
    im, d = _img(26, 40)
    d.polygon([(0, 10), (13, 0), (25, 10)], fill=INK)
    d.polygon([(2, 9), (13, 2), (23, 9)], fill=WOOD[3])
    _box(d, 3, 9, 20, 20, WOOD)
    d.ellipse([7, 12, 18, 23], fill=INK)
    d.ellipse([8, 13, 17, 22], fill=CREAM[4])
    d.line([12, 17, 12, 14], fill=INK)
    d.line([12, 17, 15, 18], fill=INK)
    rect(d, 11, 9, 4, 3, INK)
    for x in (8, 16):
        vline(d, x, 29, 8, k.IRON[2])
        _box(d, x - 2, 36, 5, 4, k.BRASS)
    return im


def blueprint(w=40, h=28):
    im, d = _img(w, h)
    _box(d, 0, 0, w, h, NAVY)
    for y in range(4, h - 3, 5):
        hline(d, 2, y, w - 4, NAVY[3])
    d.rectangle([6, 6, w - 12, h - 8], outline=k.CLOTH_W[3])
    d.line([6, h - 8, w - 12, 6], fill=k.CLOTH_W[3])
    d.ellipse([w - 14, h - 14, w - 5, h - 5], outline=k.CLOTH_W[3])
    for (x, y) in ((2, 2), (w - 4, 2)):
        rect(d, x, y, 2, 2, RED[3])
    return im


def menu_board(w=52, h=34, lines=4):
    im, d = _img(w, h)
    _box(d, 0, 0, w, h, WOOD)
    rect(d, 3, 3, w - 6, h - 6, hexc('2c3a32'))
    r = rng('menu', w)
    for i in range(lines):
        y = 7 + i * ((h - 12) // lines)
        ww = 14 + r.randrange(w - 30)
        hline(d, 6, y, ww, k.CLOTH_W[3])
        hline(d, w - 12, y, 5, OCHRE[4])
    return im


def key_rack():
    im, d = _img(36, 22)
    _box(d, 0, 0, 36, 8, WOOD)
    for i, x in enumerate(range(4, 33, 7)):
        vline(d, x, 7, 3, k.IRON[3])
        _box(d, x - 2, 10, 5, 7 + (i % 2) * 3, k.BRASS)
    return im


def garland(w=96):
    im, d = _img(w, 16)
    for x in range(w):
        y = int(3 + 6 * (1 - ((x - w / 2) / (w / 2)) ** 2))
        rect(d, x, y, 1, 1, INK)
    cols = [RED, OCHRE, NAVY, GREEN]
    for i, x in enumerate(range(4, w - 4, 9)):
        y = int(3 + 6 * (1 - ((x - w / 2) / (w / 2)) ** 2))
        d.polygon([(x, y), (x + 6, y), (x + 3, y + 6)], fill=cols[i % 4][3])
    return im


def notice_pins(w=40, h=32):
    im, d = _img(w, h)
    _box(d, 0, 0, w, h, k.ramp('4a3020', '6e4a30', '9a6c44', 'b88a5a', 'd4aa7c'))
    r = rng('pins', w, h)
    for i in range(5):
        x, y = 3 + r.randrange(w - 14), 3 + r.randrange(h - 13)
        rect(d, x, y, 10, 9, [k.CLOTH_W, CREAM, OCHRE][i % 3][3])
        hline(d, x + 2, y + 3, 6, INK)
        rect(d, x + 4, y, 2, 2, RED[3])
    return im


def bottle_shelf(w=64):
    """Bottles and cups on two shelves (behind a counter)."""
    im, d = _img(w, 44)
    r = rng('bottles', w)
    for row, y in enumerate((18, 40)):
        x = 3
        while x < w - 7:
            if r.random() < 0.6:
                c = [GREEN, NAVY, RED, OCHRE][r.randrange(4)]
                _box(d, x, y - 14, 6, 14, c)
                rect(d, x + 2, y - 18, 2, 4, c[1])
                x += 8
            else:
                _box(d, x, y - 7, 8, 7, k.CLOTH_W)
                x += 10
        _box(d, 0, y, w, 4, WOOD)
    return im


# ------------------------------------------------------------------ workshop and shop pieces

def drafting_table():
    im, d = _img(56, 52)
    d.polygon([(2, 14), (54, 6), (54, 30), (2, 34)], fill=INK)
    d.polygon([(4, 15), (52, 8), (52, 28), (4, 32)], fill=OAK[3])
    bp = blueprint(30, 18)
    im.alpha_composite(bp.rotate(4, expand=True), (12, 9))
    _box(d, 40, 4, 10, 4, RED)                     # a pencil
    for x in (6, 46):
        _box(d, x, 31, 4, 21, WOOD)
    hline(d, 8, 44, 40, WOOD[1])
    return im


def display_case(kind='watches', w=64):
    """A glass case on legs. watches / cakes / tins."""
    im, d = _img(w, 46)
    _box(d, 0, 10, w, 22, WOOD)
    rect(d, 3, 13, w - 6, 16, k.GLASS[3])
    hline(d, 3, 13, w - 6, k.GLASS[4])
    d.line([6, 27, 16, 14], fill=k.GLASS[4])
    r = rng('case', kind, w)
    for x in range(7, w - 8, 10):
        if kind == 'watches':
            d.ellipse([x, 18, x + 7, 25], fill=INK)
            d.ellipse([x + 1, 19, x + 6, 24], fill=k.BRASS[3])
            rect(d, x + 3, 20, 1, 3, INK)
        elif kind == 'cakes':
            _box(d, x, 19, 8, 8, [RED, k.CLOTH_W, OCHRE][r.randrange(3)])
            rect(d, x + 3, 17, 2, 2, RED[3])
        else:
            _box(d, x, 18, 8, 9, [TERRA, NAVY, GREEN][r.randrange(3)])
    _box(d, 0, 6, w, 5, WOOD)
    for x in (2, w - 7):
        _box(d, x, 31, 5, 15, WOOD)
    return im


def glider_frame():
    """Pell's half-built glider wing on two trestles (workshop)."""
    im, d = _img(96, 44)
    for x in (12, 76):
        d.polygon([(x, 44), (x + 4, 22), (x + 8, 44)], fill=INK)
        d.polygon([(x + 1, 43), (x + 4, 24), (x + 7, 43)], fill=WOOD[3])
    d.polygon([(0, 22), (96, 14), (96, 22), (0, 30)], fill=INK)
    d.polygon([(2, 22), (94, 15), (94, 21), (2, 28)], fill=CREAM[3])
    for x in range(8, 94, 10):
        y = 22 - int(x * 8 / 96)
        vline(d, x, y - 1, 7, WOOD[2])
    hline(d, 2, 23, 40, CREAM[4])
    return im


def sawhorse_planks():
    im, d = _img(56, 30)
    for x in (6, 40):
        d.polygon([(x, 30), (x + 5, 12), (x + 10, 30)], fill=INK)
        d.polygon([(x + 1, 29), (x + 5, 14), (x + 9, 29)], fill=WOOD[3])
    for i, y in enumerate((8, 12)):
        _box(d, 0 + i * 3, y, 56 - i * 3, 5, OAK)
    return im


def cat_bed():
    im, d = _img(32, 18)
    d.ellipse([0, 2, 31, 17], fill=INK)
    d.ellipse([1, 3, 30, 16], fill=RED[2])
    d.ellipse([5, 5, 26, 14], fill=CREAM[3])
    return im


def broom():
    im, d = _img(14, 48)
    d.line([7, 0, 7, 32], fill=INK, width=3)
    vline(d, 7, 1, 30, WOOD[3])
    d.polygon([(2, 32), (12, 32), (14, 47), (0, 47)], fill=INK)
    d.polygon([(3, 33), (11, 33), (13, 46), (1, 46)], fill=OCHRE[3])
    for x in (4, 7, 10):
        vline(d, x, 35, 10, OCHRE[1])
    return im


def umbrella_stand():
    im, d = _img(20, 40)
    for (x, c) in ((6, RED), (12, NAVY)):
        d.line([x, 2, x + 1, 24], fill=INK, width=3)
        d.polygon([(x - 3, 8), (x + 4, 8), (x + 1, 26)], fill=c[2])
        rect(d, x - 1, 0, 3, 3, WOOD[2])
    _box(d, 3, 22, 14, 18, k.IRON)
    hline(d, 4, 25, 12, k.IRON[4])
    return im


def coat_rack():
    im, d = _img(28, 66)
    _box(d, 12, 4, 4, 58, WOOD)
    _box(d, 5, 60, 18, 6, WOOD)
    for (x, y, c) in ((3, 6, NAVY), (15, 8, RED)):
        d.polygon([(x + 3, y), (x + 9, y), (x + 11, y + 26), (x + 1, y + 26)], fill=INK)
        d.polygon([(x + 4, y + 1), (x + 8, y + 1), (x + 10, y + 25), (x + 2, y + 25)], fill=c[3])
    d.ellipse([8, 0, 20, 7], fill=INK)
    d.ellipse([9, 1, 19, 6], fill=OCHRE[3])                  # a hat on top
    return im


def chalkboard_easel():
    im, d = _img(36, 54)
    for x in (4, 28):
        d.line([x + 2, 0, x + (2 if x < 10 else 4), 54], fill=INK, width=3)
    b = menu_board(34, 32, 4)
    im.alpha_composite(b, (1, 4))
    return im


def pot_rack():
    """Copper pans hanging from a rail (bakery wall)."""
    im, d = _img(60, 34)
    _box(d, 0, 0, 60, 4, k.IRON)
    for i, x in enumerate((4, 18, 32, 46)):
        vline(d, x + 5, 4, 6, k.IRON[2])
        r = 6 + (i % 2) * 2
        d.ellipse([x, 10, x + 2 * r, 10 + 2 * r], fill=INK)
        d.ellipse([x + 1, 11, x + 2 * r - 1, 9 + 2 * r], fill=TERRA[3])
        d.ellipse([x + 3, 13, x + 6, 16], fill=TERRA[4])
    return im


def counter_stools(n=3, gap=30):
    s = stool()
    im = new(gap * (n - 1) + s.width, s.height)
    for i in range(n):
        im.alpha_composite(s, (i * gap, 0))
    return im


def wall_map():
    im, d = _img(48, 32)
    _box(d, 0, 0, 48, 32, OAK)
    rect(d, 3, 3, 42, 26, CREAM[3])
    d.polygon([(8, 8), (20, 6), (24, 14), (16, 22), (7, 18)], fill=GREEN[3])
    d.polygon([(28, 12), (40, 9), (42, 20), (30, 24)], fill=GREEN[2])
    d.line([14, 14, 35, 16], fill=RED[2])
    for (x, y) in ((14, 14), (35, 16)):
        rect(d, x - 1, y - 1, 3, 3, RED[3])
    return im


PROPS = {
    'chair_down': chair_down, 'chair_up': chair_up, 'stool': stool, 'side_table_lamp': side_table_lamp,
    'nightstand': nightstand, 'bench_long': bench_long, 'dining_table': dining_table, 'trunk': trunk,
    'suitcases': suitcases, 'tool_chest': tool_chest, 'parts_bins': parts_bins,
    'crate_apples': lambda: crate_open('apples'), 'crate_pears': lambda: crate_open('pears'),
    'crate_parts': lambda: crate_open('parts'), 'crate_oranges': lambda: crate_open('oranges'),
    'flour_sacks': flour_sacks, 'basket_bread': lambda: basket('bread'), 'basket_yarn': lambda: basket('yarn'),
    'basket_flowers': lambda: basket('flowers'), 'book_pile': book_pile, 'fern_tall': fern_tall,
    'flower_pot': flower_pot, 'hanging_plant': hanging_plant, 'floor_lantern': floor_lantern,
    'wall_sconce': wall_sconce, 'frame_hills': lambda: frame(30, 24, 'hills'),
    'frame_sea': lambda: frame(34, 24, 'sea', WOOD), 'frame_portrait': lambda: frame(22, 28, 'portrait'),
    'frame_ropeway': lambda: frame(32, 24, 'ropeway', WOOD), 'shelf_jars': lambda: wall_shelf('jars', 60),
    'shelf_books': lambda: wall_shelf('books', 52), 'shelf_plates': lambda: wall_shelf('plates', 56),
    'shelf_cogs': lambda: wall_shelf('cogs', 56), 'cuckoo_clock': cuckoo_clock,
    'blueprint': lambda: blueprint(40, 28), 'menu_board': lambda: menu_board(52, 34, 4), 'key_rack': key_rack,
    'garland': lambda: garland(96), 'notice_pins': lambda: notice_pins(40, 32), 'bottle_shelf': lambda: bottle_shelf(64),
    'drafting_table': drafting_table, 'case_watches': lambda: display_case('watches', 64),
    'case_cakes': lambda: display_case('cakes', 64), 'case_tins': lambda: display_case('tins', 48),
    'glider_frame': glider_frame, 'sawhorse_planks': sawhorse_planks, 'cat_bed': cat_bed, 'broom': broom,
    'umbrella_stand': umbrella_stand, 'coat_rack': coat_rack, 'chalkboard_easel': chalkboard_easel,
    'pot_rack': pot_rack, 'counter_stools': lambda: counter_stools(3, 30), 'wall_map': wall_map,
}


def soft_checker():
    """A warm cream and terracotta floor tile (two 16 px squares each way), softer than a black and white check."""
    im, d = _img(32, 32)
    for (x, y) in ((0, 0), (16, 16)):
        rect(d, x, y, 16, 16, CREAM[3])
        hline(d, x + 1, y + 1, 14, CREAM[4])
    for (x, y) in ((16, 0), (0, 16)):
        rect(d, x, y, 16, 16, TERRA[3])
        hline(d, x + 1, y + 1, 14, TERRA[4])
    for v in (0, 16):
        hline(d, 0, v, 32, CREAM[1])
        vline(d, v, 0, 32, CREAM[1])
    return im


TILES = {'soft_checker': soft_checker}


def tile(name):
    f = TILES.get(name)
    return f() if f else None


def prop(name):
    f = PROPS.get(name)
    return f() if f else None


if __name__ == '__main__':
    import os
    pics = [(n, prop(n)) for n in PROPS]
    W = sum(p.width + 8 for _, p in pics)
    Hh = max(p.height for _, p in pics)
    sheet = Image.new('RGBA', (W, Hh + 4), (226, 214, 190, 255))
    x = 0
    for _, p in pics:
        sheet.alpha_composite(p, (x, Hh - p.height + 2))
        x += p.width + 8
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'tools', 'preview', 'room_decor.png')
    sheet.save(out)
    print('wrote', out, len(pics), 'pieces')


# ------------------------------------------------------------------ dressing a finished room

def dress(ground, above, items, tile=32):
    """Place decor pieces on a room's ground picture. items: (name, centre x in cells, bottom row).
    The top of a piece standing below row 4 is copied to the above layer so people walking behind it stay behind it."""
    from PIL import ImageFilter
    for (name, cx, row) in sorted(items, key=lambda it: it[2]):
        pic = prop(name)
        x, bottom = int(cx * tile - pic.width / 2), (row + 1) * tile
        y = bottom - pic.height
        sh = new(ground.width, ground.height)
        ImageDraw.Draw(sh).ellipse([x + 2, bottom - 8, x + pic.width - 2, bottom + 4], fill=(30, 16, 8, 70))
        ground.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
        ground.alpha_composite(pic, (x, y))
        split = row * tile + 6
        if row > 4 and split > y:
            above.alpha_composite(pic.crop((0, 0, pic.width, split - y)), (x, y))


def block_cells(map_path, cells, keep_npcs=None):
    """Mark extra cells solid in a written map file (and put back the people the file had before, if given)."""
    import json
    data = json.load(open(map_path, encoding='utf-8'))
    rows = [list(r) for r in data['blocked']]
    for (x, y) in cells:
        rows[y][x] = '#'
    data['blocked'] = [''.join(r) for r in rows]
    if keep_npcs:
        data['npcs'] = keep_npcs
    with open(map_path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
