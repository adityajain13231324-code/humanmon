"""The Lantern Warden (Chapter 4 boss) and its battle background, drawn in code.

The Lantern Warden is ink that copied Lanternwick's lamplighter: a tall hooded figure of ink with a face of cracked
mirror glass, a long crooked lamp-pole in one hand and, hanging from it, a big iron lantern burning the Soul Stone's
orange light. Grey ghosts of stolen lights circle it. When it is hurt its glass face flashes white; when it falls the
glass shatters and the stolen lights fly free.

    python tools/make_lantern_warden.py

Writes:
  assets/battle/sheets/lantern_warden.png            384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt,
                                                     defeat), facing right, like every other battle sheet
  assets/battle/backgrounds/warden_pool_background.png 640x360: the still black pool under the silver trees
  tools/preview/lantern_warden_big.png               the sheet at 4x, for checking by eye
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64
INK, INK_L, INK_D = hexc('241f3e'), hexc('443a6e'), hexc('120f22')
SOUL, SOUL_L, SOUL_D = hexc('f08a2a'), hexc('ffd49a'), hexc('a04e10')
IRON, IRON_L = hexc('3a3a44'), hexc('6a6a78')
GLASS, GLASS_L = hexc('a6bccc'), hexc('f6fcff')
GHOST = hexc('8a8f9e')


def frame(row, col):
    """One 64x64 frame. row: 0 idle, 1 attack, 2 hurt, 3 defeat. col: 0..5."""
    img = new(F, F)
    d = ImageDraw.Draw(img)
    t = col / 6.0
    bob = int(round(math.sin(t * math.tau) * 2))
    lean, swing, reach, alpha, sink, crack = 0, math.sin(t * math.tau) * 0.4, 0.0, 255, 0, 0
    if row == 1:
        lean = [0, -3, -5, 5, 7, 2][col]
        reach = [0.0, -0.2, -0.4, 1.0, 0.9, 0.3][col]
    elif row == 2:
        lean = [-4, -6, -5, -3, -1, 0][col]
        swing = [1.0, -0.8, 0.6, -0.3, 0.2, 0.0][col]
    elif row == 3:
        sink = [0, 3, 8, 15, 22, 30][col]
        alpha = [255, 240, 205, 160, 100, 45][col]
        crack = col
        swing = 0.0
    cx, base = 26 + lean, 60 + sink
    top = 4 + bob + sink
    # grey ghosts of stolen lights circling (they fly off when it falls)
    for k in range(3):
        a = t * math.tau + k * math.tau / 3
        r = 22 + (col * 4 if row == 3 else 0)
        gx, gy = cx + math.cos(a) * r, top + 30 + math.sin(a) * 8 - (col * 3 if row == 3 else 0)
        ellipse(d, int(gx) - 2, int(gy) - 2, 5, 5, GHOST if row != 3 else SOUL_L)
    # the robe: a tall ink cloak, ragged at the hem
    body = [(cx - 8, top + 18), (cx - 13, top + 34), (cx - 15, base - 4), (cx - 17, base), (cx - 10, base - 3),
            (cx - 4, base), (cx + 2, base - 3), (cx + 8, base), (cx + 14, base - 2), (cx + 12, top + 34),
            (cx + 9, top + 18)]
    d.polygon(body, fill=INK)
    vline(d, cx + 8, top + 22, base - top - 26, INK_L)
    vline(d, cx - 6, top + 30, base - top - 34, INK_D)
    # the hood
    ellipse(d, cx - 11, top, 22, 24, INK)
    d.polygon([(cx - 3, top + 1), (cx + 2, top - 5), (cx + 5, top + 2)], fill=INK)
    # the face: a mirror, cracked, that flashes white when hit
    fx, fy = cx + 1, top + 13
    face = GLASS if not (row == 2 and col % 2 == 0) else GLASS_L
    ellipse(d, fx - 7, fy - 8, 14, 16, INK_D)
    ellipse(d, fx - 6, fy - 7, 12, 14, face)
    d.line([(fx - 3, fy - 6), (fx + 3, fy + 5)], fill=GLASS_L)
    d.line([(fx + 2, fy - 5), (fx - 1, fy + 1), (fx + 4, fy + 2)], fill=IRON)
    if crack:
        for k in range(min(4, crack)):
            a = math.radians(k * 90 + 30)
            d.line([(fx, fy), (fx + math.cos(a) * 7, fy + math.sin(a) * 8)], fill=INK_D)
    # the lamp-pole: a long crooked staff held out front, the lantern hanging from its hook
    hx, hy = cx + 9, top + 28
    ang = math.radians(-58 - reach * 30)
    ln = 26 + reach * 6
    tx, ty = hx + math.cos(ang) * ln, hy + math.sin(ang) * ln
    d.line([(hx - 6, hy + 14), (tx, ty)], fill=INK_D, width=3)
    d.line([(hx - 6, hy + 14), (tx, ty)], fill=IRON_L, width=1)
    d.line([(tx, ty), (tx + 5, ty + 2)], fill=IRON_L, width=2)
    ellipse(d, hx - 2, hy - 1, 5, 5, INK_L)                     # the hand
    # the lantern (swings; flares on the attack)
    lx, ly = int(tx + 5 + swing * 5), int(ty + 6)
    d.line([(tx + 5, ty + 2), (lx, ly)], fill=IRON)
    flare = row == 1 and reach >= 0.9
    gl = new(F, F)
    gd = ImageDraw.Draw(gl)
    rad = 14 if flare else 9
    for k in range(rad, 0, -2):
        ellipse(gd, lx - k, ly + 7 - k, 2 * k, 2 * k, (*tuple(SOUL_L)[:3], int(60 * (1 - k / rad)) + 20))
    glow_layer = gl.filter(ImageFilter.GaussianBlur(1.5))   # added after the outline, so the glow has no edge
    rect(d, lx - 5, ly, 10, 3, IRON)
    rect(d, lx - 4, ly + 3, 8, 9, IRON)
    rect(d, lx - 3, ly + 4, 6, 7, SOUL_L if flare else SOUL)
    rect(d, lx - 1, ly + 5, 2, 4, SOUL_L)
    rect(d, lx - 5, ly + 12, 10, 2, IRON)
    if flare:                                                    # a beam of orange light drawn out
        for k in range(9):
            x = lx + 6 + k * 3
            ellipse(d, x - 1, ly + 6 - (k % 2) * 2, 3, 3, SOUL_L if k % 2 else SOUL)
    if row == 3 and col >= 2:                                    # shards of mirror falling
        for k in range(col):
            r = rng('lwshard', col, k)
            sx, sy = cx - 10 + r.randint(0, 20), top + 14 + k * 5 + r.randint(0, 6)
            d.polygon([(sx, sy), (sx + 3, sy + 1), (sx + 1, sy + 4)], fill=GLASS_L)
    img = outline(img, hexc('0e0b1c'))
    lit = new(F, F)
    lit.alpha_composite(glow_layer)
    lit.alpha_composite(img)
    img = lit
    if alpha < 255:
        a = img.getchannel('A').point(lambda v: v * alpha // 255)
        img.putalpha(a)
    return img


def sheet():
    out = new(6 * F, 4 * F)
    for row in range(4):
        for col in range(6):
            out.alpha_composite(frame(row, col), (col * F, row * F))
    return out


def pool_bg():
    W, H = 640, 360
    img = new(W, H)
    d = ImageDraw.Draw(img)
    for y in range(H):
        hline(d, 0, y, W, mix(hexc('0e1018'), hexc('1c2030'), y / H))
    # silver trees at the back, mirror leaves catching orange light
    for k in range(14):
        r = rng('lwtree', k)
        x = k * 48 + r.randint(-10, 10)
        h = 150 + r.randint(0, 60)
        rect(d, x, 210 - h, 8, h, mix(hexc('5a5a66'), hexc('acacb4'), r.random() * 0.4))
        for j in range(10):
            lx, ly = x + r.randint(-26, 26), 210 - h + r.randint(-10, 60)
            ellipse(d, lx, ly, 8, 5, mix(hexc('6a8296'), hexc('d6e6ee'), r.random()))
    # mist
    mist = new(W, H)
    md = ImageDraw.Draw(mist)
    for k in range(9):
        r = rng('lwmist', k)
        ellipse(md, r.randint(-80, W), 150 + r.randint(0, 60), 240, 60, (180, 190, 210, 36))
    img.alpha_composite(mist.filter(ImageFilter.GaussianBlur(12)))
    d = ImageDraw.Draw(img)
    # the pool: black, perfectly still, a ring of stone round it, lanterns reflected
    for y in range(214, H):
        tt = (y - 214) / (H - 214)
        hline(d, 0, y, W, mix(hexc('06070c'), hexc('14182a'), tt))
    d.ellipse([60, 232, 580, 352], outline=hexc('5a5a66'), width=6)
    d.ellipse([70, 238, 570, 346], outline=hexc('84848e'), width=1)
    for k in range(10):                                           # grey stolen lights hanging over the water
        r = rng('lwlamp', k)
        x, y = 40 + k * 64 + r.randint(-8, 8), 60 + r.randint(0, 70)
        vline(d, x, 0, y, hexc('3a3a44'))
        rect(d, x - 5, y, 10, 13, hexc('5a5e6e'))
        rect(d, x - 3, y + 2, 6, 9, hexc('8a8f9e'))
        ry = 214 + (214 - y) // 3                                 # their reflections in the pool
        rect(d, x - 3, ry, 6, 6, hexc('2a2e3c'))
    glow = new(W, H)
    ImageDraw.Draw(glow).ellipse([250, 250, 390, 320], fill=(240, 138, 42, 50))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(20)))
    return img


def main():
    s = sheet()
    s.save(os.path.join(ROOT, 'assets', 'battle', 'sheets', 'lantern_warden.png'))
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    s.resize((s.width * 4, s.height * 4), Image.NEAREST).save(os.path.join(ROOT, 'tools', 'preview', 'lantern_warden_big.png'))
    pool_bg().save(os.path.join(ROOT, 'assets', 'battle', 'backgrounds', 'warden_pool_background.png'))
    print('lantern warden and the warden pool background drawn')


if __name__ == '__main__':
    main()
