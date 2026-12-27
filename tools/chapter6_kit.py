"""The Chapter 6 art kit: the Echo Archive above the Hopewell Library and the Silent Stacks, drawn once as pictures.

    python tools/chapter6_kit.py          # writes every prop and tile, plus a contact sheet

Writes:
  assets/overworld/kit/chapter6/props/<name>.png    tall shelves, floating shelves, lecterns, reading lamps, the page
                                                    storm (STILL), the Silent Stacks door, blank-book shelves...
  assets/overworld/kit/chapter6/tiles/<name>.png    32x32 ground: marble, the red runner, wood, loose pages (the
                                                    Archive's "tall grass"), the starry gap (STEP), the dark reading
                                                    room, walls of books, the Stacks' pale floor
  tools/preview/chapter6_kit.png                    every piece on one sheet, for checking by eye

Same style rules as the Chapter 2 to 5 kits: light from the top left, a dark outline, three to five tones per
material. The Archive is warm cream marble, red carpet and brown shelves under golden lamps; yellow means the Mind
Stone (ECHO, the Warden's light). The Silent Stacks are the same room with every colour drained to white.
"""
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter2_kit as k2
from chapter2_kit import ramp, bevel, noise_fill
from chapter2_kit import TIMBER, BRASS, STONE
from pixelart import hexc, shade, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter6')
T = 32
INK = k2.INK

# ------------------------------------------------------------------ palettes (dark -> light)
MARBLE = ramp('6a5e4e', '9a8c76', 'c8b89c', 'e2d6bc', 'f6eedc')
CARPET = ramp('3a0e14', '5e1a22', '8a2a30', 'b04448', 'd27a70')
WOOD = ramp('2e1c12', '4e301c', '6e4628', '925e34', 'b67e4c')
PAPER = ramp('8a7e66', 'b0a488', 'd4c8a8', 'ece2c6', 'fff8e6')
VOID = ramp('06060e', '0e0e22', '1c1a3c', '34306a', '8a84d0')
DARK = ramp('0c0a10', '16131c', '201c28', '2c2836', '3c3648')
BLANK = ramp('8c8c96', 'b4b4bc', 'd6d6dc', 'ececf0', 'ffffff')
MIND = ramp('6a4a00', 'a87808', 'e0b020', 'f8d860', 'fff4b0')    # the Mind Stone's yellow
BOOKS = [hexc('a03a3a'), hexc('3a5aa0'), hexc('3a8a4a'), hexc('c09a3a'), hexc('6a3a8a'), hexc('2e6e74')]


def save(img, kind, name):
    path = os.path.join(KIT, kind, name + '.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def prop(name):
    return Image.open(os.path.join(KIT, 'props', name + '.png')).convert('RGBA')


def tile(name):
    return Image.open(os.path.join(KIT, 'tiles', name + '.png')).convert('RGBA')


def glow(img, cx, cy, rad, rgb, peak=110, steps=7):
    lay = new(img.width, img.height)
    d = ImageDraw.Draw(lay)
    for k in range(steps, 0, -1):
        r = rad * k / steps
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=tuple(rgb[:3]) + (int(peak / steps),))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(2)))


def book_ramp(c):
    return [shade(c, 0.45), shade(c, 0.7), c, shade(c, 1.25), shade(c, 1.5)]


# ================================================================== tiles (32 x 32)

def tile_marble(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, MARBLE[3], MARBLE[2], MARBLE[4], 'marble%d' % seed, 0.05)
    r = rng('vein', seed)
    x, y = r.randint(0, 31), 0
    while y < T:
        d.point((x, y), fill=MARBLE[2])
        x = max(0, min(31, x + r.choice((-1, 0, 1))))
        y += 1
    hline(d, 0, 31, T, MARBLE[1])
    vline(d, 31, 0, T, MARBLE[1])
    hline(d, 0, 0, T, MARBLE[4])
    return img


def tile_carpet(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, CARPET[2], CARPET[1], CARPET[3], 'carpet%d' % seed, 0.06)
    for y in range(4, T, 8):
        for x in range(4, T, 8):
            d.point((x, y), fill=MIND[2])
    return img


def tile_wood(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, WOOD[3])
    for y in range(0, T, 8):
        hline(d, 0, y, T, WOOD[2])
        hline(d, 0, y + 1, T, WOOD[4])
        off = (y * 7 + seed * 11) % 24 + 4
        vline(d, off, y, 8, WOOD[2])
    return img


def tile_pages(seed=0):
    """Loose pages drifted ankle-deep: the Archive's 'tall grass', where wild heroes hide."""
    img = tile_marble(seed)
    d = ImageDraw.Draw(img)
    r = rng('pages', seed)
    for _ in range(6):
        x, y = r.randint(0, 22), r.randint(0, 24)
        w, h = r.randint(8, 11), r.randint(6, 9)
        d.polygon([(x, y + 2), (x + w, y), (x + w + 1, y + h), (x + 1, y + h + 1)], fill=PAPER[3], outline=PAPER[1])
        hline(d, x + 2, y + 3, w - 4, PAPER[1])
        hline(d, x + 2, y + 5, w - 5, PAPER[1])
    return img


def tile_void(seed=0):
    """The starry gap between floating shelves (STEP blinks you over)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, VOID[1])
    r = rng('void', seed)
    for _ in range(8):
        d.point((r.randint(0, 31), r.randint(0, 31)), fill=VOID[3])
    for _ in range(2):
        d.point((r.randint(0, 31), r.randint(0, 31)), fill=VOID[4])
    return img


def tile_dark(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, DARK[1], DARK[0], DARK[2], 'dark%d' % seed, 0.06)
    hline(d, 0, 31, T, DARK[0])
    return img


def tile_shelfwall(seed=0):
    """A wall of books, floor to ceiling (blocked)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, WOOD[1])
    r = rng('wall', seed)
    for shelf_y in (2, 17):
        x = 1
        while x < 31:
            w = r.randint(2, 4)
            c = BOOKS[r.randrange(len(BOOKS))]
            h = r.randint(10, 13)
            rect(d, x, shelf_y + 13 - h, w, h, c)
            vline(d, x, shelf_y + 13 - h, h, shade(c, 1.3))
            x += w + 1
        hline(d, 0, shelf_y + 13, T, WOOD[3])
        hline(d, 0, shelf_y + 14, T, WOOD[0])
    return img


def tile_blankwall(seed=0):
    """The Silent Stacks' wall: every book white and empty."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, BLANK[1])
    r = rng('bwall', seed)
    for shelf_y in (2, 17):
        x = 1
        while x < 31:
            w = r.randint(2, 4)
            h = r.randint(10, 13)
            rect(d, x, shelf_y + 13 - h, w, h, BLANK[3 + r.randrange(2)])
            vline(d, x + w - 1, shelf_y + 13 - h, h, BLANK[2])
            x += w + 1
        hline(d, 0, shelf_y + 13, T, BLANK[4])
        hline(d, 0, shelf_y + 14, T, BLANK[0])
    return img


def tile_stack_floor(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, BLANK[3], BLANK[2], BLANK[4], 'sf%d' % seed, 0.04)
    hline(d, 0, 31, T, BLANK[2])
    vline(d, 31, 0, T, BLANK[2])
    return img


TILES = {}
for _i in range(3):
    TILES['marble_%d' % _i] = (lambda s: (lambda: tile_marble(s)))(_i)
    TILES['pages_%d' % _i] = (lambda s: (lambda: tile_pages(s)))(_i)
    TILES['shelfwall_%d' % _i] = (lambda s: (lambda: tile_shelfwall(s)))(_i)
for _i in range(2):
    TILES['carpet_%d' % _i] = (lambda s: (lambda: tile_carpet(s)))(_i)
    TILES['wood_%d' % _i] = (lambda s: (lambda: tile_wood(s)))(_i)
    TILES['void_%d' % _i] = (lambda s: (lambda: tile_void(s)))(_i)
    TILES['dark_%d' % _i] = (lambda s: (lambda: tile_dark(s)))(_i)
    TILES['blankwall_%d' % _i] = (lambda s: (lambda: tile_blankwall(s)))(_i)
    TILES['stackfloor_%d' % _i] = (lambda s: (lambda: tile_stack_floor(s)))(_i)


# ================================================================== props

def tall_shelf(seed=0, blank=False, w=64, h=96):
    """A free-standing bookcase seen from the front, two tiles wide and three tall."""
    img = new(w, h)
    d = ImageDraw.Draw(img)
    frame = book_ramp(hexc('e8e8ee')) if blank else WOOD
    bevel(d, 0, 0, w, h, frame)
    r = rng('shelf', seed, blank)
    for sy in range(6, h - 8, 22):
        rect(d, 3, sy, w - 6, 18, shade(frame[1], 0.7))
        x = 4
        while x < w - 6:
            bw = r.randint(3, 6)
            bh = r.randint(12, 17)
            c = BLANK[3 + r.randrange(2)] if blank else BOOKS[r.randrange(len(BOOKS))]
            if r.random() < 0.12:
                d.polygon([(x, sy + 17), (x + 3, sy + 17), (x + 9, sy + 5), (x + 6, sy + 4)], fill=c)
                x += 9
                continue
            rect(d, x, sy + 18 - bh, bw, bh, c)
            vline(d, x, sy + 18 - bh, bh, shade(c, 1.3) if not blank else BLANK[4])
            if not blank and bw >= 4:
                hline(d, x + 1, sy + 18 - bh + 3, bw - 2, MIND[3])
            x += bw + 1
        hline(d, 2, sy + 18, w - 4, frame[3])
    return outline(img, INK)


def float_shelf(seed=0):
    """A short bookcase hanging in the starry dark, a soft yellow glow under it."""
    img = new(64, 72)
    sh = tall_shelf(seed + 5, w=64, h=48)
    img.alpha_composite(sh, (0, 0))
    d = ImageDraw.Draw(img)
    for k, a in enumerate((90, 60, 30)):
        ellipse(d, 10 - k * 2, 56 + k * 2, 44 + k * 4, 6, MIND[2][:3] + (a,))
    return img


def lectern():
    img = new(32, 48)
    d = ImageDraw.Draw(img)
    bevel(d, 12, 20, 8, 24, WOOD)
    bevel(d, 6, 40, 20, 6, WOOD)
    d.polygon([(2, 14), (30, 10), (30, 20), (2, 24)], fill=WOOD[2], outline=INK)
    d.polygon([(5, 13), (16, 11), (16, 18), (5, 20)], fill=PAPER[4])
    d.polygon([(16, 11), (27, 10), (27, 17), (16, 18)], fill=PAPER[3])
    for y in (14, 16):
        hline(d, 7, y, 7, PAPER[1])
        hline(d, 18, y - 1, 7, PAPER[1])
    return outline(img, INK)


def reading_desk():
    img = new(64, 48)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 10, 64, 16, WOOD)
    bevel(d, 4, 24, 6, 22, WOOD)
    bevel(d, 54, 24, 6, 22, WOOD)
    bevel(d, 8, 4, 18, 8, book_ramp(BOOKS[0]))
    d.polygon([(32, 12), (44, 8), (56, 12), (44, 14)], fill=PAPER[4], outline=INK)
    return outline(img, INK)


def reading_lamp(lit=True):
    img = new(32, 56)
    d = ImageDraw.Draw(img)
    bevel(d, 14, 18, 4, 34, BRASS)
    bevel(d, 8, 50, 16, 5, BRASS)
    shade_c = MIND if lit else book_ramp(hexc('6a6458'))
    d.polygon([(6, 18), (26, 18), (21, 6), (11, 6)], fill=shade_c[2], outline=INK)
    hline(d, 12, 8, 8, shade_c[3])
    img = outline(img, INK)
    if lit:
        glow(img, 16, 20, 14, MIND[3], peak=150)
    return img


def page_storm():
    """A whirl of pages that won't settle, 4 frames side by side (64 x 64 each). STILL holds it."""
    F = 64
    sheet = new(F * 4, F)
    for i in range(4):
        img = new(F, F)
        d = ImageDraw.Draw(img)
        r = rng('storm', i)
        ellipse(d, 6, 40, 52, 18, (220, 200, 120, 50))
        for k in range(14):
            ang = (k * 26 + i * 22) % 360
            import math
            rad = 8 + (k % 5) * 5
            cx = 32 + int(math.cos(math.radians(ang)) * rad)
            cy = 30 + int(math.sin(math.radians(ang)) * rad * 0.8) - (k % 3) * 2
            w, h = 7 + r.randint(0, 3), 5 + r.randint(0, 2)
            tilt = (k + i) % 3 - 1
            d.polygon([(cx, cy + tilt), (cx + w, cy - tilt), (cx + w, cy + h - tilt), (cx, cy + h + tilt)],
                      fill=PAPER[3 + (k % 2)], outline=PAPER[0])
            hline(d, cx + 2, cy + 2, w - 4, PAPER[1])
        sheet.alpha_composite(img, (i * F, 0))
    return sheet


def stacks_door(open_=False):
    """The door into the Silent Stacks: tall, white, with five empty page-shaped slots (filled when the pages come)."""
    w, h = 64, 96
    img = new(w, h)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 8, w - 1, h - 1], fill=STONE[2], outline=INK)
    d.pieslice([0, 0, w - 1, 40], 180, 360, fill=STONE[3], outline=INK)
    if open_:
        rect(d, 8, 18, w - 16, h - 18, BLANK[3])
        glow(img, w // 2, h - 20, 24, BLANK[4], peak=160)
        return img
    bevel(d, 8, 18, w // 2 - 8, h - 18, book_ramp(hexc('d8d6cc')))
    bevel(d, w // 2, 18, w // 2 - 8, h - 18, book_ramp(hexc('d8d6cc')))
    for k in range(5):
        x = 14 + (k % 3) * 14 + (7 if k >= 3 else 0)
        y = 30 + (k // 3) * 20
        rect(d, x, y, 9, 12, DARK[2])
        hline(d, x + 1, y + 1, 7, DARK[4])
    ellipse(d, w // 2 - 4, 66, 8, 8, MIND[2])
    return outline(img, INK)


def skylight_glow():
    img = new(128, 96)
    d = ImageDraw.Draw(img)
    for k in range(8, 0, -1):
        d.polygon([(64 - 10 - k * 6, 0), (64 + 10 + k * 6, 0), (64 + 26 + k * 8, 96), (64 - 26 - k * 8, 96)],
                  fill=(255, 248, 210, 10))
    return img.filter(ImageFilter.GaussianBlur(3))


def globe():
    img = new(32, 52)
    d = ImageDraw.Draw(img)
    bevel(d, 13, 32, 6, 16, WOOD)
    bevel(d, 6, 46, 20, 5, WOOD)
    ellipse(d, 3, 4, 26, 26, hexc('3a6aa0'))
    ellipse(d, 6, 6, 10, 8, hexc('5a9a5a'))
    ellipse(d, 16, 14, 9, 10, hexc('5a9a5a'))
    d.arc([1, 2, 31, 32], 200, 340, fill=BRASS[3])
    for x, y in ((10, 10), (14, 12), (12, 16), (18, 9), (20, 18), (16, 20)):
        d.point((x, y), fill=MIND[4])
    return outline(img, INK)


def book_pile(seed=0):
    img = new(32, 30)
    d = ImageDraw.Draw(img)
    r = rng('pile', seed)
    y = 24
    for k in range(5):
        c = BOOKS[r.randrange(len(BOOKS))]
        w = r.randint(18, 26)
        x = r.randint(1, 30 - w)
        bevel(d, x, y, w, 5, book_ramp(c))
        y -= 5
    return outline(img, INK)


def ink_sketch_page():
    """The hooded writer's Chapter 6 sketch: a blank page, a single line drawn across it (after the Echo Warden)."""
    g = new(48, 36)
    d = ImageDraw.Draw(g)
    ink = (30, 24, 60, 220)
    d.polygon([(6, 4), (40, 2), (42, 32), (8, 34)], outline=ink)
    d.line([(10, 20), (36, 18)], fill=ink)
    d.line([(36, 4), (40, 8)], fill=ink)
    return g


def make_props():
    return {
        'tall_shelf_a': tall_shelf(0), 'tall_shelf_b': tall_shelf(1), 'tall_shelf_c': tall_shelf(2),
        'blank_shelf_a': tall_shelf(0, blank=True), 'blank_shelf_b': tall_shelf(1, blank=True),
        'float_shelf_a': float_shelf(0), 'float_shelf_b': float_shelf(1),
        'lectern': lectern(), 'reading_desk': reading_desk(),
        'reading_lamp_lit': reading_lamp(True), 'reading_lamp_cold': reading_lamp(False),
        'page_storm': page_storm(),
        'stacks_door_shut': stacks_door(False), 'stacks_door_open': stacks_door(True),
        'skylight_glow': skylight_glow(), 'globe': globe(),
        'book_pile_a': book_pile(0), 'book_pile_b': book_pile(1),
        'ink_sketch_page': ink_sketch_page(),
    }


def contact_sheet(props, tiles):
    cols, cw, ch = 8, 170, 200
    items = list(props.items()) + list(tiles.items())
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new('RGBA', (cols * cw, rows * ch), (52, 48, 60, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, img) in enumerate(items):
        x, y = (i % cols) * cw, (i // cols) * ch
        pic = img.copy()
        pic.thumbnail((cw - 10, ch - 20))
        sheet.alpha_composite(pic, (x + 5, y + 5))
        d.text((x + 5, y + ch - 14), name, fill=(240, 240, 240))
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'chapter6_kit.png'))


def main():
    props = make_props()
    for name, img in props.items():
        save(img, 'props', name)
    tiles = {name: fn() for name, fn in TILES.items()}
    for name, img in tiles.items():
        save(img, 'tiles', name)
    contact_sheet(props, tiles)
    print('chapter 6 kit: %d props, %d tiles' % (len(props), len(tiles)))


if __name__ == '__main__':
    main()
