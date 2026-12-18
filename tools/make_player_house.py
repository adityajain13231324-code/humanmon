"""Your house, downstairs (house_1f): a detailed redraw of the room where Mom says good morning.

    python tools/make_player_house.py

Keeps the room exactly as it plays (12 x 9 tiles, the same furniture cells, doors, signs and Mom's spots) and only
redraws it: papered walls with a wooden dado and family photos, a window with curtains, the kitchen with tiles,
cupboards, a kettle and a fruit bowl, the fridge with drawings on it, the stairs up to your room, a rug, the sofa,
the dining table laid for breakfast, big pot plants, and a coat stand by the door. The floor lamp that used to stand
on a walkable tile now has its own side table in the corner (one tile more is blocked: 1, 6).

Writes assets/overworld/interiors/house_1f_ground.png and house_1f_above.png (what stands in front of you) and
updates the walk grid in data/maps/house_1f.json. Original, no outside material.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng, INK

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 32
W, H = 12, 9
OUT = os.path.join(ROOT, 'assets', 'overworld', 'interiors')
MAP = os.path.join(ROOT, 'data', 'maps', 'house_1f.json')

WALL = [hexc('c8b08a'), hexc('dcc8a0'), hexc('ecdcb8'), hexc('f6ecd2')]
WOOD = [hexc('4a2c1a'), hexc('6e4226'), hexc('8e5a32'), hexc('ae7640'), hexc('c89456')]
FLOOR = [hexc('7a4c2c'), hexc('966038'), hexc('aa7244'), hexc('be8650')]
RED = [hexc('6a2228'), hexc('9a3438'), hexc('c44a48'), hexc('e07468')]
BLUE = [hexc('2a3a6a'), hexc('3c5a9a'), hexc('5a7ec4'), hexc('8aaee0')]
GREEN = [hexc('1e4a28'), hexc('2e6a34'), hexc('4a9040'), hexc('78bc5a')]
WHITE = [hexc('a8b0b8'), hexc('d0d6dc'), hexc('eef2f4'), hexc('ffffff')]
TILE = [hexc('7aa8b0'), hexc('a8d0d4'), hexc('d4ecec')]


def box(d, x, y, w, h, pal, outline=True):
    """A shaded block: light top edge, dark bottom edge, ink outline."""
    rect(d, x, y, w, h, pal[2])
    hline(d, x + 1, y + 1, w - 2, pal[3])
    hline(d, x + 1, y + h - 2, w - 2, pal[1])
    if outline:
        d.rectangle([x, y, x + w - 1, y + h - 1], outline=INK)


def shadow(img, x, y, w, h, alpha=70, blur=2):
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).ellipse([x, y, x + w, y + h], fill=(30, 20, 10, alpha))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(blur)))


def floor(img):
    d = ImageDraw.Draw(img)
    r = rng('house_floor')
    for y in range(2 * T, H * T, 12):            # planks 12 px tall, staggered joints
        x0 = -r.randrange(0, 60)
        while x0 < W * T:
            pw = 56 + r.randrange(0, 48)
            c = FLOOR[1 + r.randrange(3)]
            rect(d, x0, y, pw, 12, c)
            hline(d, x0, y, pw, shade(c, 1.12))
            hline(d, x0, y + 11, pw, FLOOR[0])
            vline(d, x0, y, 12, FLOOR[0])
            for _ in range(2):                    # grain
                gx = x0 + r.randrange(4, pw - 8)
                hline(d, gx, y + r.randrange(3, 9), r.randrange(6, 16), shade(c, 0.9))
            x0 += pw
    # sunlight from the window falls across the floor
    sun = new(img.width, img.height)
    ImageDraw.Draw(sun).polygon([(96, 64), (160, 64), (230, 200), (130, 200)], fill=(255, 240, 190, 38))
    img.alpha_composite(sun.filter(ImageFilter.GaussianBlur(3)))


def back_wall(img):
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, W * T, 2 * T, WALL[2])
    for x in range(0, W * T, 16):                 # wallpaper: soft stripes with little diamonds
        vline(d, x, 0, 46, WALL[1])
        for y in range(6, 46, 12):
            d.point((x + 8, y), fill=WALL[0])
            d.point((x + 7, y + 1), fill=WALL[1])
            d.point((x + 9, y + 1), fill=WALL[1])
    rect(d, 0, 0, W * T, 4, WOOD[1])               # crown moulding
    hline(d, 0, 4, W * T, WOOD[3])
    rect(d, 0, 46, W * T, 18, WOOD[2])             # wooden dado
    hline(d, 0, 46, W * T, WOOD[4])
    hline(d, 0, 47, W * T, WOOD[3])
    for x in range(0, W * T, 24):
        vline(d, x, 49, 13, WOOD[1])
    hline(d, 0, 62, W * T, WOOD[0])
    hline(d, 0, 63, W * T, INK)


def window(img, x, y):
    d = ImageDraw.Draw(img)
    rect(d, x - 3, y - 3, 70, 42, WOOD[1])
    rect(d, x, y, 64, 36, hexc('9fd0f0'))
    for k in range(0, 36, 2):
        hline(d, x, y + k, 64, mix(hexc('bfe4fa'), hexc('8ac0e8'), k / 36))
    ellipse(d, x + 8, y + 18, 20, 10, WHITE[3])    # a cloud and the hill outside
    d.polygon([(x, y + 36), (x + 30, y + 26), (x + 64, y + 30), (x + 64, y + 36)], fill=GREEN[2])
    vline(d, x + 32, y, 36, WOOD[2])
    hline(d, x, y + 17, 64, WOOD[2])
    rect(d, x - 6, y + 36, 76, 5, WOOD[3])         # sill with a little plant
    hline(d, x - 6, y + 36, 76, WOOD[4])
    rect(d, x + 48, y + 30, 8, 7, RED[2])
    ellipse(d, x + 45, y + 22, 14, 10, GREEN[2])
    for side in (-1, 1):                           # curtains
        cx = x - 10 if side < 0 else x + 58
        for k in range(16):
            vline(d, cx + k, y - 4, 44 - abs(k - 8) // 3, RED[2] if k % 4 else RED[1])
        hline(d, cx, y - 4, 16, RED[3])
    rect(d, x - 14, y - 7, 92, 3, WOOD[0])          # curtain rod


def frames(img):
    d = ImageDraw.Draw(img)
    r = rng('frames')
    for (x, y, w, h, pal) in ((8, 10, 18, 14, BLUE), (32, 8, 14, 18, GREEN), (50, 12, 20, 13, RED)):
        rect(d, x, y, w, h, WOOD[1])
        rect(d, x + 2, y + 2, w - 4, h - 4, pal[3])
        ellipse(d, x + 3, y + h - 8, w - 6, 6, pal[1])
        ellipse(d, x + w // 2 - 2, y + 4, 4, 4, hexc('f0c8a0'))   # a face in each photo
    # a clock over the kitchen
    ellipse(d, 270, 8, 22, 22, WOOD[1])
    ellipse(d, 272, 10, 18, 18, WHITE[3])
    vline(d, 281, 12, 7, INK)
    hline(d, 281, 19, 5, INK)
    # a calendar by the fridge
    rect(d, 312, 14, 14, 18, WHITE[3])
    rect(d, 312, 14, 14, 5, RED[2])
    for k in range(3):
        hline(d, 314, 22 + k * 3, 10, WHITE[0])


def tv(img, above):
    d = ImageDraw.Draw(img)
    shadow(img, 34, 84, 60, 12)
    box(d, 34, 68, 60, 22, WOOD)                    # low cabinet
    for k in (0, 1):
        rect(d, 38 + k * 28, 74, 24, 12, WOOD[1])
        rect(d, 48 + k * 28, 79, 4, 2, WOOD[4])
    rect(d, 40, 40, 48, 30, INK)                     # the TV, with a game on it
    rect(d, 43, 43, 42, 22, hexc('3a7ad8'))
    rect(d, 43, 57, 42, 8, hexc('5ac85a'))
    rect(d, 60, 51, 6, 6, hexc('f0d040'))
    rect(d, 60, 70, 8, 4, INK)
    rect(d, 72, 74, 16, 6, hexc('3a3a44'))           # console
    ellipse(d, 36, 56, 10, 14, GREEN[2])             # a little plant on the cabinet
    rect(d, 38, 64, 6, 5, RED[1])


def bookshelf(img, above):
    d = ImageDraw.Draw(img)
    x, y, w, h = 160, 22, 62, 72
    shadow(img, x, y + h - 8, w, 12)
    box(d, x, y, w, h, WOOD)
    r = rng('books')
    for row in range(4):
        sy = y + 6 + row * 16
        rect(d, x + 4, sy, w - 8, 13, WOOD[0])
        bx = x + 5
        while bx < x + w - 8:
            bw = r.randrange(3, 6)
            bh = r.randrange(8, 13)
            pal = [RED, BLUE, GREEN, WOOD, WHITE][r.randrange(5)]
            rect(d, bx, sy + 13 - bh, bw, bh, pal[2])
            vline(d, bx, sy + 13 - bh, bh, pal[3])
            bx += bw + 1
        hline(d, x + 3, sy + 13, w - 6, WOOD[3])


def kitchen(img, above):
    d = ImageDraw.Draw(img)
    x0, x1 = 224, 320
    rect(d, x0, 20, x1 - x0, 44, TILE[2])            # tiled backsplash
    for yy in range(20, 64, 8):
        hline(d, x0, yy, x1 - x0, TILE[1])
        for xx in range(x0 + (yy // 8 % 2) * 4, x1, 8):
            vline(d, xx, yy, 8, TILE[1])
    box(d, x0, 8, x1 - x0, 16, WOOD)                 # upper cupboards
    for k in range(3):
        rect(d, x0 + 4 + k * 32, 11, 26, 10, WOOD[3])
        rect(d, x0 + 26 + k * 32, 15, 2, 3, WOOD[0])
    shadow(img, x0, 88, x1 - x0, 10)
    box(d, x0, 60, x1 - x0, 32, WHITE)               # the counter
    rect(d, x0, 60, x1 - x0, 6, hexc('8a8a94'))
    hline(d, x0, 60, x1 - x0, hexc('b8b8c4'))
    for k in range(3):
        rect(d, x0 + 4 + k * 32, 70, 26, 18, WHITE[1])
        rect(d, x0 + 15 + k * 32, 72, 4, 2, WOOD[1])
    rect(d, x0 + 8, 54, 22, 8, hexc('9aa4ac'))       # sink and tap
    vline(d, x0 + 19, 44, 10, hexc('6a747c'))
    hline(d, x0 + 19, 44, 5, hexc('6a747c'))
    for k in range(2):                               # stove rings and a kettle
        ellipse(d, x0 + 46 + k * 14, 56, 11, 6, INK)
    ellipse(d, x0 + 46, 44, 14, 12, RED[2])
    rect(d, x0 + 51, 41, 4, 3, INK)
    ellipse(d, x0 + 74, 52, 18, 8, WOOD[3])          # fruit bowl
    ellipse(d, x0 + 76, 47, 6, 6, RED[2])
    ellipse(d, x0 + 82, 46, 6, 6, hexc('f0a030'))
    ellipse(d, x0 + 79, 44, 5, 5, GREEN[3])


def fridge(img, above):
    d = ImageDraw.Draw(img)
    x, y = 322, 18
    shadow(img, x, y + 68, 28, 10)
    box(d, x, y, 28, 74, WHITE)
    hline(d, x + 1, y + 26, 26, WHITE[0])
    rect(d, x + 22, y + 8, 2, 12, WHITE[0])
    rect(d, x + 22, y + 32, 2, 16, WHITE[0])
    rect(d, x + 4, y + 34, 12, 10, hexc('f8f0a0'))   # a crayon drawing of you and your starter
    d.point((x + 7, y + 38), fill=RED[2])
    d.point((x + 12, y + 39), fill=BLUE[2])
    for (mx, my, c) in ((x + 6, y + 6, RED[2]), (x + 14, y + 12, BLUE[2]), (x + 8, y + 52, GREEN[2])):
        rect(d, mx, my, 4, 4, c)


def stairs(img, above):
    d = ImageDraw.Draw(img)
    x = 354
    rect(d, x - 2, 0, 32, 96, WOOD[0])                # the stairwell
    for k in range(7):                                # steps going up into the back wall, lighter treads
        sy = 84 - k * 13
        rect(d, x, sy, 28, 13, WOOD[1])
        rect(d, x, sy, 28, 5, WOOD[4] if k % 2 == 0 else WOOD[3])
        hline(d, x, sy + 12, 28, INK)
    a = ImageDraw.Draw(above)
    vline(a, x - 2, 4, 92, INK)                       # banister in front, with spindles
    vline(a, x - 1, 4, 92, WOOD[3])
    for k in range(7):
        vline(a, x + 3, 10 + k * 13, 11, WOOD[2])
    hline(a, x - 2, 4, 8, WOOD[4])


def rug(img):
    d = ImageDraw.Draw(img)
    x, y, w, h = 92, 130, 140, 82
    rect(d, x, y, w, h, BLUE[1])
    d.rectangle([x + 4, y + 4, x + w - 5, y + h - 5], outline=hexc('e8d8a0'), width=2)
    d.rectangle([x + 10, y + 10, x + w - 11, y + h - 11], outline=BLUE[3])
    for (cx, cy) in ((x + w // 2, y + h // 2),):
        d.polygon([(cx, cy - 16), (cx + 26, cy), (cx, cy + 16), (cx - 26, cy)], fill=BLUE[2], outline=hexc('e8d8a0'))
    for k in range(x, x + w, 6):                       # fringe
        vline(d, k, y - 3, 3, hexc('e8d8a0'))
        vline(d, k, y + h, 3, hexc('e8d8a0'))


def sofa(img, above):
    d = ImageDraw.Draw(img)
    x, y = 66, 184                                      # cells 2..5 on row 6, seen from behind
    shadow(img, x, y + 22, 124, 14, 90)
    box(d, x, y, 124, 30, RED)
    box(d, x - 4, y + 2, 10, 28, RED)
    box(d, x + 118, y + 2, 10, 28, RED)
    for k in range(3):
        rect(d, x + 8 + k * 38, y + 4, 34, 10, RED[3])
    rect(d, x + 82, y - 2, 30, 14, hexc('e8c860'))      # a folded throw
    for k in range(0, 30, 4):
        vline(d, x + 82 + k, y - 2, 14, hexc('c8a040'))


def side_table(img, above):
    d = ImageDraw.Draw(img)
    x, y = 36, 196                                      # cell (1, 6): a little table with the lamp
    shadow(img, x, y + 22, 26, 8)
    box(d, x, y + 8, 24, 18, WOOD)
    a = ImageDraw.Draw(above)
    vline(a, x + 12, y - 22, 30, WOOD[0])
    a.polygon([(x + 3, y - 22), (x + 21, y - 22), (x + 17, y - 36), (x + 7, y - 36)], fill=hexc('f4e4b0'), outline=INK)
    glow = new(img.width, img.height)
    ImageDraw.Draw(glow).ellipse([x - 20, y - 50, x + 44, y + 10], fill=(255, 230, 160, 40))
    above.alpha_composite(glow.filter(ImageFilter.GaussianBlur(8)))


def dining(img, above):
    d = ImageDraw.Draw(img)
    x, y = 256, 122                                     # the table on cells 8..9, rows 4..5
    shadow(img, x, y + 50, 64, 12, 90)
    box(d, x, y, 64, 52, WOOD)
    rect(d, x + 6, y + 4, 52, 40, WHITE[3])             # tablecloth with a check border
    for k in range(x + 6, x + 58, 6):
        rect(d, k, y + 4, 3, 3, RED[2])
        rect(d, k, y + 41, 3, 3, RED[2])
    for (px, py) in ((x + 12, y + 12), (x + 40, y + 12), (x + 26, y + 30)):
        ellipse(d, px, py, 12, 7, WHITE[1])
        ellipse(d, px + 3, py + 2, 6, 3, hexc('f0c040'))   # breakfast
    ellipse(d, x + 28, y + 6, 8, 10, BLUE[2])            # a vase of flowers
    for (fx, fy, c) in ((x + 27, y + 2, RED[3]), (x + 33, y + 1, hexc('f0d040')), (x + 30, y - 2, WHITE[3])):
        ellipse(d, fx, fy, 5, 5, c)
    a = ImageDraw.Draw(above)
    for cx in (232, 330):                                # chairs on cells (7, 5) and (10, 5); their backs stand up
        shadow(img, cx - 2, 184, 24, 8)
        vline(d, cx + 2, 180, 12, INK)
        vline(d, cx + 17, 180, 12, INK)
        box(d, cx, 166, 20, 16, [WOOD[0], WOOD[0], WOOD[1], WOOD[2]])
        a.rectangle([cx, 138, cx + 19, 145], fill=WOOD[1], outline=INK)
        a.rectangle([cx, 138, cx + 3, 168], fill=WOOD[1], outline=INK)
        a.rectangle([cx + 16, 138, cx + 19, 168], fill=WOOD[1], outline=INK)
        hline(a, cx + 1, 139, 18, WOOD[3])


def plant(img, above, cx, bottom):
    d = ImageDraw.Draw(img)
    shadow(img, cx - 14, bottom - 6, 28, 8)
    d.polygon([(cx - 11, bottom - 18), (cx + 11, bottom - 18), (cx + 8, bottom), (cx - 8, bottom)], fill=hexc('c0603a'), outline=INK)
    hline(d, cx - 11, bottom - 18, 22, hexc('e08a5a'))
    a = ImageDraw.Draw(above)
    r = rng('plant', cx)
    for _ in range(16):
        lx, ly = cx + r.randrange(-16, 12), bottom - 50 + r.randrange(0, 30)
        ellipse(a, lx, ly, 10, 8, GREEN[1 + r.randrange(3)])
        d.point((lx + 4, ly + 2), fill=GREEN[3])


def coat_stand(img, above):
    d = ImageDraw.Draw(img)
    cx = 7 * T + 16
    shadow(img, cx - 10, 8 * T + 24, 20, 6)
    rect(d, cx - 8, 8 * T + 24, 16, 4, WOOD[0])
    a = ImageDraw.Draw(above)
    vline(a, cx, 7 * T + 4, 54, WOOD[1])
    vline(a, cx + 1, 7 * T + 4, 54, WOOD[3])
    a.polygon([(cx - 9, 7 * T + 10), (cx + 2, 7 * T + 6), (cx + 1, 7 * T + 40), (cx - 10, 7 * T + 36)], fill=BLUE[2], outline=INK)
    ellipse(a, cx - 6, 7 * T - 2, 14, 8, RED[2])          # a cap on the hook (yours)
    rect(a, cx + 4, 7 * T + 26, 4, 26, hexc('3a3a44'))     # an umbrella leaning on it


def mats(img):
    d = ImageDraw.Draw(img)
    rect(d, 5 * T + 2, 8 * T + 6, 60, 24, INK)
    rect(d, 5 * T + 3, 8 * T + 7, 58, 22, hexc('b05a3c'))
    for k in range(5 * T + 6, 5 * T + 60, 4):
        vline(d, k, 8 * T + 9, 18, hexc('9a4a30'))
    rect(d, 9 * T + 4, 8 * T + 10, 22, 14, WOOD[1])          # a shoe rack with your shoes and Mom's
    rect(d, 9 * T + 6, 8 * T + 12, 7, 4, RED[2])
    rect(d, 9 * T + 15, 8 * T + 12, 7, 4, BLUE[2])


def main():
    img = new(W * T, H * T, (0, 0, 0, 255))
    above = new(W * T, H * T)
    floor(img)
    back_wall(img)
    window(img, 104, 8)
    frames(img)
    rug(img)
    tv(img, above)
    bookshelf(img, above)
    kitchen(img, above)
    fridge(img, above)
    stairs(img, above)
    dining(img, above)
    sofa(img, above)
    side_table(img, above)
    plant(img, above, 16, 8 * T - 2)
    plant(img, above, 11 * T + 16, 8 * T - 2)
    mats(img)
    coat_stand(img, above)
    d = ImageDraw.Draw(img)
    vline(d, 0, 0, H * T, INK)
    vline(d, W * T - 1, 0, H * T, INK)
    img.save(os.path.join(OUT, 'house_1f_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'house_1f_above.png'), optimize=True)
    m = json.load(open(MAP, encoding='utf-8'))
    rows = [list(r) for r in m['blocked']]
    rows[6][1] = '#'          # the side table and lamp
    rows[8][9] = '#'          # the shoe rack
    m['blocked'] = [''.join(r) for r in rows]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(m, f, indent=1, ensure_ascii=False)
        f.write('\n')
    print('drew house_1f')


if __name__ == '__main__':
    main()
