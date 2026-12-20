"""Fits a Gemini-repainted Custom Hero portrait sheet back onto the recolorable hair parts.

The sheet is the one tools/preview_avatar.py style render makes (4x4 portraits at 4x, magenta background, hair in
grey with green for the shine and red for ties). Gemini repaints it; this script:
  1. loads the picture through gemini_open() when scipy is there (owner rule), else plainly and skips the
     bottom-right cell, which is where the sparkle mark sits;
  2. cuts each cell, shrinks it to 64x64 by taking the middle colour of each 4x4 block;
  3. lines it up with the code-drawn head so the face stays where the eye/mouth layers expect it;
  4. keeps only the hair (grey, green, red pixels joined to the top of the head), turns its brightness into the
     grey shades the game recolours (grey 128 = the picked colour), and drops Gemini's own outline, since the
     game draws one;
  5. writes tools/avatar_art/portrait_hair/<style>.png (R = which colour, G = shade), which make_avatar_parts.py
     uses in place of the code drawing.

    python tools/fit_gemini_avatar.py <gemini_sheet.png> [style ...]
"""
import colorsys
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from avatar_kit import CH_ID   # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'tools', 'avatar_art', 'portrait_hair')
ORDER = ['spiky', 'short', 'messy', 'swoop', 'buzz', 'long', 'ponytail', 'twintails', 'bun', 'braid', 'mohawk',
         'afro', 'wild', 'bald']


def load(path):
    try:
        from gemini_watermark import gemini_open
        return gemini_open(path).convert('RGB'), True
    except ImportError:
        return Image.open(path).convert('RGB'), False


def shrink(cell):
    """256x256 -> 64x64, the middle colour of each 4x4 block."""
    a = np.asarray(cell.resize((256, 256), Image.NEAREST)).astype(int)
    b = a.reshape(64, 4, 64, 4, 3).transpose(0, 2, 1, 3, 4).reshape(64, 64, 16, 3)
    return np.median(b, axis=2).astype(int)


def kinds(px):
    """Per pixel: 0 empty (magenta), 1 hair grey, 2 shine green, 3 tie red, 4 dark ink, 5 other (skin, eyes...)."""
    h, w, _ = px.shape
    k = np.full((h, w), 5, int)
    lum = np.zeros((h, w))
    for y in range(h):
        for x in range(w):
            r, g, b = px[y, x] / 255.0
            hh, s, v = colorsys.rgb_to_hsv(r, g, b)
            lum[y, x] = 0.3 * r + 0.59 * g + 0.11 * b
            if r > 0.75 and b > 0.75 and g < 0.35:
                k[y, x] = 0
            elif v < 0.2:
                k[y, x] = 4
            elif s < 0.16 and v < 0.86:
                k[y, x] = 1
            elif 0.22 < hh < 0.45 and s > 0.35:
                k[y, x] = 2
            elif (hh < 0.04 or hh > 0.96) and s > 0.55 and v > 0.45:
                k[y, x] = 3
    return k, lum


def shift(a, dx, dy, fill=0):
    out = np.full_like(a, fill)
    h, w = a.shape[:2]
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return out


def joined(mask, seed):
    """Pixels of mask joined (4-way) to any seed pixel."""
    keep = np.zeros_like(mask)
    stack = list(zip(*np.nonzero(mask & seed)))
    h, w = mask.shape
    while stack:
        y, x = stack.pop()
        if keep[y, x]:
            continue
        keep[y, x] = True
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not keep[ny, nx]:
                stack.append((ny, nx))
    return keep


def fit(px, ref_skin, ref_hair, has):
    k, lum = kinds(px)
    # line up: the skin of the repaint against the skin of the code-drawn head
    skin = (k == 5)
    best = None
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            s = shift(skin, dx, dy, False)
            s[44:] = False
            score = (s & ref_skin).sum() - (s & ~ref_skin).sum() * 0.5 - (abs(dx) + abs(dy)) * 2
            if best is None or score > best[0]:
                best = (score, dx, dy)
    _, dx, dy = best
    k = shift(k, dx, dy, 0)
    lum = shift(lum, dx, dy, 0.0)
    hairish = (k == 1) | (k == 2) | (k == 3)
    seed = np.zeros_like(hairish)
    seed[:22] = True
    seed |= ref_hair
    hair = joined(hairish | (k == 4), seed & hairish)
    # inner dark ink (strand lines) stays as dark hair; dark ink on the edge is Gemini's outline, dropped
    edge = np.zeros_like(hair)
    for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= ~shift(hair, ddx, ddy, False)
    hair &= ~((k == 4) & edge)
    # never cover the eyes
    hair[28:36, 18:46] &= ref_hair[28:36, 18:46]
    # the shine: fill pin holes, drop lone specks (they read as dirt once shrunk)
    green = hair & (k == 2)
    for _ in range(2):
        n = sum(shift(green, ddx, ddy, False).astype(int) for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        green = (green & (n >= 2)) | (hair & ~green & (n >= 3))
    k = np.where(hair & (k == 2) & ~green, 1, k)
    lum = np.where(hair & (k == 1) & (lum < 0.01), np.median(lum[hair]), lum)
    k = np.where(green, 2, k)
    cid = np.zeros((64, 64), int)
    val = np.zeros((64, 64), int)
    main = hair & ((k == 1) | (k == 4) | ((k == 3) & ('extra' not in has)) | ((k == 2) & ('hair2' not in has)))
    shine = hair & (k == 2) & ('hair2' in has)
    tie = hair & (k == 3) & ('extra' in has)
    for m, ch in ((main, 'hair'), (shine, 'hair2'), (tie, 'extra')):
        if not m.any():
            continue
        l = lum[m]
        lo, mid, hi = np.percentile(l, 5), np.median(l), np.percentile(l, 95)
        g = np.where(lum < mid, 128 - (mid - lum) / max(mid - lo, 1e-3) * 62, 128 + (lum - mid) / max(hi - mid, 1e-3) * 62)
        if ch == 'hair':
            g = np.where(k == 4, 58, g)
        else:
            g = 128 + (g - 128) * 0.3
        cid[m] = CH_ID[ch]
        val[m] = np.clip(g[m], 48, 198).astype(int)
    return cid, val, (dx, dy)


def main():
    src = sys.argv[1]
    want = sys.argv[2:] or [s for s in ORDER if s != 'bald']
    im, cleaned = load(src)
    im = im.resize((1024, 1024), Image.LANCZOS)
    man = json.load(open(os.path.join(ROOT, 'assets', 'avatar', 'parts.json')))
    head = np.asarray(Image.open(os.path.join(ROOT, 'assets', 'avatar', 'portrait', 'body', 'base_head.png')).convert('RGBA'))[:, :64, 3] > 0
    os.makedirs(OUT, exist_ok=True)
    for style in want:
        i = ORDER.index(style)
        if i == 15 and not cleaned:
            continue
        part = [p for p in man['parts'] if p['view'] == 'portrait' and p['slot'] == 'hair' and p['option'] == style][0]
        mine = np.asarray(Image.open(os.path.join(ROOT, 'assets', 'avatar', part['file'])).convert('RGBA'))
        ref_hair = np.zeros((64, 64), bool)
        for n in range(len(part['channels'])):
            ref_hair |= mine[:, n * 64:(n + 1) * 64, 3] > 0
        cell = im.crop(((i % 4) * 256, (i // 4) * 256, (i % 4) * 256 + 256, (i // 4) * 256 + 256))
        cid, val, d = fit(shrink(cell), head & ~ref_hair, ref_hair, part['channels'])
        out = np.zeros((64, 64, 4), np.uint8)
        out[..., 0] = cid
        out[..., 1] = val
        out[..., 3] = (cid > 0) * 255
        Image.fromarray(out, 'RGBA').save(os.path.join(OUT, style + '.png'))
        print(style, 'shift', d, 'pixels', int((cid > 0).sum()), 'was', int(ref_hair.sum()))


if __name__ == '__main__':
    main()
