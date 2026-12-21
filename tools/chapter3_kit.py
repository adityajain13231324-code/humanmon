"""The Chapter 3 art kit: the North Rail and Clockspire, drawn once as separate pictures and placed by the map makers.

    python tools/chapter3_kit.py          # writes every tile and prop, plus a contact sheet

Writes:
  assets/overworld/kit/chapter3/tiles/<name>.png    32x32 textures (cobbles, rail ballast, shop floors, tower stone)
  assets/overworld/kit/chapter3/props/<name>.png    the clock tower, townhouses, the frozen fountain, rail pieces...
  assets/overworld/field/step_mark.png              the blue spark on the edge of a STEP gap (the Space Stone)
  assets/overworld/people/rail_cart.png             the runaway work cart as a map "person" you can talk to
  tools/preview/chapter3_kit.png                    every piece on one sheet, for checking by eye

The map makers (make_north_rail.py, make_clockspire.py, make_clockspire_rooms.py, make_stopped_tower.py) load these
with kit.prop(name) / kit.tile(name). Same style rules as the Chapter 2 kit (tools/chapter2_kit.py, whose drawing
helpers this reuses): light from the top left, a dark outline, three to five tones per material.

Clockspire is a city of honey-coloured sandstone, slate and verdigris copper, with brass everywhere. Time stopped
there at 4:17, so everything that should move (water, pigeons, the big clock's hands) has a "frozen" picture and a
"running" one, swapped by story overlays once the Clock Warden is beaten.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter2_kit as k2
from chapter2_kit import ramp, bevel, noise_fill, shade_box, window, round_window, door, hanging_sign, shingle_roof
from chapter2_kit import SLATE, TEAL, RUST, STONE, ROCK, PLANK, IRON, BRASS, GLASS, LEAF, LAMP, TIMBER, PLASTER, CLOTH_W
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, draw_text, text_width

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter3')
T = 32
INK = k2.INK

# ------------------------------------------------------------------ palettes (dark -> light)
SAND = ramp('5a4630', '8a6c48', 'b8946a', 'd8b88c', 'f0dcb4')         # Clockspire sandstone
BRICK = ramp('4a2018', '7a3626', 'a24c34', 'c46a4c', 'e09276')
COPPER = ramp('1e3e3a', '2e6a5e', '46927e', '6eb8a0', 'a8dcc6')       # verdigris roofs and domes
GRANITE = ramp('2a2c34', '464a56', '666b78', '8a909c', 'b4b9c2')
FROST = ramp('5a7c96', '86a8c2', 'b4d2e6', 'dcecf6', 'ffffff')         # time-frozen water and pigeons
WATER = ramp('1e4a7a', '2e6aa4', '4e92cc', '84bce8', 'c8e8fc')
BREAD = ramp('6a3a14', '9a5a24', 'c8843c', 'e8ac60', 'f8d494')
CREAM = ramp('a89a86', 'cfc2ac', 'e8dcc6', 'f6efe0', 'ffffff')
NAVY = ramp('16182e', '24284a', '363c6a', '505a92', '7a86c0')
SOOT = ramp('16141a', '24222a', '38343e', '524c58', '6e6874')


def save(img, kind, name):
    path = os.path.join(KIT, kind, name + '.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def prop(name):
    return Image.open(os.path.join(KIT, 'props', name + '.png')).convert('RGBA')


def tile(name):
    return Image.open(os.path.join(KIT, 'tiles', name + '.png')).convert('RGBA')


# ================================================================== tiles

def tile_cobble(seed=0, pal=SAND):
    """Rounded sandstone setts in staggered rows, worn smooth on top, dark mortar between."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, pal[0])
    r = rng('cob', seed, pal[2])
    for row in range(4):
        y = row * 8
        off = (row % 2) * 5 - 5
        x = off
        while x < T:
            w = r.randint(8, 12)
            base = mix(pal[3], pal[2], r.random() * 0.7)
            d.rounded_rectangle([x + 1, y + 1, x + w - 1, y + 7], radius=2, fill=base)
            hline(d, x + 2, y + 1, w - 4, shade(base, 1.14))
            d.point((x + 2, y + 2), fill=shade(base, 1.2))
            hline(d, x + 2, y + 7, w - 4, shade(base, 0.82))
            if r.random() < 0.25:
                d.point((x + r.randint(3, max(3, w - 3)), y + 4), fill=shade(base, 0.86))
            x += w
    return img


def tile_ballast(seed=0):
    """Rail ballast: packed grey gravel with a few rust-brown stones."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, GRANITE[2])
    r = rng('ballast', seed)
    for _ in range(70):
        x, y = r.randrange(T), r.randrange(T)
        c = [GRANITE[1], GRANITE[3], GRANITE[4], ROCK[3], GRANITE[2]][r.randrange(5)]
        ellipse(d, x, y, r.randint(2, 4), r.randint(2, 3), c)
        d.point((x, y), fill=shade(c, 1.15))
    return img


def tile_parquet(seed=0):
    """Herringbone parquet in honey oak (Tamsin's clock shop)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, PLANK[1])
    r = rng('parq', seed)
    for by in range(0, T, 8):
        for bx in range(0, T, 16):
            for half in (0, 1):
                tone = [PLANK[2], PLANK[3], mix(PLANK[2], PLANK[3], 0.5)][r.randrange(3)]
                x0 = bx + half * 8
                if (by // 8 + half) % 2 == 0:
                    rect(d, x0 + 1, by + 1, 7, 6, tone)
                    hline(d, x0 + 1, by + 1, 7, shade(tone, 1.12))
                else:
                    rect(d, x0 + 1, by + 1, 7, 6, shade(tone, 0.94))
                    vline(d, x0 + 1, by + 1, 6, shade(tone, 1.1))
    return img


def tile_checker(seed=0):
    """Black and cream bakery tiles with a little wear."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    for yy in range(2):
        for xx in range(2):
            c = CREAM[3] if (xx + yy + seed) % 2 == 0 else SOOT[3]
            rect(d, xx * 16, yy * 16, 16, 16, c)
            hline(d, xx * 16, yy * 16, 16, shade(c, 1.1))
            vline(d, xx * 16, yy * 16, 16, shade(c, 1.06))
            hline(d, xx * 16, yy * 16 + 15, 16, shade(c, 0.82))
            vline(d, xx * 16 + 15, yy * 16, 16, shade(c, 0.86))
    r = rng('chk', seed)
    for _ in range(5):
        d.point((r.randrange(T), r.randrange(T)), fill=CREAM[1])
    return img


def tile_tower(seed=0):
    """The Stopped Tower's floor: big dark slabs with brass seams, cold and clean."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, GRANITE[0])
    r = rng('twr', seed)
    for (sx, sy, w, h) in ((0, 0, 32, 16), (0, 16, 16, 16), (16, 16, 16, 16)) if seed % 2 == 0 else ((0, 0, 16, 32), (16, 0, 16, 16), (16, 16, 16, 16)):
        base = mix(GRANITE[2], GRANITE[1], r.random() * 0.5)
        rect(d, sx + 1, sy + 1, w - 1, h - 1, base)
        hline(d, sx + 1, sy + 1, w - 2, shade(base, 1.14))
        vline(d, sx + 1, sy + 1, h - 2, shade(base, 1.08))
        hline(d, sx + 1, sy + h - 1, w - 1, shade(base, 0.8))
        if r.random() < 0.3:
            d.line([(sx + 3, sy + 10), (sx + 8, sy + 6)], fill=shade(base, 0.85))
    hline(d, 0, 0, T, BRASS[1])
    vline(d, 0, 0, T, BRASS[1])
    d.point((0, 0), fill=BRASS[4])
    return img


def tile_tower_brass(seed=0):
    """A brass-ringed floor slab (the Clock Room's inlaid ring)."""
    img = tile_tower(seed + 7)
    d = ImageDraw.Draw(img)
    rect(d, 0, 14, T, 4, BRASS[2])
    hline(d, 0, 14, T, BRASS[4])
    hline(d, 0, 17, T, BRASS[1])
    for x in range(2, T, 8):
        d.point((x, 15), fill=BRASS[0])
    return img


def tile_brick(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, SAND[1])
    r = rng('brk', seed)
    for row in range(4):
        off = 0 if row % 2 == 0 else 8
        for x in range(-8 + off, T, 16):
            c = mix(BRICK[3], BRICK[2], r.random() * 0.7)
            rect(d, x + 1, row * 8 + 1, 15, 7, c)
            hline(d, x + 1, row * 8 + 1, 15, shade(c, 1.1))
            hline(d, x + 1, row * 8 + 7, 15, shade(c, 0.84))
    return img


def tile_plank_floor(seed=0):
    """Rough rail-crew planks (the North Rail's work platforms)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, PLANK[0])
    r = rng('rplank', seed)
    for k in range(4):
        tone = [PLANK[2], PLANK[3], mix(PLANK[2], PLANK[1], 0.3)][r.randrange(3)]
        rect(d, 0, k * 8 + 1, T, 6, tone)
        hline(d, 0, k * 8 + 1, T, shade(tone, 1.14))
        hline(d, 0, k * 8 + 6, T, shade(tone, 0.8))
        for nx in (3, 28):
            d.point((nx, k * 8 + 3), fill=IRON[1])
        if r.random() < 0.6:
            hline(d, r.randint(6, 18), k * 8 + 4, r.randint(3, 8), shade(tone, 0.86))
    return img


# ================================================================== rail pieces

def track(length_tiles=1, vertical=True, broken=False, seed=0):
    """A stretch of rail two cells wide: timber sleepers on ballast, two steel rails with bolted plates.
    broken=True leaves gaps in the sleepers and bends one rail (a span the ink has eaten)."""
    L = length_tiles * T
    W2 = 2 * T
    img = new(W2, L) if vertical else new(L, W2)
    d = ImageDraw.Draw(img)
    r = rng('track', seed, length_tiles, broken)
    # ballast bed
    bed = new(img.width, img.height)
    for y in range(0, img.height, T):
        for x in range(0, img.width, T):
            bed.alpha_composite(tile_ballast(seed + x + y), (x, y))
    if vertical:
        mask = new(img.width, img.height)
        ImageDraw.Draw(mask).rectangle([4, 0, W2 - 5, L - 1], fill=(255, 255, 255, 255))
    else:
        mask = new(img.width, img.height)
        ImageDraw.Draw(mask).rectangle([0, 4, L - 1, W2 - 5], fill=(255, 255, 255, 255))
    img.paste(bed, (0, 0), mask)
    d = ImageDraw.Draw(img)
    # sleepers every 10 px
    step = 10
    for k in range(3, L, step):
        if broken and r.random() < 0.45:
            continue
        tone = mix(TIMBER[2], TIMBER[3], r.random() * 0.6)
        if vertical:
            rect(d, 6, k, W2 - 12, 6, INK)
            rect(d, 7, k + 1, W2 - 14, 4, tone)
            hline(d, 7, k + 1, W2 - 14, shade(tone, 1.18))
        else:
            rect(d, k, 6, 6, W2 - 12, INK)
            rect(d, k + 1, 7, 4, W2 - 14, tone)
            vline(d, k + 1, 7, W2 - 14, shade(tone, 1.18))
    # rails
    for rx in (18, W2 - 22):
        if vertical:
            rect(d, rx - 1, 0, 6, L, INK)
            rect(d, rx, 0, 4, L, IRON[2])
            vline(d, rx, 0, L, IRON[4])
            vline(d, rx + 3, 0, L, IRON[1])
            for k in range(3, L, step):
                rect(d, rx - 2, k + 1, 8, 3, IRON[1])
        else:
            rect(d, 0, rx - 1, L, 6, INK)
            rect(d, 0, rx, L, 4, IRON[2])
            hline(d, 0, rx, L, IRON[4])
            hline(d, 0, rx + 3, L, IRON[1])
            for k in range(3, L, step):
                rect(d, k + 1, rx - 2, 3, 8, IRON[1])
    if broken:   # ink stains where the planks were eaten
        for _ in range(6):
            x, y = r.randrange(6, img.width - 10), r.randrange(4, img.height - 8)
            ellipse(d, x, y, r.randint(5, 9), r.randint(3, 5), k2.INK)
            d.point((x + 2, y + 1), fill=hexc('4a3e82'))
    return img


def trestle(width_tiles=2, height_px=86, broken=False, seed=0):
    """A timber trestle bridge seen from the front: a plank deck on cross-braced legs dropping into the gorge.
    Drawn as the bridge's face below the deck; broken=True snaps it in the middle (the span that fell)."""
    W = width_tiles * T
    img = new(W, height_px)
    d = ImageDraw.Draw(img)
    r = rng('trestle', seed, broken)
    legs = [4, W // 2 - 3, W - 10]
    for lx in legs:
        if broken and lx == W // 2 - 3:
            continue
        rect(d, lx, 6, 7, height_px - 6, INK)
        rect(d, lx + 1, 6, 5, height_px - 6, TIMBER[2])
        vline(d, lx + 1, 6, height_px - 6, TIMBER[4])
    for y0 in range(12, height_px - 10, 24):
        for (a, b) in zip(legs, legs[1:]):
            if broken and (a == legs[1] or b == legs[1]):
                continue
            d.line([(a + 3, y0), (b + 3, y0 + 22)], fill=INK, width=4)
            d.line([(a + 3, y0), (b + 3, y0 + 22)], fill=TIMBER[3], width=2)
            d.line([(b + 3, y0), (a + 3, y0 + 22)], fill=INK, width=4)
            d.line([(b + 3, y0), (a + 3, y0 + 22)], fill=TIMBER[2], width=2)
    if broken:
        # splintered ends hanging off each bank
        for (x0, dirn) in ((0, 1), (W, -1)):
            for k in range(4):
                y = 2 + k * 3
                ln = r.randint(8, 18)
                d.line([(x0, y), (x0 + dirn * ln, y + r.randint(2, 8))], fill=INK, width=3)
                d.line([(x0, y), (x0 + dirn * ln, y + r.randint(2, 8))], fill=TIMBER[3], width=1)
    else:
        rect(d, 0, 0, W, 8, INK)
        rect(d, 0, 1, W, 6, PLANK[2])
        hline(d, 0, 1, W, PLANK[4])
        for k in range(4, W, 9):
            vline(d, k, 1, 6, PLANK[1])
    return img


def bridge_deck(width_tiles=2, length_tiles=2, seed=0):
    """The new plank deck the crew lays over the gorge once the guide line is across (a story overlay)."""
    img = new(width_tiles * T + 8, length_tiles * T)
    d = ImageDraw.Draw(img)
    r = rng('bdeck', seed)
    for y in range(0, img.height, 7):
        tone = [PLANK[3], PLANK[2], mix(PLANK[3], PLANK[4], 0.3)][r.randrange(3)]
        rect(d, 4, y, img.width - 8, 6, tone)
        hline(d, 4, y, img.width - 8, shade(tone, 1.15))
        hline(d, 4, y + 5, img.width - 8, shade(tone, 0.78))
        for nx in (8, img.width - 10):
            d.point((nx, y + 2), fill=IRON[1])
    for x in (0, img.width - 5):          # rope rails
        rect(d, x, 0, 5, img.height, INK)
        rect(d, x + 1, 0, 3, img.height, TIMBER[2])
        for y in range(4, img.height, 16):
            rect(d, x - 1, y, 7, 4, TIMBER[1])
    return outline(img, INK)


def signal_box():
    """A little two-storey signal box: brick base, a glazed cabin on top with a stopped clock, a lever frame."""
    img = new(96, 124)
    d = ImageDraw.Draw(img)
    # brick base
    for y in range(64, 120, 8):
        off = 0 if (y // 8) % 2 == 0 else 8
        for x in range(4 - off, 92, 16):
            c = mix(BRICK[2], BRICK[3], rng('sb', x, y).random() * 0.6)
            rect(d, max(4, x), y, min(15, 92 - max(4, x)), 7, c)
    rect(d, 4, 64, 88, 56, None) if False else None
    hline(d, 4, 119, 88, BRICK[0])
    # cabin
    bevel(d, 2, 30, 92, 36, CREAM)
    for k in range(3):
        window(d, 10 + k * 28, 36, 20, 20, TIMBER, None)
    # roof
    d.polygon([(0, 32), (12, 6), (84, 6), (96, 32)], fill=SLATE[2])
    for y in range(8, 32, 5):
        hline(d, 6 + (32 - y) // 3, y, 84 - (32 - y) // 3 * 2 + 4, SLATE[1])
    hline(d, 12, 6, 72, SLATE[4])
    # the box's clock, stopped at 4:17
    clock_face(img, 48, 18, 9, 4, 17)
    # door and lever frame
    door(d, 38, 119, 20, 30, TIMBER, glass=False, lantern=False)
    for k, c in enumerate((hexc('c83c30'), hexc('e0e0e0'), hexc('3c78c8'))):
        lx = 70 + k * 6
        rect(d, lx, 98, 3, 18, c)
        rect(d, lx - 1, 96, 5, 3, IRON[3])
    rect(d, 66, 114, 24, 5, IRON[1])
    return outline(img, INK)


def handcar(inked=False):
    """The crew's pump trolley: a flat bed on four iron wheels with a see-saw pump handle."""
    img = new(64, 56)
    d = ImageDraw.Draw(img)
    for wx in (8, 40):
        ellipse(d, wx, 38, 16, 16, INK)
        ellipse(d, wx + 1, 39, 14, 14, IRON[2])
        ellipse(d, wx + 4, 42, 8, 8, IRON[1])
        d.point((wx + 7, 45), fill=IRON[4])
    bevel(d, 2, 30, 60, 12, PLANK)
    for x in range(8, 60, 9):
        vline(d, x, 31, 10, PLANK[1])
    # pump stand and handle
    rect(d, 29, 12, 6, 20, IRON[1])
    vline(d, 30, 12, 20, IRON[3])
    d.line([(6, 18), (58, 8)], fill=INK, width=5)
    d.line([(6, 18), (58, 8)], fill=TIMBER[3], width=3)
    ellipse(d, 28, 9, 8, 8, BRASS[3])
    if inked:
        for (x, y, w, h) in ((10, 24, 22, 14), (36, 28, 18, 12), (4, 40, 12, 10)):
            ellipse(d, x, y, w, h, k2.INK)
            ellipse(d, x + 3, y + 2, w // 3, h // 3, hexc('4a3e82'))
    return outline(img, INK)


def cart_sheet():
    """The handcar as a 3x4 walking sheet (every frame the same), so the map can show it as a 'person' you talk to."""
    one = handcar(inked=True)
    sheet = new(3 * T, 4 * 48)
    pic = one.resize((32, 28), Image.NEAREST)   # one tile wide, so no frame spills into the next
    for row in range(4):
        for col in range(3):
            sheet.alpha_composite(pic, (col * T, row * 48 + 16))
    return sheet


def bird_sheet():
    """Ticker, Tamsin's clockwork songbird, as a 3 x 4 walking sheet: brass body, a key in its back that turns,
    hopping a little from frame to frame."""
    sheet = new(3 * T, 4 * 48)
    for row in range(4):
        for col in range(3):
            img = new(T, 48)
            d = ImageDraw.Draw(img)
            hop = [0, -2, 0][col]
            facing_left = row == 1
            bx = 8
            ellipse(d, bx, 30 + hop, 16, 11, BRASS[2])
            ellipse(d, bx + 2, 31 + hop, 9, 5, BRASS[4])
            hx = bx + (-2 if facing_left else 10)
            ellipse(d, hx, 24 + hop, 10, 9, BRASS[3])
            ex = hx + (2 if facing_left else 6)
            d.point((ex, 27 + hop), fill=INK)
            if facing_left:
                d.polygon([(hx, 28 + hop), (hx - 4, 29 + hop), (hx, 30 + hop)], fill=COPPER[2])
            else:
                d.polygon([(hx + 10, 28 + hop), (hx + 14, 29 + hop), (hx + 10, 30 + hop)], fill=COPPER[2])
            d.polygon([(bx + (14 if facing_left else 0), 33 + hop), (bx + (22 if facing_left else -6), 30 + hop),
                       (bx + (14 if facing_left else 0), 37 + hop)], fill=COPPER[2])
            # the winding key turns a little each frame
            kx, ky = bx + 8, 28 + hop
            a = math.radians(col * 60)
            d.line([(kx, ky), (kx, ky - 5)], fill=IRON[2], width=2)
            d.line([(kx - math.cos(a) * 4, ky - 6), (kx + math.cos(a) * 4, ky - 6)], fill=BRASS[1], width=3)
            vline(d, bx + 6, 40 + hop, 4, IRON[1])
            vline(d, bx + 10, 40 + hop, 4, IRON[1])
            img = outline(img, INK)
            sheet.alpha_composite(img, (col * T, row * 48))
    return sheet


def plank_pile(seed=0):
    """A stack of fresh rail planks seen from the front-left: long tops, end grain on the right, a rope strap."""
    img = new(56, 34)
    d = ImageDraw.Draw(img)
    r = rng('pile', seed)
    for layer in range(4):
        y = 24 - layer * 6
        x = 2 + r.randint(0, 3) + layer
        for k in range(3 - layer // 2):
            px = x + k * 15
            if px + 14 > 54:
                break
            tone = [PLANK[3], PLANK[2], mix(PLANK[3], PLANK[4], 0.4)][r.randrange(3)]
            rect(d, px, y, 14, 5, tone)
            hline(d, px, y, 14, shade(tone, 1.18))
            hline(d, px, y + 4, 14, shade(tone, 0.75))
            vline(d, px + 13, y, 5, PLANK[1])
            d.point((px + 11, y + 2), fill=PLANK[1])
    vline(d, 24, 6, 26, TIMBER[1])
    vline(d, 25, 6, 26, TIMBER[3])
    return outline(img, INK)


def rail_bumper():
    """A buffer stop at the end of the line: a timber beam with two sprung buffers on an iron frame."""
    img = new(64, 40)
    d = ImageDraw.Draw(img)
    rect(d, 10, 18, 44, 20, IRON[1])
    d.polygon([(10, 38), (2, 38), (10, 18)], fill=IRON[0])
    d.polygon([(54, 38), (62, 38), (54, 18)], fill=IRON[0])
    bevel(d, 6, 10, 52, 12, ramp('7a2018', 'a82c20', 'c83c30', 'e86450', 'f8a090'))
    for x in (10, 46):
        ellipse(d, x, 12, 8, 8, IRON[3])
        ellipse(d, x + 2, 14, 4, 4, IRON[4])
    for x in range(14, 50, 8):
        d.line([(x, 11), (x + 4, 20)], fill=hexc('f4f0e4'), width=2)
    return outline(img, INK)


def tent(color=hexc('c8843c')):
    """A crew tent: canvas over a ridge pole, flap tied back."""
    img = new(64, 52)
    d = ImageDraw.Draw(img)
    pal = ramp(shade(color, 0.5)[:3] and '%02x%02x%02x' % shade(color, 0.5)[:3],
               '%02x%02x%02x' % shade(color, 0.75)[:3], '%02x%02x%02x' % color[:3],
               '%02x%02x%02x' % shade(color, 1.2)[:3], '%02x%02x%02x' % shade(color, 1.4)[:3])
    d.polygon([(4, 50), (32, 6), (60, 50)], fill=pal[2])
    d.polygon([(32, 6), (60, 50), (40, 50)], fill=pal[1])
    d.polygon([(4, 50), (32, 6), (20, 50)], fill=pal[3])
    d.polygon([(26, 50), (32, 22), (38, 50)], fill=SOOT[1])
    d.line([(32, 22), (22, 44)], fill=pal[4], width=2)
    vline(d, 32, 2, 6, TIMBER[1])
    for x in (4, 60):
        d.line([(x, 50), (x + (6 if x < 32 else -6), 44)], fill=TIMBER[1])
    return outline(img, INK)


def campfire():
    img = new(32, 28)
    d = ImageDraw.Draw(img)
    for k, a in enumerate((20, 160, 90)):
        rr = math.radians(a)
        d.line([(16 - math.cos(rr) * 10, 22), (16 + math.cos(rr) * 10, 22 - math.sin(rr) * 3)], fill=TIMBER[1], width=4)
    for (cx, cy, rr, c) in ((16, 14, 7, LAMP[0]), (16, 15, 5, LAMP[1]), (16, 16, 3, LAMP[3])):
        d.polygon([(cx - rr, cy + 6), (cx, cy - rr - 4), (cx + rr, cy + 6)], fill=c)
    for a in range(0, 360, 40):
        rr = math.radians(a)
        ellipse(d, 14 + math.cos(rr) * 12, 21 + math.sin(rr) * 4, 5, 4, GRANITE[2 + (a // 40) % 2])
    return outline(img, INK)


def rail_sign(text='CLOCKSPIRE'):
    """A railway mileboard: white board, black letters, on two posts."""
    w = max(44, text_width(text) + 12)
    img = new(w, 40)
    d = ImageDraw.Draw(img)
    for x in (6, w - 9):
        rect(d, x, 14, 3, 26, TIMBER[1])
    bevel(d, 0, 2, w, 14, CREAM)
    draw_text(img, 6, 5, text, (30, 30, 40, 255))
    return outline(img, INK)


# ================================================================== clocks

def clock_face(img, cx, cy, r, hour, minute, hands=True, pal=None, frost=False):
    """A clock face: rim, cream dial, twelve marks, and hands at hour:minute (or no hands)."""
    d = ImageDraw.Draw(img)
    pal = pal or BRASS
    ellipse(d, cx - r - 2, cy - r - 2, 2 * r + 4, 2 * r + 4, INK)
    ellipse(d, cx - r - 1, cy - r - 1, 2 * r + 2, 2 * r + 2, pal[2])
    d.arc([cx - r - 1, cy - r - 1, cx + r, cy + r], 150, 300, fill=pal[4])
    dial = FROST[3] if frost else CREAM[3]
    ellipse(d, cx - r + 1, cy - r + 1, 2 * r - 2, 2 * r - 2, dial)
    for k in range(12):
        a = math.radians(k * 30 - 90)
        x1, y1 = cx + math.cos(a) * (r - 2), cy + math.sin(a) * (r - 2)
        x0, y0 = cx + math.cos(a) * (r - (4 if k % 3 == 0 else 3)), cy + math.sin(a) * (r - (4 if k % 3 == 0 else 3))
        d.line([(x0, y0), (x1, y1)], fill=NAVY[1], width=2 if k % 3 == 0 and r > 8 else 1)
    if hands:
        draw_hands(d, cx, cy, r, hour, minute)


def draw_hands(d, cx, cy, r, hour, minute, col=None):
    col = col or NAVY[0]
    am = math.radians(minute * 6 - 90)
    ah = math.radians((hour % 12) * 30 + minute * 0.5 - 90)
    d.line([(cx, cy), (cx + math.cos(ah) * r * 0.5, cy + math.sin(ah) * r * 0.5)], fill=col, width=max(2, r // 6))
    d.line([(cx, cy), (cx + math.cos(am) * r * 0.82, cy + math.sin(am) * r * 0.82)], fill=col, width=max(1, r // 9))
    ellipse(d, cx - 2, cy - 2, 4, 4, BRASS[3])


def hand_overlay(size, length, width, col=None):
    """One clock hand alone on a square picture, pointing straight up from the middle (story overlays spin these)."""
    img = new(size, size)
    d = ImageDraw.Draw(img)
    c = size // 2
    col = col or NAVY[0]
    d.line([(c, c), (c, c - length)], fill=INK, width=width + 2)
    d.line([(c, c), (c, c - length)], fill=col, width=width)
    d.polygon([(c - width, c - length + 4), (c, c - length - 4), (c + width, c - length + 4)], fill=col)
    ellipse(d, c - 4, c - 4, 8, 8, BRASS[3])
    ellipse(d, c - 2, c - 2, 4, 4, BRASS[4])
    return img


def hands_stopped(size, r):
    """Both hands at 4:17 on one square picture (shown until the clock runs again)."""
    img = new(size, size)
    d = ImageDraw.Draw(img)
    c = size // 2
    for (val, ln, w) in ((4 * 30 + 17 * 0.5, r * 0.5, 6), (17 * 6, r * 0.82, 4)):
        a = math.radians(val - 90)
        d.line([(c, c), (c + math.cos(a) * ln, c + math.sin(a) * ln)], fill=INK, width=w + 2)
        d.line([(c, c), (c + math.cos(a) * ln, c + math.sin(a) * ln)], fill=NAVY[0], width=w)
    ellipse(d, c - 4, c - 4, 8, 8, BRASS[3])
    ellipse(d, c - 2, c - 2, 4, 4, BRASS[4])
    return img


CLOCK_R = 34          # the big clock's radius, and where its middle sits in the tower picture
CLOCK_AT = (128, 122)


def clock_tower():
    """The Clockspire itself: a tall sandstone tower with buttresses, a great clock face (no hands: they're overlays),
    a verdigris copper spire with a gilded ball, pigeon ledges, and an arched door at its foot.
    Footprint: 8 x 7 tiles. The picture rises far above it."""
    W, H = 256, 420
    img = new(W, H)
    d = ImageDraw.Draw(img)
    base = H
    # the shaft
    sx0, sx1 = 40, W - 40
    shaft_top = 70
    noise_fill(d, sx0, shaft_top, sx1 - sx0, base - shaft_top, SAND[3], SAND[2], SAND[4], 'tower', 0.06)
    # coursed blocks
    for y in range(shaft_top + 6, base - 8, 12):
        hline(d, sx0, y, sx1 - sx0, SAND[2])
        off = 0 if (y // 12) % 2 == 0 else 14
        for x in range(sx0 + off, sx1, 28):
            vline(d, x, y - 11, 11, SAND[2])
            hline(d, x + 1, y - 11, min(26, sx1 - x - 2), SAND[4])
    # shade the right side
    shade_box(img, sx1 - 34, shaft_top, 34, base - shaft_top, (60, 40, 20), 50)
    shade_box(img, sx1 - 14, shaft_top, 14, base - shaft_top, (40, 24, 12), 40)
    # buttresses
    for bx in (sx0 - 14, sx1 - 2):
        bevel(d, bx, 190, 16, base - 190, SAND)
        for y in range(200, base, 16):
            hline(d, bx + 1, y, 14, SAND[1])
        d.polygon([(bx, 190), (bx + 8, 170), (bx + 16, 190)], fill=SAND[2])
    # a row of little arched niches under the spire, and copper pinnacles on the buttresses
    for x in range(sx0 + 10, sx1 - 12, 22):
        d.rectangle([x, shaft_top + 14, x + 10, shaft_top + 30], fill=SAND[1])
        d.ellipse([x, shaft_top + 9, x + 10, shaft_top + 19], fill=SAND[1])
        d.rectangle([x + 2, shaft_top + 16, x + 8, shaft_top + 30], fill=NAVY[1])
        d.ellipse([x + 2, shaft_top + 12, x + 8, shaft_top + 18], fill=NAVY[1])
    for bx in (sx0 - 14, sx1 - 2):
        d.polygon([(bx + 1, 172), (bx + 8, 150), (bx + 15, 172)], fill=COPPER[2])
        d.line([(bx + 8, 150), (bx + 15, 172)], fill=COPPER[1], width=2)
        ellipse(d, bx + 5, 145, 6, 6, BRASS[3])
    # cornice bands
    for y in (shaft_top, 186, 300):
        rect(d, sx0 - 6, y, sx1 - sx0 + 12, 8, INK)
        rect(d, sx0 - 5, y + 1, sx1 - sx0 + 10, 6, SAND[2])
        hline(d, sx0 - 5, y + 1, sx1 - sx0 + 10, SAND[4])
        for x in range(sx0 - 4, sx1 + 4, 8):
            rect(d, x, y + 7, 4, 3, SAND[1])
    # the great clock: a brass ring with the dial (hands are overlays)
    cx, cy = CLOCK_AT
    ellipse(d, cx - CLOCK_R - 10, cy - CLOCK_R - 10, 2 * CLOCK_R + 20, 2 * CLOCK_R + 20, INK)
    ellipse(d, cx - CLOCK_R - 9, cy - CLOCK_R - 9, 2 * CLOCK_R + 18, 2 * CLOCK_R + 18, SAND[1])
    ellipse(d, cx - CLOCK_R - 6, cy - CLOCK_R - 6, 2 * CLOCK_R + 12, 2 * CLOCK_R + 12, BRASS[2])
    d.arc([cx - CLOCK_R - 6, cy - CLOCK_R - 6, cx + CLOCK_R + 6, cy + CLOCK_R + 6], 160, 300, fill=BRASS[4], width=2)
    ellipse(d, cx - CLOCK_R, cy - CLOCK_R, 2 * CLOCK_R, 2 * CLOCK_R, CREAM[3])
    ellipse(d, cx - CLOCK_R + 4, cy - CLOCK_R + 4, 2 * CLOCK_R - 8, 2 * CLOCK_R - 8, CREAM[4])
    for k in range(60):
        a = math.radians(k * 6 - 90)
        r0 = CLOCK_R - (7 if k % 5 == 0 else 4)
        d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0), (cx + math.cos(a) * (CLOCK_R - 2), cy + math.sin(a) * (CLOCK_R - 2))],
               fill=NAVY[1], width=2 if k % 15 == 0 else 1)
    for k in range(12):           # tiny roman-ish pips
        a = math.radians(k * 30 - 90)
        ellipse(d, cx + math.cos(a) * (CLOCK_R - 12) - 2, cy + math.sin(a) * (CLOCK_R - 12) - 2, 4, 4, NAVY[2])
    # a band of frost creeping over the dial (time is stopped)
    frost = new(W, H)
    fd = ImageDraw.Draw(frost)
    fd.pieslice([cx - CLOCK_R, cy - CLOCK_R, cx + CLOCK_R, cy + CLOCK_R], 20, 120, fill=FROST[2] + ()[:0])
    frost.putalpha(frost.getchannel('A').point(lambda v: 50 if v else 0))
    img.alpha_composite(frost)
    d = ImageDraw.Draw(img)
    # arched windows above and below the clock
    for wx in (76, 168):
        window(d, wx - 10, 210, 20, 30, SAND, None, arch=True)
        window(d, wx - 10, 318, 20, 26, SAND, None, arch=True)
    round_window(d, cx, 252, 10, SAND)
    # pigeon ledges
    for wx in (76, 168):
        rect(d, wx - 14, 245, 28, 4, SAND[1])
        hline(d, wx - 14, 245, 28, SAND[4])
    # the spire: a copper pyramid with dormer louvres and a gilded ball
    d.polygon([(sx0 - 8, shaft_top + 2), (cx, 0 + 20), (sx1 + 8, shaft_top + 2)], fill=COPPER[2])
    d.polygon([(cx, 20), (sx1 + 8, shaft_top + 2), (cx + 30, shaft_top + 2)], fill=COPPER[1])
    d.polygon([(sx0 - 8, shaft_top + 2), (cx, 20), (cx - 40, shaft_top + 2)], fill=COPPER[3])
    for y in range(28, shaft_top, 6):
        frac = (y - 20) / (shaft_top - 20)
        hw = int((sx1 - sx0 + 16) / 2 * frac)
        hline(d, cx - hw, y, 2 * hw, COPPER[1])
    for x in range(cx - 60, cx + 61, 30):
        d.line([(x, shaft_top + 1), (cx + (x - cx) // 4, 30)], fill=COPPER[0])
    bevel(d, cx - 10, 44, 20, 16, COPPER)
    for k in range(3):
        hline(d, cx - 7, 48 + k * 4, 14, COPPER[0])
    vline(d, cx, 4, 18, BRASS[1])
    ellipse(d, cx - 6, 6, 12, 12, BRASS[3])
    ellipse(d, cx - 3, 7, 5, 5, BRASS[4])
    # the great door at the foot: arched, studded, with a brass clock-key escutcheon
    dx, dw, dh = cx - 22, 44, 62
    dtop = base - dh
    d.rectangle([dx - 6, dtop + 10, dx + dw + 5, base], fill=INK)
    d.ellipse([dx - 6, dtop - 6, dx + dw + 5, dtop + 34], fill=INK)
    d.rectangle([dx - 4, dtop + 10, dx + dw + 3, base], fill=SAND[1])
    d.ellipse([dx - 4, dtop - 4, dx + dw + 3, dtop + 32], fill=SAND[1])
    d.rectangle([dx, dtop + 12, dx + dw - 1, base - 1], fill=TIMBER[2])
    d.ellipse([dx, dtop, dx + dw - 1, dtop + 28], fill=TIMBER[2])
    for x in range(dx + 5, dx + dw - 2, 6):
        vline(d, x, dtop + 4 if abs(x - (dx + dw // 2)) < 14 else dtop + 10, base - dtop - 6, TIMBER[1])
    vline(d, dx + dw // 2, dtop + 2, dh - 2, INK)
    for y in (dtop + 22, base - 14):
        hline(d, dx + 1, y, dw - 2, IRON[1])
        for x in range(dx + 4, dx + dw - 2, 8):
            d.point((x, y), fill=IRON[4])
    ellipse(d, dx + dw // 2 - 5, dtop + 34, 10, 10, BRASS[2])
    ellipse(d, dx + dw // 2 - 2, dtop + 37, 4, 4, INK)
    # steps
    for k in range(2):
        bevel(d, dx - 10 - k * 4, base - 6 + k * 3, dw + 20 + k * 8, 6 - k * 3, SAND)
    img = outline(img, INK)
    return img


def frozen_fountain(frozen=True):
    """The plaza fountain: a round basin and a tall jet. Frozen: the jet hangs in the air as pale glass-blue,
    every drop held still. Running: real water, darker blue, with spray."""
    img = new(112, 104)
    d = ImageDraw.Draw(img)
    pal = FROST if frozen else WATER
    # basin
    ellipse(d, 4, 62, 104, 40, INK)
    ellipse(d, 6, 63, 100, 36, SAND[2])
    ellipse(d, 8, 64, 96, 30, SAND[3])
    ellipse(d, 14, 68, 84, 22, pal[1])
    ellipse(d, 18, 70, 76, 16, pal[2])
    d.arc([14, 68, 98, 90], 200, 330, fill=pal[4], width=2)
    rect(d, 6, 80, 100, 14, SAND[2])
    for x in range(10, 104, 12):
        vline(d, x, 82, 10, SAND[1])
    ellipse(d, 6, 88, 100, 12, SAND[1])
    # the column and the upper bowl
    bevel(d, 50, 36, 12, 42, SAND)
    ellipse(d, 30, 30, 52, 14, INK)
    ellipse(d, 31, 31, 50, 12, SAND[3])
    ellipse(d, 36, 32, 40, 7, pal[2])
    # the jet and the falling sheets
    jet = new(112, 104)
    j = ImageDraw.Draw(jet)
    j.polygon([(52, 32), (55, 2), (57, 2), (60, 32)], fill=pal[3])
    vline(j, 55, 4, 26, pal[4])
    for side in (-1, 1):
        pts = []
        for k in range(12):
            t = k / 11
            pts.append((56 + side * (6 + t * 28), 34 + t * t * 34))
        j.line(pts, fill=pal[3], width=4)
        j.line(pts, fill=pal[4], width=1)
    r = rng('drops', frozen)
    for _ in range(26):
        x, y = r.randint(18, 94), r.randint(6, 66)
        if abs(x - 56) < 4 and y < 30:
            continue
        ellipse(j, x, y, 3, 3, pal[4] if frozen else pal[3])
    img.alpha_composite(jet)
    if frozen:   # little glints on the held drops
        g = ImageDraw.Draw(img)
        for _ in range(10):
            x, y = r.randint(20, 92), r.randint(8, 60)
            g.point((x, y), fill=(255, 255, 255, 255))
    return outline(img, INK)


def pigeon(frozen=True, pose=0):
    """A city pigeon, wings up mid-flap. Frozen ones are tinted pale and cast no motion."""
    img = new(24, 20)
    d = ImageDraw.Draw(img)
    body = ramp('3c3e4a', '5a5e6e', '7c8292', 'a4aab8', 'd0d4de')
    if frozen:
        body = [mix(c, FROST[3], 0.35) for c in body]
    wing_up = pose % 2 == 0
    ellipse(d, 6, 8, 12, 8, body[2])
    ellipse(d, 15, 5, 6, 6, body[3])
    d.point((18, 7), fill=INK)
    d.polygon([(21, 8), (24, 9), (21, 10)], fill=hexc('e8a040'))
    d.polygon([(6, 12), (0, 13), (6, 15)], fill=body[1])
    if wing_up:
        d.polygon([(8, 10), (4, 0), (14, 8)], fill=body[3])
        d.polygon([(11, 10), (14, 1), (16, 9)], fill=body[2])
    else:
        d.polygon([(8, 11), (2, 18), (14, 12)], fill=body[3])
    hline(d, 14, 11, 4, hexc('6aa088') if not frozen else FROST[2])
    return outline(img, INK)


def street_clock():
    """A cast-iron street clock on a fluted post, with a lamp on top. Stopped at 4:17 like the rest."""
    img = new(32, 96)
    d = ImageDraw.Draw(img)
    bevel(d, 8, 86, 16, 9, GRANITE)
    rect(d, 13, 30, 6, 58, INK)
    rect(d, 14, 30, 4, 58, NAVY[2])
    vline(d, 14, 30, 58, NAVY[4])
    for y in (40, 60, 80):
        rect(d, 12, y, 8, 3, NAVY[1])
    clock_face(img, 16, 20, 11, 4, 17)
    d = ImageDraw.Draw(img)
    rect(d, 12, 2, 8, 5, NAVY[1])
    ellipse(d, 13, 0, 6, 4, LAMP[2])
    return outline(img, INK)


def lamp_iron():
    """A double iron street lamp, Clockspire style."""
    img = new(40, 88)
    d = ImageDraw.Draw(img)
    bevel(d, 12, 78, 16, 9, GRANITE)
    rect(d, 18, 16, 4, 64, INK)
    vline(d, 19, 16, 64, NAVY[4])
    vline(d, 20, 16, 64, NAVY[2])
    d.arc([4, 10, 20, 26], 180, 360, fill=NAVY[1], width=2)
    d.arc([20, 10, 36, 26], 180, 360, fill=NAVY[1], width=2)
    for lx in (2, 30):
        rect(d, lx, 18, 8, 12, NAVY[0])
        rect(d, lx + 1, 19, 6, 10, LAMP[2])
        rect(d, lx + 2, 20, 2, 6, LAMP[3])
        d.polygon([(lx - 1, 18), (lx + 4, 13), (lx + 9, 18)], fill=NAVY[1])
    ellipse(d, 17, 8, 6, 6, BRASS[3])
    return outline(img, INK)


def flower_cart():
    img = new(64, 48)
    d = ImageDraw.Draw(img)
    for wx in (6, 40):
        ellipse(d, wx, 30, 16, 16, TIMBER[1])
        ellipse(d, wx + 3, 33, 10, 10, TIMBER[3])
    bevel(d, 2, 20, 60, 14, ramp('2e4a6a', '3c6a96', '4e88be', '7aaedc', 'b4d4f0'))
    r = rng('fcart')
    for k in range(18):
        x, y = 6 + r.randint(0, 50), 10 + r.randint(0, 10)
        c = [hexc('e85c6a'), hexc('f8d040'), hexc('fafafa'), hexc('b870e0'), hexc('f08a40')][r.randrange(5)]
        ellipse(d, x, y, 6, 6, c)
        d.point((x + 2, y + 2), fill=shade(c, 1.3))
    for k in range(6):
        ellipse(d, 8 + k * 9, 16, 7, 5, LEAF[2])
    return outline(img, INK)


def bench_iron():
    img = new(64, 32)
    d = ImageDraw.Draw(img)
    for x0 in (4, 54):
        d.arc([x0 - 2, 10, x0 + 8, 30], 90, 270, fill=NAVY[1], width=3)
    for yy in (4, 9, 14):
        bevel(d, 2, yy, 60, 4, PLANK)
    bevel(d, 0, 18, 64, 5, PLANK)
    for x0 in (6, 52):
        rect(d, x0, 22, 4, 9, NAVY[1])
    return outline(img, INK)


def postbox():
    img = new(24, 44)
    d = ImageDraw.Draw(img)
    rect(d, 3, 10, 18, 32, hexc('a82c20'))
    vline(d, 4, 10, 32, hexc('e06450'))
    d.ellipse([3, 2, 20, 18], fill=hexc('c83c30'))
    rect(d, 7, 16, 10, 3, INK)
    rect(d, 6, 26, 12, 6, hexc('f4e0b0'))
    draw_text(img, 7, 27, 'P', (60, 30, 20, 255))
    rect(d, 1, 40, 22, 4, GRANITE[1])
    return outline(img, INK)


def notice_board():
    img = new(48, 52)
    d = ImageDraw.Draw(img)
    for x in (6, 39):
        rect(d, x, 20, 4, 32, TIMBER[1])
    bevel(d, 0, 4, 48, 30, TIMBER)
    rect(d, 3, 7, 42, 24, hexc('c8a070'))
    r = rng('notes')
    for k in range(5):
        x, y = 5 + r.randint(0, 28), 8 + r.randint(0, 12)
        rect(d, x, y, 10, 11, CREAM[4] if k % 2 else hexc('f4e8a0'))
        for l in range(3):
            hline(d, x + 2, y + 3 + l * 3, 6, GRANITE[2])
        d.point((x + 5, y + 1), fill=hexc('c83c30'))
    d.polygon([(-1, 6), (24, -2), (49, 6)], fill=SLATE[2])
    return outline(img, INK)


def topiary(seed=0):
    img = new(32, 52)
    d = ImageDraw.Draw(img)
    bevel(d, 6, 36, 20, 14, ramp('5a3a24', '7a4a2c', '9a6a42', 'b88a5c', 'd8b08a'))
    rect(d, 14, 24, 4, 14, TIMBER[1])
    for (cx, cy, r) in ((16, 22, 10), (16, 10, 8)):
        ellipse(d, cx - r, cy - r, 2 * r, 2 * r, LEAF[1])
        ellipse(d, cx - r + 1, cy - r, 2 * r - 3, 2 * r - 3, LEAF[2])
        ellipse(d, cx - r + 3, cy - r + 2, r, r - 2, LEAF[3])
    return outline(img, INK)


# ================================================================== buildings

HOUSES = {
    # map name: kit building() arguments (the Chapter 2 house drawer, in Clockspire materials)
    'cs_clockshop': dict(w=6, h=4, storeys=2, roof=SLATE, wall=SAND, frame=TIMBER, door_col=2,
                         windows=((1, 0), (4.4, 0), (1, 1), (3, 1), (5, 1)), sign='TAMSIN', chimney=5.0, vane=True,
                         curtains=hexc('f2d690'), half_timber=False, seed=11, awning=hexc('2e6a5e')),
    'cs_bakery': dict(w=6, h=4, storeys=1, roof=RUST, wall=CREAM, frame=TIMBER, door_col=3,
                      windows=(1, 2, 5), sign='BAKERY', chimney=1.0, curtains=hexc('f8d0c0'), half_timber=True,
                      awning=hexc('c83c30'), seed=12, gable=3.5),
    'cs_post': dict(w=5, h=4, storeys=1, roof=COPPER, wall=SAND, frame=TIMBER, door_col=2, windows=(1, 4),
                    sign='POST', half_timber=False, seed=13, gable=2.5, curtains=hexc('c8e0f4')),
    'cs_house_a': dict(w=5, h=4, storeys=2, roof=SLATE, wall=BRICK, frame=TIMBER, door_col=1,
                       windows=((3.2, 0), (1, 1), (3.2, 1), (4.4, 1)), chimney=4.0, half_timber=False, seed=14,
                       curtains=hexc('f4c0c8'), balcony=True),
    'cs_house_b': dict(w=5, h=4, storeys=1, roof=COPPER, wall=CREAM, frame=TIMBER, door_col=3,
                       windows=(1, 2.1), chimney=1.0, seed=15, curtains=hexc('f2d690'), gable=1.5),
    # the Grand Library (tools/make_grand_library.py): a tall stone front, a clock in the gable
    'cs_library': dict(w=6, h=4, storeys=2, roof=TEAL, wall=SAND, frame=TIMBER, door_col=3,
                       windows=((1, 0), (5, 0), (1, 1), (5, 1)), sign='LIBRARY', half_timber=False, seed=18,
                       curtains=hexc('f2d690'), awning=hexc('2e4a6e'), vane=True),
    'cs_mend': dict(w=5, h=4, storeys=1, roof=TEAL, wall=CREAM, frame=TIMBER, door_col=2, windows=(1, 4),
                    sign='MEND', seed=16, awning=hexc('4aa85a'), curtains=hexc('e8f4e0')),
    # the Old Quarter (tools/make_clockspire_old_quarter.py): taller, older houses, no shop signs
    'oq_house_1': dict(w=5, h=4, storeys=2, roof=TEAL, wall=SAND, frame=TIMBER, door_col=2,
                       windows=((1, 0), (3.6, 0), (1, 1), (3.6, 1)), chimney=1.0, half_timber=True, seed=21,
                       curtains=hexc('f8d0c0'), gable=2.5),
    'oq_foundry': dict(w=5, h=4, storeys=1, roof=SLATE, wall=BRICK, frame=TIMBER, door_col=2, windows=(1, 4),
                       sign='BELLS', chimney=4.0, half_timber=False, seed=22, curtains=hexc('e8c890')),
    'oq_house_2': dict(w=5, h=4, storeys=2, roof=RUST, wall=CREAM, frame=TIMBER, door_col=2,
                       windows=((1, 0), (3.4, 0), (1, 1), (4, 1)), chimney=4.2, vane=True, seed=23,
                       curtains=hexc('c8e0f4'), balcony=True),
    'oq_house_3': dict(w=5, h=4, storeys=1, roof=COPPER, wall=SAND, frame=TIMBER, door_col=1, windows=(3, 4.2),
                       chimney=3.5, half_timber=True, seed=24, curtains=hexc('f4c0c8'), gable=3.0),
    'oq_workshop': dict(w=6, h=4, storeys=2, roof=SLATE, wall=CREAM, frame=TIMBER, door_col=2,
                        windows=((1, 0), (4, 0), (1, 1), (4, 1), (5.2, 1)), chimney=5.0, half_timber=True,
                        curtains=hexc('f2d690'), seed=25, awning=hexc('7a4a8a')),
    'oq_house_4': dict(w=5, h=4, storeys=1, roof=TEAL, wall=BRICK, frame=TIMBER, door_col=3, windows=(1, 2),
                       chimney=1.0, seed=26, curtains=hexc('e8f4e0'), gable=1.5),
    'cs_station': dict(w=6, h=3, storeys=1, roof=RUST, wall=SAND, frame=TIMBER, door_col=2, windows=(1, 4.6),
                       sign='HALT', half_timber=True, seed=17, pipe=False),
}


def building(name):
    spec = dict(HOUSES[name])
    img, rise = k2.building(name, **spec)
    if name == 'cs_library':
        # a library clock between the upper windows, stopped at 4:17 like every clock in town
        clock_face(img, img.width // 2, int(img.height * 0.56), 13, 4, 17)
    import gemini_houses_v2 as gh          # the owner's Gemini redraw, when there is one (same plot, same door)
    g = gh.kit_picture(name, spec['w'], spec['h'], spec['door_col'], img.size, spec.get('sign'))
    return g or img


# ================================================================== interiors

def grandfather_clock(h=4, m=17, seed=0):
    img = new(32, 80)
    d = ImageDraw.Draw(img)
    pal = [TIMBER, ramp('2e1410', '4e2418', '6e3622', '92502e', 'b46c42')][seed % 2]
    bevel(d, 4, 4, 24, 74, pal)
    d.polygon([(3, 6), (16, -2), (29, 6)], fill=pal[2])
    clock_face(img, 16, 18, 9, h, m)
    d = ImageDraw.Draw(img)
    rect(d, 9, 32, 14, 34, INK)
    rect(d, 10, 33, 12, 32, GLASS[1])
    vline(d, 16, 33, 22, BRASS[2])
    ellipse(d, 12, 52, 8, 8, BRASS[3])
    d.point((14, 54), fill=BRASS[4])
    return outline(img, INK)


def clock_wall(seed=0):
    """A wall shelf crowded with clocks of every size, all showing 4:17."""
    img = new(96, 64)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 50, 96, 8, PLANK)
    bevel(d, 0, 24, 96, 6, PLANK)
    r = rng('cwall', seed)
    for (cx, cy, rr) in ((14, 12, 9), (40, 14, 7), (62, 11, 10), (84, 14, 7), (20, 40, 8), (48, 38, 10), (76, 40, 8)):
        clock_face(img, cx, cy, rr, 4, 17, pal=[BRASS, COPPER, SAND][r.randrange(3)])
    return outline(img, INK)


def workbench_clock():
    img = new(96, 52)
    d = ImageDraw.Draw(img)
    for x in (4, 86):
        rect(d, x, 22, 6, 28, TIMBER[1])
    bevel(d, 0, 16, 96, 10, PLANK)
    # tools, gears and a lamp on the bench
    for (x, y, r) in ((14, 10, 6), (26, 12, 4), (70, 9, 7)):
        ellipse(d, x - r, y - r, 2 * r, 2 * r, BRASS[2])
        ellipse(d, x - r // 2, y - r // 2, r, r, BRASS[0])
    rect(d, 40, 8, 18, 8, GRANITE[2])
    clock_face(img, 49, 6, 5, 4, 17)
    d = ImageDraw.Draw(img)
    vline(d, 84, 0, 16, IRON[1])
    d.polygon([(78, 2), (90, 2), (86, 8), (82, 8)], fill=COPPER[2])
    rect(d, 8, 40, 80, 3, TIMBER[1])
    return outline(img, INK)


def music_box():
    img = new(32, 28)
    d = ImageDraw.Draw(img)
    bevel(d, 2, 12, 28, 14, ramp('4a1a2a', '6e2a3e', '943a54', 'b85a72', 'd88aa0'))
    d.polygon([(2, 12), (6, 2), (26, 2), (30, 12)], fill=ramp('4a1a2a', '6e2a3e', '943a54', 'b85a72', 'd88aa0')[3])
    ellipse(d, 13, 4, 6, 6, BRASS[3])
    vline(d, 30, 16, 5, BRASS[2])
    hline(d, 30, 18, 3, BRASS[3])
    return outline(img, INK)


def oven():
    """A big domed brick bread oven with a glowing mouth."""
    img = new(80, 72)
    d = ImageDraw.Draw(img)
    d.ellipse([4, 4, 76, 64], fill=BRICK[1])
    d.ellipse([6, 6, 74, 62], fill=BRICK[2])
    for y in range(10, 60, 7):
        off = 0 if (y // 7) % 2 == 0 else 6
        for x in range(8 + off, 72, 12):
            hline(d, x, y, 9, BRICK[3])
    rect(d, 4, 46, 72, 24, BRICK[1])
    d.ellipse([24, 34, 56, 62], fill=INK)
    d.ellipse([26, 36, 54, 62], fill=LAMP[1])
    d.ellipse([30, 42, 50, 62], fill=LAMP[2])
    d.ellipse([34, 48, 46, 62], fill=LAMP[3])
    rect(d, 20, 60, 40, 8, GRANITE[2])
    hline(d, 20, 60, 40, GRANITE[4])
    return outline(img, INK)


def bread_shelf(seed=0):
    img = new(64, 64)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 0, 64, 64, TIMBER)
    rect(d, 4, 4, 56, 56, TIMBER[1])
    r = rng('bread', seed)
    for row in range(3):
        y = 6 + row * 18
        bevel(d, 3, y + 12, 58, 4, PLANK)
        for k in range(4):
            x = 6 + k * 14
            kind = r.randrange(3)
            if kind == 0:
                ellipse(d, x, y + 2, 12, 10, BREAD[3])
                d.line([(x + 3, y + 4), (x + 8, y + 8)], fill=BREAD[1])
                ellipse(d, x + 2, y + 3, 4, 3, BREAD[4])
            elif kind == 1:
                rect(d, x, y + 5, 12, 7, BREAD[2])
                hline(d, x, y + 5, 12, BREAD[4])
            else:
                d.ellipse([x - 1, y + 4, x + 13, y + 12], fill=BREAD[3])
                for k2_ in range(3):
                    vline(d, x + 3 + k2_ * 3, y + 5, 5, BREAD[1])
    return outline(img, INK)


def bakery_counter(w=96):
    img = new(w, 44)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 12, w, 30, CREAM)
    rect(d, 2, 16, w - 4, 18, GLASS[2])
    for k in range(3):
        x = 8 + k * (w - 16) // 3
        ellipse(d, x, 22, 16, 9, BREAD[3])
        ellipse(d, x + 3, 23, 6, 3, BREAD[4])
    bevel(d, -2, 8, w + 4, 6, PLANK)
    return outline(img, INK)


def cake(tiers=3):
    """Matteo's first cake in thirty years (it only appears once time runs again)."""
    img = new(40, 48)
    d = ImageDraw.Draw(img)
    bevel(d, 2, 40, 36, 6, CREAM)
    pals = [ramp('c87890', 'e898b0', 'f8b8cc', 'ffd8e4', 'ffffff'), CREAM, ramp('c87890', 'e898b0', 'f8b8cc', 'ffd8e4', 'ffffff')]
    y = 40
    for k in range(tiers):
        w = 32 - k * 8
        h = 10
        x = 20 - w // 2
        bevel(d, x, y - h, w, h, pals[k % 3])
        for dx in range(x + 2, x + w - 2, 4):
            ellipse(d, dx, y - h - 1, 4, 3, CREAM[4])
        y -= h
    ellipse(d, 17, y - 8, 6, 8, hexc('e83c48'))
    vline(d, 20, y - 12, 4, LEAF[2])
    return outline(img, INK)


def gear(r=24, teeth=12, pal=BRASS, hole=True):
    s = 2 * r + 10
    img = new(s, s)
    d = ImageDraw.Draw(img)
    c = s // 2
    for k in range(teeth):
        a = math.radians(k * 360 / teeth)
        tx, ty = c + math.cos(a) * (r + 2), c + math.sin(a) * (r + 2)
        d.polygon([(tx + math.cos(a + 1.6) * 4, ty + math.sin(a + 1.6) * 4),
                   (tx + math.cos(a) * 5 + math.cos(a + 1.6) * 3, ty + math.sin(a) * 5 + math.sin(a + 1.6) * 3),
                   (tx + math.cos(a) * 5 - math.cos(a + 1.6) * 3, ty + math.sin(a) * 5 - math.sin(a + 1.6) * 3),
                   (tx - math.cos(a + 1.6) * 4, ty - math.sin(a + 1.6) * 4)], fill=pal[2])
    ellipse(d, c - r, c - r, 2 * r, 2 * r, pal[2])
    d.arc([c - r, c - r, c + r, c + r], 160, 290, fill=pal[4], width=2)
    d.arc([c - r, c - r, c + r, c + r], 340, 110, fill=pal[1], width=2)
    ellipse(d, c - r + 6, c - r + 6, 2 * r - 12, 2 * r - 12, pal[1])
    for k in range(5):
        a = math.radians(k * 72 + 18)
        d.line([(c, c), (c + math.cos(a) * (r - 7), c + math.sin(a) * (r - 7))], fill=pal[2], width=4)
    if hole:
        ellipse(d, c - 5, c - 5, 10, 10, pal[3])
        ellipse(d, c - 2, c - 2, 4, 4, INK)
    return outline(img, INK)


def pendulum(length=150):
    img = new(48, length + 40)
    d = ImageDraw.Draw(img)
    rect(d, 21, 0, 6, length, INK)
    rect(d, 22, 0, 4, length, BRASS[2])
    vline(d, 22, 0, length, BRASS[4])
    ellipse(d, 4, length - 4, 40, 40, INK)
    ellipse(d, 5, length - 3, 38, 38, BRASS[2])
    ellipse(d, 9, length + 1, 30, 30, BRASS[3])
    ellipse(d, 12, length + 3, 12, 10, BRASS[4])
    d.arc([5, length - 3, 43, length + 35], 330, 120, fill=BRASS[1], width=3)
    return img


def tower_clock_back():
    """The back of the great clock face, seen from inside the Clock Room: frosted glass, numbers back to front,
    light coming through, and the hub where the hands' shaft goes through the wall."""
    W, H = 224, 160
    img = new(W, H)
    d = ImageDraw.Draw(img)
    cx, cy, r = W // 2, 86, 72
    ellipse(d, cx - r - 6, cy - r - 6, 2 * r + 12, 2 * r + 12, INK)
    ellipse(d, cx - r - 5, cy - r - 5, 2 * r + 10, 2 * r + 10, BRASS[1])
    for k in range(r, 0, -2):
        t = k / r
        ellipse(d, cx - k, cy - k, 2 * k, 2 * k, mix(CREAM[4], hexc('f8e4a8'), t))
    for k in range(12):
        a = math.radians(-(k * 30) - 90)
        x, y = cx + math.cos(a) * (r - 14), cy + math.sin(a) * (r - 14)
        rect(d, x - 2, y - 4, 4, 8, mix(NAVY[2], CREAM[3], 0.5))
    for k in range(4):
        a = math.radians(k * 90 + 45)
        d.line([(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r)], fill=BRASS[1], width=3)
    ellipse(d, cx - r, cy - r, 2 * r, 2 * r, None) if False else None
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=BRASS[2], width=3)
    ellipse(d, cx - 12, cy - 12, 24, 24, BRASS[2])
    ellipse(d, cx - 6, cy - 6, 12, 12, BRASS[0])
    return outline(img, INK)


def stair_up():
    """A flight of stone stairs climbing into the dark (the Gear Hall's way up to the Clock Room)."""
    img = new(64, 96)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, 64, 96, SOOT[0])
    for k in range(8):
        y = 96 - (k + 1) * 12
        w = 64 - k * 2
        x = k
        rect(d, x, y, w, 12, mix(GRANITE[3], SOOT[2], k / 8))
        hline(d, x, y, w, mix(GRANITE[4], SOOT[3], k / 8))
        hline(d, x, y + 11, w, SOOT[1])
    for x in (0, 60):
        rect(d, x, 0, 4, 96, BRASS[1])
        vline(d, x + 1, 0, 96, BRASS[3])
    return outline(img, INK)


def step_mark():
    """The blue spark at the edge of a STEP gap: a little four-point star with a soft glow."""
    img = new(14, 14)
    d = ImageDraw.Draw(img)
    glow = new(14, 14)
    ImageDraw.Draw(glow).ellipse([2, 2, 11, 11], fill=(90, 160, 224, 120))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(1.5)))
    d = ImageDraw.Draw(img)
    d.polygon([(7, 0), (8, 6), (14, 7), (8, 8), (7, 14), (6, 8), (0, 7), (6, 6)], fill=hexc('bfe4ff'))
    d.point((7, 7), fill=(255, 255, 255, 255))
    return img


def guide_rope():
    """The crew's guide line, a coil of rope with a red marker tag (Sumi holds the end on the far bank)."""
    img = new(28, 22)
    d = ImageDraw.Draw(img)
    for k in range(4):
        d.ellipse([2 + k, 4 + k, 26 - k, 20 - k], outline=TIMBER[3] if k % 2 else TIMBER[2], width=2)
    rect(d, 20, 2, 6, 6, hexc('c83c30'))
    return outline(img, INK)


TILES = {
    'cobble_a': lambda: tile_cobble(0), 'cobble_b': lambda: tile_cobble(1), 'cobble_c': lambda: tile_cobble(2),
    'cobble_dark': lambda: tile_cobble(3, GRANITE), 'ballast': lambda: tile_ballast(0),
    'parquet_a': lambda: tile_parquet(0), 'parquet_b': lambda: tile_parquet(1),
    'checker_a': lambda: tile_checker(0), 'checker_b': lambda: tile_checker(1),
    'tower_a': lambda: tile_tower(0), 'tower_b': lambda: tile_tower(1), 'tower_brass': lambda: tile_tower_brass(0),
    'brick': lambda: tile_brick(0), 'crew_planks': lambda: tile_plank_floor(0),
}


def make_props():
    out = {}
    for name in HOUSES:
        out[name] = building(name)
    out['clock_tower'] = clock_tower()
    out['tower_hands_stopped'] = hands_stopped(2 * CLOCK_R + 12, CLOCK_R)
    out['tower_hand_minute'] = hand_overlay(2 * CLOCK_R + 12, int(CLOCK_R * 0.84), 4)
    out['tower_hand_hour'] = hand_overlay(2 * CLOCK_R + 12, int(CLOCK_R * 0.52), 6)
    out['fountain_frozen'] = frozen_fountain(True)
    out['fountain_running'] = frozen_fountain(False)
    for k in range(2):
        out['pigeon_frozen_%d' % k] = pigeon(True, k)
        out['pigeon_%d' % k] = pigeon(False, k)
    out['street_clock'] = street_clock()
    out['lamp_iron'] = lamp_iron()
    out['flower_cart'] = flower_cart()
    out['bench_iron'] = bench_iron()
    out['postbox'] = postbox()
    out['notice_board'] = notice_board()
    out['topiary_a'] = topiary(0)
    out['signal_box'] = signal_box()
    out['handcar'] = handcar(False)
    out['handcar_inked'] = handcar(True)
    out['plank_pile_a'] = plank_pile(0)
    out['plank_pile_b'] = plank_pile(1)
    out['rail_bumper'] = rail_bumper()
    out['tent_a'] = tent(hexc('c8843c'))
    out['tent_b'] = tent(hexc('4e88be'))
    out['campfire'] = campfire()
    out['mileboard'] = rail_sign('CLOCKSPIRE 2')
    out['track_v1'] = track(1, True)
    out['track_v1_broken'] = track(1, True, broken=True)
    out['track_v2'] = track(2, True)
    out['trestle_whole'] = trestle(2, 90, False)
    out['trestle_broken'] = trestle(2, 90, True)
    out['bridge_deck'] = bridge_deck(2, 3)
    out['guide_rope'] = guide_rope()
    out['grandfather_a'] = grandfather_clock(4, 17, 0)
    out['grandfather_b'] = grandfather_clock(4, 17, 1)
    out['clock_wall'] = clock_wall(0)
    out['workbench_clock'] = workbench_clock()
    out['music_box'] = music_box()
    out['oven'] = oven()
    out['bread_shelf_a'] = bread_shelf(0)
    out['bread_shelf_b'] = bread_shelf(1)
    out['bakery_counter'] = bakery_counter()
    out['cake'] = cake()
    out['gear_big'] = gear(40, 16)
    out['gear_mid'] = gear(26, 12)
    out['gear_small'] = gear(14, 8)
    out['gear_iron'] = gear(30, 14, IRON)
    out['pendulum'] = pendulum(150)
    out['tower_clock_back'] = tower_clock_back()
    out['stair_up'] = stair_up()
    return out


def main():
    for name, fn in TILES.items():
        save(fn(), 'tiles', name)
    props = make_props()
    for name, img in props.items():
        save(img, 'props', name)
    field = os.path.join(ROOT, 'assets', 'overworld', 'field')
    os.makedirs(field, exist_ok=True)
    step_mark().save(os.path.join(field, 'step_mark.png'))
    cart_sheet().save(os.path.join(ROOT, 'assets', 'overworld', 'people', 'rail_cart.png'))
    bird_sheet().save(os.path.join(ROOT, 'assets', 'overworld', 'people', 'clockwork_bird.png'))
    contact_sheet(props)
    print('chapter 3 kit: %d tiles, %d props' % (len(TILES), len(props)))


def contact_sheet(props):
    W = 1500
    sheet = Image.new('RGBA', (W, 4000), (60, 64, 72, 255))
    x, y, row_h = 10, 10, 0
    for name in TILES:
        t = tile(name).resize((64, 64), Image.NEAREST)
        if x + 70 > W:
            x, y = 10, y + row_h + 24
            row_h = 0
        sheet.alpha_composite(t, (x, y))
        ImageDraw.Draw(sheet).text((x, y + 66), name[:12], fill=(230, 230, 230, 255))
        x += 80
        row_h = max(row_h, 64)
    x, y, row_h = 10, y + row_h + 40, 0
    for name, img in props.items():
        if x + img.width > W:
            x, y = 10, y + row_h + 24
            row_h = 0
        sheet.alpha_composite(img, (x, y))
        ImageDraw.Draw(sheet).text((x, y + img.height + 2), name[:22], fill=(230, 230, 230, 255))
        x += max(img.width, 90) + 14
        row_h = max(row_h, img.height)
    sheet = sheet.crop((0, 0, W, y + row_h + 30))
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'chapter3_kit.png'))


if __name__ == '__main__':
    main()
