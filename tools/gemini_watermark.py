"""Removes the Gemini sparkle mark (the little 4-point star near the bottom-right corner) from a picture.

The mark is a flat star of white laid over the picture at about 30% strength. Because it is a fixed blend, it can be
undone exactly: original = (seen - 255 * a) / (1 - a). This finds the star (any size, near the bottom-right),
fits its strength, and reverses the blend, so the wood grain / grass / tiles under it come back instead of a smudge.

    python tools/gemini_watermark.py <picture.png> [more...]     (cleans in place, prints what it found)

Other tools call clean(image) on every Gemini picture they load (use_gemini_art.py, make_gemini_rooms.py).
"""
import functools
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage, signal

# the star measured on the flat neon arena picture (22 x 22, 9 = full strength)
_STAR = """
0000000000590000000000
0000000000992000000000
0000000000999000000000
0000000009999200000000
0000000049999900000000
0000000199999900000000
0000000999999990000000
0000029999999999800000
0000799999999999991000
0079999999999999999900
9999999999999999999999
2899999999999999999982
0006999999999999999100
0000099999999999940000
0000007999999999000000
0000000799999970000000
0000000099999900000000
0000000009999800000000
0000000006999000000000
0000000000996000000000
0000000000890000000000
0000000000290000000000
"""
STAR = np.array([[int(c) / 9.0 for c in row] for row in _STAR.split()], dtype=float)
STAR = np.maximum(STAR, STAR[:, ::-1])      # make it even on both sides
STAR = np.maximum(STAR, STAR[::-1, :])
STRENGTH = 0.30


def star(n):
    """The star shape at n x n pixels (values 0..1)."""
    im = Image.fromarray((STAR * 255).astype(np.uint8)).resize((n, n), Image.BILINEAR)
    return np.asarray(im).astype(float) / 255.0


def _undo(rgb, a):
    a = np.clip(a, 0, 0.95)[..., None]
    return (rgb - 255.0 * a) / (1.0 - a)


@functools.lru_cache(maxsize=None)
def _shape(n):
    t = star(n)
    tx = ndimage.sobel(t, 1); ty = ndimage.sobel(t, 0)
    m = max(3, n // 3)
    a = np.zeros((n + 2 * m, n + 2 * m)); a[m:m + n, m:m + n] = t
    band = ndimage.binary_dilation(a > 0.01, iterations=2) & ~ndimage.binary_erosion(a > 0.9, iterations=2)
    return t, tx, ty, float(np.sqrt((tx * tx + ty * ty).sum())), m, a, band


def _edges(img, band):
    lum = img.mean(2)
    return (np.hypot(ndimage.sobel(lum, 0), ndimage.sobel(lum, 1)) * band).sum()


def _fit(rgb, x, y, n, k=STRENGTH):
    """(outline match, vanish) for a star of size n at (x, y).
    outline match: how much the picture's edges look like the star's outline (1 = exactly).
    vanish: how much of that outline disappears when the star is undone (real star > 0, false hit < 0)."""
    t, tx, ty, tnorm, m, a, band = _shape(n)
    h, w, _ = rgb.shape
    if x - m < 0 or y - m < 0 or x + n + m > w or y + n + m > h:
        return -1.0, -1.0
    c = rgb[y:y + n, x:x + n]
    lum = c.mean(2)
    gx = ndimage.sobel(lum, 1); gy = ndimage.sobel(lum, 0)
    edge = (gx * tx + gy * ty).sum() / (np.sqrt((gx * gx + gy * gy).sum()) * tnorm + 1e-6)
    if edge < 0.15:
        return float(edge), -1.0
    big = rgb[y - m:y + n + m, x - m:x + n + m]
    before = _edges(big, band)
    vanish = 1.0 - _edges(_undo(big, a * k), band) / max(before, 1e-6)
    return float(edge), float(vanish)


def find(rgb):
    """Returns the star near the bottom-right corner as dict(x, y, n, score, vanish), or None.
    Gemini puts the star's centre 2-5 star widths in from the right and bottom edges."""
    h, w, _ = rgb.shape
    best = None

    def consider(x, y, n):
        nonlocal best
        edge, vanish = _fit(rgb, x, y, n)
        score = edge + vanish
        if best is None or score > best['score']:
            best = dict(score=score, edge=edge, vanish=vanish, x=x, y=y, n=n)

    for n in range(10, 49):
        step = max(1, n // 6)
        for mx in range(int(2.0 * n), int(5.4 * n) + 1, step):
            for my in range(int(2.0 * n), int(5.4 * n) + 1, step):
                if abs(mx - my) > 0.3 * max(mx, my):
                    continue
                consider(int(w - mx - n / 2), int(h - my - n / 2), n)
    if best is None:
        return None
    # fine search around the best guess
    b = dict(best)
    for n in range(max(10, b['n'] - 2), b['n'] + 3):
        for dy in range(-4, 5):
            for dx in range(-4, 5):
                consider(b['x'] + dx + (b['n'] - n) // 2, b['y'] + dy + (b['n'] - n) // 2, n)
    best['strength'] = STRENGTH
    return best


VANISH_OK = 0.10        # above this the star is removed automatically
VANISH_UNSURE = -0.05   # between this and VANISH_OK: printed as 'check by eye'
# Gemini pictures checked by eye where the star sits on busy furniture (its outline score stays low): always
# cleaned. Key = start of the file name as Gemini named it. Value:
#   'undo'    = find the star and reverse the blend (normal case),
#   'rebuild' = find the star and redraw that spot from its surroundings (for pictures Gemini colour-reduced
#               after adding the star, where the blend can no longer be reversed exactly).
CONFIRMED = {'12_hopewell_mart': 'undo', '05_town_hall_lobby': 'rebuild', '10_professor_hales_lab': 'undo',
             # pack 2 mood sheet: the star sits on Kenji's vest at (904, 904), the same spot as on sheet B
             'portraits_sheet_D_moods': 'undo',
             # Clockspire houses sheet 1: the star sits on the Mend house's window box at (904, 904)
             'clockspire_1': 'undo',
             # Skystep Haven houses sheet: the star sits by the lodge's right corner at (904, 904)
             'haven': 'undo',
             # Old Quarter houses sheet (front view): the star sits by the last house's lamp at (904, 904)
             'oldquarter': 'undo'}
POWER = 0.8      # the star's outline: |x|^0.8 + |y|^0.8 <= 1 (measured on the neon arena picture)


def coverage(h, w, cx, cy, r, ss=6, ry=None, power=POWER):
    """How much of each pixel the star covers (0..1), drawn at sub-pixel accuracy. cx, cy = centre, r = half width,
    ry = half height (Gemini sometimes stretches its pictures, and the star with them), power = how thin the tips are."""
    o = (np.arange(ss) + 0.5) / ss
    ys = (np.arange(h)[:, None] + o[None, :]).reshape(-1)
    xs = (np.arange(w)[:, None] + o[None, :]).reshape(-1)
    dy = np.abs(ys - cy) / max(ry if ry else r, 0.5)
    dx = np.abs(xs - cx) / max(r, 0.5)
    inside = (dx[None, :] ** power + dy[:, None] ** power) <= 1.0
    return inside.reshape(h, ss, w, ss).mean(axis=(1, 3))


def _band_cost(box, x0, y0, cx, cy, r, k, ry=None, power=POWER):
    """Edge strength left on the star's outline after undoing it (lower = the star is gone)."""
    hh, ww, _ = box.shape
    cov = coverage(hh, ww, cx - x0, cy - y0, r, ry=ry, power=power)
    band = ndimage.binary_dilation((cov > 0.02) & (cov < 0.98), iterations=1)
    l2 = _undo(box, cov * k).mean(2)
    g = np.hypot(ndimage.sobel(l2, 0), ndimage.sobel(l2, 1))
    return float((g * band).sum()), band


def locate(rgb, start=None):
    """Finds the star with the rule every Gemini picture so far follows: centre 5-6.4 star-radii in from both the
    right and the bottom edge. Returns dict(cx, cy, r, strength, vanish) for the best spot."""
    from scipy import optimize
    h, w, _ = rgb.shape
    lum = rgb.mean(2)
    grad = np.hypot(ndimage.sobel(lum, 0), ndimage.sobel(lum, 1))
    best = None
    if start is not None:
        cx, cy, r = start
        pad = int(r * 1.5) + 3
        best = dict(cx=cx, cy=cy, r=r, strength=STRENGTH, vanish=0.0,
                    box=(int(cx - pad), int(cy - pad), int(cx + pad), int(cy + pad)))
    # radius up to 28: Gemini's late-2026 pictures (1344x756, 1152x864) carry a bigger star, radius about 22
    for r in (np.arange(4.0, 28.01, 0.25) if start is None else []):
        for m in np.arange(5.0, 6.41, 0.1):
            for dx in (-2, 0, 2):
                for dy in (-2, 0, 2):
                    cx, cy = w - m * r + dx, h - m * r + dy
                    pad = int(r * 1.5) + 3
                    x0, y0 = int(cx - pad), int(cy - pad)
                    if x0 < 0 or y0 < 0 or int(cx + pad) > w or int(cy + pad) > h:
                        continue
                    box = rgb[y0:int(cy + pad), x0:int(cx + pad)]
                    after, band = _band_cost(box, x0, y0, cx, cy, r, STRENGTH)
                    before = float((grad[y0:int(cy + pad), x0:int(cx + pad)] * band).sum())
                    v = 1.0 - after / max(before, 1e-6)
                    if best is None or v > best['vanish']:
                        best = dict(cx=cx, cy=cy, r=r, strength=STRENGTH, vanish=v, box=(x0, y0, int(cx + pad), int(cy + pad)))
    if best is None:
        return None
    # slide it to the exact spot, size, stretch, tip shape and strength
    cx0, cy0, r0 = best['cx'], best['cy'], best['r']
    pad = int(r0 * 2.0) + 4
    x0, y0, x1, y1 = max(0, int(cx0 - pad)), max(0, int(cy0 - pad)), min(w, int(cx0 + pad)), min(h, int(cy0 + pad))
    box = rgb[y0:y1, x0:x1]

    def cost(p):
        cx, cy, rx, ry, k, pw = p
        if (abs(cx - cx0) > 3 or abs(cy - cy0) > 3 or not 0.6 * r0 <= rx <= 1.7 * r0 or not 0.6 * r0 <= ry <= 1.7 * r0
                or not 0.2 <= k <= 0.4 or not 0.55 <= pw <= 1.0):
            return 1e12
        return _band_cost(box, x0, y0, cx, cy, rx, k, ry, pw)[0]

    res = None
    for p0 in ([cx0, cy0, r0, r0, STRENGTH, POWER], [cx0, cy0, r0, r0 * 1.3, STRENGTH, 0.7]):
        r_ = optimize.minimize(cost, p0, method='Nelder-Mead', options=dict(xatol=0.05, fatol=0.5, maxiter=600))
        if res is None or r_.fun < res.fun:
            res = r_
    cx, cy, rx, ry, k, pw = res.x
    after, band = _band_cost(box, x0, y0, cx, cy, rx, k, ry, pw)
    before = float((grad[y0:y1, x0:x1] * band).sum())
    return dict(cx=float(cx), cy=float(cy), r=float(rx), ry=float(ry), power=float(pw), strength=float(k),
                vanish=1.0 - after / max(before, 1e-6))


def clean(im, verbose=False, force=False, name=''):
    """Returns (cleaned image, info or None). Leaves the picture alone if no clear star is found.
    force=True (or a name in CONFIRMED) removes the best spot even when its score is low."""
    mode = im.mode
    rgba = im.convert('RGBA')
    arr = np.asarray(rgba).astype(float)
    rgb, alpha = arr[..., :3], arr[..., 3]
    if min(rgb.shape[:2]) < 96:
        return im, None
    key = next((c for c in CONFIRMED if name.startswith(c)), None)
    hit = locate(rgb)
    if verbose:
        print('   best spot', hit)
    # a real star's outline mostly disappears once undone (0.3+); on pictures without one the best spot stays low
    force = force or key is not None
    if hit is None or (hit['vanish'] < VANISH_OK and not force):
        if hit is not None and hit['vanish'] >= VANISH_UNSURE:
            print('   CHECK BY EYE: %s may have a Gemini star at (%.0f, %.0f) (score %.2f) - add it to CONFIRMED if so'
                  % (name or 'picture', hit['cx'], hit['cy'], hit['vanish']))
        return im, None
    h, w, _ = rgb.shape
    cov = coverage(h, w, hit['cx'], hit['cy'], hit['r'], ry=hit['ry'], power=hit['power'])
    if key and CONFIRMED[key] == 'rebuild':
        hit['mode'] = 'rebuild'
        out = rebuild(rgb, ndimage.binary_dilation(cov > 0.05, iterations=1))
        return _to_image(out, alpha, mode), hit
    hit['mode'] = 'undo'
    a = cov * hit['strength']
    out = _undo(rgb, a)
    # pixels on the very rim (partly covered) are the least exact: if one still stands out from its uncovered
    # neighbours, give it their colour
    rim = (a > 0.02 * hit['strength']) & (a < 0.98 * hit['strength'])
    if rim.any():
        idx = ndimage.distance_transform_edt(rim, return_distances=False, return_indices=True)
        near = out[idx[0], idx[1]]
        bad = rim & (np.abs(out - near).sum(2) > 30)
        out[bad] = near[bad]
    # tips run a touch past the measured shape: a pixel near the star that is clearly lighter than the middle of its
    # neighbours is a leftover speck (the mark only ever brightens), so it takes the colour of its closest-matching
    # darker neighbour
    near_star = coverage(h, w, hit['cx'], hit['cy'], hit['r'] * 1.35, ry=hit['ry'] * 1.35, power=hit['power']) > 0
    hit['specks'] = 0
    for _ in range(2):
        lum = out.mean(2)
        nb = np.stack([np.roll(np.roll(lum, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx])
        speck = near_star & (lum > np.median(nb, axis=0) + 24)
        for y, x in zip(*np.nonzero(speck)):
            win = out[max(0, y - 1):y + 2, max(0, x - 1):x + 2].reshape(-1, 3)
            darker = win[win.mean(1) < lum[y, x] - 12]
            if len(darker):
                out[y, x] = darker[np.argmax(darker.mean(1))]
        hit['specks'] += int(speck.sum())
    return _to_image(out, alpha, mode), hit


def _to_image(out, alpha, mode):
    out = np.clip(np.round(out), 0, 255)
    res = Image.fromarray(np.dstack([out, alpha]).astype(np.uint8), 'RGBA')
    if mode != 'RGBA':
        res = res.convert('RGB') if mode in ('RGB', 'P', 'L') else res.convert(mode)
    return res


def rebuild(rgb, mask):
    """Redraws the masked pixels from their surroundings, pixel-art style (no blur): each one copies the nearest clean
    pixel along the direction the pattern runs (up/down for vertical planks, left/right for shelves and boards)."""
    out = rgb.copy()
    h, w = mask.shape
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys, xs):
        def walk(dy, dx):
            yy, xx, d = y + dy, x + dx, 1
            while 0 <= yy < h and 0 <= xx < w and mask[yy, xx]:
                yy += dy; xx += dx; d += 1
            return (rgb[yy, xx], d) if 0 <= yy < h and 0 <= xx < w else (None, 1e9)
        up, du = walk(-1, 0); dn, dd = walk(1, 0); lf, dl = walk(0, -1); rt, dr = walk(0, 1)
        def gap(a, b):
            return 1e9 if a is None or b is None else float(np.abs(a - b).sum())
        if gap(up, dn) <= gap(lf, rt):
            out[y, x] = up if du <= dd else dn
        else:
            out[y, x] = lf if dl <= dr else rt
    return out


def gemini_open(path):
    """Opens a Gemini picture with its sparkle mark already removed. Every tool that reads Gemini art uses this."""
    im = Image.open(path)
    im.load()
    out, hit = clean(im, name=os.path.basename(path))
    if hit:
        print('   removed Gemini mark from %s (%s, at %.0f,%.0f)' % (os.path.basename(path), hit['mode'], hit['cx'], hit['cy']))
    return out


if __name__ == '__main__':
    for p in sys.argv[1:]:
        im = Image.open(p)
        out, hit = clean(im, verbose=True, name=os.path.basename(p))
        print(p, '->', 'cleaned' if hit else 'no mark found', hit or '')
        if hit:
            out.save(p, optimize=True)
