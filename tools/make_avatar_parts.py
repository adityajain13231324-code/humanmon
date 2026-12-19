"""Draws every Custom Hero part (original pixel art, no outside files) and writes the list the game reads.

    python tools/make_avatar_parts.py          -> assets/avatar/<view>/<slot>/<part>.png + assets/avatar/parts.json
    python tools/preview_avatar.py             -> preview pictures in tools/preview/avatar_*.png

Three views of the same hero:
  walk      96x192  the map sprite: 3 columns (stand, step, step) x 4 rows (down, up, left, right), 32x48 frames,
                    same layout and look as tools/make_people.py
  portrait  64x64   the dialogue face
  summon    320x80  four 80x80 frames seen from behind, the gauntlet raised (the game doubles it to 160x160 frames,
                    like assets/battle/trainers/player_summon.png)
Each part is drawn with color channels (see avatar_kit.py), so every color is the player's pick.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from avatar_kit import Pen, CHANNELS          # noqa: E402
from avatar_heads import H, HAIR, HATS, W      # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'avatar')
FW, FH = 32, 48
DIRS = ['down', 'up', 'left', 'right']

BUILDS = {
    # torso x/width facing down, torso x/width from the side, arm x (left, right) facing down
    'average': dict(name='Average', tx=10, tw=12, sx=12, sw=9, ax=(7, 22), pw=0),
    'slim': dict(name='Slim', tx=11, tw=10, sx=12, sw=8, ax=(8, 21), pw=-4),
    'sturdy': dict(name='Sturdy', tx=9, tw=14, sx=11, sw=10, ax=(6, 23), pw=5),
}

SK = 'skin'
DARK = '#282030'
WHITE = '#ffffff'
GOLD = '#f0c030'
GOLD_L = '#ffe890'
GOLD_D = '#b07818'
GEM = '#e04040'


def sh(ch, f):
    return (ch, f)


# ================================================================== the walk sheet

class Ctx:
    """Where things are in one 32x48 frame."""

    def __init__(self, b, d, f):
        self.b, self.d, self.f = b, d, f
        self.side = d == 'left'
        self.bob = -1 if f in (1, 2) and d in ('down', 'up') else 0
        self.y0 = 4 + self.bob
        self.hx, self.hw = (8, 16) if self.side else (7, 18)
        self.ty = 23 + self.bob
        if self.side:
            self.tx, self.tw = b['sx'], b['sw']
        else:
            self.tx, self.tw = b['tx'], b['tw']

    def head(self, pen):
        return H(pen, self.hx, self.y0, 1)


def sheet(draw, build='average'):
    """Runs draw(pen, ctx) for every frame and returns the 96x192 Pen."""
    s = Pen(FW * 3, FH * 4)
    b = BUILDS[build]
    for r, d in enumerate(DIRS):
        for c in range(3):
            p = Pen(FW, FH)
            ctx = Ctx(b, 'left' if d == 'right' else d, c)
            draw(p, ctx)
            s.paste(p, c * FW, r * FH, mirror=(d == 'right'))
    return s


# ------------------------------------------------------------------ head and face

def w_head(p, c):
    y0, hx, hw = c.y0, c.hx, c.hw
    p.rect(14, y0 + 18, 4, 3, sh(SK, 0.85))
    p.ellipse(hx, y0 + 1, hw, 19, SK)
    if c.d != 'up':
        p.rect(hx + hw - 3, y0 + 6, 2, 10, sh(SK, 0.9))
    if c.side:
        p.rect(hx + 6, y0 + 11, 2, 3, sh(SK, 0.85))
        p.point(hx - 1, y0 + 13, SK)
        p.point(hx, y0 + 13, SK)


def _eye(p, ex, ey, style, flip=False):
    e, ed = ('eyes', 1.0), ('eyes', 0.6)
    if style == 'round':
        p.rect(ex, ey, 2, 4, e)
        p.rect(ex, ey + 2, 2, 2, ed)
        p.point(ex, ey, WHITE)
    elif style == 'big':
        p.rect(ex, ey - 1, 2, 5, e)
        p.rect(ex, ey + 2, 2, 2, ed)
        p.point(ex, ey - 1, WHITE)
        p.point(ex + 1, ey + 3, WHITE)
    elif style == 'sharp':
        p.rect(ex, ey + 1, 2, 3, e)
        p.point(ex, ey + 1, WHITE)
        p.rect(ex - 1 if not flip else ex, ey, 3, 1, DARK)
    elif style == 'sleepy':
        p.rect(ex, ey + 2, 2, 2, e)
        p.rect(ex, ey + 1, 2, 1, DARK)
    elif style == 'happy':
        p.point(ex, ey + 2, DARK)
        p.point(ex + 1, ey + 1, DARK)
        p.point(ex + 2 if not flip else ex - 1, ey + 2, DARK)
    elif style == 'narrow':
        p.rect(ex, ey + 2, 2, 1, DARK)
        p.rect(ex, ey + 1, 2, 1, e)
    elif style == 'wide':
        p.rect(ex, ey - 1, 2, 5, WHITE)
        p.point(ex + (1 if not flip else 0), ey + 1, DARK)


def w_eyes(style):
    def draw(p, c):
        y0, hx, hw = c.y0, c.hx, c.hw
        if c.d == 'down':
            _eye(p, hx + 4, y0 + 11, style)
            _eye(p, hx + hw - 6, y0 + 11, style, flip=True)
        elif c.side:
            _eye(p, hx + 2, y0 + 11, style)
    return draw


def w_mouth(style):
    def draw(p, c):
        y0, hx, hw = c.y0, c.hx, c.hw
        m = sh(SK, 0.62)
        if c.d == 'down':
            mx = hx + hw // 2 - 1
            if style in ('smile', 'neutral'):
                p.rect(mx, y0 + 17, 2, 1, m)
            elif style == 'grin':
                p.rect(mx - 1, y0 + 16, 4, 2, DARK)
                p.rect(mx - 1, y0 + 16, 4, 1, WHITE)
            elif style == 'open':
                p.rect(mx, y0 + 16, 2, 2, '#7a2830')
            elif style == 'smirk':
                p.rect(mx, y0 + 17, 2, 1, m)
                p.point(mx + 2, y0 + 16, m)
            elif style == 'fang':
                p.rect(mx - 1, y0 + 17, 4, 1, m)
                p.point(mx + 1, y0 + 18, WHITE)
            elif style == 'frown':
                p.rect(mx, y0 + 17, 2, 1, m)
                p.point(mx - 1, y0 + 18, m)
                p.point(mx + 2, y0 + 18, m)
        elif c.side:
            if style == 'grin':
                p.rect(hx, y0 + 16, 3, 1, WHITE)
            elif style == 'open':
                p.rect(hx + 1, y0 + 16, 2, 2, '#7a2830')
            else:
                p.rect(hx + 1, y0 + 16, 2, 1, m)
    return draw


def w_face(style):
    def draw(p, c):
        y0, hx, hw = c.y0, c.hx, c.hw
        blush = '#f4a0a0'
        if c.d == 'up':
            return
        if style == 'blush':
            if c.d == 'down':
                p.rect(hx + 3, y0 + 15, 2, 1, blush)
                p.rect(hx + hw - 5, y0 + 15, 2, 1, blush)
            else:
                p.rect(hx + 4, y0 + 15, 2, 1, blush)
        elif style == 'freckles':
            for dx in ((3, 5, hw - 6, hw - 4) if c.d == 'down' else (4, 6)):
                p.point(hx + dx, y0 + 15, sh(SK, 0.7))
        elif style == 'scar':
            x = hx + (hw - 6 if c.d == 'down' else 2)
            p.line([(x, y0 + 9), (x + 2, y0 + 15)], '#b05050')
        elif style == 'bandage':
            x = hx + (hw - 6 if c.d == 'down' else 3)
            p.rect(x, y0 + 14, 3, 2, '#f0e8d8')
        elif style == 'paint':
            for k in (0, 2):
                if c.d == 'down':
                    p.rect(hx + 2, y0 + 14 + k, 3, 1, 'extra')
                    p.rect(hx + hw - 5, y0 + 14 + k, 3, 1, 'extra')
                else:
                    p.rect(hx + 3, y0 + 14 + k, 3, 1, 'extra')
        elif style == 'whiskers':
            for k in (0, 2):
                if c.d == 'down':
                    p.rect(hx + 1, y0 + 14 + k, 3, 1, sh(SK, 0.55))
                    p.rect(hx + hw - 4, y0 + 14 + k, 3, 1, sh(SK, 0.55))
                else:
                    p.rect(hx + 3, y0 + 14 + k, 3, 1, sh(SK, 0.55))
    return draw


def w_facial(style):
    def draw(p, c):
        y0, hx, hw = c.y0, c.hx, c.hw
        hc, hd = 'hair', ('hair', 0.8)
        if c.d == 'up':
            return
        if c.d == 'down':
            if style == 'stubble':
                for dx in range(3, hw - 3, 2):
                    p.point(hx + dx, y0 + 17 + (dx % 4 == 1), sh(SK, 0.75))
            elif style == 'mustache':
                p.rect(hx + hw // 2 - 3, y0 + 16, 6, 1, hc)
                p.point(hx + hw // 2 - 3, y0 + 17, hd)
                p.point(hx + hw // 2 + 2, y0 + 17, hd)
            elif style == 'goatee':
                p.rect(hx + hw // 2 - 2, y0 + 16, 4, 1, hc)
                p.rect(hx + hw // 2 - 1, y0 + 18, 2, 2, hc)
            elif style == 'beard':
                p.poly([(hx + 2, y0 + 14), (hx + hw - 3, y0 + 14), (hx + hw - 4, y0 + 19), (hx + hw // 2, y0 + 21),
                        (hx + 3, y0 + 19)], hc)
                p.rect(hx + hw // 2 - 2, y0 + 16, 4, 1, sh(SK, 0.6))
        else:
            if style == 'stubble':
                for dy in (15, 17):
                    p.point(hx + 2, y0 + dy, sh(SK, 0.75))
                    p.point(hx + 4, y0 + dy + 1, sh(SK, 0.75))
            elif style == 'mustache':
                p.rect(hx - 1, y0 + 15, 4, 1, hc)
            elif style == 'goatee':
                p.rect(hx, y0 + 17, 3, 3, hc)
            elif style == 'beard':
                p.poly([(hx - 1, y0 + 14), (hx + 6, y0 + 14), (hx + 6, y0 + 19), (hx + 1, y0 + 21)], hc)
    return draw


def w_hair(fn):
    def draw(p, c):
        fn(c.head(p), c.d)
    return draw


def w_hat(fn):
    def draw(p, c):
        fn(c.head(p), c.d)
    return draw


def w_glasses(style):
    def draw(p, c):
        y0, hx, hw = c.y0, c.hx, c.hw
        g = '#404050'
        if c.d == 'up':
            if style in ('eyepatch', 'goggles', 'mask'):
                p.rect(hx + 1, y0 + 9, hw - 2, 1, '#303038' if style == 'eyepatch' else 'extra')
            return
        if style == 'goggles':
            if c.d == 'down':
                p.rect(hx, y0 + 6, hw, 2, sh('extra', 0.8))
                for ex in (hx + 3, hx + hw - 8):
                    p.rect(ex, y0 + 4, 5, 4, 'extra')
                    p.rect(ex + 1, y0 + 5, 3, 2, '#90d8f0')
                    p.point(ex + 1, y0 + 5, WHITE)
            else:
                p.rect(hx + 1, y0 + 6, hw - 1, 2, sh('extra', 0.8))
                p.rect(hx, y0 + 4, 5, 4, 'extra')
                p.rect(hx + 1, y0 + 5, 3, 2, '#90d8f0')
            return
        if style == 'mask':
            if c.d == 'down':
                p.rect(hx + 2, y0 + 10, hw - 4, 5, 'extra')
                for ex in (hx + 4, hx + hw - 6):
                    p.rect(ex, y0 + 11, 2, 3, WHITE)
            else:
                p.rect(hx, y0 + 10, 7, 5, 'extra')
                p.rect(hx + 2, y0 + 11, 2, 3, WHITE)
            return
        if style == 'eyepatch':
            if c.d == 'down':
                p.line([(hx + 1, y0 + 8), (hx + hw - 2, y0 + 11)], '#303038')
                p.rect(hx + hw - 7, y0 + 10, 4, 5, '#303038')
            else:
                p.rect(hx + 2, y0 + 9, hw - 3, 1, '#303038')
            return
        if c.d == 'down':
            for ex in (hx + 3, hx + hw - 7):
                if style == 'round':
                    p.frame_rect(ex, y0 + 10, 4, 5, g)
                elif style == 'square':
                    p.frame_rect(ex - 1, y0 + 10, 5, 5, g)
                elif style == 'shades':
                    p.rect(ex - 1, y0 + 10, 5, 4, '#1c1c28')
                    p.point(ex, y0 + 11, '#6870a0')
            p.rect(hx + 7, y0 + 11, hw - 14, 1, g)
        else:
            ex = hx + 2
            if style == 'shades':
                p.rect(ex - 1, y0 + 10, 4, 4, '#1c1c28')
            else:
                p.frame_rect(ex - 1, y0 + 10, 4, 5, g)
            p.rect(ex + 3, y0 + 11, 5, 1, g)
    return draw


# ------------------------------------------------------------------ body: tops, bottoms, shoes

SLEEVES = {'long': 9, 'short': 3, 'none': 0}


def _arm(p, x, y, length, sleeve, top, trim_cuff=False, w=3, darker=False):
    """A down/up-facing arm: sleeve then skin, the hand 3x3 at the end."""
    f = 0.85 if darker else 1.0
    s = SLEEVES[sleeve]
    if s:
        p.rect(x, y, w, min(s, length), sh(top, f))
        if trim_cuff and s >= 9:
            p.rect(x, y + s - 2, w, 1, sh('trim', f))
    if length > s:
        p.rect(x, y + s, w, length - s, sh(SK, 0.95 * f))


def top_layers(style, build, *, sleeve='long', h=14):
    """-> dict layer -> draw function for the walk sheet."""

    def torso(p, c):
        x, y, w = c.tx, c.ty, c.tw
        hh = h
        tc = 'top'
        if style == 'tank':
            p.rect(x + 1, y + 2, w - 2, hh - 2, tc)
            p.rect(x + w - 3, y + 2, 2, hh - 2, sh(tc, 0.82))
            if c.d == 'down' or c.d == 'up':
                p.rect(x + 2, y, 2, 2, tc)
                p.rect(x + w - 4, y, 2, 2, tc)
                p.rect(x + 4, y, w - 8, 2, sh(SK, 0.9)) if c.d == 'down' else None
            return
        p.rect(x, y, w, hh, tc)
        p.rect(x + w - 2, y, 2, hh, sh(tc, 0.82))
        p.rect(x + 1, y, w - 2, 1, sh(tc, 1.15))
        if style in ('dress',):
            for i in range(7):
                ext = (i // 3) + (1 if c.d != 'left' else 0)
                p.rect(x - ext, y + 9 + i, w + 2 * ext, 1, tc)
            p.rect(x + w - 2, y + 9, 2, 7, sh(tc, 0.82))
            p.rect(x, y + 8, w, 1, 'trim')
        if style == 'robe':
            for i in range(9):
                ext = (i // 3)
                p.rect(x - ext, y + hh + i - 4, w + 2 * ext, 1, tc)
            if c.d == 'down':
                p.rect(x + w // 2 - 1, y, 2, hh + 5, 'trim')
            p.rect(x - 2, y + hh + 4, w + 4, 1, 'trim')
        if c.d == 'down':
            mid = x + w // 2
            if style == 'hoodie':
                p.rect(x + 2, y + 9, w - 4, 3, sh(tc, 0.88))
                p.rect(mid - 2, y + 1, 1, 4, 'trim')
                p.rect(mid + 1, y + 1, 1, 4, 'trim')
            elif style == 'tee':
                p.rect(mid - 2, y, 4, 1, 'trim')
            elif style == 'jacket':
                p.rect(mid - 2, y, 4, hh, 'trim')
                p.rect(mid - 2, y, 1, hh, sh('top', 0.75))
                p.rect(mid + 1, y, 1, hh, sh('top', 0.75))
            elif style == 'gi':
                p.line([(x + 1, y), (mid + 1, y + 7)], 'trim')
                p.line([(x + w - 2, y), (mid, y + 6)], sh('trim', 0.85))
                p.rect(x, y + 10, w, 2, sh('trim', 0.7))
            elif style == 'suit':
                p.rect(mid - 2, y, 4, 7, '#f0f0f0')
                p.rect(mid - 1, y + 1, 2, 7, 'trim')
            elif style == 'varsity':
                p.rect(mid, y + 1, 1, hh - 2, sh('trim', 1.0))
                p.rect(x, y + hh - 2, w, 2, 'trim')
                p.rect(mid - 2, y, 4, 1, 'trim')
            elif style == 'armor':
                p.rect(x + 1, y + 1, w - 2, 6, sh(tc, 1.18))
                p.rect(mid - 1, y + 1, 2, 6, 'trim')
                p.rect(x, y + 8, w, 1, sh(tc, 0.7))
                p.rect(x, y + 11, w, 2, 'trim')
            elif style == 'coat':
                p.rect(mid - 2, y, 4, 9, 'trim')
                p.rect(mid - 1, y + 9, 1, hh - 9, sh(tc, 0.8))
            elif style == 'dress':
                p.rect(mid - 2, y, 4, 2, 'trim')
        elif c.d == 'up':
            if style == 'hoodie':
                p.rect(x + 2, y, w - 4, 4, sh(tc, 0.85))
            elif style == 'varsity':
                p.rect(x + 2, y + 3, w - 4, 4, 'trim')
                p.rect(x, y + hh - 2, w, 2, 'trim')
            elif style == 'gi':
                p.rect(x, y + 10, w, 2, sh('trim', 0.7))
            elif style == 'armor':
                p.rect(x + 1, y + 1, w - 2, 6, sh(tc, 1.1))
                p.rect(x, y + 11, w, 2, 'trim')
        else:
            if style == 'hoodie':
                p.rect(x + w - 3, y, 3, 4, sh(tc, 0.85))
            elif style in ('jacket', 'coat', 'suit'):
                p.rect(x, y, 2, 8, 'trim' if style != 'suit' else '#f0f0f0')
            elif style == 'gi':
                p.rect(x, y + 10, w, 2, sh('trim', 0.7))
                p.line([(x, y), (x + 3, y + 6)], 'trim')
            elif style == 'varsity':
                p.rect(x, y + hh - 2, w, 2, 'trim')
            elif style == 'armor':
                p.rect(x, y + 11, w, 2, 'trim')
                p.rect(x + 1, y + 1, w - 3, 5, sh(tc, 1.15))
        if style == 'armor':   # shoulder plates
            if c.d in ('down', 'up'):
                for px in (x - 3, x + w - 1):
                    p.ellipse(px, y - 1, 5, 4, sh('trim', 1.0))
            else:
                p.ellipse(x + 2, y - 1, 6, 4, sh('trim', 1.0))

    def arms(p, c, back=False):
        y = c.ty + 1
        sleeve_ = sleeve
        cuff = style in ('varsity', 'armor', 'gi', 'robe')
        if c.d in ('down', 'up'):
            swing = {0: (0, 0), 1: (1, -1), 2: (-1, 1)}[c.f]
            for i, x in enumerate(build['ax']):
                s = swing[i]
                ln = 9
                ytop = y + max(0, -s)
                _arm(p, x, ytop, ln - max(0, -s), sleeve_, 'top' if style != 'varsity' else 'trim', cuff)
                if SLEEVES[sleeve_]:
                    p.rect(x + (0 if i == 0 else 2), ytop, 1, min(SLEEVES[sleeve_], ln),
                           sh('top' if style != 'varsity' else 'trim', 0.8))
                if style == 'robe':
                    p.rect(x - 1, ytop + 6, 5, 3, sh('top', 0.9))
                    p.rect(x - 1, ytop + 8, 5, 1, 'trim')
                hy = y + 9 + s
                p.rect(x, hy, 3, 3, SK)
        else:
            swing = {0: 0, 1: 2, 2: -2}[c.f]
            if back:
                x = 15 - swing
                _arm(p, x, y, 8, sleeve_, 'top' if style != 'varsity' else 'trim', cuff, darker=True)
                p.rect(x, y + 8, 3, 3, sh(SK, 0.85))
            else:
                x = 15 + swing
                _arm(p, x, y, 9, sleeve_, 'top' if style != 'varsity' else 'trim', cuff)
                if SLEEVES[sleeve_]:
                    p.rect(x + 2, y, 1, min(9, SLEEVES[sleeve_]), sh('top' if style != 'varsity' else 'trim', 0.8))
                if style == 'robe':
                    p.rect(x - 1, y + 6, 5, 3, sh('top', 0.9))
                    p.rect(x - 1, y + 8, 5, 1, 'trim')
                p.rect(x, y + 9, 3, 3, SK)

    def backarm(p, c):
        if c.side:
            arms(p, c, back=True)

    def frontarms(p, c):
        arms(p, c)

    return {'backarm': backarm, 'torso': torso, 'arms': frontarms}


def gauntlet_layer(build):
    def draw(p, c):
        y = c.ty + 1
        if c.d in ('down', 'up'):
            swing = {0: (0, 0), 1: (1, -1), 2: (-1, 1)}[c.f]
            i = 0 if c.d == 'down' else 1
            x = build['ax'][i]
            hy = y + 9 + swing[i]
            p.rect(x - 1, hy - 1, 5, 4, GOLD)
            p.rect(x - 1, hy - 1, 5, 1, GOLD_L)
            p.point(x + 1, hy + 1, GEM)
        else:
            swing = {0: 0, 1: 2, 2: -2}[c.f]
            x = 15 + swing
            p.rect(x - 1, y + 8, 5, 4, GOLD)
            p.rect(x - 1, y + 8, 5, 1, GOLD_L)
            p.point(x + 1, y + 10, GEM)
    return draw


def bottom_layers(style):
    def legs(p, c):
        top_y = 36
        bc = 'bottom'
        bare = style in ('shorts', 'skirt')
        if c.d in ('down', 'up'):
            lifts = {0: (0, 0), 1: (-2, 0), 2: (0, -2)}[c.f]
            for i, x in enumerate((11, 17)):
                leg_h = 7 + lifts[i]
                if style == 'wide':
                    p.rect(x, top_y, 6, leg_h, bc)
                    p.rect(x + (0 if i == 0 else 5), top_y, 1, leg_h, sh(bc, 0.8))
                    continue
                p.rect(x + 1, top_y, 4, leg_h, bc)
                if bare:
                    p.rect(x + 1, top_y + (3 if style == 'shorts' else 1), 4, leg_h - (3 if style == 'shorts' else 1), SK)
                p.rect(x + (1 if i == 0 else 4), top_y, 1, leg_h if not bare else 3, sh(bc, 0.8))
                if style == 'cargo' and leg_h > 4:
                    p.rect(x + (1 if i == 0 else 3), top_y + 2, 2, 2, sh(bc, 0.82))
        else:
            pos = {0: [(14, 0), (16, 0)], 1: [(11, -1), (18, 0)], 2: [(13, 0), (16, -1)]}[c.f]
            for i, (x, lift) in enumerate(pos):
                f = 1.0 if i == 0 else 0.85
                leg_h = 7 + lift
                if style == 'wide':
                    p.rect(x - 1, top_y, 6, leg_h, sh(bc, f))
                    continue
                p.rect(x, top_y, 4, leg_h, sh(bc, f))
                if bare:
                    k = 3 if style == 'shorts' else 1
                    p.rect(x, top_y + k, 4, leg_h - k, sh(SK, f * 0.95))
                if style == 'cargo' and i == 0:
                    p.rect(x + 1, top_y + 2, 2, 2, sh(bc, 0.82))

    def skirt(p, c):
        if style != 'skirt':
            return
        y = 35
        if c.d in ('down', 'up'):
            for i in range(5):
                p.rect(10 - (i // 2), y + i, 12 + 2 * (i // 2), 1, 'bottom')
            p.rect(20, y, 2, 5, sh('bottom', 0.82))
            for k in range(11, 22, 3):
                p.rect(k, y + 2, 1, 3, sh('bottom', 0.85))
        else:
            for i in range(5):
                p.rect(12 - (i // 2), y + i, 9 + (i // 2) * 2, 1, 'bottom')

    return {'legs': legs, 'skirt': skirt}


def shoes_layer(style):
    def draw(p, c):
        top_y = 36
        sc = 'shoes'
        if c.d in ('down', 'up'):
            lifts = {0: (0, 0), 1: (-2, 0), 2: (0, -2)}[c.f]
            for i, x in enumerate((11, 17)):
                sy = top_y + 7 + lifts[i]
                if style == 'boots':
                    p.rect(x, sy - 3, 6, 6, sc)
                    p.rect(x, sy - 3, 6, 1, sh(sc, 1.2))
                    p.rect(x, sy + 2, 6, 1, sh(sc, 0.6))
                elif style == 'sandals':
                    p.rect(x, sy, 6, 3, sh(SK, 0.95))
                    p.rect(x, sy + 2, 6, 1, sc)
                    p.rect(x + 2, sy, 2, 2, sc)
                elif style == 'barefoot':
                    p.rect(x, sy, 6, 3, sh(SK, 0.95))
                    p.rect(x, sy + 2, 6, 1, sh(SK, 0.8))
                else:
                    p.rect(x, sy, 6, 3, sc)
                    p.rect(x, sy, 6, 1, sh(sc, 1.25))
                    if style == 'sneakers':
                        p.rect(x, sy + 2, 6, 1, '#f0f0f0')
                    elif style == 'hightops':
                        p.rect(x + 1, sy - 2, 4, 2, sc)
                        p.rect(x, sy + 2, 6, 1, '#f0f0f0')
                        p.point(x + 2, sy - 1, '#f0f0f0')
        else:
            pos = {0: [(14, 0), (16, 0)], 1: [(11, -1), (18, 0)], 2: [(13, 0), (16, -1)]}[c.f]
            for i, (x, lift) in enumerate(pos):
                f = 1.0 if i == 0 else 0.85
                sy = top_y + 7 + lift
                if style == 'boots':
                    p.rect(x - 2, sy - 3, 6, 6, sh(sc, f))
                    p.rect(x - 2, sy + 2, 6, 1, sh(sc, 0.6))
                elif style in ('sandals', 'barefoot'):
                    p.rect(x - 2, sy, 6, 3, sh(SK, 0.95 * f))
                    p.rect(x - 2, sy + 2, 6, 1, sc if style == 'sandals' else sh(SK, 0.8))
                else:
                    p.rect(x - 2, sy, 6, 3, sh(sc, f))
                    p.rect(x - 2, sy, 6, 1, sh(sc, 1.25))
                    if style in ('sneakers', 'hightops'):
                        p.rect(x - 2, sy + 2, 6, 1, '#f0f0f0')
                    if style == 'hightops':
                        p.rect(x, sy - 2, 4, 2, sh(sc, f))
    return draw


# ------------------------------------------------------------------ chest emblem

EMBLEMS = {
    'none': ('None', []),
    'star': ('Star', [(1, 0), (0, 1), (1, 1), (2, 1), (1, 2)]),
    'bolt': ('Bolt', [(2, 0), (1, 1), (2, 1), (1, 2), (0, 3)]),
    'heart': ('Heart', [(0, 0), (2, 0), (0, 1), (1, 1), (2, 1), (1, 2)]),
    'ring': ('Ring', [(1, 0), (0, 1), (2, 1), (1, 2)]),
    'flame': ('Flame', [(1, 0), (1, 1), (2, 1), (0, 2), (1, 2), (2, 2)]),
    'stripe': ('Stripe', [(x, 1) for x in range(-2, 5)]),
}


def w_emblem(cells):
    def draw(p, c):
        if c.d != 'down':
            return
        x = c.tx + c.tw // 2 - 1
        for ex, ey in cells:
            p.point(x + ex, c.ty + 4 + ey, 'emblem')
    return draw


# ------------------------------------------------------------------ accessories

def acc_layers(style):
    """-> {'back': fn, 'front': fn} for the walk sheet."""

    def back(p, c):
        y = c.ty
        if style == 'cape' and c.d != 'up':
            if c.d == 'down':
                p.rect(c.tx - 3, y, c.tw + 6, 18, sh('extra', 0.8))
            else:
                p.poly([(c.tx + c.tw - 3, y), (c.tx + c.tw + 1, y), (c.tx + c.tw + 5, y + 18), (c.tx + c.tw - 3, y + 18)],
                       sh('extra', 0.85))
        if style == 'backpack' and c.d == 'down':
            p.rect(c.tx - 2, y + 1, c.tw + 4, 11, 'extra')
        if style == 'wings' and c.d != 'up':
            if c.d == 'down':
                p.poly([(c.tx + 2, y + 3), (c.tx - 9, y - 4), (c.tx - 11, y + 6), (c.tx - 6, y + 12)], 'extra')
                p.poly([(c.tx + c.tw - 2, y + 3), (c.tx + c.tw + 9, y - 4), (c.tx + c.tw + 11, y + 6),
                        (c.tx + c.tw + 6, y + 12)], 'extra')
            else:
                p.poly([(c.tx + c.tw - 2, y + 2), (c.tx + c.tw + 8, y - 6), (c.tx + c.tw + 10, y + 5),
                        (c.tx + c.tw + 4, y + 12)], 'extra')
        if style == 'katana' and c.d in ('down', 'left'):
            p.line([(c.tx + c.tw + 1, y - 4), (c.tx + c.tw - 2, y)], 'extra', width=2)
            p.rect(c.tx + c.tw - 1, y - 1, 3, 1, '#c8a040')

    def front(p, c):
        y = c.ty
        if style == 'cape' and c.d == 'up':
            p.rect(c.tx - 3, y, c.tw + 6, 18, 'extra')
            p.rect(c.tx - 3, y, c.tw + 6, 1, sh('extra', 1.2))
            p.rect(c.tx + c.tw + 1, y, 2, 18, sh('extra', 0.82))
        if style == 'cape' and c.d != 'up':
            p.rect(c.tx, y - 1, c.tw, 2, 'extra')
        if style == 'backpack':
            if c.d == 'up':
                p.rect(c.tx, y + 1, c.tw, 11, 'extra')
                p.rect(c.tx + 1, y + 6, c.tw - 2, 4, sh('extra', 0.85))
                p.rect(c.tx + c.tw // 2 - 1, y + 3, 2, 1, sh('extra', 1.3))
            elif c.d == 'down':
                p.rect(c.tx + 1, y, 2, 10, sh('extra', 0.8))
                p.rect(c.tx + c.tw - 3, y, 2, 10, sh('extra', 0.8))
            else:
                p.rect(c.tx + c.tw - 2, y + 1, 5, 11, 'extra')
                p.rect(c.tx + c.tw - 2, y + 7, 5, 1, sh('extra', 0.8))
                p.rect(c.tx + 2, y, 2, 9, sh('extra', 0.8))
        if style == 'scarf':
            p.rect(13, c.y0 + 18, 6, 3, 'extra')
            p.rect(13, c.y0 + 18, 6, 1, sh('extra', 1.2))
            if c.d == 'down':
                p.rect(17, c.y0 + 20, 2, 8, sh('extra', 0.9))
            elif c.d == 'up':
                p.rect(14, c.y0 + 20, 2, 6, sh('extra', 0.9))
            else:
                sway = 1 if c.f else 0
                p.poly([(19, c.y0 + 19), (24 + sway, c.y0 + 22), (23 + sway, c.y0 + 25), (18, c.y0 + 21)], sh('extra', 0.9))
        if style == 'wings' and c.d == 'up':
            p.poly([(c.tx + 2, y + 3), (c.tx - 9, y - 4), (c.tx - 11, y + 6), (c.tx - 6, y + 12)], 'extra')
            p.poly([(c.tx + c.tw - 2, y + 3), (c.tx + c.tw + 9, y - 4), (c.tx + c.tw + 11, y + 6),
                    (c.tx + c.tw + 6, y + 12)], 'extra')
            p.rect(c.tx - 6, y, 4, 1, sh('extra', 1.3))
        if style == 'katana' and c.d == 'up':
            p.line([(c.tx - 1, y - 3), (c.tx + c.tw, y + 12)], '#a8b0c0', width=2)
            p.line([(c.tx - 2, y - 5), (c.tx, y - 2)], 'extra', width=2)
            p.rect(c.tx - 1, y - 2, 3, 1, '#c8a040')
    return {'back': back, 'front': front}


# ================================================================== the portrait (64x64, facing you)

PX = 14          # head left in the portrait (head units x2)
PY = 6


def p_head(p, build):
    p.rect(26, 42, 12, 10, sh(SK, 0.85))
    p.ellipse(PX, PY + 2, 36, 38, SK)
    p.rect(PX + 30, PY + 12, 4, 20, sh(SK, 0.9))
    p.rect(12, 26, 4, 7, sh(SK, 0.9))
    p.rect(48, 26, 4, 7, sh(SK, 0.85))
    p.rect(31, 35, 2, 2, sh(SK, 0.82))


def _p_eye(p, cx, style, flip):
    y = 27
    e, ed = ('eyes', 1.0), ('eyes', 0.65)
    if style in ('round', 'big', 'wide'):
        hgt = {'round': 7, 'big': 9, 'wide': 9}[style]
        top = y - (hgt - 7)
        p.rect(cx - 3, top, 6, hgt, WHITE)
        if style == 'wide':
            p.rect(cx - 1, top + 3, 3, 3, e)
            p.point(cx, top + 4, DARK)
        else:
            p.rect(cx - 2 if not flip else cx - 1, top + 1, 4, hgt - 1, e)
            p.rect(cx - 2 if not flip else cx - 1, top + hgt // 2 + 1, 4, hgt - 1 - hgt // 2, ed)
            p.rect(cx - 1 if not flip else cx, top + 2, 2, hgt - 4, DARK)
            p.rect(cx - 2 if not flip else cx - 1, top + 1, 2, 2, WHITE)
            if style == 'big':
                p.point(cx + (1 if not flip else 1), top + hgt - 3, WHITE)
        p.rect(cx - 4, top - 1, 8, 1, DARK)
        p.point(cx + (3 if not flip else -4), top, DARK)
    elif style == 'sharp':
        p.poly([(cx - 4, y + 1), (cx + 3, y - 1), (cx + 3, y + 4), (cx - 3, y + 4)], WHITE)
        p.rect(cx - 2 if not flip else cx - 1, y, 4, 5, e)
        p.rect(cx - 1 if not flip else cx, y + 1, 2, 3, DARK)
        p.point(cx - 2 if not flip else cx - 1, y, WHITE)
        p.line([(cx - 4, y + 1), (cx + 3, y - 1)], DARK)
        if flip:
            pass
    elif style == 'sleepy':
        p.rect(cx - 3, y + 2, 6, 4, WHITE)
        p.rect(cx - 2, y + 2, 4, 4, e)
        p.rect(cx - 1, y + 3, 2, 2, DARK)
        p.rect(cx - 4, y + 1, 8, 2, sh(SK, 0.75))
        p.rect(cx - 4, y + 2, 8, 1, DARK)
    elif style == 'happy':
        p.line([(cx - 3, y + 4), (cx, y + 1), (cx + 3, y + 4)], DARK, width=2)
    elif style == 'narrow':
        p.rect(cx - 3, y + 2, 6, 3, WHITE)
        p.rect(cx - 2, y + 2, 4, 3, e)
        p.rect(cx - 1, y + 2, 2, 2, DARK)
        p.rect(cx - 4, y + 1, 8, 1, DARK)


def p_eyes(style):
    def draw(p, build):
        if style == 'sharp':
            _p_eye(p, 24, style, False)
            # mirror for the other eye
            q = Pen(64, 64)
            q.oy = p.oy
            _p_eye(q, 24, style, False)
            p.paste(q, 0, 0, mirror=True)
        else:
            _p_eye(p, 24, style, False)
            _p_eye(p, 40, style, True)
    return draw


def p_brows(style):
    def draw(p, build):
        c = ('hair', 0.8)
        for cx, s in ((24, 1), (40, -1)):
            if style == 'normal':
                p.rect(cx - 4, 22, 8, 2, c)
            elif style == 'thick':
                p.rect(cx - 4, 21, 9, 3, c)
            elif style == 'thin':
                p.rect(cx - 3, 22, 7, 1, c)
            elif style == 'angry':
                p.line([(cx - 4 * s, 21), (cx + 3 * s, 24)], c, width=2)
            elif style == 'worried':
                p.line([(cx - 4 * s, 24), (cx + 3 * s, 21)], c, width=2)
            elif style == 'raised':
                p.line([(cx - 4, 22), (cx, 20), (cx + 4, 22)], c, width=2)
    return draw


def p_mouth(style):
    def draw(p, build):
        m = sh(SK, 0.55)
        y = 38
        if style == 'smile':
            p.rect(28, y, 8, 1, m)
            p.point(27, y - 1, m)
            p.point(36, y - 1, m)
        elif style == 'neutral':
            p.rect(29, y, 6, 1, m)
        elif style == 'grin':
            p.rect(27, y - 1, 10, 4, DARK)
            p.rect(28, y - 1, 8, 2, WHITE)
            p.rect(28, y + 2, 8, 1, '#c05060')
        elif style == 'open':
            p.ellipse(29, y - 2, 6, 6, '#6a2030')
            p.rect(30, y + 1, 4, 2, '#d05868')
        elif style == 'smirk':
            p.rect(29, y, 6, 1, m)
            p.point(35, y - 1, m)
            p.point(36, y - 2, m)
        elif style == 'fang':
            p.rect(28, y, 8, 1, m)
            p.rect(29, y + 1, 2, 2, WHITE)
            p.point(27, y - 1, m)
            p.point(36, y - 1, m)
        elif style == 'frown':
            p.rect(29, y, 6, 1, m)
            p.point(28, y + 1, m)
            p.point(35, y + 1, m)
    return draw


def p_face(style):
    def draw(p, build):
        if style == 'blush':
            p.rect(17, 33, 5, 2, '#f4a0a0')
            p.rect(42, 33, 5, 2, '#f4a0a0')
        elif style == 'freckles':
            for x, y in ((18, 33), (21, 34), (19, 35), (43, 33), (46, 34), (44, 35)):
                p.point(x, y, sh(SK, 0.68))
        elif style == 'scar':
            p.line([(41, 19), (44, 34)], '#b05050', width=2)
            p.line([(40, 25), (44, 25)], '#b05050')
        elif style == 'bandage':
            p.rect(40, 32, 7, 4, '#f0e8d8')
            p.rect(40, 33, 7, 1, '#d8c8b0')
            p.point(43, 34, '#d8c8b0')
        elif style == 'paint':
            for k in (0, 3):
                p.rect(16, 31 + k, 6, 2, 'extra')
                p.rect(42, 31 + k, 6, 2, 'extra')
        elif style == 'whiskers':
            for k in (0, 3):
                p.line([(15, 32 + k), (21, 33 + k)], sh(SK, 0.55))
                p.line([(43, 33 + k), (49, 32 + k)], sh(SK, 0.55))
    return draw


def p_facial(style):
    def draw(p, build):
        hc, hd = 'hair', ('hair', 0.8)
        if style == 'stubble':
            for y in (37, 40, 43):
                for x in range(20 + (y % 2), 45, 3):
                    if not (27 <= x <= 36 and y == 37):
                        p.point(x, y, sh(SK, 0.75))
        elif style == 'mustache':
            p.poly([(26, 37), (31, 35), (33, 35), (38, 37), (37, 38), (32, 37), (27, 38)], hc)
        elif style == 'goatee':
            p.rect(28, 36, 8, 1, hc)
            p.ellipse(28, 40, 8, 6, hc)
            p.rect(30, 41, 4, 1, hd)
        elif style == 'beard':
            p.poly([(15, 28), (19, 36), (25, 43), (32, 46), (39, 43), (45, 36), (49, 28), (49, 34), (44, 44), (32, 50),
                    (20, 44), (15, 34)], hc)
            p.poly([(26, 37), (31, 35), (33, 35), (38, 37), (37, 38), (32, 37), (27, 38)], hc)
            p.rect(28, 39, 8, 2, sh(SK, 0.6))
    return draw


def p_glasses(style):
    def draw(p, build):
        g = '#404050'
        if style == 'round':
            for cx in (24, 40):
                p.ellipse(cx - 6, 23, 12, 11, g)
                p.ellipse(cx - 5, 24, 10, 9, None)
            p.rect(30, 27, 4, 1, g)
        elif style == 'square':
            for cx in (24, 40):
                p.frame_rect(cx - 6, 23, 12, 10, g)
                p.frame_rect(cx - 5, 24, 10, 8, '#606070')
            p.rect(30, 26, 4, 1, g)
        elif style == 'shades':
            for cx in (24, 40):
                p.rect(cx - 6, 24, 12, 8, '#1c1c28')
                p.rect(cx - 4, 25, 3, 1, '#7078a8')
            p.rect(30, 25, 4, 2, '#1c1c28')
        elif style == 'goggles':
            p.rect(13, 14, 38, 4, sh('extra', 0.75))
            for cx in (24, 40):
                p.ellipse(cx - 7, 10, 14, 11, 'extra')
                p.ellipse(cx - 5, 12, 10, 7, '#90d8f0')
                p.rect(cx - 3, 13, 3, 2, WHITE)
        elif style == 'eyepatch':
            p.line([(14, 18), (50, 30)], '#303038', width=2)
            p.ellipse(34, 23, 12, 11, '#303038')
        elif style == 'mask':
            p.poly([(14, 24), (22, 21), (32, 25), (42, 21), (50, 24), (48, 33), (40, 34), (32, 30), (24, 34), (16, 33)],
                   'extra')
            for cx in (24, 40):
                p.rect(cx - 3, 26, 6, 5, None)
    return draw


def p_hair(fn):
    def draw(p, build):
        fn(H(p, PX, PY - 2, 2, 1.7), 'down')
    return draw


def p_hat(fn):
    def draw(p, build):
        fn(H(p, PX, PY - 2, 2, 1.7), 'down')
    return draw


def p_top(style, build):
    b = BUILDS[build]
    half = 24 + b['pw']

    def draw(p, _b):
        x0, x1 = 32 - half, 32 + half
        tc = 'top'
        if style == 'tank':
            p.ellipse(x0, 50, x1 - x0, 24, sh(SK, 0.95))
            p.rect(22, 54, 20, 12, tc)
            p.rect(22, 50, 4, 6, tc)
            p.rect(38, 50, 4, 6, tc)
            p.rect(38, 54, 4, 12, sh(tc, 0.85))
            return
        p.ellipse(x0, 48, x1 - x0, 28, tc)
        p.rect(x1 - 8, 54, 8, 10, sh(tc, 0.85))
        p.rect(x0 + 4, 49, x1 - x0 - 8, 1, sh(tc, 1.15))
        if style == 'hoodie':
            p.ellipse(18, 45, 28, 10, sh(tc, 0.8))
            p.ellipse(24, 47, 16, 6, sh(SK, 0.85))
            p.rect(27, 52, 2, 9, 'trim')
            p.rect(35, 52, 2, 9, 'trim')
            p.rect(26, 60, 3, 2, 'trim')
            p.rect(35, 60, 3, 2, 'trim')
        elif style == 'tee':
            p.ellipse(25, 47, 14, 8, 'trim')
            p.ellipse(27, 47, 10, 6, sh(SK, 0.85))
        elif style == 'jacket':
            p.poly([(26, 49), (38, 49), (36, 64), (28, 64)], 'trim')
            p.poly([(24, 48), (29, 48), (31, 58), (27, 64), (22, 64)], sh(tc, 0.9))
            p.poly([(40, 48), (35, 48), (33, 58), (37, 64), (42, 64)], sh(tc, 0.8))
        elif style == 'gi':
            p.poly([(24, 48), (29, 48), (36, 64), (31, 64)], 'trim')
            p.poly([(40, 48), (35, 48), (31, 60), (34, 64), (38, 56)], sh('trim', 0.85))
        elif style == 'suit':
            p.poly([(27, 48), (37, 48), (35, 64), (29, 64)], '#f0f0f0')
            p.poly([(31, 50), (33, 50), (34, 63), (32, 64), (30, 63)], 'trim')
            p.poly([(24, 48), (28, 48), (31, 64), (26, 60)], sh(tc, 0.8))
            p.poly([(40, 48), (36, 48), (33, 64), (38, 60)], sh(tc, 0.7))
        elif style == 'varsity':
            p.ellipse(x0, 52, 14, 24, 'trim')
            p.ellipse(x1 - 14, 52, 14, 24, sh('trim', 0.85))
            p.ellipse(25, 47, 14, 7, 'trim')
            p.rect(31, 53, 2, 11, sh('trim', 1.0))
        elif style == 'armor':
            p.ellipse(x0 - 1, 47, 18, 12, 'trim')
            p.ellipse(x1 - 17, 47, 18, 12, sh('trim', 0.85))
            p.rect(x0 + 1, 50, 14, 1, sh('trim', 1.3))
            p.rect(24, 52, 16, 12, sh(tc, 1.15))
            p.rect(31, 52, 2, 12, 'trim')
        elif style == 'coat':
            p.poly([(26, 48), (38, 48), (34, 64), (30, 64)], 'trim')
            p.poly([(23, 47), (29, 48), (31, 60), (24, 56)], sh(tc, 1.1))
            p.poly([(41, 47), (35, 48), (33, 60), (40, 56)], sh(tc, 0.85))
        elif style == 'dress':
            p.poly([(26, 48), (38, 48), (32, 55)], sh(SK, 0.88))
            p.line([(26, 48), (32, 55), (38, 48)], 'trim')
        elif style == 'robe':
            p.poly([(26, 48), (38, 48), (32, 58)], sh(tc, 0.8))
            p.line([(26, 48), (32, 58), (38, 48)], 'trim', width=2)
            p.rect(31, 58, 2, 6, 'trim')
    return draw


def p_emblem(cells):
    def draw(p, build):
        if not cells:
            return
        for ex, ey in cells:
            p.rect(18 + ex * 2, 55 + ey * 2, 2, 2, 'emblem')
    return draw


def p_gauntlet(p, build):
    pass


def p_acc(style, layer):
    def draw(p, build):
        if layer == 'back':
            if style == 'wings':
                p.poly([(14, 50), (0, 34), (2, 52), (8, 60)], 'extra')
                p.poly([(50, 50), (64, 34), (62, 52), (56, 60)], 'extra')
            if style == 'katana':
                p.line([(55, 34), (50, 43)], 'extra', width=3)
                p.rect(48, 43, 6, 2, '#c8a040')
            return
        if style == 'scarf':
            p.ellipse(18, 44, 28, 12, 'extra')
            p.rect(18, 46, 28, 1, sh('extra', 1.2))
            p.rect(36, 50, 7, 14, sh('extra', 0.9))
            p.rect(36, 60, 7, 1, sh('extra', 0.75))
        elif style == 'cape':
            b = BUILDS[build]
            x0 = 32 - 24 - b['pw']
            x1 = 32 + 24 + b['pw']
            p.poly([(x0 + 2, 50), (x0 + 12, 46), (26, 50), (26, 54), (x0 + 1, 58)], 'extra')
            p.poly([(x1 - 2, 50), (x1 - 12, 46), (38, 50), (38, 54), (x1 - 1, 58)], sh('extra', 0.85))
            p.ellipse(29, 50, 6, 5, GOLD)
        elif style == 'backpack':
            p.rect(18, 49, 4, 15, 'extra')
            p.rect(42, 49, 4, 15, sh('extra', 0.85))
            p.rect(18, 49, 4, 1, sh('extra', 1.25))
    return draw


# ================================================================== the summon strip (seen from behind, 4 x 80x80)

SW = 80


def _arm_path(frame):
    """Shoulder -> elbow -> fist points of the raised right arm, per frame."""
    return {0: [(56, 42), (60, 56), (60, 68)], 1: [(56, 42), (66, 52), (66, 38)],
            2: [(56, 42), (68, 34), (74, 22)], 3: [(56, 42), (64, 52), (66, 60)]}[frame]


def summon_layers(kind, style, build):
    """kind: body/hair/hat/top/bottom/acc_back/acc_front/gauntlet -> draw(pen, frame)."""
    b = BUILDS[build]
    half = 18 + b['pw'] // 2

    def head_h(p):
        return H(p, 22, 6, 1.6)

    def body(p, fr):
        p.rect(31, 33, 10, 8, sh(SK, 0.85))
        head_h(p).ell(0, 1, 18, 19, SK)
        p.rect(20, 20, 3, 6, sh(SK, 0.85))
        p.rect(49, 20, 3, 6, sh(SK, 0.9))
        # left hand (hanging) and right fist come from the top layer's sleeves

    def top(p, fr):
        tc = 'top'
        x0, x1 = 36 - half, 36 + half
        p.ellipse(x0, 38, x1 - x0, 14, tc)
        p.rect(x0, 44, x1 - x0, 36, tc)
        p.rect(x0, 44, 4, 36, sh(tc, 0.85))
        p.rect(36 - 1, 52, 2, 24, sh(tc, 0.85)) if style not in ('robe', 'dress', 'armor') else None
        if style == 'hoodie':
            p.ellipse(25, 36, 22, 14, sh(tc, 0.8))
            p.ellipse(28, 38, 16, 9, sh(tc, 0.7))
        elif style == 'varsity':
            p.rect(x0, 72, x1 - x0, 4, 'trim')
            p.rect(28, 50, 16, 10, 'trim')
            p.rect(30, 52, 12, 6, sh(tc, 1.0))
        elif style == 'gi':
            p.rect(x0, 68, x1 - x0, 4, sh('trim', 0.7))
            p.rect(26, 38, 20, 3, 'trim')
        elif style == 'armor':
            p.rect(x0 + 4, 46, x1 - x0 - 8, 16, sh(tc, 1.15))
            p.rect(x0, 66, x1 - x0, 3, 'trim')
            p.ellipse(x0 - 4, 36, 14, 10, 'trim')
        elif style in ('coat', 'robe'):
            p.rect(x0, 44, 3, 36, 'trim')
            p.rect(26, 38, 20, 3, 'trim')
        elif style == 'suit':
            p.rect(26, 37, 20, 3, '#f0f0f0')
        elif style == 'tee':
            p.rect(28, 38, 16, 2, 'trim')
        elif style == 'tank':
            p.rect(x0, 38, 8, 10, sh(SK, 0.95))
            p.rect(x1 - 8, 38, 8, 10, sh(SK, 0.95))
        elif style == 'dress':
            p.rect(x0, 60, x1 - x0, 2, 'trim')
        # left arm hanging at the side
        sleeve = {'tank': 'none', 'tee': 'short'}.get(style, 'long')
        ax = x0 - 7
        if sleeve == 'long':
            p.rect(ax, 42, 8, 26, sh('top' if style != 'varsity' else 'trim', 0.9))
        elif sleeve == 'short':
            p.rect(ax, 42, 8, 10, sh(tc, 0.9))
            p.rect(ax + 1, 52, 6, 16, sh(SK, 0.9))
        else:
            p.rect(ax + 1, 42, 6, 26, sh(SK, 0.9))
        p.rect(ax + 1, 68, 6, 6, sh(SK, 0.85))
        # right arm (raised, the gauntlet goes on its fist)
        pts = _arm_path(fr)
        armc = sh('top' if style != 'varsity' else 'trim', 1.0)
        if sleeve == 'long':
            p.line(pts, armc, width=8)
        else:
            p.line(pts, SK, width=7)
            if sleeve == 'short':
                p.line([pts[0], ((pts[0][0] + pts[1][0]) // 2, (pts[0][1] + pts[1][1]) // 2)], sh(tc, 1.0), width=8)
        if style == 'armor':
            p.ellipse(x1 - 10, 36, 14, 10, sh('trim', 0.85))

    def gauntlet(p, fr):
        fx, fy = _arm_path(fr)[2]
        p.ellipse(fx - 6, fy - 6, 12, 12, GOLD)
        p.rect(fx - 6, fy - 2, 12, 2, GOLD_D)
        p.rect(fx - 4, fy - 5, 5, 2, GOLD_L)
        p.point(fx, fy + 2, GEM)
        p.point(fx - 3, fy + 1, '#40a0f0')
        p.point(fx + 3, fy + 1, '#40d060')
        if fr == 2:
            for dx, dy, ln in ((0, -1, 12), (1, 0, 10), (-1, 0, 10), (0, 1, 8), (1, -1, 7), (-1, -1, 7), (1, 1, 6)):
                p.line([(fx + dx * 7, fy + dy * 7), (fx + dx * (7 + ln), fy + dy * (7 + ln))], '#fff4c0', width=2)
            p.ellipse(fx - 4, fy - 4, 8, 8, '#fffbe8')
        if fr == 3:
            for dx, dy in ((8, -6), (11, 2), (4, -11), (13, -9)):
                p.rect(fx + dx, fy + dy, 2, 2, '#fff4c0')

    def bottom(p, fr):
        x0, x1 = 36 - half + 2, 36 + half - 2
        if style == 'skirt':
            p.rect(x0 - 2, 74, x1 - x0 + 4, 6, 'bottom')
        elif style in ('shorts',):
            p.rect(x0, 76, x1 - x0, 4, 'bottom')
        else:
            p.rect(x0, 76, x1 - x0, 4, 'bottom')
            p.rect(35, 77, 2, 3, sh('bottom', 0.8))

    def hair(p, fr):
        HAIR[style][1](head_h(p), 'up')

    def hat(p, fr):
        fn = HATS[style][1]
        if fn:
            fn(head_h(p), 'up')

    def acc_back(p, fr):
        pass

    def acc_front(p, fr):
        x0, x1 = 36 - half, 36 + half
        if style == 'cape':
            p.poly([(x0 + 2, 38), (x1 - 2, 38), (x1 + 6, 80), (x0 - 6, 80)], 'extra')
            p.rect(x0 + 2, 38, x1 - x0 - 4, 2, sh('extra', 1.2))
            for k in range(x0 + 6, x1, 8):
                p.line([(k, 44), (k + (k - 36) // 4, 80)], sh('extra', 0.82))
        elif style == 'backpack':
            p.rect(x0 + 6, 44, x1 - x0 - 12, 26, 'extra')
            p.rect(x0 + 6, 44, x1 - x0 - 12, 2, sh('extra', 1.25))
            p.rect(x0 + 9, 58, x1 - x0 - 18, 9, sh('extra', 0.85))
            p.rect(35, 50, 4, 2, sh('extra', 1.35))
        elif style == 'wings':
            p.poly([(30, 46), (6, 28), (2, 50), (14, 66), (30, 60)], 'extra')
            p.poly([(42, 46), (66, 28), (70, 50), (58, 66), (42, 60)], sh('extra', 0.9))
            for k in (14, 20):
                p.line([(28, 50), (k - 8, k + 22)], sh('extra', 0.8))
        elif style == 'katana':
            p.line([(26, 40), (52, 76)], '#a8b0c0', width=4)
            p.line([(27, 42), (51, 75)], '#d8e0e8')
            p.rect(22, 36, 7, 3, '#c8a040')
            p.line([(17, 30), (24, 37)], 'extra', width=4)
        elif style == 'scarf':
            p.rect(27, 35, 18, 6, 'extra')
            p.rect(27, 35, 18, 1, sh('extra', 1.2))
            p.poly([(30, 40), (36, 40), (32, 60), (26, 58)], sh('extra', 0.9))
            p.rect(26, 56, 6, 2, sh('extra', 0.75))

    return {'body': body, 'top': top, 'gauntlet': gauntlet, 'bottom': bottom, 'hair': hair, 'hat': hat,
            'acc_back': acc_back, 'acc_front': acc_front}[kind]


def summon_sheet(draw):
    s = Pen(SW * 4, SW)
    for fr in range(4):
        p = Pen(SW, SW)
        draw(p, fr)
        s.paste(p, fr * SW, 0)
    return s


# ================================================================== the catalogue

EYES = {'round': 'Round', 'big': 'Big', 'sharp': 'Sharp', 'sleepy': 'Sleepy', 'happy': 'Happy', 'narrow': 'Narrow'}
BROWS = {'normal': 'Normal', 'thick': 'Thick', 'thin': 'Thin', 'angry': 'Fierce', 'worried': 'Worried',
         'raised': 'Raised', 'none': 'None'}
MOUTHS = {'smile': 'Smile', 'grin': 'Big grin', 'neutral': 'Calm', 'smirk': 'Smirk', 'fang': 'Fang',
          'open': 'Open', 'frown': 'Frown'}
FACE = {'blush': 'Rosy cheeks', 'none': 'Plain', 'freckles': 'Freckles', 'scar': 'Scar', 'bandage': 'Bandage',
        'paint': 'Face paint', 'whiskers': 'Whisker marks'}
FACIAL = {'none': 'None', 'stubble': 'Stubble', 'mustache': 'Mustache', 'goatee': 'Goatee', 'beard': 'Full beard'}
TOPS = {  # id: (name, sleeve)
    'hoodie': ('Hoodie', 'long'), 'tee': ('T-shirt', 'short'), 'jacket': ('Open jacket', 'long'),
    'varsity': ('Varsity jacket', 'long'), 'gi': ('Fighter gi', 'long'), 'tank': ('Tank top', 'none'),
    'suit': ('Suit', 'long'), 'coat': ('Long coat', 'long'), 'armor': ('Armor', 'long'),
    'robe': ('Mage robe', 'long'), 'dress': ('Dress', 'short'),
}
BOTTOMS = {'pants': 'Pants', 'cargo': 'Cargo pants', 'shorts': 'Shorts', 'skirt': 'Skirt', 'wide': 'Wide trousers'}
SHOES = {'sneakers': 'Sneakers', 'shoes': 'Plain shoes', 'hightops': 'High-tops', 'boots': 'Boots',
         'sandals': 'Sandals', 'barefoot': 'Barefoot'}
GLASSES = {'none': 'None', 'round': 'Round glasses', 'square': 'Square glasses', 'shades': 'Shades',
           'goggles': 'Goggles', 'mask': 'Hero mask', 'eyepatch': 'Eyepatch'}
ACCS = {'none': 'None', 'scarf': 'Scarf', 'cape': 'Cape', 'backpack': 'Backpack', 'katana': 'Sword on back',
        'wings': 'Wings'}

# slot id, name, options {id: name}, the channels the creator offers for it
SLOTS = [
    ('build', 'Build', {k: v['name'] for k, v in BUILDS.items()}, ['skin']),
    ('hair', 'Hair', {k: v[0] for k, v in HAIR.items()}, ['hair', 'hair2']),
    ('eyes', 'Eyes', EYES, ['eyes']),
    ('brows', 'Brows', BROWS, []),
    ('mouth', 'Mouth', MOUTHS, []),
    ('face', 'Face', FACE, ['extra']),
    ('facial', 'Facial hair', FACIAL, []),
    ('top', 'Top', {k: v[0] for k, v in TOPS.items()}, ['top', 'trim']),
    ('emblem', 'Chest mark', {k: v[0] for k, v in EMBLEMS.items()}, ['emblem']),
    ('bottom', 'Bottoms', BOTTOMS, ['bottom']),
    ('shoes', 'Shoes', SHOES, ['shoes']),
    ('hat', 'Headwear', {k: v[0] for k, v in HATS.items()}, ['hat', 'trim']),
    ('glasses', 'Eyewear', GLASSES, ['extra']),
    ('acc', 'Extra', ACCS, ['extra']),
]

COLOR_NAMES = {
    'skin': 'Skin', 'hair': 'Hair', 'hair2': 'Hair streak', 'eyes': 'Eyes', 'top': 'Top', 'trim': 'Trim',
    'bottom': 'Bottoms', 'shoes': 'Shoes', 'hat': 'Headwear', 'extra': 'Extra', 'emblem': 'Chest mark',
}

PRESETS = {
    'skin': ['ffe4cc', 'f8d0a8', 'eab48a', 'e0a878', 'c88c60', 'b07850', '8f5c3a', '7a5034', '5a3a26', '3e281c',
             'c8e0a0', 'a0b8f0'],
    'hair': ['1c1418', '3a2818', '6a4028', '8a5030', 'b06a30', 'd89040', 'f0d070', 'f4f0e0', 'c8c8d0', '5a5a68',
             'c83030', 'f06a9a', '9060c0', '3c78d8', '30a8c0', '48a060'],
    'eyes': ['282030', '5a3a20', '3a7a40', '2c5ca8', '7090c0', '9a7a30', 'b03030', '8040b0', 'e0a020', 'c8d0e0'],
    'cloth': ['3c78d8', '2c3868', '30a8c0', '48a060', '2a5a30', 'c8b088', 'f0d040', 'f09838', 'd84040', '8a2028',
              'f06a9a', '9060c0', 'f4f4f0', 'a0a0a8', '404048', '1c1c24', '8a5a38', '5a3a28'],
}

DEFAULT = {
    'build': 'average', 'hair': 'spiky', 'eyes': 'round', 'brows': 'normal', 'mouth': 'smile', 'face': 'blush',
    'facial': 'none', 'top': 'hoodie', 'emblem': 'star', 'bottom': 'pants', 'shoes': 'sneakers', 'hat': 'none',
    'glasses': 'none', 'acc': 'none',
    'colors': {'skin': 'f8d0a8', 'hair': '6a4028', 'hair2': '8f6a50', 'eyes': '282030', 'top': '3c78d8',
               'trim': 'f0f0f0', 'bottom': '34405c', 'shoes': 'd84040', 'hat': 'd84040', 'extra': 'e04848',
               'emblem': 'ffe060'},
}

# z order (lower first). Parts not listed per view are skipped in that view.
Z = {'acc_back': 5, 'backarm': 10, 'legs': 20, 'shoes': 25, 'torso': 40, 'skirt': 45, 'emblem': 46, 'arms': 50,
     'gauntlet': 52, 'head': 60, 'face': 66, 'eyes': 70, 'brows': 71, 'mouth': 72, 'facial': 74, 'acc_front': 76,
     'hair': 64, 'glasses': 85, 'hat': 90}
OUTLINE = {'acc_back': 'extra', 'backarm': 'top', 'legs': 'bottom', 'shoes': 'shoes', 'torso': 'top', 'skirt': 'bottom',
           'arms': 'top', 'gauntlet': '#b07818', 'head': 'skin', 'hair': 'hair', 'hat': 'hat', 'acc_front': 'extra',
           'facial': None, 'face': None, 'eyes': None, 'brows': None, 'mouth': None, 'emblem': None, 'glasses': None}


def main():
    os.makedirs(OUT, exist_ok=True)
    parts = []

    def save(view, slot, option, layer, pen, build='', z=None, outline='-', extra_name=''):
        if pen.empty():
            return
        img, chans, fixed = pen.panels()
        name = option + ('_' + build if build else '') + ('_' + layer if layer and layer != slot else '') + extra_name
        rel = '%s/%s/%s.png' % (view, slot, name)
        path = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        img.save(path, optimize=True)
        oc = OUTLINE.get(layer) if outline == '-' else outline
        parts.append({'view': view, 'slot': slot, 'option': option, 'build': build, 'layer': layer,
                      'z': Z[layer] if z is None else z, 'outline': oc, 'file': rel, 'channels': chans, 'fixed': fixed})

    # ---- walk
    save('walk', 'body', 'base', 'head', sheet(w_head))
    for b in BUILDS:
        save('walk', 'gauntlet', 'on', 'gauntlet', sheet(gauntlet_layer(BUILDS[b]), b), build=b)
    for e in list(EYES) + ['wide']:
        save('walk', 'eyes', e, 'eyes', sheet(w_eyes(e)))
    for m in list(MOUTHS):
        save('walk', 'mouth', m, 'mouth', sheet(w_mouth(m)))
    for f in FACE:
        save('walk', 'face', f, 'face', sheet(w_face(f)))
    for f in FACIAL:
        save('walk', 'facial', f, 'facial', sheet(w_facial(f)))
    for k, (_, fn) in HAIR.items():
        save('walk', 'hair', k, 'hair', sheet(w_hair(fn)))
    for k, (_, fn) in HATS.items():
        if fn:
            save('walk', 'hat', k, 'hat', sheet(w_hat(fn)))
    for g in GLASSES:
        save('walk', 'glasses', g, 'glasses', sheet(w_glasses(g)))
    for k, (_, cells) in EMBLEMS.items():
        for b in BUILDS:
            save('walk', 'emblem', k, 'emblem', sheet(w_emblem(cells), b), build=b)
    for k, (_, sleeve) in TOPS.items():
        for b in BUILDS:
            layers = top_layers(k, BUILDS[b], sleeve=sleeve)
            for ln, fn in layers.items():
                save('walk', 'top', k, ln, sheet(fn, b), build=b)
    for k in BOTTOMS:
        for ln, fn in bottom_layers(k).items():
            save('walk', 'bottom', k, ln, sheet(fn))
    for k in SHOES:
        save('walk', 'shoes', k, 'shoes', sheet(shoes_layer(k)))
    for k in ACCS:
        for b in BUILDS:
            for ln, fn in acc_layers(k).items():
                save('walk', 'acc', k, 'acc_' + ln, sheet(fn, b), build=b)

    # ---- portrait
    def pp(fn, build='average', oy=0):
        p = Pen(64, 64)
        p.oy = oy
        fn(p, build)
        return p
    save('portrait', 'body', 'base', 'head', pp(p_head))
    for e in list(EYES) + ['wide']:
        save('portrait', 'eyes', e, 'eyes', pp(p_eyes(e), oy=2))
    for k in BROWS:
        save('portrait', 'brows', k, 'brows', pp(p_brows(k), oy=3))
    for m in MOUTHS:
        save('portrait', 'mouth', m, 'mouth', pp(p_mouth(m), oy=2))
    for f in FACE:
        save('portrait', 'face', f, 'face', pp(p_face(f), oy=2))
    for f in FACIAL:
        save('portrait', 'facial', f, 'facial', pp(p_facial(f), oy=2))
    for k, (_, fn) in HAIR.items():
        save('portrait', 'hair', k, 'hair', pp(p_hair(fn)))
    for k, (_, fn) in HATS.items():
        if fn:
            save('portrait', 'hat', k, 'hat', pp(p_hat(fn)))
    for g in GLASSES:
        save('portrait', 'glasses', g, 'glasses', pp(p_glasses(g), oy=0 if g == 'goggles' else 2))
    for k, (_, cells) in EMBLEMS.items():
        save('portrait', 'emblem', k, 'emblem', pp(p_emblem(cells)))
    for k in TOPS:
        for b in BUILDS:
            save('portrait', 'top', k, 'torso', pp(p_top(k, b), b), build=b)
    for k in ACCS:
        for b in BUILDS:
            save('portrait', 'acc', k, 'acc_back', pp(p_acc(k, 'back'), b), build=b)
            save('portrait', 'acc', k, 'acc_front', pp(p_acc(k, 'front'), b), build=b)

    # ---- summon (from behind)
    save('summon', 'body', 'base', 'head', summon_sheet(summon_layers('body', '', 'average')))
    for b in BUILDS:
        save('summon', 'gauntlet', 'on', 'gauntlet', summon_sheet(summon_layers('gauntlet', '', b)), build=b, z=95)
    for k in HAIR:
        save('summon', 'hair', k, 'hair', summon_sheet(summon_layers('hair', k, 'average')))
    for k, (_, fn) in HATS.items():
        if fn:
            save('summon', 'hat', k, 'hat', summon_sheet(summon_layers('hat', k, 'average')))
    for k in TOPS:
        for b in BUILDS:
            save('summon', 'top', k, 'torso', summon_sheet(summon_layers('top', k, b)), build=b)
    for k in BOTTOMS:
        for b in BUILDS:
            save('summon', 'bottom', k, 'legs', summon_sheet(summon_layers('bottom', k, b)), build=b)
    for k in ACCS:
        for b in BUILDS:
            save('summon', 'acc', k, 'acc_front', summon_sheet(summon_layers('acc_front', k, b)), build=b, z=88)

    manifest = {
        'about': 'Custom Hero parts. Made by tools/make_avatar_parts.py; read by scripts/game/avatar_painter.gd.',
        'channels': CHANNELS,
        'views': {'walk': [96, 192], 'portrait': [64, 64], 'summon': [320, 80]},
        'slots': [{'id': s, 'name': n, 'options': [{'id': k, 'name': v} for k, v in opts.items()], 'colors': cols}
                  for s, n, opts, cols in SLOTS],
        'color_names': COLOR_NAMES,
        'presets': PRESETS,
        'default': DEFAULT,
        'parts': sorted(parts, key=lambda q: (q['view'], q['z'], q['file'])),
    }
    with open(os.path.join(OUT, 'parts.json'), 'w') as fh:
        json.dump(manifest, fh, indent=1)
    print('wrote %d parts' % len(parts))


if __name__ == '__main__':
    main()
