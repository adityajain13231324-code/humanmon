"""Cuts the owner's Gemini pack 9 Kogane buildings (one big building per picture) out of their white background.

    python tools/use_gemini_pack_9.py "<aj folder (storing stuff)/gemini_pack_9>"

Pack 9 replaced pack 5's Kogane houses, which Gemini had drawn five to a sheet (about 250 pixels each, so they
smeared when shrunk onto the map). Each picture here is one 1024 x 1024 building (prompts:
docs/GEMINI_ASSET_PROMPTS_9.txt). Same clean-up as pack 5: gemini_open() (watermark), cut_out (white sheet made
see-through), loose specks dropped, the pale rim next to the outline removed. The cut-outs go to
tools/art/buildings/kg9_<name>.png; tools/make_kogane_art.py fits them onto the plots through
tools/gemini_buildings.py (LOOK says where each door, window and lamp is).
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_pack_5 import OUT, clear_leaks, drop_specks, trim_halo  # noqa: E402
from use_gemini_packs_2_3 import ROOT, cut_out, find  # noqa: E402

NAMES = ['kg9_house_slate', 'kg9_house_lantern', 'kg9_house_indigo', 'kg9_house_garden', 'kg9_house_potter',
         'kg9_house_fisher', 'kg9_house_corner', 'kg9_house_small', 'kg9_inn', 'kg9_mill']
# White sheet the outline-stopping cut-out can't reach: trapped between the persimmon branch and the roof, in the
# gaps of the bamboo fence, and the pale glow Gemini painted round the inn's lanterns. Box = (x0, y0, x1, y1) as
# fractions of the cut-out; only near-white is grown from outside, so the grey roofs, the white storehouse wall and
# the laundry (all outside these boxes anyway) are never touched.
LEAKS = {
    'kg9_house_corner': ((0.0, 0.0, 0.6, 0.4), dict(grow_min=228, grow_sat=22)),
    'kg9_house_garden': ((0.0, 0.6, 0.2, 1.0), dict(grow_min=228, grow_sat=22)),
    'kg9_inn': [((0.0, 0.6, 0.12, 0.78), dict(grow_min=200, grow_sat=60)),
                ((0.88, 0.6, 1.0, 0.78), dict(grow_min=200, grow_sat=60))],
}


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    os.makedirs(OUT, exist_ok=True)
    pics = []
    for name in NAMES:
        src = find(sys.argv[1:], name)
        piece = cut_out(gemini_open(src).convert('RGBA'))
        piece = piece.crop(piece.getbbox())
        piece = drop_specks(_clean_edges(piece))
        spots = LEAKS.get(name, [])
        for box, how in (spots if isinstance(spots, list) else [spots]):
            piece = clear_leaks(piece, box, **how)
        piece = trim_halo(piece)
        piece.save(os.path.join(OUT, name + '.png'), optimize=True)
        pics.append(piece)
        print('  %-20s %dx%d' % (name, piece.width, piece.height))
    prev = os.path.join(ROOT, 'tools', 'preview')
    os.makedirs(prev, exist_ok=True)
    sheet = Image.new('RGBA', (5 * 420, 2 * 420), (60, 140, 70, 255))
    for i, p in enumerate(pics):
        q = p.copy()
        q.thumbnail((410, 410))
        sheet.alpha_composite(q, ((i % 5) * 420 + 5, (i // 5) * 420 + 5))
    sheet.save(os.path.join(prev, 'gemini_pack_9_buildings.png'))
    print('wrote %d buildings to %s' % (len(pics), OUT))


if __name__ == '__main__':
    main()
