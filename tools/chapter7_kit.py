"""The Chapter 7 art kit: the Fading Road, Hollowmere and the Blank (docs/CHAPTER7.md). Original art, drawn in code.

    python tools/chapter7_kit.py      # writes every tile and prop, plus a contact sheet

Chapter 7 is where colour runs out. Its maps are first painted in full colour with Hopewell's own drawing kit
(tools/make_town.py: grass, trees, bushes, houses), then the Blank's "erase" is applied on top (drain()): colour
fades towards white paper and only the pencil lines of things stay, like a sketch nobody finished. How much is erased
comes from a strength map, so the Fading Road can go from green at one end to blank at the other, and Hollowmere can
be kept in full colour for the moment the story gives it back.

Writes:
  assets/overworld/kit/chapter7/tiles/<name>.png   32x32 ground: grass, path, tall grass, erased paper (the STEP gap and
                                                   the edge of the world), flagstones, the Blank's floor and its void
  assets/overworld/kit/chapter7/props/<name>.png   the white crystal (SMASH), the Whiteout (STILL), the Tears, the Lock
                                                   stand, a well, the Fading Road camp, sketch-people markers...
  tools/preview/chapter7_kit.png                   every piece on one sheet
"""
import math
import os
import sys
import types

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if 'gemini_buildings' not in sys.modules:
    # make_town fits the owner's Gemini buildings onto Hopewell's plots when it loads; Chapter 7 draws its own houses,
    # so a small stand-in skips that step (and its scipy need).
    _stub = types.ModuleType('gemini_buildings')

    class _Fit:
        def __init__(self, *a, **k):
            self.doors, self.over, self.smoke = [1], 0, None
    _stub.fit = lambda *a, **k: _Fit()
    sys.modules['gemini_buildings'] = _stub
import make_town as mt  # noqa: E402
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter7')
T = 32
P = mt.P
PAPER = (244, 244, 248)
PENCIL = (86, 88, 108)


def save(img, kind, name):
    path = os.path.join(KIT, kind, name + '.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def prop(name):
    return Image.open(os.path.join(KIT, 'props', name + '.png')).convert('RGBA')


def tile(name):
    return Image.open(os.path.join(KIT, 'tiles', name + '.png')).convert('RGBA')


# ================================================================== the erase

def drain(img, strength):
    """Erases colour: `strength` is a float array (h, w) from 0 (untouched) to 1 (a pencil sketch on white paper)."""
    a = np.array(img.convert('RGBA')).astype(float)
    rgb, al = a[..., :3], a[..., 3]
    lum = rgb @ np.array([0.3, 0.59, 0.11])
    raw = lum
    lum = (lum + np.roll(lum, 1, 0) + np.roll(lum, -1, 0) + np.roll(lum, 1, 1) + np.roll(lum, -1, 1)) / 5.0   # grass specks fade out
    edge = np.zeros_like(lum)
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        sh = np.roll(np.roll(lum, dy, 0), dx, 1)
        edge = np.maximum(edge, np.abs(lum - sh))
        sha = np.roll(np.roll(al, dy, 0), dx, 1)
        edge = np.maximum(edge, np.abs(al - sha) * 0.6)
    line = np.clip((edge - 16) / 40.0, 0, 1)[..., None]
    shadow = np.clip((120 - raw) / 160.0, 0, 0.35)[..., None]      # dark areas keep a little grey wash
    sketch = np.array(PAPER) * (1 - line) + np.array(PENCIL) * line
    sketch = sketch * (1 - shadow) + np.array([200, 202, 212]) * shadow
    grey = np.repeat(lum[..., None], 3, -1)
    tint = rgb * 0.5 + grey * 0.5
    sketch = sketch * 0.88 + (tint * 0.35 + np.array(PAPER) * 0.65) * 0.12
    s = np.clip(strength, 0, 1)[..., None]
    out = rgb * (1 - s) + sketch * s
    res = np.dstack([np.clip(out, 0, 255), al]).astype(np.uint8)
    return Image.fromarray(res, 'RGBA')


def strength_east_west(w, h, white_at, colour_at, seed=7, blotch=0.22):
    """A strength map that is 1 (erased) at x <= white_at px and 0 at x >= colour_at px, with soft white blotches
    creeping ahead of the edge."""
    xs = np.arange(w)[None, :].repeat(h, 0).astype(float)
    t = np.clip((colour_at - xs) / float(colour_at - white_at), 0, 1)
    t = t * t * (3 - 2 * t)
    r = np.random.default_rng(seed)
    small = r.random((h // 48 + 2, w // 48 + 2))
    noise = np.array(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 255
    return np.clip(t + (noise - 0.5) * blotch * np.sin(t * math.pi) * 2, 0, 1)


# ================================================================== tiles

def tile_grass(seed=0):
    img = new(T, T, P['grass'])
    d = ImageDraw.Draw(img)
    r = rng('g7', seed)
    for _ in range(r.randint(3, 5)):
        px, py = r.randint(3, 24), r.randint(4, 26)
        for ox, oy, c in ((0, 2, 'grass_d'), (1, 1, 'grass_d'), (2, 2, 'grass_d'), (3, 0, 'grass_d'), (4, 2, 'grass_d'),
                          (1, 2, 'grass_l'), (3, 1, 'grass_hi')):
            d.point((px + ox, py + oy), fill=P[c])
    if seed == 3:
        for ox, oy in ((9, 9), (13, 11), (11, 6)):
            d.point((ox, oy + 1), fill=P['grass_d'])
            d.point((ox, oy), fill=(248, 232, 110, 255))
    return img


def tile_path(seed=0):
    img = new(T, T, P['path'])
    d = ImageDraw.Draw(img)
    r = rng('p7', seed)
    for _ in range(14):
        x, y = r.randint(0, 31), r.randint(0, 31)
        d.point((x, y), fill=P['path_s'] if r.random() < 0.6 else P['path_l'])
    for _ in range(2):
        x, y = r.randint(3, 27), r.randint(3, 27)
        ellipse(d, x, y, 3, 2, P['path_d'])
        d.point((x + 1, y), fill=P['path_l'])
    return img


def tile_tall(seed=0):
    img = mt.tall_grass_tile()
    if seed:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img


def tile_erased(seed=0):
    """Paper where the world has been erased: white, with the faint cross-hatching of something rubbed out."""
    img = new(T, T, (238, 238, 244, 255))
    d = ImageDraw.Draw(img)
    r = rng('e7', seed)
    for k in range(5):
        x = r.randint(-8, 30)
        y = r.randint(0, 31)
        d.line([(x, y), (x + 9, y - 6)], fill=(214, 216, 226, 255))
    for _ in range(6):
        d.point((r.randint(0, 31), r.randint(0, 31)), fill=(252, 252, 255, 255))
    return img


def tile_flag(seed=0):
    img = new(T, T, P['stone'])
    d = ImageDraw.Draw(img)
    off = 8 if seed % 2 else 0
    for y in (0, 16):
        hline(d, 0, y, T, P['stone_d'])
        for x in range(off if y == 0 else (off + 8) % 16, T, 16):
            vline(d, x, y, 16, P['stone_d'])
    r = rng('f7', seed)
    for _ in range(6):
        d.point((r.randint(0, 31), r.randint(0, 31)), fill=P['stone_l'])
    return img


def tile_blank(seed=0):
    """The Blank's floor: a page, with the faint ruled lines of a notebook that was never written in."""
    img = new(T, T, (250, 250, 253, 255))
    d = ImageDraw.Draw(img)
    for y in (7, 23):
        hline(d, 0, y, T, (226, 230, 242, 255))
    if seed == 1:
        d.point((12, 15), fill=(206, 210, 226, 255))
    return img


def tile_blankvoid(seed=0):
    """Off the page: a cold pale blue-white that goes on forever, with flecks of lost colour."""
    img = new(T, T, (214, 220, 236, 255))
    d = ImageDraw.Draw(img)
    r = rng('bv', seed)
    for _ in range(5):
        d.point((r.randint(0, 31), r.randint(0, 31)), fill=(232, 236, 248, 255))
    if seed == 2:
        cols = [(232, 58, 58, 255), (58, 106, 232, 255), (63, 174, 90, 255), (240, 138, 40, 255), (160, 80, 224, 255), (240, 196, 58, 255)]
        d.point((r.randint(2, 29), r.randint(2, 29)), fill=cols[r.randint(0, 5)])
    return img


def tile_plank(seed=0):
    img = new(T, T, P['plank'])
    d = ImageDraw.Draw(img)
    for y in range(0, T, 8):
        hline(d, 0, y, T, P['plank_d'])
        hline(d, 0, y + 1, T, P['plank_l'])
    return img


# ================================================================== props

def white_crystal():
    """A cluster of white crystal the Blank has grown over the road (SMASH)."""
    img = new(34, 36)
    d = ImageDraw.Draw(img)
    shards = [((8, 35), (4, 14), (11, 6), (15, 35)), ((14, 35), (13, 4), (20, 0), (24, 35)), ((22, 35), (24, 12), (31, 16), (31, 35))]
    for k, s in enumerate(shards):
        d.polygon(s, fill=(224, 228, 244, 255))
        d.line([s[1], s[2]], fill=(255, 255, 255, 255))
        d.line([s[2], s[3]], fill=(176, 182, 206, 255))
        d.line([(s[0][0] + 2, s[0][1] - 2), (s[1][0] + 2, s[1][1] + 3)], fill=(246, 248, 255, 255))
    for (x, y) in ((9, 18), (19, 10), (27, 22)):
        d.point((x, y), fill=(255, 255, 255, 255))
    return outline(img, (70, 74, 100, 255))


def whiteout_frames():
    """The Whiteout (STILL): a whirl of torn white scraps filling a narrow pass. 4 frames of 64x64."""
    out = new(256, 64)
    for f in range(4):
        fr = new(64, 64)
        d = ImageDraw.Draw(fr)
        for k in range(26):
            a = k * 0.62 + f * (math.pi / 8)
            rad = 6 + (k % 9) * 2.6
            x = 32 + math.cos(a) * rad
            y = 34 + math.sin(a) * rad * 0.8 - (k % 5)
            w = 3 + k % 3
            d.polygon([(x, y), (x + w, y - 1), (x + w + 1, y + 2), (x + 1, y + 3)],
                      fill=(250, 250, 255, 255) if k % 3 else (210, 214, 232, 255))
            if k % 4 == 0:
                d.point((x + 1, y + 1), fill=(120, 124, 150, 255))
        for k in range(3):
            a = f * 0.5 + k * 2.1
            d.arc([14 + k * 3, 16 + k * 3, 50 - k * 3, 52 - k * 3], math.degrees(a), math.degrees(a) + 100, fill=(226, 230, 246, 255))
        out.alpha_composite(fr, (f * 64, 0))
    return out


def tear(w, h, seed=0):
    """A Tear: the white rip the Blank comes through. Jagged, bright at the core, with flecks of colour pulled in."""
    img = new(w, h)
    d = ImageDraw.Draw(img)
    r = rng('tear', seed)
    cx = w / 2
    pts_l, pts_r = [], []
    n = 16
    for i in range(n + 1):
        y = 4 + (h - 8) * i / n
        half = (w * 0.3) * math.sin(math.pi * i / n) ** 0.8 + 2
        zig = (w * 0.09) * (1 if i % 2 else -1) * math.sin(math.pi * i / n)
        pts_l.append((cx - half - r.randint(0, max(1, w // 14)) + zig, y))
        pts_r.append((cx + half + r.randint(0, max(1, w // 14)) + zig * 0.6, y))
    poly = pts_l + pts_r[::-1]
    glow = new(w, h)
    gd = ImageDraw.Draw(glow)
    gd.polygon(poly, fill=(236, 240, 255, 150))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(5)))
    d.polygon(poly, fill=(246, 248, 255, 255))
    inner = [((x - cx) * 0.55 + cx, y) for (x, y) in poly]
    d.polygon(inner, fill=(255, 255, 255, 255))
    for i in range(len(poly) - 1):
        d.line([poly[i], poly[i + 1]], fill=(40, 38, 62, 255))
    cols = [(232, 58, 58, 255), (58, 106, 232, 255), (63, 174, 90, 255), (240, 138, 40, 255), (160, 80, 224, 255), (240, 196, 58, 255)]
    for k in range(10):
        x, y = cx + r.randint(-int(w * 0.45), int(w * 0.45)), r.randint(6, h - 6)
        d.point((x, y), fill=cols[k % 6])
    return img


def lock_stand():
    """The Lock: Comet Hollow's brass instrument's twin, big and set on a worn plinth, in Hollowmere's square."""
    dev = Image.open(os.path.join(ROOT, 'assets', 'overworld', 'comet_hollow', 'device_answer.png')).convert('RGBA')
    bbox = dev.getbbox()
    dev = dev.crop(bbox)
    img = new(max(140, dev.width + 12), dev.height + 26)
    d = ImageDraw.Draw(img)
    py = dev.height - 6
    rect(d, 2, py, img.width - 4, 28, P['stone_d'])
    rect(d, 4, py, img.width - 8, 6, P['stone_l'])
    rect(d, 4, py + 6, img.width - 8, 16, P['stone'])
    for x in range(8, img.width - 6, 20):
        vline(d, x, py + 6, 16, P['stone_d'])
    img.alpha_composite(dev, ((img.width - dev.width) // 2, 0))
    return outline(img, INK7)


def well():
    img = new(48, 52)
    d = ImageDraw.Draw(img)
    ellipse(d, 4, 26, 40, 22, P['stone_d'])
    ellipse(d, 6, 26, 36, 18, P['stone'])
    ellipse(d, 11, 29, 26, 11, hexc('2a3448'))
    rect(d, 7, 4, 4, 30, P['trunk'])
    rect(d, 37, 4, 4, 30, P['trunk'])
    d.polygon([(2, 8), (24, 0), (46, 8)], fill=hexc('8a5a3a'))
    hline(d, 8, 12, 32, P['plank_d'])
    vline(d, 24, 12, 12, hexc('c8b890'))
    rect(d, 21, 22, 6, 5, P['plank'])
    return outline(img, INK7)


def milestone():
    img = new(32, 44)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([6, 6, 26, 42], 6, fill=P['stone'])
    rect(d, 20, 8, 5, 34, P['stone_d'])
    hline(d, 9, 16, 12, P['stone_d'])
    hline(d, 9, 21, 9, P['stone_d'])
    hline(d, 9, 26, 11, P['stone_d'])
    return outline(img, INK7)


def house(style, seed=0):
    specs = [
        dict(w=5, h=4, roof='gable', roof_c=hexc('a05a4a'), wall='siding', wall_c=hexc('f0dcb8'), doors=[2], door_c=hexc('6a4a2a'),
             windows=[0.7, 3.7], chimney=True, over=14, flowerbox=True, curtains=hexc('f8e8a8')),
        dict(w=4, h=4, roof='gable', roof_c=hexc('4a7a9a'), wall='brick', wall_c=hexc('d89a78'), doors=[1], door_c=hexc('3a4a6a'),
             windows=[2.6], over=14, pots=True),
        dict(w=6, h=4, roof='gable', roof_c=hexc('5a8a4a'), wall='stone', wall_c=hexc('e0d8c6'), doors=[3], door_c=hexc('7a4a2a'),
             windows=[0.8, 1.8, 4.6], chimney=True, over=14, dormers=[1.5, 4.5]),
        dict(w=5, h=5, roof='gable', roof_c=hexc('8a6aa8'), wall='siding', wall_c=hexc('f4ecdc'), doors=[2], door_c=hexc('5a3a7a'),
             windows=[0.7, 3.6], over=20, gable=True, shutters=hexc('8a6aa8'), flowerbox=True),
    ]
    return mt.draw_building(specs[style % len(specs)])


def tree(kind, seed):
    return mt.obj_tree(kind, seed)


def bush(seed):
    return mt.obj_bush(seed)


INK7 = hexc('24283a')


def make_props():
    props = {
        'white_crystal': white_crystal(),
        'whiteout': whiteout_frames(),
        'tear_small': tear(64, 96, 1),
        'tear_big': tear(104, 136, 2),
        'lock_stand': lock_stand(),
        'well': well(),
        'milestone': milestone(),
    }
    for k in range(4):
        props['house_%d' % k] = house(k)
    return props


def make_tiles():
    tiles = {}
    for k in range(4):
        tiles['grass_%d' % k] = tile_grass(k)
    for k in range(3):
        tiles['path_%d' % k] = tile_path(k)
        tiles['flag_%d' % k] = tile_flag(k)
        tiles['blankvoid_%d' % k] = tile_blankvoid(k)
    for k in range(2):
        tiles['tall_%d' % k] = tile_tall(k)
        tiles['erased_%d' % k] = tile_erased(k)
        tiles['blank_%d' % k] = tile_blank(k)
    tiles['plank_0'] = tile_plank(0)
    return tiles


def main():
    props, tiles = make_props(), make_tiles()
    for n, im in props.items():
        save(im, 'props', n)
    for n, im in tiles.items():
        save(im, 'tiles', n)
    x, y, rowh = 4, 4, 0
    sheet = new(900, 700, (60, 64, 76, 255))
    for n, im in list(props.items()) + list(tiles.items()):
        if x + im.width > 896:
            x, y, rowh = 4, y + rowh + 6, 0
        sheet.alpha_composite(im, (x, y))
        x += im.width + 6
        rowh = max(rowh, im.height)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'chapter7_kit.png'))
    print('chapter 7 kit: %d props, %d tiles' % (len(props), len(tiles)))


if __name__ == '__main__':
    main()
