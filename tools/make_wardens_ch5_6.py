"""The Iron Warden (Chapter 5) and the Echo Warden (Chapter 6), and their chapters' battle backgrounds, drawn in code
until the owner's Gemini art is in (prompts G50 to G57 in the Chapters 5 and 6 plan).

The Iron Warden is ink poured into mismatched scrap armour: a hulking knight with a bucket helm, two purple eyes and
a huge riveted fist, a furnace glow showing through the gaps in its plates. The Echo Warden is ink and torn book
pages shaped like a young adventurer with a smooth blank face; pages flutter off its shoulders like a cape.

    python tools/make_wardens_ch5_6.py

Writes:
  assets/battle/sheets/iron_warden.png, echo_warden.png     384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt,
                                                            defeat), facing right, like every other battle sheet
  assets/battle/backgrounds/{ironmouth_yard,dead_foundry,foundry_crucible,echo_archive,echo_stacks}_background.png  640x360
  tools/preview/iron_warden_big.png, echo_warden_big.png    the sheets at 4x
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64
INK, INK_L, INK_D = hexc('241f3e'), hexc('443a6e'), hexc('120f22')
PLATE, PLATE_L, PLATE_D = hexc('4a4458'), hexc('7a7290'), hexc('2a2636')
RUSTC = hexc('8a4a32')
PURPLE, PURPLE_L = hexc('a050e0'), hexc('e0b8ff')
FURN = hexc('ff9cf0')
PAGE, PAGE_D, PAGE_L = hexc('e8e0cc'), hexc('b0a68e'), hexc('fffaf0')
MIND, MIND_L = hexc('f0c43a'), hexc('fff0a8')


def anim(row, col):
    t = col / 6.0
    bob = int(round(math.sin(t * math.tau) * 2))
    lean, reach, alpha, sink, flash = 0, 0.0, 255, 0, False
    if row == 1:
        lean = [0, -3, -5, 6, 8, 2][col]
        reach = [0.0, -0.3, -0.5, 1.0, 0.9, 0.3][col]
    elif row == 2:
        lean = [-4, -6, -5, -3, -1, 0][col]
        flash = col == 0
    elif row == 3:
        sink = [0, 3, 8, 15, 22, 30][col]
        alpha = [255, 240, 205, 160, 100, 45][col]
    return bob, lean, reach, alpha, sink, flash


def finish(img, alpha):
    if alpha < 255:
        a = img.getchannel('A').point(lambda v: v * alpha // 255)
        img.putalpha(a)
    return img


def iron_frame(row, col):
    img = new(F, F)
    d = ImageDraw.Draw(img)
    bob, lean, reach, alpha, sink, flash = anim(row, col)
    cx, base = 28 + lean, 61 + sink
    top = 8 + bob + sink
    pl = PAGE_L if flash else PLATE
    # legs: two thick armoured pillars
    for lx in (cx - 10, cx + 3):
        rect(d, lx, base - 14, 8, 14, PLATE_D)
        rect(d, lx + 1, base - 13, 6, 5, pl)
    # the body: ink with plates bolted over it
    d.polygon([(cx - 15, top + 16), (cx + 15, top + 16), (cx + 13, base - 13), (cx - 13, base - 13)], fill=INK)
    for (px, py, w, h) in ((-13, 18, 12, 10), (1, 18, 12, 10), (-12, 30, 24, 8)):
        rect(d, cx + px, top + py, w, h, pl)
        hline(d, cx + px, top + py, w, PLATE_L)
        d.point((cx + px + 2, top + py + 2), fill=PLATE_D)
        d.point((cx + px + w - 3, top + py + 2), fill=PLATE_D)
    rect(d, cx - 3, top + 28, 6, 3, FURN)             # the furnace glow through the gap
    if row == 3 and col >= 2:                         # plates falling off
        for k in range(col - 1):
            r = rng('ironplate', col, k)
            sx, sy = cx - 14 + r.randint(0, 26), top + 20 + k * 6
            rect(d, sx, sy, 6, 4, PLATE_L)
    # the helm: a cracked bucket with two purple eyes
    rect(d, cx - 9, top, 18, 16, pl)
    hline(d, cx - 9, top, 18, PLATE_L)
    rect(d, cx - 9, top + 14, 18, 3, PLATE_D)
    rect(d, cx - 5, top + 6, 4, 3, PURPLE_L if row == 1 else PURPLE)
    rect(d, cx + 2, top + 6, 4, 3, PURPLE_L if row == 1 else PURPLE)
    d.line([(cx + 6, top), (cx + 3, top + 5)], fill=INK_D)
    # the left arm (back) and the huge right fist (front, swings forward on the attack)
    rect(d, cx - 20, top + 18, 6, 18, PLATE_D)
    fx = int(cx + 14 + reach * 12)
    fy = int(top + 20 - reach * 4)
    rect(d, cx + 12, top + 18, 6, 8, PLATE_D)
    rect(d, fx - 2, fy, 14, 14, pl)
    hline(d, fx - 2, fy, 14, PLATE_L)
    for k in range(3):
        d.point((fx + 1 + k * 4, fy + 3), fill=PLATE_D)
    if row == 1 and reach >= 0.9:                      # a shockwave of purple sparks off the fist
        for k in range(6):
            ellipse(d, fx + 14 + k * 2, fy + 2 + (k % 3) * 4, 3, 3, PURPLE_L if k % 2 else PURPLE)
    img = outline(img, hexc('0e0b1c'))
    glow = new(F, F)
    ImageDraw.Draw(glow).ellipse([cx - 8, top + 22, cx + 8, top + 36], fill=(255, 156, 240, 60))
    lit = new(F, F)
    lit.alpha_composite(glow.filter(ImageFilter.GaussianBlur(3)))
    lit.alpha_composite(img)
    return finish(lit, alpha)


def echo_frame(row, col):
    img = new(F, F)
    d = ImageDraw.Draw(img)
    bob, lean, reach, alpha, sink, flash = anim(row, col)
    t = col / 6.0
    cx, base = 28 + lean, 61 + sink
    top = 6 + bob + sink
    # pages fluttering off the shoulders, behind it
    for k in range(5):
        a = t * math.tau + k * 1.3
        px = cx - 10 - k * 4 + math.sin(a) * 3 - (col * 3 if row == 3 else 0)
        py = top + 18 + k * 5 + math.cos(a) * 2
        d.polygon([(px, py), (px + 6, py - 2), (px + 7, py + 5), (px + 1, py + 7)], fill=PAGE if k % 2 else PAGE_D)
    # the body: a slim ink figure in a coat of pages
    body = [(cx - 7, top + 16), (cx + 7, top + 16), (cx + 10, base - 6), (cx + 4, base), (cx - 4, base), (cx - 10, base - 6)]
    d.polygon(body, fill=INK)
    for k in range(4):
        rect(d, cx - 7 + k * 4, top + 20 + (k % 2) * 6, 3, 10, PAGE_D)
    vline(d, cx, top + 18, base - top - 22, MIND)        # the yellow seam of light
    # the head: smooth, blank, pale
    face = PAGE_L if flash else PAGE
    ellipse(d, cx - 7, top, 14, 16, INK_D)
    ellipse(d, cx - 6, top + 1, 12, 14, face)
    hline(d, cx - 6, top + 3, 12, INK)                   # a fringe of ink hair, like an adventurer's
    hline(d, cx - 5, top + 2, 10, INK)
    # the arm: points a hand out and throws a copy of your move back (a page-burst)
    hx, hy = int(cx + 7 + reach * 10), int(top + 22 - reach * 3)
    d.line([(cx + 5, top + 20), (hx, hy)], fill=INK, width=3)
    ellipse(d, hx - 2, hy - 2, 5, 5, PAGE)
    if row == 1 and reach >= 0.9:
        for k in range(7):
            ellipse(d, hx + 4 + k * 3, hy - 4 + (k % 3) * 3, 3, 3, MIND_L if k % 2 else MIND)
    if row == 3 and col >= 2:
        for k in range(col * 2):
            r = rng('echopage', col, k)
            sx, sy = cx - 14 + r.randint(0, 28), top + r.randint(0, 40)
            rect(d, sx, sy, 4, 3, PAGE_L)
    img = outline(img, hexc('0e0b1c'))
    glow = new(F, F)
    ImageDraw.Draw(glow).ellipse([cx - 10, top + 14, cx + 10, top + 44], fill=(240, 196, 58, 45))
    lit = new(F, F)
    lit.alpha_composite(glow.filter(ImageFilter.GaussianBlur(4)))
    lit.alpha_composite(img)
    return finish(lit, alpha)


def sheet(fn):
    out = new(6 * F, 4 * F)
    for row in range(4):
        for col in range(6):
            out.alpha_composite(fn(row, col), (col * F, row * F))
    return out


# ================================================================== backgrounds (640 x 360)
BW, BH = 640, 360


def sky(d, top, bottom):
    for y in range(BH):
        hline(d, 0, y, BW, mix(top, bottom, y / BH))


def bg_scrapyard():
    img = new(BW, BH)
    d = ImageDraw.Draw(img)
    sky(d, hexc('3a2a4a'), hexc('e08a50'))
    for k in range(9):                                     # junk towers on the skyline
        r = rng('sybg', k)
        x, w, h = k * 76 + r.randint(-10, 10), r.randint(50, 80), r.randint(60, 140)
        rect(d, x, 230 - h, w, h, mix(hexc('2a2230'), hexc('5a4038'), r.random() * 0.5))
        for j in range(5):
            rect(d, x + r.randint(0, w - 12), 230 - h + r.randint(0, h - 8), r.randint(8, 16), 4, hexc('7a5a44'))
    rect(d, 500, 40, 8, 190, hexc('c89020'))                 # a crane
    rect(d, 420, 40, 120, 8, hexc('c89020'))
    for y in range(230, BH):
        hline(d, 0, y, BW, mix(hexc('8a6a4a'), hexc('5a4430'), (y - 230) / (BH - 230)))
    for k in range(30):
        r = rng('sygr', k)
        rect(d, r.randint(0, BW), r.randint(240, BH), r.randint(4, 12), 3, hexc('3a2e24'))
    return img


def bg_foundry():
    img = new(BW, BH)
    d = ImageDraw.Draw(img)
    sky(d, hexc('0c0a12'), hexc('2a1a2e'))
    for row in range(0, 230, 14):                          # brick back wall
        off = 0 if (row // 14) % 2 == 0 else 20
        for x in range(-20, BW, 40):
            rect(d, x + off + 1, row + 1, 38, 12, mix(hexc('1e1a22'), hexc('3a2224'), rng('fbg', x, row).random() * 0.6))
    rect(d, 0, 150, BW, 16, hexc('2a2a32'))                  # a conveyor across the back
    for x in range(0, BW, 24):
        rect(d, x, 154, 12, 6, hexc('8a7a2a'))
    for x in (90, 300, 520):                               # chains
        for y in range(0, 140, 10):
            ellipse(d, x, y, 6, 9, hexc('4a4a56'))
    glow = new(BW, BH)
    ImageDraw.Draw(glow).ellipse([480, 120, 700, 300], fill=(255, 120, 230, 60))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)))
    d = ImageDraw.Draw(img)
    for y in range(230, BH):
        hline(d, 0, y, BW, mix(hexc('3a3a44'), hexc('1a1a20'), (y - 230) / (BH - 230)))
    for x in range(0, BW, 64):
        vline(d, x, 230, BH - 230, hexc('24242c'))
    return img


def bg_crucible():
    img = new(BW, BH)
    d = ImageDraw.Draw(img)
    sky(d, hexc('08060c'), hexc('2a0e34'))
    for x in range(0, BW, 70):                             # rafters
        rect(d, x, 0, 10, 90, hexc('1a1820'))
    rect(d, 0, 80, BW, 10, hexc('1a1820'))
    d.polygon([(380, 30), (560, 20), (540, 110), (400, 120)], fill=hexc('2e2a38'))   # the tilted crucible
    d.line([(540, 100), (590, 230)], fill=hexc('d070f0'), width=6)
    for y in range(230, BH):
        hline(d, 0, y, BW, mix(hexc('5a1a6a'), hexc('120818'), (y - 230) / (BH - 230)))
    d.ellipse([90, 230, 550, 330], fill=hexc('3a3a44'), outline=hexc('6a6a78'))
    d.ellipse([110, 238, 530, 320], outline=hexc('24242c'), width=2)
    glow = new(BW, BH)
    ImageDraw.Draw(glow).ellipse([0, 280, BW, 420], fill=(176, 72, 208, 70))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(24)))
    return img


def shelves(d, y0, y1, seed, fade):
    for x in range(0, BW, 56):
        rect(d, x, y0, 52, y1 - y0, mix(hexc('4a3020'), fade, 0.3))
        for sy in range(y0 + 8, y1 - 4, 22):
            hline(d, x + 2, sy + 16, 48, hexc('2a1a10'))
            bx = x + 4
            r = rng('shelf', seed, x, sy)
            while bx < x + 46:
                w = r.randint(3, 6)
                c = [hexc('a03a3a'), hexc('3a5aa0'), hexc('3a8a4a'), hexc('c09a3a'), hexc('6a3a8a'), hexc('e8e0cc')][r.randint(0, 5)]
                rect(d, bx, sy + 16 - r.randint(10, 15), w, 16, mix(c, fade, 0.35))
                bx += w + 1


def bg_archive():
    img = new(BW, BH)
    d = ImageDraw.Draw(img)
    sky(d, hexc('3a2a1a'), hexc('a07a40'))
    shelves(d, 20, 230, 1, hexc('f0d8a0'))
    haze = new(BW, BH)
    ImageDraw.Draw(haze).rectangle([0, 0, BW, 230], fill=(255, 230, 170, 60))
    img.alpha_composite(haze.filter(ImageFilter.GaussianBlur(10)))
    d = ImageDraw.Draw(img)
    for y in range(230, BH):
        hline(d, 0, y, BW, mix(hexc('d8c8a8'), hexc('8a7a60'), (y - 230) / (BH - 230)))
    for x in range(0, BW, 80):
        d.line([(x, 230), (x - 60, BH)], fill=hexc('a89878'))
    for k in range(14):                                   # drifting pages
        r = rng('apage', k)
        x, y = r.randint(0, BW), r.randint(20, 220)
        d.polygon([(x, y), (x + 8, y - 2), (x + 9, y + 6), (x + 1, y + 8)], fill=hexc('fffaf0'))
    return img


def bg_stacks():
    img = new(BW, BH)
    d = ImageDraw.Draw(img)
    sky(d, hexc('1a1a22'), hexc('5a5a6a'))
    for x in range(0, BW, 56):                              # shelves of blank white books
        rect(d, x, 30, 52, 200, hexc('3a3a46'))
        for sy in range(38, 220, 22):
            for bx in range(x + 4, x + 46, 6):
                rect(d, bx, sy, 5, 16, hexc('e8e8f0') if (bx + sy) % 3 else hexc('c8c8d4'))
    light = new(BW, BH)
    ImageDraw.Draw(light).polygon([(260, 0), (380, 0), (460, 300), (180, 300)], fill=(255, 240, 160, 50))
    img.alpha_composite(light.filter(ImageFilter.GaussianBlur(12)))
    d = ImageDraw.Draw(img)
    for y in range(230, BH):
        hline(d, 0, y, BW, mix(hexc('b8b8c4'), hexc('5a5a68'), (y - 230) / (BH - 230)))
    d.ellipse([120, 240, 520, 330], outline=hexc('f0c43a'), width=2)
    for k in range(12):
        r = rng('spage', k)
        x, y = r.randint(0, BW), r.randint(20, 220)
        rect(d, x, y, 8, 10, hexc('ffffff'))
    return img


def main():
    sheets = os.path.join(ROOT, 'assets', 'battle', 'sheets')
    bgs = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
    prev = os.path.join(ROOT, 'tools', 'preview')
    os.makedirs(prev, exist_ok=True)
    for name, fn in (('iron_warden', iron_frame), ('echo_warden', echo_frame)):
        s = sheet(fn)
        s.save(os.path.join(sheets, name + '.png'))
        s.resize((s.width * 4, s.height * 4), Image.NEAREST).save(os.path.join(prev, name + '_big.png'))
    for name, fn in (('ironmouth_yard', bg_scrapyard), ('dead_foundry', bg_foundry), ('foundry_crucible', bg_crucible),
                     ('echo_archive', bg_archive), ('echo_stacks', bg_stacks)):
        fn().save(os.path.join(bgs, name + '_background.png'))
    print('iron warden, echo warden and five battle backgrounds drawn')


if __name__ == '__main__':
    main()
