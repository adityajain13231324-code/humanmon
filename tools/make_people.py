"""Draws the overworld people and the Blot as original pixel art (no outside files).

Each person sheet is 96x192: 3 columns (stand, step A, step B) x 4 rows (down, up, left, right),
every frame 32x48 with the feet at the bottom. Run:  python tools/make_people.py
Writes assets/overworld/people/<id>.png and assets/overworld/blot.png.
"""
import os
from PIL import ImageDraw
from pixelart import hexc, shade, new, outline, paste, rect, ellipse, mix
import apply_hand_fixes   # pixel fixes made by hand (tools/hand_fixes.json) go back in after a remake

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'overworld', 'people')
FW, FH = 32, 48
DIRS = ['down', 'up', 'left', 'right']

SKIN = {'light': hexc('f8d0a8'), 'tan': hexc('e0a878'), 'brown': hexc('b07850'), 'dark': hexc('7a5034')}


def oc(c):
    """Outline color for a part: a dark, slightly blue version of it."""
    return mix(shade(c, 0.35), hexc('282038'), 0.45)


def layer():
    img = new(FW, FH)
    return img, ImageDraw.Draw(img)


def shaded_rect(d, x, y, w, h, c, side='right'):
    rect(d, x, y, w, h, c)
    if side == 'right':
        rect(d, x + w - 2, y, 2, h, shade(c, 0.82))
    elif side == 'left':
        rect(d, x, y, 2, h, shade(c, 0.82))
    rect(d, x, y, w, 1, shade(c, 1.12))


# ------------------------------------------------------------------ body parts

def legs(p, dir_, frame, by):
    img, d = layer()
    pants, shoes = p['bottom'], p['shoes']
    short = p.get('shorts', False)
    skin = p['skin']
    top_y = 36 + by
    if dir_ in ('down', 'up'):
        lifts = {0: (0, 0), 1: (-2, 0), 2: (0, -2)}[frame]
        for i, x in enumerate((11, 17)):
            lift = lifts[i]
            leg_h = 7 + lift
            rect(d, x + 1, top_y, 4, leg_h, pants)
            if short:
                rect(d, x + 1, top_y + 3, 4, leg_h - 3, skin)
            rect(d, x + (1 if i == 0 else 3), top_y, 1, leg_h, shade(pants, 0.8))
            sy = top_y + leg_h
            rect(d, x, sy, 6, 3, shoes)
            rect(d, x, sy, 6, 1, shade(shoes, 1.25))
    else:
        if frame == 0:
            pos = [(14, 0), (16, 0)]
        elif frame == 1:
            pos = [(11, -1), (18, 0)]
        else:
            pos = [(13, 0), (16, -1)]
        for i, (x, lift) in enumerate(pos):
            c = pants if i == 0 else shade(pants, 0.85)
            leg_h = 7 + lift
            rect(d, x, top_y, 4, leg_h, c)
            if short:
                rect(d, x, top_y + 3, 4, leg_h - 3, skin if i == 0 else shade(skin, 0.9))
            sy = top_y + leg_h
            rect(d, x - 2, sy, 6, 3, shoes if i == 0 else shade(shoes, 0.85))
            rect(d, x - 2, sy, 6, 1, shade(shoes, 1.25))
    if dir_ == 'right':
        img = img.transpose(0)
    return img


def torso(p, dir_, by):
    img, d = layer()
    c = p['top']
    style = p.get('style', 'shirt')
    y = 23 + by
    if dir_ in ('down', 'up'):
        x, w = 10, 12
    else:
        x, w = 12, 9
    h = 14
    if style in ('coat',):
        h = 18
    shaded_rect(d, x, y, w, h, c)
    rect(d, x + 1, y, w - 2, 1, shade(c, 1.15))
    if style == 'dress':
        # skirt flares out
        sk = p.get('skirt', c)
        for i in range(7):
            rect(d, x - (i // 3) - (1 if dir_ in ('down', 'up') else 0), y + 9 + i, w + 2 * (i // 3) + (2 if dir_ in ('down', 'up') else 0), 1, sk)
        rect(d, x + w - 2, y + 9, 2, 7, shade(sk, 0.82))
    if dir_ == 'down':
        if style == 'coat':
            rect(d, x + 4, y, 4, 9, p.get('inner', hexc('7088c0')))
            if p.get('tie'):
                rect(d, x + 5, y + 1, 2, 7, p['tie'])
            rect(d, x + 5, y + 9, 1, 9, shade(c, 0.8))
        elif style == 'hoodie':
            rect(d, x + 2, y + 9, 8, 3, shade(c, 0.88))   # pocket
            rect(d, x + 4, y + 1, 1, 4, hexc('f0f0f0'))   # strings
            rect(d, x + 7, y + 1, 1, 4, hexc('f0f0f0'))
            if p.get('emblem'):
                e = p['emblem']
                for (ex, ey) in [(6, 4), (5, 5), (6, 5), (7, 5), (6, 6), (4, 5), (8, 5)]:
                    d.point((x + ex - 1 + 1, y + ey), fill=e)
        elif style == 'suit':
            rect(d, x + 4, y, 4, 7, hexc('f0f0f0'))
            rect(d, x + 5, y + 1, 2, 7, p.get('tie', hexc('c83030')))
        elif p.get('tie'):
            rect(d, x + 5, y + 1, 2, 8, p['tie'])
        if p.get('apron'):
            ap = p['apron']
            rect(d, x + 2, y + 4, 8, 10 if style != 'dress' else 12, ap)
            rect(d, x + 3, y + 2, 1, 2, ap)
            rect(d, x + 8, y + 2, 1, 2, ap)
        if p.get('badge'):
            rect(d, x + 2, y + 3, 2, 2, p['badge'])
        if p.get('belt'):
            rect(d, x, y + 12, w, 1, p['belt'])
    elif dir_ == 'up':
        if style == 'hoodie':
            rect(d, x + 2, y, 8, 4, shade(c, 0.85))   # hood on the back
        if p.get('apron'):
            rect(d, x + 5, y + 7, 2, 1, p['apron'])
    else:
        if p.get('apron'):
            rect(d, x, y + 4, 3, 10, p['apron'])
        if style == 'coat':
            rect(d, x, y, 2, 7, p.get('inner', hexc('7088c0')))
    if dir_ == 'right':
        img = img.transpose(0)
    return img


def arms(p, dir_, frame, by, front=True):
    img, d = layer()
    sleeve = p.get('sleeve', p['top'])
    skin = p['skin']
    y = 24 + by
    glove = p.get('gauntlet')
    if dir_ in ('down', 'up'):
        swing = {0: (0, 0), 1: (1, -1), 2: (-1, 1)}[frame]
        for i, x in enumerate((7, 22)):
            s = swing[i]
            rect(d, x, y + max(0, -s), 3, 9, sleeve)
            rect(d, x + (0 if i == 0 else 2), y, 1, 9, shade(sleeve, 0.8))
            hy = y + 9 + s
            hand = skin
            # the gauntlet is on the right hand: screen-left when facing down, screen-right facing up
            is_right_hand = (i == 0) if dir_ == 'down' else (i == 1)
            if glove and is_right_hand:
                rect(d, x - 1, hy - 1, 5, 4, glove)
                rect(d, x - 1, hy - 1, 5, 1, shade(glove, 1.3))
                d.point((x + 1, hy + 1), fill=hexc('e04040'))
            else:
                rect(d, x, hy, 3, 3, hand)
    else:
        swing = {0: 0, 1: 2, 2: -2}[frame]
        if front:
            x = 15 + swing
            rect(d, x, y, 3, 9, sleeve)
            rect(d, x + 2, y, 1, 9, shade(sleeve, 0.8))
            if glove:
                rect(d, x - 1, y + 8, 5, 4, glove)
                rect(d, x - 1, y + 8, 5, 1, shade(glove, 1.3))
                d.point((x + 1, y + 10), fill=hexc('e04040'))
            else:
                rect(d, x, y + 9, 3, 3, skin)
        else:
            x = 15 - swing
            rect(d, x, y, 3, 8, shade(sleeve, 0.8))
            rect(d, x, y + 8, 3, 3, shade(skin, 0.85))
    if dir_ == 'right':
        img = img.transpose(0)
    return img


def head(p, dir_, by):
    img, d = layer()
    skin = p['skin']
    hair = p['hair']
    hs = p.get('hair_style', 'short')
    y0 = 4 + by
    side = dir_ in ('left', 'right')
    hx, hw = (8, 16) if side else (7, 18)
    # neck
    rect(d, 14, y0 + 18, 4, 3, shade(skin, 0.85))
    # head shape
    ellipse(d, hx, y0 + 1, hw, 19, skin)
    rect(d, hx + hw - 3, y0 + 6, 2, 10, shade(skin, 0.9))
    hl, hd = shade(hair, 1.25), shade(hair, 0.78)
    if hs == 'bald':
        # grey hair only around the sides and back
        if dir_ == 'down':
            rect(d, hx, y0 + 7, 3, 7, hair)
            rect(d, hx + hw - 3, y0 + 7, 3, 7, hair)
            d.point((hx + 6, y0 + 4), fill=shade(skin, 1.2))
            rect(d, hx + 6, y0 + 3, 3, 1, shade(skin, 1.25))
        elif dir_ == 'up':
            rect(d, hx, y0 + 8, hw, 8, hair)
            rect(d, hx + 2, y0 + 15, hw - 4, 2, hd)
        else:
            rect(d, hx + 7, y0 + 7, 9, 8, hair)
    else:
        if dir_ == 'up':
            ellipse(d, hx, y0, hw, 19 if hs in ('long', 'bun') else 17, hair)
            rect(d, hx + 3, y0 + 3, hw - 8, 2, hl)
            if hs == 'long':
                rect(d, hx + 1, y0 + 12, hw - 2, 12, hair)
                rect(d, hx + hw - 4, y0 + 12, 2, 12, hd)
            if hs == 'bun':
                ellipse(d, hx + 5, y0 - 3, 8, 7, hair)
                rect(d, hx + 7, y0 - 2, 3, 1, hl)
            if hs == 'spiky':
                for sx in range(hx + 1, hx + hw - 1, 4):
                    d.polygon([(sx, y0 + 3), (sx + 2, y0 - 2), (sx + 4, y0 + 3)], fill=hair)
        elif dir_ == 'down':
            ellipse(d, hx, y0, hw, 13, hair)
            rect(d, hx, y0 + 6, 3, 9 if hs != 'long' else 18, hair)
            rect(d, hx + hw - 3, y0 + 6, 3, 9 if hs != 'long' else 18, hair)
            # bangs
            for bx in range(hx + 3, hx + hw - 3, 3):
                d.polygon([(bx, y0 + 10), (bx + 3, y0 + 10), (bx + 1, y0 + 13)], fill=hair)
            rect(d, hx + 3, y0 + 2, hw - 9, 2, hl)
            rect(d, hx + hw - 4, y0 + 5, 2, 5, hd)
            if hs == 'spiky':
                for sx in range(hx, hx + hw - 2, 4):
                    d.polygon([(sx, y0 + 4), (sx + 2, y0 - 2), (sx + 5, y0 + 4)], fill=hair)
                d.polygon([(hx - 1, y0 + 8), (hx + 2, y0 + 5), (hx + 2, y0 + 10)], fill=hair)
                d.polygon([(hx + hw, y0 + 8), (hx + hw - 3, y0 + 5), (hx + hw - 3, y0 + 10)], fill=hair)
            if hs == 'bun':
                ellipse(d, hx + 5, y0 - 4, 8, 7, hair)
                rect(d, hx + 7, y0 - 3, 3, 1, hl)
            if hs == 'neat':
                rect(d, hx + 2, y0 + 9, hw - 4, 2, hair)
        else:  # left (right is mirrored)
            ellipse(d, hx + 1, y0, hw, 13, hair)
            rect(d, hx + 7, y0 + 5, hw - 7, 11 if hs != 'long' else 19, hair)
            rect(d, hx + 2, y0 + 7, 3, 4, hair)   # fringe over the forehead
            rect(d, hx + 5, y0 + 2, 6, 2, hl)
            rect(d, hx + hw - 2, y0 + 5, 2, 9, hd)
            if hs == 'spiky':
                for sx in range(hx + 2, hx + hw, 4):
                    d.polygon([(sx, y0 + 4), (sx + 3, y0 - 2), (sx + 5, y0 + 4)], fill=hair)
                d.polygon([(hx + hw - 1, y0 + 6), (hx + hw + 3, y0 + 4), (hx + hw - 1, y0 + 11)], fill=hair)
            if hs == 'bun':
                ellipse(d, hx + 10, y0 - 2, 8, 7, hair)
            if hs == 'long':
                rect(d, hx + 9, y0 + 16, hw - 9, 8, hair)
    # ears
    if side:
        rect(d, hx + 6, y0 + 11, 2, 3, shade(skin, 0.85))
    # face
    eye = hexc('282030')
    if dir_ == 'down':
        for ex in (hx + 4, hx + hw - 6):
            rect(d, ex, y0 + 11, 2, 4, eye)
            d.point((ex, y0 + 11), fill=hexc('ffffff'))
        rect(d, hx + 3, y0 + 15, 2, 1, mix(skin, hexc('f08080'), 0.5))
        rect(d, hx + hw - 5, y0 + 15, 2, 1, mix(skin, hexc('f08080'), 0.5))
        rect(d, hx + hw // 2 - 1, y0 + 17, 2, 1, shade(skin, 0.7))
        if p.get('mustache'):
            rect(d, hx + hw // 2 - 3, y0 + 16, 6, 2, p['hair'])
        if p.get('glasses'):
            g = hexc('404050')
            for ex in (hx + 3, hx + hw - 7):
                d.rectangle([ex, y0 + 10, ex + 3, y0 + 14], outline=g)
            rect(d, hx + 7, y0 + 11, hw - 14, 1, g)
    elif side:
        ex = hx + 2
        rect(d, ex, y0 + 11, 2, 4, eye)
        d.point((ex, y0 + 11), fill=hexc('ffffff'))
        d.point((hx - 1, y0 + 13), fill=skin)   # nose
        d.point((hx, y0 + 13), fill=skin)
        rect(d, hx + 1, y0 + 16, 2, 1, shade(skin, 0.7))
        rect(d, ex + 2, y0 + 15, 2, 1, mix(skin, hexc('f08080'), 0.5))
        if p.get('mustache'):
            rect(d, hx - 1, y0 + 15, 4, 2, p['hair'])
        if p.get('glasses'):
            g = hexc('404050')
            d.rectangle([ex - 1, y0 + 10, ex + 2, y0 + 14], outline=g)
            rect(d, ex + 3, y0 + 11, 5, 1, g)
    # hero extras: a full mask with big white eye lenses, a beard, a face tattoo
    if p.get('mask'):
        web = shade(skin, 0.6)
        lens = [((hx + 2, y0 + 9), (hx + 7, y0 + 11), (hx + 7, y0 + 14), (hx + 3, y0 + 13)),
                ((hx + hw - 2, y0 + 9), (hx + hw - 7, y0 + 11), (hx + hw - 7, y0 + 14), (hx + hw - 3, y0 + 13))]
        rect(d, hx + 2, y0 + 15, hw - 4, 4, skin)          # no mouth or cheeks on a mask
        if dir_ == 'down':
            for poly in lens:
                d.polygon(poly, fill=hexc('f8f8ff'), outline=hexc('18141c'))
            for k in range(3):
                d.line([(hx + hw // 2, y0 + 2), (hx + 2 + k * (hw - 4) // 2, y0 + 18)], fill=web)
        elif side:
            rect(d, hx, y0 + 15, 6, 4, skin)
            d.polygon([(hx, y0 + 9), (hx + 5, y0 + 11), (hx + 5, y0 + 14), (hx + 1, y0 + 13)],
                      fill=hexc('f8f8ff'), outline=hexc('18141c'))
            d.line([(hx + 8, y0 + 2), (hx + 8, y0 + 18)], fill=web)
        else:
            for k in range(3):
                d.line([(hx + hw // 2, y0 + 2), (hx + 2 + k * (hw - 4) // 2, y0 + 18)], fill=web)
    if p.get('beard'):
        bc = p['beard']
        if dir_ == 'down':
            d.polygon([(hx + 2, y0 + 14), (hx + hw - 2, y0 + 14), (hx + hw - 4, y0 + 20), (hx + hw // 2, y0 + 22),
                       (hx + 4, y0 + 20)], fill=bc)
            rect(d, hx + hw // 2 - 2, y0 + 16, 4, 1, shade(skin, 0.6))
        elif side:
            d.polygon([(hx - 1, y0 + 14), (hx + 6, y0 + 14), (hx + 6, y0 + 19), (hx + 1, y0 + 21)], fill=bc)
    if p.get('tattoo'):
        tc = p['tattoo']
        if dir_ == 'down':
            rect(d, hx + 4, y0 + 1, 3, 9, tc)
            rect(d, hx + 3, y0 + 9, 2, 6, tc)
        elif dir_ == 'up':
            rect(d, hx + 4, y0 + 1, 3, 16, tc)
        else:
            rect(d, hx + 4, y0 + 1, 3, 9, tc)
            rect(d, hx + 3, y0 + 9, 2, 5, tc)
    # hats
    hat = p.get('hat')
    if hat:
        hc = p['hat_color']
        if dir_ == 'down':
            ellipse(d, hx + 1, y0 - 2, hw - 2, 11, hc)
            rect(d, hx + 1, y0 + 5, hw - 2, 2, shade(hc, 0.8))
            if hat == 'cap':
                rect(d, hx + 3, y0 + 7, hw - 6, 2, shade(hc, 0.7))
            if hat == 'bucket':
                rect(d, hx - 1, y0 + 6, hw + 2, 2, shade(hc, 0.85))
            if hat == 'headband':
                pass
        elif dir_ == 'up':
            ellipse(d, hx + 1, y0 - 2, hw - 2, 11, hc)
            if hat == 'bucket':
                rect(d, hx - 1, y0 + 6, hw + 2, 2, shade(hc, 0.85))
        else:
            ellipse(d, hx + 2, y0 - 2, hw - 2, 11, hc)
            if hat == 'cap':
                rect(d, hx - 3, y0 + 6, 8, 2, shade(hc, 0.75))
            if hat == 'bucket':
                rect(d, hx, y0 + 6, hw + 3, 2, shade(hc, 0.85))
        if hat == 'headband':
            img2, d2 = img, d
    if p.get('headband'):
        rect(d, hx + 1, y0 + 7, hw - 2, 2, p['headband'])
    if dir_ == 'right':
        img = img.transpose(0)
    return img


def frame(p, dir_, f):
    by = 3 if p.get('kid') else 0
    bob = -1 if f in (1, 2) and dir_ in ('down', 'up') else 0
    canvas = new(FW, FH)
    parts = []
    if dir_ in ('left', 'right'):
        parts.append((arms(p, dir_, f, by + bob, front=False), shade(p.get('sleeve', p['top']), 0.8)))
    parts.append((legs(p, dir_, f, by), p['bottom']))
    parts.append((torso(p, dir_, by + bob), p['top']))
    if dir_ in ('left', 'right'):
        parts.append((arms(p, dir_, f, by + bob, front=True), p.get('sleeve', p['top'])))
    else:
        parts.append((arms(p, dir_, f, by + bob), p.get('sleeve', p['top'])))
    parts.append((head(p, dir_, by + bob), p['hair']))
    for img, c in parts:
        paste(canvas, outline(img, oc(c)), 0, 0)
    return canvas


def sheet(p):
    s = new(FW * 3, FH * 4)
    for r, dir_ in enumerate(DIRS):
        for c in range(3):
            paste(s, frame(p, dir_, c), c * FW, r * FH)
    return s


# ------------------------------------------------------------------ the cast

GAUNTLET = hexc('f0c030')

PEOPLE = {
    'player': dict(skin=SKIN['light'], hair=hexc('6a4028'), hair_style='spiky', top=hexc('3c78d8'), style='hoodie',
                   emblem=hexc('ffe060'), bottom=hexc('34405c'), shoes=hexc('d84040'), gauntlet=GAUNTLET),
    'player_plain': dict(skin=SKIN['light'], hair=hexc('6a4028'), hair_style='spiky', top=hexc('3c78d8'), style='hoodie',
                         emblem=hexc('ffe060'), bottom=hexc('34405c'), shoes=hexc('d84040')),
    'mom': dict(skin=SKIN['light'], hair=hexc('8a5030'), hair_style='long', top=hexc('e888a0'), style='dress',
                skirt=hexc('6878c8'), apron=hexc('fff8f0'), bottom=hexc('6878c8'), shoes=hexc('804838')),
    'hale': dict(skin=SKIN['tan'], hair=hexc('c8c8d0'), hair_style='neat', top=hexc('f4f4f0'), style='coat',
                 inner=hexc('5878b0'), tie=hexc('c84040'), glasses=True, bottom=hexc('6a5040'), shoes=hexc('403028')),
    'ranger': dict(skin=SKIN['brown'], hair=hexc('282020'), hair_style='short', top=hexc('5a8a48'), style='shirt',
                   badge=hexc('f0d040'), belt=hexc('5a4028'), bottom=hexc('c8b088'), shoes=hexc('4a3828'),
                   hat='cap', hat_color=hexc('3e6a34')),
    'grandpa': dict(skin=SKIN['light'], hair=hexc('d8d8d8'), hair_style='bald', mustache=True, top=hexc('a07048'),
                    style='shirt', sleeve=hexc('e8e0c8'), bottom=hexc('707888'), shoes=hexc('403830')),
    'girl': dict(skin=SKIN['tan'], hair=hexc('2a2028'), hair_style='long', top=hexc('f09838'), style='dress',
                 skirt=hexc('f09838'), bottom=hexc('f09838'), shoes=hexc('a04060'), headband=hexc('f04878')),
    'kid': dict(skin=SKIN['light'], hair=hexc('d89040'), hair_style='short', top=hexc('f0d040'), style='shirt',
                bottom=hexc('4878c0'), shorts=True, shoes=hexc('f0f0f0'), hat='cap', hat_color=hexc('e04040'), kid=True),
    'clerk': dict(skin=SKIN['brown'], hair=hexc('3a2818'), hair_style='short', top=hexc('f4f4f4'), style='shirt',
                  apron=hexc('48a060'), bottom=hexc('404858'), shoes=hexc('282828')),
    'lady': dict(skin=SKIN['light'], hair=hexc('f0d070'), hair_style='bun', top=hexc('9060c0'), style='dress',
                 skirt=hexc('9060c0'), bottom=hexc('9060c0'), shoes=hexc('402848')),
    'fisher': dict(skin=SKIN['tan'], hair=hexc('5a4030'), hair_style='short', top=hexc('8a9050'), style='shirt',
                   sleeve=hexc('d8d0b0'), bottom=hexc('4060a0'), shoes=hexc('383838'), hat='bucket', hat_color=hexc('c8b880')),
    'student': dict(skin=SKIN['dark'], hair=hexc('1c1418'), hair_style='short', top=hexc('2c3868'), style='shirt',
                    tie=hexc('d03838'), bottom=hexc('2c3868'), shoes=hexc('282020')),
    'librarian': dict(skin=SKIN['light'], hair=hexc('a84828'), hair_style='bun', top=hexc('3a9890'), style='dress',
                      skirt=hexc('6a5848'), glasses=True, bottom=hexc('6a5848'), shoes=hexc('3a2820')),
    'mayor': dict(skin=SKIN['tan'], hair=hexc('a0a0a8'), hair_style='neat', mustache=True, top=hexc('343848'), style='suit',
                  tie=hexc('c03040'), bottom=hexc('343848'), shoes=hexc('201818')),
    'jogger': dict(skin=SKIN['brown'], hair=hexc('2a1a10'), hair_style='short', top=hexc('e04848'), style='shirt',
                   bottom=hexc('282830'), shorts=True, shoes=hexc('48b0e0'), headband=hexc('f8f8f8')),
    # indoor people (M5)
    'nurse': dict(skin=SKIN['light'], hair=hexc('734634'), hair_style='bun', top=hexc('f8f8f8'), style='dress',
                  skirt=hexc('f0a0b8'), apron=hexc('ffffff'), bottom=hexc('f0a0b8'), shoes=hexc('f8f8f8'), headband=hexc('f05878')),
    'aide': dict(skin=SKIN['brown'], hair=hexc('201410'), hair_style='spiky', top=hexc('f4f4f0'), style='coat',
                 inner=hexc('48a060'), glasses=True, bottom=hexc('3a4050'), shoes=hexc('2a2a2a')),
    'shopper': dict(skin=SKIN['tan'], hair=hexc('7a4a28'), hair_style='long', top=hexc('48a0d0'), style='shirt',
                    bottom=hexc('d8c098'), shoes=hexc('7a3a30'), hat='bucket', hat_color=hexc('f0e0a0')),
}


# ------------------------------------------------------------------ the Blot (overworld ink creature)

def blot():
    """32x32 frames, 2 columns (wobble): an ink blob with big eyes."""
    s = new(64, 32)
    body = hexc('3a2e6a')
    for f in range(2):
        img, d = new(32, 32), None
        d = ImageDraw.Draw(img)
        w, h = (24, 20) if f == 0 else (26, 18)
        x0, y0 = 16 - w // 2, 29 - h
        ellipse(d, x0, y0, w, h, body)
        # drips at the bottom
        for dx in (3, 9, 16, w - 6):
            rect(d, x0 + dx, y0 + h - 4, 3, 5 if dx % 2 else 4, body)
        # a little curl on top
        ellipse(d, 14, y0 - 4, 5, 6, body)
        # gloss
        ellipse(d, x0 + 4, y0 + 3, 7, 4, shade(body, 1.45))
        rect(d, x0 + 5, y0 + 4, 2, 1, hexc('ffffff'))
        # eyes
        for ex in (x0 + w // 2 - 7, x0 + w // 2 + 2):
            ellipse(d, ex, y0 + 7, 6, 7, hexc('ffffff'))
            rect(d, ex + 2, y0 + 9 + (1 if f else 0), 2, 3, hexc('181020'))
        img = outline(img, hexc('140c28'))
        sh = new(32, 32)
        ImageDraw.Draw(sh).ellipse([6, 27, 25, 31], fill=(0, 0, 0, 60))
        sh.alpha_composite(img)
        paste(s, sh, f * 32, 0)
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    for pid, p in PEOPLE.items():
        sheet(p).save(os.path.join(OUT, pid + '.png'))
    blot().save(os.path.join(ROOT, 'assets', 'overworld', 'blot.png'))
    # contact sheet for checking by eye (not used by the game)
    prev = new(96 * 8, 192 * 3, hexc('88c070'))
    for i, pid in enumerate(PEOPLE):
        paste(prev, sheet(PEOPLE[pid]), (i % 8) * 96, (i // 8) * 192)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev.resize((prev.width * 2, prev.height * 2), 0).save(os.path.join(ROOT, 'tools', 'preview', 'people.png'))
    apply_hand_fixes.apply_all()
    print('wrote %d people + blot' % len(PEOPLE))


if __name__ == '__main__':
    main()
