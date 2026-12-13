"""Cuts the rest of the owner's Gemini pack 6 (town props and the partner's bond bubbles) for the game.

    python tools/use_gemini_pack_6_world.py <folder with the unzipped pack 6 pictures>

hopewell_props.png and kogane_props.png (14 objects each on white, in the order the prompts list them)
-> tools/art/props/<name>.png, full size with a see-through background. tools/gemini_props.py shrinks them onto
the map objects when tools/make_town.py and tools/make_kogane_art.py build the town pictures.
hero_bond_emotes.png (8 speech bubbles in a row) -> assets/ui/emotes/bond_<name>.png, 24x24 like the other
bubbles (tools/use_gemini_pack_3_v2.py): the partner's moods on the map.
Every picture goes through gemini_open() (Gemini watermark removal), like all Gemini art.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_buildings import defringe  # noqa: E402
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_packs_2_3 import ROOT, _is_white, cut_out, find, shrink  # noqa: E402

OUT = os.path.join(ROOT, 'tools', 'art', 'props')
EMOTES = os.path.join(ROOT, 'assets', 'ui', 'emotes')
BOND = ['hearts', 'smile', 'flex', 'trophy', 'moon', 'worry', 'sparkle', 'note_star']
EMOTE = 24

SHEETS = {
    'hopewell_props': ['hw_mailbox', 'hw_fence', 'hw_fence_corner', 'hw_bench', 'hw_lamp', 'hw_tree', 'hw_bush',
                       'hw_flowerbed', 'hw_hydrant', 'hw_well', 'hw_board', 'hw_bike', 'hw_pine', 'hw_pond'],
    'kogane_props': ['kg_stone_lantern', 'kg_lantern_post', 'kg_bamboo', 'kg_bamboo_fence', 'kg_sakura', 'kg_bonsai',
                     'kg_basin', 'kg_bench', 'kg_bridge', 'kg_koi_pond', 'kg_barrels', 'kg_cloth_rack',
                     'kg_shrine_post', 'kg_step_stone'],
}
# white patches enclosed by the object that are background, not paint: the sky between bamboo stalks, behind the
# well's roof, between the bench's slats, the bridge's railing bars and the fence's pickets (found by
# tests/white_edges_test.py). The number is how close to pure white a pixel must be to go: the fence's pickets are
# cream paint, so only pure white goes there.
HOLES = {'kg_bamboo': 26, 'hw_well': 26, 'hw_bench': 26, 'kg_bridge': 26, 'hw_fence': 8, 'hw_fence_corner': 8}


def split(im, count, gap=14):
    """The objects on one sheet in reading order (rows top to bottom, left to right)."""
    a = np.array(im)[..., 3] > 0
    lab, _ = ndimage.label(ndimage.binary_dilation(a, iterations=gap))
    boxes = []
    for ys, xs in ndimage.find_objects(lab):
        if ys.stop - ys.start >= 2 * gap + 6:
            boxes.append((ys.start + gap, xs.start + gap, ys.stop - gap, xs.stop - gap))
    boxes.sort(key=lambda b: (b[0] + b[2]) / 2)
    rows, cur = [], []
    for b in boxes:
        if cur and (b[0] + b[2]) / 2 - (cur[-1][0] + cur[-1][2]) / 2 > max(60, (cur[-1][2] - cur[-1][0]) * 0.6):
            rows.append(cur)
            cur = []
        cur.append(b)
    rows.append(cur)
    ordered = [b for r in rows for b in sorted(r, key=lambda b: b[1])]
    assert len(ordered) == count, ('expected %d objects, found %d' % (count, len(ordered)))
    out = []
    for y0, x0, y1, x1 in ordered:
        piece = im.crop((max(0, x0), max(0, y0), x1, y1))
        out.append(piece.crop(piece.getbbox()))
    return out


def clear_holes(piece, tol=26, smallest=12):
    a = np.array(piece)
    white = _is_white(a[..., :3].astype(int), tol) & (a[..., 3] > 0)
    lab, n = ndimage.label(white)
    for i in range(1, n + 1):
        m = lab == i
        if m.sum() >= smallest:
            a[m, 3] = 0
    return Image.fromarray(a, 'RGBA')


def bond_emotes(folders):
    im = cut_out(gemini_open(find(folders, 'hero_bond_emotes')).convert('RGBA'))
    pieces = split(im, len(BOND), gap=4)
    side = max(max(p.width, p.height) for p in pieces)   # one scale for all, so they're the same size
    for name, p in zip(BOND, pieces):
        k = EMOTE / side
        small = shrink(p, (max(1, round(p.width * k)), max(1, round(p.height * k))))
        out = Image.new('RGBA', (EMOTE, EMOTE))
        out.alpha_composite(small, ((EMOTE - small.width) // 2, EMOTE - small.height))   # tail at the bottom
        _clean_edges(out).save(os.path.join(EMOTES, 'bond_' + name + '.png'))
    print('bond emotes', len(pieces))


def main(folders):
    bond_emotes(folders)
    os.makedirs(OUT, exist_ok=True)
    for sheet, names in SHEETS.items():
        im = cut_out(gemini_open(find(folders, sheet)).convert('RGBA'))
        for name, piece in zip(names, split(im, len(names))):
            if name in HOLES:
                piece = clear_holes(piece, HOLES[name])
            piece = defringe(piece)
            piece.save(os.path.join(OUT, name + '.png'))
            print(name, piece.size)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
