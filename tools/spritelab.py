"""A tiny lit-shape renderer for HUMANMON's code-drawn battle sprites (original art, no outside pictures).

Sprites are built from simple 3D-ish shapes (domes, bevelled plates, tubes, flat cloth), each with a colour ramp.
Every pixel is lit from the upper left and snapped to its ramp, so the result is clean pixel art with real volume,
and the same shapes can be moved frame by frame for smooth animation. After the shapes, glowing bits (eyes, cores,
runes) are painted unlit, and a coloured outline is added: each edge pixel takes a dark shade of its own colour
("sel-out"), like hand-made GBA sprites.

    import spritelab as sl
    c = sl.Canvas(64, 64)
    c.dome(30, 20, 10, 12, sl.ramp('4a4458', '9a92b0'))
    c.glow_dot(33, 19, sl.hexc('e0b8ff'))
    img = c.render()

Used by tools/make_wardens_v2.py and tools/make_chapter7_art.py.
"""
import math

import numpy as np
from PIL import Image

LIGHT = np.array([-0.55, -0.62, 0.56])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def hexc(s):
    s = s.lstrip('#')
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=float)


def ramp(dark, light, steps=5, hue_shift=True):
    """A colour ramp from dark to light. With hue_shift the shadows lean cool and the lights lean warm."""
    d, l = hexc(dark), hexc(light)
    out = []
    for i in range(steps):
        t = i / (steps - 1)
        c = d + (l - d) * t
        if hue_shift:
            c = c + np.array([10, 4, -8]) * (t - 0.5)
        out.append(np.clip(c, 0, 255))
    return out


class Canvas:
    def __init__(self, w, h, scale=1):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))
        self.edge = np.zeros((h, w), dtype=bool)      # pixels that should not get the sel-out darkening (glows)
        ys, xs = np.mgrid[0:h, 0:w]
        self.X = xs + 0.5
        self.Y = ys + 0.5
        self.bias = 0.0

    # ---- lighting ----
    def _paint(self, mask, nx, ny, nz, rmp, alpha=1.0, ambient=0.18, bands=None, spec=True):
        if not mask.any():
            return
        n = np.stack([nx, ny, nz], -1)
        n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
        lam = np.clip((n @ LIGHT), 0, 1)
        v = ambient + (1 - ambient) * lam + self.bias
        k = len(rmp)
        idx = np.clip((v * (k - 0.35)).astype(int), 0, k - 1)
        if spec:
            half = LIGHT + np.array([0, 0, 1.0])
            half = half / np.linalg.norm(half)
            s = np.clip(n @ half, 0, 1) ** 18
            idx = np.where(s > 0.55, k - 1, idx)
        cols = np.array(rmp)[idx]
        m = mask & (np.ones_like(mask))
        self.rgb[m] = cols[m]
        self.a[m] = alpha
        self.edge[m] = False

    # ---- shapes ----
    def dome(self, cx, cy, rx, ry, rmp, **kw):
        """An ellipse lit like a ball."""
        dx = (self.X - cx) / rx
        dy = (self.Y - cy) / ry
        r2 = dx * dx + dy * dy
        m = r2 <= 1
        nz = np.sqrt(np.clip(1 - r2, 0, 1))
        self._paint(m, dx, dy, nz + 0.15, rmp, **kw)
        return m

    def plate(self, x0, y0, x1, y1, rmp, bevel=2.0, round_=2.0, tilt=(0.0, 0.0), **kw):
        """A rounded box with bevelled edges (armour plates, crates, books)."""
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        hw, hh = (x1 - x0) / 2, (y1 - y0) / 2
        qx = np.abs(self.X - cx) - (hw - round_)
        qy = np.abs(self.Y - cy) - (hh - round_)
        outside = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2)
        inside = np.minimum(np.maximum(qx, qy), 0)
        sd = outside + inside - round_
        m = sd <= 0
        depth = -sd
        t = np.clip(depth / max(bevel, 0.01), 0, 1)
        gx = np.sign(self.X - cx) * (qx >= qy)
        gy = np.sign(self.Y - cy) * (qy > qx)
        nx = gx * (1 - t) + tilt[0]
        ny = gy * (1 - t) + tilt[1]
        self._paint(m, nx, ny, 0.35 + t, rmp, **kw)
        return m

    def tube(self, x0, y0, x1, y1, r0, r1, rmp, **kw):
        """A capsule from (x0, y0) to (x1, y1) with radius r0 to r1 (limbs, pipes, horns)."""
        ax, ay = x1 - x0, y1 - y0
        L2 = ax * ax + ay * ay + 1e-6
        t = np.clip(((self.X - x0) * ax + (self.Y - y0) * ay) / L2, 0, 1)
        px, py = x0 + ax * t, y0 + ay * t
        r = r0 + (r1 - r0) * t
        dx, dy = self.X - px, self.Y - py
        dist = np.sqrt(dx * dx + dy * dy)
        m = dist <= r
        nz = np.sqrt(np.clip(1 - (dist / np.maximum(r, 0.01)) ** 2, 0, 1))
        self._paint(m, dx / np.maximum(r, 0.01), dy / np.maximum(r, 0.01), nz + 0.1, rmp, **kw)
        return m

    def poly(self, pts, rmp, normal=(0.0, 0.0, 1.0), curve=0.0, **kw):
        """A flat polygon (cloth, capes, blades). curve > 0 rounds its shading from left to right."""
        from PIL import ImageDraw
        mimg = Image.new('L', (self.w, self.h), 0)
        ImageDraw.Draw(mimg).polygon([(float(x), float(y)) for x, y in pts], fill=255)
        inside = np.array(mimg) > 0
        xs = [p[0] for p in pts]
        cx, w = (min(xs) + max(xs)) / 2, max(1.0, (max(xs) - min(xs)) / 2)
        nx = np.full(self.X.shape, normal[0]) + curve * (self.X - cx) / w
        ny = np.full(self.X.shape, normal[1])
        nz = np.full(self.X.shape, normal[2])
        self._paint(inside, nx, ny, nz, rmp, **kw)
        return inside

    # ---- flat paint (unlit) ----
    def px(self, x, y, col, glow=False):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.rgb[y, x] = col
            self.a[y, x] = 1.0
            self.edge[y, x] = glow

    def line(self, x0, y0, x1, y1, col, glow=False, only_on=False):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / max(n, 1)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            xi, yi = int(round(x)), int(round(y))
            if only_on and not (0 <= xi < self.w and 0 <= yi < self.h and self.a[yi, xi] > 0):
                continue
            self.px(x, y, col, glow)

    def fill_ellipse(self, cx, cy, rx, ry, col, glow=False):
        dx = (self.X - cx) / max(rx, 0.01)
        dy = (self.Y - cy) / max(ry, 0.01)
        m = dx * dx + dy * dy <= 1
        self.rgb[m] = col
        self.a[m] = 1.0
        self.edge[m] = glow
        return m

    def glow_dot(self, x, y, col, r=1):
        self.fill_ellipse(x, y, r, r, col, glow=True)

    def halo(self, cx, cy, r, col, strength=0.55):
        """A soft stepped glow behind everything already drawn (drawn under opaque pixels only where empty)."""
        d = np.sqrt((self.X - cx) ** 2 + (self.Y - cy) ** 2) / r
        a = np.clip(1 - d, 0, 1)
        a = np.round(a * 3) / 3 * strength
        m = (self.a < 0.99) & (a > 0)
        self.rgb[m] = col
        self.a[m] = np.maximum(self.a[m], a[m])
        self.edge[m] = True

    # ---- finishing ----
    def render(self, outline=True, outline_dark=0.32, alpha=1.0, flash=None):
        rgb = self.rgb.copy()
        a = self.a.copy()
        solid = a >= 0.99
        if outline:
            pad = np.pad(solid, 1)
            near_empty = ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
            rim = solid & near_empty & ~self.edge
            rgb[rim] = rgb[rim] * outline_dark + np.array([18, 10, 34]) * 0.5
            grow = np.zeros_like(solid)
            grow[1:, :] |= solid[:-1, :]
            grow[:-1, :] |= solid[1:, :]
            grow[:, 1:] |= solid[:, :-1]
            grow[:, :-1] |= solid[:, 1:]
            ring = grow & ~solid
            rgb[ring] = np.array([14, 10, 28])
            a[ring] = 1.0
        if flash is not None:
            m = a > 0
            rgb[m] = rgb[m] * (1 - flash[1]) + np.array(flash[0]) * flash[1]
        out = np.dstack([np.clip(rgb, 0, 255), np.clip(a * alpha, 0, 1) * 255]).astype(np.uint8)
        return Image.fromarray(out, 'RGBA')


def sheet(frame_fn, cols=6, rows=4, size=64):
    out = Image.new('RGBA', (cols * size, rows * size), (0, 0, 0, 0))
    for r in range(rows):
        for c in range(cols):
            out.alpha_composite(frame_fn(r, c), (c * size, r * size))
    return out


def big(img, k=4, bg=(52, 56, 70, 255)):
    base = Image.new('RGBA', img.size, bg)
    base.alpha_composite(img)
    return base.resize((img.width * k, img.height * k), Image.NEAREST)
