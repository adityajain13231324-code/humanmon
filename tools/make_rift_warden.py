"""The Rift Warden (Chapter 2 boss) and the Skysteps battle background, drawn in code.

The Rift Warden is the Ink Warden's cousin from the sky: a hooded shape of ink with a torn-open chest where the stars
of somewhere else show through, two shard-arms of broken island rock and a ring of stones orbiting it.

    python tools/make_rift_warden.py

Writes:
  assets/battle/sheets/rift_warden.png              384x256: 6 columns x 4 rows of 64x64 (idle, attack, hurt, defeat),
                                                    facing right, like every other battle sheet
  assets/battle/backgrounds/skysteps_background.png 640x360: the stone ring on the top island, the Rift in the sky
  tools/preview/rift_warden_big.png                 the sheet at 4x, for checking by eye
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = 64
INK, INK_L, INK_D = hexc('2a2350'), hexc('4a3e82'), hexc('161230')
VOID, VOID_L = hexc('10123a'), hexc('22205a')
RIFT, RIFT_L = hexc('5aa0e0'), hexc('bfe4ff')
STONE, STONE_D, STONE_L = hexc('9a968c'), hexc('5e5a52'), hexc('c4c0b4')
EYE = hexc('8ae0ff')


def frame(row, col):
    """One 64x64 frame. row: 0 idle, 1 attack, 2 hurt, 3 defeat. col: 0..5."""
    img = new(F, F)
    d = ImageDraw.Draw(img)
    t = col / 6.0
    bob = int(round(math.sin(t * math.tau) * 2))
    lean, open_ = 0, 0.0
    alpha = 255
    sink = 0
    if row == 1:                       # attack: wind up, lunge right, the chest tears wide open
        lean = [0, -3, -4, 6, 8, 3][col]
        open_ = [0.0, 0.2, 0.5, 1.0, 0.9, 0.3][col]
    elif row == 2:                     # hurt: knocked back, flickering
        lean = [-4, -6, -5, -3, -1, 0][col]
    elif row == 3:                     # defeat: the shape caves in and sinks, the stones fall away
        sink = [0, 4, 10, 18, 26, 34][col]
        alpha = [255, 235, 200, 150, 90, 40][col]
    cx, base = 30 + lean, 58 + sink
    top = 10 + bob + sink
    # orbiting stones behind the body (the back half of the orbit)
    stones = []
    for k in range(4):
        ang = (k / 4 + t * (0.5 if row != 3 else 0.1)) * math.tau
        sx = cx + math.cos(ang) * 24
        sy = top + 30 + math.sin(ang) * 7 + (sink * 0.6 if row == 3 else 0) + (k * 4 if row == 3 else 0)
        stones.append((math.sin(ang), sx, sy, k))
    for depth, sx, sy, k in sorted(stones):
        if depth < 0:
            _stone(d, sx, sy, k)
    # the hooded cloak: a round hood over narrow shoulders, flaring into a ragged hem that drifts
    sh = top + 15                                  # shoulder line
    cloak = [(cx - 10, sh)]
    for k in range(1, 7):
        a = k / 6
        cloak.append((cx - 10 - a * 11, sh + a * (base - sh)))
    for k in range(6):                             # tattered hem, the points shift a little each frame
        hx = cx - 21 + k * 8.4
        cloak.append((hx + 4, base - 5 + ((k + col) % 2) * 2))
        cloak.append((hx + 8, base + 2 - ((k + col) % 3)))
    for k in range(6, 0, -1):
        a = k / 6
        cloak.append((cx + 10 + a * 11, sh + a * (base - sh)))
    cloak.append((cx + 10, sh))
    d.polygon(cloak, fill=INK)
    for k in range(1, 6):                          # lit along the front (right) edge, a fold down the middle
        a = k / 6
        d.point((int(cx + 9 + a * 11), int(sh + a * (base - sh))), fill=INK_L)
        d.point((int(cx + 8 + a * 11), int(sh + a * (base - sh)) + 1), fill=INK_L)
        d.point((int(cx - 6 + a * 3), int(sh + 4 + a * (base - sh - 8))), fill=INK_D)
    ellipse(d, cx - 10, top, 21, 20, INK)          # the hood
    ellipse(d, cx - 1, top + 1, 9, 6, INK_L)       # light on the hood's crown
    ellipse(d, cx - 8, top + 3, 16, 15, INK)
    # the hood's opening and two eyes
    ellipse(d, cx - 3, top + 7, 13, 11, INK_D)
    eye = EYE if row != 2 or col % 2 == 0 else hexc('ffffff')
    if row == 3 and col >= 3:
        eye = hexc('5a6a8a')
    rect(d, cx + 1, top + 11, 3, 2, eye)
    rect(d, cx + 6, top + 11, 3, 2, eye)
    # the torn chest: a rift full of stars, wider when it attacks
    rw = 3 + int(5 * open_) + (1 if row == 0 and col in (2, 3) else 0)
    rpts = []
    for k in range(7):
        y = top + 22 + k * 4
        wob = [0, 2, -1, 3, -2, 1, 0][k]
        half = max(1, int(math.sin(k / 6 * math.pi) * rw))
        rpts.append((cx - half + wob + 2, y, cx + half + wob + 2))
    d.polygon([(a, y) for a, y, b in rpts] + [(b, y) for a, y, b in reversed(rpts)], fill=VOID)
    for (a, y, b) in rpts[1:-1]:
        d.point((a, y), fill=RIFT)
        d.point((b, y), fill=RIFT)
    for k in range(5):
        r = rng('wstar', row, col, k)
        d.point((cx + 1 + r.randint(-rw + 2, rw), top + 26 + r.randint(0, 16)), fill=RIFT_L)
    # shard arms: long splinters of island rock hanging from the shoulders, the front one reaching when it attacks
    for side in (-1, 1):
        reach = (open_ * 12 if side == 1 else open_ * 3)
        sx0, sy0 = cx + side * 11, sh + 2
        tipx, tipy = cx + side * (19 + reach), sh + 18 - int(open_ * 10 if side == 1 else 0)
        d.polygon([(sx0, sy0 - 2), (sx0 + side * 5, sy0 - 3), (tipx, tipy), (sx0 - side * 1, sy0 + 6)], fill=STONE_D)
        d.polygon([(sx0 + side * 1, sy0 - 2), (sx0 + side * 5, sy0 - 3), (tipx, tipy)], fill=STONE)
        d.point((int(sx0 + side * 3), int(sy0 - 2)), fill=STONE_L)
        d.point((int(sx0 + side * 4), int(sy0 - 3)), fill=hexc('6fbf54'))
    # front orbiting stones
    for depth, sx, sy, k in sorted(stones):
        if depth >= 0:
            _stone(d, sx, sy, k)
    if row == 1 and open_ >= 0.9:      # a burst of torn space in front of it
        for k in range(6):
            r = rng('burst', col, k)
            bx, by = cx + 24 + r.randint(0, 8), top + 24 + r.randint(-10, 14)
            d.line([(bx, by), (bx + r.randint(4, 9), by + r.randint(-3, 3))], fill=RIFT_L)
    img = outline(img)
    if row == 2 and col % 2 == 0:      # a white flash when hit
        px = img.load()
        for y in range(F):
            for x in range(F):
                c = px[x, y]
                if c[3] > 0:
                    px[x, y] = (min(255, c[0] + 120), min(255, c[1] + 120), min(255, c[2] + 120), c[3])
    if alpha < 255:
        a = img.getchannel('A').point(lambda v: v * alpha // 255)
        if row == 3 and col >= 3:
            g = img.convert('LA').convert('RGBA')
            img = Image.blend(img, g, 0.6)
        img.putalpha(a)
    return img


def _stone(d, sx, sy, k):
    s = [4, 3, 4, 3][k]
    d.polygon([(sx - s, sy), (sx - s + 2, sy - s + 1), (sx + s - 1, sy - s + 2), (sx + s, sy + 1), (sx + 1, sy + s - 1)], fill=STONE)
    hline(d, int(sx - s + 2), int(sy - s + 2), s, STONE_L)
    d.point((int(sx + 1), int(sy + s - 2)), fill=STONE_D)
    hline(d, int(sx - 1), int(sy - s), 3, hexc('6fbf54'))       # a tuft of grass still on top


def sheet():
    out = new(6 * F, 4 * F)
    for row in range(4):
        for col in range(6):
            out.alpha_composite(frame(row, col), (col * F, row * F))
    return out


def _puff_cloud(d, x, y, w, tones, seed):
    """A pixel cumulus cloud: a flat-bottomed heap of round puffs, lit from above."""
    light, mid, shadow = tones
    r = rng('puffbg', seed)
    puffs = []
    k = 0
    while k < w:
        rad = r.randint(10, 22)
        puffs.append((x + k, y - r.randint(0, 10), rad))
        k += rad
    for (px, py, rad) in puffs:
        ellipse(d, px - rad, py - rad + 6, rad * 2, rad * 2, shadow)
    for (px, py, rad) in puffs:
        ellipse(d, px - rad, py - rad + 2, rad * 2, rad * 2 - 4, mid)
    for (px, py, rad) in puffs:
        ellipse(d, px - rad + 3, py - rad, rad * 2 - 8, rad + 2, light)
    rect(d, x - 12, y + 8, w + 20, 8, shadow)


def _far_island(d, x, y, s, fade, sky, seed, house=False):
    """A floating island in the distance: grass top, a band of earth, a rocky underside with roots."""
    def f(c):
        return mix(c, sky, fade)
    r = rng('farisl', seed)
    under = [(x - s, y + 2), (x + s, y + 2)]
    k = s
    while k > -s:
        under.append((x + k, y + 2 + int((s - abs(k)) * 0.9) + r.randint(0, 5)))
        k -= max(3, s // 5)
    under.append((x - s, y + 2))
    d.polygon(under, fill=f(hexc('6a5c48')))
    d.polygon([(x - s // 2, y + 3), (x + s // 3, y + 3), (x, y + int(s * 0.8))], fill=f(hexc('8a7a64')))
    for kk in range(3):
        vline(d, x - s // 3 + kk * s // 3, y + 4, r.randint(4, s // 2 + 2), f(hexc('4a4034')))
    rect(d, x - s, y - 1, 2 * s, 4, f(hexc('7a5a3a')))
    ellipse(d, x - s - 2, y - 5, 2 * s + 4, 9, f(hexc('4f9a3c')))
    ellipse(d, x - s, y - 6, 2 * s, 6, f(hexc('6fbf54')))
    if house:
        rect(d, x - 5, y - 13, 10, 8, f(hexc('f2e8d4')))
        d.polygon([(x - 7, y - 13), (x, y - 19), (x + 7, y - 13)], fill=f(hexc('4a62b0')))
    elif s > 14:
        for tx in (x - s // 2, x + s // 3):
            d.polygon([(tx - 3, y - 4), (tx, y - 13), (tx + 3, y - 4)], fill=f(hexc('3f8a3c')))


def background():
    """640x360: the Skysteps' stone ring in front, the Rift torn open in the sky, islands and clouds behind."""
    Wp, Hp = 640, 360
    img = Image.new('RGBA', (Wp, Hp))
    d = ImageDraw.Draw(img)
    top, mid, bot = hexc('3a78c4'), hexc('86c0ea'), hexc('d6ecf6')
    for y in range(0, Hp, 3):
        f = y / Hp
        c = mix(top, mid, f / 0.45) if f < 0.45 else mix(mid, bot, min(1.0, (f - 0.45) / 0.3))
        rect(d, 0, y, Wp, 3, c)
    # high clouds
    _puff_cloud(d, 40, 70, 110, (hexc('ffffff'), hexc('e6f0f8'), hexc('b8d0e4')), 1)
    _puff_cloud(d, 540, 110, 80, (hexc('ffffff'), hexc('e6f0f8'), hexc('b8d0e4')), 2)
    _puff_cloud(d, 210, 150, 60, (hexc('f6fafc'), hexc('dde9f2'), hexc('b8d0e4')), 3)
    # snowy peaks far away, poking up through the cloud sea
    for (px, ph, pw) in ((60, 46, 70), (150, 30, 50), (560, 52, 80), (620, 34, 50)):
        base = 214
        d.polygon([(px - pw, base), (px, base - ph), (px + pw, base)], fill=mix(hexc('7c90b0'), mid, 0.45))
        d.polygon([(px - pw // 4, base - ph * 3 // 4), (px, base - ph), (px + pw // 4, base - ph * 3 // 4), (px + 3, base - ph * 2 // 3)],
                  fill=mix(hexc('f2f6fa'), mid, 0.3))
    # the Rift, big and to the right, glowing, with rocks being pulled toward it
    glow = new(Wp, Hp)
    gd = ImageDraw.Draw(glow)
    cx = 430
    pts_l, pts_r = [], []
    for k in range(15):
        y = 12 + k * 13
        r = rng('bgrift', k)
        half = 8 + int(math.sin(k / 14 * math.pi) * 54)
        wob = r.randint(-10, 10)
        pts_l.append((cx - half + wob, y))
        pts_r.append((cx + half // 2 + wob + 12, y))
    poly = pts_l + list(reversed(pts_r))
    gd.polygon(poly, fill=(120, 190, 255, 210))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(18)))
    d = ImageDraw.Draw(img)
    d.polygon(poly, fill=VOID)
    d.polygon([(x + (cx - x) * 0.35, y) for x, y in poly], fill=VOID_L)
    d.polygon([(x + (cx - x) * 0.7, y) for x, y in poly], fill=hexc('34307a'))
    for k in range(70):
        r = rng('bgstar', k)
        x, y = cx + r.randint(-44, 34), 18 + r.randint(0, 172)
        d.point((x, y), fill=RIFT_L if k % 4 else hexc('ffffff'))
        if k % 9 == 0:
            d.point((x + 1, y), fill=RIFT_L)
            d.point((x, y + 1), fill=RIFT_L)
    d.line(pts_l, fill=RIFT_L, width=2)
    d.line(pts_r, fill=RIFT_L, width=2)
    for k in range(9):                                   # debris drifting into the tear
        r = rng('debris', k)
        ang = r.uniform(0, math.tau)
        dist = r.randint(70, 130)
        x, y = cx + math.cos(ang) * dist, 110 + math.sin(ang) * dist * 0.6
        sz = r.randint(2, 5)
        d.polygon([(x - sz, y), (x, y - sz), (x + sz, y + 1), (x + 1, y + sz)], fill=hexc('8a7a64'))
        d.line([(x, y), (x + (cx - x) * 0.15, y + (110 - y) * 0.15)], fill=(220, 240, 255, 120))
    # far islands, fading with distance
    for k, (x, y, s, fade, house) in enumerate(((70, 120, 30, 0.45, True), (300, 70, 18, 0.55, False), (250, 168, 14, 0.6, False),
                                               (590, 150, 26, 0.5, False), (396, 54, 20, 0.35, False), (160, 196, 12, 0.65, False))):
        _far_island(d, x, y, s, fade, mid, k, house)
    # the cloud sea: rows of puffs, shadowed underneath, getting brighter toward you
    for row in range(5):
        y = 200 + row * 14
        tones = (hexc('fbfdfe'), hexc('e2edf4'), hexc('bccfdc')) if row % 2 == 0 else (hexc('f2f7fa'), hexc('d6e4ee'), hexc('b0c4d4'))
        for k in range(-20, Wp + 40, 46):
            r = rng('bgcl', row, k)
            _puff_cloud(d, k + r.randint(-12, 12), y, r.randint(36, 60), tones, row * 100 + k)
    # the near island: grass with bands and tufts
    d.polygon([(-10, 262), (180, 246), (470, 248), (650, 258), (650, 360), (-10, 360)], fill=hexc('5aae4c'))
    for y in range(262, 360, 10):
        for x in range(0, Wp, 4):
            r = rng('gband', x, y)
            if r.random() < 0.18:
                d.point((x, y + r.randint(0, 8)), fill=hexc('4a9a40'))
    for k in range(0, Wp, 5):
        r = rng('bggr', k)
        yy = 250 + r.randint(-3, 6) + (6 if 180 < k < 470 else 10)
        d.line([(k, yy), (k + r.randint(-2, 2), yy - r.randint(3, 8))], fill=hexc('3f8a3c'))
        if r.random() < 0.05:
            ellipse(d, k, yy + 6, 3, 3, [hexc('f2c84a'), hexc('ffffff'), hexc('e88aa0')][k % 3])
    hline(d, 0, 250, Wp, hexc('7ad25e'))
    # the stone ring floor: flagstones in rings, cracks with a faint blue glow, moss
    cx2, cy2, rx, ry = 320, 326, 250, 56
    ellipse(d, cx2 - rx - 4, cy2 - ry - 2, 2 * rx + 8, 2 * ry + 8, hexc('6a6862'))
    ellipse(d, cx2 - rx, cy2 - ry, 2 * rx, 2 * ry, hexc('a8a49c'))
    for ring in (0.72, 0.45, 0.2):
        d.ellipse([cx2 - rx * ring, cy2 - ry * ring, cx2 + rx * ring, cy2 + ry * ring], outline=hexc('8e8a82'), width=1)
    for ang in range(0, 360, 20):
        a = math.radians(ang)
        for (r0, r1) in ((0.2, 0.45), (0.45, 0.72), (0.72, 1.0)):
            off = 0.17 if r0 == 0.45 else 0.0
            x0 = cx2 + math.cos(a + off) * rx * r0
            y0 = cy2 + math.sin(a + off) * ry * r0
            x1 = cx2 + math.cos(a + off) * rx * r1
            y1 = cy2 + math.sin(a + off) * ry * r1
            d.line([(x0, y0), (x1, y1)], fill=hexc('8e8a82'))
    for k in range(40):
        r = rng('flag_hl', k)
        x, y = cx2 + r.randint(-rx + 20, rx - 20), cy2 + r.randint(-ry + 8, ry - 4)
        hline(d, x, y, r.randint(4, 10), hexc('bcb8ae'))
    for k in range(12):
        r = rng('bgcrack', k)
        x0, y0 = r.randint(130, 510), r.randint(288, 352)
        pts = [(x0, y0), (x0 + r.randint(-30, 30), y0 + r.randint(-8, 8)), (x0 + r.randint(-40, 40), y0 + r.randint(-10, 12))]
        d.line(pts, fill=hexc('5aa0e0'), width=2)
        d.line(pts, fill=hexc('4a4844'), width=1)
    for k in range(10):
        r = rng('moss', k)
        x, y = cx2 + r.randint(-rx + 10, rx - 30), cy2 + r.randint(-ry + 6, ry - 8)
        ellipse(d, x, y, r.randint(8, 18), 5, hexc('6a9a48'))
    # standing stones with moss caps and glowing runes
    for (x, h) in ((22, 104), (142, 74), (514, 78), (600, 108)):
        base = 292
        body = [(x, base), (x + 3, base - h + 8), (x + 12, base - h), (x + 26, base - h + 4), (x + 32, base - h + 14), (x + 34, base)]
        d.polygon([(px + 3, py + 3) for px, py in body], fill=hexc('3a3a38'))
        d.polygon(body, fill=hexc('8e8c88'))
        d.polygon([(x + 3, base - h + 8), (x + 12, base - h), (x + 16, base), (x, base)], fill=hexc('aeaca6'))
        vline(d, x + 25, base - h + 10, h - 12, hexc('6a6862'))
        ellipse(d, x + 2, base - h - 3, 30, 12, hexc('4f8a3c'))
        ellipse(d, x + 5, base - h - 4, 22, 7, hexc('6fae54'))
        for k in range(4):
            yy = base - h + 22 + k * (h - 34) // 4
            hline(d, x + 9, yy, 14, hexc('8ac8ff'))
            hline(d, x + 9, yy + 1, 14, hexc('5aa0e0'))
        ellipse(d, x - 6, base - 4, 46, 10, (30, 50, 30, 90))
    # prayer flags across both top corners
    for (x0, x1, y0, sag, seed) in ((0, 250, 34, 22, 0), (470, 640, 46, 16, 2)):
        n = (x1 - x0) // 14
        pts = [(x0 + k * 14, y0 + int(math.sin(k / max(1, n) * math.pi) * sag)) for k in range(n + 1)]
        d.line(pts, fill=hexc('6e5a3a'))
        for k, (x, y) in enumerate(pts[1:-1]):
            c = [hexc('e84a3a'), hexc('f2c84a'), hexc('4a9ae8'), hexc('5ab85a'), hexc('f6f2e8')][(k + seed) % 5]
            d.polygon([(x - 4, y + 1), (x + 4, y + 1), (x + 4, y + 11), (x, y + 9), (x - 4, y + 11)], fill=c)
            vline(d, x - 4, y + 1, 10, shade(c, 0.75))
    # foreground grass framing the bottom corners
    for k in range(0, 120, 3):
        r = rng('fgl', k)
        d.line([(k, 360), (k + r.randint(-3, 3), 360 - r.randint(10, 26))], fill=hexc('3a7a34'))
        d.line([(Wp - k, 360), (Wp - k + r.randint(-3, 3), 360 - r.randint(10, 26))], fill=hexc('3a7a34'))
    return img.convert('RGB')


def main():
    s = sheet()
    out = os.path.join(ROOT, 'assets', 'battle', 'sheets', 'rift_warden.png')
    s.save(out)
    s.resize((s.width * 4, s.height * 4), Image.NEAREST).save(os.path.join(ROOT, 'tools', 'preview', 'rift_warden_big.png'))
    background().save(os.path.join(ROOT, 'assets', 'battle', 'backgrounds', 'skysteps_background.png'))
    print('rift warden and skysteps background drawn')


if __name__ == '__main__':
    main()
