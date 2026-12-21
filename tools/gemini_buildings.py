"""Gemini pack 5 buildings, fitted onto the town plots (used by tools/make_town.py and tools/make_kogane_art.py).

The full-size cut-outs live in tools/art/buildings/ (made by tools/use_gemini_pack_5.py from the owner's pack).

fit(name, w, h, ...) shrinks one onto a plot of w x h tiles and returns a Fitted picture plus:
  - the door column(s) that line up with the door Gemini drew (the picture is nudged sideways, at most half a
    tile, so the drawn door sits exactly on that column; the town maker puts the door warp there),
  - a name plate painted on the picture (CENTER, MART, ...), because Gemini left the boards blank,
  - where the windows, porch lamps and chimney are, for the night lights and chimney smoke.

LOOK holds what was measured by eye on each picture, as fractions of its width / height (0..1, left/top = 0).
"""
import functools
import os

import numpy as np
from scipy import ndimage
from PIL import Image, ImageDraw, ImageFilter

from pixelart import draw_text, hexc, shade, text_width

T = 32
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art', 'buildings')

# door: centre of the door; double: the door spans two columns (its centre goes on a tile edge)
# erase: boxes made see-through (a bit of Gemini's picture that clashes with the town)
# sign: centre of the name plate; smoke: chimney top; lamps: porch lamps; windows: boxes that glow at night
# (Hopewell finds its glass by colour instead, see glass()); pale-glass Kogane paper screens are listed by hand.
LOOK = {
    'hw_red_house': dict(door=0.50, smoke=(0.20, 0.03), lamps=[(0.62, 0.80)]),
    'hw_blue_house': dict(door=0.50, lamps=[(0.61, 0.79)]),
    'hw_brick_house': dict(door=0.49, smoke=(0.20, 0.03), lamps=[(0.63, 0.77)]),   # redrawn Dec 21 2026
    'hw_porch_house': dict(door=0.50, lamps=[(0.61, 0.68)]),                        # redrawn Dec 21 2026
    # Clockspire kit houses (Gemini, Dec 21 2026): door = door centre, sign = where the name board goes
    'gem_cs_house_a': dict(door=0.29),
    'gem_cs_clockshop': dict(door=0.39, sign=(0.52, 0.79), sign_c=(120, 78, 44)),
    'gem_cs_post': dict(door=0.50, sign=(0.64, 0.75), sign_c=(160, 40, 40)),
    'gem_cs_mend': dict(door=0.50, sign=(0.50, 0.66), sign_c=(52, 110, 70)),
    'gem_cs_bakery': dict(door=0.56, sign=(0.73, 0.65), sign_c=(150, 60, 40)),
    'gem_cs_library': dict(door=0.60, sign=(0.74, 0.77), sign_c=(40, 60, 110)),
    'gem_cs_station': dict(door=0.44, sign=(0.59, 0.59), sign_c=(120, 78, 44)),
    'gem_oq_foundry': dict(door=0.50, sign=(0.36, 0.77), sign_c=(90, 70, 50)),
    'gem_oq_workshop': dict(door=0.41, extra=86),
    'gem_oq_house_1': dict(door=0.50),
    'gem_oq_house_2': dict(door=0.50),
    'gem_oq_house_3': dict(door=0.31),
    'gem_oq_house_4': dict(door=0.68),
    # Skystep Haven kit houses (Gemini, Dec 22 2026)
    'gem_haven_workshop': dict(door=0.47, extra=72, sign=(0.95, 0.73), sign_c=(120, 78, 44)),
    'gem_haven_house_wren': dict(door=0.48),
    'gem_haven_house_bell': dict(door=0.32),
    'gem_haven_lodge': dict(door=0.53, extra=60, sign=(0.79, 0.75), sign_c=(40, 110, 110)),
    'hw_lab': dict(door=0.50, double=True, sign=(0.50, 0.575)),
    'hw_center': dict(door=0.51, sign=(0.51, 0.665), lamps=[(0.31, 0.73), (0.69, 0.73)]),
    'hw_mart': dict(door=0.78, sign=(0.50, 0.32)),
    'hw_comics': dict(door=0.22, sign=(0.48, 0.33)),
    'hw_cafe': dict(door=0.435, sign=(0.435, 0.49), smoke=(0.18, 0.03), erase=[(0.873, 0.495, 1.0, 0.69)]),   # no hanging sign
    'hw_school': dict(door=0.44, double=True, sign=(0.44, 0.695)),
    'hw_town_hall': dict(door=0.50, double=True, sign=(0.50, 0.535), lamps=[(0.20, 0.82), (0.80, 0.82)]),
    'hw_library': dict(door=0.82, sign=(0.82, 0.585), lamps=[(0.66, 0.77), (0.975, 0.77)]),
    'kg_dark_machiya': dict(door=0.42, sign=(0.42, 0.635),
                            windows=[(0.25, 0.30, 0.75, 0.37), (0.60, 0.67, 0.85, 0.77)]),
    'kg_lantern_machiya': dict(door=0.42, sign=(0.42, 0.64), lamps=[(0.83, 0.70)],
                               windows=[(0.30, 0.30, 0.75, 0.40), (0.53, 0.67, 0.75, 0.85)]),
    'kg_noren_machiya': dict(door=0.61, windows=[(0.20, 0.31, 0.75, 0.40), (0.25, 0.68, 0.45, 0.88)]),
    'kg_green_machiya': dict(door=0.49, windows=[(0.15, 0.32, 0.85, 0.45), (0.38, 0.68, 0.62, 0.88)]),
    'kg_small_house': dict(door=0.68, windows=[(0.30, 0.30, 0.70, 0.42), (0.20, 0.62, 0.40, 0.75)]),
    'kg_dojo': dict(door=0.55, sign=(0.55, 0.42), windows=[(0.20, 0.62, 0.40, 0.85), (0.66, 0.62, 0.82, 0.85)]),
    'kg_bathhouse': dict(door=0.45, sign=(0.45, 0.605), smoke=(0.18, 0.01),
                         windows=[(0.30, 0.35, 0.70, 0.42), (0.10, 0.68, 0.28, 0.78), (0.72, 0.68, 0.90, 0.78)]),
    'kg_market': dict(door=0.57, sign=(0.50, 0.435), windows=[(0.20, 0.28, 0.80, 0.38), (0.40, 0.70, 0.75, 0.85)]),
    'kg_tea_stall': dict(door=0.40, sign=(0.30, 0.36), windows=[(0.10, 0.42, 0.50, 0.60)]),
    'kg_shrine': dict(door=0.50, windows=[(0.42, 0.50, 0.58, 0.70)]),
    'kg_pagoda': dict(door=0.50),
    'kg10_pagoda': dict(door=0.50, sign=(0.50, 0.78), lamps=[(0.20, 0.88), (0.80, 0.88)]),
    # Gemini pack 9 (tools/use_gemini_pack_9.py): one big building per picture, so they stay sharp on the map.
    'kg9_house_slate': dict(door=0.36, lamps=[(0.09, 0.72), (0.80, 0.72)],
                            windows=[(0.24, 0.41, 0.69, 0.51), (0.57, 0.71, 0.74, 0.82)]),
    'kg9_house_lantern': dict(door=0.41, lamps=[(0.58, 0.75)],
                              windows=[(0.46, 0.30, 0.66, 0.41), (0.14, 0.71, 0.30, 0.82), (0.64, 0.71, 0.82, 0.82)]),
    'kg9_house_indigo': dict(door=0.31, lamps=[(0.13, 0.69)],
                             windows=[(0.50, 0.40, 0.70, 0.51), (0.51, 0.64, 0.70, 0.75)]),
    'kg9_house_garden': dict(door=0.35, windows=[(0.33, 0.41, 0.58, 0.54), (0.54, 0.66, 0.70, 0.78)]),
    'kg9_house_potter': dict(door=0.355, windows=[(0.28, 0.25, 0.48, 0.35), (0.10, 0.61, 0.23, 0.73),
                                                  (0.51, 0.61, 0.64, 0.73)]),
    'kg9_house_fisher': dict(door=0.70, windows=[(0.18, 0.58, 0.55, 0.72)]),
    'kg9_house_corner': dict(door=0.475, windows=[(0.29, 0.42, 0.50, 0.53), (0.21, 0.72, 0.31, 0.81),
                                                  (0.66, 0.54, 0.76, 0.61)]),
    'kg9_house_small': dict(door=0.60, lamps=[(0.10, 0.60)], windows=[(0.22, 0.57, 0.41, 0.76)]),
    'kg9_inn': dict(door=0.425, sign=(0.42, 0.58), lamps=[(0.06, 0.71), (0.76, 0.72)],
                    windows=[(0.21, 0.39, 0.82, 0.47), (0.14, 0.70, 0.27, 0.79), (0.56, 0.70, 0.71, 0.79)]),
    'kg9_mill': dict(door=0.505, lamps=[(0.48, 0.75)], windows=[(0.24, 0.43, 0.62, 0.53), (0.51, 0.70, 0.67, 0.80)]),
}


@functools.lru_cache(maxsize=None)
def source(name):
    return Image.open(os.path.join(ART, name + '.png')).convert('RGBA')


def shrink(im, size, sharp=False):
    """Downscales cut-out pixel art: colour from a premultiplied box filter, then hard alpha.
    sharp=True (the Kogane buildings, drawn small by Gemini and shrunk a lot) uses a Lanczos filter and a light
    unsharp mask instead, so tiles, lattice and beams stay crisp rather than smearing into mush.
    Each channel is shrunk on its own (as a float image): Pillow premultiplies RGBA by itself when resizing, so
    premultiplying here as well counted the see-through part twice and lit every edge pixel up (a light rim)."""
    a = np.array(im.convert('RGBA')).astype(np.float32)
    al = a[..., 3] / 255.0
    planes = [a[..., k] * al for k in range(3)] + [a[..., 3]]
    how = Image.LANCZOS if sharp else Image.BOX
    small = np.stack([np.array(Image.fromarray(p, 'F').resize(size, how)) for p in planes], axis=-1)
    alpha = np.clip(small[..., 3], 0, 255)
    cover = np.maximum(alpha / 255.0, 1e-6)
    small[..., :3] = np.where(alpha[..., None] > 0, small[..., :3] / cover[..., None], 0)
    small[..., 3] = np.where(alpha >= 110, 255, 0)
    out = Image.fromarray(np.clip(np.round(small), 0, 255).astype('uint8'), 'RGBA')
    if sharp:
        rgb = out.convert('RGB').filter(ImageFilter.UnsharpMask(radius=1.2, percent=90, threshold=2))
        out = Image.merge('RGBA', (*rgb.split(), out.getchannel('A')))
    return out


def defringe(piece, band=4, keep=0.6):
    """Removes the pale rim Gemini's white background leaves around a cut-out (the white edge on trees).
    Each pixel near the edge is treated as a mix of the object's colour (its nearest solid inner pixel) and white:
    mostly-white mixes are dropped, the rest get the white taken back out of their colour."""
    a = np.array(piece).astype(float)
    solid = a[..., 3] > 0
    if not solid.any():
        return piece
    depth = ndimage.distance_transform_edt(solid)
    inner = depth > band
    if not inner.any():
        inner = depth >= depth.max()
    _, (iy, ix) = ndimage.distance_transform_edt(~inner, return_indices=True)
    rim = solid & ~inner
    P = a[..., :3]
    F = P[iy, ix]
    gap = np.clip(255.0 - F, 0, None).sum(2)
    mix = np.where(gap > 30, np.clip(255.0 - P, 0, None).sum(2) / np.maximum(gap, 1), 1.0)
    mix = np.clip(mix, 0.0, 1.0)
    whiteish = (P.mean(2) > 190) & ((P.max(2) - P.min(2)) < 70)
    drop = rim & whiteish & (mix < keep)
    fix = rim & ~drop & (mix < 0.98)
    m = np.maximum(mix, 0.05)[..., None]
    un = np.clip((P - (1 - m) * 255.0) / m, 0, 255)
    P[fix] = un[fix]
    a[..., :3] = P
    a[..., 3] = np.where(drop, 0, a[..., 3])
    # a last pass: any near-white pixel still touching the outside goes too
    solid = a[..., 3] > 0
    edge = solid & ~ndimage.binary_erosion(solid)
    lum, sat = a[..., :3].mean(2), a[..., :3].max(2) - a[..., :3].min(2)
    a[..., 3] = np.where(edge & (lum > 215) & (sat < 60), 0, a[..., 3])
    return Image.fromarray(a.astype('uint8'), 'RGBA')


def firm_edge(im):
    """Pale pixels on the outer edge (left from Gemini's white background, or lit too brightly to read against grass)
    take a darker shade of the colour just inside them, like the coloured outlines the game's own art has."""
    a = np.array(im).astype(float)
    solid = a[..., 3] > 0
    inner = ndimage.binary_erosion(solid)
    edge = solid & ~inner
    if not inner.any():
        return im
    _, (iy, ix) = ndimage.distance_transform_edt(~inner, return_indices=True)
    lum = a[..., :3].mean(2)
    pale = edge & (lum > 175)
    a[..., :3][pale] = a[..., :3][iy, ix][pale] * 0.78
    return Image.fromarray(np.clip(a, 0, 255).astype('uint8'), 'RGBA')


def red_roof(im, bands):
    """Turns the orange-brown roof tiles inside the given row bands (fractions of the height) brick red."""
    a = np.array(im).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a[..., :3].max(axis=2), a[..., :3].min(axis=2)
    warm = (r >= g) & (g >= b) & (mx - mn > 40) & (a[..., 3] > 0)
    rows = np.zeros(warm.shape, bool)
    for y0, y1 in bands:
        rows[int(y0 * im.height):int(y1 * im.height)] = True
    m = warm & rows
    lum = (r + g + b) / 3
    a[..., 0] = np.where(m, np.clip(lum * 1.55 + 18, 0, 255), r)
    a[..., 1] = np.where(m, lum * 0.52, g)
    a[..., 2] = np.where(m, lum * 0.42, b)
    return Image.fromarray(a.astype('uint8'), 'RGBA')


def name_plate(img, cx, cy, text, c):
    """A small painted board with white capitals, centred on (cx, cy)."""
    d = ImageDraw.Draw(img)
    c = tuple(c[:3]) + (255,)
    tw = text_width(text)
    w, h = tw + 10, 13
    x, y = int(round(cx - w / 2)), int(round(cy - h / 2))
    x = max(0, min(img.width - w, x))
    d.rectangle([x - 1, y - 1, x + w, y + h], fill=(40, 30, 34, 255))
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=shade(c, 0.6))
    d.rectangle([x + 1, y + 1, x + w - 2, y + h - 2], fill=c)
    d.line([x + 1, y + 1, x + w - 2, y + 1], fill=shade(c, 1.25))
    draw_text(img, x + 5, y + 3, text, (255, 255, 255, 255))


def glass(img):
    """Window glass in a Hopewell building: light, clearly blue pixels below the roof line."""
    a = np.array(img).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = (r + g + b) / 3
    m = (a[..., 3] > 0) & (b - r > 28) & (b > 150) & (lum > 140)
    m[: int(img.height * 0.35)] = False
    return m


def window_light(img, box, seed=0):
    """Night light for one window box of a Kogane building, as (core, halo) alpha arrays the size of the box.
    The light comes from inside, so it shows in the dark gaps of the wooden lattice and through paper and blinds,
    while the slats stay dark and the pale plaster around the window stays unlit. It is a little stronger at the
    bottom (the lamp stands on the floor) and each window gets its own brightness."""
    x0, y0, x1, y1 = (int(round(v)) for v in box)
    a = np.array(img.crop((x0, y0, x1, y1))).astype(float)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    lum = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    sat = (np.max(a[..., :3], -1) - np.min(a[..., :3], -1)) / 255
    gap = np.clip((0.52 - lum) / 0.40, 0, 1) ** 0.8              # dark openings between the slats
    paper = np.clip((lum - 0.55) / 0.25, 0, 1) * (sat > 0.12)     # warm paper / bamboo blinds
    plaster = (lum > 0.72) & (sat < 0.12)
    core = np.maximum(gap, 0.45 * paper)
    core[plaster] = 0
    core[al < 128] = 0
    h = core.shape[0]
    core *= (0.78 + 0.22 * np.linspace(0, 1, h))[:, None]          # brighter towards the floor
    rnd = np.random.default_rng(seed)
    core *= rnd.uniform(0.82, 1.0)
    return core


def silhouette_shadow(img, down=5, right=2, alpha=62):
    """A soft shadow the shape of the building, shifted down and right; drawn under it, only its lower edge shows."""
    a = np.array(img)[..., 3] > 0
    out = np.zeros((img.height + down, img.width + right, 4), np.uint8)
    out[down:, right:][a] = (20, 50, 30, alpha)
    return Image.fromarray(out, 'RGBA')


class Fitted:
    def __init__(self, img, doors, smoke, lamps, windows, glass_mask):
        self.img = img                # padded so that centring it on the plot puts the door on its column
        self.doors = doors            # door columns, counted from the plot's left edge
        self.smoke = smoke            # chimney top in picture pixels, or None
        self.lamps = lamps            # porch lamps in picture pixels
        self.windows = windows        # glowing window boxes (x0, y0, x1, y1) in picture pixels
        self.glass = glass_mask       # bool array the size of img (Hopewell), or None
        self.over = 0                 # pixels above the plot, set by fit()
        self.empty_cols = []          # plot columns with no building in them (left walkable), set by fit()
        self.empty_cells = []         # (column, row) plot cells the picture leaves (nearly) empty, set by fit()
        self.shadow = silhouette_shadow(img)   # place at the picture's top-left corner


def fit(name, w, h, extra=56, flip=False, sign=None, sign_c=None, recolor=None):
    """Shrinks building `name` onto a w x h tile plot. extra = how far it may rise above the plot (pixels)."""
    look = LOOK[name]
    pic = source(name)
    if name.startswith('kg'):
        pic = defringe(pic)          # no pale rim from Gemini's white background (the mill's white edge)
    for x0, y0, x1, y1 in look.get('erase', []):
        a = np.array(pic)
        a[round(y0 * pic.height):round(y1 * pic.height), round(x0 * pic.width):round(x1 * pic.width), 3] = 0
        pic = Image.fromarray(a, 'RGBA')
    if recolor == 'red_roof':
        pic = red_roof(pic, [(0.0, 0.34), (0.50, 0.63)])
    Wp, Hp = w * T, h * T
    k = min((Wp + 8) / pic.width, (Hp + extra) / pic.height)
    sw, sh = max(1, round(pic.width * k)), max(1, round(pic.height * k))
    s = shrink(pic, (sw, sh), sharp=name.startswith('kg'))
    if name.startswith('kg'):
        s = firm_edge(s)
    fx = lambda f: 1 - f if flip else f       # noqa: E731
    if flip:
        s = s.transpose(Image.FLIP_LEFT_RIGHT)
    door_px = (Wp - sw) / 2 + fx(look['door']) * sw          # where the drawn door lands if centred
    if look.get('double'):
        edge = int(round(door_px / T))
        edge = max(1, min(w - 1, edge))
        doors = [edge - 1, edge]
        shift = edge * T - door_px
    else:
        col = int(door_px // T)
        col = max(0, min(w - 1, col))
        doors = [col]
        shift = col * T + T / 2 - door_px
    shift = int(round(shift))
    pad = abs(shift) * 2
    img = Image.new('RGBA', (sw + pad, sh))
    left = pad if shift > 0 else 0
    img.alpha_composite(s, (left, 0))
    px = lambda fxy: (left + fx(fxy[0]) * sw, fxy[1] * sh)  # noqa: E731
    if sign:
        cx, cy = px(look['sign'])
        name_plate(img, cx, cy, sign, sign_c)
    smoke = px(look['smoke']) if look.get('smoke') else None
    lamps = [px(p) for p in look.get('lamps', [])]
    wins = []
    for x0, y0, x1, y1 in look.get('windows', []):
        a, b = px((x0, y0)), px((x1, y1))
        wins.append((min(a[0], b[0]), a[1], max(a[0], b[0]), b[1]))
    out = Fitted(img, doors, smoke, lamps, wins, glass(img) if name.startswith('hw_') else None)
    out.over = max(0, sh - Hp)
    out.empty_cols = empty_columns(img, w, h)
    out.empty_cells = empty_cells(img, w, h)
    return out


def cell_cover(img, w, h):
    """How much of each plot cell (rows x columns, 0 to 1) the picture covers. The picture sits on the plot the way
    the town makers draw it: centred across, its bottom on the plot's bottom row (a tall roof rises above the plot)."""
    a = np.array(img)[..., 3] > 0
    left = (w * T - img.width) // 2
    top = h * T - img.height
    cover = np.zeros((h, w))
    for r in range(h):
        for c in range(w):
            y0, y1 = max(0, r * T - top), max(0, (r + 1) * T - top)
            x0, x1 = max(0, c * T - left), max(0, (c + 1) * T - left)
            cover[r, c] = a[y0:y1, x0:x1].sum() / float(T * T)
    return cover


def empty_cells(img, w, h, least=0.10):
    """Plot cells with (almost) nothing of the building drawn in them, that you can reach from outside the plot
    without walking through the building. The plots are squares, but most pictures are shorter or narrower (a low
    roof leaves the top rows as plain grass), and a blocked empty cell is an invisible wall: you bump into grass far
    from the house. The town makers leave these cells walkable. least: the share of a cell the picture may cover
    (a roof tip, a lamp) and still count as empty."""
    cover = cell_cover(img, w, h)
    empty = {(c, r) for r in range(h) for c in range(w) if cover[r, c] <= least}
    todo = [(c, r) for (c, r) in empty if c in (0, w - 1) or r in (0, h - 1)]
    seen = set(todo)
    while todo:
        c, r = todo.pop()
        for n in ((c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)):
            if n in empty and n not in seen:
                seen.add(n)
                todo.append(n)
    return sorted(seen)


def empty_columns(img, w, h, least=0.08):
    """Plot columns the (narrower) picture leaves completely empty. The town makers leave these walkable, so the
    player never bumps into an invisible wall beside a building."""
    a = np.array(img)[..., 3] > 0
    left = (w * T - img.width) // 2
    out = []
    for c in range(w):
        x0, x1 = max(0, c * T - left), max(0, c * T - left + T)
        cover = [a[max(0, img.height - (h - r) * T):img.height - (h - r - 1) * T, x0:x1] for r in range(h)]
        if all(blk.size == 0 or blk.mean() <= least for blk in cover):
            out.append(c)
    return out
