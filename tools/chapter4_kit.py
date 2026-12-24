"""The Chapter 4 art kit: the Lantern Marsh pieces, drawn once as separate pictures and placed by the map makers.

    python tools/chapter4_kit.py          # writes every prop, plus a contact sheet

Writes:
  assets/overworld/kit/chapter4/props/<name>.png    the swinging lantern gate, gold posts, wisps, reed hut, reeds...
  assets/overworld/field/mire_fog.png               a soft tiling fog texture (the Mire Path's rolling fog)
  tools/preview/chapter4_kit.png                    every piece on one sheet, for checking by eye

The map makers (make_mire_path.py, add_chapter4_cave.py) load these with kit.prop(name). Same style rules as the
Chapter 2 and 3 kits (whose helpers this reuses): light from the top left, a dark outline, three to five tones per
material. The Lantern Marsh is black water, olive reeds, grey-green moss and old timber, lit by warm gold lanterns.
Blue light out here (the wisps) always means a trick.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter2_kit as k2
from chapter2_kit import ramp, bevel, noise_fill
from chapter2_kit import PLANK, IRON, TIMBER, STONE, ROCK
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter4')
FIELD = os.path.join(ROOT, 'assets', 'overworld', 'field')
T = 32
INK = k2.INK

# ------------------------------------------------------------------ palettes (dark -> light)
MOSS = ramp('1e2c1e', '30442c', '4a6440', '6a8656', '93ac74')
REED = ramp('3a3a1c', '5c5a28', '86803a', 'b0a656', 'd8cc84')
BOG = ramp('0e1614', '18241f', '24372e', '3a5446', '5e7c68')
OLDWOOD = ramp('2a2018', '463428', '66503a', '8a7052', 'b09a78')
GOLD = ramp('6a4410', 'a86e1c', 'e0a030', 'f8cc5c', 'fff0b0')
WISP = ramp('10204a', '2a4c9a', '4a86e0', '8cc4ff', 'e4f4ff')
SOOTIRON = ramp('16161c', '26262e', '3a3a44', '565662', '7a7a88')


def save(img, name):
    path = os.path.join(KIT, 'props', name + '.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def prop(name):
    return Image.open(os.path.join(KIT, 'props', name + '.png')).convert('RGBA')


def glow(img, cx, cy, rad, rgb, peak=110, steps=7):
    """A soft round light laid over a picture (lanterns, wisps)."""
    lay = new(img.width, img.height)
    d = ImageDraw.Draw(lay)
    for k in range(steps, 0, -1):
        r = rad * k / steps
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=tuple(rgb[:3]) + (int(peak / steps),))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(2)))


# ================================================================== lanterns

def lantern(lit=True, w=14, h=18, pal=GOLD):
    """A small iron-framed lantern: cap, glass panes with a flame, and a base. Unlit ones are cold grey glass."""
    img = new(w + 2, h + 2)
    d = ImageDraw.Draw(img)
    rect(d, 2, 0, w - 2, 3, SOOTIRON[2])                       # cap
    hline(d, 3, 0, w - 4, SOOTIRON[4])
    glass = pal[3] if lit else hexc('8a9490')
    rect(d, 1, 3, w, h - 6, glass)
    if lit:
        rect(d, 3, 5, w - 4, h - 10, pal[4])
        ellipse(d, w // 2 - 2, h // 2 - 2, 5, 7, pal[2])          # the flame
        d.point((w // 2, h // 2 - 1), fill=hexc('ffffff'))
    else:
        rect(d, 3, 5, w - 4, h - 10, hexc('a8b2ac'))
        hline(d, 3, 6, 3, hexc('d0d8d4'))
    for x in (1, w // 2, w):                                   # iron ribs
        vline(d, x, 3, h - 6, SOOTIRON[1])
    rect(d, 1, h - 3, w, 3, SOOTIRON[2])                       # base
    hline(d, 1, h - 3, w, SOOTIRON[3])
    return outline(img, INK)


def gold_post(lit=True):
    """The real way through the fog: an old timber post with a gold lantern on a hook. Its light shows through fog."""
    img = new(30, 64)
    d = ImageDraw.Draw(img)
    rect(d, 11, 14, 7, 50, INK)
    rect(d, 12, 14, 5, 50, OLDWOOD[2])
    vline(d, 12, 14, 50, OLDWOOD[3])
    vline(d, 16, 14, 50, OLDWOOD[1])
    for y in (24, 38, 52):                                     # moss rings
        hline(d, 12, y, 5, MOSS[3])
        hline(d, 12, y + 1, 5, MOSS[2])
    rect(d, 10, 10, 18, 4, OLDWOOD[1])                         # the hook arm
    hline(d, 10, 10, 18, OLDWOOD[3])
    vline(d, 24, 14, 3, SOOTIRON[3])
    lan = lantern(lit, 12, 16)
    if lit:
        glow(img, 24, 26, 14, GOLD[3], 140)
    img.alpha_composite(lan, (18, 16))
    return img


def wisp_sheet():
    """The blue will-o'-wisp: 4 frames of a flickering cold flame with a tail (20 x 24 each)."""
    fw, fh = 20, 24
    img = new(fw * 4, fh)
    for f in range(4):
        fr = new(fw, fh)
        glow(fr, 10, 11, 10, WISP[3], 150)
        d = ImageDraw.Draw(fr)
        sway = (-1, 0, 1, 0)[f]
        d.polygon([(10 + sway, 2 + (f % 2)), (15, 12), (10, 19), (5, 12)], fill=WISP[3])
        d.polygon([(10 + sway, 6 + (f % 2)), (13, 12), (10, 16), (7, 12)], fill=WISP[4])
        d.point((10, 12), fill=(255, 255, 255, 255))
        for k in range(3):                                     # a little trail of sparks below it
            fr.putpixel((9 + ((f + k) % 3), 19 + k), WISP[3][:3] + (200 - k * 50,))
        img.alpha_composite(fr, (f * fw, 0))
    return img


def gate_frames():
    """The STILL lesson: an iron lantern on a long chain, swinging hard across the boardwalk between two marsh
    posts. 8 frames, 128 x 112 each (4 cells wide). The two middle cells of the frame's bottom row are the
    boardwalk the swing sweeps; you can only cross while the Time Stone holds it still."""
    fw, fh = 128, 112
    angles = [0, 22, 40, 22, 0, -22, -40, -22]
    sheet = new(fw * len(angles), fh)
    for i, a in enumerate(angles):
        f = new(fw, fh)
        d = ImageDraw.Draw(f)
        # the two posts, standing in the water at each side of the walk
        for px in (10, 104):
            rect(d, px - 1, 18, 16, fh - 18, INK)
            rect(d, px, 18, 14, fh - 18, OLDWOOD[2])
            vline(d, px + 1, 18, fh - 18, OLDWOOD[3])
            vline(d, px + 12, 18, fh - 18, OLDWOOD[1])
            for y in range(30, fh, 14):
                hline(d, px, y, 14, OLDWOOD[1])
            rect(d, px, fh - 14, 14, 14, MOSS[2])                 # slime line where the water was
            hline(d, px, fh - 14, 14, MOSS[3])
        # the crossbeam
        rect(d, 6, 10, 116, 10, INK)
        rect(d, 7, 11, 114, 8, OLDWOOD[2])
        hline(d, 7, 11, 114, OLDWOOD[4])
        hline(d, 7, 18, 114, OLDWOOD[1])
        for bx in (30, 64, 98):                                  # iron straps
            rect(d, bx - 2, 10, 4, 10, SOOTIRON[2])
        # chain and the heavy lantern at its end
        ox, oy = 64, 20
        length = 58
        rad = math.radians(a)
        ex, ey = ox + math.sin(rad) * length, oy + math.cos(rad) * length
        steps = 9
        for k in range(steps + 1):
            t = k / steps
            cx, cy = ox + (ex - ox) * t, oy + (ey - oy) * t
            ellipse(d, int(cx) - 2, int(cy) - 2, 5, 5, SOOTIRON[3] if k % 2 else SOOTIRON[2])
        big = lantern(True, 22, 28)
        big = big.rotate(-a * 0.6, resample=Image.NEAREST, expand=True)
        glow(f, int(ex), int(ey) + 12, 26, GOLD[3], 120)
        f.alpha_composite(big, (int(ex - big.width / 2), int(ey - 2)))
        sheet.alpha_composite(f, (i * fw, 0))
    return sheet


# ================================================================== marsh props

def reed_hut():
    """Moss's reed-cutter hut at the Reed Camp: a timber box on short stilts with a thick reed-thatch roof."""
    img = new(104, 96)
    d = ImageDraw.Draw(img)
    for sx in (12, 46, 82):                                     # stilts
        rect(d, sx, 70, 7, 24, INK)
        rect(d, sx + 1, 70, 5, 24, OLDWOOD[1])
    bevel(d, 8, 44, 88, 34, OLDWOOD)                            # the walls
    for y in range(48, 76, 6):
        hline(d, 9, y, 86, OLDWOOD[1])
    rect(d, 40, 54, 22, 24, INK)                                # door
    rect(d, 42, 56, 18, 22, OLDWOOD[0])
    rect(d, 16, 52, 16, 12, INK)                                # window with lamplight
    rect(d, 17, 53, 14, 10, GOLD[3])
    rect(d, 70, 52, 16, 12, INK)
    rect(d, 71, 53, 14, 10, GOLD[3])
    vline(d, 24, 53, 10, OLDWOOD[1])
    vline(d, 78, 53, 10, OLDWOOD[1])
    # the thatch: layered bundles of reed, darker underneath
    d.polygon([(0, 48), (52, 6), (104, 48), (96, 54), (8, 54)], fill=INK)
    d.polygon([(3, 47), (52, 9), (101, 47), (94, 51), (10, 51)], fill=REED[2])
    r = rng('thatch')
    for row in range(8):
        y = 14 + row * 5
        half = int((y - 9) * 52 / 38)
        for x in range(52 - half + 2, 52 + half - 2, 3):
            c = REED[3] if r.random() < 0.5 else REED[1]
            vline(d, x, y, 4, c)
    hline(d, 8, 51, 88, REED[0])
    d.line([(52, 9), (52, 2)], fill=OLDWOOD[1], width=3)          # ridge pole
    return img


def reeds(seed=0):
    """A clump of tall marsh reeds and two cattails (stands in the water at path edges)."""
    img = new(32, 48)
    d = ImageDraw.Draw(img)
    r = rng('reeds', seed)
    for k in range(9):
        x = 4 + r.randint(0, 22)
        top = 6 + r.randint(0, 18)
        lean = r.randint(-3, 3)
        d.line([(x, 46), (x + lean, top)], fill=INK, width=3)
        d.line([(x, 46), (x + lean, top)], fill=REED[2] if k % 2 else MOSS[3], width=1)
    for k in range(2):
        x = 10 + k * 10 + r.randint(-2, 2)
        top = 4 + r.randint(0, 6)
        d.line([(x, 46), (x, top + 8)], fill=MOSS[2], width=1)
        rect(d, x - 2, top, 5, 10, INK)
        rect(d, x - 1, top + 1, 3, 8, hexc('5a3a20'))
        vline(d, x - 1, top + 1, 8, hexc('7a5432'))
    return img


def dead_tree(seed=0):
    """A drowned marsh tree: grey bark, a few crooked bare branches, moss hanging off them."""
    img = new(72, 96)
    d = ImageDraw.Draw(img)
    r = rng('dtree', seed)
    bark = ramp('2c2c2a', '464640', '64645a', '84847a', 'a6a69a')
    pts = [(36, 94), (34, 70), (38, 48), (33, 28)]
    for (a, b) in zip(pts, pts[1:]):
        d.line([a, b], fill=INK, width=12)
    for (a, b) in zip(pts, pts[1:]):
        d.line([a, b], fill=bark[2], width=9)
        d.line([(a[0] - 3, a[1]), (b[0] - 3, b[1])], fill=bark[3], width=2)
    for (sx, sy, ex, ey) in ((35, 52, 12, 30), (36, 44, 62, 22), (33, 32, 20, 8), (34, 30, 50, 6), (36, 66, 58, 54)):
        ex += r.randint(-3, 3)
        d.line([(sx, sy), (ex, ey)], fill=INK, width=6)
        d.line([(sx, sy), (ex, ey)], fill=bark[2], width=3)
        for k in range(3):                                        # moss strands hanging off the branch
            mx = int(sx + (ex - sx) * (0.4 + k * 0.2))
            my = int(sy + (ey - sy) * (0.4 + k * 0.2))
            ln = r.randint(6, 14)
            d.line([(mx, my), (mx + r.randint(-1, 1), my + ln)], fill=MOSS[3], width=2)
    # the roots spreading into the water
    for dx in (-14, -6, 8, 16):
        d.line([(36, 88), (36 + dx, 95)], fill=bark[1], width=4)
    return img


def lily_pads(seed=0):
    """Two or three lily pads on dark water, one with a pale flower (a ground decal, 32 x 32)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    r = rng('lily', seed)
    for k in range(r.randint(2, 3)):
        x, y = r.randint(2, 18), r.randint(2, 18)
        w = r.randint(9, 13)
        ellipse(d, x, y + 1, w, w - 3, MOSS[0])
        ellipse(d, x, y, w, w - 3, MOSS[3])
        d.polygon([(x + w // 2, y + (w - 3) // 2), (x + w, y + 1), (x + w, y + 4)], fill=BOG[2])
        hline(d, x + 2, y + 2, w // 2, MOSS[4])
    if r.random() < 0.6:
        fx, fy = r.randint(8, 20), r.randint(8, 20)
        for (ox, oy) in ((0, -2), (2, 0), (0, 2), (-2, 0)):
            d.point((fx + ox, fy + oy), fill=hexc('f4d8e8'))
        d.point((fx, fy), fill=GOLD[4])
    return img


def ink_sketch():
    """The hooded writer's mark on the cave wall: a lantern drawn in fresh ink inside six circles (40 x 40)."""
    img = new(40, 40)
    d = ImageDraw.Draw(img)
    ink = hexc('241e46')
    wet = hexc('4a3f8a')
    cx, cy = 20, 20
    for k in range(6):                                          # six circles round the middle, like the six Stones
        a = math.radians(k * 60 - 90)
        x, y = cx + math.cos(a) * 12, cy + math.sin(a) * 12
        d.ellipse([x - 5, y - 5, x + 5, y + 5], outline=ink, width=1)
    rect(d, 16, 13, 9, 3, ink)                                  # the lantern
    d.rectangle([15, 16, 25, 27], outline=ink, width=1)
    vline(d, 20, 16, 11, ink)
    ellipse(d, 18, 19, 5, 6, wet)
    rect(d, 15, 27, 11, 2, ink)
    for (x, y) in ((24, 30), (25, 33), (17, 31)):                # drips: it's still wet
        vline(d, x, y, 3, wet)
    return img


def cave_rubble():
    """A spill of broken rock that closes the cave's north pocket until Jun digs it out (64 x 44)."""
    img = new(64, 44)
    d = ImageDraw.Draw(img)
    r = rng('rubble')
    face = ramp('302d3a', '4a4655', '56525f', '716d7c', '8e8a98')
    for k in range(11):
        w = r.randint(12, 22)
        h = r.randint(10, 16)
        x = r.randint(0, 64 - w)
        y = 8 + r.randint(0, 34 - h) if k > 3 else 26 + r.randint(0, 6)
        ellipse(d, x, y + 2, w, h, INK)
        ellipse(d, x + 1, y, w - 2, h - 2, face[2])
        ellipse(d, x + 3, y + 1, w // 2, h // 3, face[3])
        d.point((x + w // 2, y + h // 2), fill=face[1])
    return img


def sunken_log():
    """A rotten log half under the black water (where a STEP gap was a crossing once, 76 x 26)."""
    img = new(76, 26)
    d = ImageDraw.Draw(img)
    ellipse(d, 0, 6, 76, 20, BOG[1])
    rect(d, 6, 6, 64, 12, INK)
    rect(d, 7, 7, 62, 10, OLDWOOD[1])
    hline(d, 7, 8, 62, OLDWOOD[2])
    for x in (18, 34, 52):
        ellipse(d, x, 8, 5, 4, OLDWOOD[0])                       # holes where it rotted through
    ellipse(d, 64, 6, 12, 12, INK)
    ellipse(d, 65, 7, 10, 10, OLDWOOD[3])
    ellipse(d, 68, 10, 4, 4, OLDWOOD[1])
    for x in (10, 40, 60):                                       # moss along the top
        hline(d, x, 7, 8, MOSS[3])
    for k in range(3):                                           # ripples where it meets the water
        hline(d, 4 + k * 22, 19, 12, BOG[3])
    return img


def ferry_boat():
    """Marisol's ferry: a long flat punt with a lantern on a pole at the stern (104 x 44)."""
    img = new(104, 44)
    d = ImageDraw.Draw(img)
    hull = OLDWOOD
    d.polygon([(4, 22), (14, 38), (90, 38), (102, 22)], fill=INK)
    d.polygon([(7, 23), (16, 36), (88, 36), (99, 23)], fill=hull[2])
    hline(d, 8, 24, 90, hull[4])
    hline(d, 15, 34, 74, hull[1])
    for x in (30, 52, 74):
        rect(d, x, 25, 4, 9, hull[1])
    rect(d, 88, 2, 3, 22, INK)
    vline(d, 89, 2, 22, hull[3])
    img.alpha_composite(lantern(True, 10, 13), (82, 0))
    glow(img, 88, 8, 12, GOLD[3], 90)
    return img


def west_gate(open_=False):
    """Lanternwick's west gate across the boardwalk: two posts, a reed-thatch arch with a row of small lanterns,
    and a plank gate (shut until the town is reached) (112 x 104)."""
    img = new(112, 104)
    d = ImageDraw.Draw(img)
    for px in (6, 92):
        rect(d, px - 1, 26, 16, 78, INK)
        rect(d, px, 26, 14, 78, OLDWOOD[2])
        vline(d, px + 1, 26, 78, OLDWOOD[3])
        vline(d, px + 12, 26, 78, OLDWOOD[1])
    d.polygon([(0, 30), (56, 4), (112, 30), (104, 36), (8, 36)], fill=INK)
    d.polygon([(3, 30), (56, 7), (109, 30), (102, 33), (10, 33)], fill=REED[2])
    for x in range(14, 100, 4):
        vline(d, x, 14 + abs(56 - x) // 4, 16, REED[3] if x % 8 else REED[1])
    for k, x in enumerate(range(22, 96, 14)):
        img.alpha_composite(lantern(k % 2 == 0, 7, 9), (x, 36))
    if not open_:
        for x in range(21, 92, 10):
            rect(d, x, 52, 9, 52, INK)
            rect(d, x + 1, 53, 7, 51, OLDWOOD[2])
            vline(d, x + 1, 53, 51, OLDWOOD[3])
        rect(d, 20, 64, 72, 6, OLDWOOD[1])
        rect(d, 20, 88, 72, 6, OLDWOOD[1])
    return img


def heal_basket():
    """Moss's basket of marsh herbs and a steaming kettle by the camp fire (40 x 30)."""
    img = new(40, 30)
    d = ImageDraw.Draw(img)
    ellipse(d, 2, 12, 22, 16, INK)
    ellipse(d, 3, 12, 20, 14, REED[2])
    for x in range(5, 22, 3):
        vline(d, x, 14, 10, REED[1])
    for (x, y) in ((6, 8), (11, 6), (16, 9)):
        ellipse(d, x, y, 6, 6, MOSS[3])
        d.point((x + 2, y + 1), fill=MOSS[4])
    ellipse(d, 24, 14, 14, 13, INK)
    ellipse(d, 25, 14, 12, 11, SOOTIRON[3])
    hline(d, 27, 16, 6, SOOTIRON[4])
    for k in range(3):
        d.point((30 + k, 10 - k * 3), fill=(230, 236, 240, 160))
    return img


# ================================================================== Lanternwick

TEALWALL = ramp('1e3a3c', '2e5a5a', '467e7a', '6aa29a', '9cc8bc')
CLAYWALL = ramp('4a2c22', '6e4232', '94604a', 'b8846a', 'dcb094')
SKYWALL = ramp('22304a', '344a6a', '4e6a8e', '7290b0', 'a2bcd4')
SAGEWALL = ramp('2e3a28', '465638', '667a52', '8aa072', 'b4c49c')
PLUMWALL = ramp('2c1e30', '463048', '644668', '866690', 'b094b8')
WALLS = {'teal': TEALWALL, 'clay': CLAYWALL, 'sky': SKYWALL, 'sage': SAGEWALL, 'plum': PLUMWALL, 'wood': OLDWOOD}


def thatch_roof(d, x0, x1, top, bottom, seed, pal=REED):
    """A thick reed roof seen from the front: a trapezoid of combed reed bundles with a dark eave."""
    inset = (x1 - x0) * 0.18
    d.polygon([(x0 - 2, bottom + 2), (x0 + inset - 2, top - 2), (x1 - inset + 2, top - 2), (x1 + 2, bottom + 2)], fill=INK)
    d.polygon([(x0, bottom), (x0 + inset, top), (x1 - inset, top), (x1, bottom)], fill=pal[2])
    r = rng('thatch', seed)
    for y in range(int(top) + 2, int(bottom), 4):
        t = (y - top) / max(1, bottom - top)
        lx, rx = x0 + inset * (1 - t), x1 - inset * (1 - t)
        for x in range(int(lx) + 1, int(rx) - 1, 3):
            c = pal[3] if r.random() < 0.45 else (pal[1] if r.random() < 0.4 else pal[2])
            fx = (x - x0) / max(1, x1 - x0)
            c = mix(c, pal[0], max(0.0, fx - 0.6) * 0.6)
            vline(d, x, y, 4, c)
    hline(d, int(x0), int(bottom) - 1, int(x1 - x0), pal[0])
    hline(d, int(x0) + 1, int(bottom) - 3, int(x1 - x0) - 2, pal[1])
    rect(d, int(x0 + inset), int(top) - 4, int(x1 - x0 - 2 * inset), 5, OLDWOOD[1])
    hline(d, int(x0 + inset), int(top) - 4, int(x1 - x0 - 2 * inset), OLDWOOD[3])


def stilt_house(wcells, hcells, wall='teal', roof='thatch', sign=None, lit=False, seed=0, door_at=None, wide_door=False):
    """A Lanternwick house: board walls in a painted colour, a reed or plank roof, round and square windows, a door
    with a lantern on a hook (grey until the town is relit), and the tops of its stilts under the deck.
    Its footprint is wcells x hcells cells; the picture is that wide (+8) and taller for the roof."""
    from chapter2_kit import window, round_window, door, hanging_sign, shingle_roof
    pal = WALLS[wall]
    W = wcells * T + 8
    roof_h = 30 + hcells * 6
    Hh = hcells * T + roof_h
    img = new(W, Hh)
    d = ImageDraw.Draw(img)
    x0, x1 = 4, W - 4
    wall_top = roof_h - 8
    bottom = Hh - 8
    # stilts and the deck edge (under the walls)
    for sx in range(x0 + 6, x1 - 4, 22):
        rect(d, sx, bottom - 6, 6, 14, INK)
        rect(d, sx + 1, bottom - 6, 4, 13, OLDWOOD[1])
    rect(d, x0 - 2, bottom - 8, x1 - x0 + 4, 6, INK)
    rect(d, x0 - 1, bottom - 7, x1 - x0 + 2, 4, OLDWOOD[2])
    hline(d, x0 - 1, bottom - 7, x1 - x0 + 2, OLDWOOD[3])
    # walls: painted boards
    bevel(d, x0, wall_top, x1 - x0, bottom - 8 - wall_top, pal)
    for y in range(wall_top + 4, bottom - 8, 5):
        hline(d, x0 + 1, y, x1 - x0 - 2, pal[1])
        r = rng('board', seed, y)
        for _ in range(2):
            px = x0 + 2 + r.randint(0, x1 - x0 - 6)
            hline(d, px, y - 2, 3, pal[3])
    # windows either side of the door
    dw = 30 if wide_door else 22
    # the door sits centred on the footprint's middle cell (wcells // 2), so the map's door cell lines up with it
    dx = door_at if door_at is not None else 4 + (wcells // 2) * T + T // 2 - dw // 2
    ws = [x for x in range(x0 + 8, x1 - 28, 34) if not (dx - 24 < x < dx + dw + 4)]
    for k, wx in enumerate(ws):
        if k % 3 == 1 and hcells >= 2:
            round_window(d, wx + 10, wall_top + 18, 8)
        else:
            window(d, wx, wall_top + 10, 20, 18, frame=OLDWOOD, lit=lit, shutters=pal if k % 2 == 0 else None)
    door(d, dx, bottom - 8, w=dw, h=34, pal=OLDWOOD, glass=True, lantern=False)
    # the house's own lantern on a hook beside the door: lit or grey
    img.alpha_composite(lantern(lit, 10, 13), (dx + dw + 4, bottom - 46))
    if lit:
        glow(img, dx + dw + 10, bottom - 38, 12, GOLD[3], 90)
    d = ImageDraw.Draw(img)
    # roof
    if roof == 'thatch':
        thatch_roof(d, x0 - 6, x1 + 6, 6, wall_top + 6, seed)
    else:
        shingle_roof(d, x0 - 6, x1 + 6, 8, wall_top + 6, OLDWOOD, seed, inset=10, moss=0.15)
    if sign:
        from pixelart import text_width
        sw = max(28, text_width(sign) + 10)
        hanging_sign(img, dx + dw // 2 - sw // 2, wall_top - 14, text=sign, pal=OLDWOOD)
    return img


def house_boat(wcells, wall='clay', sign=None, lit=False, seed=0):
    """A house-boat moored at the boardwalk (the clinic and the mart): a hull with a cabin on it."""
    from chapter2_kit import window, door, hanging_sign
    pal = WALLS[wall]
    W = wcells * T + 16
    Hh = 112
    img = new(W, Hh)
    d = ImageDraw.Draw(img)
    # hull
    d.polygon([(2, 70), (14, Hh - 4), (W - 14, Hh - 4), (W - 2, 70)], fill=INK)
    d.polygon([(5, 71), (16, Hh - 7), (W - 16, Hh - 7), (W - 5, 71)], fill=OLDWOOD[2])
    for y in (78, 88, 98):
        hline(d, 10, y, W - 20, OLDWOOD[1])
    hline(d, 6, 72, W - 12, OLDWOOD[4])
    # cabin
    bevel(d, 14, 30, W - 28, 42, pal)
    for y in range(34, 70, 5):
        hline(d, 15, y, W - 30, pal[1])
    dx = 8 + (wcells // 2) * T + T // 2 - 11     # centred on the footprint's middle cell
    for wx in range(22, W - 36, 34):
        if abs(wx - dx) > 26:
            window(d, wx, 40, 18, 16, frame=OLDWOOD, lit=lit)
    door(d, dx, 72, w=22, h=32, pal=OLDWOOD, lantern=False)
    # flat roof with a rail and a little chimney
    rect(d, 10, 24, W - 20, 8, INK)
    rect(d, 11, 25, W - 22, 6, OLDWOOD[3])
    hline(d, 11, 25, W - 22, OLDWOOD[4])
    rect(d, W - 40, 8, 10, 17, INK)
    rect(d, W - 39, 9, 8, 15, CLAYWALL[2])
    img.alpha_composite(lantern(lit, 10, 13), (dx + 26, 30))
    if sign:
        hanging_sign(img, 16, 2, text=sign, pal=OLDWOOD)
    return img


def lantern_tree():
    """The Lantern Tree in the festival square: an old willow-like marsh tree with six big lanterns hanging from it,
    drawn dark here (each lantern's light is a separate overlay that shows once that Stone is awake) (160 x 176)."""
    img = new(160, 176)
    d = ImageDraw.Draw(img)
    bark = ramp('2a2420', '44382e', '62503e', '826c52', 'a68e70')
    # trunk and roots
    d.polygon([(66, 176), (72, 96), (88, 96), (96, 176)], fill=INK)
    d.polygon([(68, 175), (74, 98), (86, 98), (93, 175)], fill=bark[2])
    vline(d, 75, 100, 74, bark[3])
    for (ex, ey) in ((50, 175), (110, 175), (58, 170), (104, 170)):
        d.line([(80, 160), (ex, ey)], fill=bark[1], width=6)
    # canopy: drooping willow masses
    r = rng('ltree')
    for k in range(26):
        cx, cy = r.randint(16, 144), r.randint(10, 92)
        rad = r.randint(16, 26)
        ellipse(d, cx - rad, cy - rad // 2, rad * 2, rad + 6, MOSS[1])
    for k in range(40):
        cx, cy = r.randint(16, 144), r.randint(8, 88)
        rad = r.randint(8, 16)
        ellipse(d, cx - rad, cy - rad // 2, rad * 2, rad, MOSS[2] if r.random() < 0.6 else MOSS[3])
    for x in range(14, 148, 4):                                  # hanging strands
        top = 40 + r.randint(0, 40)
        vline(d, x, top, r.randint(18, 40), MOSS[2] if x % 8 else MOSS[1])
    # six hooks with cold lanterns: the lights are overlays
    for (lx, ly) in LANTERN_TREE_SPOTS:
        vline(d, lx + 7, ly - 12, 12, SOOTIRON[2])
        img.alpha_composite(lantern(False, 14, 18), (lx, ly))
    return outline(img, INK)


# where the six lanterns hang on the Lantern Tree (top-left of each lantern, in the tree's own pixels), and their colours
LANTERN_TREE_SPOTS = [(18, 70), (44, 92), (70, 62), (98, 92), (124, 72), (58, 118)]
STONE_COLOURS = {'reality': 'e0343e', 'space': '3a7cf0', 'time': '3ac46a', 'mind': 'f0c43a', 'power': 'a050e0', 'soul': 'f08a2a'}
STONE_ORDER = ['reality', 'space', 'time', 'mind', 'power', 'soul']


def tree_light(stone):
    """One lit lantern for the Lantern Tree in a Stone's colour, with its glow (an overlay, 44 x 48)."""
    c = hexc(STONE_COLOURS[stone])
    pal = [shade(c, 0.45), shade(c, 0.7), c, mix(c, hexc('ffffff'), 0.4), mix(c, hexc('ffffff'), 0.8)]
    img = new(44, 48)
    glow(img, 22, 26, 20, pal[3], 150)
    img.alpha_composite(lantern(True, 14, 18, pal), (14, 14))
    return img


def lamp_post(lit):
    """A street lantern on a tall post (the town's lights: grey until the Warden is beaten) (26 x 64)."""
    img = new(26, 64)
    d = ImageDraw.Draw(img)
    rect(d, 10, 16, 6, 48, INK)
    rect(d, 11, 16, 4, 48, OLDWOOD[2])
    vline(d, 11, 16, 48, OLDWOOD[3])
    rect(d, 6, 60, 14, 4, OLDWOOD[1])
    rect(d, 6, 12, 14, 4, SOOTIRON[2])
    img.alpha_composite(lantern(lit, 14, 16), (5, 0))
    if lit:
        glow(img, 13, 8, 12, GOLD[3], 100)
    return img


def bunting(wcells):
    """Festival bunting: a string of little paper lanterns on a line (wcells wide, 24 high)."""
    W = wcells * T
    img = new(W, 24)
    d = ImageDraw.Draw(img)
    pts = [(x, 4 + int(6 * math.sin(math.pi * x / W))) for x in range(0, W, 2)]
    d.line(pts, fill=SOOTIRON[3], width=1)
    cols = ['e0343e', '3a7cf0', '3ac46a', 'f0c43a', 'a050e0', 'f08a2a']
    for k, x in enumerate(range(8, W - 6, 16)):
        y = 4 + int(6 * math.sin(math.pi * x / W))
        c = hexc(cols[k % 6])
        rect(d, x - 3, y + 2, 7, 9, INK)
        rect(d, x - 2, y + 3, 5, 7, mix(c, hexc('8a8a8a'), 0.55))
    return img


def fog_wall(w=192, h=128):
    """The wall of thick fog over the south boardwalk to the Mirror Grove (until Jun's memory)."""
    import random
    from PIL import ImageChops
    img = new(w, h)
    r = random.Random(7)
    lay = Image.new('L', (w, h), 0)
    ld = ImageDraw.Draw(lay)
    for _ in range(70):
        x, y = r.randrange(w), r.randrange(h)
        rad = r.randint(16, 34)
        ld.ellipse([x - rad, y - rad, x + rad, y + rad], fill=r.randint(140, 230))
    lay = lay.filter(ImageFilter.GaussianBlur(9))
    col = Image.new('RGBA', (w, h), (214, 224, 220, 255))
    edge = Image.new('L', (w, h), 0)
    ImageDraw.Draw(edge).ellipse([8, 8, w - 8, h - 8], fill=255)
    edge = edge.filter(ImageFilter.GaussianBlur(14))
    col.putalpha(ImageChops.multiply(lay.point(lambda v: min(245, int(v * 1.4))), edge))
    img.alpha_composite(col)
    return img


def rope_bridge(wcells):
    """A rope bridge of slats over the canal, seen from above (wcells x 1 cell, plus rope posts)."""
    W = wcells * T
    img = new(W, 40)
    d = ImageDraw.Draw(img)
    for x in range(2, W - 2, 6):
        rect(d, x, 8, 5, 24, INK)
        rect(d, x, 9, 4, 22, OLDWOOD[2] if (x // 6) % 2 else OLDWOOD[3])
    for y in (6, 32):
        d.line([(0, y), (W, y + 2)], fill=REED[1], width=2)
    for x in (0, W - 6):
        rect(d, x, 0, 6, 40, INK)
        rect(d, x + 1, 1, 4, 38, OLDWOOD[1])
    return img


def lantern_shelf(lit_count=3, seed=0):
    """Oona's lantern shelves in the Lantern Hall: three tiers of small lanterns, some lit, most grey (96 x 80).
    Each lantern stands for someone in town; the grey ones belong to people who forgot something."""
    img = new(96, 80)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 0, 96, 80, OLDWOOD)
    for y in (24, 50, 76):
        rect(d, 2, y, 92, 4, OLDWOOD[1])
        hline(d, 2, y, 92, OLDWOOD[3])
    r = rng('lshelf', seed)
    spots = [(x, y) for y in (6, 32, 58) for x in range(6, 88, 14)]
    lit = set(r.sample(range(len(spots)), lit_count))
    for i, (x, y) in enumerate(spots):
        img.alpha_composite(lantern(i in lit, 9, 13), (x, y + 4))
    return img


def frog_tank():
    """Juniper's frog tank: a glass box of reeds and water with three little frogs (48 x 40)."""
    img = new(48, 40)
    d = ImageDraw.Draw(img)
    rect(d, 0, 30, 48, 10, OLDWOOD[1])
    hline(d, 0, 30, 48, OLDWOOD[3])
    rect(d, 2, 4, 44, 27, INK)
    rect(d, 3, 5, 42, 25, hexc('a8c8c0'))
    rect(d, 3, 20, 42, 10, BOG[3])
    for x in (8, 20, 34):
        d.line([(x, 28), (x + 2, 8)], fill=MOSS[2], width=2)
    for (x, y) in ((12, 18), (26, 21), (37, 17)):
        ellipse(d, x, y, 7, 5, hexc('5aa84a'))
        d.point((x + 1, y + 1), fill=INK)
        d.point((x + 5, y + 1), fill=INK)
    hline(d, 4, 6, 18, hexc('e4f4f0'))
    return img


def net_wall():
    """A fishing net hung on the wall with floats and a pair of oars (wall piece, 96 x 56)."""
    img = new(96, 56)
    d = ImageDraw.Draw(img)
    for x in range(4, 92, 8):
        d.line([(x, 4), (x + 4, 52)], fill=REED[3], width=1)
    for y in range(6, 54, 8):
        d.line([(4, y), (92, y + 2)], fill=REED[3], width=1)
    for (x, y) in ((14, 8), (40, 6), (66, 9), (86, 7)):
        ellipse(d, x, y, 7, 7, hexc('d84a3a'))
        d.point((x + 2, y + 1), fill=hexc('f8b0a0'))
    for x in (22, 70):
        d.line([(x, 54), (x + 8, 4)], fill=OLDWOOD[1], width=4)
        d.line([(x, 54), (x + 8, 4)], fill=OLDWOOD[3], width=2)
    return img


def lagoon_chart():
    """Marisol's chart of the lagoon pinned to the wall: the town, the lights out on the water, a dotted route (64 x 48)."""
    img = new(64, 48)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, 64, 48, INK)
    rect(d, 1, 1, 62, 46, hexc('e8dcbc'))
    ellipse(d, 8, 10, 46, 30, hexc('9ab8b0'))
    rect(d, 4, 4, 14, 10, hexc('8a7052'))
    for (x, y) in ((24, 18), (38, 26), (46, 14)):
        d.point((x, y), fill=GOLD[2])
        d.point((x + 1, y), fill=GOLD[2])
    for k in range(0, 40, 4):
        d.point((12 + k, 12 + k // 3), fill=INK)
    for (x, y) in ((3, 3), (59, 3), (3, 43), (59, 43)):
        rect(d, x, y, 2, 2, hexc('c83c30'))
    return img


# ================================================================== the Lantern Lagoon

def lost_light_sheet():
    """A lost light from Lanternwick: a small warm lantern-flame bobbing over the water, as a 3 x 4 'person' sheet
    (32 x 48 frames) so the map can show it as someone you walk up to."""
    sheet = new(3 * T, 4 * 48)
    for row in range(4):
        for col in range(3):
            f = new(T, 48)
            bob = [0, -2, -1][col]
            glow(f, 16, 26 + bob, 15, GOLD[3], 150)
            d = ImageDraw.Draw(f)
            d.polygon([(16, 14 + bob), (22, 26 + bob), (16, 34 + bob), (10, 26 + bob)], fill=GOLD[3])
            d.polygon([(16, 19 + bob), (19, 26 + bob), (16, 31 + bob), (13, 26 + bob)], fill=GOLD[4])
            d.point((16, 26 + bob), fill=(255, 255, 255, 255))
            ellipse(d, 9, 41, 14, 4, GOLD[2][:3] + (90,))                       # its reflection on the water
            sheet.alpha_composite(f, (col * T, row * 48))
    return sheet


def flick_sheet():
    """Flick, the fading lantern-spirit hero: a little lantern body with a flame for a head and two stubby legs,
    as a 3 x 4 walking sheet (down, left, right, up). He's a bit see-through: he's fading."""
    sheet = new(3 * T, 4 * 48)
    for row in range(4):
        for col in range(3):
            f = new(T, 48)
            d = ImageDraw.Draw(f)
            hop = [0, -2, 0][col]
            legs = [(-2, 2), (0, 0), (2, -2)][col]
            glow(f, 16, 22 + hop, 12, GOLD[3], 110)
            d = ImageDraw.Draw(f)
            # legs
            rect(d, 12 + legs[0], 38 + hop, 3, 6, SOOTIRON[1])
            rect(d, 18 + legs[1], 38 + hop, 3, 6, SOOTIRON[1])
            # lantern body
            rect(d, 9, 25 + hop, 14, 14, INK)
            rect(d, 10, 26 + hop, 12, 12, GOLD[3])
            rect(d, 12, 28 + hop, 8, 8, GOLD[4])
            rect(d, 9, 24 + hop, 14, 2, SOOTIRON[2])
            rect(d, 9, 38 + hop, 14, 2, SOOTIRON[2])
            # flame head with eyes (none on the back)
            d.polygon([(16, 8 + hop), (23, 19 + hop), (16, 25 + hop), (9, 19 + hop)], fill=hexc('f08a2a'))
            d.polygon([(16, 12 + hop), (20, 19 + hop), (16, 23 + hop), (12, 19 + hop)], fill=GOLD[3])
            if row != 3:
                ex = {0: (13, 18), 1: (11, 17), 2: (16, 17)}[row]
                if row == 0:
                    d.point((ex[0], ex[1] + hop), fill=INK)
                    d.point((ex[0] + 5, ex[1] + hop), fill=INK)
                else:
                    d.point((ex[0] + 2, ex[1] + hop), fill=INK)
            # fading: knock the whole sprite back a little
            a = f.getchannel('A').point(lambda v: int(v * 0.85))
            f.putalpha(a)
            sheet.alpha_composite(f, (col * T, row * 48))
    return sheet


def lily_whirl_frames():
    """The STILL crossing in the lagoon: a raft of lily pads spun round and round by a little whirlpool, two cells
    across. 8 frames, 96 x 64 each (the two cells it covers sit in the middle: x 16 to 80, y 16 to 48)."""
    fw, fh = 96, 64
    sheet = new(fw * 8, fh)
    r = rng('whirl')
    pads = [(r.uniform(0, 6.28), r.uniform(6, 22), r.randint(9, 13)) for _ in range(9)]
    for i in range(8):
        f = new(fw, fh)
        d = ImageDraw.Draw(f)
        for k in range(4):                                       # the spinning water
            rad = 30 - k * 6
            d.arc([48 - rad - 10, 32 - rad * 0.55, 48 + rad + 10, 32 + rad * 0.55], i * 45 + k * 60, i * 45 + k * 60 + 200,
                  fill=WISP[2][:3] + (150,) if k % 2 else BOG[4][:3] + (200,), width=2)
        for (a0, rr, w) in pads:
            a = a0 + i * 0.785
            x, y = 48 + math.cos(a) * rr * 1.5, 32 + math.sin(a) * rr * 0.6
            ellipse(d, int(x - w / 2), int(y - w / 3) + 1, w, int(w * 0.66), MOSS[0])
            ellipse(d, int(x - w / 2), int(y - w / 3), w, int(w * 0.66), MOSS[3])
            hline(d, int(x - w / 4), int(y - w / 6), max(2, w // 3), MOSS[4])
        sheet.alpha_composite(f, (i * fw, 0))
    return sheet


# ================================================================== the Mirror Grove

GLASS4 = ramp('3a4a5a', '6a8296', 'a6bccc', 'd6e6ee', 'f6fcff')
SILVERBARK = ramp('3a3a44', '5a5a66', '84848e', 'acacb4', 'd4d4da')


def mirror_tree(seed=0):
    """A Mirror Grove tree: a pale silver trunk and a crown of flat glassy leaves that catch the light (40 x 64)."""
    img = new(40, 64)
    d = ImageDraw.Draw(img)
    r = rng('mtree', seed)
    rect(d, 16, 30, 8, 34, INK)
    rect(d, 17, 30, 6, 34, SILVERBARK[2])
    vline(d, 18, 30, 34, SILVERBARK[4])
    vline(d, 22, 30, 34, SILVERBARK[1])
    for k in range(14):
        cx, cy = r.randint(4, 34), r.randint(4, 34)
        w, h = r.randint(6, 12), r.randint(4, 8)
        d.polygon([(cx, cy - h // 2), (cx + w // 2, cy), (cx, cy + h // 2), (cx - w // 2, cy)], fill=INK)
        d.polygon([(cx, cy - h // 2 + 1), (cx + w // 2 - 1, cy), (cx, cy + h // 2 - 1), (cx - w // 2 + 1, cy)],
                  fill=GLASS4[2] if r.random() < 0.6 else GLASS4[1])
        d.point((cx - 1, cy - 1), fill=GLASS4[4])
    return img


def grove_lamp(lit):
    """A lantern hanging from a crooked silver post in the Fog Maze: light it to fill your lamp (28 x 60)."""
    img = new(28, 60)
    d = ImageDraw.Draw(img)
    rect(d, 6, 8, 5, 52, INK)
    rect(d, 7, 8, 3, 52, SILVERBARK[2])
    rect(d, 6, 6, 18, 4, INK)
    rect(d, 7, 7, 16, 2, SILVERBARK[3])
    vline(d, 20, 9, 5, SOOTIRON[2])
    if lit:
        glow(img, 20, 22, 13, GOLD[3], 130)
    img.alpha_composite(lantern(lit, 10, 13), (15, 13))
    return img


def spirit_lantern(lit):
    """A glass spirit lantern on a short stone post (one tile, 32 x 48): grey and empty until GLOW lights it."""
    img = new(32, 48)
    d = ImageDraw.Draw(img)
    rect(d, 11, 30, 10, 16, hexc('5a5c66'))
    rect(d, 9, 44, 14, 4, hexc('3a3c44'))
    rect(d, 12, 30, 3, 14, hexc('7a7c86'))
    if lit:
        glow(img, 16, 18, 15, mix(hexc('f08a2a'), hexc('ffffff'), 0.4), 150)
    rect(d, 9, 6, 14, 3, SOOTIRON[1])
    rect(d, 10, 9, 12, 18, GLASS4[1] if not lit else hexc('ffd49a'))
    rect(d, 12, 11, 8, 14, GLASS4[2] if not lit else hexc('fff2d8'))
    if lit:
        ellipse(d, 13, 13, 6, 9, hexc('f08a2a'))
    vline(d, 16, 9, 18, SOOTIRON[1])
    rect(d, 9, 27, 14, 3, SOOTIRON[1])
    d.polygon([(10, 6), (16, 1), (22, 6)], fill=SOOTIRON[2])
    return img


def stair_down():
    """Steps cut down into the dark under the grove's roots (2 cells wide, 64 x 40)."""
    img = new(64, 40)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, 64, 40, INK)
    for k in range(5):
        y = 2 + k * 7
        c = mix(SILVERBARK[3], hexc('101018'), k / 5)
        rect(d, 3 + k * 2, y, 58 - k * 4, 6, c)
        hline(d, 3 + k * 2, y, 58 - k * 4, shade(c, 1.2))
    return img


def fog_texture():
    """A soft, tiling fog texture (128 x 128): blurred noise, white with a green-grey tint, mostly see-through."""
    import random
    size = 128
    base = Image.new('L', (size, size), 0)
    r = random.Random(4)
    d = ImageDraw.Draw(base)
    for _ in range(70):
        x, y = r.randrange(size), r.randrange(size)
        rad = r.randint(10, 30)
        v = r.randint(60, 160)
        for (ox, oy) in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size)):   # wrap so the tile repeats
            d.ellipse([x - rad + ox, y - rad + oy, x + rad + ox, y + rad + oy], fill=v)
    base = base.filter(ImageFilter.GaussianBlur(9))
    img = Image.new('RGBA', (size, size), (214, 226, 218, 0))
    img.putalpha(base.point(lambda v: int(60 + v * 0.75)))
    return img


def contact_sheet(props):
    W = 1400
    sheet = Image.new('RGBA', (W, 2400), (36, 48, 42, 255))
    x, y, row_h = 10, 10, 0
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
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'chapter4_kit.png'))


def make_props():
    return {
        'lantern_gate': gate_frames(),
        'gold_post': gold_post(True),
        'wisp': wisp_sheet(),
        'reed_hut': reed_hut(),
        'reeds_a': reeds(0), 'reeds_b': reeds(1), 'reeds_c': reeds(2),
        'dead_tree_a': dead_tree(0), 'dead_tree_b': dead_tree(1),
        'lily_a': lily_pads(0), 'lily_b': lily_pads(1), 'lily_c': lily_pads(2),
        'ink_sketch_lantern': ink_sketch(),
        'cave_rubble': cave_rubble(),
        'sunken_log': sunken_log(),
        'ferry_boat': ferry_boat(),
        'west_gate_shut': west_gate(False),
        'heal_basket': heal_basket(),
        'west_gate_open': west_gate(True),
        'lw_lantern_hall': stilt_house(8, 3, 'plum', 'thatch', 'LANTERN HALL', seed=1),
        'lw_inn': stilt_house(7, 3, 'clay', 'shingle', 'INN', seed=2),
        'lw_ferry_house': stilt_house(5, 2, 'sky', 'thatch', 'FERRY', seed=3),
        'lw_home_juniper': stilt_house(4, 2, 'sage', 'thatch', seed=4),
        'lw_home_sedge': stilt_house(4, 2, 'wood', 'shingle', seed=5),
        'lw_home_a': stilt_house(4, 2, 'teal', 'thatch', seed=6),
        'lw_home_b': stilt_house(4, 2, 'clay', 'thatch', seed=7),
        'lw_clinic_boat': house_boat(5, 'teal', 'CLINIC', seed=8),
        'lw_mart_boat': house_boat(5, 'clay', 'MART', seed=9),
        'lantern_tree': lantern_tree(),
        'lamp_post_grey': lamp_post(False), 'lamp_post_lit': lamp_post(True),
        'bunting_6': bunting(6),
        'fog_wall': fog_wall(),
        'rope_bridge_4': rope_bridge(4),
        **{'tree_light_' + s: tree_light(s) for s in STONE_ORDER},
        'lantern_shelf_a': lantern_shelf(3, 0), 'lantern_shelf_b': lantern_shelf(2, 1),
        'frog_tank': frog_tank(), 'net_wall': net_wall(), 'lagoon_chart': lagoon_chart(),
        'lily_whirl': lily_whirl_frames(),
        'mirror_tree_a': mirror_tree(0), 'mirror_tree_b': mirror_tree(1), 'mirror_tree_c': mirror_tree(2),
        'grove_lamp_unlit': grove_lamp(False), 'grove_lamp_lit': grove_lamp(True), 'stair_down': stair_down(),
        'spirit_lantern_cold': spirit_lantern(False), 'spirit_lantern_lit': spirit_lantern(True), 'flick_preview': flick_sheet(), 'lost_light_preview': lost_light_sheet(),
    }


def main():
    props = make_props()
    for name, img in props.items():
        save(img, name)
    os.makedirs(FIELD, exist_ok=True)
    fog_texture().save(os.path.join(FIELD, 'mire_fog.png'))
    people = os.path.join(ROOT, 'assets', 'overworld', 'people')
    lost_light_sheet().save(os.path.join(people, 'lost_light.png'))
    flick_sheet().save(os.path.join(people, 'flick.png'))
    contact_sheet(props)
    print('chapter 4 kit: %d props' % len(props))


if __name__ == '__main__':
    main()
