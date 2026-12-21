"""The Chapter 2 art kit: textures and props drawn once as separate pictures, then placed on the maps.

    python tools/chapter2_kit.py          # writes every tile and prop, plus a contact sheet

Writes:
  assets/overworld/kit/chapter2/tiles/<name>.png    32x32 textures (planks, flagstones, floors, walls, rock)
  assets/overworld/kit/chapter2/props/<name>.png    buildings, the Wind Bell, tents, lamps, towers, ruins...
  tools/preview/chapter2_kit.png                    every piece on one sheet, for checking by eye

The map makers (make_skystep_haven.py, make_skysteps.py, make_cable_trail.py, make_haven_rooms.py) load these
files with kit.prop(name) / kit.tile(name) and place them; re-run this script first after changing a piece.

Style: the game's 2x FireRed look. Light comes from the top left. Every solid piece has a dark 1px outline, three to
five tones per material, a highlight edge and a darker base, and a soft shadow is added when it's placed.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, draw_text, text_width

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter2')
T = 32
INK = hexc('2a2230')


def ramp(*hexes):
    return [hexc(h) for h in hexes]


# ------------------------------------------------------------------ palettes (dark -> light)
SLATE = ramp('1c2550', '2c3c78', '4560ac', '6884cc', '9ab2e6')
TEAL = ramp('17363f', '245866', '35809e', '5aa6c4', '94cde0')
RUST = ramp('4a1e16', '7a3424', 'a84c34', 'cc6a4a', 'e8987a')
MOSSY = ramp('1f3a2a', '2f5a3a', '467e4c', '68a45e', '9cc884')
PLASTER = ramp('9e8c6a', 'c8b48e', 'e4d6b4', 'f4ead0', 'fffaea')
TIMBER = ramp('2e1c12', '4e301c', '6e4628', '925e34', 'b67e4c')
STONE = ramp('34322f', '57534c', '7c7870', 'a29d93', 'c6c1b6')
ROCK = ramp('2c241e', '4a3c30', '6a5844', '8e7a5e', 'b4a080')
EARTH = ramp('2a1c14', '45301e', '64462a', '86603a')
PLANK = ramp('4a2e16', '6e4826', '96683a', 'b88650', 'd8a870')
IRON = ramp('1e2228', '343a44', '505864', '76808e', 'a4aeba')
BRASS = ramp('4a3210', '7a5418', 'b07e28', 'd8a845', 'f4d88a')
CLOTH_W = ramp('8a8676', 'b8b4a2', 'dedacb', 'f4f1e6', 'ffffff')
GLASS = ramp('2a4a6a', '4a78a0', '7aacd0', 'b4daf0', 'eaf8ff')
LEAF = ramp('1e3e22', '2e6032', '46883e', '68b052', '9ad874')
FLAGS = [hexc('d8443a'), hexc('f0c040'), hexc('3c8ce0'), hexc('4aa85a'), hexc('f4f0e4')]
LAMP = ramp('b86a20', 'e8a040', 'f8d070', 'fff0b8')


def save(img, kind, name):
    path = os.path.join(KIT, kind, name + '.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def prop(name):
    """Load a finished prop picture from the kit folder (what the map makers place)."""
    return Image.open(os.path.join(KIT, 'props', name + '.png')).convert('RGBA')


def tile(name):
    return Image.open(os.path.join(KIT, 'tiles', name + '.png')).convert('RGBA')


def tiled(name, w, h):
    """A w x h picture filled with a tile."""
    t = tile(name)
    out = new(w, h)
    for y in range(0, h, t.height):
        for x in range(0, w, t.width):
            out.alpha_composite(t, (x, y))
    return out


def noise_fill(d, x, y, w, h, base, lo, hi, seed, density=0.08):
    rect(d, x, y, w, h, base)
    r = rng('nf', seed)
    for _ in range(int(w * h * density)):
        px, py = x + r.randrange(max(1, w)), y + r.randrange(max(1, h))
        d.point((px, py), fill=lo if r.random() < 0.6 else hi)


def bevel(d, x, y, w, h, pal, ink=INK, light=True):
    """A box in a material ramp: ink outline, mid fill, light top-left edge, dark bottom-right edge."""
    rect(d, x, y, w, h, ink)
    rect(d, x + 1, y + 1, w - 2, h - 2, pal[2])
    if light:
        hline(d, x + 1, y + 1, w - 2, pal[3])
        vline(d, x + 1, y + 1, h - 2, pal[3])
    hline(d, x + 1, y + h - 2, w - 2, pal[1])
    vline(d, x + w - 2, y + 1, h - 2, pal[1])


# ================================================================== tiles

def tile_flagstone(seed=0):
    """Square-cut paving stones, two per tile each way, with mortar lines and worn tops."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, STONE[1])
    for (sx, sy, w, h) in ((0, 0, 16, 16), (16, 0, 16, 16), (0, 16, 10, 16), (10, 16, 22, 16)):
        r = rng('flag', seed, sx, sy)
        base = mix(STONE[3], STONE[2], r.random() * 0.5)
        rect(d, sx + 1, sy + 1, w - 2, h - 2, base)
        hline(d, sx + 1, sy + 1, w - 2, shade(base, 1.12))
        vline(d, sx + 1, sy + 1, h - 2, shade(base, 1.08))
        hline(d, sx + 1, sy + h - 2, w - 2, shade(base, 0.86))
        vline(d, sx + w - 2, sy + 1, h - 2, shade(base, 0.88))
        for _ in range(4):
            d.point((sx + r.randint(3, w - 4), sy + r.randint(3, h - 4)), fill=shade(base, 0.9))
        if r.random() < 0.3:
            d.line([(sx + 4, sy + h - 5), (sx + 8, sy + h - 8)], fill=shade(base, 0.8))
    return img


def tile_deck(vertical=False, seed=0, sky=True):
    """A bridge deck: planks across the way you walk, with thin gaps where you can see the sky below."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    gap = hexc('6f9ec8') if sky else PLANK[0]
    rect(d, 0, 0, T, T, gap)
    r = rng('deck', vertical, seed)
    pos = 0
    while pos < T:
        pw = 7 if r.random() < 0.7 else 6
        tone = PLANK[2] if r.random() < 0.55 else (PLANK[3] if r.random() < 0.5 else mix(PLANK[2], PLANK[1], 0.4))
        inset = r.randint(0, 2)
        if vertical:       # walking north-south: planks run east-west
            rect(d, inset, pos, T - inset - r.randint(0, 2), pw - 1, tone)
            hline(d, inset, pos, T - inset - 2, shade(tone, 1.14))
            hline(d, inset, pos + pw - 2, T - inset - 2, shade(tone, 0.8))
            for nx in (4, T - 6):
                d.point((nx, pos + 2), fill=IRON[1])
            gx = r.randint(8, 22)
            hline(d, gx, pos + 3, r.randint(4, 8), shade(tone, 0.88))
        else:              # walking east-west: planks run north-south
            rect(d, pos, inset, pw - 1, T - inset - r.randint(0, 2), tone)
            vline(d, pos, inset, T - inset - 2, shade(tone, 1.14))
            vline(d, pos + pw - 2, inset, T - inset - 2, shade(tone, 0.8))
            for ny in (4, T - 6):
                d.point((pos + 2, ny), fill=IRON[1])
            gy = r.randint(8, 22)
            vline(d, pos + 3, gy, r.randint(4, 8), shade(tone, 0.88))
        pos += pw
    return img


def tile_floor_wood(seed=0):
    """Interior floorboards: long boards with staggered ends, grain and knots."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    tones = [hexc('a8703e'), hexc('b47c48'), hexc('9c6636'), hexc('ac7444')]
    for row in range(4):
        y = row * 8
        r = rng('fw', seed, row)
        cut = r.randint(4, 28)
        for (x0, x1, k) in ((0, cut, 0), (cut, T, 1)):
            c = tones[(row * 2 + k + seed) % 4]
            rect(d, x0, y, x1 - x0, 8, c)
            hline(d, x0, y, x1 - x0, shade(c, 1.1))
            hline(d, x0, y + 7, x1 - x0, shade(c, 0.72))
            for _ in range(2):
                gx = r.randint(x0, max(x0, x1 - 6))
                hline(d, gx, y + r.randint(2, 5), r.randint(3, 6), shade(c, 0.9))
        vline(d, cut, y, 8, shade(tones[0], 0.65))
        d.point((cut + 2, y + 3), fill=shade(tones[0], 0.6))
    return img


def tile_rug(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, T, T, hexc('8a3a34'))
    for k in range(0, T, 8):
        d.polygon([(k, 16), (k + 4, 12), (k + 8, 16), (k + 4, 20)], fill=hexc('d8a84a'))
    hline(d, 0, 4, T, hexc('2c4a7a'))
    hline(d, 0, 27, T, hexc('2c4a7a'))
    return img


def tile_plaster(seed=0):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    noise_fill(d, 0, 0, T, T, PLASTER[3], PLASTER[2], PLASTER[4], ('pl', seed), 0.06)
    return img


def tile_grass_sky(seed=0):
    """Island-top grass, a touch cooler and windier than the valley grass, with blades leaning one way."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    base = hexc('6ab84c')
    rect(d, 0, 0, T, T, base)
    r = rng('gsky', seed)
    for _ in range(9):
        x, y = r.randint(1, 29), r.randint(2, 30)
        d.line([(x, y), (x + 2, y - 3)], fill=hexc('4f9a3c'))
        d.point((x + 2, y - 3), fill=hexc('8ad866'))
    return img


# ================================================================== buildings

def shingle_roof(d, x0, x1, top, bottom, pal, seed, inset=8, ridge=True, moss=0.0):
    """The front slope of a roof seen from above-front: rows of shingles that widen toward the eave."""
    rows = max(2, (bottom - top) // 7)
    for i in range(rows):
        y = top + i * (bottom - top) / rows
        yb = top + (i + 1) * (bottom - top) / rows
        t = (i + 0.5) / rows
        lx = x0 + inset * (1 - t)
        rx = x1 - inset * (1 - t)
        light = pal[3] if i < rows * 0.35 else pal[2]
        if i == rows - 1:
            light = mix(pal[2], pal[1], 0.4)
        d.polygon([(lx, y), (rx, y), (rx + inset / rows, yb), (lx - inset / rows, yb)], fill=light)
        r = rng('shingle', seed, i)
        off = 0 if i % 2 == 0 else 5
        sx = lx - 10 + off
        while sx < rx + 2:
            w = 10
            tone = light if r.random() < 0.8 else (shade(light, 0.92) if r.random() < 0.6 else shade(light, 1.06))
            fx = (sx - x0) / max(1, (x1 - x0))
            tone = mix(tone, pal[1], max(0.0, fx - 0.55) * 0.55)          # the right end of the roof is in shade
            tone = mix(tone, pal[4], max(0.0, 0.25 - fx) * 0.5)            # the left end catches the sun
            a, b = max(lx - inset / rows, sx), min(rx + inset / rows, sx + w - 1)
            if b > a:
                d.rectangle([a, y + 1, b, yb - 1], fill=tone)
                d.line([(a, y + 1), (b, y + 1)], fill=shade(tone, 1.12))
                d.line([(b, y + 1), (b, yb - 1)], fill=pal[1])
                if moss and r.random() < moss:
                    d.point((a + 2, yb - 2), fill=MOSSY[3])
                    d.point((a + 3, yb - 2), fill=MOSSY[2])
            sx += w
        d.line([(lx - inset / rows, yb), (rx + inset / rows, yb)], fill=pal[0])
        d.line([(lx - inset / rows + 1, yb - 1), (rx + inset / rows - 1, yb - 1)], fill=mix(light, pal[1], 0.5))
    # the outline of the slope and the ridge cap
    d.line([(x0 + inset, top), (x0, bottom)], fill=pal[0], width=2)
    d.line([(x1 - inset, top), (x1, bottom)], fill=pal[0], width=2)
    if ridge:
        rect(d, x0 + inset - 2, top - 4, x1 - x0 - 2 * inset + 4, 5, pal[1])
        hline(d, x0 + inset - 1, top - 4, x1 - x0 - 2 * inset + 2, pal[3])
        for k in range(int(x0 + inset), int(x1 - inset), 6):
            vline(d, k, top - 3, 3, pal[0])
        hline(d, x0 + inset - 2, top - 5, x1 - x0 - 2 * inset + 4, INK)


def window(d, x, y, w=20, h=20, frame=None, curtain=None, shutters=None, box=False, lit=False, arch=False):
    frame = frame or TIMBER
    if shutters:
        for sx in (x - 7, x + w + 1):
            bevel(d, sx, y, 6, h, shutters)
            for k in range(y + 3, y + h - 2, 3):
                hline(d, sx + 1, k, 4, shutters[1])
    rect(d, x - 1, y - 1, w + 2, h + 2, INK)
    rect(d, x, y, w, h, frame[2])
    gx, gy, gw, gh = x + 2, y + 2, w - 4, h - 4
    if arch:
        d.ellipse([gx, gy - 2, gx + gw - 1, gy + gw - 2], fill=frame[2])
    for k in range(gh):
        c = mix(GLASS[3], GLASS[1], k / gh) if not lit else mix(LAMP[3], LAMP[1], k / gh)
        hline(d, gx, gy + k, gw, c)
    d.line([(gx + 2, gy + gh - 4), (gx + gw - 4, gy + 1)], fill=GLASS[4] if not lit else LAMP[3])
    d.line([(gx + 5, gy + gh - 2), (gx + gw - 2, gy + 4)], fill=mix(GLASS[4], GLASS[3], 0.5) if not lit else LAMP[3])
    vline(d, x + w // 2, gy, gh, frame[1])
    hline(d, gx, y + h // 2, gw, frame[1])
    if curtain:
        d.polygon([(gx, gy), (gx + 6, gy), (gx, gy + 9)], fill=curtain)
        d.polygon([(gx + gw - 1, gy), (gx + gw - 7, gy), (gx + gw - 1, gy + 9)], fill=curtain)
        d.line([(gx, gy), (gx + gw - 1, gy)], fill=shade(curtain, 0.7))
    rect(d, x - 2, y + h, w + 4, 3, frame[3])
    hline(d, x - 2, y + h + 2, w + 4, frame[1])
    hline(d, x - 3, y + h + 3, w + 6, INK)
    if box:
        bx, by = x - 1, y + h + 3
        bevel(d, bx, by, w + 2, 6, TIMBER)
        r = rng('box', x, y)
        for k in range(bx + 2, bx + w, 4):
            c = [hexc('e85c6a'), hexc('f8d040'), hexc('fafafa'), hexc('b870e0'), hexc('f08a40')][r.randrange(5)]
            ellipse(d, k, by - 4 + r.randint(0, 2), 4, 4, c)
            d.point((k + 1, by - 1), fill=LEAF[2])


def round_window(d, cx, cy, r=6, frame=None):
    frame = frame or TIMBER
    ellipse(d, cx - r - 1, cy - r - 1, 2 * r + 2, 2 * r + 2, INK)
    ellipse(d, cx - r, cy - r, 2 * r, 2 * r, frame[2])
    ellipse(d, cx - r + 2, cy - r + 2, 2 * r - 4, 2 * r - 4, GLASS[2])
    ellipse(d, cx - r + 3, cy - r + 3, r - 2, r - 2, GLASS[3])
    vline(d, cx, cy - r + 2, 2 * r - 4, frame[1])
    hline(d, cx - r + 2, cy, 2 * r - 4, frame[1])


def door(d, x, bottom, w=22, h=34, pal=None, glass=True, lantern=True, mat=False):
    """A plank door with iron straps, a little arched window and a lantern bracket beside it."""
    pal = pal or TIMBER
    y = bottom - h
    rect(d, x - 3, y - 3, w + 6, h + 3, INK)
    rect(d, x - 2, y - 2, w + 4, h + 2, TIMBER[3])
    rect(d, x, y, w, h, pal[2])
    for k in range(x + 5, x + w - 1, 5):
        vline(d, k, y + 1, h - 1, pal[1])
    vline(d, x + 1, y, h, pal[3])
    for sy in (y + 7, y + h - 9):
        rect(d, x + 1, sy, w - 2, 2, IRON[1])
        d.point((x + 3, sy), fill=IRON[3])
    if glass:
        d.ellipse([x + 5, y + 3, x + w - 6, y + 13], fill=GLASS[2])
        rect(d, x + 5, y + 8, w - 10, 5, GLASS[2])
        d.line([(x + 7, y + 11), (x + 11, y + 5)], fill=GLASS[4])
        vline(d, x + w // 2, y + 4, 9, pal[1])
    rect(d, x + w - 6, y + h // 2 + 2, 3, 3, BRASS[3])
    d.point((x + w - 6, y + h // 2 + 2), fill=BRASS[4])
    rect(d, x - 4, bottom - 2, w + 8, 2, STONE[2])
    if lantern:
        lx = x + w + 6
        rect(d, lx - 1, y + 4, 6, 2, IRON[1])
        vline(d, lx + 3, y + 5, 4, IRON[1])
        rect(d, lx, y + 9, 7, 9, IRON[0])
        rect(d, lx + 1, y + 10, 5, 7, LAMP[2])
        rect(d, lx + 2, y + 11, 2, 4, LAMP[3])


def hanging_sign(img, x, y, text=None, icon=None, pal=None):
    """A wooden board on an iron bracket, with pixel lettering or a little picture."""
    d = ImageDraw.Draw(img)
    pal = pal or TIMBER
    w = max(28, text_width(text) + 10) if text else 22
    rect(d, x - 2, y, w + 8, 2, IRON[1])
    vline(d, x + 2, y + 2, 3, IRON[1])
    vline(d, x + w + 2, y + 2, 3, IRON[1])
    bevel(d, x, y + 5, w + 4, 13, pal)
    if text:
        draw_text(img, x + 5, y + 8, text, (250, 240, 214, 255))
    if icon == 'gear':
        cx, cy = x + 13, y + 11
        for a in range(0, 360, 45):
            rr = math.radians(a)
            d.rectangle([cx + math.cos(rr) * 5 - 1, cy + math.sin(rr) * 5 - 1, cx + math.cos(rr) * 5 + 1, cy + math.sin(rr) * 5 + 1], fill=BRASS[3])
        ellipse(d, cx - 4, cy - 4, 8, 8, BRASS[3])
        ellipse(d, cx - 1, cy - 1, 3, 3, pal[1])
    return w + 8


def shade_box(img, x, y, w, h, rgb, alpha):
    """Darken a box of a picture by laying a see-through colour over it. (Drawing a see-through colour straight
    onto a picture would replace its pixels and punch a hole you can see the ground through.)"""
    if alpha <= 0 or w <= 0 or h <= 0:
        return
    lay = new(img.width, img.height)
    ImageDraw.Draw(lay).rectangle([x, y, x + w - 1, y + h - 1], fill=tuple(rgb) + (alpha,))
    img.alpha_composite(lay)


def building(name, w, h, storeys=1, roof=SLATE, wall=PLASTER, frame=TIMBER, door_col=2, windows=(), sign=None, sign_icon=None,
             chimney=None, dormer=False, vane=False, balcony=False, curtains=hexc('f2d690'), shutters=None, boxes=True,
             half_timber=True, seed=0, moss=0.03, awning=None, gable=None, vines=False, pipe=True):
    """A sky-village house in the game's style: stone footing, plastered walls in a timber frame, a shingled roof.

    w, h: footprint in tiles (the bottom row holds the door). The picture is taller than the footprint: the roof rises
    above it. Returns (picture, how many pixels it rises above the footprint)."""
    W = w * T
    wall_h = 60 if storeys == 1 else 98
    foot_h = h * T
    rise = 26 + (14 if storeys == 2 else 0)
    H = foot_h + rise
    img = new(W + 12, H + 2)
    d = ImageDraw.Draw(img)
    ox = 6                                     # room for the eaves to stick out
    bottom = H
    wall_top = bottom - wall_h
    # --- walls
    noise_fill(d, ox + 2, wall_top, W - 4, wall_h, wall[3], wall[2], wall[4], (name, 'wall'), 0.05)
    # stone footing
    fy = bottom - 12
    rect(d, ox + 1, fy, W - 2, 12, STONE[1])
    for row, yy in enumerate((fy + 1, fy + 6)):
        k = ox + 2 - (5 if row else 0)
        r = rng(name, 'foot', row)
        while k < ox + W - 2:
            bw = r.randint(8, 13)
            a, b = max(ox + 2, k), min(ox + W - 3, k + bw - 2)
            if b > a:
                c = mix(STONE[3], STONE[2], r.random() * 0.6)
                d.rectangle([a, yy, b, yy + 3], fill=c)
                d.line([(a, yy), (b, yy)], fill=shade(c, 1.12))
            k += bw
    hline(d, ox + 1, fy, W - 2, STONE[0])
    # timber frame
    if half_timber:
        for px in (ox + 2, ox + W - 7):
            rect(d, px, wall_top, 5, fy - wall_top, frame[1])
            vline(d, px + 1, wall_top, fy - wall_top, frame[3])
        rect(d, ox + 2, fy - 5, W - 4, 5, frame[1])
        hline(d, ox + 2, fy - 5, W - 4, frame[3])
        if storeys == 2:
            my = wall_top + 44
            rect(d, ox + 2, my, W - 4, 6, frame[1])
            hline(d, ox + 2, my, W - 4, frame[3])
        # posts between the window bays, with braces in the wide panels
        door_x = ox + door_col * T + 5
        cols = [ox + c * T + T - 2 for c in range(w - 1)]
        for c, px in enumerate(cols):
            if abs(px - (door_x + 11)) < 22:
                continue
            rect(d, px - 2, wall_top, 4, fy - wall_top, frame[1])
            vline(d, px - 1, wall_top, fy - wall_top, frame[2])
    # windows (column centres in tiles, floor 0 or 1)
    for wd in windows:
        cx, fl = (wd, 0) if not isinstance(wd, tuple) else wd
        wy = (fy - 34) if fl == 0 else (wall_top + 12)
        window(d, ox + int(cx * T) - 10, wy, 20, 20, frame, curtains, shutters, box=boxes and fl == 0, lit=False)
    # balcony on the upper floor
    if balcony:
        by = wall_top + 40
        rect(d, ox + 10, by, W - 20, 4, frame[2])
        hline(d, ox + 10, by, W - 20, frame[3])
        for k in range(ox + 12, ox + W - 12, 6):
            vline(d, k, by - 10, 10, frame[1])
        rect(d, ox + 10, by - 12, W - 20, 3, frame[2])
        hline(d, ox + 10, by - 12, W - 20, frame[3])
        shade_box(img, ox + 10, by + 4, W - 20, 3, (0, 0, 0), 60)
    # door
    dx = ox + door_col * T + 5
    door(d, dx, fy, 22, 36 if storeys == 1 else 38)
    if awning:
        ax0, ax1 = dx - 12, dx + 34
        for k in range(ax0, ax1, 6):
            c = awning if (k - ax0) // 6 % 2 == 0 else CLOTH_W[3]
            d.polygon([(k, fy - 48), (k + 6, fy - 48), (k + 7, fy - 38), (k + 3, fy - 35), (k - 1, fy - 38)], fill=c)
        hline(d, ax0, fy - 49, ax1 - ax0 + 1, shade(awning, 0.6))
    # --- roof
    eave = wall_top + 2
    roof_top = 8 + (4 if chimney else 0)
    # shadow of the eave on the wall
    for k in range(6):
        shade_box(img, ox + 2, eave + k, W - 4, 1, (20, 16, 30), 70 - k * 11)
    shingle_roof(d, ox - 4, ox + W + 4, roof_top, eave, roof, (name, 'roof'), inset=12, moss=moss)
    rect(d, ox - 5, eave, W + 10, 3, frame[1])
    hline(d, ox - 5, eave, W + 10, frame[3])
    hline(d, ox - 5, eave + 3, W + 10, INK)
    if gable is not None:
        # a front gable over the door: its own little peaked roof and a plastered triangle with a round window
        gc = ox + int(gable * T)
        gw = 30
        gt = roof_top + 10
        d.polygon([(gc - gw - 6, eave + 2), (gc, gt - 6), (gc + gw + 6, eave + 2)], fill=INK)
        d.polygon([(gc - gw - 4, eave + 1), (gc, gt - 4), (gc + gw + 4, eave + 1)], fill=roof[1])
        d.polygon([(gc - gw + 2, eave + 1), (gc, gt + 4), (gc + gw - 2, eave + 1)], fill=wall[3])
        d.line([(gc - gw - 4, eave + 1), (gc, gt - 4)], fill=roof[3], width=3)
        d.line([(gc, gt - 4), (gc + gw + 4, eave + 1)], fill=roof[1], width=3)
        d.line([(gc - gw + 2, eave + 1), (gc, gt + 4)], fill=frame[1], width=2)
        d.line([(gc, gt + 4), (gc + gw - 2, eave + 1)], fill=frame[1], width=2)
        vline(d, gc, gt + 6, eave - gt - 6, frame[1])
        hline(d, gc - gw + 8, eave - 10, 2 * gw - 16, frame[1])
        round_window(d, gc, (gt + eave) // 2 + 2, 6, frame)
        for k in range(4):
            shade_box(img, gc - gw + 2, eave + 1 + k, 2 * gw - 4, 1, (20, 16, 30), 60 - k * 14)
    if pipe:
        px = ox + W - 14
        rect(d, px, eave + 3, 4, fy - eave - 3, IRON[1])
        vline(d, px + 1, eave + 3, fy - eave - 3, IRON[3])
        rect(d, px - 2, fy - 4, 8, 3, IRON[1])
    # weathering: a little grime along the bottom of the wall
    for k in range(5):
        shade_box(img, ox + 7, fy - 6 - k, W - 14, 1, (60, 50, 40), 26 - k * 5)
    if vines:
        r = rng(name, 'vine')
        for vx in (ox + 10, ox + W - 22):
            y = fy - 2
            x = vx
            while y > wall_top + 8:
                ellipse(d, x - 2, y - 3, 5, 4, LEAF[2 + r.randint(0, 1)])
                y -= r.randint(3, 6)
                x += r.randint(-2, 2)
    if dormer:
        cx = ox + W // 2
        dy = roof_top + (eave - roof_top) // 2 - 10
        d.polygon([(cx - 14, dy + 8), (cx, dy - 6), (cx + 14, dy + 8)], fill=roof[1])
        d.polygon([(cx - 12, dy + 8), (cx, dy - 4), (cx + 12, dy + 8)], fill=roof[3])
        rect(d, cx - 11, dy + 8, 22, 14, wall[3])
        rect(d, cx - 11, dy + 21, 22, 2, roof[0])
        round_window(d, cx, dy + 14, 5, frame)
    if chimney is not None:
        cx = ox + int(chimney * T)
        cy = roof_top + 6
        rect(d, cx - 1, cy - 14, 14, 20, INK)
        rect(d, cx, cy - 13, 12, 19, STONE[2])
        for yy in range(cy - 10, cy + 5, 5):
            hline(d, cx, yy, 12, STONE[1])
        vline(d, cx + 1, cy - 13, 19, STONE[3])
        rect(d, cx - 2, cy - 16, 16, 4, STONE[1])
        hline(d, cx - 2, cy - 16, 16, STONE[3])
    if vane:
        vx = ox + W // 2 + 22
        vy = roof_top - 4
        vline(d, vx, vy - 18, 18, IRON[1])
        d.polygon([(vx - 9, vy - 16), (vx + 8, vy - 16), (vx + 11, vy - 14), (vx + 8, vy - 12), (vx - 9, vy - 12), (vx - 6, vy - 14)], fill=IRON[2])
        hline(d, vx - 4, vy - 8, 9, IRON[1])
        draw_text(img, vx - 3, vy - 6, 'N', IRON[3]) if False else None
    if sign:
        hanging_sign(img, dx + 30 if door_col < w - 2 else dx - 44, fy - 58 if storeys == 1 else wall_top + 52, sign, sign_icon)
    elif sign_icon:
        hanging_sign(img, dx + 30, fy - 58, None, sign_icon)
    img = outline(img, INK)
    return img, rise + 2


# ================================================================== the plaza and the town

def wind_bell():
    """A little open pavilion on a stone plinth: four red posts, a blue roof, the bronze Wind Bell inside."""
    img = new(80, 112)
    d = ImageDraw.Draw(img)
    # plinth
    bevel(d, 4, 92, 72, 18, STONE)
    for k in range(10, 72, 12):
        vline(d, k, 96, 12, STONE[1])
    hline(d, 4, 98, 72, STONE[1])
    # posts
    for px in (10, 64):
        rect(d, px, 40, 7, 54, INK)
        rect(d, px + 1, 40, 5, 54, RUST[2])
        vline(d, px + 1, 40, 54, RUST[4])
        vline(d, px + 5, 40, 54, RUST[1])
    rect(d, 8, 40, 64, 6, INK)
    rect(d, 9, 41, 62, 4, RUST[2])
    hline(d, 9, 41, 62, RUST[4])
    # the bell
    d.polygon([(30, 52), (50, 52), (56, 80), (24, 80)], fill=BRASS[2])
    ellipse(d, 30, 46, 20, 12, BRASS[2])
    d.polygon([(32, 52), (38, 52), (34, 78), (27, 78)], fill=BRASS[3])
    vline(d, 33, 50, 26, BRASS[4])
    rect(d, 23, 78, 34, 4, BRASS[1])
    hline(d, 26, 66, 28, BRASS[1])
    ellipse(d, 36, 82, 8, 6, BRASS[0])
    vline(d, 40, 44, 4, IRON[1])
    # rope pull
    vline(d, 46, 80, 10, CLOTH_W[2])
    ellipse(d, 44, 88, 5, 5, RUST[2])
    # roof
    shingle_roof(d, 0, 80, 12, 40, SLATE, 'bellroof', inset=16)
    hline(d, 0, 40, 80, INK)
    # finial
    rect(d, 37, 0, 6, 8, BRASS[2])
    ellipse(d, 36, 0, 8, 6, BRASS[3])
    return outline(img, INK)


def lamp_post():
    """A tall wooden post with a crossbar and a glass sky-lantern hanging from it."""
    img = new(32, 80)
    d = ImageDraw.Draw(img)
    bevel(d, 9, 70, 14, 9, STONE)
    rect(d, 13, 14, 6, 58, INK)
    rect(d, 14, 14, 4, 58, TIMBER[2])
    vline(d, 14, 14, 58, TIMBER[4])
    rect(d, 6, 12, 22, 5, INK)
    rect(d, 7, 13, 20, 3, TIMBER[2])
    hline(d, 7, 13, 20, TIMBER[4])
    vline(d, 24, 16, 6, IRON[1])
    rect(d, 20, 22, 9, 3, IRON[1])
    rect(d, 20, 25, 9, 12, IRON[0])
    rect(d, 21, 26, 7, 10, LAMP[2])
    rect(d, 22, 27, 3, 6, LAMP[3])
    d.polygon([(19, 22), (24, 17), (29, 22)], fill=IRON[1])
    rect(d, 20, 37, 9, 2, IRON[1])
    return outline(img, INK)


def flag_pole(color=0):
    img = new(32, 96)
    d = ImageDraw.Draw(img)
    bevel(d, 10, 88, 12, 7, STONE)
    rect(d, 14, 6, 4, 84, INK)
    vline(d, 15, 6, 84, TIMBER[3])
    vline(d, 16, 6, 84, TIMBER[2])
    ellipse(d, 13, 2, 6, 6, BRASS[3])
    c = FLAGS[color % len(FLAGS)]
    d.polygon([(18, 8), (31, 12), (18, 18)], fill=c)
    d.line([(18, 15), (29, 12)], fill=shade(c, 0.8))
    return outline(img, INK)


def bench():
    img = new(64, 32)
    d = ImageDraw.Draw(img)
    for x0 in (6, 52):
        rect(d, x0, 14, 6, 16, TIMBER[1])
    for yy in (4, 9):
        bevel(d, 2, yy, 60, 5, PLANK)
    bevel(d, 0, 16, 64, 6, PLANK)
    return outline(img, INK)


def planter(seed=0):
    img = new(64, 32)
    d = ImageDraw.Draw(img)
    bevel(d, 2, 14, 60, 16, STONE)
    hline(d, 3, 22, 58, STONE[1])
    rect(d, 4, 9, 56, 7, LEAF[1])
    r = rng('planter2', seed)
    for k in range(6, 58, 5):
        ellipse(d, k, 7 + r.randint(0, 3), 6, 5, LEAF[2 + r.randint(0, 1)])
    for k in range(7, 58, 7):
        c = [hexc('e85c6a'), hexc('f8d040'), hexc('fafafa'), hexc('b870e0'), hexc('f08a40'), hexc('6ab0f0')][r.randrange(6)]
        ellipse(d, k, 4 + r.randint(0, 4), 5, 5, c)
        d.point((k + 2, 5 + r.randint(0, 4)), fill=shade(c, 1.3))
    return outline(img, INK)


def barrel():
    img = new(32, 40)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([5, 8, 26, 38], radius=5, fill=PLANK[2])
    for k in range(8, 26, 4):
        vline(d, k, 9, 28, PLANK[1])
    vline(d, 9, 9, 28, PLANK[3])
    for yy in (12, 32):
        rect(d, 5, yy, 22, 3, IRON[1])
        hline(d, 6, yy, 20, IRON[3])
    ellipse(d, 5, 5, 22, 8, PLANK[1])
    ellipse(d, 7, 6, 18, 6, PLANK[3])
    return outline(img, INK)


def crates():
    img = new(48, 48)
    d = ImageDraw.Draw(img)
    for (x, y, s) in ((2, 20, 24), (22, 24, 22), (10, 2, 20)):
        bevel(d, x, y, s, s, PLANK)
        d.line([(x + 2, y + 2), (x + s - 3, y + s - 3)], fill=PLANK[1], width=2)
        rect(d, x + 1, y + 1, s - 2, 3, PLANK[3])
        rect(d, x + 1, y + s - 4, s - 2, 3, PLANK[1])
    return outline(img, INK)


def signpost(arrows=2):
    img = new(32, 48)
    d = ImageDraw.Draw(img)
    rect(d, 14, 10, 5, 36, INK)
    rect(d, 15, 10, 3, 36, TIMBER[2])
    vline(d, 15, 10, 36, TIMBER[4])
    for i in range(arrows):
        y = 8 + i * 12
        left = i % 2 == 1
        pts = [(4, y), (26, y), (30, y + 4), (26, y + 8), (4, y + 8)] if not left else [(28, y), (6, y), (2, y + 4), (6, y + 8), (28, y + 8)]
        d.polygon(pts, fill=PLANK[3], outline=INK)
        hline(d, 8, y + 4, 16, PLANK[1])
    return outline(img, INK)


def healer_tent():
    """A white canvas tent with a green leaf mark, its flap tied open, a basket of herbs and a pennant."""
    img = new(80, 104)
    d = ImageDraw.Draw(img)
    # back wall and the open flap
    d.polygon([(8, 96), (40, 30), (72, 96)], fill=CLOTH_W[2])
    d.polygon([(40, 30), (72, 96), (56, 96)], fill=CLOTH_W[1])
    d.polygon([(30, 96), (40, 62), (50, 96)], fill=hexc('2e3a2c'))
    d.polygon([(30, 96), (40, 62), (35, 96)], fill=CLOTH_W[3])
    d.polygon([(50, 96), (40, 62), (46, 96)], fill=CLOTH_W[1])
    for k in range(3):
        d.line([(40 - 6 - k * 9, 44 + k * 18), (8 + k * 2, 96)], fill=CLOTH_W[1])
    d.line([(8, 96), (40, 30)], fill=CLOTH_W[4], width=2)
    # leaf mark
    cx, cy = 40, 50
    d.polygon([(cx, cy - 8), (cx + 7, cy), (cx, cy + 8), (cx - 7, cy)], fill=LEAF[3], outline=LEAF[1])
    vline(d, cx, cy - 6, 12, LEAF[1])
    # pole and pennant
    rect(d, 39, 14, 3, 18, TIMBER[2])
    d.polygon([(42, 14), (58, 18), (42, 22)], fill=FLAGS[0])
    # guy ropes and pegs
    for (a, b) in (((10, 94), (0, 102)), ((70, 94), (79, 102))):
        d.line([a, b], fill=TIMBER[1])
    # herb basket
    ellipse(d, 58, 88, 16, 10, PLANK[2])
    for k in range(4):
        ellipse(d, 59 + k * 3, 84, 5, 6, LEAF[2 + k % 2])
    rect(d, 4, 96, 72, 2, CLOTH_W[0])
    return outline(img, INK)


def market_stall():
    """A market stall: striped blue awning, a counter of sky-fruit and jars, a little price board."""
    img = new(72, 80)
    d = ImageDraw.Draw(img)
    for px in (6, 62):
        rect(d, px, 24, 4, 48, TIMBER[1])
        vline(d, px, 24, 48, TIMBER[3])
    bevel(d, 2, 50, 68, 26, PLANK)
    for k in range(6, 68, 8):
        vline(d, k, 58, 16, PLANK[1])
    # goods
    r = rng('stallgoods')
    cols = [hexc('f0c040'), hexc('e84a3a'), hexc('8ad866'), hexc('f6a04a'), hexc('c070e0')]
    for k in range(5):
        bx = 6 + k * 13
        bevel(d, bx, 42, 12, 9, PLANK)
        for j in range(4):
            ellipse(d, bx + 1 + (j % 2) * 5, 36 + (j // 2) * 3, 6, 6, cols[k])
            d.point((bx + 2 + (j % 2) * 5, 37 + (j // 2) * 3), fill=shade(cols[k], 1.35))
    # awning
    for k in range(0, 72, 8):
        c = hexc('3c8ce0') if (k // 8) % 2 == 0 else CLOTH_W[3]
        d.polygon([(k, 14), (k + 8, 14), (k + 8, 26), (k + 4, 29), (k, 26)], fill=c)
    rect(d, 0, 10, 72, 5, hexc('2a5a9a'))
    hline(d, 0, 10, 72, hexc('5aa0e8'))
    # price board
    bevel(d, 26, 0, 22, 11, PLANK)
    rect(d, 29, 3, 16, 5, hexc('2e3a2c'))
    hline(d, 30, 5, 10, CLOTH_W[3])
    return outline(img, INK)


def telescope():
    img = new(48, 56)
    d = ImageDraw.Draw(img)
    for (a, b) in (((24, 30), (10, 54)), ((24, 30), (38, 54)), ((24, 30), (24, 54))):
        d.line([a, b], fill=TIMBER[1], width=3)
        d.line([(a[0] - 1, a[1]), (b[0] - 1, b[1])], fill=TIMBER[3])
    d.line([(8, 34), (40, 12)], fill=BRASS[1], width=9)
    d.line([(8, 34), (40, 12)], fill=BRASS[3], width=6)
    d.line([(10, 31), (38, 12)], fill=BRASS[4], width=1)
    rect(d, 20, 20, 8, 4, BRASS[1])
    ellipse(d, 36, 6, 11, 11, BRASS[1])
    ellipse(d, 38, 8, 7, 7, GLASS[3])
    ellipse(d, 3, 32, 8, 8, BRASS[1])
    return outline(img, INK)


def anchor_bollard():
    """An iron mooring post at the island's edge: the chain that holds the island runs off it and down."""
    img = new(32, 40)
    d = ImageDraw.Draw(img)
    bevel(d, 4, 28, 24, 10, STONE)
    rect(d, 10, 8, 12, 22, INK)
    rect(d, 11, 9, 10, 20, IRON[2])
    vline(d, 12, 9, 20, IRON[3])
    rect(d, 8, 6, 16, 5, IRON[1])
    hline(d, 8, 6, 16, IRON[3])
    d.ellipse([12, 16, 20, 24], outline=IRON[0], width=2)
    return outline(img, INK)


def standing_stone(seed=0, h=52):
    img = new(32, h + 8)
    d = ImageDraw.Draw(img)
    r = rng('stone', seed)
    top = 4
    pts = [(4, h + 4), (5, top + 8), (11, top + r.randint(0, 3)), (21, top), (27, top + 6), (28, h + 4)]
    d.polygon(pts, fill=STONE[2])
    d.polygon([(5, top + 8), (11, top + 1), (15, top + 2), (13, h + 4), (4, h + 4)], fill=STONE[3])
    d.polygon([(22, top + 2), (27, top + 6), (28, h + 4), (23, h + 4)], fill=STONE[1])
    for k in range(4):
        y = top + 14 + k * (h - 20) // 4
        hline(d, 10, y, 10, hexc('5aa0e0'))
        hline(d, 11, y + 1, 8, hexc('9ad0ff'))
        d.point((12 + k, y - 2), fill=hexc('5aa0e0'))
    ellipse(d, 6, top - 2, 18, 8, MOSSY[2])
    ellipse(d, 8, top - 3, 12, 5, MOSSY[3])
    for _ in range(6):
        d.point((r.randint(7, 25), r.randint(top + 10, h)), fill=STONE[1])
    hline(d, 3, h + 4, 26, STONE[0])
    return outline(img, INK)


def ruin_arch():
    """A broken stone archway: one side still standing, the other a stump, ivy on both."""
    img = new(96, 96)
    d = ImageDraw.Draw(img)
    def block(x, y, w, h, s=0):
        r = rng('arch', x, y)
        c = mix(STONE[3], STONE[2], r.random() * 0.6)
        rect(d, x, y, w, h, STONE[0])
        rect(d, x + 1, y + 1, w - 2, h - 2, c)
        hline(d, x + 1, y + 1, w - 2, shade(c, 1.12))
        hline(d, x + 1, y + h - 2, w - 2, shade(c, 0.85))
    for k in range(6):
        block(8, 84 - k * 12, 18, 12)
    for k in range(3):
        block(70, 84 - k * 12, 18, 12)
    for k, (x, y) in enumerate(((10, 20), (20, 10), (34, 4), (48, 6))):
        block(x, y, 16, 11)
    # ivy
    r = rng('ivy')
    for _ in range(40):
        x, y = r.choice([(r.randint(6, 28), r.randint(20, 90)), (r.randint(68, 90), r.randint(60, 92))])
        ellipse(d, x, y, 4, 3, LEAF[2 + r.randint(0, 1)])
    return outline(img, INK)


def crystal(seed=0):
    img = new(32, 40)
    d = ImageDraw.Draw(img)
    r = rng('crys', seed)
    for k, (x, h, lean) in enumerate(((14, 30, 0), (8, 18, -3), (21, 20, 3))):
        top = 38 - h
        d.polygon([(x, 38), (x + lean, top + 4), (x + 3 + lean, top), (x + 6 + lean, top + 4), (x + 6, 38)], fill=hexc('5aa0e0'))
        d.polygon([(x, 38), (x + lean, top + 4), (x + 3 + lean, top), (x + 3, 38)], fill=hexc('9ad0ff'))
        vline(d, x + 1 + lean // 2, top + 6, h - 10, hexc('eaf8ff'))
    ellipse(d, 4, 34, 24, 6, ROCK[1])
    return outline(img, INK)


def boulder(seed=0, w=32, h=26):
    img = new(w, h)
    d = ImageDraw.Draw(img)
    ellipse(d, 1, 2, w - 2, h - 3, ROCK[2])
    ellipse(d, 3, 3, w - 10, h - 10, ROCK[3])
    ellipse(d, 6, 5, w // 3, h // 4, ROCK[4])
    r = rng('boul', seed)
    for _ in range(5):
        d.point((r.randint(4, w - 5), r.randint(h // 2, h - 4)), fill=ROCK[1])
    ellipse(d, w // 2, 1, w // 3, 6, MOSSY[3])
    return outline(img, INK)


def mooring_post():
    """The short post at each end of a rope bridge, with rope wound round it."""
    img = new(16, 32)
    d = ImageDraw.Draw(img)
    rect(d, 3, 4, 10, 28, INK)
    rect(d, 4, 4, 8, 27, TIMBER[2])
    vline(d, 4, 4, 27, TIMBER[4])
    vline(d, 11, 4, 27, TIMBER[1])
    ellipse(d, 3, 1, 10, 6, TIMBER[3])
    ellipse(d, 5, 2, 6, 3, TIMBER[4])
    for yy in (9, 13, 17):
        rect(d, 3, yy, 10, 3, hexc('d8c08a'))
        hline(d, 3, yy, 10, hexc('f0dcaa'))
        hline(d, 3, yy + 2, 10, hexc('9a8050'))
    return outline(img, INK)


# ================================================================== the ropeway

def ropeway_station(haven=True):
    """A ropeway station: a timber hall on a plank deck, a blue roof, the drive wheel in an open bay and the red car
    waiting at the platform. 9 x 3 tiles of footprint; the picture rises well above it."""
    W, H = 9 * T, 3 * T + 70
    img = new(W + 12, H)
    d = ImageDraw.Draw(img)
    ox, bottom = 6, H
    # deck
    for x in range(ox, ox + W, 8):
        r = rng('stdeck', x)
        c = PLANK[2] if r.random() < 0.6 else PLANK[3]
        rect(d, x, bottom - 40, 7, 38, c)
        vline(d, x, bottom - 40, 38, shade(c, 1.12))
    hline(d, ox, bottom - 3, W, PLANK[0])
    rect(d, ox, bottom - 3, W, 3, PLANK[1])
    # hall: back wall with a big open bay
    top = 52
    noise_fill(d, ox + 4, top, W - 8, bottom - 40 - top, PLASTER[3], PLASTER[2], PLASTER[4], 'stwall', 0.05)
    for px in (ox + 4, ox + 88, ox + 196, ox + W - 10):
        rect(d, px, top, 6, bottom - 40 - top, TIMBER[1])
        vline(d, px + 1, top, bottom - 40 - top, TIMBER[3])
    bay0, bay1 = ox + 96, ox + 194
    rect(d, bay0, top + 10, bay1 - bay0, bottom - 40 - top - 10, hexc('3a2e28'))
    rect(d, bay0, top + 10, bay1 - bay0, 4, TIMBER[1])
    # the drive wheel inside the bay
    cx, cy = (bay0 + bay1) // 2, top + 42
    d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26], outline=IRON[1], width=5)
    d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], outline=IRON[3], width=1)
    for a in range(0, 360, 45):
        rr = math.radians(a)
        d.line([(cx, cy), (cx + math.cos(rr) * 22, cy + math.sin(rr) * 22)], fill=IRON[2], width=2)
    ellipse(d, cx - 6, cy - 6, 12, 12, BRASS[3])
    ellipse(d, cx - 3, cy - 3, 6, 6, BRASS[1])
    # windows and the ticket hatch on the side bays
    window(d, ox + 26, top + 22, 22, 20, TIMBER, hexc('e85c6a'), None, box=False)
    window(d, ox + 228, top + 22, 22, 20, TIMBER, hexc('e85c6a'), None, box=False)
    bevel(d, ox + 52, top + 40, 26, 22, PLANK)
    rect(d, ox + 55, top + 43, 20, 10, hexc('2e2a28'))
    draw_text(img, ox + 56, top + 55, 'TICKETS'[:3], (250, 240, 214, 255))
    # roof
    shingle_roof(d, ox - 6, ox + W + 6, 16, top + 6, SLATE if haven else RUST, 'stroof', inset=22, moss=0.02)
    rect(d, ox - 7, top + 4, W + 14, 4, TIMBER[1])
    hline(d, ox - 7, top + 4, W + 14, TIMBER[3])
    # name board on the roof edge
    name = 'HAVEN STATION' if haven else 'WINDLINE STATION'
    tw = text_width(name)
    bevel(d, ox + W // 2 - tw // 2 - 8, top - 6, tw + 16, 13, PLANK)
    draw_text(img, ox + W // 2 - tw // 2, top - 3, name, (250, 240, 214, 255))
    # railing along the front of the deck
    for x in range(ox + 2, ox + W, 16):
        rect(d, x, bottom - 22, 3, 18, TIMBER[1])
    rect(d, ox, bottom - 24, 96, 3, TIMBER[2])
    rect(d, ox + 196, bottom - 24, W - 196, 3, TIMBER[2])
    hline(d, ox, bottom - 24, 96, TIMBER[4])
    hline(d, ox + 196, bottom - 24, W - 196, TIMBER[4])
    img = outline(img, INK)
    # the car, waiting at the platform (drawn after the outline so it stands out)
    car = cable_car()
    img.alpha_composite(car, (bay0 + (bay1 - bay0) // 2 - car.width // 2 + 70, top + 52 - car.height + 34))
    return img


def cable_car():
    img = new(44, 52)
    d = ImageDraw.Draw(img)
    ellipse(d, 14, 0, 7, 7, IRON[1])
    ellipse(d, 23, 0, 7, 7, IRON[1])
    rect(d, 12, 3, 20, 4, IRON[2])
    rect(d, 20, 6, 4, 12, IRON[1])
    d.rounded_rectangle([2, 16, 41, 50], radius=5, fill=hexc('c84a3a'))
    rect(d, 3, 17, 38, 3, hexc('e27060'))
    rect(d, 6, 22, 32, 13, GLASS[3])
    for k in range(6, 38, 1):
        pass
    vline(d, 21, 22, 13, hexc('5a1e18'))
    d.line([(8, 33), (16, 23)], fill=GLASS[4])
    rect(d, 2, 42, 40, 4, hexc('8a2a20'))
    rect(d, 17, 37, 10, 4, CLOTH_W[3])
    return outline(img, INK)


def gearhouse():
    """Tower one: a squat stone tower house with a blue roof, a round gear window and the cable pulley on top.
    5 x 4 tiles of footprint."""
    img, rise = building('gearhouse', 5, 4, roof=SLATE, wall=STONE, frame=TIMBER, door_col=2, windows=((3.9, 0),),
                         chimney=0.6, half_timber=False, boxes=False, moss=0.06)
    d = ImageDraw.Draw(img)
    # stone courses over the plain wall
    ox = 6
    H = img.height - 2
    for yy in range(H - 62, H - 14, 8):
        row = (yy // 8) % 2
        hline(d, ox + 2, yy, 5 * T - 4, STONE[1])
        for xx in range(ox + 6 + row * 9, ox + 5 * T - 6, 18):
            vline(d, xx, yy + 1, 7, STONE[1])
    # the round gear window: shows the gear when the tower is fixed
    return img, rise


def gear_window(fixed):
    img = new(32, 32)
    d = ImageDraw.Draw(img)
    ellipse(d, 1, 1, 30, 30, STONE[0])
    ellipse(d, 3, 3, 26, 26, hexc('2c2a28'))
    if fixed:
        cx, cy = 16, 16
        for a in range(0, 360, 30):
            rr = math.radians(a)
            d.rectangle([cx + math.cos(rr) * 9 - 2, cy + math.sin(rr) * 9 - 2, cx + math.cos(rr) * 9 + 2, cy + math.sin(rr) * 9 + 2], fill=BRASS[3])
        ellipse(d, 7, 7, 18, 18, BRASS[3])
        ellipse(d, 10, 10, 12, 12, BRASS[2])
        ellipse(d, 13, 13, 6, 6, BRASS[0])
        d.point((11, 10), fill=BRASS[4])
    else:
        for k in range(5):
            vline(d, 9 + k * 3, 26, 3 + k % 3 * 2, hexc('2a2350'))
        vline(d, 16, 3, 26, STONE[1])
        hline(d, 3, 16, 26, STONE[1])
    return img


def windmill(sails_inked=True, rise=110):
    """Tower two: a timber windmill tower on a stone plinth, its sails driving the cable brake. 6 x 4 tiles.
    rise is how far the picture reaches above the footprint (64 makes a squatter mill for a map's top edge)."""
    W, H = 6 * T, 4 * T + rise
    img = new(W, H)
    d = ImageDraw.Draw(img)
    bottom = H
    # plinth
    bevel(d, 14, bottom - 40, W - 28, 40, STONE)
    for row, yy in enumerate(range(bottom - 36, bottom - 4, 8)):
        hline(d, 15, yy, W - 30, STONE[1])
        for xx in range(20 + (row % 2) * 9, W - 20, 18):
            vline(d, xx, yy + 1, 7, STONE[1])
    # legs and braces
    mid = W // 2
    top = 56 if rise >= 110 else 50
    for (x0, x1) in ((30, mid - 16), (W - 30, mid + 16)):
        d.line([(x0, bottom - 40), (x1, top + 30)], fill=INK, width=9)
        d.line([(x0, bottom - 40), (x1, top + 30)], fill=TIMBER[2], width=6)
        d.line([(x0 - 2, bottom - 40), (x1 - 2, top + 30)], fill=TIMBER[4], width=1)
    for k in range(5):
        yy = bottom - 56 - k * 22
        if yy < top + 40:
            break
        f = (bottom - 40 - yy) / (bottom - 40 - top - 30)
        lx, rx = 30 + (mid - 16 - 30) * f, W - 30 + (mid + 16 - W + 30) * f
        d.line([(lx, yy), (rx, yy)], fill=INK, width=5)
        d.line([(lx, yy), (rx, yy)], fill=TIMBER[2], width=3)
        if k < 4 and yy - 22 >= top + 40:
            ny = yy - 22
            nf = (bottom - 40 - ny) / (bottom - 40 - top - 30)
            d.line([(lx, yy), (mid + 16 + (W - 30 - mid - 16) * (1 - nf) - 4, ny)], fill=TIMBER[1], width=2)
    # head house
    bevel(d, mid - 24, top, 48, 36, PLANK)
    window(d, mid - 6, top + 10, 12, 12, TIMBER, None, None, box=False, lit=True)
    d.polygon([(mid - 30, top + 2), (mid, top - 22), (mid + 30, top + 2)], fill=SLATE[2], outline=INK)
    d.line([(mid - 28, top + 1), (mid, top - 20)], fill=SLATE[4], width=2)
    # the cable sheave on the roof
    rect(d, mid - 3, top - 38, 6, 18, IRON[1])
    d.ellipse([mid - 10, top - 48, mid + 10, top - 28], outline=IRON[1], width=4)
    ellipse(d, mid - 3, top - 41, 6, 6, BRASS[3])
    img = outline(img, INK)
    return img


def windmill_sails(angle=20.0, inked=True):
    """The sails, as their own picture so the map can show them still or turning (128 x 128, hub in the middle)."""
    S = 132
    img = new(S, S)
    d = ImageDraw.Draw(img)
    hub = (S // 2, S // 2)
    for k in range(4):
        a = math.radians(angle + k * 90)
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx
        p0 = (hub[0] + dx * 10, hub[1] + dy * 10)
        p1 = (hub[0] + dx * 62, hub[1] + dy * 62)
        d.line([hub, p1], fill=TIMBER[1], width=4)
        quad = [p0, p1, (p1[0] + nx * 17, p1[1] + ny * 17), (p0[0] + nx * 10, p0[1] + ny * 10)]
        d.polygon(quad, fill=CLOTH_W[3], outline=TIMBER[1])
        for s in range(1, 5):
            f = s / 5
            qx, qy = p0[0] + (p1[0] - p0[0]) * f, p0[1] + (p1[1] - p0[1]) * f
            w = 10 + 7 * f
            d.line([(qx, qy), (qx + nx * w, qy + ny * w)], fill=CLOTH_W[1])
        if inked and k in (0, 1):
            for j in range(7):
                r = rng('sailink', k, j)
                f = r.uniform(0.25, 0.95)
                qx, qy = p0[0] + (p1[0] - p0[0]) * f + nx * r.uniform(2, 12), p0[1] + (p1[1] - p0[1]) * f + ny * r.uniform(2, 12)
                ellipse(d, qx - 3, qy - 2, r.randint(5, 9), r.randint(4, 7), hexc('2a2350'))
    ellipse(d, hub[0] - 7, hub[1] - 7, 14, 14, IRON[1])
    ellipse(d, hub[0] - 3, hub[1] - 3, 6, 6, BRASS[3])
    return outline(img, INK)


def anchor_cage():
    """Tower three: an iron girder cage over a nine-tonne counterweight, the big sheave on top. 5 x 4 tiles."""
    W, H = 5 * T, 4 * T + 76
    img = new(W, H)
    d = ImageDraw.Draw(img)
    bottom = H
    bevel(d, 6, bottom - 22, W - 12, 22, STONE)
    hline(d, 7, bottom - 12, W - 14, STONE[1])
    # counterweight
    bevel(d, 50, bottom - 88, 60, 66, IRON)
    for k in range(3):
        hline(d, 51, bottom - 74 + k * 18, 58, IRON[1])
    draw_text(img, 66, bottom - 60, '9T', IRON[4])
    top = 44
    girder = (hexc('4a2018'), hexc('7a3424'), hexc('a84c34'), hexc('cc6a4a'))
    for px in (12, 40, W - 46, W - 18):
        rect(d, px, top + 20, 7, bottom - 22 - top - 20, INK)
        rect(d, px + 1, top + 20, 5, bottom - 22 - top - 20, girder[2])
        vline(d, px + 1, top + 20, bottom - 22 - top - 20, girder[3])
        for yy in range(top + 26, bottom - 24, 10):
            d.point((px + 3, yy), fill=girder[0])
    for yy in range(top + 28, bottom - 30, 24):
        for (a, b) in ((12, 40), (W - 46, W - 18)):
            d.line([(a + 3, yy), (b + 3, yy + 24)], fill=girder[1], width=2)
            d.line([(b + 3, yy), (a + 3, yy + 24)], fill=girder[1], width=2)
    bevel(d, 4, top + 14, W - 8, 10, (INK, girder[1], girder[2], girder[3]))
    cx, cy = W // 2, top - 2
    d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26], outline=IRON[1], width=6)
    d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], outline=IRON[3], width=1)
    for a in range(0, 360, 45):
        rr = math.radians(a)
        d.line([(cx, cy), (cx + math.cos(rr) * 22, cy + math.sin(rr) * 22)], fill=IRON[2], width=3)
    ellipse(d, cx - 6, cy - 6, 12, 12, BRASS[3])
    rect(d, cx - 5, cy + 22, 10, 14, IRON[1])
    return outline(img, INK)


def winch_sheet():
    """The anchor winch as a 3 x 4 walking sheet (every frame the same), so the map can treat it as someone to talk to."""
    one = new(T, 48)
    d = ImageDraw.Draw(one)
    bevel(d, 3, 32, 26, 14, IRON)
    ellipse(d, 5, 12, 22, 22, girder_c := hexc('7a3424'))
    ellipse(d, 8, 15, 16, 16, hexc('a84c34'))
    for k in range(3):
        hline(d, 8, 19 + k * 3, 16, IRON[1])
    rect(d, 15, 4, 3, 12, IRON[1])
    rect(d, 15, 3, 11, 3, IRON[2])
    rect(d, 23, 0, 5, 7, BRASS[3])
    one = outline(one, INK)
    sheet = new(3 * T, 4 * 48)
    for row in range(4):
        for col in range(3):
            sheet.alpha_composite(one, (col * T, row * 48))
    return sheet


def cat_sheet():
    """Pell's cat, Gizmo: a grey tabby curled up, as a 3 x 4 walking sheet (it twitches its tail, that's all)."""
    sheet = new(3 * T, 4 * 48)
    for row in range(4):
        for col in range(3):
            img = new(T, 48)
            d = ImageDraw.Draw(img)
            ellipse(d, 6, 30, 22, 14, hexc('8a8a94'))
            ellipse(d, 8, 31, 16, 8, hexc('a8a8b2'))
            for k in range(3):
                vline(d, 12 + k * 4, 32, 6, hexc('6a6a74'))
            ellipse(d, 3, 26, 12, 11, hexc('8a8a94'))
            d.polygon([(4, 28), (5, 22), (8, 27)], fill=hexc('8a8a94'))
            d.polygon([(10, 27), (13, 22), (14, 28)], fill=hexc('8a8a94'))
            d.point((6, 30), fill=hexc('2a2a30'))
            d.point((10, 30), fill=hexc('2a2a30'))
            d.point((8, 33), fill=hexc('e88aa0'))
            tail = [(26, 40), (29, 36 - col), (27, 31 - col)]
            d.line(tail, fill=hexc('6a6a74'), width=3)
            img = outline(img, INK)
            sheet.alpha_composite(img, (col * T, row * 48))
    return sheet


# ================================================================== interior furniture

def workbench():
    img = new(96, 56)
    d = ImageDraw.Draw(img)
    for px in (6, 84):
        rect(d, px, 26, 6, 28, TIMBER[1])
    bevel(d, 0, 20, 96, 10, PLANK)
    rect(d, 2, 40, 92, 4, TIMBER[1])
    # tools on the bench
    for (x, c) in ((10, IRON[2]), (34, BRASS[3]), (62, IRON[3])):
        rect(d, x, 14, 14, 6, c)
    ellipse(d, 46, 10, 12, 12, BRASS[3])
    ellipse(d, 49, 13, 6, 6, BRASS[1])
    d.line([(78, 18), (88, 8)], fill=IRON[2], width=2)
    rect(d, 70, 12, 10, 8, hexc('c84a3a'))
    # pegboard behind with hanging tools
    return outline(img, INK)


def tool_wall():
    img = new(96, 48)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 0, 96, 44, PLANK)
    for yy in range(6, 40, 8):
        for xx in range(6, 92, 8):
            d.point((xx, yy), fill=PLANK[0])
    for k, (x, kind) in enumerate(((10, 'wrench'), (28, 'saw'), (50, 'gear'), (72, 'hammer'))):
        if kind == 'wrench':
            rect(d, x + 3, 8, 3, 26, IRON[2])
            ellipse(d, x, 4, 9, 9, IRON[2])
            ellipse(d, x + 3, 6, 3, 3, PLANK[2])
        elif kind == 'saw':
            d.polygon([(x, 8), (x + 16, 8), (x + 16, 30), (x, 34)], fill=IRON[3])
            rect(d, x - 2, 6, 6, 10, TIMBER[2])
        elif kind == 'gear':
            for a in range(0, 360, 45):
                rr = math.radians(a)
                d.rectangle([x + 9 + math.cos(rr) * 9 - 2, 20 + math.sin(rr) * 9 - 2, x + 9 + math.cos(rr) * 9 + 2, 20 + math.sin(rr) * 9 + 2], fill=BRASS[3])
            ellipse(d, x + 2, 13, 14, 14, BRASS[3])
            ellipse(d, x + 6, 17, 6, 6, PLANK[2])
        else:
            rect(d, x + 4, 12, 3, 22, TIMBER[2])
            rect(d, x, 8, 12, 6, IRON[2])
    return outline(img, INK)


def ropeway_model():
    """Pell's model of the whole ropeway on a table: little towers and a tiny red car on a thread."""
    img = new(96, 64)
    d = ImageDraw.Draw(img)
    for px in (6, 84):
        rect(d, px, 34, 6, 28, TIMBER[1])
    bevel(d, 0, 28, 96, 10, PLANK)
    rect(d, 6, 20, 84, 8, LEAF[2])
    ellipse(d, 6, 14, 30, 14, LEAF[3])
    ellipse(d, 60, 10, 30, 16, ROCK[3])
    for (x, h) in ((22, 14), (46, 20), (68, 24)):
        rect(d, x, 22 - h, 3, h, TIMBER[1])
    d.line([(4, 22), (24, 8), (47, 2), (70, -2), (92, 4)], fill=IRON[1])
    rect(d, 33, 8, 7, 6, hexc('c84a3a'))
    return outline(img, INK)


def bookshelf(seed=0):
    img = new(64, 72)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 0, 64, 72, TIMBER)
    r = rng('shelf', seed)
    for sy in (6, 28, 50):
        rect(d, 3, sy + 18, 58, 3, TIMBER[1])
        bx = 4
        while bx < 58:
            bw = r.randint(4, 7)
            bh = r.randint(12, 17)
            c = r.choice([hexc('9b3b2e'), hexc('3c5d80'), hexc('c9a35a'), hexc('5d7f45'), hexc('e9dfc5'), hexc('6a4a8a')])
            rect(d, bx, sy + 18 - bh, bw, bh, c)
            vline(d, bx, sy + 18 - bh, bh, shade(c, 1.2))
            hline(d, bx, sy + 18 - bh + 3, bw, shade(c, 0.75))
            bx += bw + (1 if r.random() < 0.7 else 3)
    return outline(img, INK)


def fireplace():
    img = new(80, 80)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 10, 80, 70, STONE)
    for row, yy in enumerate(range(14, 76, 9)):
        hline(d, 1, yy, 78, STONE[1])
        for xx in range(4 + (row % 2) * 8, 78, 16):
            vline(d, xx, yy + 1, 8, STONE[1])
    rect(d, 18, 34, 44, 44, hexc('1c1614'))
    d.ellipse([18, 26, 61, 46], fill=hexc('1c1614'))
    for k, c in enumerate((hexc('e85a2a'), hexc('f8a040'), hexc('fff0a0'))):
        d.polygon([(26 + k * 4, 76), (40, 44 + k * 8), (54 - k * 4, 76)], fill=c)
    rect(d, 22, 72, 36, 5, TIMBER[1])
    bevel(d, -2, 4, 84, 9, PLANK)
    ellipse(d, 10, -2, 10, 8, BRASS[3])
    ellipse(d, 62, -2, 8, 8, hexc('5aa0e0'))
    return outline(img, INK)


def bed(color=hexc('3c6ca8')):
    img = new(48, 80)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 0, 48, 16, TIMBER)
    bevel(d, 2, 12, 44, 64, (INK, shade(color, 0.6), color, shade(color, 1.25)))
    bevel(d, 6, 16, 36, 16, CLOTH_W)
    for yy in range(40, 72, 8):
        hline(d, 4, yy, 40, shade(color, 0.8))
    rect(d, 2, 74, 44, 4, TIMBER[1])
    return outline(img, INK)


def table_round(seed=0):
    img = new(64, 56)
    d = ImageDraw.Draw(img)
    for (x, y) in ((4, 28), (46, 28)):
        bevel(d, x, y, 14, 14, PLANK)
    ellipse(d, 10, 14, 44, 24, TIMBER[0])
    ellipse(d, 11, 14, 42, 22, PLANK[2])
    ellipse(d, 13, 15, 30, 12, PLANK[3])
    rect(d, 29, 36, 6, 16, TIMBER[1])
    rect(d, 22, 50, 20, 4, TIMBER[1])
    ellipse(d, 22, 18, 8, 6, CLOTH_W[3])
    ellipse(d, 36, 20, 7, 5, hexc('c84a3a'))
    return outline(img, INK)


def counter(w=96):
    img = new(w, 48)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 10, w, 36, PLANK)
    for k in range(8, w - 4, 12):
        vline(d, k, 18, 26, PLANK[1])
    bevel(d, -2 + 2, 6, w, 8, TIMBER)
    ellipse(d, w - 26, 0, 12, 9, BRASS[3])
    rect(d, 10, 0, 18, 7, CLOTH_W[3])
    vline(d, 19, 0, 7, CLOTH_W[1])
    return outline(img, INK)


def plant_pot(seed=0):
    img = new(32, 48)
    d = ImageDraw.Draw(img)
    bevel(d, 7, 32, 18, 14, RUST)
    rect(d, 5, 30, 22, 4, RUST[3])
    r = rng('pot', seed)
    for k in range(9):
        a = math.radians(-160 + k * 18)
        x1, y1 = 16 + math.cos(a) * 14, 30 + math.sin(a) * 22
        d.line([(16, 30), (x1, y1)], fill=LEAF[1], width=2)
        ellipse(d, x1 - 3, y1 - 3, 7, 6, LEAF[2 + k % 2])
    return outline(img, INK)


def wall_window():
    """A window seen from inside: sky and a cloud through the glass, curtains tied back."""
    img = new(48, 40)
    d = ImageDraw.Draw(img)
    bevel(d, 0, 0, 48, 38, TIMBER)
    for k in range(30):
        hline(d, 4, 4 + k, 40, mix(GLASS[2], GLASS[4], k / 30))
    ellipse(d, 10, 18, 18, 8, CLOTH_W[4])
    ellipse(d, 18, 15, 14, 9, CLOTH_W[4])
    vline(d, 24, 4, 30, TIMBER[1])
    hline(d, 4, 18, 40, TIMBER[1])
    d.polygon([(4, 4), (12, 4), (6, 30), (4, 30)], fill=hexc('c84a3a'))
    d.polygon([(44, 4), (36, 4), (42, 30), (44, 30)], fill=hexc('c84a3a'))
    rect(d, -2, 34, 52, 4, PLANK[3])
    return outline(img, INK)


# ================================================================== write it all

TILES = {
    'flagstone_a': lambda: tile_flagstone(0), 'flagstone_b': lambda: tile_flagstone(1),
    'flagstone_c': lambda: tile_flagstone(2), 'flagstone_d': lambda: tile_flagstone(3),
    'deck_h_a': lambda: tile_deck(False, 0), 'deck_h_b': lambda: tile_deck(False, 1),
    'deck_v_a': lambda: tile_deck(True, 0), 'deck_v_b': lambda: tile_deck(True, 1),
    'station_deck': lambda: tile_deck(False, 5, sky=False),
    'floor_wood_a': lambda: tile_floor_wood(0), 'floor_wood_b': lambda: tile_floor_wood(1),
    'rug': lambda: tile_rug(0), 'plaster': lambda: tile_plaster(0), 'grass_sky': lambda: tile_grass_sky(0),
}

HOUSES = {
    'haven_workshop': dict(w=6, h=4, storeys=2, roof=SLATE, door_col=2, windows=((1, 0), (4.6, 0), (1, 1), (3, 1), (5, 1)),
                           sign='PELL', sign_icon=None, chimney=4.8, vane=True, curtains=hexc('f2d690'), seed=1),
    'haven_house_wren': dict(w=5, h=4, roof=TEAL, door_col=2, windows=(1, 4), shutters=TEAL, gable=2.5,
                             curtains=hexc('c8e0f4'), seed=2, vines=True),
    'haven_house_bell': dict(w=5, h=4, roof=SLATE, door_col=1, windows=(3.1, 4.1), chimney=3.9, curtains=hexc('f4c0c8'),
                             seed=3, gable=1.5, dormer=False),
    'haven_lodge': dict(w=6, h=4, storeys=2, roof=TEAL, door_col=3, windows=((1, 0), (1.6, 1), (3, 1), (4.4, 1), (5.1, 0)),
                        balcony=False, sign='LODGE', chimney=0.6, curtains=hexc('f8d0c0'), awning=hexc('35809e'), seed=4, vines=True),
}


def make_props():
    out = {}
    import gemini_houses_v2 as gh          # the owner's Gemini redraws, when there are some (same plot, same door)
    for name, spec in HOUSES.items():
        img, rise = building(name, **spec)
        out[name] = gh.kit_picture(name, spec['w'], spec['h'], spec['door_col'], img.size, spec.get('sign')) or img
    out['wind_bell'] = wind_bell()
    out['lamp_post'] = lamp_post()
    for k in range(5):
        out['flag_pole_%d' % k] = flag_pole(k)
    out['bench'] = bench()
    out['planter_a'] = planter(0)
    out['planter_b'] = planter(1)
    out['barrel'] = barrel()
    out['crates'] = crates()
    out['signpost'] = signpost()
    out['healer_tent'] = healer_tent()
    out['market_stall'] = market_stall()
    out['telescope'] = telescope()
    out['anchor_bollard'] = anchor_bollard()
    for k in range(3):
        out['standing_stone_%d' % k] = standing_stone(k, 48 + k * 6)
    out['ruin_arch'] = ruin_arch()
    out['crystal_a'] = crystal(0)
    out['crystal_b'] = crystal(1)
    out['boulder_a'] = boulder(0)
    out['boulder_b'] = boulder(1, 26, 22)
    out['mooring_post'] = mooring_post()
    out['ropeway_station_haven'] = ropeway_station(True)
    out['cable_car'] = cable_car()
    img, _ = gearhouse()
    out['gearhouse'] = img
    out['gear_window_broken'] = gear_window(False)
    out['gear_window_fixed'] = gear_window(True)
    out['windmill'] = windmill()
    out['windmill_low'] = windmill(rise=64)
    out['windmill_sails_inked'] = windmill_sails(20, True)
    out['windmill_sails_clean'] = windmill_sails(20, False)
    out['anchor_cage'] = anchor_cage()
    out['workbench'] = workbench()
    out['tool_wall'] = tool_wall()
    out['ropeway_model'] = ropeway_model()
    out['bookshelf_a'] = bookshelf(0)
    out['bookshelf_b'] = bookshelf(1)
    out['fireplace'] = fireplace()
    out['bed_blue'] = bed(hexc('3c6ca8'))
    out['bed_red'] = bed(hexc('a8443c'))
    out['table_round'] = table_round()
    out['counter'] = counter()
    out['plant_pot'] = plant_pot()
    out['wall_window'] = wall_window()
    return out


def main():
    for name, fn in TILES.items():
        save(fn(), 'tiles', name)
    props = make_props()
    for name, img in props.items():
        save(img, 'props', name)
    people = os.path.join(ROOT, 'assets', 'overworld', 'people')
    winch_sheet().save(os.path.join(people, 'cable_winch.png'))
    cat_sheet().save(os.path.join(people, 'haven_cat.png'))
    contact_sheet(props)
    print('chapter 2 kit: %d tiles, %d props' % (len(TILES), len(props)))


def contact_sheet(props):
    from PIL import ImageFont
    W = 1400
    sheet = Image.new('RGBA', (W, 3000), (60, 64, 72, 255))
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
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'chapter2_kit.png'))


if __name__ == '__main__':
    main()
