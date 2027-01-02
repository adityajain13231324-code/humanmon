"""The Chapter 5 art kit: Scrap Canyon, Ironmouth and the Dead Foundry, drawn once as separate pictures.

    python tools/chapter5_kit.py          # writes every prop and tile, plus a contact sheet

Writes:
  assets/overworld/kit/chapter5/props/<name>.png    sheds, the crane, crashed hulls, robot heads, scrap piles, the
                                                    stamping press, the crucible, lamps...
  assets/overworld/kit/chapter5/tiles/<name>.png    32x32 ground: sand, scrap weeds, yard gravel, iron floor, rails,
                                                    magnet plates, conveyor belts, molten ink
  assets/overworld/field/smash_rock.png             the cracked boulder SMASH breaks (and smash_junk.png, smash_books.png)
  tools/preview/chapter5_kit.png                    every piece on one sheet, for checking by eye

Same style rules as the Chapter 2 to 4 kits (whose helpers this reuses): light from the top left, a dark outline,
three to five tones per material. Ironmouth is rust, soot and yard-yellow under orange work lamps; purple means the
Power Stone (magnet rails, SMASH, the Warden's ink).
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter2_kit as k2
from chapter2_kit import ramp, bevel, noise_fill
from chapter2_kit import IRON, ROCK, STONE, PLANK, TIMBER, RUST, BRASS
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter5')
FIELD = os.path.join(ROOT, 'assets', 'overworld', 'field')
T = 32
INK = k2.INK

# ------------------------------------------------------------------ palettes (dark -> light)
SAND = ramp('5a3c22', '86603a', 'b08452', 'd0a670', 'ead0a0')
CANYON = ramp('3a1e18', '5e3024', '8a4a32', 'b06a48', 'd89a70')
SOOT = ramp('141418', '24242a', '36363e', '4c4c56', '6a6a76')
YARD = ramp('2e2a24', '48423a', '665e52', '857c6e', 'a89e8c')
CORR = ramp('3a2a22', '6a4632', '9a6644', 'c08a5e', 'e0b484')     # rusty corrugated iron
TEAL_TIN = ramp('1a3034', '2a4c50', '3e6e70', '5a9290', '8ab8b2')
YELLOW = ramp('6a4a08', 'a87810', 'e0aa20', 'f8d050', 'fff0a8')   # cranes and hazard paint
POWER = ramp('2a1040', '4a1e70', '7a34b0', 'a050e0', 'd0a0ff')    # the Power Stone's purple
MOLTEN = ramp('120818', '2a0e34', '5a1a6a', 'b048d0', 'ff9cf0')   # molten ink
WEED = ramp('2e3018', '4a4a22', '6a6a30', '8e8a42', 'b4ac60')     # scrap weeds (the canyon's tall grass)
GLOWLAMP = ramp('a04a10', 'e07a20', 'f8b040', 'ffe0a0')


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


# ================================================================== tiles (32 x 32)

def tile_sand(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, SAND[2], SAND[1], SAND[3], 'sand%d' % seed, 0.12)
    r = rng('sandr', seed)
    for _ in range(3):
        x, y = r.randint(2, 26), r.randint(2, 28)
        hline(d, x, y, r.randint(3, 6), SAND[3])
    if seed % 3 == 0:
        x, y = r.randint(4, 24), r.randint(6, 24)
        rect(d, x, y, 3, 2, ROCK[2])
        d.point((x, y), fill=ROCK[4])
    return img


def tile_weeds(seed=0):
    """Scrap weeds: tough olive grass with bolts and wire in it (where wild heroes hide)."""
    img = tile_sand(seed + 7)
    d = ImageDraw.Draw(img)
    r = rng('weed', seed)
    for k in range(14):
        x = r.randint(0, 30)
        h = r.randint(10, 22)
        y0 = r.randint(18, 31)
        c = WEED[r.randint(1, 4)]
        d.line([(x, y0), (x + r.randint(-3, 3), y0 - h)], fill=c, width=1)
        d.line([(x + 1, y0), (x + 1 + r.randint(-2, 2), y0 - h + 4)], fill=WEED[0], width=1)
    if seed % 2 == 0:
        x, y = r.randint(6, 22), r.randint(20, 26)
        rect(d, x, y, 4, 4, IRON[2])
        d.point((x + 1, y + 1), fill=IRON[4])
    return img


def tile_yard(seed=0):
    """Yard gravel: dark grey grit, pebbles and the odd oil stain. Eight variants (2027-01-02): the first four all put
    the same round stain in the same corner of every fourth tile, which read as a grid of polka dots across Ironmouth;
    now most tiles are plain grit and the stains, scuffs and bolts are small, rare and each in its own place."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, YARD[2], YARD[1], YARD[3], 'yard%d' % seed, 0.18)
    r = rng('yardr2', seed)
    for _ in range(r.randint(3, 6)):                       # pebbles: a lit top and a dark underside
        x, y = r.randint(1, 29), r.randint(1, 29)
        d.point((x, y), fill=YARD[4])
        d.point((x, y + 1), fill=YARD[0])
    if seed == 5:                                          # a small, uneven oil stain with a faint sheen
        x, y = r.randint(4, 18), r.randint(6, 20)
        for k in range(3):
            ellipse(d, x + r.randint(-2, 4), y + r.randint(-1, 3), r.randint(5, 8), r.randint(3, 5), YARD[0])
        d.point((x + 3, y + 1), fill=hexc('6a5a8a'))
        d.point((x + 4, y + 1), fill=hexc('4a5a7a'))
    elif seed == 6:                                        # a scuff where a cart wheel dragged
        y = r.randint(8, 22)
        d.line([(2, y), (29, y + r.randint(-2, 2))], fill=YARD[1])
    elif seed == 7:                                        # a dropped bolt
        x, y = r.randint(6, 24), r.randint(6, 24)
        rect(d, x, y, 2, 2, IRON[3])
        d.point((x, y), fill=IRON[4])
    return img


def tile_iron(seed=0):
    """Riveted iron floor plates (Ironmouth's yard decks and the foundry floor)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, SOOT[3])
    rect(d, 1, 1, T - 2, T - 2, SOOT[2] if seed % 2 else mix(SOOT[2], YARD[2], 0.3))
    hline(d, 1, 1, T - 2, SOOT[4])
    vline(d, 1, 1, T - 2, SOOT[4])
    hline(d, 1, T - 2, T - 2, SOOT[1])
    vline(d, T - 2, 1, T - 2, SOOT[1])
    for (x, y) in ((4, 4), (27, 4), (4, 27), (27, 27)):
        d.point((x, y), fill=SOOT[4])
        d.point((x + 1, y + 1), fill=SOOT[0])
    r = rng('ironr', seed)
    for _ in range(4):
        d.point((r.randint(6, 25), r.randint(6, 25)), fill=SOOT[1])
    return img


def tile_rail(vertical=False):
    img = tile_yard(3)
    d = ImageDraw.Draw(img)
    for k in range(4):                      # sleepers
        if vertical:
            rect(d, 4, k * 8 + 2, 24, 4, TIMBER[1])
            hline(d, 4, k * 8 + 2, 24, TIMBER[2])
        else:
            rect(d, k * 8 + 2, 4, 4, 24, TIMBER[1])
            vline(d, k * 8 + 2, 4, 24, TIMBER[2])
    for off in (9, 21):                     # the two rails
        if vertical:
            rect(d, off, 0, 3, T, IRON[1])
            vline(d, off, 0, T, IRON[4])
        else:
            rect(d, 0, off, T, 3, IRON[1])
            hline(d, 0, off, T, IRON[4])
    return img


ARROWS = {'up': [(16, 8), (10, 16), (22, 16)], 'down': [(16, 24), (10, 16), (22, 16)],
          'left': [(8, 16), (16, 10), (16, 22)], 'right': [(24, 16), (16, 10), (16, 22)]}


def tile_magnet(direction):
    """A magnet plate: purple iron with a bright arrow showing which way it pulls your boots."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, INK)
    rect(d, 1, 1, T - 2, T - 2, POWER[1])
    rect(d, 3, 3, T - 6, T - 6, POWER[2])
    hline(d, 3, 3, T - 6, POWER[3])
    vline(d, 3, 3, T - 6, POWER[3])
    d.polygon(ARROWS[direction], fill=POWER[4])
    for (x, y) in ((2, 2), (29, 2), (2, 29), (29, 29)):
        d.point((x, y), fill=POWER[3])
    return img


def tile_belt(direction, frame=0):
    """A conveyor belt: dark rubber with yellow chevrons pointing the way it runs."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, SOOT[0])
    vertical = direction in ('up', 'down')
    if vertical:
        rect(d, 2, 0, T - 4, T, SOOT[1])
        vline(d, 2, 0, T, IRON[3])
        vline(d, T - 3, 0, T, IRON[1])
    else:
        rect(d, 0, 2, T, T - 4, SOOT[1])
        hline(d, 0, 2, T, IRON[3])
        hline(d, 0, T - 3, T, IRON[1])
    step = {'up': (0, -1), 'down': (0, 1), 'left': (-1, 0), 'right': (1, 0)}[direction]
    for k in range(2):
        o = (k * 16 + frame * 4) % 32
        if vertical:
            y = o if step[1] > 0 else 31 - o
            tip = 5 * step[1]
            d.line([(8, y), (16, y + tip), (24, y)], fill=YELLOW[3], width=2)
        else:
            x = o if step[0] > 0 else 31 - o
            tip = 5 * step[0]
            d.line([(x, 8), (x + tip, 16), (x, 24)], fill=YELLOW[3], width=2)
    return img


def tile_molten(seed=0):
    """Molten ink in a channel: black and purple with bright cracks (you STEP across, never walk)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, MOLTEN[1], MOLTEN[0], MOLTEN[2], 'molt%d' % seed, 0.2)
    r = rng('moltr', seed)
    for _ in range(3):
        x, y = r.randint(0, 24), r.randint(2, 28)
        d.line([(x, y), (x + r.randint(4, 10), y + r.randint(-3, 3))], fill=MOLTEN[3], width=1)
    d.point((r.randint(4, 28), r.randint(4, 28)), fill=MOLTEN[4])
    return img


def tile_canyon_wall(seed=0):
    """Red canyon rock: layered stripes, cracks."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    # the rock layers line up from tile to tile (each variant used to shift them, so the walls read as a patchwork
    # of mismatched stripes); the variants differ only in cracks, pebbles and a slight tilt of one seam (2027-01-02)
    for y in range(T):
        band = ((y + 2) // 6) % 3
        hline(d, 0, y, T, CANYON[1 + band])
    for y in range(4, T, 6):
        hline(d, 0, y, T, mix(CANYON[1 + ((y + 2) // 6) % 3], CANYON[0], 0.35))
    r = rng('cwall', seed)
    for _ in range(3):
        x, y = r.randint(0, 28), r.randint(0, 28)
        d.line([(x, y), (x + r.randint(-4, 4), y + r.randint(3, 8))], fill=CANYON[0], width=1)
    for _ in range(4):
        d.point((r.randint(0, 31), r.randint(0, 31)), fill=CANYON[4])
    return img


def tile_brick(seed=0):
    """Soot-black foundry brick."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, SOOT[0])
    for row in range(4):
        off = 0 if row % 2 == 0 else 8
        for col in range(-1, 3):
            x = col * 16 + off
            c = mix(SOOT[2], RUST[1], 0.25 + 0.15 * ((row + col + seed) % 3))
            rect(d, x + 1, row * 8 + 1, 14, 6, c)
            hline(d, x + 1, row * 8 + 1, 14, shade(c, 1.25))
    return img


def tile_river(seed=0):
    """The brown-green river at the canyon's foot (where Marisol ties up)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, hexc('2e4a44'), hexc('24382f'), hexc('3c5c54'), 'riv%d' % seed, 0.1)
    r = rng('rivr', seed)
    for _ in range(3):
        x, y = r.randint(0, 22), r.randint(2, 29)
        hline(d, x, y, r.randint(5, 10), hexc('5a7a6a'))
    return img


def tile_dock(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    for k in range(4):
        c = PLANK[2] if (k + seed) % 2 else PLANK[3]
        rect(d, 0, k * 8, T, 7, c)
        hline(d, 0, k * 8, T, PLANK[4])
        hline(d, 0, k * 8 + 7, T, PLANK[0])
    d.point((4, 3), fill=PLANK[0])
    d.point((27, 19), fill=PLANK[0])
    return img


TILES = {
    **{'river_%d' % i: (lambda i=i: tile_river(i)) for i in range(3)},
    **{'dock_%d' % i: (lambda i=i: tile_dock(i)) for i in range(2)},
    **{'sand_%d' % i: (lambda i=i: tile_sand(i)) for i in range(4)},
    **{'weeds_%d' % i: (lambda i=i: tile_weeds(i)) for i in range(3)},
    **{'yard_%d' % i: (lambda i=i: tile_yard(i)) for i in range(8)},
    **{'iron_%d' % i: (lambda i=i: tile_iron(i)) for i in range(2)},
    'rail_h': lambda: tile_rail(False), 'rail_v': lambda: tile_rail(True),
    **{'magnet_' + dr: (lambda dr=dr: tile_magnet(dr)) for dr in ARROWS},
    **{'belt_' + dr: (lambda dr=dr: tile_belt(dr)) for dr in ARROWS},
    **{'molten_%d' % i: (lambda i=i: tile_molten(i)) for i in range(3)},
    **{'canyon_%d' % i: (lambda i=i: tile_canyon_wall(i)) for i in range(3)},
    **{'brick_%d' % i: (lambda i=i: tile_brick(i)) for i in range(2)},
}


# ================================================================== props

def smash_rock():
    """The cracked boulder SMASH breaks: grey-brown, a deep purple-lit crack down the middle."""
    img = new(34, 36)
    d = ImageDraw.Draw(img)
    ellipse(d, 1, 6, 32, 29, ROCK[2])
    ellipse(d, 3, 7, 22, 18, ROCK[3])
    ellipse(d, 6, 9, 10, 7, ROCK[4])
    ellipse(d, 4, 24, 28, 10, ROCK[1])
    d.line([(17, 7), (14, 14), (19, 20), (15, 27), (17, 33)], fill=INK, width=2)
    d.line([(18, 8), (15, 14), (20, 20), (16, 27)], fill=POWER[3], width=1)
    d.line([(15, 14), (9, 17)], fill=INK, width=1)
    d.line([(19, 20), (26, 22)], fill=INK, width=1)
    return outline(img, INK)


def smash_junk():
    """A junk wall: welded car doors, pipes and a fridge, with a weak seam (SMASH)."""
    img = new(34, 44)
    d = ImageDraw.Draw(img)
    bevel(d, 1, 10, 16, 32, CORR)
    bevel(d, 16, 6, 17, 36, TEAL_TIN)
    rect(d, 19, 12, 10, 8, k2.GLASS[1])
    hline(d, 19, 12, 10, k2.GLASS[3])
    for y in range(14, 40, 5):
        hline(d, 3, y, 12, CORR[1])
    bevel(d, 0, 30, 34, 6, IRON)
    rect(d, 4, 2, 4, 12, IRON[2])
    vline(d, 4, 2, 12, IRON[4])
    d.line([(16, 8), (15, 20), (17, 30), (16, 42)], fill=POWER[3], width=1)
    return outline(img, INK)


def smash_books():
    """A collapsed bookcase blocking an Archive passage (SMASH, Chapter 6)."""
    img = new(34, 42)
    d = ImageDraw.Draw(img)
    bevel(d, 2, 4, 30, 36, TIMBER)
    d.line([(2, 6), (32, 38)], fill=INK, width=2)
    r = rng('fallbooks', 1)
    for k in range(12):
        x, y = r.randint(3, 26), r.randint(8, 34)
        c = [hexc('a03a3a'), hexc('3a5aa0'), hexc('3a8a4a'), hexc('c09a3a'), hexc('6a3a8a')][k % 5]
        bevel(d, x, y, 6, 4, [shade(c, 0.5), shade(c, 0.75), c, shade(c, 1.3), shade(c, 1.5)])
    d.line([(17, 5), (15, 22), (18, 39)], fill=POWER[3], width=1)
    return outline(img, INK)


def shed(wcells, hcells, wall=CORR, roof=SOOT, sign=None, seed=0, door_col=None, big_door=False, lit=False):
    """A corrugated-iron yard building seen from the front: walls (hcells tall), a sloped tin roof above, the door at
    the bottom middle (or door_col)."""
    w, wall_h = wcells * T, hcells * T
    roof_h = 34
    img = new(w, wall_h + roof_h)
    d = ImageDraw.Draw(img)
    top = roof_h
    # walls: vertical corrugation
    bevel(d, 0, top, w, wall_h, wall)
    for x in range(3, w - 3, 4):
        vline(d, x, top + 2, wall_h - 4, wall[1] if (x // 4) % 2 else wall[3])
    hline(d, 1, top + wall_h - 6, w - 2, shade(wall[1], 0.8))
    # roof: a shallow slope of dark tin with ribs, and a gutter
    d.polygon([(0, top + 2), (6, 4), (w - 6, 4), (w, top + 2)], fill=roof[2])
    for x in range(8, w - 8, 6):
        d.line([(x, 6), (x - 2 if x < w / 2 else x + 2, top)], fill=roof[3], width=1)
    hline(d, 4, 4, w - 8, roof[4])
    rect(d, 0, top - 2, w, 4, roof[1])
    r = rng('shed', seed)
    # rust streaks
    for _ in range(4):
        x = r.randint(4, w - 6)
        vline(d, x, top + 2, r.randint(6, 18), RUST[1])
    # windows
    cols = list(range(T // 2, w - T // 2, T + T // 2))
    dc = (door_col if door_col is not None else wcells // 2)
    for cx in cols:
        if abs(cx - (dc * T + T // 2)) < T:
            continue
        k2.window(d, cx - 10, top + 10, 20, 16, frame=IRON, lit=lit)
    # door
    dw = 44 if big_door else 24
    dx = dc * T + T // 2 - dw // 2
    rect(d, dx - 1, top + wall_h - 40, dw + 2, 40, INK)
    rect(d, dx, top + wall_h - 39, dw, 39, roof[1])
    if big_door:
        for y in range(top + wall_h - 36, top + wall_h - 2, 5):
            hline(d, dx + 2, y, dw - 4, roof[2])
    else:
        rect(d, dx + 3, top + wall_h - 35, dw - 6, 12, k2.GLASS[1] if not lit else k2.LAMP[2])
    if sign:
        k2.hanging_sign(img, w // 2 - 20, top + 2, text=sign)
    return outline(img, INK)


def foundry_gate(open_=False):
    """The Dead Foundry's great iron gate between two brick piers (welded shut until Dagny opens it)."""
    w, h = 4 * T, 3 * T + 10
    img = new(w, h)
    d = ImageDraw.Draw(img)
    for px in (0, w - 22):
        bevel(d, px, 4, 22, h - 4, [SOOT[0], SOOT[1], mix(SOOT[2], RUST[1], 0.4), mix(SOOT[3], RUST[2], 0.4), SOOT[4]])
        for y in range(10, h - 4, 8):
            hline(d, px + 2, y, 18, SOOT[0])
    if not open_:
        for x in range(26, w - 26, 8):
            rect(d, x, 14, 4, h - 18, IRON[2])
            vline(d, x, 14, h - 18, IRON[4])
        hline(d, 22, 20, w - 44, IRON[1])
        rect(d, 22, h // 2 - 3, w - 44, 6, IRON[1])
        hline(d, 22, h // 2 - 3, w - 44, IRON[3])
        # the weld: a bright purple-black seam where ink sealed it
        d.line([(w // 2, 14), (w // 2, h - 4)], fill=MOLTEN[3], width=2)
    else:
        for x in (26, w - 34):
            rect(d, x, 14, 8, h - 18, IRON[2])
    rect(d, 18, 0, w - 36, 12, IRON[1])
    hline(d, 18, 0, w - 36, IRON[3])
    return outline(img, INK)


def crane():
    """Big Lou's yard crane: a yellow lattice tower with an arm and a hanging bucket."""
    w, h = 5 * T, 7 * T
    img = new(w, h)
    d = ImageDraw.Draw(img)
    tx = 24
    for y in range(20, h - 10, 12):
        d.line([(tx, y), (tx + 20, y + 12)], fill=YELLOW[1], width=2)
        d.line([(tx + 20, y), (tx, y + 12)], fill=YELLOW[1], width=2)
    rect(d, tx - 2, 16, 4, h - 26, YELLOW[2])
    rect(d, tx + 18, 16, 4, h - 26, YELLOW[2])
    vline(d, tx - 2, 16, h - 26, YELLOW[4])
    bevel(d, tx - 8, h - 14, 36, 14, IRON)
    # the arm
    rect(d, tx - 10, 12, w - tx + 6, 8, YELLOW[2])
    hline(d, tx - 10, 12, w - tx + 6, YELLOW[4])
    for x in range(tx, w - 6, 10):
        d.line([(x, 13), (x + 5, 19)], fill=YELLOW[1], width=1)
    bevel(d, tx - 4, 4, 20, 14, YELLOW)
    rect(d, tx + 2, 7, 8, 6, k2.GLASS[2])
    # the cable and the bucket
    bx = w - 18
    vline(d, bx, 20, 70, IRON[1])
    bevel(d, bx - 14, 90, 28, 20, CORR)
    hline(d, bx - 14, 90, 28, IRON[3])
    return outline(img, INK)


def hull(seed=0):
    """A crashed starship hull section half buried in sand: curved white-grey plating, a dark window row."""
    w, h = 5 * T, 3 * T
    img = new(w, h)
    d = ImageDraw.Draw(img)
    pal = ramp('3a3e48', '5a606e', '8a909c', 'b8bec8', 'e0e4ea')
    d.pieslice([0, 10, w + 40, h * 2], 180, 270, fill=pal[2])
    d.pieslice([6, 16, w + 30, h * 2 - 6], 180, 250, fill=pal[3])
    for k in range(5):
        x = 24 + k * 24
        rect(d, x, 34 - k * 2, 12, 8, INK)
        rect(d, x + 1, 35 - k * 2, 10, 6, hexc('1e3a5a'))
    d.line([(10, h - 4), (60, 40), (90, 52)], fill=pal[0], width=2)
    rect(d, 0, h - 14, w, 14, SAND[2])
    r = rng('hull', seed)
    for _ in range(30):
        d.point((r.randint(0, w - 1), r.randint(h - 14, h - 1)), fill=SAND[3])
    return outline(img, INK)


def robot_head(seed=0):
    """A huge switched-off robot head lying in the sand, one dead eye."""
    img = new(64, 52)
    d = ImageDraw.Draw(img)
    pal = [ramp('3a2424', '5e3434', '8a4a44', 'b06a5a', 'd09a84'), ramp('22303a', '34485a', '4e6a84', '7290ac', 'a4bcd2')][seed % 2]
    bevel(d, 6, 6, 52, 38, pal)
    rect(d, 14, 16, 14, 10, INK)
    rect(d, 36, 16, 14, 10, INK)
    rect(d, 16, 18, 10, 6, hexc('3a3a44'))
    rect(d, 38, 18, 10, 6, hexc('3a3a44') if seed % 2 else hexc('6a2a2a'))
    for x in range(18, 46, 6):
        rect(d, x, 32, 4, 6, pal[1])
    vline(d, 32, 0, 8, IRON[2])
    rect(d, 0, 40, 64, 12, SAND[2])
    return outline(img, INK)


def optimus_statue():
    """A giant red-and-blue robot sitting switched off in the graveyard (Optimus Prime, until his own art is in:
    an original stand-in of plain shapes)."""
    w, h = 3 * T, 4 * T
    img = new(w, h)
    d = ImageDraw.Draw(img)
    red = ramp('4a1414', '7a2020', 'b03030', 'd85050', 'f08a80')
    blue = ramp('14204a', '1e3070', '2c48a8', '4a70d0', '8ab0f0')
    bevel(d, 20, 60, 56, 48, blue)                        # legs (sitting)
    bevel(d, 14, 24, 68, 40, red)                         # chest
    rect(d, 28, 30, 16, 14, k2.GLASS[2])
    rect(d, 52, 30, 16, 14, k2.GLASS[2])
    bevel(d, 36, 4, 24, 22, blue)                         # head
    rect(d, 40, 12, 16, 4, hexc('2a3a4a'))
    bevel(d, 0, 28, 14, 34, red)
    bevel(d, w - 14, 28, 14, 34, red)
    rect(d, 0, h - 10, w, 10, SAND[2])
    return outline(img, INK)


def scrap_pile(seed=0):
    img = new(48, 34)
    d = ImageDraw.Draw(img)
    d.polygon([(2, 33), (14, 10), (26, 4), (40, 14), (46, 33)], fill=RUST[1])
    r = rng('scrap', seed)
    for k in range(9):
        x, y = r.randint(6, 36), r.randint(10, 28)
        c = [IRON[2], RUST[2], CORR[3], TEAL_TIN[2], IRON[3]][k % 5]
        rect(d, x, y, r.randint(4, 10), r.randint(3, 6), c)
    d.line([(10, 18), (30, 8)], fill=IRON[4], width=1)
    ellipse(d, 28, 18, 10, 10, IRON[1])
    ellipse(d, 30, 20, 6, 6, IRON[3])
    return outline(img, INK)


def crate_stack(seed=0):
    img = new(44, 52)
    d = ImageDraw.Draw(img)
    pals = [TEAL_TIN, CORR, YELLOW]
    bevel(d, 0, 24, 44, 28, pals[seed % 3])
    bevel(d, 6, 0, 32, 26, pals[(seed + 1) % 3])
    for (x, y, ww, hh) in ((0, 24, 44, 28), (6, 0, 32, 26)):
        for k in range(4, ww - 2, 6):
            vline(d, x + k, y + 3, hh - 6, shade(pals[seed % 3][1], 0.9))
    return outline(img, INK)


def oil_barrel(seed=0):
    img = new(20, 28)
    d = ImageDraw.Draw(img)
    pal = [YELLOW, RUST, TEAL_TIN][seed % 3]
    bevel(d, 1, 3, 18, 24, pal)
    ellipse(d, 1, 0, 18, 7, pal[3])
    ellipse(d, 4, 2, 12, 3, pal[1])
    hline(d, 1, 10, 18, pal[1])
    hline(d, 1, 19, 18, pal[1])
    return outline(img, INK)


def work_lamp(lit=True):
    """A tall yard lamp on a pole, orange sodium light."""
    img = new(24, 80)
    d = ImageDraw.Draw(img)
    rect(d, 10, 10, 4, 66, IRON[1])
    vline(d, 10, 10, 66, IRON[3])
    bevel(d, 4, 74, 16, 6, IRON)
    bevel(d, 2, 2, 20, 10, IRON)
    rect(d, 4, 10, 16, 4, GLOWLAMP[3] if lit else IRON[2])
    img = outline(img, INK)
    if lit:
        glow(img, 12, 16, 12, GLOWLAMP[2], peak=140)
    return img


def spark_fx(seed=0):
    """A little cluster of welding sparks (an overlay that pulses at night)."""
    img = new(24, 24)
    d = ImageDraw.Draw(img)
    r = rng('spark', seed)
    for _ in range(10):
        x, y = r.randint(2, 21), r.randint(2, 21)
        d.point((x, y), fill=YELLOW[4])
        d.point((x + 1, y), fill=GLOWLAMP[2])
    glow(img, 12, 12, 10, GLOWLAMP[3], peak=90)
    return img


def press_frames():
    """The foundry's stamping press, 4 frames side by side (64 x 64 each): the hammer comes down and goes up. STILL
    holds it up so you can walk under."""
    F = 64
    sheet = new(F * 4, F)
    for i, drop in enumerate((0, 14, 30, 14)):
        img = new(F, F)
        d = ImageDraw.Draw(img)
        bevel(d, 2, 0, 8, F, IRON)
        bevel(d, F - 10, 0, 8, F, IRON)
        bevel(d, 2, 0, F - 4, 10, YELLOW)
        for x in range(4, F - 4, 8):
            d.line([(x, 1), (x + 4, 9)], fill=INK, width=2)
        vline(d, F // 2 - 2, 10, drop + 4, IRON[3])
        bevel(d, 12, 12 + drop, F - 24, 20, SOOT)
        hline(d, 14, 30 + drop, F - 28, MOLTEN[3])
        sheet.alpha_composite(outline(img, INK), (i * F, 0))
    return sheet


def crucible():
    """The giant tilted crucible over the pit (the Iron Warden's arena)."""
    w, h = 4 * T, 3 * T
    img = new(w, h)
    d = ImageDraw.Draw(img)
    d.polygon([(10, 10), (w - 10, 6), (w - 24, h - 20), (24, h - 14)], fill=SOOT[2])
    d.polygon([(14, 12), (w - 14, 9), (w - 26, 24), (22, 26)], fill=MOLTEN[2])
    hline(d, 18, 14, w - 36, MOLTEN[4])
    for x in range(20, w - 20, 12):
        rect(d, x, 30, 6, h - 54, SOOT[3])
    d.line([(w - 20, 20), (w - 6, h)], fill=MOLTEN[3], width=4)
    rect(d, 0, 0, 8, h, IRON[1])
    rect(d, w - 8, 0, 8, h, IRON[1])
    img = outline(img, INK)
    glow(img, w - 10, h - 10, 18, MOLTEN[3], peak=120)
    return img


def chain_hook():
    img = new(16, 72)
    d = ImageDraw.Draw(img)
    for y in range(0, 56, 6):
        ellipse(d, 5, y, 6, 8, IRON[2])
        ellipse(d, 7, y + 2, 2, 4, INK)
    d.arc([2, 54, 14, 70], 0, 220, fill=IRON[3], width=3)
    return outline(img, INK)


def furnace():
    """The foundry's dead furnace mouth, glowing purple again."""
    w, h = 4 * T, 4 * T
    img = new(w, h)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 10, w, h - 10, [SOOT[0], SOOT[1], mix(SOOT[2], RUST[1], 0.5), mix(SOOT[3], RUST[2], 0.5), SOOT[4]])
    for y in range(16, h, 8):
        hline(d, 2, y, w - 4, SOOT[0])
    d.pieslice([24, 40, w - 24, h + 30], 180, 360, fill=INK)
    d.pieslice([30, 48, w - 30, h + 22], 180, 360, fill=MOLTEN[2])
    hline(d, 36, h - 10, w - 72, MOLTEN[4])
    rect(d, w // 2 - 10, 0, 20, 14, SOOT[2])
    img = outline(img, INK)
    glow(img, w // 2, h - 12, 30, MOLTEN[3], peak=120)
    return img


def anvil():
    img = new(40, 26)
    d = ImageDraw.Draw(img)
    d.polygon([(0, 4), (34, 4), (40, 0), (40, 10), (28, 10), (24, 18), (14, 18), (10, 10), (0, 10)], fill=SOOT[3])
    hline(d, 2, 4, 32, SOOT[4])
    bevel(d, 8, 18, 24, 8, SOOT)
    return outline(img, INK)


def hero_statue():
    """Rook's scrap statue of a hero with a fist raised (no one in particular)."""
    img = new(40, 80)
    d = ImageDraw.Draw(img)
    bevel(d, 4, 66, 32, 14, CORR)
    bevel(d, 12, 30, 16, 36, IRON)
    bevel(d, 14, 14, 12, 16, RUST)
    bevel(d, 26, 0, 6, 32, IRON)
    bevel(d, 24, 0, 10, 8, RUST)
    bevel(d, 6, 32, 6, 22, IRON)
    rect(d, 16, 18, 3, 3, YELLOW[3])
    rect(d, 21, 18, 3, 3, YELLOW[3])
    return outline(img, INK)


def ink_sketch_book():
    """The hooded writer's Chapter 5 sketch: an open book, in ink (shows on the crucible after the Warden)."""
    g = new(64, 28)
    d = ImageDraw.Draw(g)
    ink = (30, 24, 60, 220)
    d.line([(32, 4), (32, 26)], fill=ink, width=1)
    d.arc([6, 2, 34, 18], 200, 330, fill=ink)
    d.arc([30, 2, 58, 18], 210, 340, fill=ink)
    d.line([(6, 10), (6, 24), (32, 26)], fill=ink)
    d.line([(58, 10), (58, 24), (32, 26)], fill=ink)
    for y in (12, 16, 20):
        d.line([(12, y), (26, y + 1)], fill=ink)
        d.line([(38, y + 1), (52, y)], fill=ink)
    return g


def smokestack(seed=0):
    """A tall brick chimney with iron bands (the town's smoke rises from its top: map "smoke" spots)."""
    img = new(30, 112)
    d = ImageDraw.Draw(img)
    r = rng('stack', seed)
    for y in range(6, 108, 6):   # brick courses, a little narrower at the top
        inset = max(0, 3 - y // 36)
        for x in range(2 + inset, 28 - inset, 8):
            off = 4 if (y // 6) % 2 else 0
            c = [CANYON[1], CANYON[2], CANYON[1], RUST[1]][r.randint(0, 3)]
            rect(d, x + off - 4, y, 7, 5, c)
    rect(d, 0, 104, 30, 8, SOOT[2])
    for y in (18, 54, 90):
        rect(d, 1, y, 28, 3, IRON[1])
        hline(d, 1, y, 28, IRON[3])
    rect(d, 2, 0, 26, 6, SOOT[1])
    rect(d, 6, 1, 18, 3, SOOT[0])
    hline(d, 2, 0, 26, SOOT[3])
    return outline(img, INK)


def steam_pipe(seed=0):
    """A run of fat iron pipe on two stands, with a red valve wheel."""
    img = new(64, 30)
    d = ImageDraw.Draw(img)
    for x in (8, 50):
        rect(d, x, 14, 6, 16, IRON[1])
        vline(d, x, 14, 16, IRON[3])
    rect(d, 0, 6, 64, 10, RUST[1] if seed % 2 else IRON[2])
    hline(d, 0, 7, 64, IRON[4])
    hline(d, 0, 14, 64, IRON[0])
    for x in (20, 42):
        rect(d, x, 4, 4, 14, IRON[3])
    ellipse(d, 28, 0, 10, 10, hexc('a02a20'))
    ellipse(d, 31, 3, 4, 4, IRON[1])
    return outline(img, INK)


def minecart(seed=0):
    """An ore cart heaped with scrap, standing on the rail spur."""
    img = new(34, 30)
    d = ImageDraw.Draw(img)
    d.polygon([(2, 8), (32, 8), (28, 24), (6, 24)], fill=IRON[2])
    hline(d, 2, 8, 30, IRON[4])
    rect(d, 4, 12, 26, 2, IRON[1])
    r = rng('cart', seed)
    for k in range(6):
        x, y = r.randint(5, 25), r.randint(1, 7)
        rect(d, x, y, r.randint(3, 6), 4, [RUST[2], CORR[3], TEAL_TIN[2], IRON[3]][k % 4])
    for x in (9, 25):
        ellipse(d, x - 4, 22, 8, 8, SOOT[1])
        ellipse(d, x - 2, 24, 4, 4, IRON[3])
    return outline(img, INK)


def oil_puddle(seed=0):
    """A dark rainbow-sheened puddle (a ground decal; nothing blocks)."""
    img = new(40, 18)
    d = ImageDraw.Draw(img)
    r = rng('oil', seed)
    d.ellipse([2, 3, 38, 16], fill=(22, 18, 26, 200))
    d.ellipse([8 + r.randint(0, 6), 5, 26 + r.randint(0, 6), 11], fill=(70, 50, 110, 120))
    d.ellipse([14, 7, 22, 10], fill=(60, 120, 120, 110))
    return img


def make_props():
    return {
        'shed_center': shed(5, 2, TEAL_TIN, sign='CENTER', seed=1, lit=True),
        'shed_mart': shed(5, 2, CORR, sign='MART', seed=2),
        'shed_garage': shed(5, 2, YARD and CORR, sign='GARAGE', seed=3, big_door=True),
        'shed_office': shed(6, 2, TEAL_TIN, sign='YARD OFFICE', seed=4),
        'shed_home_a': shed(4, 2, CORR, seed=5),
        'shed_home_b': shed(4, 2, TEAL_TIN, seed=6),
        'shed_home_c': shed(4, 2, CORR, seed=7, lit=True),
        'shed_warehouse': shed(7, 3, CORR, seed=8, big_door=True),
        'foundry_gate_shut': foundry_gate(False), 'foundry_gate_open': foundry_gate(True),
        'crane': crane(),
        'hull_a': hull(0), 'hull_b': hull(1),
        'robot_head_a': robot_head(0), 'robot_head_b': robot_head(1),
        'optimus_statue': optimus_statue(),
        'scrap_pile_a': scrap_pile(0), 'scrap_pile_b': scrap_pile(1), 'scrap_pile_c': scrap_pile(2),
        'crate_stack_a': crate_stack(0), 'crate_stack_b': crate_stack(1), 'crate_stack_c': crate_stack(2),
        'oil_barrel_a': oil_barrel(0), 'oil_barrel_b': oil_barrel(1), 'oil_barrel_c': oil_barrel(2),
        'work_lamp_lit': work_lamp(True), 'work_lamp_dark': work_lamp(False),
        'spark_a': spark_fx(0), 'spark_b': spark_fx(1),
        'press': press_frames(),
        'crucible': crucible(), 'chain_hook': chain_hook(), 'furnace': furnace(), 'anvil': anvil(),
        'hero_statue': hero_statue(),
        'ink_sketch_book': ink_sketch_book(),
        'smokestack_a': smokestack(0), 'smokestack_b': smokestack(1),
        'steam_pipe_a': steam_pipe(0), 'steam_pipe_b': steam_pipe(1),
        'minecart_a': minecart(0), 'minecart_b': minecart(1),
        'oil_puddle_a': oil_puddle(0), 'oil_puddle_b': oil_puddle(1),
    }


def contact_sheet(props, tiles):
    cols, cw, ch = 8, 170, 230
    items = list(props.items()) + list(tiles.items())
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new('RGBA', (cols * cw, rows * ch), (52, 48, 60, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, img) in enumerate(items):
        x, y = (i % cols) * cw, (i // cols) * ch
        pic = img if img.width <= cw - 10 and img.height <= ch - 20 else img.copy()
        pic.thumbnail((cw - 10, ch - 20))
        sheet.alpha_composite(pic, (x + 5, y + 5))
        d.text((x + 5, y + ch - 14), name, fill=(240, 240, 240))
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'chapter5_kit.png'))


def main():
    props = make_props()
    for name, img in props.items():
        save(img, 'props', name)
    tiles = {name: fn() for name, fn in TILES.items()}
    for name, img in tiles.items():
        save(img, 'tiles', name)
    os.makedirs(FIELD, exist_ok=True)
    smash_rock().save(os.path.join(FIELD, 'smash_rock.png'))
    smash_junk().save(os.path.join(FIELD, 'smash_junk.png'))
    smash_books().save(os.path.join(FIELD, 'smash_books.png'))
    contact_sheet(props, tiles)
    print('chapter 5 kit: %d props, %d tiles' % (len(props), len(tiles)))


if __name__ == '__main__':
    main()
