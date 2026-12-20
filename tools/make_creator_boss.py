"""The hidden Creator boss, drawn in code: his two battle forms, the Margin (the room outside the drawn world where
he sits) and its battle background. Fully original designs.

The Creator is the one who drew the world: a tall figure in a hooded coat stitched from crumpled sketch pages, a
gold pen as tall as he is, two gold points of light under the hood. Unmasked, he is a silhouette of pure ink with a
white sketch line around him, gold eyes, messy hair, and pages circling him like a storm.

    python tools/make_creator_boss.py

Writes:
  assets/battle/sheets/the_creator.png              384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt, defeat)
  assets/battle/sheets/creator_unmasked.png         the same layout, the second form
  assets/battle/backgrounds/the_margin_background.png  640x360: a dark sketchbook void, floating pages, the desk lamp
  assets/overworld/creator/the_margin_ground.png    640x448: the Margin floor (20 x 14 tiles of 32)
  assets/overworld/creator/the_margin_above.png     640x448: what draws over the player (the lamp's light, desk top)
  tools/preview/creator_boss_big.png                both sheets at 4x, for checking by eye
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, draw_text, text_width

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64

COAT, COAT_L, COAT_D = hexc('2c2b38'), hexc('454459'), hexc('17161f')
PAPER, PAPER_D, PAPER_L = hexc('e9e2cc'), hexc('b9b096'), hexc('fbf7ea')
PENCIL = hexc('5b5a66')
GOLD, GOLD_L, GOLD_D = hexc('f2c14e'), hexc('fff0b0'), hexc('a87418')
INKB, INKB_L = hexc('100e19'), hexc('2a2540')
SKETCH = hexc('f4efe0')
RED = hexc('d8463c')
GRID = hexc('b9cbe0')


def _alpha(img, alpha):
    if alpha < 255:
        img.putalpha(img.getchannel('A').point(lambda v: v * alpha // 255))
    return img


def _page(d, x, y, w, h, ang, col=PAPER, lines=True):
    """A small sheet of paper, turned by `ang` radians, with pencil lines."""
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    for px, py in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
        pts.append((x + px * ca - py * sa, y + px * sa + py * ca))
    d.polygon(pts, fill=col)
    if lines and w >= 5:
        for k in range(1, int(h) // 2):
            yy = -h / 2 + k * 2
            a = (x + (-w / 2 + 1) * ca - yy * sa, y + (-w / 2 + 1) * sa + yy * ca)
            b = (x + (w / 2 - 1) * ca - yy * sa, y + (w / 2 - 1) * sa + yy * ca)
            d.line([a, b], fill=PAPER_D)


# ------------------------------------------------------------------ form 1: the hooded Creator

def creator_frame(row, col):
    img = new(F, F)
    d = ImageDraw.Draw(img)
    t = col / 6.0
    bob = int(round(math.sin(t * math.tau) * 1.5))
    lean, reach, alpha, sink, flash = 0, 0.0, 255, 0, False
    if row == 1:
        lean = [0, -2, -4, 4, 6, 2][col]
        reach = [0.0, -0.3, -0.6, 1.0, 0.9, 0.3][col]
    elif row == 2:
        lean = [-4, -6, -5, -3, -1, 0][col]
        flash = col % 2 == 0
    elif row == 3:
        sink = [0, 2, 6, 12, 18, 26][col]
        alpha = [255, 235, 200, 150, 95, 40][col]
    cx, base = 28 + lean, 60 + sink
    top = 6 + bob + sink
    # pages trailing behind him like a cape, flapping
    for k in range(5):
        r = rng('cape', k)
        fl = math.sin(t * math.tau + k) * 2
        _page(d, cx - 12 - k * 2, top + 24 + k * 6 + fl, 7, 9, -0.4 + r.random() * 0.8 + fl * 0.05, PAPER if k % 2 else PAPER_D)
    # the long coat
    coat = [(cx - 8, top + 18), (cx - 13, base - 2), (cx - 15, base), (cx + 14, base), (cx + 12, base - 2), (cx + 9, top + 18)]
    d.polygon(coat, fill=COAT)
    d.line([(cx + 8, top + 20), (cx + 12, base - 2)], fill=COAT_L)
    d.line([(cx - 3, top + 22), (cx - 6, base - 1)], fill=COAT_D)
    # the hem: torn page edges with pencil writing on them
    for k in range(7):
        x = cx - 14 + k * 4
        r = rng('hem', k)
        h = 3 + r.randint(0, 3)
        rect(d, x, base - h, 4, h, PAPER if k % 2 else PAPER_D)
        hline(d, x + 1, base - h + 1, 2, PENCIL)
    # a belt of gold
    hline(d, cx - 9, top + 30, 19, GOLD_D)
    rect(d, cx, top + 29, 3, 3, GOLD)
    # the hood: deep, with the opening toward the right
    ellipse(d, cx - 10, top, 22, 22, COAT)
    ellipse(d, cx - 8, top + 1, 8, 5, COAT_L)
    d.polygon([(cx - 10, top + 12), (cx - 15, top + 22), (cx - 6, top + 20)], fill=COAT)   # the hood's tail
    ellipse(d, cx - 1, top + 6, 13, 13, COAT_D)
    ellipse(d, cx + 1, top + 8, 10, 10, INKB)
    # two gold points of light, and a glow under them
    eye = GOLD_L if not flash else hexc('ffffff')
    blink = row == 0 and col == 3
    for ex in (cx + 4, cx + 8):
        if blink:
            hline(d, ex - 1, top + 12, 3, GOLD)
        else:
            rect(d, ex - 1, top + 11, 2, 2, eye)
    d.point((cx + 6, top + 16), fill=GOLD_D)
    # the arms: the front one holds the gold pen
    sx0, sy0 = cx + 8, top + 22
    ang = math.radians(-60 + reach * 85)
    hx, hy = sx0 + 6 + reach * 6, sy0 + 6 - reach * 2
    d.line([(sx0, sy0), (hx, hy)], fill=COAT, width=4)
    ellipse(d, hx - 2, hy - 2, 5, 5, PAPER_D)          # a hand in a paper glove
    ln = 30
    px0, py0 = hx - math.cos(ang) * 10, hy - math.sin(ang) * 10
    px1, py1 = hx + math.cos(ang) * (ln - 10), hy + math.sin(ang) * (ln - 10)
    d.line([(px0, py0), (px1, py1)], fill=GOLD_D, width=3)
    d.line([(px0, py0), (px1, py1)], fill=GOLD, width=1)
    nib = [(px1 + math.cos(ang) * 6, py1 + math.sin(ang) * 6),
           (px1 + math.cos(ang + 1.6) * 2.5, py1 + math.sin(ang + 1.6) * 2.5),
           (px1 + math.cos(ang - 1.6) * 2.5, py1 + math.sin(ang - 1.6) * 2.5)]
    d.polygon(nib, fill=GOLD_L)
    d.point((int(nib[0][0]), int(nib[0][1])), fill=INKB)
    d.line([(cx - 8, top + 22), (cx - 11, top + 32)], fill=COAT, width=4)        # the back arm
    if row == 1 and reach >= 0.9:          # a sweep of gold ink where the pen cuts
        for k in range(9):
            a = math.radians(-70 + k * 16)
            x, y = cx + 18 + math.cos(a) * 20, top + 24 + math.sin(a) * 20
            ellipse(d, x - 1.5, y - 1.5, 3 if k % 2 else 4, 3 if k % 2 else 4, GOLD if k % 2 else GOLD_L)
    if row == 0:                           # one crumpled page orbiting him slowly
        a = t * math.tau
        ellipse(d, cx + math.cos(a) * 20 - 2, top + 30 + math.sin(a) * 6 - 2, 5, 5, PAPER)
    if row == 3 and col >= 1:              # he comes apart into pages
        for k in range(col * 2):
            r = rng('defpages', col, k)
            _page(d, cx - 16 + r.randint(0, 32), top + r.randint(0, 40) - col * 3, 6, 7, r.random() * 3, PAPER)
    img = outline(img, hexc('0b0a12'))
    if flash:
        white = Image.new('RGBA', img.size, (255, 255, 255, 0))
        img = Image.blend(img, Image.composite(Image.new('RGBA', img.size, (255, 255, 255, 255)), white, img.getchannel('A')), 0.35)
    return _alpha(img, alpha)


# ------------------------------------------------------------------ form 2: unmasked

def unmasked_frame(row, col):
    img = new(F, F)
    d = ImageDraw.Draw(img)
    t = col / 6.0
    bob = int(round(math.sin(t * math.tau) * 2))
    lean, reach, alpha, sink, flash = 0, 0.0, 255, 0, False
    if row == 1:
        lean = [0, -3, -4, 5, 7, 2][col]
        reach = [0.0, -0.4, -0.7, 1.0, 1.0, 0.3][col]
    elif row == 2:
        lean = [-5, -7, -5, -3, -1, 0][col]
        flash = col % 2 == 0
    elif row == 3:
        sink = [0, 2, 6, 12, 18, 26][col]
        alpha = [255, 230, 190, 140, 90, 35][col]
    cx, base = 29 + lean, 60 + sink
    top = 7 + bob + sink
    body = new(F, F)
    b = ImageDraw.Draw(body)
    # legs, a torso in an open coat, arms
    b.polygon([(cx - 6, top + 34), (cx - 9, base), (cx - 4, base), (cx - 1, top + 42), (cx + 2, base), (cx + 7, base),
               (cx + 5, top + 34)], fill=INKB)
    b.polygon([(cx - 9, top + 16), (cx - 11, top + 36), (cx + 10, top + 36), (cx + 9, top + 16)], fill=INKB)
    b.polygon([(cx - 9, top + 18), (cx - 16, base - 4), (cx - 10, base - 6), (cx - 6, top + 34)], fill=INKB_L)   # the coat tail
    # the head and messy hair
    ellipse(b, cx - 7, top + 1, 15, 15, INKB)
    for k, (dx, dy) in enumerate(((-8, 2), (-6, -3), (-2, -5), (3, -4), (7, -1), (9, 3))):
        sway = math.sin(t * math.tau + k) * 1
        b.polygon([(cx + dx - 3, top + 6), (cx + dx + sway, top + dy), (cx + dx + 3, top + 6)], fill=INKB)
    b.rectangle([cx - 2, top + 14, cx + 2, top + 17], fill=INKB)                    # neck
    # the front arm: the gold pen, swung forward on the attack
    sx0, sy0 = cx + 7, top + 19
    ang = math.radians(-50 + reach * 90)
    hx, hy = sx0 + 7 + reach * 7, sy0 + 7 - reach * 3
    b.line([(sx0, sy0), (hx, hy)], fill=INKB, width=4)
    b.line([(cx - 8, top + 19), (cx - 12, top + 31)], fill=INKB, width=4)          # the back arm
    body = outline(body, SKETCH)                                                    # the white sketch line
    body = outline(body, hexc('3a3550'))
    img.alpha_composite(body)
    d = ImageDraw.Draw(img)
    # pencil hatching inside the silhouette
    for k in range(6):
        d.line([(cx - 8 + k * 3, top + 22), (cx - 11 + k * 3, top + 30)], fill=INKB_L)
    # gold eyes
    eye = GOLD_L if not flash else hexc('ffffff')
    if row == 0 and col == 2:
        hline(d, cx + 1, top + 8, 2, GOLD)
        hline(d, cx + 5, top + 8, 2, GOLD)
    else:
        rect(d, cx + 1, top + 7, 2, 2, eye)
        rect(d, cx + 5, top + 7, 2, 2, eye)
    # the pen
    px0, py0 = hx - math.cos(ang) * 8, hy - math.sin(ang) * 8
    px1, py1 = hx + math.cos(ang) * 18, hy + math.sin(ang) * 18
    d.line([(px0, py0), (px1, py1)], fill=GOLD_D, width=3)
    d.line([(px0, py0), (px1, py1)], fill=GOLD, width=1)
    d.polygon([(px1 + math.cos(ang) * 6, py1 + math.sin(ang) * 6),
               (px1 + math.cos(ang + 1.6) * 2.5, py1 + math.sin(ang + 1.6) * 2.5),
               (px1 + math.cos(ang - 1.6) * 2.5, py1 + math.sin(ang - 1.6) * 2.5)], fill=GOLD_L)
    # pages circling him; the ring tightens on the attack
    n = 5 if row != 3 else max(0, 5 - col)
    for k in range(n):
        a = t * math.tau * (1.0 if row != 1 else 2.0) + k * math.tau / 5
        rx, ry = (24, 7) if row != 1 else (18, 5)
        x, y = cx + math.cos(a) * rx, top + 26 + math.sin(a) * ry
        if math.sin(a) < 0:
            continue                                                                # behind him: hidden
        _page(d, x, y, 6, 8, a * 0.5, PAPER if k % 2 else PAPER_L)
        if k == 0:
            rect(d, int(x) - 1, int(y) - 1, 2, 2, RED)                              # a red correction mark
    if row == 1 and reach >= 0.9:          # a slash of red pen
        for k in range(10):
            a = math.radians(-80 + k * 15)
            x, y = cx + 20 + math.cos(a) * 21, top + 22 + math.sin(a) * 21
            ellipse(d, x - 1.5, y - 1.5, 4, 4, RED if k % 3 else GOLD_L)
    if row == 3 and col >= 1:              # the ink runs and the pages scatter
        for k in range(col * 2):
            r = rng('unmaskdef', col, k)
            _page(d, cx - 18 + r.randint(0, 36), top - col * 4 + r.randint(0, 30), 6, 7, r.random() * 3, PAPER)
        for k in range(col):
            r = rng('drip', col, k)
            x = cx - 8 + r.randint(0, 16)
            rect(d, x, base - 2, 2, 2 + r.randint(0, 6), INKB)
    if flash:
        img = Image.blend(img, Image.composite(Image.new('RGBA', img.size, (255, 255, 255, 255)), new(F, F), img.getchannel('A')), 0.35)
    return _alpha(img, alpha)


def sheet(frame_fn):
    out = new(6 * F, 4 * F)
    for row in range(4):
        for col in range(6):
            out.alpha_composite(frame_fn(row, col), (col * F, row * F))
    return out


# ------------------------------------------------------------------ the Margin (the room) and its battle background

def paper_floor(d, w, h, seed):
    rect(d, 0, 0, w, h, PAPER)
    r = rng('paper', seed)
    for _ in range(w * h // 40):                                                    # paper grain
        x, y = r.randint(0, w - 1), r.randint(0, h - 1)
        d.point((x, y), fill=PAPER_D if r.random() < 0.5 else PAPER_L)
    for x in range(0, w, 16):                                                       # the faint blue grid
        vline(d, x, 0, h, mix(PAPER, GRID, 0.45))
    for y in range(0, h, 16):
        hline(d, 0, y, w, mix(PAPER, GRID, 0.45))


def sketch_line(d, pts, col=PENCIL, seed=0):
    """A pencil line that wobbles a little, as if drawn by hand."""
    r = rng('sk', seed, len(pts))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / 6))
        prev = (x0, y0)
        for k in range(1, n + 1):
            q = (x0 + (x1 - x0) * k / n + r.uniform(-0.7, 0.7), y0 + (y1 - y0) * k / n + r.uniform(-0.7, 0.7))
            d.line([prev, q], fill=col)
            prev = q


def crumpled(d, x, y, s, seed, floor=PAPER):
    r = rng('crump', seed)
    d.ellipse([x - s, y + s - 3, x + s, y + s + 2], fill=mix(floor, hexc('000000'), 0.22))   # its shadow first
    pts = [(x + math.cos(a) * s * (0.75 + r.random() * 0.4), y + math.sin(a) * s * (0.75 + r.random() * 0.4))
           for a in [k * math.tau / 9 for k in range(9)]]
    d.polygon(pts, fill=PAPER_L)
    for k in range(3):
        d.line([pts[k * 3], (x + r.uniform(-2, 2), y + r.uniform(-2, 2))], fill=PAPER_D)
    d.line([pts[1], pts[2], pts[3]], fill=PAPER_D)


def margin_ground():
    W, H = 640, 448
    img = new(W, H)
    d = ImageDraw.Draw(img)
    paper_floor(d, W, H, 1)
    # the edge of the page: past it is the dark nothing outside the story, and unfinished pencil strokes
    edge = new(W, H)
    e = ImageDraw.Draw(edge)
    rect(e, 0, 0, W, H, COAT_D)
    r = rng('edge')
    pts = []
    for x in range(0, W + 1, 16):
        pts.append((x, 30 + r.randint(-4, 4)))
    inner = pts + [(W - 30 + r.randint(-4, 4), y) for y in range(40, H - 30, 16)]
    inner += [(x, H - 30 + r.randint(-4, 4)) for x in range(W, -1, -16)]
    inner += [(30 + r.randint(-4, 4), y) for y in range(H - 40, 30, -16)]
    e.polygon(inner, fill=(0, 0, 0, 0))
    img.alpha_composite(edge)
    for k in range(80):                                                             # half-drawn strokes into the dark
        r2 = rng('strokes', k)
        side = k % 4
        if side == 0:
            x, y = r2.randint(20, W - 20), 30
            sketch_line(d, [(x, y), (x + r2.randint(-10, 10), y - r2.randint(6, 22))], PAPER_D, k)
        elif side == 1:
            x, y = r2.randint(20, W - 20), H - 30
            sketch_line(d, [(x, y), (x + r2.randint(-10, 10), y + r2.randint(6, 22))], PAPER_D, k)
        elif side == 2:
            x, y = 30, r2.randint(30, H - 30)
            sketch_line(d, [(x, y), (x - r2.randint(6, 22), y + r2.randint(-10, 10))], PAPER_D, k)
        else:
            x, y = W - 30, r2.randint(30, H - 30)
            sketch_line(d, [(x, y), (x + r2.randint(6, 22), y + r2.randint(-10, 10))], PAPER_D, k)
    # pencil drafts of places you've been, drawn on the floor: a house, the pagoda, the clock tower
    sketch_line(d, [(84, 300), (84, 250), (120, 222), (156, 250), (156, 300), (84, 300)], PENCIL, 1)
    sketch_line(d, [(110, 300), (110, 276), (130, 276), (130, 300)], PENCIL, 2)
    for k in range(5):
        y = 290 - k * 24
        wdt = 52 - k * 8
        sketch_line(d, [(520 - wdt, y), (520 + wdt, y), (520 + wdt - 6, y - 14), (520 - wdt + 6, y - 14), (520 - wdt, y)], PENCIL, 10 + k)
    sketch_line(d, [(500, 300), (500, 196), (540, 196), (540, 300)], mix(PENCIL, PAPER, 0.5), 20)
    sketch_line(d, [(470, 372), (470, 330), (490, 316), (510, 330), (510, 372)], mix(PENCIL, PAPER, 0.4), 30)
    d.ellipse([480, 336, 500, 356], outline=mix(PENCIL, PAPER, 0.4))
    # eraser crumbs, pencil shavings, crumpled pages
    for k in range(40):
        r3 = rng('crumb', k)
        x, y = r3.randint(48, W - 48), r3.randint(140, H - 48)
        rect(d, x, y, 2, 1, hexc('e7a9a9') if k % 3 else hexc('c9a46a'))
    for k, (x, y) in enumerate(((70, 150), (200, 380), (420, 120), (580, 200), (360, 400), (250, 160), (600, 380))):
        crumpled(d, x, y, 7 + k % 3, k)
    # the desk at the top middle (cells x 7..12, y 1..3): wood, a lamp, the monitor, stacks of pages
    dx, dy, dw, dh = 224, 40, 192, 76
    rect(d, dx + 6, dy + dh, dw - 12, 8, mix(PAPER, hexc('000000'), 0.25))
    rect(d, dx, dy + 20, dw, dh - 20, hexc('6e4a2e'))
    rect(d, dx, dy + 20, dw, 8, hexc('8f6640'))
    hline(d, dx, dy + 27, dw, hexc('4e321e'))
    for x in (dx + 6, dx + dw - 14):
        rect(d, x, dy + dh - 6, 8, 12, hexc('4e321e'))
    # the monitor, showing the game's own title screen in tiny pixels
    mx, my = dx + 70, dy - 6
    rect(d, mx, my, 56, 36, hexc('1d1c26'))
    rect(d, mx + 3, my + 3, 50, 28, hexc('3c6fb4'))
    rect(d, mx + 3, my + 22, 50, 9, hexc('4e9a46'))
    draw_text(img, mx + 6, my + 8, 'HUMANMON', GOLD, gap=0)
    rect(d, mx + 24, my + 36, 8, 6, hexc('1d1c26'))
    rect(d, mx + 16, my + 42, 24, 3, hexc('1d1c26'))
    # the lamp, the mug, sticky notes, the page stacks and the inkwell
    d.line([(dx + 20, dy + 22), (dx + 26, dy - 4), (dx + 40, dy - 10)], fill=hexc('3a3a44'), width=3)
    d.polygon([(dx + 36, dy - 16), (dx + 52, dy - 8), (dx + 40, dy - 2)], fill=GOLD_D)
    ellipse(d, dx + 14, dy + 20, 14, 5, hexc('3a3a44'))
    rect(d, dx + 140, dy + 8, 12, 14, hexc('e8e4dc'))
    rect(d, dx + 152, dy + 12, 3, 6, hexc('e8e4dc'))
    rect(d, dx + 142, dy + 10, 8, 3, hexc('6a3a20'))
    for k, col in enumerate((hexc('f7e36a'), hexc('f6a8c8'), hexc('9fe0a4'))):
        rect(d, mx + 58 + k * 2, my + 4 + k * 9, 9, 8, col)
    for k in range(6):
        _page(d, dx + 168 + (k % 2), dy + 18 - k * 2, 18, 12, 0.05 * (k - 3))
    ellipse(d, dx + 120, dy + 14, 9, 8, INKB)
    rect(d, dx + 122, dy + 12, 5, 3, INKB_L)
    # the chair, pushed back (he's standing now)
    rect(d, dx + 86, dy + dh + 8, 26, 18, hexc('3e3a52'))
    rect(d, dx + 90, dy + dh + 26, 3, 8, hexc('22202e'))
    rect(d, dx + 105, dy + dh + 26, 3, 8, hexc('22202e'))
    # the way back: a glowing game screen standing on the floor at the bottom middle
    sx, sy = 288, 400
    rect(d, sx - 4, sy - 4, 72, 44, hexc('1d1c26'))
    rect(d, sx, sy, 64, 36, hexc('9bd0ff'))
    rect(d, sx, sy + 24, 64, 12, hexc('cfe9ff'))
    draw_text(img, sx + 6, sy + 10, 'HOME', hexc('1d3a66'), gap=1)
    return img


def margin_above():
    """The desk lamp's warm light pool, drawn over the player."""
    W, H = 640, 448
    img = new(W, H)
    glow = new(W, H)
    g = ImageDraw.Draw(glow)
    for k in range(10):
        rr = 140 - k * 12
        g.ellipse([320 - rr, 110 - rr * 0.6, 320 + rr, 110 + rr * 0.6], fill=(255, 214, 120, 6 + k * 2))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(6)))
    return img


def margin_battle_bg():
    W, H = 640, 360
    img = new(W, H)
    d = ImageDraw.Draw(img)
    for y in range(H):
        hline(d, 0, y, W, mix(hexc('0d0c14'), hexc('2a2638'), y / H))
    # far pages drifting in the dark, a few with drafts of the world on them
    for k in range(34):
        r = rng('bgpage', k)
        x, y = r.randint(0, W), r.randint(0, 220)
        s = r.uniform(0.5, 1.4)
        col = mix(PAPER, hexc('2a2638'), 0.75 - s * 0.35)
        _page(d, x, y, 18 * s, 24 * s, r.uniform(-0.8, 0.8), col, lines=s > 1.0)
    # a huge faint sketch of the gauntlet with six circles, half-erased
    ring = [(320 + math.cos(k * math.tau / 6 - math.pi / 2) * 70, 120 + math.sin(k * math.tau / 6 - math.pi / 2) * 70) for k in range(6)]
    for k, (x, y) in enumerate(ring):
        d.ellipse([x - 12, y - 12, x + 12, y + 12], outline=mix(hexc('3a3650'), GOLD_D, 0.35))
    d.ellipse([290, 90, 350, 150], outline=mix(hexc('3a3650'), GOLD_D, 0.25))
    # the floor: one giant sheet of paper, lit by the desk lamp's pool
    floor = mix(PAPER, hexc('2a2638'), 0.45)
    d.polygon([(0, 250), (W, 236), (W, H), (0, H)], fill=floor)
    for x in range(-240, W + 240, 48):
        d.line([(320 + (x - 320) * 0.4, 243), (x, H)], fill=mix(floor, GRID, 0.35))
    for k in range(7):
        y = 248 + k * k * 2.6
        d.line([(0, y + 6), (W, y - 6)], fill=mix(floor, GRID, 0.35))
    glow = new(W, H)
    g = ImageDraw.Draw(glow)
    for k in range(12):
        rr = 300 - k * 22
        g.ellipse([320 - rr, 300 - rr * 0.32, 320 + rr, 300 + rr * 0.32], fill=(255, 214, 120, 8 + k * 2))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(8)))
    d = ImageDraw.Draw(img)
    # fighting spots: two pencil circles
    for (x, y, rx) in ((150, 318, 100), (470, 262, 80)):
        d.ellipse([x - rx, y - rx * 0.22, x + rx, y + rx * 0.22], outline=PENCIL)
        d.ellipse([x - rx + 3, y - rx * 0.22 + 2, x + rx - 2, y + rx * 0.22 - 1], outline=mix(PENCIL, PAPER, 0.4))
    # crumpled pages on the floor
    for k, (x, y) in enumerate(((40, 300), (600, 280), (330, 340), (250, 262), (560, 340))):
        crumpled(d, x, y, 6 + k % 3, 100 + k, floor)
    return img


def portrait(frame_fn, unmasked):
    """64x64 dialogue face: the head and shoulders of the idle frame at 2x on dark sketch paper."""
    img = new(64, 64, hexc('1b1a24'))
    d = ImageDraw.Draw(img)
    for x in range(0, 64, 8):
        vline(d, x, 0, 64, hexc('24232f'))
    for y in range(0, 64, 8):
        hline(d, 0, y, 64, hexc('24232f'))
    f = frame_fn(0, 0)
    box = (14, 2, 46, 34) if not unmasked else (15, 2, 47, 34)
    head = f.crop(box).resize((64, 64), Image.NEAREST)
    img.alpha_composite(head)
    return img


def main():
    out = {
        'assets/portraits/margin_creator.png': portrait(creator_frame, False),
        'assets/portraits/margin_creator_unmasked.png': portrait(unmasked_frame, True),
        'assets/battle/sheets/the_creator.png': sheet(creator_frame),
        'assets/battle/sheets/creator_unmasked.png': sheet(unmasked_frame),
        'assets/battle/backgrounds/the_margin_background.png': margin_battle_bg(),
        'assets/overworld/creator/the_margin_ground.png': margin_ground(),
        'assets/overworld/creator/the_margin_above.png': margin_above(),
    }
    for rel, im in out.items():
        path = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        im.save(path)
        print('wrote', rel, im.size)
    big = new(6 * F * 4, 8 * F * 4, hexc('8a8aa0'))
    a = out['assets/battle/sheets/the_creator.png'].resize((6 * F * 4, 4 * F * 4), Image.NEAREST)
    b = out['assets/battle/sheets/creator_unmasked.png'].resize((6 * F * 4, 4 * F * 4), Image.NEAREST)
    big.alpha_composite(a, (0, 0))
    big.alpha_composite(b, (0, 4 * F * 4))
    os.makedirs(os.path.join(ROOT, 'tools/preview'), exist_ok=True)
    big.save(os.path.join(ROOT, 'tools/preview/creator_boss_big.png'))


if __name__ == '__main__':
    main()
