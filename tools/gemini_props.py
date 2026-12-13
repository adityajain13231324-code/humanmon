"""Gemini pack 6 props on the town maps (used by tools/make_town.py and tools/make_kogane_art.py).

The full-size cut-outs live in tools/art/props/ (made by tools/use_gemini_pack_6_props.py from the owner's pack).
swap(name, old) shrinks one into the box of the code-drawn picture it replaces, standing on the same bottom edge
and centred, so every object keeps its footprint, its walk-grid cells and the part that hangs over people.
If the cut-out is missing, the code-drawn picture is kept.
"""
import functools
import os

from PIL import Image

import gemini_buildings

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art', 'props')

# how much of the old picture's box the new one may fill (width, height); 1.0 = all of it
FILL = {
    'hw_tree': (1.0, 1.0), 'hw_pine': (0.9, 1.0), 'hw_bush': (1.0, 0.95), 'hw_lamp': (0.8, 1.0),
    'hw_bench': (0.94, 0.8), 'hw_mailbox': (0.8, 0.95), 'hw_hydrant': (0.7, 0.8), 'hw_board': (0.95, 1.0),
    'hw_bike': (0.95, 0.8), 'kg_stone_lantern': (0.8, 1.0), 'kg_lantern_post': (0.85, 1.0),
    'kg_bamboo': (1.0, 1.0), 'kg_sakura': (1.0, 1.0), 'kg_bench': (0.94, 0.8),
}


@functools.lru_cache(maxsize=None)
def _art(name):
    path = os.path.join(ART, name + '.png')
    return Image.open(path).convert('RGBA') if os.path.exists(path) else None


def shrink(im, size):
    """The same sharp shrink the Kogane buildings use (Lanczos + a light unsharp mask, hard alpha)."""
    return gemini_buildings.shrink(im, size, sharp=True)


def available(name):
    return _art(name) is not None


def swap(name, old, flip=False):
    """The Gemini picture `name` in place of the code-drawn picture `old` (same size, same bottom edge).
    flip=True mirrors it, so rows of the same tree or lantern don't look stamped."""
    art = _art(name)
    if art is None:
        return old
    fw, fh = FILL.get(name, (1.0, 1.0))
    bw, bh = old.width * fw, old.height * fh
    k = min(bw / art.width, bh / art.height)
    w, h = max(1, round(art.width * k)), max(1, round(art.height * k))
    small = gemini_buildings.firm_edge(shrink(art, (w, h)))
    if flip:
        small = small.transpose(Image.FLIP_LEFT_RIGHT)
    out = Image.new('RGBA', old.size, (0, 0, 0, 0))
    out.alpha_composite(small, ((old.width - w) // 2, old.height - h))
    return out
