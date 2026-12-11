"""Cuts the town buildings out of the owner's Gemini pack 5 and saves them for the town makers.

    python tools/use_gemini_pack_5.py <folder with the unzipped pack 5 pictures>

Each sheet is a row of buildings on white (1344 x 756):
  hopewell_buildings_A.png  red house, blue house, green-roof brick house, orange porch house
  hopewell_buildings_B.png  lab, Humanmon Center, mart, comic shop
  hopewell_buildings_C.png  cafe, school, town hall, library
  kogane_buildings_A.png    dark machiya, brown machiya with lantern, blue machiya with curtain, green machiya, small house
  kogane_buildings_B.png    dojo, bathhouse, market shop, tea stall, shrine, pagoda

Every picture goes through gemini_open() (Gemini watermark removal), then the white sheet is made see-through
(cut_out), the row is split at its widest empty gaps, and the light fringe around each outline is removed.
The full-size cut-outs go to tools/art/buildings/<name>.png (Godot ignores tools/). tools/make_town.py and
tools/make_kogane_art.py shrink them onto each building's plot through tools/gemini_buildings.py.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_packs_2_3 import ROOT, cut_out, find  # noqa: E402

OUT = os.path.join(ROOT, 'tools', 'art', 'buildings')
SHEETS = [
    ('hopewell_buildings_A', ['hw_red_house', 'hw_blue_house', 'hw_brick_house', 'hw_porch_house']),
    ('hopewell_buildings_B', ['hw_lab', 'hw_center', 'hw_mart', 'hw_comics']),
    ('hopewell_buildings_C', ['hw_cafe', 'hw_school', 'hw_town_hall', 'hw_library']),
    ('kogane_buildings_A', ['kg_dark_machiya', 'kg_lantern_machiya', 'kg_noren_machiya', 'kg_green_machiya',
                            'kg_small_house']),
    ('kogane_buildings_B', ['kg_dojo', 'kg_bathhouse', 'kg_market', 'kg_tea_stall', 'kg_shrine', 'kg_pagoda']),
]


def split_row(im, n):
    """Cuts a row of n buildings at the n-1 widest empty column gaps (a shop sign touching its neighbour's
    wall still leaves a wider gap elsewhere than inside any one building)."""
    a = np.array(im)[..., 3] > 0
    idx = np.where(a.sum(axis=0) > 2)[0]
    gaps = [(q - p, p, q) for p, q in zip(idx, idx[1:]) if q - p > 1]
    assert len(gaps) >= n - 1, ('only %d gaps' % len(gaps), n)
    cuts = sorted(sorted(gaps, reverse=True)[:n - 1], key=lambda g: g[1])
    edges = [idx[0]] + [c for g in cuts for c in (g[1] + 1, g[2])] + [idx[-1] + 1]
    out = []
    for x0, x1 in zip(edges[::2], edges[1::2]):
        c = im.crop((int(x0), 0, int(x1), im.height))
        out.append(c.crop(c.getbbox()))
    return out


# Spots where Gemini drew white sheet and a pale ground shadow under a prop (cafe chairs, the bike, the tea-stall
# bench, the library bench). The outline-stopping cut-out can't reach them, so they leaked white onto the grass.
# Box = (x0, y0, x1, y1) as fractions of the piece.
LEAKS = {
    'hw_cafe': (0.55, 0.80, 1.0, 1.0),
    'hw_library': (0.0, 0.78, 0.42, 1.0),
    'kg_small_house': (0.0, 0.74, 0.62, 1.0),
    'kg_tea_stall': (0.0, 0.62, 1.0, 1.0),
}


def clear_leaks(im, box, grow_min=128, grow_sat=44, hole_min=226, hole_sat=20):
    """Inside box: clears pale grey/white pixels reached from the outside (sheet + drawn ground shadow), white holes
    they enclose (inside a bike wheel), and loose specks left behind."""
    from scipy import ndimage
    a = np.array(im)
    H, W = a.shape[:2]
    rgb = a[..., :3].astype(int)
    al = a[..., 3] > 0
    mn, mx = rgb.min(axis=2), rgb.max(axis=2)
    inb = np.zeros((H, W), bool)
    inb[int(box[1] * H):int(box[3] * H) + 1, int(box[0] * W):int(box[2] * W) + 1] = True
    pale = al & inb & (mn >= grow_min) & (mx - mn <= grow_sat)
    reach = np.zeros_like(al)
    frontier = ndimage.binary_dilation(~al) & pale
    while frontier.any():
        reach |= frontier
        frontier = ndimage.binary_dilation(reach) & pale & ~reach
    white = al & inb & (mn >= hole_min) & (mx - mn <= hole_sat) & ~reach
    lab, _ = ndimage.label(white)
    for i, sl in enumerate(ndimage.find_objects(lab)):
        comp = lab[sl] == i + 1
        if comp.sum() >= 2 and rgb[sl][comp].mean() >= 236:
            reach[sl] |= comp
    a[reach, 3] = 0
    lab, n = ndimage.label(a[..., 3] > 0)
    for i, sl in enumerate(ndimage.find_objects(lab)):
        comp = lab[sl] == i + 1
        if comp.sum() < 25 and inb[sl][comp].all():
            a[sl][..., 3][comp] = 0
    return Image.fromarray(a, 'RGBA')


def trim_halo(im, rounds=2):
    """Clears pale leftover-sheet pixels on the outer edge that sit right next to a dark outline (a light halo on
    grass). The canvas size is kept so the building fits don't move."""
    from scipy import ndimage
    a = np.array(im)
    for _ in range(rounds):
        al = a[..., 3] > 0
        rgb = a[..., :3].astype(int)
        lum = rgb.mean(axis=2)
        sat = rgb.max(axis=2) - rgb.min(axis=2)
        ring = al & ndimage.binary_dilation(~al)
        darkest = ndimage.grey_erosion(np.where(al, lum, 999), size=(5, 5))
        halo = ring & (lum > 170) & (sat < 50) & (lum - darkest > 60)
        if not halo.any():
            break
        a[halo, 3] = 0
    return Image.fromarray(a, 'RGBA')


def drop_specks(im, keep=0.02):
    """Removes loose bits (a stray leaf, a speck of the neighbour) smaller than `keep` of the biggest shape."""
    from scipy import ndimage
    a = np.array(im)
    lab, n = ndimage.label(a[..., 3] > 0)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        small = [i + 1 for i, s in enumerate(sizes) if s < keep * sizes.max()]
        a[np.isin(lab, small), 3] = 0
    out = Image.fromarray(a, 'RGBA')
    return out.crop(out.getbbox())


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    os.makedirs(OUT, exist_ok=True)
    made = []
    for sheet, names in SHEETS:
        src = find(sys.argv[1:], sheet)
        row = cut_out(gemini_open(src).convert('RGBA'))
        for name, piece in zip(names, split_row(row, len(names))):
            piece = drop_specks(_clean_edges(piece))
            if name in LEAKS:
                piece = clear_leaks(piece, LEAKS[name])
            piece = trim_halo(piece)
            piece.save(os.path.join(OUT, name + '.png'), optimize=True)
            made.append((name, piece.size))
            print('  %-20s %dx%d' % (name, piece.width, piece.height))
    # a contact sheet to check by eye
    prev = os.path.join(ROOT, 'tools', 'preview')
    os.makedirs(prev, exist_ok=True)
    pics = [Image.open(os.path.join(OUT, n + '.png')) for n, _ in made]
    W = sum(p.width for p in pics[:12]) + 12 * 8
    sheet = Image.new('RGBA', (max(W, 1600), 2 * max(p.height for p in pics) + 24), (60, 140, 70, 255))
    x, y, rowh = 4, 4, 0
    for p in pics:
        if x + p.width > sheet.width:
            x, y = 4, y + rowh + 8
        sheet.alpha_composite(p, (x, y))
        x, rowh = x + p.width + 8, max(rowh, p.height)
    sheet.save(os.path.join(prev, 'gemini_pack_5_buildings.png'))
    print('wrote %d buildings to %s' % (len(made), OUT))


if __name__ == '__main__':
    main()
