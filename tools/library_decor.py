"""Furniture for the Clockspire Grand Library (original pixel art, drawn by code, no outside material).

Same style as tools/room_decor.py and the Chapter 2 and 3 kits: dark ink outline, flat colour ramps lit from the
top left, seen from slightly above.

    import library_decor
    pic = library_decor.prop('lib_case')     # a PIL RGBA picture, or None

Pieces:
  lib_case / lib_case_b      a tall bookcase against the back wall (2 cells wide)
  lib_case_red               a bookcase with one red spine sticking out (the hidden room's catch)
  lib_case_narrow            a 1-cell bookcase for the back wall
  lib_secret_closed          the 1-cell bookcase that swings in to show the hidden room (a story overlay)
  lib_secret_open            the dark doorway behind it (drawn in the floor picture)
  lib_shelf_v                a free-standing bookcase seen end on, 1 cell wide and 3 tall (the shelves that move)
  lib_shelf_rail             the brass rail a moving shelf rolls along (drawn on the floor where it stood)
  lib_dial                   the Stacks' great clock with its crank (shows any hour)
  lib_desk                   the archivist's desk: books, a lamp and a bell
  lib_reading_table          a long table with open books and candles
  lib_globe, lib_lectern, lib_card_catalog, lib_candelabra, lib_ladder
  lib_star_map               a big star chart for the Observatory wall
  lib_page                   a lost page of the Chronicle, lying on the floor (pickup icon)
  lib_stair_up               a carpeted stair going up through the back wall
"""
import math

from PIL import Image, ImageDraw

import chapter2_kit as k
from pixelart import hexc, new, rect, hline, vline, rng

INK = k.INK
WOOD = k.TIMBER
OAK = k.PLANK
WALNUT = k.ramp('1e120c', '3a2216', '5a3620', '7a4c2c', '9a663a')
BRASS = k.ramp('4a3412', '7a5a1e', 'b08a34', 'd8b450', 'f4dc8a')
PAPER = k.ramp('8a7a5a', 'b8a67e', 'dccca2', 'f0e4c4', 'fff8e4')
GREEN_FELT = k.ramp('10281e', '1c4030', '2a5c44', '3e7a5a', '64a07c')
SPINES = [hexc(c) for c in ('7a2428', '24305a', '2f5a3a', '7a5418', '4a2850', '245866', '8a3a1a', '3a3a48',
                              'a8522e', '384a86', '6a3c74', '467e4c')]
NIGHT = k.ramp('0a0e22', '141c3c', '22305e', '34488a', '5a70b4')


def _img(w, h):
    im = new(w, h)
    return im, ImageDraw.Draw(im)


def _box(d, x, y, w, h, pal):
    k.bevel(d, x, y, w, h, pal)


def _books(d, x, y, w, h, seed, lean=True):
    """A row of book spines filling x..x+w, standing on y+h."""
    r = rng(seed)
    cx = x
    while cx < x + w - 2:
        bw = r.choice((3, 3, 4, 4, 5))
        bw = min(bw, x + w - cx)
        bh = h - r.randint(0, 4)
        col = r.choice(SPINES)
        rect(d, cx, y + h - bh, bw, bh, INK)
        rect(d, cx + 1, y + h - bh + 1, max(1, bw - 2), bh - 2, col)
        hline(d, cx + 1, y + h - bh + 3, max(1, bw - 2), _shade_col(col, 1.45))
        cx += bw
        if lean and r.random() < 0.08 and cx < x + w - 8:
            cx += 3          # a gap where a book was taken out
    return d


def _shade_col(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def _bookcase(w, h, seed, pal=WALNUT, red=False):
    im, d = _img(w, h)
    _box(d, 0, 4, w, h - 4, pal)
    rect(d, 2, 0, w - 4, 6, INK)                       # crown
    rect(d, 3, 1, w - 6, 4, pal[3])
    hline(d, 3, 1, w - 6, pal[4])
    shelves = (h - 14) // 4
    sh = (h - 14) // 4
    for i in range(4):
        y0 = 8 + i * sh
        rect(d, 4, y0, w - 8, sh - 3, pal[0])
        _books(d, 5, y0 + 1, w - 10, sh - 4, seed * 7 + i)
        rect(d, 3, y0 + sh - 3, w - 6, 3, pal[3])
        hline(d, 3, y0 + sh - 3, w - 6, pal[4])
    if red:
        # one red spine pulled half out on the second shelf, catching the light
        y0 = 8 + sh
        bx = w // 2 - 3
        rect(d, bx - 1, y0 - 1, 7, sh - 2, INK)
        rect(d, bx, y0, 5, sh - 4, hexc('c83a3a'))
        vline(d, bx + 1, y0 + 1, sh - 6, hexc('f08a7a'))
        rect(d, bx + 1, y0 + 4, 3, 2, BRASS[4])
    return im


def lib_case():
    return _bookcase(64, 104, 1)


def lib_case_b():
    return _bookcase(64, 104, 2)


def lib_case_red():
    return _bookcase(64, 104, 3, red=True)


def lib_case_narrow():
    return _bookcase(32, 104, 4)


def lib_secret_closed():
    im = _bookcase(32, 104, 5)
    d = ImageDraw.Draw(im)
    # a hairline where the case meets the wall: the only hint it can move
    vline(d, 1, 6, 96, BRASS[2])
    return im


def lib_secret_open():
    """A narrow arched doorway into darkness, with candlelight deep inside."""
    im, d = _img(32, 104)
    rect(d, 0, 10, 32, 94, INK)
    d.ellipse([0, 0, 31, 24], fill=INK)
    rect(d, 2, 12, 28, 92, hexc('120c10'))
    d.ellipse([2, 2, 29, 22], fill=hexc('120c10'))
    for i in range(6):
        hline(d, 4, 96 - i * 3, 24, (40 + i * 6, 26 + i * 4, 20, 255))     # steps down, warmer deeper in
    d.ellipse([12, 40, 19, 47], fill=(255, 190, 90, 160))
    d.ellipse([14, 42, 17, 45], fill=(255, 236, 170, 255))
    return im


def lib_shelf_v():
    """A free-standing bookcase seen end on: the top runs back into the room, books show along its long side."""
    im, d = _img(32, 120)
    _box(d, 2, 8, 28, 112, WALNUT)
    rect(d, 4, 0, 24, 12, INK)                          # top surface, seen from above
    rect(d, 5, 1, 22, 10, WALNUT[3])
    hline(d, 5, 1, 22, WALNUT[4])
    for i in range(5):
        y0 = 14 + i * 21
        rect(d, 6, y0, 20, 17, WALNUT[0])
        r = rng(40 + i)
        for j in range(6):
            col = r.choice(SPINES)
            rect(d, 6, y0 + 1 + j * 3 - 1, 20, 3, INK)
            rect(d, 7, y0 + 1 + j * 3, 18 - r.randint(0, 5), 2, col)     # book tops, seen from the side
        rect(d, 4, y0 + 17, 24, 3, WALNUT[3])
    # little brass wheels
    for x in (6, 22):
        rect(d, x, 116, 4, 4, INK)
        rect(d, x + 1, 117, 2, 2, BRASS[3])
    return im


def lib_shelf_rail():
    im, d = _img(32, 96)
    for x in (9, 21):
        rect(d, x, 2, 3, 92, BRASS[1])
        vline(d, x, 2, 92, BRASS[3])
    for y in range(8, 92, 16):
        hline(d, 8, y, 16, BRASS[0])
    return im


def lib_dial(hour=3):
    """The Stacks' great clock: a big face in a carved case, and a brass crank on the right."""
    im, d = _img(76, 104)
    _box(d, 4, 0, 56, 104, WALNUT)
    rect(d, 8, 4, 48, 6, WALNUT[3])
    cx, cy, r = 32, 34, 21
    d.ellipse([cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3], fill=INK)
    d.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=BRASS[3])
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=PAPER[4])
    for i in range(12):
        a = i / 12 * math.tau - math.pi / 2
        x1, y1 = cx + math.cos(a) * (r - 2), cy + math.sin(a) * (r - 2)
        x2, y2 = cx + math.cos(a) * (r - (6 if i % 3 == 0 else 4)), cy + math.sin(a) * (r - (6 if i % 3 == 0 else 4))
        d.line([x1, y1, x2, y2], fill=INK, width=2 if i % 3 == 0 else 1)
    ah = (hour % 12) / 12 * math.tau - math.pi / 2
    d.line([cx, cy, cx + math.cos(ah) * r * 0.55, cy + math.sin(ah) * r * 0.55], fill=INK, width=3)
    d.line([cx, cy, cx, cy - r * 0.82], fill=INK, width=2)            # minute hand on twelve
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=BRASS[4])
    # the pendulum window
    rect(d, 20, 62, 24, 34, INK)
    rect(d, 21, 63, 22, 32, WALNUT[0])
    vline(d, 32, 63, 22, BRASS[2])
    d.ellipse([27, 82, 37, 92], fill=BRASS[3])
    # the crank: a gear on the case side and a handle
    d.ellipse([54, 40, 74, 60], fill=INK)
    d.ellipse([56, 42, 72, 58], fill=BRASS[2])
    for i in range(8):
        a = i / 8 * math.tau
        d.rectangle([64 + math.cos(a) * 9 - 1, 50 + math.sin(a) * 9 - 1, 64 + math.cos(a) * 9 + 1, 50 + math.sin(a) * 9 + 1], fill=BRASS[4])
    d.line([64, 50, 72, 70], fill=INK, width=4)
    d.line([64, 50, 72, 70], fill=BRASS[3], width=2)
    d.ellipse([68, 67, 76, 75], fill=INK)
    d.ellipse([69, 68, 75, 74], fill=hexc('c83a3a'))
    return im


def lib_desk():
    im, d = _img(112, 60)
    _box(d, 0, 18, 112, 42, WALNUT)
    rect(d, 4, 24, 104, 3, WALNUT[3])
    for x in (10, 44, 78):
        _box(d, x, 32, 24, 20, WALNUT)
        rect(d, x + 10, 40, 4, 2, BRASS[3])
    _box(d, 0, 12, 112, 10, OAK)
    # books, a lamp, a bell, a ledger
    _books(d, 6, 0, 22, 13, 77, lean=False)
    rect(d, 40, 7, 26, 6, INK)
    rect(d, 41, 8, 12, 4, PAPER[4])
    rect(d, 53, 8, 12, 4, PAPER[3])
    vline(d, 53, 8, 4, PAPER[1])
    rect(d, 80, 0, 3, 13, INK)
    d.polygon([(72, 2), (92, 2), (88, -6), (76, -6)], fill=INK)
    d.polygon([(74, 1), (90, 1), (86, -4), (78, -4)], fill=GREEN_FELT[3])
    d.ellipse([96, 4, 106, 13], fill=INK)
    d.ellipse([97, 5, 105, 12], fill=BRASS[3])
    rect(d, 100, 2, 2, 3, INK)
    return im


def lib_reading_table():
    im, d = _img(100, 50)
    _box(d, 0, 14, 100, 16, OAK)
    rect(d, 2, 16, 96, 2, OAK[4])
    for x in (6, 88):
        _box(d, x, 28, 6, 22, WOOD)
    rect(d, 8, 30, 84, 3, WOOD[1])
    # open books and a candle
    for bx, col in ((14, PAPER), (58, PAPER)):
        rect(d, bx, 10, 26, 8, INK)
        rect(d, bx + 1, 11, 11, 6, col[4])
        rect(d, bx + 13, 11, 12, 6, col[3])
        for i in range(3):
            hline(d, bx + 3, 12 + i * 2, 7, col[1])
            hline(d, bx + 15, 12 + i * 2, 8, col[1])
    rect(d, 47, 2, 5, 12, INK)
    rect(d, 48, 3, 3, 10, PAPER[4])
    d.ellipse([47, -2, 52, 4], fill=(255, 200, 90, 255))
    d.ellipse([48, -1, 51, 2], fill=(255, 246, 200, 255))
    return im


def lib_globe():
    im, d = _img(34, 52)
    _box(d, 11, 44, 12, 8, WALNUT)
    rect(d, 15, 30, 4, 16, WALNUT[2])
    d.arc([2, 2, 31, 34], 200, 520, fill=BRASS[3], width=2)
    d.ellipse([5, 4, 29, 30], fill=INK)
    d.ellipse([6, 5, 28, 29], fill=hexc('3a6aa0'))
    for (x, y, w, h) in ((9, 9, 8, 6), (17, 16, 9, 7), (10, 20, 5, 4)):
        d.ellipse([x, y, x + w, y + h], fill=hexc('6aa060'))
    d.ellipse([9, 7, 14, 11], fill=(255, 255, 255, 120))
    return im


def lib_lectern():
    im, d = _img(32, 54)
    _box(d, 12, 22, 8, 26, WALNUT)
    _box(d, 6, 46, 20, 8, WALNUT)
    d.polygon([(2, 22), (30, 22), (26, 8), (6, 8)], fill=INK)
    d.polygon([(4, 20), (28, 20), (25, 10), (7, 10)], fill=WALNUT[3])
    rect(d, 6, 7, 20, 10, INK)
    rect(d, 7, 8, 9, 8, PAPER[4])
    rect(d, 16, 8, 9, 8, PAPER[3])
    for i in range(3):
        hline(d, 8, 10 + i * 2, 6, PAPER[1])
        hline(d, 18, 10 + i * 2, 6, PAPER[1])
    vline(d, 15, 6, 14, hexc('c83a3a'))              # a ribbon marker
    return im


def lib_card_catalog():
    im, d = _img(64, 64)
    _box(d, 0, 6, 64, 58, OAK)
    rect(d, 2, 0, 60, 8, INK)
    rect(d, 3, 1, 58, 6, OAK[3])
    for row in range(4):
        for col in range(4):
            x, y = 4 + col * 14, 10 + row * 12
            _box(d, x, y, 13, 11, OAK)
            rect(d, x + 4, y + 3, 5, 3, PAPER[4])
            rect(d, x + 5, y + 7, 3, 2, BRASS[3])
    return im


def lib_candelabra():
    im, d = _img(28, 60)
    _box(d, 9, 54, 10, 6, BRASS)
    rect(d, 13, 16, 3, 40, BRASS[2])
    vline(d, 13, 16, 40, BRASS[4])
    d.arc([2, 8, 26, 26], 0, 180, fill=BRASS[2], width=2)
    for x in (2, 13, 24):
        rect(d, x, 4, 3, 10, PAPER[4])
        d.ellipse([x - 1, -1, x + 4, 5], fill=(255, 200, 90, 255))
    return im


def lib_ladder():
    im, d = _img(26, 100)
    for x in (2, 20):
        rect(d, x, 0, 4, 100, INK)
        rect(d, x + 1, 1, 2, 98, OAK[3])
    for y in range(8, 96, 12):
        rect(d, 3, y, 20, 3, INK)
        hline(d, 4, y + 1, 18, OAK[4])
    return im


def lib_star_map():
    im, d = _img(96, 64)
    _box(d, 0, 0, 96, 64, BRASS)
    rect(d, 4, 4, 88, 56, NIGHT[1])
    r = rng(91)
    for _ in range(40):
        x, y = r.randint(6, 89), r.randint(6, 57)
        d.point((x, y), fill=(255, 250, 220, 255))
    pts = [(14, 46), (28, 30), (44, 34), (58, 18), (76, 24), (84, 42)]
    d.line(pts, fill=BRASS[3], width=1)
    for p in pts:
        d.ellipse([p[0] - 2, p[1] - 2, p[0] + 2, p[1] + 2], fill=(255, 236, 170, 255))
    d.arc([30, 8, 90, 70], 190, 300, fill=NIGHT[4], width=1)
    return im


def lib_page():
    """A torn page lying on the floor, glowing a little so it can be seen."""
    im, d = _img(32, 32)
    d.ellipse([2, 18, 30, 30], fill=(255, 236, 170, 70))
    d.polygon([(6, 10), (24, 6), (27, 24), (9, 27)], fill=INK)
    d.polygon([(7, 11), (23, 7), (26, 23), (10, 26)], fill=PAPER[4])
    for i in range(4):
        d.line([(10, 13 + i * 3), (22, 10 + i * 3)], fill=PAPER[1])
    d.polygon([(19, 20), (25, 18), (24, 22)], fill=hexc('c83a3a'))     # the Chronicle's red seal
    return im


def lib_stair_up():
    """Carpeted stairs climbing up into an archway in the back wall."""
    im, d = _img(64, 104)
    rect(d, 0, 6, 64, 98, INK)
    d.ellipse([0, 0, 63, 24], fill=INK)
    rect(d, 3, 12, 58, 92, WALNUT[0])
    d.ellipse([3, 3, 60, 21], fill=WALNUT[0])
    for i in range(8):
        y = 96 - i * 11
        w = 56 - i * 3
        x = 32 - w // 2
        rect(d, x, y, w, 9, INK)
        rect(d, x + 1, y + 1, w - 2, 7, WALNUT[3])
        rect(d, x + 8, y + 1, w - 16, 7, hexc('8a2a30'))       # the runner
        hline(d, x + 8, y + 1, w - 16, hexc('c05058'))
    return im


PROPS = {
    'lib_case': lib_case, 'lib_case_b': lib_case_b, 'lib_case_red': lib_case_red, 'lib_case_narrow': lib_case_narrow,
    'lib_secret_closed': lib_secret_closed, 'lib_secret_open': lib_secret_open, 'lib_shelf_v': lib_shelf_v,
    'lib_shelf_rail': lib_shelf_rail, 'lib_dial': lib_dial, 'lib_desk': lib_desk,
    'lib_reading_table': lib_reading_table, 'lib_globe': lib_globe, 'lib_lectern': lib_lectern,
    'lib_card_catalog': lib_card_catalog, 'lib_candelabra': lib_candelabra, 'lib_ladder': lib_ladder,
    'lib_star_map': lib_star_map, 'lib_page': lib_page, 'lib_stair_up': lib_stair_up,
}


def prop(name):
    f = PROPS.get(name)
    return f() if f else None
