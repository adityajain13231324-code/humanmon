"""The riverside fisher's house in Kogane Crossing (kogane_house_11), redrawn.

Pack 9's fisher's house had a broken roof (a stray gable poking out behind its right end) and a warped stone base.
The owner's Gemini redrew it on a flat magenta sheet (prompt in docs/GEMINI_ASSET_PROMPTS_9.txt, "fisher's house
fix"). This cuts it out the same way as the other pack 9 houses and squares off the stone plinth: Gemini still let
the plinth's left end lean outward, so everything left of the front-left post is trimmed and given an outline, which
leaves a plinth flush with the wall that recedes to the right like every other house in town.

    python tools/use_gemini_fisher_v2.py <humanmon_kogane_fisher_house_v2.png>

Writes tools/art/buildings/kg9_house_fisher.png; then run tools/make_kogane_art.py.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art', 'buildings', 'kg9_house_fisher.png')
LEFT_POST = 195        # x of the front-left post in Gemini's 1152 x 864 picture
EAVE_BOTTOM = 440      # rows above this are roof (its left eave overhangs the post, so it stays)


def cut_magenta(img):
    a = np.array(img.convert('RGBA')).astype(int)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    bg = (r > 170) & (b > 170) & (g < 110) & (np.abs(r - b) < 70)
    # the sheet is everything magenta that touches the border
    lab, _ = ndimage.label(bg)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    sheet = np.isin(lab, list(edge))
    # anti-aliased rim: pinkish pixels next to the sheet
    pink = ((r + b) / 2 - g > 70) & ~sheet
    near = ndimage.binary_dilation(sheet, iterations=2)
    sheet |= pink & near
    a[:, :, 3] = np.where(sheet, 0, 255)
    return a


def square_plinth(a):
    H, W = a.shape[:2]
    a[EAVE_BOTTOM:, :LEFT_POST, 3] = 0
    ink = np.array([46, 40, 38])
    for y in range(EAVE_BOTTOM, H):
        if a[y, LEFT_POST, 3] and a[y, LEFT_POST + 1, 3]:
            a[y, LEFT_POST:LEFT_POST + 2, :3] = ink
    return a


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    img = gemini_open(sys.argv[1])
    a = square_plinth(cut_magenta(img))
    out = Image.fromarray(a.astype(np.uint8), 'RGBA')
    out = out.crop(out.getbbox())
    out.save(OUT, optimize=True)
    print('fisher house written:', out.size)


if __name__ == '__main__':
    main()
