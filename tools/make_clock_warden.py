"""The Clock Warden (Chapter 3 boss) and the Chapter 3 battle backgrounds, drawn in code.

The Clock Warden is ink that copied the great clock: a floating clock case of ink with a cold green face (the Time
Stone's light), a pendulum swinging in a glass chest, two long clock-hand blades for arms, and ink running off it in
drips that fall upward when it rewinds.

    python tools/make_clock_warden.py

Writes:
  assets/battle/sheets/clock_warden.png                384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt,
                                                       defeat), facing right, like every other battle sheet
  assets/battle/backgrounds/north_rail_background.png  640x360: the rail valley, the river gorge, Clockspire far off
  assets/battle/backgrounds/clockspire_background.png  640x360: the plaza at 4:17, the frozen fountain, the tower
  assets/battle/backgrounds/stopped_tower_background.png 640x360: the Clock Room behind the great clock face
  tools/preview/clock_warden_big.png                   the sheet at 4x, for checking by eye
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng
import make_rift_warden as rw
import chapter3_kit as kit

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64
INK, INK_L, INK_D = hexc('2a2350'), hexc('4a3e82'), hexc('161230')
TIME, TIME_L, TIME_D = hexc('3fae5a'), hexc('a8f0b4'), hexc('1e6a30')
BRASS = kit.BRASS
GLASS = hexc('9ec8d8')


def frame(row, col):
    """One 64x64 frame. row: 0 idle, 1 attack, 2 hurt, 3 defeat. col: 0..5."""
    img = new(F, F)
    d = ImageDraw.Draw(img)
    t = col / 6.0
    bob = int(round(math.sin(t * math.tau) * 2))
    lean, swing, reach, alpha, sink, crack = 0, math.sin(t * math.tau) * 0.5, 0.0, 255, 0, 0
    if row == 1:
        lean = [0, -3, -4, 5, 7, 2][col]
        reach = [0.0, 0.1, -0.2, 1.0, 0.9, 0.3][col]
    elif row == 2:
        lean = [-4, -6, -5, -3, -1, 0][col]
        swing = [0.9, -0.7, 0.5, -0.3, 0.2, 0.0][col]
    elif row == 3:
        sink = [0, 3, 8, 15, 22, 30][col]
        alpha = [255, 240, 205, 160, 100, 45][col]
        crack = col
        swing = 0.0
    cx, base = 30 + lean, 56 + sink
    top = 6 + bob + sink
    # ink drips under it (they float up when it rewinds)
    for k in range(4):
        r = rng('drip', col, k)
        x = cx - 9 + k * 6
        ln = 3 + r.randint(0, 5)
        rect(d, x, base - 2, 2, ln, INK)
        d.point((x, base - 2 + ln), fill=INK_L)
    # the clock case: a tall body that narrows at the waist, a domed hood on top
    body = [(cx - 12, top + 22), (cx - 14, top + 30), (cx - 10, top + 38), (cx - 12, base - 4), (cx - 15, base),
            (cx + 15, base), (cx + 12, base - 4), (cx + 10, top + 38), (cx + 14, top + 30), (cx + 12, top + 22)]
    d.polygon(body, fill=INK)
    vline(d, cx + 11, top + 23, base - top - 26, INK_L)
    vline(d, cx - 7, top + 40, base - top - 44, INK_D)
    # the hood around the face
    ellipse(d, cx - 15, top, 30, 28, INK)
    ellipse(d, cx - 4, top + 1, 14, 6, INK_L)
    d.polygon([(cx - 4, top + 1), (cx, top - 5), (cx + 4, top + 1)], fill=INK)        # a little finial
    ellipse(d, cx - 1, top - 7, 3, 3, BRASS[3])
    # the face: a cold green dial with frost, the hands stuck (they spin on the attack)
    fr = 10
    fx, fy = cx + 1, top + 13
    ellipse(d, fx - fr - 1, fy - fr - 1, 2 * fr + 2, 2 * fr + 2, BRASS[1])
    face = TIME_L if not (row == 2 and col % 2) else hexc('ffffff')
    ellipse(d, fx - fr + 1, fy - fr + 1, 2 * fr - 2, 2 * fr - 2, mix(face, TIME, 0.35))
    ellipse(d, fx - fr + 3, fy - fr + 3, 2 * fr - 6, 2 * fr - 6, face)
    for k in range(12):
        a = math.radians(k * 30 - 90)
        d.point((int(fx + math.cos(a) * (fr - 3)), int(fy + math.sin(a) * (fr - 3))), fill=TIME_D)
    spin = (col * 75 if row == 1 else (col * -40 if row == 3 else 0))
    am = math.radians(17 * 6 - 90 + spin)
    ah = math.radians(4 * 30 + 8 - 90 + spin / 12)
    d.line([(fx, fy), (fx + math.cos(am) * 7, fy + math.sin(am) * 7)], fill=INK_D, width=1)
    d.line([(fx, fy), (fx + math.cos(ah) * 4, fy + math.sin(ah) * 4)], fill=INK_D, width=2)
    d.point((fx, fy), fill=BRASS[4])
    if crack:
        d.line([(fx - 6, fy - 5), (fx - 1, fy), (fx - 3, fy + 4), (fx + 2, fy + 7)][:1 + min(3, crack)], fill=INK_D)
    # the glass chest with the pendulum swinging inside
    gx, gy = cx - 6, top + 30
    rect(d, gx, gy, 14, 16, BRASS[1])
    rect(d, gx + 1, gy + 1, 12, 14, mix(GLASS, INK, 0.55))
    px = gx + 7 + int(swing * 4)
    d.line([(gx + 7, gy + 1), (px, gy + 10)], fill=BRASS[3])
    ellipse(d, px - 2, gy + 9, 5, 5, BRASS[3])
    d.point((gx + 2, gy + 2), fill=GLASS)
    # the arms: two long clock-hand blades, the front one reaching on the attack
    for side in (-1, 1):
        sx0, sy0 = cx + side * 12, top + 26
        ext = reach if side == 1 else reach * 0.3
        ang = math.radians(60 - ext * 75) if side == 1 else math.radians(120 + ext * 20)
        ln = 18 + ext * 8
        tx, ty = sx0 + math.cos(ang) * ln, sy0 + math.sin(ang) * ln
        d.line([(sx0, sy0), (tx, ty)], fill=INK_D, width=4)
        d.line([(sx0, sy0), (tx, ty)], fill=BRASS[2], width=2)
        d.polygon([(tx - 2, ty - 2), (tx + math.cos(ang) * 6, ty + math.sin(ang) * 6), (tx + 2, ty + 2)], fill=BRASS[3])
        ellipse(d, sx0 - 2, sy0 - 2, 5, 5, BRASS[2])
    if row == 1 and reach >= 0.9:          # a sweep of green time-light where the blade cuts
        for k in range(8):
            a = math.radians(-50 + k * 14)
            x, y = cx + 22 + math.cos(a) * 18, top + 28 + math.sin(a) * 18
            ellipse(d, x - 2, y - 2, 4, 4, TIME_L if k % 2 else TIME)
    if row == 3 and col >= 2:              # gears falling out of it
        for k in range(col - 1):
            r = rng('gfall', col, k)
            gx_, gy_ = cx - 12 + r.randint(0, 24), top + 30 + k * 6 + r.randint(0, 8)
            ellipse(d, gx_, gy_, 5, 5, BRASS[2])
            d.point((gx_ + 2, gy_ + 2), fill=INK_D)
    img = outline(img, hexc('120e26'))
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


# ------------------------------------------------------------------ backgrounds

def sky(d, w, h, top, bottom):
    for y in range(h):
        hline(d, 0, y, w, mix(top, bottom, y / max(1, h - 1)))


def mountains(d, w, base, peaks, col, seed):
    r = rng('mtn', seed)
    pts = [(0, base)]
    x = 0
    while x < w:
        pts.append((x, base - r.randint(peaks[0], peaks[1])))
        x += r.randint(30, 70)
    pts += [(w, base - r.randint(peaks[0], peaks[1])), (w, base)]
    d.polygon(pts, fill=col)


def pine(d, x, y, h, col, col_l):
    for k in range(4):
        w = h // 3 - k * (h // 14)
        yy = y - k * (h // 5)
        d.polygon([(x - w, yy), (x, yy - h // 3), (x + w, yy)], fill=col)
        d.line([(x - w + 1, yy - 1), (x, yy - h // 3 + 1)], fill=col_l)
    rect(d, x - 1, y, 3, h // 8, hexc('5a3a22'))


def north_rail_bg():
    W, H = 640, 360
    img = new(W, H)
    d = ImageDraw.Draw(img)
    sky(d, W, 220, hexc('6eb4ea'), hexc('d6ecf8'))
    for k, (x, y, w) in enumerate(((40, 50, 120), (300, 34, 90), (470, 70, 140))):
        rw._puff_cloud(d, x, y, w, (hexc('ffffff'), hexc('e8f2fa'), hexc('c4d8ea')), k)
    mountains(d, W, 200, (40, 90), hexc('9cb8d4'), 1)
    # Clockspire far away on the ridge: the tower and a few roofs, hazy
    hz = lambda c: mix(c, hexc('a8c4dc'), 0.55)
    rect(d, 444, 108, 18, 70, hz(kit.SAND[3]))
    d.polygon([(440, 110), (453, 84), (466, 110)], fill=hz(kit.COPPER[2]))
    ellipse(d, 447, 120, 12, 12, hz(kit.CREAM[4]))
    for (x, w_, h_) in ((410, 26, 24), (470, 30, 20), (500, 22, 16), (388, 20, 14)):
        rect(d, x, 178 - h_, w_, h_, hz(kit.SAND[3]))
        d.polygon([(x - 2, 178 - h_), (x + w_ // 2, 178 - h_ - 10), (x + w_ + 2, 178 - h_)], fill=hz(kit.SLATE[2]))
    mountains(d, W, 214, (20, 50), hexc('6e9a6a'), 2)
    for x in range(0, W, 14):
        r = rng('bgpine', x)
        pine(d, x + r.randint(-4, 4), 222 + r.randint(0, 6), 30 + r.randint(0, 14), hexc('2f6a3c'), hexc('4a8c50'))
    # the meadow floor
    rect(d, 0, 226, W, H - 226, hexc('6cbf50'))
    for y in range(226, H, 3):
        for x in range(rng('mrow', y).randint(0, 7), W, 9):
            d.point((x, y), fill=hexc('58a844') if (x + y) % 2 else hexc('8ad866'))
    # the rail line running away toward the city
    for k in range(18):
        t_ = k / 17
        y = 232 + t_ * t_ * 128
        hw = 8 + t_ * 110
        cx = 330 - t_ * 60
        rect(d, int(cx - hw), int(y), int(2 * hw), max(2, int(3 + t_ * 6)), hexc('6e4628'))
    for side in (-1, 1):
        d.line([(330 + side * 4, 232), (270 + side * 90, 360)], fill=hexc('34383f'), width=4)
        d.line([(330 + side * 4, 232), (270 + side * 90, 360)], fill=hexc('a4aeba'), width=1)
    # fighting spots: a worn patch on each side
    ellipse(d, 60, 290, 200, 46, hexc('c8a870'))
    ellipse(d, 70, 294, 180, 36, hexc('d8b880'))
    ellipse(d, 420, 236, 160, 34, hexc('c8a870'))
    ellipse(d, 430, 239, 140, 26, hexc('d8b880'))
    for (x, y) in ((20, 340), (600, 330), (250, 252), (560, 270)):
        ellipse(d, x - 10, y - 5, 20, 10, hexc('8e9088'))
        ellipse(d, x - 8, y - 6, 12, 6, hexc('c4c6bc'))
    return img


def clockspire_bg():
    W, H = 640, 360
    img = new(W, H)
    d = ImageDraw.Draw(img)
    sky(d, W, 200, hexc('8ec0ea'), hexc('f4dcc0'))
    for k, (x, y, w) in enumerate(((60, 40, 100), (420, 30, 120))):
        rw._puff_cloud(d, x, y, w, (hexc('fff8ee'), hexc('f4e4d0'), hexc('dcc8b8')), k + 5)
    # the tower in the middle distance with the clock stuck at 4:17
    tw = kit.prop('clock_tower')
    tw = tw.resize((tw.width // 2, tw.height // 2), Image.NEAREST)          # small enough that the whole spire fits
    img.alpha_composite(tw, (320 - tw.width // 2, 214 - tw.height))
    hands = kit.prop('tower_hands_stopped')
    hands = hands.resize((hands.width // 2, hands.height // 2), Image.NEAREST)
    img.alpha_composite(hands, (320 - tw.width // 2 + kit.CLOCK_AT[0] // 2 - hands.width // 2,
                                214 - tw.height + kit.CLOCK_AT[1] // 2 - hands.height // 2))
    # townhouses either side
    for (name, x) in (('cs_house_a', 0), ('cs_bakery', 450), ('cs_post', 120)):
        b = kit.prop(name)
        b = b.resize((b.width * 3 // 4, b.height * 3 // 4), Image.NEAREST)
        img.alpha_composite(b, (x, 214 - b.height))
    d = ImageDraw.Draw(img)
    # the plaza: cobbles in perspective
    rect(d, 0, 214, W, H - 214, kit.SAND[2])
    for row in range(16):
        y = 214 + row * row * 0.6 + row * 2
        h = 3 + row * 0.8
        off = (row % 2) * 6
        for x in range(-12 + off, W, 12 + row):
            c = mix(kit.SAND[3], kit.SAND[2], rng('pc', row, x).random() * 0.6)
            d.rounded_rectangle([x, y, x + 10 + row - 1, y + h], radius=2, fill=c)
    # a granite ring and the fighting spots
    for (x, y, w, h) in ((50, 280, 220, 50), (410, 222, 180, 34)):
        d.ellipse([x, y, x + w, y + h], outline=kit.GRANITE[1], width=4)
        d.ellipse([x + 4, y + 3, x + w - 4, y + h - 3], outline=kit.GRANITE[3], width=1)
    # frozen pigeons hanging in the air
    for (x, y, p) in ((180, 90, 0), (236, 120, 1), (520, 110, 0), (560, 150, 1)):
        pg = kit.prop('pigeon_frozen_%d' % p).resize((36, 30), Image.NEAREST)
        img.alpha_composite(pg, (x, y))
    return img


def stopped_tower_bg():
    W, H = 640, 360
    img = new(W, H)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, W, H, hexc('1c1a22'))
    # the back of the great clock face, huge, light pouring through
    cx, cy, r = 320, 120, 150
    for k in range(r, 0, -3):
        t_ = k / r
        ellipse(d, cx - k, cy - k, 2 * k, 2 * k, mix(hexc('fff4d0'), hexc('d8b060'), t_ * 0.8))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=kit.BRASS[1], width=8)
    for k in range(4):
        a = math.radians(k * 90 + 45)
        d.line([(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r)], fill=kit.BRASS[1], width=6)
    for k in range(12):
        a = math.radians(-(k * 30) - 90)
        x, y = cx + math.cos(a) * (r - 24), cy + math.sin(a) * (r - 24)
        rect(d, x - 3, y - 8, 6, 16, mix(kit.NAVY[2], hexc('fff4d0'), 0.4))
    ellipse(d, cx - 20, cy - 20, 40, 40, kit.BRASS[2])
    ellipse(d, cx - 9, cy - 9, 18, 18, kit.BRASS[0])
    # gears on both walls
    for (name, x, y) in (('gear_big', 40, 90), ('gear_mid', 110, 30), ('gear_iron', 560, 80), ('gear_big', 600, 190),
                         ('gear_mid', 20, 210)):
        g = kit.prop(name)
        g = g.resize((g.width * 2, g.height * 2), Image.NEAREST)
        img.alpha_composite(g, (x - g.width // 2, y - g.height // 2))
    # light shafts
    glow = new(W, H)
    ImageDraw.Draw(glow).polygon([(220, 140), (420, 140), (560, 360), (80, 360)], fill=(255, 236, 180, 40))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(img)
    # the floor with the inlaid brass ring
    for y in range(236, H):
        t_ = (y - 236) / (H - 236)
        hline(d, 0, y, W, mix(hexc('3a3a46'), hexc('5a5c6a'), t_))
    for row in range(8):
        y = 236 + row * row * 2 + row * 4
        hline(d, 0, int(y), W, hexc('2a2a34'))
    d.ellipse([90, 260, 550, 352], outline=kit.BRASS[2], width=4)
    d.ellipse([110, 268, 530, 344], outline=kit.BRASS[4], width=1)
    for k in range(12):
        a = math.radians(k * 30)
        x, y = 320 + math.cos(a) * 230, 306 + math.sin(a) * 46
        ellipse(d, x - 5, y - 3, 10, 6, kit.BRASS[3])
    return img


def main():
    s = sheet()
    s.save(os.path.join(ROOT, 'assets', 'battle', 'sheets', 'clock_warden.png'))
    s.resize((s.width * 4, s.height * 4), Image.NEAREST).save(os.path.join(ROOT, 'tools', 'preview', 'clock_warden_big.png'))
    bg = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
    north_rail_bg().save(os.path.join(bg, 'north_rail_background.png'))
    clockspire_bg().save(os.path.join(bg, 'clockspire_background.png'))
    stopped_tower_bg().save(os.path.join(bg, 'stopped_tower_background.png'))
    print('clock warden and three Chapter 3 battle backgrounds drawn')


if __name__ == '__main__':
    main()
