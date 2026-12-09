"""Japanese-town pieces for Kogane Crossing, drawn in the same chunky GBA style as Hopewell and Route 1.

Every function returns a transparent picture whose bottom edge sits on the object's footprint (like make_town's
objects), so make_kogane_art can place them with the shared draw_objects() code. Nothing here reads outside art.
"""
import math

from PIL import ImageDraw

import make_town as mt
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, draw_text, text_width

T = 32
INK = hexc('2a2238')
TILE = hexc('4c5670')            # kawara roof tiles (slate blue-grey)
TILE_D = hexc('343c52')
TILE_L = hexc('6c7896')
PLASTER = hexc('f4eedc')
TIMBER = hexc('5a3a26')
TIMBER_L = hexc('7a5236')
LATTICE = hexc('8a5a36')
VERMILION = hexc('d8442e')
VERMILION_D = hexc('a02c20')
VERMILION_L = hexc('f06a48')
STONE = hexc('a8a49a')
STONE_D = hexc('7c786e')
STONE_L = hexc('cac6bc')
SAKURA = hexc('f6b4c8')
SAKURA_D = hexc('d886a2')
SAKURA_L = hexc('fde0ea')


def _kawara(img, x, y, w, h, c=TILE, flare=6):
    """A curved Japanese tile roof seen from the front: rows of round tile ends, a dark ridge, upturned eave tips."""
    d = ImageDraw.Draw(img)
    cd, cl = shade(c, 0.72), shade(c, 1.28)
    # the roof face, slightly wider at the eaves than at the ridge
    d.polygon([(x + flare, y), (x + w - flare, y), (x + w, y + h), (x, y + h)], fill=c)
    # vertical tile channels
    for xx in range(x + 3, x + w - 2, 6):
        top_x = x + flare + (xx - x) * (w - 2 * flare) / w
        d.line([(top_x, y + 4), (xx, y + h - 3)], fill=cd)
        d.line([(top_x + 2, y + 4), (xx + 2, y + h - 3)], fill=cl)
    # horizontal courses
    for yy in range(y + 9, y + h - 4, 7):
        k = (yy - y) / h
        hline(d, int(x + flare * (1 - k)), yy, int(w - 2 * flare * (1 - k)), shade(c, 0.86))
    # the ridge with raised ends (onigawara)
    rect(d, x + flare - 3, y - 4, w - 2 * flare + 6, 6, TILE_D)
    hline(d, x + flare - 3, y - 4, w - 2 * flare + 6, shade(TILE_D, 1.4))
    rect(d, x + flare - 7, y - 9, 7, 10, TILE_D)
    rect(d, x + w - flare, y - 9, 7, 10, TILE_D)
    rect(d, x + flare - 6, y - 8, 2, 3, shade(TILE_D, 1.5))
    rect(d, x + w - flare + 1, y - 8, 2, 3, shade(TILE_D, 1.5))
    # eave line: round tile ends along the bottom, with upturned corners
    rect(d, x, y + h - 4, w, 4, cd)
    for xx in range(x + 2, x + w - 3, 6):
        ellipse(d, xx, y + h - 5, 5, 5, cl)
        d.point((xx + 2, y + h - 3), fill=cd)
    d.polygon([(x - 4, y + h - 8), (x + 6, y + h - 4), (x + 2, y + h)], fill=cd)
    d.polygon([(x + w + 4, y + h - 8), (x + w - 6, y + h - 4), (x + w - 2, y + h)], fill=cd)


def _noren(d, cx, top, c, emblem=None, panels=3, width=26):
    """The cloth curtain over a shop door: split panels with a white emblem."""
    pw = width // panels
    x0 = cx - width // 2
    for k in range(panels):
        rect(d, x0 + k * pw, top, pw - 1, 14, c)
        rect(d, x0 + k * pw, top + 11, pw - 1, 3, shade(c, 0.78))
        vline(d, x0 + k * pw + pw - 1, top, 14, shade(c, 0.6))
    hline(d, x0 - 1, top - 1, width + 2, TIMBER)
    if emblem is not None:
        ellipse(d, cx - 4, top + 3, 8, 8, emblem)
        ellipse(d, cx - 2, top + 5, 4, 4, c)


def _chochin(d, cx, y, c=hexc('e8503a')):
    """A paper lantern (it glows at night through the lights layer)."""
    vline(d, cx, y - 4, 4, INK)
    ellipse(d, cx - 5, y, 10, 13, c)
    rect(d, cx - 4, y, 8, 2, INK)
    rect(d, cx - 4, y + 11, 8, 2, INK)
    for yy in (y + 4, y + 7):
        hline(d, cx - 4, yy, 8, shade(c, 0.78))
    vline(d, cx - 2, y + 3, 6, shade(c, 1.3))


def machiya(b):
    """A two-storey Kogane townhouse: kawara roof, white plaster, dark timber frame and a wooden lattice front.

    spec keys: w, h (tiles), doors [col], over (px drawn above the footprint), roof_c, noren (colour) /
    sign (text) / sign_c, lantern, shop (open front with goods), balcony, plants, window cols.
    """
    w, h = b['w'] * T, b['h'] * T
    over = b.get('over', 26)
    img = new(w + 8, h + over)
    d = ImageDraw.Draw(img)
    ox = 4
    top = over
    wall_h = 2 * T + 6
    wall_y = top + h - wall_h
    roof_y = top + 10
    roof_h = wall_y - 24 - roof_y          # the plaster upper floor and its windows show under the eaves
    # plaster upper wall + timber frame
    rect(d, ox + 5, wall_y - 26, w - 10, wall_h + 22, b.get('plaster', PLASTER))
    for xx in range(ox + 5, ox + w - 5, T):
        vline(d, xx, wall_y - 26, wall_h + 22, TIMBER)
        vline(d, xx + 1, wall_y - 26, wall_h + 22, TIMBER_L)
    vline(d, ox + w - 6, wall_y - 26, wall_h + 22, TIMBER)
    hline(d, ox + 5, wall_y + 18, w - 10, TIMBER)
    hline(d, ox + 5, wall_y + 19, w - 10, TIMBER_L)
    # upper windows: square lattice
    for col in b.get('windows', [0.5, b['w'] - 1.5]):
        wx = ox + int(col * T + T // 2) - 9
        rect(d, wx, wall_y - 12, 18, 14, hexc('3a3040'))
        for k in range(1, 3):
            vline(d, wx + k * 6, wall_y - 12, 14, LATTICE)
        hline(d, wx, wall_y - 5, 18, LATTICE)
        d.rectangle([wx - 1, wall_y - 13, wx + 18, wall_y + 2], outline=TIMBER)
    # ground floor: lattice (koshi) front
    gy = wall_y + 20
    gh = top + h - 4 - gy
    lat = b.get('lattice', LATTICE)
    rect(d, ox + 6, gy, w - 12, gh, shade(lat, 0.62))
    for xx in range(ox + 7, ox + w - 7, 3):
        vline(d, xx, gy, gh, lat)
    hline(d, ox + 6, gy, w - 12, TIMBER)
    doors = b['doors']
    for dc in doors:
        cx = ox + dc * T + T // 2
        if b.get('shop'):
            rect(d, cx - 14, gy + 2, 28, gh - 2, hexc('6a4a34'))
            rect(d, cx - 14, gy + gh - 9, 28, 9, hexc('8a6440'))
        else:
            rect(d, cx - 11, gy + 1, 22, gh - 1, hexc('d8c8a0'))
            for k in (cx - 11, cx, cx + 10):
                vline(d, k, gy + 1, gh - 1, TIMBER)
            hline(d, cx - 11, gy + gh // 2, 22, TIMBER)
        if b.get('noren'):
            _noren(d, cx, gy + 1, b['noren'], emblem=PLASTER, width=30 if b.get('shop') else 26)
    if b.get('shop'):
        # goods on the open counter beside the door
        r = rng('goods', w, h)
        for k in range(6):
            gx = ox + 10 + k * ((w - 20) // 6)
            if any(abs(gx - (ox + dc * T + T // 2)) < 18 for dc in doors):
                continue
            col = [hexc('e8c040'), hexc('d85a3a'), hexc('6ab04a'), hexc('f0e8d0')][r.randint(0, 3)]
            ellipse(d, gx, top + h - 15, 9, 7, col)
            ellipse(d, gx + 2, top + h - 14, 3, 2, shade(col, 1.3))
    # base stones
    rect(d, ox + 4, top + h - 5, w - 8, 5, STONE_D)
    hline(d, ox + 4, top + h - 5, w - 8, STONE)
    for xx in range(ox + 8, ox + w - 6, 12):
        vline(d, xx, top + h - 4, 4, shade(STONE_D, 0.8))
    if b.get('balcony'):
        bx = ox + 10
        rect(d, bx, wall_y + 6, w - 20, 10, shade(TIMBER, 1.1))
        for xx in range(bx, bx + w - 20, 4):
            vline(d, xx, wall_y + 7, 8, TIMBER_L)
    # a small eave over the ground floor
    rect(d, ox + 2, gy - 6, w - 4, 5, shade(b.get('roof_c', TILE), 0.95))
    for xx in range(ox + 3, ox + w - 3, 5):
        d.point((xx, gy - 2), fill=shade(b.get('roof_c', TILE), 1.3))
    # the main roof
    _kawara(img, ox - 2, roof_y, w + 4, roof_h, b.get('roof_c', TILE))
    shade_strip = new(w, 4, (20, 16, 30, 60))
    img.alpha_composite(shade_strip, (ox, roof_y + roof_h))
    if b.get('sign'):
        tw = text_width(b['sign'])
        sx = ox + (doors[0] * T + T // 2 if doors else w // 2) - tw // 2 - 4
        sy = gy - 20
        rect(d, sx, sy, tw + 8, 11, b.get('sign_c', TIMBER))
        d.rectangle([sx, sy, sx + tw + 7, sy + 10], outline=INK)
        draw_text(img, sx + 4, sy + 3, b['sign'], hexc('fbf4e0'))
    if b.get('lantern', True):
        for dc in doors[:1]:
            _chochin(d, ox + dc * T + T // 2 + 19, gy - 2, b.get('lantern_c', hexc('e8503a')))
    if b.get('plants'):
        for dc in doors[:1]:
            for px in (ox + dc * T + T // 2 - 24, ox + dc * T + T // 2 + 18):
                rect(d, px, top + h - 12, 8, 8, hexc('9a6a44'))
                ellipse(d, px - 2, top + h - 20, 12, 10, hexc('4e9a3c'))
                ellipse(d, px, top + h - 19, 6, 5, hexc('7cc456'))
    out = outline(img, INK)
    return out


def shrine(b):
    """The Kogane shrine: vermilion pillars, white walls, a great curved roof, rope and an offering box."""
    w, h = b['w'] * T, b['h'] * T
    over = b.get('over', 40)
    img = new(w + 16, h + over)
    d = ImageDraw.Draw(img)
    ox, top = 8, over
    floor_y = top + h - 26
    # raised stone platform with steps in the middle
    rect(d, ox + 2, floor_y + 12, w - 4, 14, STONE)
    hline(d, ox + 2, floor_y + 12, w - 4, STONE_L)
    for k in range(3):
        rect(d, ox + w // 2 - 22 + k * 2, top + h - 12 + k * 4, 44 - k * 4, 4, shade(STONE, 1.0 - k * 0.06))
    # walls and pillars
    wall_top = top + h - 3 * T - 6
    rect(d, ox + 10, wall_top, w - 20, floor_y + 12 - wall_top, PLASTER)
    for k in range(5):
        px = ox + 10 + k * (w - 28) // 4
        rect(d, px, wall_top, 8, floor_y + 12 - wall_top, VERMILION)
        vline(d, px + 6, wall_top, floor_y + 12 - wall_top, VERMILION_D)
        vline(d, px + 1, wall_top, floor_y + 12 - wall_top, VERMILION_L)
    rect(d, ox + 10, wall_top + 8, w - 20, 5, VERMILION)
    # latticed doors between the middle pillars
    mx = ox + w // 2
    rect(d, mx - 28, wall_top + 18, 56, floor_y - wall_top - 6, hexc('6a4a30'))
    for xx in range(mx - 27, mx + 28, 4):
        vline(d, xx, wall_top + 18, floor_y - wall_top - 6, hexc('a87a4a'))
    for yy in range(wall_top + 22, floor_y + 12, 5):
        hline(d, mx - 28, yy, 56, hexc('a87a4a'))
    # offering box
    rect(d, mx - 16, floor_y + 2, 32, 12, hexc('7a4e2c'))
    for xx in range(mx - 14, mx + 15, 4):
        vline(d, xx, floor_y + 3, 6, hexc('3a2618'))
    hline(d, mx - 16, floor_y + 2, 32, hexc('a8764a'))
    # shimenawa rope with paper zigzags
    for xx in range(ox + 18, ox + w - 18):
        yy = wall_top + 14 + int(5 * math.sin((xx - ox - 18) / (w - 36) * math.pi))
        rect(d, xx, yy, 1, 4, hexc('e8d8a0'))
    for k in range(5):
        zx = ox + 30 + k * (w - 60) // 4
        zy = wall_top + 18 + int(5 * math.sin((zx - ox - 18) / (w - 36) * math.pi))
        d.polygon([(zx, zy), (zx + 5, zy + 4), (zx, zy + 8), (zx + 5, zy + 12)], outline=hexc('ffffff'))
    # the great roof
    roof_y = top + 6
    _kawara(img, ox - 6, roof_y, w + 12, wall_top - roof_y + 4, hexc('3e4a62'), flare=18)
    # gold ridge ornaments
    rect(d, ox + w // 2 - 6, roof_y - 10, 12, 6, hexc('e8c040'))
    rect(d, ox + w // 2 - 3, roof_y - 14, 6, 4, hexc('f8e070'))
    # bell rope
    vline(d, mx, wall_top + 2, 22, hexc('d84a3a'))
    ellipse(d, mx - 5, wall_top - 2, 10, 8, hexc('e8c040'))
    return outline(img, INK)


def pagoda(b):
    """A three-tier pagoda with a gold spire."""
    w, h = b['w'] * T, b['h'] * T
    over = b.get('over', 60)
    img = new(w + 20, h + over)
    d = ImageDraw.Draw(img)
    ox, top = 10, over
    base = top + h
    rect(d, ox + 6, base - 10, w - 12, 10, STONE)
    hline(d, ox + 6, base - 10, w - 12, STONE_L)
    tiers = 3
    tier_h = (h + over - 46) // tiers
    for k in range(tiers):
        tw = w - 18 - k * 14
        tx = ox + (w - tw) // 2
        ty = base - 10 - (k + 1) * tier_h
        # body
        rect(d, tx + 6, ty + 18, tw - 12, tier_h - 18, VERMILION)
        for px in range(tx + 8, tx + tw - 8, 10):
            vline(d, px, ty + 18, tier_h - 18, VERMILION_D)
        rect(d, tx + tw // 2 - 6, ty + 24, 12, tier_h - 26, hexc('5a3a26'))
        hline(d, tx + 6, ty + tier_h - 1, tw - 12, PLASTER)
        # roof
        _kawara(img, tx - 8, ty + 4, tw + 16, 16, hexc('3e4a62'), flare=10)
    # spire
    sx = ox + w // 2
    sy = base - 10 - tiers * tier_h
    vline(d, sx, sy - 34, 34, hexc('c8a030'))
    vline(d, sx + 1, sy - 34, 34, hexc('f0d060'))
    for k in range(5):
        ellipse(d, sx - 4, sy - 8 - k * 6, 10, 4, hexc('d8b040'))
    ellipse(d, sx - 3, sy - 42, 8, 8, hexc('f8e070'))
    return outline(img, INK)


def torii(wt=4):
    """A vermilion torii gate. The footprint is wt tiles wide: posts stand in the outer tiles, you walk under it."""
    w = wt * T
    img = new(w + 16, 3 * T + 22)
    d = ImageDraw.Draw(img)
    ox = 8
    hgt = img.height
    for px in (ox + 10, ox + w - 22):
        rect(d, px - 2, hgt - 8, 16, 8, hexc('2a2426'))
        rect(d, px, 26, 12, hgt - 34, VERMILION)
        vline(d, px + 10, 26, hgt - 34, VERMILION_D)
        vline(d, px + 1, 26, hgt - 34, VERMILION_L)
    # nuki (lower tie beam)
    rect(d, ox + 2, 38, w - 4, 8, VERMILION)
    hline(d, ox + 2, 45, w - 4, VERMILION_D)
    # gakuzuka (centre strut) with a small plaque
    rect(d, ox + w // 2 - 6, 20, 12, 18, hexc('2a2426'))
    rect(d, ox + w // 2 - 4, 22, 8, 12, hexc('e8c040'))
    # kasagi (top beam, curved, black cap)
    d.polygon([(0, 8), (w + 16, 8), (w + 10, 20), (6, 20)], fill=VERMILION)
    d.polygon([(0, 2), (w + 16, 2), (w + 13, 9), (3, 9)], fill=hexc('2a2426'))
    hline(d, 4, 10, w + 8, VERMILION_L)
    return outline(img, INK)


def stone_lantern():
    """A tōrō: a carved stone lantern about 1.5 tiles tall."""
    img = new(T, 54)
    d = ImageDraw.Draw(img)
    rect(d, 8, 48, 16, 6, STONE_D)
    rect(d, 13, 32, 6, 16, STONE)
    vline(d, 17, 32, 16, STONE_D)
    rect(d, 7, 28, 18, 5, STONE)
    rect(d, 9, 16, 14, 12, STONE)
    rect(d, 12, 19, 8, 6, hexc('ffe7a0'))
    vline(d, 15, 19, 6, STONE_D)
    d.polygon([(2, 16), (30, 16), (22, 7), (10, 7)], fill=STONE)
    hline(d, 2, 16, 28, STONE_D)
    hline(d, 10, 7, 12, STONE_L)
    rect(d, 14, 2, 4, 6, STONE)
    ellipse(d, 13, 0, 6, 4, STONE_L)
    return outline(img, INK)


def sakura(seed, w=2):
    """A cherry tree in bloom (2x2 footprint), with a few petals falling."""
    img = new(64, 80)
    d = ImageDraw.Draw(img)
    r = rng('sakura', seed)
    trunk = hexc('6a4434')
    rect(d, 27, 50, 10, 26, trunk)
    rect(d, 33, 50, 4, 26, shade(trunk, 0.7))
    d.line([(31, 54), (18, 36)], fill=trunk, width=4)
    d.line([(33, 52), (46, 34)], fill=trunk, width=4)
    rect(d, 22, 73, 20, 4, trunk)
    blobs = [(4, 10, 56, 46), (0, 22, 28, 26), (36, 20, 28, 26), (12, 0, 40, 26), (8, 30, 48, 22)]
    for bx, by, bw, bh in blobs:
        ellipse(d, bx, by, bw, bh, SAKURA_D)
    for bx, by, bw, bh in blobs:
        ellipse(d, bx + 1, by, bw - 3, bh - 4, SAKURA)
    for bx, by, bw, bh in [(12, 6, 22, 12), (6, 22, 14, 10), (32, 6, 16, 8), (40, 24, 12, 8)]:
        ellipse(d, bx, by, bw, bh, SAKURA_L)
    for _ in range(26):
        x0, y0 = r.randint(6, 56), r.randint(6, 48)
        d.point((x0, y0), fill=hexc('ffffff') if r.random() < 0.4 else SAKURA_D)
    for _ in range(5):
        x0, y0 = r.randint(4, 60), r.randint(56, 78)
        rect(d, x0, y0, 2, 1, SAKURA)
    return outline(img, hexc('6a3448'))


def bamboo(seed):
    """A clump of bamboo stalks (1 tile, about 2.5 tiles tall)."""
    img = new(T, 84)
    d = ImageDraw.Draw(img)
    r = rng('bamboo', seed)
    g, gd_, gl = hexc('6aa84a'), hexc('3e7a32'), hexc('9ad06a')
    for k in range(4):
        x = 3 + k * 7 + r.randint(-1, 1)
        top = r.randint(2, 20)
        rect(d, x, top, 4, 84 - top, g)
        vline(d, x + 3, top, 84 - top, gd_)
        vline(d, x, top, 84 - top, gl)
        for yy in range(top + 10, 84, r.randint(11, 15)):
            hline(d, x - 1, yy, 6, gd_)
        for _ in range(3):
            ly = r.randint(top, top + 30)
            d.polygon([(x + 2, ly), (x + 12, ly - 4), (x + 4, ly + 2)], fill=g)
            d.polygon([(x + 2, ly + 6), (x - 8, ly + 2), (x, ly + 8)], fill=gd_)
    return outline(img, hexc('24442c'))


def market_stall(seed, c=None):
    """A 2x2 market stall: striped cloth roof on poles, a counter piled with goods."""
    img = new(2 * T, 2 * T + 18)
    d = ImageDraw.Draw(img)
    r = rng('stall', seed)
    c = c or [hexc('d84a3a'), hexc('3a6ab0'), hexc('3a8a5a'), hexc('d89a2a')][r.randint(0, 3)]
    H_ = img.height
    for px in (4, 2 * T - 8):
        rect(d, px, 18, 4, H_ - 22, TIMBER)
    # counter
    rect(d, 2, H_ - 30, 2 * T - 4, 26, hexc('a8784a'))
    hline(d, 2, H_ - 30, 2 * T - 4, hexc('c89a64'))
    for xx in range(6, 2 * T - 6, 10):
        vline(d, xx, H_ - 26, 20, hexc('8a5e38'))
    goods = [hexc('e8c040'), hexc('d85a3a'), hexc('6ab04a'), hexc('f0e8d0'), hexc('8a6ad0'), hexc('f09040')]
    for k in range(5):
        gx = 6 + k * 11
        col = goods[r.randint(0, len(goods) - 1)]
        for j in range(3):
            ellipse(d, gx + (j % 2) * 3, H_ - 38 + j * -3, 8, 7, col)
            d.point((gx + 2 + (j % 2) * 3, H_ - 37 - j * 3), fill=shade(col, 1.4))
    # striped canopy
    for k in range(8):
        rect(d, k * 8, 6, 8, 16, c if k % 2 == 0 else hexc('f8f0e0'))
        d.pieslice([k * 8, 16, k * 8 + 7, 25], 0, 180, fill=c if k % 2 == 0 else hexc('f8f0e0'))
    hline(d, 0, 6, 2 * T, shade(c, 0.7))
    rect(d, 0, 2, 2 * T, 5, shade(c, 0.8))
    return outline(img, INK)


def well():
    img = new(T, 44)
    d = ImageDraw.Draw(img)
    ellipse(d, 2, 22, 28, 18, STONE_D)
    ellipse(d, 3, 20, 26, 16, STONE)
    ellipse(d, 7, 23, 18, 9, hexc('2a3448'))
    for px in (3, 26):
        rect(d, px, 4, 3, 26, TIMBER)
    d.polygon([(0, 6), (32, 6), (26, 0), (6, 0)], fill=TILE)
    hline(d, 4, 14, 24, TIMBER_L)
    rect(d, 13, 14, 6, 10, hexc('8a6a44'))
    return outline(img, INK)


def noticeboard():
    img = new(2 * T, 44)
    d = ImageDraw.Draw(img)
    for px in (6, 54):
        rect(d, px, 14, 4, 30, TIMBER)
    rect(d, 2, 10, 60, 22, hexc('c8a070'))
    d.rectangle([2, 10, 61, 31], outline=TIMBER)
    for k, col in enumerate([hexc('f8f4e8'), hexc('f8e8a0'), hexc('f8f4e8'), hexc('d8e8f8')]):
        rect(d, 6 + k * 14, 13 + (k % 2) * 3, 11, 13, col)
        hline(d, 8 + k * 14, 17 + (k % 2) * 3, 7, hexc('8a8a8a'))
        hline(d, 8 + k * 14, 20 + (k % 2) * 3, 6, hexc('8a8a8a'))
    d.polygon([(0, 10), (64, 10), (58, 4), (6, 4)], fill=TILE)
    return outline(img, INK)


def bench_jp():
    img = new(2 * T, T)
    d = ImageDraw.Draw(img)
    rect(d, 2, 12, 60, 8, hexc('b0824e'))
    hline(d, 2, 12, 60, hexc('d0a06a'))
    for xx in range(2, 62, 6):
        vline(d, xx, 13, 7, hexc('8a6038'))
    for px in (6, 52):
        rect(d, px, 20, 6, 10, TIMBER)
    # a red parasol cloth on the bench, like a tea house
    rect(d, 4, 10, 56, 3, hexc('d84a3a'))
    return outline(img, INK)


def lantern_post():
    """A wooden post with a hanging paper lantern (street light)."""
    img = new(T, 64)
    d = ImageDraw.Draw(img)
    rect(d, 13, 8, 5, 54, TIMBER)
    vline(d, 17, 8, 54, shade(TIMBER, 0.7))
    rect(d, 8, 60, 15, 4, STONE_D)
    rect(d, 13, 8, 14, 3, TIMBER)
    _chochin(d, 25, 14)
    return outline(img, INK)
