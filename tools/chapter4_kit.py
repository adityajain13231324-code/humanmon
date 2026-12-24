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
    }


def main():
    props = make_props()
    for name, img in props.items():
        save(img, name)
    os.makedirs(FIELD, exist_ok=True)
    fog_texture().save(os.path.join(FIELD, 'mire_fog.png'))
    contact_sheet(props)
    print('chapter 4 kit: %d props' % len(props))


if __name__ == '__main__':
    main()
