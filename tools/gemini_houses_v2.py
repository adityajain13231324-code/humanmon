"""Gemini redraws of the rough houses (Dec 21 2026): Hopewell's two flat-roofed houses, and every house that the
Chapter 2 and 3 kits drew in code (Clockspire, the Old Quarter, Skystep Haven).

The owner's Gemini ("Humanmon Repository Analysis" chat) drew them a few to a picture on flat magenta, in the same
3/4 pixel-art style as the Kogane pack 9 houses (prompts: docs/GEMINI_ASSET_PROMPTS_9.txt, "rough houses redraw").

Cutting a picture into houses:

    python tools/gemini_houses_v2.py <picture.png> <name> [<name> ...]

The houses are taken left to right, row by row, and saved as tools/art/buildings/<name>.png. Hopewell's keep their
old names (hw_brick_house, hw_porch_house) and go through tools/gemini_buildings.py like before. The kit houses are
saved as gem_<kit name>.png; tools/chapter2_kit.py and tools/chapter3_kit.py then use them in place of the
drawn-in-code house (kit_picture below), on the same plot, with the door on the same column, so walking and doors
don't change. LOOK in tools/gemini_buildings.py says where each one's door and sign are.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gemini_buildings as gb  # noqa: E402

T = 32
ART = gb.ART


def cut_magenta(img):
    a = np.array(img.convert('RGBA')).astype(int)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    bg = (r > 160) & (b > 160) & (g < 120) & (np.abs(r - b) < 80)
    lab, _ = ndimage.label(bg)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    sheet = np.isin(lab, list(edge))
    # magenta trapped inside a house (between a porch post and a wall): any big magenta patch counts as sheet
    sizes = ndimage.sum(bg, lab, index=np.arange(lab.max() + 1))
    sheet |= np.isin(lab, [i for i, s in enumerate(sizes) if i and s > 60])
    pink = ((r + b) / 2 - g > 60) & ~sheet
    sheet |= pink & ndimage.binary_dilation(sheet, iterations=2)
    a[:, :, 3] = np.where(sheet, 0, 255)
    return a.astype(np.uint8)


def cut_sheet(path, n):
    from gemini_watermark import gemini_open
    a = cut_magenta(gemini_open(path))
    solid = a[:, :, 3] > 0
    grown = ndimage.binary_dilation(solid, iterations=6)       # a chimney or a lamp stays with its house
    lab, k = ndimage.label(grown)
    sizes = ndimage.sum(solid, lab, index=np.arange(1, k + 1))
    keep = sorted(np.argsort(sizes)[::-1][:n] + 1)
    boxes = []
    for i in keep:
        ys, xs = np.nonzero((lab == i) & solid)
        boxes.append((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1, i))
    rows = []
    for b in sorted(boxes, key=lambda b: b[1]):                  # group into rows by their vertical middle
        mid = (b[1] + b[3]) / 2
        for row in rows:
            if abs(row[0] - mid) < (b[3] - b[1]) / 2:
                row[1].append(b)
                break
        else:
            rows.append([mid, [b]])
    out = []
    for _, row in sorted(rows, key=lambda r: r[0]):
        for x0, y0, x1, y1, i in sorted(row):
            piece = a[y0:y1, x0:x1].copy()
            piece[~((lab[y0:y1, x0:x1] == i) & solid[y0:y1, x0:x1]), 3] = 0
            out.append(Image.fromarray(piece, 'RGBA'))
    return out


def kit_picture(name, w, h, door_col, kit_size, sign=None):
    """The Gemini house for kit house `name`, fitted the way the kits place their houses: a picture centred on the
    w x h plot, its bottom on the plot's bottom edge, the drawn door on column door_col. None if there is none."""
    path = os.path.join(ART, 'gem_' + name + '.png')
    look = gb.LOOK.get('gem_' + name)
    if not os.path.exists(path) or look is None:
        return None
    pic = gb.defringe(Image.open(path).convert('RGBA'))
    Wp, Hp = w * T, h * T
    k = min((Wp + 8) / pic.width, (Hp + look.get('extra', 52)) / pic.height)
    sw, sh = max(1, round(pic.width * k)), max(1, round(pic.height * k))
    s = gb.firm_edge(gb.shrink(pic, (sw, sh), sharp=True))
    door_px = (Wp - sw) / 2 + look['door'] * sw                  # plot coordinates when centred
    shift = int(round(door_col * T + T / 2 - door_px))
    left = (Wp - sw) / 2 + shift                                  # the picture's left edge on the plot
    half = max(kit_size[0] / 2, Wp / 2 - left, left + sw - Wp / 2)
    cw = int(2 * half + 0.5)
    ch = max(kit_size[1], sh + 2)
    img = Image.new('RGBA', (cw, ch))
    ox = int(round(cw / 2 - Wp / 2 + left))
    img.alpha_composite(s, (ox, ch - 2 - sh))
    if sign and look.get('sign'):
        cx, cy = look['sign']
        gb.name_plate(img, ox + cx * sw, ch - 2 - sh + cy * sh, sign, look.get('sign_c'))
    return img


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    names = sys.argv[2:]
    pieces = cut_sheet(sys.argv[1], len(names))
    for name, p in zip(names, pieces):
        p = p.crop(p.getbbox())
        p.save(os.path.join(ART, name + '.png'), optimize=True)
        print('  %s: %dx%d' % (name, p.width, p.height))


if __name__ == '__main__':
    main()
