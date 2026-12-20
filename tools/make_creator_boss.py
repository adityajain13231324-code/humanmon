"""The hidden Creator boss, drawn in code: his two looks, the Margin (the room outside the drawn world where he
works) and its battle background. Fully original designs.

The Creator is the one who drew the world: a tall figure in a hooded coat stitched together from sketch pages, a
gold pen as tall as he is, two gold points of light under the hood. He is the trainer in his fight: he draws ink
copies of your team. When they fall he steps in himself as the void form: a gaunt silhouette of pure ink with a
white sketch line round him, wild ink hair, red eyes that leak red ink, a crooked red grin, red cracks across his
chest, a black quill-blade with a red nib, and burning pages circling him.

    python tools/make_creator_boss.py

Writes:
  assets/battle/sheets/the_creator.png              768x512: 6 x 4 frames of 128 (idle, attack, hurt, defeat): the
                                                    hooded Creator (his look on the map and on the boss card)
  assets/battle/sheets/creator_unmasked.png         the same layout: the void form
  assets/battle/trainers/the_creator.png            the hooded Creator standing on the field as a trainer
  assets/portraits/margin_creator.png, margin_creator_unmasked.png   64x64 dialogue faces
  assets/battle/backgrounds/the_margin_background.png  640x360
  assets/overworld/creator/the_margin_ground.png    640x448: the Margin (20 x 14 tiles of 32)
  assets/overworld/creator/the_margin_above.png     640x448: the lamp's light and the shadow at the page's edge
  tools/preview/creator_boss_big.png                both sheets at 2x, for checking by eye
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, draw_text

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 128

COAT, COAT_L, COAT_D, COAT_DD = hexc('2a2936'), hexc('44435a'), hexc('1a1922'), hexc('101016')
PAPER, PAPER_D, PAPER_L, PAPER_DD = hexc('e9e2cc'), hexc('c3b99c'), hexc('fbf7ea'), hexc('9a906f')
PENCIL = hexc('5b5a66')
GOLD, GOLD_L, GOLD_D, GOLD_DD = hexc('f2c14e'), hexc('fff0b0'), hexc('b07a1c'), hexc('6e4a10')
INK, INK_M, INK_L = hexc('07060b'), hexc('15121f'), hexc('2b2540')
SKETCH = hexc('efe8d6')
RED, RED_L, RED_D, RED_DD = hexc('ff2b2b'), hexc('ffb0a0'), hexc('b0101e'), hexc('5c0610')
EMBER = hexc('ff7a2a')
GRID = hexc('b9cbe0')


def _alpha(img, alpha):
    if alpha < 255:
        img.putalpha(img.getchannel('A').point(lambda v: v * alpha // 255))
    return img


def _rot(cx, cy, pts, ang):
    ca, sa = math.cos(ang), math.sin(ang)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def _page(d, x, y, w, h, ang, col=PAPER, lines=True, line_col=None, burn=False):
    """A sheet of paper turned by `ang`, with pencil lines (and a burning edge)."""
    pts = _rot(x, y, [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], ang)
    d.polygon(pts, fill=col)
    if lines and w >= 5:
        lc = line_col or PAPER_DD
        for k in range(1, int(h) // 2):
            yy = -h / 2 + k * 2
            a, b = _rot(x, y, [(-w / 2 + 1, yy), (w / 2 - 1.5, yy)], ang)
            d.line([a, b], fill=lc)
    if burn:
        a, b = _rot(x, y, [(w / 2, -h / 2), (w / 2, h / 2)], ang)
        d.line([a, b], fill=EMBER, width=1)
        c, e = _rot(x, y, [(w / 2 - 1, -h / 2), (w / 2 - 1, h / 2)], ang)
        d.line([c, e], fill=RED_D, width=1)


def _glow(img, pts, col, radius, blur):
    """Soft light blobs (added under the figure)."""
    layer = new(img.width, img.height)
    g = ImageDraw.Draw(layer)
    for (x, y) in pts:
        g.ellipse([x - radius, y - radius, x + radius, y + radius], fill=col)
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    img.alpha_composite(layer)


def _flash(img, amount=0.4):
    white = Image.composite(Image.new('RGBA', img.size, (255, 255, 255, 255)), new(img.width, img.height), img.getchannel('A'))
    return Image.blend(img, white, amount)


# ------------------------------------------------------------------ the hooded Creator

def _pose(row, col, bob_amp=2.0):
    t = col / 6.0
    p = {'t': t, 'bob': math.sin(t * math.tau) * bob_amp, 'lean': 0.0, 'reach': 0.0, 'alpha': 255, 'sink': 0.0,
         'flash': False, 'melt': 0.0}
    if row == 1:
        p['lean'] = [0, -4, -7, 7, 10, 3][col]
        p['reach'] = [0.0, -0.35, -0.7, 1.0, 0.95, 0.35][col]
    elif row == 2:
        p['lean'] = [-8, -11, -9, -6, -3, -1][col]
        p['flash'] = col in (0, 2)
    elif row == 3:
        p['sink'] = [0, 3, 10, 20, 32, 46][col]
        p['alpha'] = [255, 240, 210, 165, 110, 50][col]
        p['melt'] = col / 5.0
    return p


def creator_frame(row, col):
    """The hooded Creator, 128x128, facing right."""
    P = _pose(row, col)
    img = new(F, F)
    d = ImageDraw.Draw(img)
    t = P['t']
    cx = 56 + P['lean']
    base = 122 + P['sink']
    top = 10 + P['bob'] + P['sink']
    # the page cape streaming behind him
    for k in range(9):
        r = rng('cape2', k)
        fl = math.sin(t * math.tau + k * 0.8) * 3
        x = cx - 22 - k * 2.2 + fl * 0.5
        y = top + 40 + k * 8 + fl
        _page(d, x, y, 13, 16, -0.5 + r.random() * 0.9 + fl * 0.04, PAPER if k % 2 else PAPER_D)
    # the coat: long, flared, stitched from page panels
    coat = [(cx - 15, top + 34), (cx - 25, base - 6), (cx - 28, base), (cx + 26, base), (cx + 23, base - 6), (cx + 16, top + 34)]
    d.polygon(coat, fill=COAT)
    for k in range(10):                                        # paper panels sewn in, darkened by ink
        r = rng('panel', k)
        px = cx - 18 + (k % 4) * 10 + r.randint(-1, 1)
        py = top + 46 + (k // 4) * 22 + r.randint(-2, 2)
        if py > base - 10:
            continue
        pc = mix(COAT, PAPER_D, 0.18 + r.random() * 0.12)
        rect(d, px, py, 9, 13, pc)
        for j in range(3):
            hline(d, px + 1, py + 3 + j * 3, 7, mix(pc, COAT_D, 0.5))
        for j in range(0, 13, 3):                              # stitches
            d.point((px - 1, py + j), fill=COAT_L)
    d.line([(cx + 15, top + 36), (cx + 23, base - 6)], fill=COAT_L, width=2)   # the lit edge
    d.line([(cx - 4, top + 40), (cx - 10, base - 2)], fill=COAT_D, width=2)    # a deep fold
    d.line([(cx + 5, top + 40), (cx + 7, base - 2)], fill=COAT_D)
    for k in range(11):                                        # the torn hem, ink dripping off it
        x = cx - 27 + k * 5
        r = rng('hem2', k)
        h = 5 + r.randint(0, 5)
        rect(d, x, base - h, 5, h, PAPER if k % 2 else PAPER_D)
        hline(d, x + 1, base - h + 2, 3, PENCIL)
        if k % 3 == 0:
            vline(d, x + 2, base, 2 + r.randint(0, 3), INK_L)
    rect(d, cx - 16, top + 56, 33, 4, COAT_DD)                 # the belt, pens tucked in, a gold buckle
    rect(d, cx - 2, top + 55, 6, 6, GOLD)
    rect(d, cx - 1, top + 56, 4, 4, GOLD_D)
    for k, c in enumerate((GOLD_D, RED_D, PENCIL)):
        d.line([(cx - 12 + k * 4, top + 52), (cx - 10 + k * 4, top + 62)], fill=c, width=2)
    # shoulders and the deep hood
    ellipse(d, cx - 18, top + 26, 36, 18, COAT)
    ellipse(d, cx - 18, top, 38, 40, COAT)
    ellipse(d, cx - 14, top + 2, 14, 8, COAT_L)
    d.polygon([(cx - 18, top + 20), (cx - 28, top + 40), (cx - 12, top + 36)], fill=COAT)
    ellipse(d, cx - 1, top + 10, 23, 25, COAT_D)
    ellipse(d, cx + 2, top + 13, 19, 21, INK)
    for k in range(6):
        d.point((cx - 6 + k * 2, top + 3 + (k % 2)), fill=COAT_L)
    blink = row == 0 and col == 3                              # two gold points of light
    eye = hexc('ffffff') if P['flash'] else GOLD_L
    for ex in (cx + 8, cx + 15):
        if blink:
            hline(d, ex - 1, top + 23, 4, GOLD)
        else:
            rect(d, ex - 1, top + 21, 3, 3, eye)
            d.point((ex + 1, top + 21), fill=hexc('ffffff'))
    hline(d, cx + 9, top + 29, 6, GOLD_DD)
    d.line([(cx - 14, top + 38), (cx - 20, top + 62)], fill=COAT, width=7)    # the back arm
    ellipse(d, cx - 24, top + 60, 8, 8, PAPER_D)
    sx0, sy0 = cx + 14, top + 38                               # the front arm and the gold pen
    ang = math.radians(-62 + P['reach'] * 88)
    hx, hy = sx0 + 10 + P['reach'] * 10, sy0 + 14 - P['reach'] * 4
    d.line([(sx0, sy0), (hx, hy)], fill=COAT, width=8)
    d.line([(sx0 + 2, sy0 - 2), (hx + 1, hy - 3)], fill=COAT_L, width=1)
    ellipse(d, hx - 4, hy - 4, 9, 9, PAPER_D)
    px0, py0 = hx - math.cos(ang) * 20, hy - math.sin(ang) * 20
    px1, py1 = hx + math.cos(ang) * 44, hy + math.sin(ang) * 44
    d.line([(px0, py0), (px1, py1)], fill=GOLD_DD, width=5)
    d.line([(px0, py0), (px1, py1)], fill=GOLD_D, width=3)
    d.line([(px0, py0), (px1, py1)], fill=GOLD, width=1)
    for k in range(3):
        bx, by = px0 + math.cos(ang) * (8 + k * 14), py0 + math.sin(ang) * (8 + k * 14)
        ellipse(d, bx - 3, by - 3, 6, 6, GOLD_L)
    nib = [(px1 + math.cos(ang) * 12, py1 + math.sin(ang) * 12),
           (px1 + math.cos(ang + 1.5) * 4.5, py1 + math.sin(ang + 1.5) * 4.5),
           (px1 + math.cos(ang - 1.5) * 4.5, py1 + math.sin(ang - 1.5) * 4.5)]
    d.polygon(nib, fill=GOLD_L)
    d.line([nib[0], (px1, py1)], fill=GOLD_DD)
    vline(d, int(nib[0][0]), int(nib[0][1]), 3, INK)
    if row == 1 and P['reach'] >= 0.9:
        for k in range(14):
            a = math.radians(-80 + k * 12)
            x, y = cx + 34 + math.cos(a) * 36, top + 52 + math.sin(a) * 36
            ellipse(d, x - 2.5, y - 2.5, 5 if k % 2 else 7, 5 if k % 2 else 7, GOLD if k % 2 else GOLD_L)
    if row == 0:
        for k in range(2):
            a = t * math.tau + k * math.pi
            ellipse(d, cx + math.cos(a) * 36 - 3, top + 66 + math.sin(a) * 10 - 3, 7, 7, PAPER)
    if row == 3 and col >= 1:
        for k in range(col * 3):
            r = rng('defpages2', col, k)
            _page(d, cx - 30 + r.randint(0, 60), top + r.randint(0, 80) - col * 6, 11, 13, r.random() * 3, PAPER)
    img = outline(img, hexc('0b0a12'))
    if P['flash']:
        img = _flash(img, 0.35)
    return _alpha(img, P['alpha'])


# ------------------------------------------------------------------ the void form (red eyes)

def _void_body(P):
    """The silhouette of pure ink (drawn on its own so it gets the white sketch line)."""
    body = new(F, F)
    b = ImageDraw.Draw(body)
    t = P['t']
    cx = 58 + P['lean']
    base = 124 + P['sink']
    top = 8 + P['bob'] + P['sink']
    melt = P['melt']
    hem = []
    for k in range(9):
        sway = math.sin(t * math.tau + k * 0.9) * 3
        hem.append((cx - 34 + k * 7 + sway, base - (k % 2) * 7 + 2))
    b.polygon([(cx - 14, top + 30), (cx - 30, top + 70)] + hem + [(cx + 22, top + 74), (cx + 14, top + 30)], fill=INK_M)
    b.polygon([(cx - 9, top + 66), (cx - 13, base - melt * 30), (cx - 6, base - melt * 30), (cx - 1, top + 80),
               (cx + 3, base - melt * 30), (cx + 10, base - melt * 30), (cx + 8, top + 66)], fill=INK)
    b.polygon([(cx - 17, top + 30), (cx - 12, top + 68), (cx + 11, top + 68), (cx + 17, top + 30), (cx + 8, top + 25),
               (cx - 8, top + 25)], fill=INK)
    ellipse(b, cx - 13, top + 1, 28, 27, INK)
    spikes = ((-14, 6), (-12, -4), (-7, -10), (-1, -13), (5, -11), (10, -6), (14, 0), (16, 8), (-16, 14))
    for k, (dx, dy) in enumerate(spikes):
        sway = math.sin(t * math.tau * 1.5 + k) * 2.5
        b.polygon([(cx + dx * 0.55 - 4, top + 12), (cx + dx + sway, top + dy - 2), (cx + dx * 0.55 + 4, top + 12)], fill=INK)
    b.rectangle([cx - 4, top + 22, cx + 4, top + 28], fill=INK)
    b.line([(cx - 14, top + 32), (cx - 22, top + 58)], fill=INK, width=7)
    for k in range(4):
        b.line([(cx - 22, top + 58), (cx - 26 + k * 2.5, top + 66)], fill=INK, width=2)
    sx0, sy0 = cx + 14, top + 32
    hx, hy = sx0 + 12 + P['reach'] * 14, sy0 + 13 - P['reach'] * 6
    b.line([(sx0, sy0), (hx, hy)], fill=INK, width=7)
    ellipse(b, hx - 4, hy - 4, 9, 9, INK)
    return body, (cx, top, base, hx, hy)


def unmasked_frame(row, col):
    """The void form, 128x128, facing right: pure ink, a white sketch line, red eyes."""
    P = _pose(row, col, 2.5)
    t = P['t']
    img = new(F, F)
    body, (cx, top, base, hx, hy) = _void_body(P)
    smoke = new(F, F)                                          # a smoky aura behind him
    s = ImageDraw.Draw(smoke)
    for k in range(7):
        a = t * math.tau + k
        s.ellipse([cx - 36 + math.cos(a) * 6 + k * 6, top + 10 + k * 14, cx - 6 + k * 6 + math.cos(a) * 6, top + 40 + k * 14],
                  fill=(40, 10, 40, 70))
    img.alpha_composite(smoke.filter(ImageFilter.GaussianBlur(5)))
    pulse = 0.5 + 0.5 * math.sin(t * math.tau * 2)
    if row != 3 or col < 5:
        _glow(img, [(cx, top + 14), (cx + 10, top + 13)], (255, 20, 20, int(90 + 70 * pulse)), 5, 4)
    lined = outline(body, SKETCH)
    lined = outline(lined, hexc('3a3550'))
    img.alpha_composite(lined)
    d = ImageDraw.Draw(img)
    d.line([(cx + 15, top + 32), (cx + 10, top + 66)], fill=INK_L, width=2)
    for k in range(9):
        d.line([(cx - 12 + k * 3, top + 40), (cx - 15 + k * 3, top + 52)], fill=INK_L)
    crack = [(cx - 2, top + 30), (cx + 3, top + 38), (cx - 1, top + 44), (cx + 5, top + 52), (cx + 1, top + 60)]
    d.line(crack, fill=RED_D, width=2)
    d.line(crack, fill=RED, width=1)
    d.line([(cx + 3, top + 38), (cx + 10, top + 41)], fill=RED_D)
    d.line([(cx - 1, top + 44), (cx - 8, top + 48)], fill=RED_D)
    flash = P['flash']
    eye = hexc('ffffff') if flash else RED
    core = hexc('ffffff') if flash else hexc('ffe0d0')
    eyes = ((cx - 3, top + 12), (cx + 7, top + 11))
    if row == 0 and col == 2:                                  # a slow blink: two thin red slits
        for (ex, ey) in eyes:
            d.line([(ex, ey + 2), (ex + 7, ey)], fill=RED_D, width=1)
    else:
        for k, (ex, ey) in enumerate(eyes):                    # big slanted eyes that burn
            d.polygon([(ex - 1, ey + 3), (ex + 8, ey - 1), (ex + 8, ey + 2), (ex + 2, ey + 5)], fill=RED_D)
            d.polygon([(ex, ey + 3), (ex + 7, ey), (ex + 7, ey + 2), (ex + 2, ey + 4)], fill=eye)
            rect(d, ex + 4, ey + 1, 2, 2, core)
    if row != 3:                                               # red ink running from the eyes
        for (tx, ln) in ((cx - 1, 6 + int(pulse * 4)), (cx + 10, 4 + int((1 - pulse) * 4))):
            vline(d, tx, top + 16, ln, RED_D)
            d.point((tx, top + 16 + ln), fill=RED)
    grin = [(cx - 3, top + 20), (cx + 1, top + 23), (cx + 6, top + 22), (cx + 10, top + 21), (cx + 13, top + 18)]
    d.line(grin, fill=RED, width=1)                            # a crooked grin with ink teeth
    for k in range(4):
        vline(d, cx - 1 + k * 3, top + 21 + (k % 2), 2, RED_L)
    ang = math.radians(-55 + P['reach'] * 95)                 # the quill-blade
    px0, py0 = hx - math.cos(ang) * 14, hy - math.sin(ang) * 14
    px1, py1 = hx + math.cos(ang) * 36, hy + math.sin(ang) * 36
    d.line([(px0, py0), (px1, py1)], fill=SKETCH, width=5)
    d.line([(px0, py0), (px1, py1)], fill=INK, width=3)
    for k in range(5):
        bx, by = px0 + math.cos(ang) * (4 + k * 7), py0 + math.sin(ang) * (4 + k * 7)
        d.line([(bx, by), (bx + math.cos(ang + 2.4) * 6, by + math.sin(ang + 2.4) * 6)], fill=INK_L)
    nib = [(px1 + math.cos(ang) * 13, py1 + math.sin(ang) * 13),
           (px1 + math.cos(ang + 1.5) * 4, py1 + math.sin(ang + 1.5) * 4),
           (px1 + math.cos(ang - 1.5) * 4, py1 + math.sin(ang - 1.5) * 4)]
    d.polygon(nib, fill=RED)
    d.line([nib[0], (px1, py1)], fill=RED_L)
    _glow(img, [nib[0]], (255, 40, 40, 90), 5, 3)
    d = ImageDraw.Draw(img)
    if row in (0, 1):                                          # red energy round the open back hand
        r = rng('crackle', row, col)
        x0, y0 = cx - 22, top + 66
        pts = [(x0, y0)]
        for k in range(4):
            pts.append((x0 - 4 + r.randint(-5, 5), y0 + 4 + k * 4 + r.randint(-2, 2)))
        d.line(pts, fill=RED, width=1)
    n = 6 if row != 3 else max(0, 6 - col)                     # burning pages circling him
    for k in range(n):
        a = t * math.tau * (1.0 if row != 1 else 2.2) + k * math.tau / 6
        rx, ry = (40, 12) if row != 1 else (30, 8)
        x, y = cx + math.cos(a) * rx, top + 58 + math.sin(a) * ry
        if math.sin(a) < -0.2:
            continue
        _page(d, x, y, 10, 13, a * 0.5, PAPER if k % 2 else PAPER_L, line_col=RED_D if k % 2 else PAPER_DD, burn=k % 3 == 0)
    if row == 1 and P['reach'] >= 0.9:                         # a red slash arc
        for k in range(16):
            a = math.radians(-90 + k * 11)
            x, y = cx + 38 + math.cos(a) * 38, top + 46 + math.sin(a) * 38
            ellipse(d, x - 2.5, y - 2.5, 5 if k % 3 else 7, 5 if k % 3 else 7, RED if k % 3 else RED_L)
    if row == 3 and col >= 1:                                  # he melts into a pool of ink
        pool_w = 20 + col * 10
        ellipse(d, cx - pool_w / 2, base - 6, pool_w, 8, INK)
        hline(d, int(cx - pool_w / 2 + 3), int(base - 5), int(pool_w - 6), INK_L)
        for k in range(col * 2):
            r = rng('udef2', col, k)
            _page(d, cx - 34 + r.randint(0, 68), top - col * 6 + r.randint(0, 50), 10, 12, r.random() * 3, PAPER, burn=True)
    if flash:
        img = _flash(img, 0.3)
    return _alpha(img, P['alpha'])


def sheet(frame_fn):
    out = new(6 * F, 4 * F)
    for row in range(4):
        for col in range(6):
            out.alpha_composite(frame_fn(row, col), (col * F, row * F))
    return out


def trainer_picture():
    """The hooded Creator standing on the field: his idle frame, trimmed, facing the player (left)."""
    f = creator_frame(0, 0).transpose(Image.FLIP_LEFT_RIGHT)
    box = f.getbbox()
    f = f.crop((box[0], 0, box[2], F))
    out = new(f.width, 160)
    out.alpha_composite(f, (0, 160 - F))
    return out


def portrait(frame_fn, box):
    """64x64 dialogue face: the head and shoulders of the idle frame on dark sketch paper."""
    img = new(64, 64, hexc('1b1a24'))
    d = ImageDraw.Draw(img)
    for x in range(0, 64, 8):
        vline(d, x, 0, 64, hexc('24232f'))
    for y in range(0, 64, 8):
        hline(d, 0, y, 64, hexc('24232f'))
    frame = new(F, F + 16)
    frame.alpha_composite(frame_fn(0, 0), (0, 16))
    head = frame.crop((box[0], box[1] + 16, box[2], box[3] + 16)).resize((64, 64), Image.NEAREST)
    img.alpha_composite(head)
    return img


# ------------------------------------------------------------------ the Margin (the room) and its battle background

def paper_floor(d, w, h, seed):
    rect(d, 0, 0, w, h, PAPER)
    r = rng('paper', seed)
    for _ in range(w * h // 30):
        x, y = r.randint(0, w - 1), r.randint(0, h - 1)
        d.point((x, y), fill=PAPER_D if r.random() < 0.5 else PAPER_L)
    for x in range(0, w, 16):
        vline(d, x, 0, h, mix(PAPER, GRID, 0.45))
    for y in range(0, h, 16):
        hline(d, 0, y, w, mix(PAPER, GRID, 0.45))
    for x in range(0, w, 64):
        vline(d, x, 0, h, mix(PAPER, GRID, 0.75))
    for y in range(0, h, 64):
        hline(d, 0, y, w, mix(PAPER, GRID, 0.75))


def sketch_line(d, pts, col=PENCIL, seed=0, width=1):
    """A pencil line that wobbles a little, as if drawn by hand."""
    r = rng('sk', seed, len(pts))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / 6))
        prev = (x0, y0)
        for k in range(1, n + 1):
            q = (x0 + (x1 - x0) * k / n + r.uniform(-0.7, 0.7), y0 + (y1 - y0) * k / n + r.uniform(-0.7, 0.7))
            d.line([prev, q], fill=col, width=width)
            prev = q


def crumpled(d, x, y, s, seed, floor=PAPER):
    r = rng('crump', seed)
    d.ellipse([x - s, y + s - 3, x + s + 2, y + s + 3], fill=mix(floor, hexc('000000'), 0.22))
    pts = [(x + math.cos(a) * s * (0.75 + r.random() * 0.4), y + math.sin(a) * s * (0.75 + r.random() * 0.4))
           for a in [k * math.tau / 11 for k in range(11)]]
    d.polygon(pts, fill=PAPER_L)
    d.polygon(pts[5:9] + [(x, y)], fill=PAPER)
    for k in range(4):
        d.line([pts[k * 2 + 1], (x + r.uniform(-2, 2), y + r.uniform(-2, 2))], fill=PAPER_D)
    d.line([pts[1], pts[2], pts[3]], fill=PAPER_D)
    d.line([pts[6], pts[7], pts[8]], fill=PAPER_DD)


def ink_splat(d, x, y, s, seed, col=INK):
    r = rng('splat', seed)
    ellipse(d, x - s, y - s * 0.7, s * 2, s * 1.4, col)
    for k in range(7):
        a = r.random() * math.tau
        dist = s * (1.1 + r.random() * 1.2)
        rr = 1 + r.random() * s * 0.35
        ellipse(d, x + math.cos(a) * dist - rr, y + math.sin(a) * dist * 0.7 - rr, rr * 2, rr * 2, col)


def margin_ground():
    W, H = 640, 448
    img = new(W, H)
    d = ImageDraw.Draw(img)
    paper_floor(d, W, H, 1)
    # stains and wear: coffee rings, eraser smudges, ruler lines, notes in the margin
    for (x, y, rr) in ((560, 300, 18), (150, 380, 14), (430, 210, 12)):
        d.ellipse([x - rr, y - rr * 0.8, x + rr, y + rr * 0.8], outline=mix(PAPER, hexc('8a5a2a'), 0.35), width=2)
        d.ellipse([x - rr + 3, y - rr * 0.8 + 2, x + rr - 3, y + rr * 0.8 - 2], outline=mix(PAPER, hexc('8a5a2a'), 0.15))
    for (x, y, w, h) in ((90, 330, 60, 18), (380, 330, 70, 20), (250, 250, 40, 14)):
        smudge = new(W, H)
        ImageDraw.Draw(smudge).ellipse([x, y, x + w, y + h], fill=(150, 140, 160, 40))
        img.alpha_composite(smudge.filter(ImageFilter.GaussianBlur(4)))
    d = ImageDraw.Draw(img)
    d.line([(70, 200), (210, 186)], fill=mix(PENCIL, PAPER, 0.55))
    d.line([(420, 380), (590, 392)], fill=mix(PENCIL, PAPER, 0.55))
    for k in range(9):
        d.line([(70 + k * 17, 196 - k * 1.7), (70 + k * 17, 200 - k * 1.7)], fill=mix(PENCIL, PAPER, 0.5))
    for (x, y, txt) in ((60, 120, 'TODO'), (470, 160, 'CH 4?'), (520, 360, 'MORE HEROES'), (70, 260, 'V2')):
        draw_text(img, x, y, txt, mix(PENCIL, PAPER, 0.35), gap=1)
    d = ImageDraw.Draw(img)
    ink_splat(d, 230, 300, 10, 1)
    ink_splat(d, 470, 250, 6, 2)
    for k in range(6):
        ellipse(d, 240 + k * 12, 286 - k * 22, 3, 3, INK)
    # pencil drafts of places you've been, half-drawn on the floor
    pc = mix(PENCIL, PAPER, 0.15)
    sketch_line(d, [(84, 300), (84, 250), (120, 222), (156, 250), (156, 300), (84, 300)], pc, 1)
    sketch_line(d, [(110, 300), (110, 276), (130, 276), (130, 300)], pc, 2)
    sketch_line(d, [(92, 262), (104, 262), (104, 274), (92, 274), (92, 262)], pc, 3)
    sketch_line(d, [(136, 262), (148, 262), (148, 274), (136, 274), (136, 262)], pc, 4)
    for k in range(5):
        y = 290 - k * 24
        wdt = 52 - k * 8
        sketch_line(d, [(520 - wdt, y), (520 + wdt, y), (520 + wdt - 6, y - 14), (520 - wdt + 6, y - 14), (520 - wdt, y)], pc, 10 + k)
        sketch_line(d, [(520 - wdt - 4, y), (520 - wdt - 10, y + 3)], pc, 40 + k)
        sketch_line(d, [(520 + wdt + 4, y), (520 + wdt + 10, y + 3)], pc, 50 + k)
    sketch_line(d, [(470, 372), (470, 330), (490, 316), (510, 330), (510, 372)], mix(PENCIL, PAPER, 0.4), 30)
    d.ellipse([480, 336, 500, 356], outline=mix(PENCIL, PAPER, 0.4))
    d.line([(490, 346), (490, 339)], fill=mix(PENCIL, PAPER, 0.4))
    d.line([(490, 346), (496, 348)], fill=mix(PENCIL, PAPER, 0.4))
    sketch_line(d, [(200, 150), (330, 120)], mix(PENCIL, PAPER, 0.5), 60)
    for x in (230, 300):
        sketch_line(d, [(x, 146 - (x - 200) * 0.23), (x, 176)], mix(PENCIL, PAPER, 0.5), x)
    for k in range(70):
        r3 = rng('crumb', k)
        x, y = r3.randint(48, W - 48), r3.randint(140, H - 48)
        if k % 4 == 0:
            d.polygon([(x, y), (x + 4, y - 1), (x + 3, y + 2)], fill=hexc('c9a46a'))
            d.point((x + 3, y), fill=hexc('2a2a2a'))
        else:
            rect(d, x, y, 2, 1, hexc('e7a9a9'))
    for k, (x, y) in enumerate(((70, 150), (200, 380), (420, 120), (580, 200), (360, 400), (250, 160), (600, 380),
                                 (110, 400), (540, 140))):
        crumpled(d, x, y, 7 + k % 3, k)
    # the bin by the desk, overflowing
    bx, by = 452, 70
    d.polygon([(bx, by), (bx + 26, by), (bx + 23, by + 30), (bx + 3, by + 30)], fill=hexc('4a4a58'))
    for k in range(5):
        vline(d, bx + 5 + k * 4, by + 3, 25, hexc('3a3a46'))
    for k, (ox, oy) in enumerate(((5, -3), (14, -6), (21, -2), (9, -9))):
        crumpled(d, bx + ox, by + oy, 5, 50 + k)
    crumpled(d, bx + 36, by + 26, 5, 60)
    # the desk (cells x 7..12, y 1..3)
    dx, dy, dw, dh = 224, 40, 192, 76
    rect(d, dx + 6, dy + dh, dw - 12, 10, mix(PAPER, hexc('000000'), 0.28))
    rect(d, dx, dy + 20, dw, dh - 20, hexc('6e4a2e'))
    rect(d, dx, dy + 20, dw, 8, hexc('8f6640'))
    for k in range(6):
        hline(d, dx + 2, dy + 22 + k, dw - 4, mix(hexc('8f6640'), hexc('a87a4e'), (k % 3) / 4))
    hline(d, dx, dy + 27, dw, hexc('4e321e'))
    for x in (dx + 14, dx + 146):
        for yy in (dy + 34, dy + 52):
            rect(d, x, yy, 34, 14, hexc('5e3e24'))
            rect(d, x + 1, yy + 1, 32, 12, hexc('7a5432'))
            rect(d, x + 13, yy + 6, 8, 2, GOLD_D)
    for k in range(12):
        r = rng('grain', k)
        hline(d, dx + 52 + r.randint(0, 80), dy + 30 + r.randint(0, 40), r.randint(6, 18), hexc('5e3e24'))
    for x in (dx + 6, dx + dw - 14):
        rect(d, x, dy + dh - 6, 8, 12, hexc('4e321e'))
    mx, my = dx + 66, dy - 8                                  # the main monitor: the title screen
    rect(d, mx - 1, my - 1, 60, 40, hexc('0f0e16'))
    rect(d, mx, my, 58, 38, hexc('1d1c26'))
    for k in range(30):
        hline(d, mx + 3, my + 3 + k, 52, mix(hexc('2c5a9c'), hexc('7ab0ee'), k / 30))
    rect(d, mx + 3, my + 24, 52, 9, hexc('4e9a46'))
    for k in range(5):
        rect(d, mx + 6 + k * 10, my + 22, 4, 3, hexc('2f6a3c'))
    draw_text(img, mx + 6, my + 8, 'HUMANMON', GOLD, gap=0)
    d = ImageDraw.Draw(img)
    rect(d, mx + 25, my + 38, 8, 6, hexc('1d1c26'))
    rect(d, mx + 16, my + 44, 26, 3, hexc('1d1c26'))
    sx2, sy2 = dx + 128, dy - 2                               # a second monitor with code
    rect(d, sx2, sy2, 30, 24, hexc('1d1c26'))
    rect(d, sx2 + 2, sy2 + 2, 26, 18, hexc('17202a'))
    for k in range(7):
        r = rng('code', k)
        hline(d, sx2 + 4 + r.randint(0, 3), sy2 + 4 + k * 2, r.randint(6, 18), [hexc('8fd18f'), hexc('e8c86a'), hexc('9fc8f0')][k % 3])
    rect(d, sx2 + 12, sy2 + 24, 6, 4, hexc('1d1c26'))
    d.line([(dx + 20, dy + 22), (dx + 26, dy - 6), (dx + 42, dy - 12)], fill=hexc('3a3a44'), width=3)   # the lamp
    ellipse(d, dx + 24, dy - 8, 5, 5, hexc('5a5a66'))
    d.polygon([(dx + 38, dy - 18), (dx + 56, dy - 8), (dx + 42, dy)], fill=GOLD_D)
    d.polygon([(dx + 42, dy - 13), (dx + 54, dy - 8), (dx + 44, dy - 3)], fill=GOLD)
    ellipse(d, dx + 44, dy - 6, 6, 5, hexc('fff4c8'))
    ellipse(d, dx + 14, dy + 20, 14, 5, hexc('3a3a44'))
    rect(d, dx + 166, dy + 6, 12, 14, hexc('e8e4dc'))         # the mug
    rect(d, dx + 178, dy + 10, 3, 6, hexc('e8e4dc'))
    rect(d, dx + 168, dy + 8, 8, 3, hexc('6a3a20'))
    rect(d, dx + 166, dy + 14, 12, 2, RED_D)
    rect(d, dx + 60, dy + 30, 36, 22, hexc('2a2a34'))         # the drawing tablet and stylus
    rect(d, dx + 62, dy + 32, 32, 18, hexc('3a3a48'))
    d.line([(dx + 66, dy + 46), (dx + 74, dy + 36), (dx + 84, dy + 44)], fill=GOLD_D)
    d.line([(dx + 96, dy + 24), (dx + 112, dy + 46)], fill=hexc('202028'), width=2)
    for k, col in enumerate((hexc('f7e36a'), hexc('f6a8c8'), hexc('9fe0a4'), hexc('a8d0f8'))):
        rect(d, mx + 60 + (k % 2) * 3, my + 4 + k * 8, 9, 8, col)
        hline(d, mx + 61 + (k % 2) * 3, my + 7 + k * 8, 6, mix(col, hexc('000000'), 0.4))
    for k in range(7):
        _page(d, dx + 150 + (k % 2), dy + 34 - k * 2, 20, 13, 0.05 * (k - 3))
    ellipse(d, dx + 108, dy + 12, 10, 9, INK)                 # the inkwell
    rect(d, dx + 110, dy + 10, 6, 3, INK_L)
    rect(d, dx + 128, dy + 30, 9, 12, hexc('5a7aa8'))         # the pencil cup
    for k, c in enumerate((GOLD, RED, PENCIL, hexc('4a9a5a'))):
        d.line([(dx + 129 + k * 2, dy + 30), (dx + 128 + k * 3, dy + 20 - k)], fill=c, width=1)
    # a cork board left of the desk: pinned sketches of plain stick heroes, red string between two
    cbx, cby = 112, 34
    rect(d, cbx, cby, 92, 54, hexc('7a5a36'))
    rect(d, cbx + 3, cby + 3, 86, 48, hexc('c89a62'))
    for k in range(60):
        r = rng('cork', k)
        d.point((cbx + 3 + r.randint(0, 85), cby + 3 + r.randint(0, 47)), fill=hexc('a87a48'))
    for k in range(4):
        x = cbx + 7 + k * 21
        y = cby + 8 + (k % 2) * 6
        rect(d, x, y, 17, 22, PAPER_L)
        sketch_line(d, [(x + 8, y + 5), (x + 8, y + 15)], PENCIL, 70 + k)
        d.ellipse([x + 6, y + 2, x + 10, y + 6], outline=PENCIL)
        sketch_line(d, [(x + 4, y + 9), (x + 12, y + 9)], PENCIL, 80 + k)
        sketch_line(d, [(x + 8, y + 15), (x + 5, y + 20)], PENCIL, 90 + k)
        sketch_line(d, [(x + 8, y + 15), (x + 11, y + 20)], PENCIL, 100 + k)
        ellipse(d, x + 7, y - 1, 3, 3, RED if k % 2 else GOLD)
    d.line([(cbx + 15, cby + 14), (cbx + 57, cby + 20)], fill=RED_D)
    shx, shy = 430, 112                                       # a shelf of sketchbooks
    rect(d, shx, shy, 70, 6, hexc('6e4a2e'))
    for k in range(9):
        c = [hexc('8a3a3a'), hexc('3a5a8a'), hexc('5a8a4a'), hexc('8a7a3a'), hexc('4a3a6a')][k % 5]
        h = 18 + (k * 7) % 6
        rect(d, shx + 3 + k * 7, shy - h, 6, h, c)
        hline(d, shx + 3 + k * 7, shy - h + 3, 6, mix(c, GOLD, 0.5))
    rect(d, dx + 86, dy + dh + 8, 26, 18, hexc('3e3a52'))     # the chair, pushed back
    rect(d, dx + 88, dy + dh + 10, 22, 6, hexc('4e4a66'))
    rect(d, dx + 90, dy + dh + 26, 3, 8, hexc('22202e'))
    rect(d, dx + 105, dy + dh + 26, 3, 8, hexc('22202e'))
    sketch_line(d, [(dx + dw - 20, dy + dh), (dx + dw + 4, dy + dh + 30), (dx + dw + 40, dy + dh + 36)], hexc('2a2a34'), 200, 2)
    # the edge of the page: torn, with a soft shadow, and past it the dark nothing outside the story
    edge = new(W, H)
    e = ImageDraw.Draw(edge)
    rect(e, 0, 0, W, H, COAT_DD)
    r = rng('edge')
    inner = [(x, 30 + r.randint(-4, 4)) for x in range(0, W + 1, 12)]
    inner += [(W - 30 + r.randint(-4, 4), y) for y in range(40, H - 30, 12)]
    inner += [(x, H - 30 + r.randint(-4, 4)) for x in range(W, -1, -12)]
    inner += [(30 + r.randint(-4, 4), y) for y in range(H - 40, 30, -12)]
    e.polygon(inner, fill=(0, 0, 0, 0))
    shadow = new(W, H)
    ImageDraw.Draw(shadow).polygon(inner, outline=(0, 0, 0, 160), width=7)
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(5)))
    img.alpha_composite(edge)
    d = ImageDraw.Draw(img)
    d.line(inner + [inner[0]], fill=PAPER_D, width=1)
    for x in range(0, W, 32):
        for y in list(range(0, 26, 8)) + list(range(H - 24, H, 8)):
            d.point((x, y), fill=hexc('2a2a38'))
    for k in range(110):
        r2 = rng('strokes', k)
        side = k % 4
        if side == 0:
            x, y = r2.randint(20, W - 20), 30
            sketch_line(d, [(x, y), (x + r2.randint(-10, 10), y - r2.randint(6, 26))], PAPER_D if k % 5 else RED_D, k)
        elif side == 1:
            x, y = r2.randint(20, W - 20), H - 30
            sketch_line(d, [(x, y), (x + r2.randint(-10, 10), y + r2.randint(6, 26))], PAPER_D, k)
        elif side == 2:
            x, y = 30, r2.randint(30, H - 30)
            sketch_line(d, [(x, y), (x - r2.randint(6, 26), y + r2.randint(-10, 10))], PAPER_D, k)
        else:
            x, y = W - 30, r2.randint(30, H - 30)
            sketch_line(d, [(x, y), (x + r2.randint(6, 26), y + r2.randint(-10, 10))], PAPER_D if k % 5 else RED_D, k)
    for (tx, ty) in ((44, 200), (40, 330), (598, 250)):       # half-drawn trees off the page
        sketch_line(d, [(tx, ty), (tx, ty - 22)], mix(PENCIL, PAPER, 0.3), tx)
        d.ellipse([tx - 9, ty - 40, tx + 9, ty - 18], outline=mix(PENCIL, PAPER, 0.3))
    sx, sy = 288, 400                                         # the way back: a glowing game screen
    rect(d, sx - 5, sy - 5, 74, 46, hexc('0f0e16'))
    rect(d, sx - 4, sy - 4, 72, 44, hexc('1d1c26'))
    rect(d, sx, sy, 64, 36, hexc('9bd0ff'))
    rect(d, sx, sy + 24, 64, 12, hexc('cfe9ff'))
    for k in range(4):
        hline(d, sx, sy + 2 + k * 6, 64, mix(hexc('9bd0ff'), hexc('ffffff'), 0.25))
    draw_text(img, sx + 6, sy + 10, 'HOME', hexc('1d3a66'), gap=1)
    return img


def margin_above():
    """Drawn over the player: the lamp's warm pool of light, and the page darkening toward the void."""
    W, H = 640, 448
    img = new(W, H)
    glow = new(W, H)
    g = ImageDraw.Draw(glow)
    for k in range(12):
        rr = 170 - k * 12
        g.ellipse([290 - rr, 100 - rr * 0.6, 290 + rr, 100 + rr * 0.6], fill=(255, 214, 120, 5 + k * 2))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(8)))
    vig = new(W, H)
    v = ImageDraw.Draw(vig)
    for k in range(10):
        inset = 30 + k * 9
        v.rectangle([inset, inset, W - inset, H - inset], outline=(10, 8, 20, 26 - k * 2), width=9)
    img.alpha_composite(vig.filter(ImageFilter.GaussianBlur(6)))
    return img


def margin_battle_bg():
    W, H = 640, 360
    img = new(W, H)
    d = ImageDraw.Draw(img)
    for y in range(H):
        hline(d, 0, y, W, mix(hexc('07060c'), hexc('241c30'), y / H))
    haze = new(W, H)                                          # a red haze low on the horizon
    ImageDraw.Draw(haze).ellipse([60, 180, 580, 300], fill=(120, 10, 30, 70))
    img.alpha_composite(haze.filter(ImageFilter.GaussianBlur(30)))
    d = ImageDraw.Draw(img)
    for k in range(30):                                        # far pages in layers, a few burning
        r = rng('bgpage', k)
        x, y = r.randint(0, W), r.randint(0, 220)
        if 230 < x < 410 and 40 < y < 200:
            continue
        s = r.uniform(0.35, 1.05)
        col = mix(PAPER, hexc('241c30'), 0.88 - s * 0.4)
        _page(d, x, y, 18 * s, 24 * s, r.uniform(-0.8, 0.8), col, lines=s > 0.9, line_col=mix(col, hexc('000000'), 0.25),
              burn=k % 7 == 0)
    ring = [(320 + math.cos(k * math.tau / 6 - math.pi / 2) * 78, 118 + math.sin(k * math.tau / 6 - math.pi / 2) * 78) for k in range(6)]
    for (x, y) in ring:                                        # the gauntlet's six circles, scored through in red
        d.ellipse([x - 13, y - 13, x + 13, y + 13], outline=mix(hexc('3a3650'), GOLD_D, 0.4))
    d.ellipse([286, 84, 354, 152], outline=mix(hexc('3a3650'), GOLD_D, 0.3))
    for k in range(3):
        d.line([(236 + k * 6, 60 + k * 3), (410 + k * 6, 178 + k * 3)], fill=mix(RED_DD, RED_D, k / 2), width=2)
    cone = new(W, H)                                           # the desk lamp's cone of light from far above
    ImageDraw.Draw(cone).polygon([(300, 0), (340, 0), (560, 330), (80, 330)], fill=(255, 210, 120, 22))
    img.alpha_composite(cone.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(img)
    floor = mix(PAPER, hexc('241c30'), 0.62)
    d.polygon([(0, 252), (W, 238), (W, H), (0, H)], fill=floor)
    for x in range(-240, W + 240, 48):
        d.line([(320 + (x - 320) * 0.4, 245), (x, H)], fill=mix(floor, GRID, 0.35))
    for k in range(7):
        y = 250 + k * k * 2.6
        d.line([(0, y + 6), (W, y - 6)], fill=mix(floor, GRID, 0.35))
    d.line([(0, 252), (W, 238)], fill=PAPER_D, width=2)
    for k in range(40):                                        # the page's torn far edge
        r = rng('farrip', k)
        x = k * 16
        d.polygon([(x, 252 - x * 14 / W), (x + 8, 248 - x * 14 / W - r.randint(0, 5)), (x + 16, 252 - (x + 16) * 14 / W)], fill=floor)
    glow = new(W, H)
    g = ImageDraw.Draw(glow)
    for k in range(12):
        rr = 300 - k * 22
        g.ellipse([320 - rr, 300 - rr * 0.32, 320 + rr, 300 + rr * 0.32], fill=(255, 214, 120, 8 + k * 2))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(8)))
    d = ImageDraw.Draw(img)
    for k in range(6):                                         # ink pooling on the floor
        r = rng('pool', k)
        ink_splat(d, [30, 600, 250, 400, 560, 90][k], 300 + r.randint(0, 50), 3 + r.randint(0, 4), 300 + k, hexc('0a0910'))
    for (x, y, rx, col) in ((150, 318, 100, PENCIL), (470, 262, 80, RED_D)):
        d.ellipse([x - rx, y - rx * 0.22, x + rx, y + rx * 0.22], outline=col)
        d.ellipse([x - rx + 3, y - rx * 0.22 + 2, x + rx - 2, y + rx * 0.22 - 1], outline=mix(col, PAPER, 0.4))
    for k, (x, y) in enumerate(((40, 300), (600, 280), (330, 340), (250, 262), (560, 340), (110, 350))):
        crumpled(d, x, y, 6 + k % 3, 100 + k, floor)
    return img


def margin_motes():
    """4 frames of 48x64: little scraps of paper and specks of ink drifting down through the lamp light."""
    out = new(48 * 4, 64)
    d = ImageDraw.Draw(out)
    bits = [(10, 6, 'p'), (30, 20, 'i'), (20, 34, 'p'), (38, 44, 'r'), (6, 50, 'i')]
    for f in range(4):
        for k, (x, y, kind) in enumerate(bits):
            yy = (y + f * 4) % 60 + 2
            xx = x + round(math.sin((f + k) * math.pi / 2) * 2)
            if kind == 'p':
                _page(d, f * 48 + xx, yy, 5, 6, (f + k) * 0.6, PAPER_L, lines=False)
            else:
                rect(d, f * 48 + xx, yy, 2, 2, INK if kind == 'i' else RED)
    return out


def main():
    out = {
        'assets/overworld/creator/margin_motes.png': margin_motes(),
        'assets/battle/sheets/the_creator.png': sheet(creator_frame),
        'assets/battle/sheets/creator_unmasked.png': sheet(unmasked_frame),
        'assets/battle/trainers/the_creator.png': trainer_picture(),
        'assets/portraits/margin_creator.png': portrait(creator_frame, (40, 4, 88, 52)),
        'assets/portraits/margin_creator_unmasked.png': portrait(unmasked_frame, (36, -4, 84, 44)),
        'assets/battle/backgrounds/the_margin_background.png': margin_battle_bg(),
        'assets/overworld/creator/the_margin_ground.png': margin_ground(),
        'assets/overworld/creator/the_margin_above.png': margin_above(),
    }
    for rel, im in out.items():
        path = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        im.save(path)
        print('wrote', rel, im.size)
    a = out['assets/battle/sheets/the_creator.png']
    b = out['assets/battle/sheets/creator_unmasked.png']
    big = new(a.width, a.height * 2, hexc('8a8aa0'))
    big.alpha_composite(a, (0, 0))
    big.alpha_composite(b, (0, a.height))
    os.makedirs(os.path.join(ROOT, 'tools/preview'), exist_ok=True)
    big.save(os.path.join(ROOT, 'tools/preview/creator_boss_big.png'))


if __name__ == '__main__':
    main()
