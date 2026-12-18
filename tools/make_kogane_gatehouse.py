"""The Kogane Gatehouse: the room between the Three-Way Fork and the Kogane Approach (owner, 2026-12-18).

The owner asked for a Pokemon-style gate building instead of the Fork's door dropping you straight into Kogane.
You walk in from the Fork, past the gatekeeper's booth and a travellers' bench, along a woven runner and out
through the blue noren at the back onto the Kogane Approach (tools/make_kogane_approach.py).

    python tools/make_kogane_gatehouse.py

Writes:
  data/maps/kogane_gatehouse.json                                    walk grid, exits, people, signs
  assets/overworld/route1_destinations/kogane_gatehouse_ground.png   the room (under people)
  assets/overworld/route1_destinations/kogane_gatehouse_above.png    plant tops and the lintel (over people)
  tools/preview/kogane_gatehouse.png                                 a preview for checking by eye
Drawn in code to match the Kogane rooms: warm plank floor, cream plaster with dark posts, a dark wooden frame on
a near-black surround, a stone step at the door.
"""
import json
import room_decor
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 32
W, H = 18, 12
MAP = os.path.join(ROOT, 'data', 'maps', 'kogane_gatehouse.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'kogane_gatehouse.png')

VOID = hexc('2a1f1d')
INK = hexc('3a2418')
FRAME = hexc('8a5631')
FRAME_HI = hexc('b57d4a')
FRAME_LO = hexc('5c371f')
PLASTER = hexc('efe1bc')
PLASTER_LO = hexc('e0cc9f')
POST = hexc('7a4728')
POST_HI = hexc('9c6238')
WAINSCOT = hexc('84522e')
PLANK = [hexc('a86d3c'), hexc('b37746'), hexc('9f6535'), hexc('ad7240')]
SEAM = hexc('7a4925')
RUNNER = hexc('cbb26d')
RUNNER_LO = hexc('a98f4f')
RUNNER_EDGE = hexc('3f5a7a')
NOREN = hexc('31507c')
NOREN_HI = hexc('4a6f9e')
NOREN_LO = hexc('22385a')
TATAMI = hexc('cdbb78')
TATAMI_LO = hexc('b6a160')
STONE = hexc('9c9a94')
STONE_LO = hexc('77746f')
LEAF = hexc('4f7f3c')
LEAF_HI = hexc('76a552')
LEAF_LO = hexc('34592a')
POT = hexc('6a4a3a')
VERMILION = hexc('c8452f')
GOLD = hexc('d8a845')

# Room layout (cells). The floor is cols 2..15, rows 5..9; the front door is cols 8..9 at the bottom.
FLOOR = [(x, y) for x in range(2, 16) for y in range(5, 10)] + [(8, 10), (9, 10), (8, 11), (9, 11)]
BOOTH = [(2, 5), (3, 5), (4, 5), (2, 6), (4, 6)]          # the gatekeeper's raised booth (shelves, desk)
GUARD = (3, 6)                                            # the gatekeeper stands in the booth
COUNTER = [(2, 7), (3, 7), (4, 7)]                        # talk to the gatekeeper across (3, 7)
BENCH = [(12, 5), (13, 5), (14, 5)]
UMBRELLAS = (15, 5)
PLANTS = [(2, 9), (15, 9)]
LUGGAGE = (14, 9)
MAP_SCROLL = [(5, 4), (6, 4)]                             # the big road map on the back wall (readable)
NOTICE = [(11, 4)]                                        # the gate's notice board (readable)
BACK_DOOR = [(8, 4), (9, 4)]                              # walk up through the noren to the Approach

FLOOR_TOP = 5 * T          # where the floor starts
FLOOR_BOT = 10 * T + 8     # the front wall band starts here
LEFT = 1 * T + 16          # inner edge of the frame
RIGHT = 17 * T - 16


def grid():
    blocked = [['#'] * W for _ in range(H)]
    for x, y in FLOOR:
        blocked[y][x] = '.'
    for x, y in BOOTH + COUNTER + BENCH + PLANTS + [UMBRELLAS, LUGGAGE]:
        blocked[y][x] = '#'
    blocked[GUARD[1]][GUARD[0]] = '.'
    return [''.join(r) for r in blocked]


# ---------- drawing helpers ----------

def box(d, x, y, w, h, fill, hi=None, lo=None, ink=INK):
    """A filled box with a dark outline and a light top-left / dark bottom-right edge."""
    rect(d, x, y, w, h, ink)
    rect(d, x + 1, y + 1, w - 2, h - 2, fill)
    if hi:
        hline(d, x + 1, y + 1, w - 2, hi)
        vline(d, x + 1, y + 1, h - 2, hi)
    if lo:
        hline(d, x + 1, y + h - 2, w - 2, lo)
        vline(d, x + w - 2, y + 1, h - 2, lo)


def floor(d):
    """Horizontal planks with staggered seams, knots and a little grain."""
    y = FLOOR_TOP - 12
    row = 0
    while y < FLOOR_BOT:
        hgt = 12
        r = rng('gh-plank', row)
        x = LEFT
        off = r.randint(0, 60)
        lengths = []
        while x < RIGHT:
            ln = r.randint(70, 130) if x > LEFT else off + 40
            lengths.append((x, min(ln, RIGHT - x)))
            x += ln
        for i, (px, ln) in enumerate(lengths):
            c = PLANK[(row * 3 + i) % len(PLANK)]
            rect(d, px, y, ln, hgt, c)
            hline(d, px, y, ln, shade(c, 1.08))
            pr = rng('gh-grain', row, i)
            for _ in range(ln // 22):
                gx = px + pr.randint(3, max(4, ln - 12))
                hline(d, gx, y + pr.randint(3, hgt - 4), pr.randint(5, 12), shade(c, 0.9))
            if pr.random() < 0.25 and ln > 30:
                kx = px + pr.randint(8, ln - 10)
                ellipse(d, kx, y + 4, 4, 3, shade(c, 0.78))
            vline(d, px, y, hgt, SEAM)
            # nail heads at the plank ends
            d.point((px + 3, y + 3), shade(c, 0.6))
            d.point((px + 3, y + hgt - 4), shade(c, 0.6))
        hline(d, LEFT, y + hgt - 1, RIGHT - LEFT, SEAM)
        y += hgt
        row += 1


def back_wall(d):
    """Cream plaster between dark posts, a top beam, a dark wainscot along the bottom."""
    top = 1 * T + 24
    bot = FLOOR_TOP - 12
    rect(d, LEFT, top, RIGHT - LEFT, bot - top, PLASTER)
    # soft plaster mottling
    for i in range(500):
        r = rng('gh-plaster', i)
        x = r.randint(LEFT, RIGHT - 3)
        y = r.randint(top + 10, bot - 30)
        d.point((x, y), PLASTER_LO if r.random() < 0.7 else shade(PLASTER, 1.03))
    # head beam
    rect(d, LEFT, top, RIGHT - LEFT, 10, POST)
    hline(d, LEFT, top, RIGHT - LEFT, POST_HI)
    hline(d, LEFT, top + 9, RIGHT - LEFT, FRAME_LO)
    # a middle rail
    rect(d, LEFT, top + 46, RIGHT - LEFT, 6, POST)
    hline(d, LEFT, top + 46, RIGHT - LEFT, POST_HI)
    # wainscot
    wy = bot - 26
    rect(d, LEFT, wy, RIGHT - LEFT, 26, WAINSCOT)
    hline(d, LEFT, wy, RIGHT - LEFT, FRAME_LO)
    hline(d, LEFT, wy + 1, RIGHT - LEFT, shade(WAINSCOT, 1.15))
    for x in range(LEFT + 10, RIGHT, 14):
        vline(d, x, wy + 3, 22, shade(WAINSCOT, 0.82))
    hline(d, LEFT, bot - 1, RIGHT - LEFT, INK)
    # posts
    for x in (LEFT, 4 * T + 26, 7 * T + 22, 10 * T + 10, 13 * T + 18, RIGHT - 10):
        rect(d, x, top, 10, bot - top, POST)
        vline(d, x + 1, top, bot - top, POST_HI)
        vline(d, x + 9, top, bot - top, FRAME_LO)


def back_door(d, above):
    """The opening to the Approach: bright daylight behind a blue noren split in three."""
    x0, x1 = 8 * T - 6, 10 * T + 6
    top = 1 * T + 34
    bot = FLOOR_TOP - 12
    # daylight outside: sky, distant hills, the path
    rect(d, x0, top, x1 - x0, bot - top, hexc('bfe3f2'))
    rect(d, x0, top + 30, x1 - x0, 14, hexc('9cc77c'))
    for i in range(0, x1 - x0, 6):
        r = rng('gh-hill', i)
        vline(d, x0 + i, top + 26 + r.randint(0, 4), 6, hexc('86b56a'))
    rect(d, x0, top + 44, x1 - x0, bot - top - 44, hexc('d9c08a'))
    rect(d, x0 + 24, top + 44, x1 - x0 - 48, bot - top - 44, hexc('e6d2a0'))
    # a torii far away, so you know where the path goes
    tx = x0 + (x1 - x0) // 2 - 9
    rect(d, tx, top + 18, 18, 2, VERMILION)
    rect(d, tx - 2, top + 16, 22, 2, shade(VERMILION, 0.8))
    vline(d, tx + 3, top + 18, 16, VERMILION)
    vline(d, tx + 14, top + 18, 16, VERMILION)
    # door posts and lintel
    rect(d, x0 - 8, top - 8, 8, bot - top + 8, POST)
    vline(d, x0 - 7, top - 8, bot - top + 8, POST_HI)
    rect(d, x1, top - 8, 8, bot - top + 8, POST)
    vline(d, x1 + 7, top - 8, bot - top + 8, FRAME_LO)
    rect(d, x0 - 10, top - 10, x1 - x0 + 20, 10, POST)
    hline(d, x0 - 10, top - 10, x1 - x0 + 20, POST_HI)
    hline(d, x0 - 10, top - 1, x1 - x0 + 20, INK)
    # threshold
    rect(d, x0, bot - 4, x1 - x0, 4, FRAME_LO)
    # noren: three panels, top two-thirds of the opening, with a white crest
    pw = (x1 - x0) // 3
    for i in range(3):
        px = x0 + i * pw + 1
        rect(d, px, top, pw - 2, 40, NOREN)
        vline(d, px, top, 40, NOREN_LO)
        vline(d, px + pw - 3, top, 40, NOREN_LO)
        vline(d, px + 3, top + 2, 34, NOREN_HI)
        hline(d, px, top + 39, pw - 2, NOREN_LO)
    # the crest: a white ring with a gate mark across the middle panel
    cx, cy = x0 + (x1 - x0) // 2, top + 18
    ellipse(d, cx - 8, cy - 8, 16, 16, hexc('f2efe4'))
    ellipse(d, cx - 6, cy - 6, 12, 12, NOREN)
    rect(d, cx - 5, cy - 3, 10, 2, hexc('f2efe4'))
    vline(d, cx - 3, cy - 1, 5, hexc('f2efe4'))
    vline(d, cx + 2, cy - 1, 5, hexc('f2efe4'))
    # noren rod
    rect(d, x0 - 2, top - 2, x1 - x0 + 4, 3, hexc('3b2a1e'))


def runner(d):
    """A long woven runner from the front door to the back door."""
    x0, x1 = 8 * T - 10, 10 * T + 10
    y0, y1 = FLOOR_TOP - 6, FLOOR_BOT - 2
    rect(d, x0, y0, x1 - x0, y1 - y0, RUNNER_EDGE)
    rect(d, x0 + 3, y0, x1 - x0 - 6, y1 - y0, RUNNER)
    for y in range(y0 + 2, y1, 4):
        hline(d, x0 + 3, y, x1 - x0 - 6, RUNNER_LO)
    for y in range(y0 + 12, y1, 24):
        rect(d, x0 + 6, y, x1 - x0 - 12, 2, shade(RUNNER, 0.85))
    vline(d, x0, y0, y1 - y0, INK)
    vline(d, x1 - 1, y0, y1 - y0, INK)


def booth(d):
    """The gatekeeper's booth: a raised tatami floor, shelves of ledgers, a counter with a bell and a stamp."""
    x0, x1 = LEFT, 5 * T
    y0 = FLOOR_TOP - 12
    # raised tatami
    rect(d, x0, y0, x1 - x0, 2 * T + 12, TATAMI)
    for y in range(y0 + 3, y0 + 2 * T + 12, 3):
        hline(d, x0, y, x1 - x0, TATAMI_LO)
    rect(d, x0, y0 + 30, x1 - x0, 3, hexc('3b3b33'))
    vline(d, x1 - 2, y0, 2 * T + 12, FRAME_LO)
    vline(d, x1 - 1, y0, 2 * T + 12, INK)
    # tall shelf against the back wall, cols 2-4 row 4..5
    sx, sy, sw, sh = LEFT + 6, 3 * T + 4, 2 * T + 30, 48
    box(d, sx, sy, sw, sh, hexc('6e4326'), POST_HI, FRAME_LO)
    for i, yy in enumerate((sy + 14, sy + 30)):
        hline(d, sx + 2, yy, sw - 4, INK)
        r = rng('gh-books', i)
        bx = sx + 4
        while bx < sx + sw - 8:
            bw = r.randint(3, 6)
            bh = r.randint(8, 12)
            col = r.choice([hexc('9b3b2e'), hexc('3c5d80'), hexc('c9a35a'), hexc('5d7f45'), hexc('e9dfc5')])
            rect(d, bx, yy - bh, bw, bh, col)
            vline(d, bx, yy - bh, bh, shade(col, 0.75))
            bx += bw + 1
    # scroll boxes on the top shelf
    for i in range(3):
        rect(d, sx + 6 + i * 22, sy + 36, 16, 8, hexc('e4d2a6'))
        rect(d, sx + 6 + i * 22, sy + 36, 3, 8, VERMILION)
    # the desk behind the gatekeeper, to the side
    box(d, LEFT + 2, 6 * T - 6, 26, 22, hexc('7a4a2a'), POST_HI, FRAME_LO)
    rect(d, LEFT + 6, 6 * T - 2, 16, 8, hexc('efe7cf'))          # an open ledger
    vline(d, LEFT + 14, 6 * T - 2, 8, hexc('b9ab86'))
    # a lantern stand at the other side
    box(d, 4 * T + 6, 6 * T - 10, 20, 26, hexc('f3e6c2'), None, PLASTER_LO)
    rect(d, 4 * T + 9, 6 * T - 4, 14, 2, POST)
    rect(d, 4 * T + 9, 6 * T + 4, 14, 2, POST)
    rect(d, 4 * T + 4, 6 * T - 12, 24, 3, POST)
    rect(d, 4 * T + 13, 6 * T + 15, 6, 6, POST)
    # counter (row 7): a heavy wooden counter, top in view
    cy = 7 * T - 2
    box(d, LEFT - 2, cy, x1 - LEFT + 6, 18, hexc('9a6236'), FRAME_HI, FRAME_LO)
    rect(d, LEFT, cy + 18, x1 - LEFT + 2, 16, hexc('6f4123'))
    for x in range(LEFT + 6, x1, 12):
        vline(d, x, cy + 19, 14, hexc('5a3319'))
    hline(d, LEFT - 2, cy + 33, x1 - LEFT + 6, INK)
    # on the counter: a brass bell, the visitors' book, a stamp
    ellipse(d, 3 * T + 4, cy + 3, 10, 8, GOLD)
    d.point((3 * T + 9, cy + 2), hexc('fff0b0'))
    rect(d, 3 * T + 7, cy + 10, 4, 2, shade(GOLD, 0.7))
    rect(d, 2 * T + 4, cy + 4, 18, 10, hexc('efe7cf'))
    vline(d, 2 * T + 13, cy + 4, 10, hexc('b9ab86'))
    hline(d, 2 * T + 6, cy + 7, 5, hexc('7b6e55'))
    hline(d, 2 * T + 15, cy + 7, 5, hexc('7b6e55'))
    rect(d, 4 * T + 2, cy + 4, 6, 7, hexc('5b3a22'))
    rect(d, 4 * T + 1, cy + 10, 8, 3, VERMILION)
    # a little paper sign hanging off the counter front
    rect(d, 3 * T - 6, cy + 19, 14, 12, hexc('f3ebd2'))
    rect(d, 3 * T - 3, cy + 22, 8, 2, VERMILION)
    rect(d, 3 * T - 3, cy + 26, 8, 1, hexc('6c5d47'))


def road_map(d):
    """A painted road map scroll on the back wall: Hopewell, the Fork, Kogane, the ridge."""
    x0, y0, w, h = 5 * T + 2, 2 * T + 4, 2 * T - 4, 44
    rect(d, x0 - 2, y0 - 3, w + 4, 3, POST)
    rect(d, x0 - 2, y0 + h, w + 4, 3, POST)
    box(d, x0, y0, w, h, hexc('eedfb8'), hexc('f8eed4'), hexc('d2bd8c'))
    # land, river, roads
    rect(d, x0 + 3, y0 + 3, w - 6, h - 6, hexc('dfe5b5'))
    for i in range(h - 6):
        d.point((x0 + 38 + (i % 5 == 0), y0 + 3 + i), hexc('7fb2cf'))
        d.point((x0 + 39, y0 + 3 + i), hexc('7fb2cf'))
    for x in range(x0 + 8, x0 + 50):
        d.point((x, y0 + 26), hexc('a5794a'))
    for y in range(y0 + 10, y0 + 38):
        d.point((x0 + 16, y), hexc('a5794a'))
    for c, (px, py) in ((hexc('5d8a3e'), (x0 + 14, y0 + 34)), (VERMILION, (x0 + 48, y0 + 24)), (hexc('8a8f96'), (x0 + 14, y0 + 8))):
        rect(d, px, py, 5, 5, c)
        d.point((px + 2, py + 2), hexc('ffffff'))
    # "you are here"
    ellipse(d, x0 + 25, y0 + 23, 6, 6, VERMILION)
    d.point((x0 + 27, y0 + 25), hexc('ffe2c8'))
    # tassel
    vline(d, x0 + w // 2, y0 + h + 3, 5, VERMILION)


def notice_board(d):
    """A small notice board with pinned slips: ropeway news, lost hats, the curfew bell."""
    x0, y0 = 11 * T - 2, 2 * T + 14
    box(d, x0, y0, 30, 30, hexc('8a5a34'), FRAME_HI, FRAME_LO)
    rect(d, x0 + 3, y0 + 3, 24, 24, hexc('b98c58'))
    for i, (px, py, pw, ph, c) in enumerate(((x0 + 5, y0 + 5, 9, 11, hexc('f3ebd2')), (x0 + 16, y0 + 6, 9, 8, hexc('fbe9b0')),
                                             (x0 + 6, y0 + 18, 8, 7, hexc('e8f0f5')), (x0 + 16, y0 + 16, 9, 10, hexc('f3ebd2')))):
        rect(d, px, py, pw, ph, c)
        hline(d, px + 2, py + 3, pw - 4, hexc('8b7b62'))
        hline(d, px + 2, py + 5, pw - 5, hexc('8b7b62'))
        d.point((px + pw // 2, py), VERMILION)
    rect(d, x0 + 2, y0 - 3, 26, 3, POST)


def shoji(d):
    """A paper window on the right wall with daylight behind it, and a hanging scroll on the left."""
    x0, y0, w, h = 14 * T - 2, 1 * T + 36, 2 * T + 8, 30
    box(d, x0, y0, w, h, hexc('f7f1de'), None, None, POST)
    for x in range(x0 + 12, x0 + w - 4, 12):
        vline(d, x, y0 + 1, h - 2, POST_HI)
    hline(d, x0 + 1, y0 + h // 2, w - 2, POST_HI)
    for i in range(0, w - 2, 2):
        d.point((x0 + 1 + i, y0 + 2), hexc('fffbea'))


def lanterns(d):
    """Two paper lanterns hanging from the head beam, and their warm glow on the plaster."""
    for cx in (7 * T + 12, 10 * T + 20):
        top = 1 * T + 34
        vline(d, cx, top, 10, INK)
        glow = Image.new('RGBA', (80, 80), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((22, 22, 58, 58), fill=(255, 214, 140, 70))
        d._image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)), (cx - 40, top - 22))
        ellipse(d, cx - 7, top + 10, 14, 18, hexc('f6d79b'))
        ellipse(d, cx - 5, top + 12, 10, 14, hexc('fff0c8'))
        hline(d, cx - 4, top + 15, 8, hexc('e3b46c'))
        hline(d, cx - 4, top + 21, 8, hexc('e3b46c'))
        rect(d, cx - 4, top + 9, 8, 2, hexc('3b2a1e'))
        rect(d, cx - 4, top + 27, 8, 2, hexc('3b2a1e'))
        rect(d, cx - 1, top + 12, 2, 12, VERMILION)


def bench(d):
    """A long slatted bench under a row of hooks with travellers' hats."""
    x0, x1 = 12 * T + 2, 15 * T - 2
    # hats on hooks above
    for i, hx in enumerate((12 * T + 14, 13 * T + 16, 14 * T + 18)):
        d.point((hx, 3 * T + 22), INK)
        c = (hexc('d9b56b'), hexc('c9a35a'), hexc('dcc07c'))[i]
        d.polygon([(hx - 11, 3 * T + 34), (hx, 3 * T + 23), (hx + 11, 3 * T + 34)], fill=c, outline=shade(c, 0.6))
        hline(d, hx - 7, 3 * T + 30, 14, shade(c, 0.8))
    # bench seat (back against the wall) and legs
    sy = 5 * T - 2
    box(d, x0, sy, x1 - x0, 14, hexc('a16a3a'), FRAME_HI, FRAME_LO)
    for x in range(x0 + 8, x1 - 4, 10):
        vline(d, x, sy + 2, 10, hexc('855128'))
    for lx in (x0 + 6, x1 - 12, (x0 + x1) // 2 - 3):
        rect(d, lx, sy + 14, 6, 14, hexc('6f4123'))
        vline(d, lx, sy + 14, 14, INK)
    hline(d, x0 + 4, sy + 27, x1 - x0 - 8, shade(PLANK[0], 0.7))   # shadow
    # a tea tray and a cushion on the bench
    rect(d, x0 + 10, sy + 3, 20, 8, hexc('8f3a2f'))
    rect(d, x1 - 30, sy + 2, 20, 9, hexc('3c5d80'))
    hline(d, x1 - 30, sy + 2, 20, hexc('5b7ea6'))
    rect(d, x0 + 46, sy + 2, 10, 8, hexc('2f2b2a'))     # a little teapot
    rect(d, x0 + 44, sy + 4, 3, 3, hexc('2f2b2a'))
    rect(d, x0 + 58, sy + 4, 4, 5, hexc('e9e1cb'))      # a cup


def umbrella_stand(d):
    x, y = UMBRELLAS[0] * T + 6, 5 * T - 4
    for i, c in enumerate((hexc('c8452f'), hexc('3c5d80'), hexc('d9b56b'))):
        vline(d, x + 4 + i * 6, y - 14 + i * 3, 20, c)
        vline(d, x + 5 + i * 6, y - 14 + i * 3, 20, shade(c, 0.75))
        d.point((x + 4 + i * 6, y - 15 + i * 3), INK)
    box(d, x, y + 4, 22, 22, hexc('8a6a3e'), hexc('aa8a55'), hexc('604826'))
    for yy in (y + 9, y + 18):
        hline(d, x + 1, yy, 20, hexc('4c3a22'))


def plant(d, above, cx, by, seed):
    """A potted pine: the pot on the ground layer, the canopy split so the top is over people."""
    rect(d, cx - 10, by - 16, 20, 16, POT)
    hline(d, cx - 10, by - 16, 20, shade(POT, 1.25))
    rect(d, cx - 12, by - 18, 24, 4, shade(POT, 1.1))
    hline(d, cx - 12, by - 18, 24, INK)
    hline(d, cx - 10, by - 1, 20, INK)
    vline(d, cx, by - 30, 14, hexc('5a3a22'))
    a = ImageDraw.Draw(above)
    for layer, (dy, w) in enumerate(((-30, 30), (-40, 24), (-48, 16))):
        tgt = d if layer == 0 else a
        r = rng('gh-plant', seed, layer)
        ellipse(tgt, cx - w // 2, by + dy - 6, w, 12, LEAF_LO)
        ellipse(tgt, cx - w // 2 + 1, by + dy - 7, w - 2, 9, LEAF)
        for _ in range(w // 3):
            tgt.point((cx - w // 2 + r.randint(2, w - 3), by + dy - 6 + r.randint(0, 3)), LEAF_HI)


def luggage(d):
    x, y = LUGGAGE[0] * T + 2, 9 * T + 2
    box(d, x, y + 10, 26, 18, hexc('7b5634'), hexc('9a7046'), hexc('553a21'))   # a trunk
    rect(d, x + 11, y + 15, 4, 5, GOLD)
    box(d, x + 4, y - 2, 18, 13, hexc('5d7f45'), hexc('7ca15e'), hexc('3f5a2f'))  # a cloth bundle on top
    rect(d, x + 11, y - 4, 4, 4, hexc('5d7f45'))
    hline(d, x + 1, y + 29, 26, shade(PLANK[0], 0.7))


def front_wall(d):
    """The front wall band with the doorway gap, the doormat and the stone step outside."""
    y0 = FLOOR_BOT
    for x0, x1 in ((LEFT, 8 * T), (10 * T, RIGHT)):
        rect(d, x0, y0, x1 - x0, 14, POST)
        hline(d, x0, y0, x1 - x0, POST_HI)
        hline(d, x0, y0 + 13, x1 - x0, INK)
    # door posts
    for x in (8 * T - 8, 10 * T):
        rect(d, x, y0 - 6, 8, 20, POST)
        vline(d, x + 1, y0 - 6, 20, POST_HI)
    # doormat on row 10
    mx, my = 8 * T + 4, 10 * T + 4
    rect(d, mx, my, 2 * T - 8, 24, hexc('a8925a'))
    for yy in range(my + 2, my + 24, 3):
        hline(d, mx + 2, yy, 2 * T - 12, hexc('8f7a46'))
    rect(d, mx, my, 2 * T - 8, 24, None) if False else None
    hline(d, mx, my, 2 * T - 8, INK)
    hline(d, mx, my + 23, 2 * T - 8, INK)
    # the stone step outside, row 11
    rect(d, 8 * T, FLOOR_BOT + 14, 2 * T, 4, INK)                    # the sill
    sx, sy = 8 * T - 4, FLOOR_BOT + 18
    rect(d, sx, sy, 2 * T + 8, H * T - sy - 4, STONE_LO)
    for i, (px, py, pw, ph) in enumerate(((sx + 3, sy + 2, 34, 16), (sx + 39, sy + 2, 30, 16), (sx + 8, sy + 20, 52, 14))):
        rect(d, px, py, pw, ph, INK)
        rect(d, px + 1, py + 1, pw - 2, ph - 2, STONE)
        hline(d, px + 2, py + 1, pw - 4, shade(STONE, 1.18))
        hline(d, px + 2, py + ph - 2, pw - 4, shade(STONE, 0.82))
        r = rng('gh-step', i)
        for _ in range(6):
            d.point((px + r.randint(3, pw - 4), py + r.randint(3, ph - 4)), shade(STONE, 0.88))


def frame(d):
    """The dark wooden frame around the room."""
    # top
    rect(d, LEFT - 10, 1 * T + 12, RIGHT - LEFT + 20, 12, FRAME)
    hline(d, LEFT - 10, 1 * T + 12, RIGHT - LEFT + 20, FRAME_HI)
    hline(d, LEFT - 10, 1 * T + 23, RIGHT - LEFT + 20, FRAME_LO)
    # sides
    for x in (LEFT - 10, RIGHT):
        rect(d, x, 1 * T + 12, 10, FLOOR_BOT + 14 - (1 * T + 12), FRAME)
        vline(d, x + (1 if x < LEFT else 8), 1 * T + 12, FLOOR_BOT + 14 - (1 * T + 12), FRAME_HI if x < LEFT else FRAME_LO)
    hline(d, LEFT - 10, 1 * T + 11, RIGHT - LEFT + 20, INK)
    vline(d, LEFT - 11, 1 * T + 11, FLOOR_BOT + 15 - (1 * T + 11), INK)
    vline(d, RIGHT + 10, 1 * T + 11, FLOOR_BOT + 15 - (1 * T + 11), INK)
    # corner caps
    for x in (LEFT - 12, RIGHT - 2):
        rect(d, x, 1 * T + 8, 14, 6, FRAME_LO)


def room_light(img):
    """Warm daylight pooling in from the back door, a little shade at the edges."""
    light = Image.new('RGBA', img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(light)
    cx = 9 * T
    ld.ellipse((cx - 120, FLOOR_TOP - 40, cx + 120, FLOOR_TOP + 120), fill=(255, 236, 190, 34))
    img.alpha_composite(light.filter(ImageFilter.GaussianBlur(28)))
    shadow = Image.new('RGBA', img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rectangle((LEFT, FLOOR_TOP - 12, RIGHT, FLOOR_TOP - 6), fill=(40, 20, 10, 50))   # under the wainscot
    img.alpha_composite(shadow)


def draw():
    img = Image.new('RGBA', (W * T, H * T), VOID)
    above = Image.new('RGBA', (W * T, H * T), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    floor(d)
    back_wall(d)
    runner(d)
    back_door(d, above)
    road_map(d)
    notice_board(d)
    shoji(d)
    booth(d)
    bench(d)
    umbrella_stand(d)
    luggage(d)
    front_wall(d)
    frame(d)
    room_light(img)
    d = ImageDraw.Draw(img)
    lanterns(d)
    for i, (x, y) in enumerate(PLANTS):
        plant(d, above, x * T + 16, (y + 1) * T - 2, i)
    # the lintel over the back door is in front of you as you walk out
    a = ImageDraw.Draw(above)
    return img, above


def write_map():
    old = {}
    if os.path.exists(MAP):
        with open(MAP) as f:
            old = json.load(f)
    data = {
        'id': 'kogane_gatehouse',
        'name': 'Kogane Gatehouse',
        'width': W, 'height': H, 'tile': T, 'indoor': True,
        'music': 'kogane_crossing',
        'ground': 'res://assets/overworld/route1_destinations/kogane_gatehouse_ground.png',
        'above': 'res://assets/overworld/route1_destinations/kogane_gatehouse_above.png',
        'blocked': grid(),
        'terrain': ['i' * W for _ in range(H)],
        'warps': [
            {'x': 8, 'y': 11, 'kind': 'step', 'to': 'route1_fork', 'spawn': 'from_kogane'},
            {'x': 9, 'y': 11, 'kind': 'step', 'to': 'route1_fork', 'spawn': 'from_kogane'},
            {'x': 8, 'y': 4, 'kind': 'door', 'dir': 'up', 'to': 'kogane_approach', 'spawn': 'entrance'},
            {'x': 9, 'y': 4, 'kind': 'door', 'dir': 'up', 'to': 'kogane_approach', 'spawn': 'entrance'},
        ],
        'spawns': {'entrance': [8, 10, 'up'], 'from_approach': [8, 5, 'down']},
        'signs': [{'id': 'kogane_gate_road_map', 'cells': [list(c) for c in MAP_SCROLL]},
                  {'id': 'kogane_gate_notices', 'cells': [list(c) for c in NOTICE]}],
        'npcs': old.get('npcs') or [
            {'id': 'kogane_gatekeeper', 'sprite': 'kogane_gate', 'x': GUARD[0], 'y': GUARD[1], 'facing': 'down', 'move': 'still'},
            {'id': 'gate_traveller', 'sprite': 'kogane_farmer', 'x': 13, 'y': 6, 'facing': 'down', 'move': 'look'},
            {'id': 'gate_porter', 'sprite': 'kogane_jogger', 'x': 12, 'y': 8, 'facing': 'left', 'move': 'wander', 'radius': 1},
        ],
        'counters': [list(c) for c in COUNTER[1:2]],
    }
    with open(MAP, 'w') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    return data


def preview(img, above):
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    out = img.copy()
    pdir = os.path.join(ROOT, 'assets', 'overworld', 'people')
    for sprite, (x, y) in (('kogane_gate', GUARD), ('kogane_farmer', (13, 6)), ('kogane_jogger', (12, 8))):
        p = os.path.join(pdir, sprite + '.png')
        if os.path.exists(p):
            s = Image.open(p).convert('RGBA').crop((0, 0, 32, 48))
            out.alpha_composite(s, (x * T, y * T - 16))
    out.alpha_composite(above)
    out = out.resize((out.width * 2, out.height * 2), Image.NEAREST)
    out.save(PREVIEW)


# extra pieces from tools/room_decor.py: (name, centre x in cells, bottom row) and the cells they make solid
DECOR = [('bench_long', 4.0, 9), ('suitcases', 14.5, 6), ('flower_pot', 2.5, 9)]
DECOR_SOLID = [(3, 9), (4, 9), (14, 6)]


def main():
    img, above = draw()
    room_decor.dress(img, above, DECOR)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, 'kogane_gatehouse_ground.png'))
    above.save(os.path.join(OUT, 'kogane_gatehouse_above.png'))
    write_map()
    room_decor.block_cells(MAP, DECOR_SOLID)
    preview(img, above)
    print('wrote kogane_gatehouse')


if __name__ == '__main__':
    main()
