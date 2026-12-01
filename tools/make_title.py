"""Draws the title screen background (original art, made by code).

    python tools/make_title.py      -> assets/ui/title_bg.png (640x360) and tools/preview/title.png

A night sky over Hopewell: the shooting star from the opening splits into six Stone-coloured lights,
the town's rooftops glow below, and the HUMANMON logo sits on top in gold.
The menu buttons are drawn by the game on top of the middle of this picture.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
from pixelart import hexc, shade, mix, new, outline, rect, ellipse, rng, draw_text, text_width  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 640, 360
STONES = ['e6c229', 'e8862a', '8e4fc9', '3c78d8', '3fae5a', 'd23c3c']   # Mind Soul Power Space Time Reality
INK = hexc('1a1424')


def sky():
    img = new(W, H)
    px = img.load()
    top, mid, low = hexc('0c1030'), hexc('2a2160'), hexc('a2507a')
    glow = hexc('f0a070')
    for y in range(H):
        t = y / H
        if t < 0.55:
            c = mix(top, mid, t / 0.55)
        elif t < 0.82:
            c = mix(mid, low, (t - 0.55) / 0.27)
        else:
            c = mix(low, glow, (t - 0.82) / 0.18)
        # FireRed-style colour bands: snap to steps of 6 px
        for x in range(W):
            px[x, y] = c
    # banding (pixel-art look)
    img = img.quantize(colors=24).convert('RGBA')
    d = ImageDraw.Draw(img)
    r = rng('title-stars')
    for _ in range(140):
        x, y = r.randrange(W), r.randrange(int(H * 0.62))
        b = r.choice([180, 210, 255])
        d.point((x, y), fill=(b, b, min(255, b + 20), 255))
    for _ in range(14):    # a few bigger twinkles
        x, y = r.randrange(W), r.randrange(int(H * 0.5))
        c = (255, 250, 220, 255)
        d.point((x, y), fill=c)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            d.point((x + dx, y + dy), fill=(200, 200, 255, 200))
    # the moon
    ellipse(d, 22, 18, 36, 36, hexc('f8f0d0'))
    ellipse(d, 33, 14, 36, 36, mix(top, mid, 0.06))
    return img


def glow_layer(points, radius, alpha):
    g = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    for (x, y, c) in points:
        gd.ellipse([x - radius, y - radius, x + radius, y + radius], fill=c[:3] + (alpha,))
    return g.filter(ImageFilter.GaussianBlur(radius * 0.6))


def lights(img):
    """The shooting star streak and its six coloured lights falling on both sides of the menu."""
    d = ImageDraw.Draw(img)
    # streak from top right to the split point
    sx, sy = 604, 6
    ex, ey = 470, 96
    for i in range(40):
        t = i / 40
        x = sx + (ex - sx) * t
        y = sy + (ey - sy) * t
        w = 1 + int(t * 3)
        a = int(60 + 195 * t)
        d.ellipse([x - w, y - w, x + w, y + w], fill=(255, 248, 220, a))
    spots = [(78, 130), (118, 200), (60, 262), (562, 150), (520, 220), (590, 268)]
    pts = []
    for (x, y), c in zip(spots, STONES):
        col = hexc(c)
        pts.append((x, y, col))
        # a fading trail back toward the split point
        for k in range(18):
            t = k / 18
            tx = x + (ex - x) * t * 0.35
            ty = y + (ey - y) * t * 0.35
            a = int(200 * (1 - t))
            r = 3 - int(t * 2)
            d.ellipse([tx - r, ty - r, tx + r, ty + r], fill=col[:3] + (a,))
    img.alpha_composite(glow_layer(pts, 18, 120))
    d = ImageDraw.Draw(img)
    for (x, y, col) in pts:
        ellipse(d, x - 6, y - 6, 13, 13, shade(col, 0.7))
        ellipse(d, x - 5, y - 5, 11, 11, col)
        ellipse(d, x - 3, y - 4, 5, 4, shade(col, 1.5))
        d.point((x, y - 9), fill=(255, 255, 255, 220))
        d.point((x + 9, y), fill=(255, 255, 255, 160))
    img.alpha_composite(glow_layer([(ex, ey, (255, 250, 230))], 10, 200))


def skyline(img):
    """Hopewell's rooftops along the bottom, dark against the dawn, with warm windows."""
    d = ImageDraw.Draw(img)
    far = hexc('3a2a56')
    near = hexc('1e1630')
    win = hexc('ffd27a')
    # rolling hills far away
    for x in range(W):
        y = int(300 + 10 * math.sin(x / 70) + 6 * math.sin(x / 23 + 1))
        d.line([(x, y), (x, H)], fill=far)
    r = rng('skyline')
    x = 0
    shapes = []
    while x < W:
        kind = r.choice(['house', 'house', 'tall', 'tree', 'tree'])
        if kind == 'house':
            w, h = r.randrange(34, 50), r.randrange(26, 36)
        elif kind == 'tall':
            w, h = r.randrange(40, 56), r.randrange(40, 56)
        else:
            w, h = r.randrange(18, 26), r.randrange(30, 44)
        shapes.append((kind, x, w, h))
        x += w + r.randrange(-4, 6)
    # two landmarks: the lab dish and the school clock tower
    shapes.append(('dish', 452, 60, 46))
    shapes.append(('tower', 150, 30, 78))
    base = H - 18
    for kind, x, w, h in shapes:
        top = base - h
        if kind == 'tree':
            ellipse(d, x, top, w, h, near)
            continue
        if kind == 'tower':
            rect(d, x, top, w, h + 18, near)
            d.polygon([(x - 4, top), (x + w // 2, top - 22), (x + w + 4, top)], fill=near)
            ellipse(d, x + 7, top + 8, 16, 16, hexc('f4e6b0'))
            d.line([(x + 15, top + 16), (x + 15, top + 11)], fill=near)
            d.line([(x + 15, top + 16), (x + 19, top + 16)], fill=near)
            continue
        rect(d, x, top, w, h + 18, near)
        if kind == 'dish':
            ellipse(d, x + 34, top - 22, 22, 14, near)
            d.line([(x + 44, top - 10), (x + 44, top)], fill=near, width=3)
            for wx in range(x + 6, x + w - 8, 12):
                rect(d, wx, top + 12, 7, 8, win)
            continue
        if kind == 'house':
            d.polygon([(x - 3, top), (x + w // 2, top - 16), (x + w + 3, top)], fill=near)
        for wx in range(x + 6, x + w - 8, 13):
            for wy in range(top + 8, base - 4, 14):
                if r.random() < 0.55:
                    rect(d, wx, wy, 6, 7, win if r.random() < 0.8 else hexc('ffeeb8'))
    rect(d, 0, base, W, H - base, near)
    # warm haze from the windows
    haze = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(haze).rectangle([0, base - 40, W, H], fill=(255, 170, 90, 22))
    img.alpha_composite(haze.filter(ImageFilter.GaussianBlur(12)))


def big_text(s, scale):
    w = text_width(s)
    small = new(w, 7)
    draw_text(small, 0, 0, s, (255, 255, 255, 255))
    return small.resize((w * scale, 7 * scale), Image.NEAREST)


def logo(img):
    scale = 7
    mask = big_text('HUMANMON', scale)
    w, h = mask.size
    a = mask.getchannel('A')
    # gold gradient fill with a bright band
    fill = new(w, h)
    fp = fill.load()
    for y in range(h):
        t = y / h
        c = mix(hexc('fff2a0'), hexc('f0b830'), min(1, t * 1.6)) if t < 0.62 else mix(hexc('e89a20'), hexc('b8641a'), (t - 0.62) / 0.38)
        for x in range(w):
            fp[x, y] = c
    for x in range(w):            # a shine line
        for y in (scale, scale + 1):
            fp[x, y] = hexc('fffbe0')
    fill.putalpha(a)
    pad = 8
    canvas = new(w + pad * 2, h + pad * 2)
    canvas.alpha_composite(fill, (pad, pad))
    canvas = outline(canvas, hexc('6a3410'))
    canvas = outline(canvas, INK)
    canvas = outline(canvas, INK)
    # drop shadow
    shadow = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    shadow.putalpha(canvas.getchannel('A').point(lambda v: 140 if v else 0))
    x = (W - canvas.width) // 2
    y = 14
    img.alpha_composite(shadow, (x + 4, y + 5))
    img.alpha_composite(canvas, (x, y))
    # a small ribbon under the logo
    sub = 'A HERO IN EVERY STONE'
    tw = text_width(sub) * 2
    ry = y + canvas.height + 2
    d = ImageDraw.Draw(img)
    rect(d, (W - tw) // 2 - 12, ry, tw + 24, 20, hexc('2a1c48'))
    rect(d, (W - tw) // 2 - 12, ry, tw + 24, 2, hexc('f0c040'))
    rect(d, (W - tw) // 2 - 12, ry + 18, tw + 24, 2, hexc('f0c040'))
    for i, c in enumerate(STONES):     # six little gems on the ribbon ends
        gx = (W - tw) // 2 - 10 + (i % 3) * 3 if i < 3 else (W + tw) // 2 + 4 + (i % 3) * 3
        rect(d, gx - (0 if i < 3 else 0), ry + 7 + (i % 3) * 0, 2, 6, hexc(c))
    t = big_text(sub, 2)
    tinted = Image.new('RGBA', t.size, hexc('fff0c0'))
    tinted.putalpha(t.getchannel('A'))
    img.alpha_composite(tinted, ((W - tw) // 2, ry + 3))


def main():
    img = sky()
    lights(img)
    skyline(img)
    logo(img)
    out = os.path.join(ROOT, 'assets', 'ui')
    os.makedirs(out, exist_ok=True)
    img.save(os.path.join(out, 'title_bg.png'), optimize=True)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    img.save(os.path.join(ROOT, 'tools', 'preview', 'title.png'))
    print('title background written')


if __name__ == '__main__':
    main()
