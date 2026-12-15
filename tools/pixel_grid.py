"""Reads Gemini pixel art back at its own size.

Gemini draws pixel art as a small picture blown up many times (pack 3's second roll: 9 x 9 real pixels per art pixel,
a 96 x 128 drawing in an 864 x 1152 file), slightly blurred and not quite on whole pixels. Shrinking that with a
filter mixes neighbouring art pixels, so a one-pixel outline comes out broken. Instead:

  fit_grid(rgb)       finds the art's pixel size and where its grid starts, from where the colour changes
  native(rgb, grid)   one colour per art pixel: the middle of each block (its edges are blurred), as a median
  clear_background()  makes see-through only the near-white art pixels joined to the picture's border, so pale skin,
                      white hair or a white shirt inside the dark outline stays
  grow(im, 3, 2)      enlarges by 1.5 by copying pixels (never blends, so no line breaks or loses a pixel)

Used by tools/use_gemini_packs_2_3.py walker() for sheets that aren't the plain 2:3 kind.
"""
import numpy as np
from PIL import Image
from scipy import ndimage


def _fit_axis(rgb, axis, lo=3.0, hi=12.0):
    change = np.abs(np.diff(rgb.astype(float), axis=axis)).sum(axis=2).sum(axis=1 - axis)
    change = change / max(change.max(), 1e-9)
    n = len(change)
    best = (-1.0, 0.0, 0.0)
    for size in np.arange(lo, hi, 0.01):
        for phase in np.arange(0, size, 0.1):
            at = np.round(np.arange(phase, n - 1, size)).astype(int)
            score = change[at].mean() - change.mean()
            if score > best[0]:
                best = (score, size, phase)
    return best


def _fit_axis_size(rgb, axis, size):
    """The best start for a grid of this size along one axis."""
    change = np.abs(np.diff(rgb.astype(float), axis=axis)).sum(axis=2).sum(axis=1 - axis)
    change = change / max(change.max(), 1e-9)
    n = len(change)
    return max((change[np.round(np.arange(p, n - 1, size)).astype(int)].mean(), p) for p in np.arange(0, size, 0.05))[1]


def rebuild_error(rgb, grid):
    """How far the drawing read at this grid is from the picture (mean colour difference, middle of the blocks)."""
    nat, (fx, fy) = native(rgb, grid)
    sx, sy = grid[0], grid[2]
    h, w = rgb.shape[:2]
    ys = np.clip(np.floor((np.arange(h) - fy) / sy).astype(int), 0, nat.shape[0] - 1)
    xs = np.clip(np.floor((np.arange(w) - fx) / sx).astype(int), 0, nat.shape[1] - 1)
    return float(np.abs(nat[ys][:, xs].astype(int) - rgb.astype(int)).mean())


def fit_grid(rgb):
    """(size_x, start_x, size_y, start_y): an art pixel's size and where the first block boundary is.
    A boundary at b means the colour changes between real pixels b and b + 1. The colour changes alone can't tell
    a grid from one twice its size (every second line of the fine grid is also a line of the coarse one), so the
    coarse fit, its half and its third are each tried by rebuilding the picture from them: the finest one that rebuilds
    it clearly better wins."""
    sx = _fit_axis(rgb, 1)[1]
    sy = _fit_axis(rgb, 0)[1]
    best = None
    for k in (1, 2, 3):
        if sx / k < 2.5:
            break
        g = (sx / k, _fit_axis_size(rgb, 1, sx / k), sy / k, _fit_axis_size(rgb, 0, sy / k))
        err = rebuild_error(rgb, g)
        if best is None or err < best[0] * 0.85:
            best = (err, g)
    return best[1]


def native(rgb, grid):
    """The drawing at its own size: for each art pixel, the median colour of the middle half of its block."""
    size_x, start_x, size_y, start_y = grid[:4]
    h, w = rgb.shape[:2]
    first_x = start_x + 1 - size_x * np.ceil((start_x + 1) / size_x)     # left edge of the first whole block
    first_y = start_y + 1 - size_y * np.ceil((start_y + 1) / size_y)
    cols = int(np.floor((w - first_x) / size_x))
    rows = int(np.floor((h - first_y) / size_y))
    out = np.zeros((rows, cols, 3), np.uint8)
    for r in range(rows):
        y0 = first_y + r * size_y
        # (clamped at both ends: a block hanging off the picture's edge must not turn into a slice like 0:-1,
        # which Python reads as "almost everything")
        ys = slice(min(h, max(0, int(round(y0 + size_y * 0.25)))), min(h, max(0, int(round(y0 + size_y * 0.75)))))
        for c in range(cols):
            x0 = first_x + c * size_x
            xs = slice(min(w, max(0, int(round(x0 + size_x * 0.25)))), min(w, max(0, int(round(x0 + size_x * 0.75)))))
            block = rgb[ys, xs].reshape(-1, 3)
            out[r, c] = np.median(block, axis=0) if len(block) else 255   # off the picture: white sheet
    return out, (first_x, first_y)


def clear_background(rgb, light=232, grey=18):
    """RGBA: near-white art pixels joined to the border become see-through; everything else stays solid."""
    lo = rgb.min(axis=2).astype(int)
    hi = rgb.max(axis=2).astype(int)
    pale = (lo >= light) & (hi - lo <= grey)
    lab, _ = ndimage.label(pale)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    outside = np.isin(lab, list(edge))
    a = np.dstack([rgb, np.where(outside, 0, 255).astype(np.uint8)])
    a[outside, :3] = 0
    return a


def shrink_art(rgba, num=3, den=4):
    """Shrinks a see-through drawing by num/den without blending colours:
    solid where at least half of the new pixel was solid (pinholes filled, lone specks dropped); its colour is the art
    pixel under its middle (or the most-covering solid one); and every pixel on the outer edge takes the darkest
    colour it covers, so the drawing's dark outline stays one unbroken line."""
    h, w = rgba.shape[:2]
    big = np.repeat(np.repeat(rgba, num, axis=0), num, axis=1)          # each art pixel as num x num
    H, W = (h * num) // den, (w * num) // den
    big = big[:H * den, :W * den]
    blocks = big.reshape(H, den, W, den, 4).transpose(0, 2, 1, 3, 4).reshape(H, W, den * den, 4)
    solid_share = (blocks[..., 3] > 0).mean(axis=2)
    solid = solid_share >= 0.5
    solid = ndimage.binary_fill_holes(solid)
    lab, n = ndimage.label(solid)
    if n:
        sizes = ndimage.sum(solid, lab, range(1, n + 1))
        solid &= np.isin(lab, [i + 1 for i, sz in enumerate(sizes) if sz >= 3])
    out = np.zeros((H, W, 4), np.uint8)
    mid = den * den // 2 + den // 2                                        # the sample nearest the block's middle
    for y, x in zip(*np.nonzero(solid)):
        px = blocks[y, x]
        inside = px[px[:, 3] > 0]
        if len(inside) == 0:
            continue
        out[y, x, :3] = px[mid, :3] if px[mid, 3] > 0 else inside[0, :3]
        out[y, x, 3] = 255
    edge = solid & ~ndimage.binary_erosion(solid, structure=np.ones((3, 3)), border_value=0)
    for y, x in zip(*np.nonzero(edge)):
        px = blocks[y, x]
        inside = px[px[:, 3] > 0][:, :3].astype(int)
        if len(inside):
            out[y, x, :3] = inside[np.argmin(inside.sum(axis=1))]
    return out


def grow(rgba, num=3, den=2):
    """Enlarges by num/den by copying pixels: output pixel i shows input pixel floor(i * den / num)."""
    h, w = rgba.shape[:2]
    ys = (np.arange(h * num // den) * den) // num
    xs = (np.arange(w * num // den) * den) // num
    return rgba[ys][:, xs]
