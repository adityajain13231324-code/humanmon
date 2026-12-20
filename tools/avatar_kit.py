"""Drawing kit for the Custom Hero parts (tools/make_avatar_parts.py).

A part is drawn once with "inks" instead of colors. An ink is a color channel and a shade
(('hair', 0.8) is the hair color, a little darker) or a fixed color ('#ffffff'). The game
recolors each channel with the player's own pick (scripts/game/avatar_painter.gd), so one
drawing works for every color.

Saved format: one PNG per part, panels side by side, one panel per channel in CHANNELS order
(only the channels the part uses), then one panel of fixed colors. A channel panel is grey:
128 = the picked color, darker = shade(c, v / 128), lighter = towards white.
"""
from PIL import Image, ImageDraw

CHANNELS = ['skin', 'hair', 'hair2', 'eyes', 'top', 'trim', 'bottom', 'shoes', 'hat', 'extra', 'emblem']
CH_ID = {c: i + 1 for i, c in enumerate(CHANNELS)}
FIX_BASE = 32

_fixed = []          # palette of fixed colors (index + FIX_BASE)


def hexc(s, a=255):
    s = s.lstrip('#')
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def _fix_id(color):
    if isinstance(color, str):
        color = hexc(color)
    if color not in _fixed:
        _fixed.append(color)
        if len(_fixed) > 255 - FIX_BASE:
            raise ValueError('too many fixed colors')
    return FIX_BASE + _fixed.index(color)


def gray(f):
    """Grey value for a shade factor (same curve as pixelart.shade)."""
    if f <= 1:
        return max(1, min(128, int(round(128 * f))))
    return max(128, min(255, int(round(128 + 127 * (f - 1)))))


def ink(spec):
    """('hair', 0.8) / 'hair' / '#ffffff' / None (erase) -> (id, grey)."""
    if spec is None:
        return 0, 0
    if isinstance(spec, tuple) and isinstance(spec[0], str) and spec[0] in CH_ID:
        return CH_ID[spec[0]], gray(spec[1] if len(spec) > 1 else 1.0)
    if isinstance(spec, str) and spec in CH_ID:
        return CH_ID[spec], 128
    return _fix_id(spec), 0


class Pen:
    """Two 'L' images: which ink each pixel has, and its shade."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.cid = Image.new('L', (w, h), 0)
        self.val = Image.new('L', (w, h), 0)
        self._dc = ImageDraw.Draw(self.cid)
        self._dv = ImageDraw.Draw(self.val)
        self.ox = 0
        self.oy = 0

    def _go(self, fn, args, spec, **kw):
        i, v = ink(spec)
        getattr(self._dc, fn)(*args, fill=i, **kw)
        getattr(self._dv, fn)(*args, fill=v, **kw)

    def rect(self, x, y, w, h, spec):
        if w > 0 and h > 0:
            x, y = x + self.ox, y + self.oy
            self._go('rectangle', ([x, y, x + w - 1, y + h - 1],), spec)

    def point(self, x, y, spec):
        self._go('point', ((x + self.ox, y + self.oy),), spec)

    def ellipse(self, x, y, w, h, spec):
        if w > 0 and h > 0:
            x, y = x + self.ox, y + self.oy
            self._go('ellipse', ([x, y, x + w - 1, y + h - 1],), spec)

    def poly(self, pts, spec):
        self._go('polygon', ([(px + self.ox, py + self.oy) for px, py in pts],), spec)

    def line(self, pts, spec, width=1):
        self._go('line', ([(px + self.ox, py + self.oy) for px, py in pts],), spec, width=width)

    def frame_rect(self, x, y, w, h, spec):
        """1px rectangle border."""
        self.rect(x, y, w, 1, spec)
        self.rect(x, y + h - 1, w, 1, spec)
        self.rect(x, y, 1, h, spec)
        self.rect(x + w - 1, y, 1, h, spec)

    def get(self, x, y):
        x, y = x + self.ox, y + self.oy
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.cid.getpixel((x, y))
        return 0

    def paste(self, other, x, y, mirror=False):
        """Copies the inked pixels of another Pen (optionally mirrored left-right)."""
        c, v = other.cid, other.val
        if mirror:
            c, v = c.transpose(Image.FLIP_LEFT_RIGHT), v.transpose(Image.FLIP_LEFT_RIGHT)
        mask = c.point(lambda p: 255 if p else 0)
        self.cid.paste(c, (x, y), mask)
        self.val.paste(v, (x, y), mask)

    def empty(self):
        return self.cid.getbbox() is None

    def shade(self, cell, channels, shadow=0.8, width=1, light=1.14, rim=True):
        """Adds light and shadow inside each shape: a darker band along the bottom-right edge and a lighter
        rim along the top-left (light from the top left, like the rest of the game's art). Works per frame
        (cell = (w, h)) on the color channels listed; fixed colors are left alone."""
        import numpy as np
        cid = np.array(self.cid, dtype=np.int32)
        val = np.array(self.val, dtype=np.float64)
        inside = cid > 0
        H_, W_ = cid.shape
        cw, ch = cell
        ys, xs = np.mgrid[0:H_, 0:W_]

        def outside_at(dx, dy):
            nx, ny = xs + dx, ys + dy
            ok = (nx >= 0) & (ny >= 0) & (nx < W_) & (ny < H_)
            ok &= (nx // cw == xs // cw) & (ny // ch == ys // ch)
            res = np.ones_like(inside)
            res[ok] = ~inside[ny[ok], nx[ok]]
            return res
        target = np.isin(cid, [CH_ID[c] for c in channels])
        dark = np.zeros_like(inside)
        for k in range(1, width + 1):
            dark |= outside_at(k, k) | outside_at(k, 0) & outside_at(0, k)
        dark &= target
        f = np.where(val <= 128, val / 128.0, 1 + (val - 128) / 127.0)
        f = np.where(dark, f * shadow, f)
        if rim:
            lit = target & ~dark & (outside_at(-1, -1) | outside_at(-1, 0) & outside_at(0, -1))
            f = np.where(lit, np.where(f >= 1, f + (light - 1), f * light), f)
        g = np.where(f <= 1, np.clip(np.round(128 * f), 1, 128), np.clip(np.round(128 + 127 * (f - 1)), 128, 255))
        newval = np.where(target, g, val).astype(np.uint8)
        self.val = Image.fromarray(newval, 'L')
        self._dv = ImageDraw.Draw(self.val)
        return self

    def channels(self):
        used = set(self.cid.getdata())
        return [c for c in CHANNELS if CH_ID[c] in used], any(u >= FIX_BASE for u in used)

    def panels(self):
        """-> (PNG image with the panels, list of channel names, has_fixed)."""
        chans, has_fix = self.channels()
        n = len(chans) + (1 if has_fix else 0)
        out = Image.new('RGBA', (self.w * max(n, 1), self.h), (0, 0, 0, 0))
        cid = self.cid.load()
        val = self.val.load()
        px = out.load()
        for y in range(self.h):
            for x in range(self.w):
                i = cid[x, y]
                if i == 0:
                    continue
                if i >= FIX_BASE:
                    px[x + len(chans) * self.w, y] = _fixed[i - FIX_BASE]
                else:
                    k = chans.index(CHANNELS[i - 1])
                    g = val[x, y]
                    px[x + k * self.w, y] = (g, g, g, 255)
        return out, chans, has_fix


# ------------------------------------------------------------------ the same recolor + outline the game does

def _shade(c, f):
    if f <= 1:
        return (int(c[0] * f), int(c[1] * f), int(c[2] * f), 255)
    t = f - 1
    return (int(c[0] + (255 - c[0]) * t), int(c[1] + (255 - c[1]) * t), int(c[2] + (255 - c[2]) * t), 255)


def recolor_gray(g, c):
    if g <= 128:
        return _shade(c, g / 128.0)
    return _shade(c, 1 + (g - 128) / 127.0)


def outline_color(c):
    d = _shade(c, 0.35)
    ink_ = (0x28, 0x20, 0x38)
    return tuple(int(d[i] + (ink_[i] - d[i]) * 0.45) for i in range(3)) + (255,)
