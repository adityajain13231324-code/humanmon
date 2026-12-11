"""Copies parts of the owner's Gemini pack 6 into the game.

    python tools/use_gemini_pack_6.py <folder with the unzipped pack 6 pictures>

Now: item_icons_round4.png (a 4 x 2 sheet on white) -> 24x24 icons.
  Top row:    Power Tonic, Guard Tonic, Swift Tonic, Star Salve  -> assets/ui/icons/item_<id>.png
              (replaces the stand-ins drawn by tools/make_tonic_icons.py; running that script overwrites these)
  Bottom row: TRANSFORM, SCAN, ULTIMATE, TEAM-UP                 -> assets/ui/icons/special_<id>.png
Every picture goes through gemini_open() (Gemini watermark removal), like all Gemini art.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_packs_2_3 import ICONS, cut_out, find, shrink  # noqa: E402

ROWS = [
    ["item_power_tonic", "item_guard_tonic", "item_swift_tonic", "item_star_salve"],
    ["special_transform", "special_scan", "special_ultimate", "special_teamup"],
]


def _runs(mask, gap):
    """Start/end of each stretch of True values, joining stretches closer than `gap`."""
    idx = np.where(mask)[0]
    out, start = [], idx[0]
    for p, q in zip(idx, idx[1:]):
        if q - p > gap:
            out.append((start, p + 1))
            start = q
    out.append((start, idx[-1] + 1))
    return out


def icon_grid(src, rows, size=24):
    im = cut_out(gemini_open(src).convert("RGBA"))
    alpha = np.array(im)[..., 3] > 0
    row_spans = _runs(alpha.any(axis=1), 20)
    assert len(row_spans) == len(rows), (src, len(row_spans))
    pieces = []
    for (y0, y1), names in zip(row_spans, rows):
        col_spans = _runs(alpha[y0:y1].any(axis=0), 20)
        assert len(col_spans) == len(names), (src, y0, len(col_spans))
        for (x0, x1), name in zip(col_spans, names):
            box = im.crop((x0, y0, x1, y1)).getbbox()
            pieces.append((name, im.crop((x0 + box[0], y0 + box[1], x0 + box[2], y0 + box[3]))))
    side = max(max(p.width, p.height) for _, p in pieces)   # the biggest icon fills the square
    for name, piece in pieces:
        k = (size - 2) / side
        small = shrink(piece, (max(1, round(piece.width * k)), max(1, round(piece.height * k))))
        out = Image.new("RGBA", (size, size))
        out.alpha_composite(small, ((size - small.width) // 2, (size - small.height) // 2))
        _clean_edges(out).save(os.path.join(ICONS, name + ".png"))
    print("icons", len(pieces))


def main(folders):
    icon_grid(find(folders, "item_icons_round4"), ROWS)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
