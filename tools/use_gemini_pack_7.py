"""Gemini pack 7 pieces used in the game so far.

    python tools/use_gemini_pack_7.py <folder with the unzipped pack 7 pictures>

stone_summon_burst.png (8 frames in a row on black: a Stone crystal glows, cracks, bursts into a column of light
with a ring on the ground, then fades) -> assets/battle/fx/summon_burst.png and summon_burst_core.png.
The black becomes see-through (brightness = how solid), the colour is taken out (white), and the game tints it
with the hero's Stone colour; the _core strip holds only the brightest light so the centre stays white-hot.
Every frame is cut on one grid so the ring sits on the same spot: FEET (below) in each FRAME_W x FRAME_H cell.

bamboo_grove_battle_background.png -> assets/battle/backgrounds/bamboo_grove_background.png (640x360), the backdrop
for battles in the Bamboo Grove (scripts/ui/main.gd STORY_BACKGROUNDS).
bamboo_grove_props.png (15 objects on white, 3 rows of 5) -> tools/art/props/bg_<name>.png, full size with a
see-through background. tools/make_bamboo_grove.py shrinks them onto the grove map.
Every picture goes through gemini_open() (Gemini watermark removal), like all Gemini art.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_packs_2_3 import ROOT, cut_out, find  # noqa: E402
from use_gemini_pack_6_world import clear_holes, split  # noqa: E402
from gemini_buildings import defringe  # noqa: E402

FX = os.path.join(ROOT, 'assets', 'battle', 'fx')
BG = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
PROPS = os.path.join(ROOT, 'tools', 'art', 'props')
GROVE_PROPS = ['bg_bamboo', 'bg_bamboo_thin', 'bg_shoots', 'bg_fallen_bamboo', 'bg_jizo',
               'bg_rock', 'bg_boulder', 'bg_rope_post', 'bg_stumps', 'bg_dummy',
               'bg_bridge', 'bg_stone_lantern', 'bg_rails', 'bg_target_tree', 'bg_stone_ring']
# white sheet caught inside an object (between stalks, rails, branches, inside the stone ring): how close to pure white
# a closed-in patch must be to be cleared. The rocks, lantern and ring stones are pale grey, so only near-pure white
# goes there.
GROVE_HOLES = {'bg_bamboo': 26, 'bg_bamboo_thin': 26, 'bg_shoots': 26, 'bg_fallen_bamboo': 26, 'bg_rope_post': 26,
               'bg_stumps': 26, 'bg_dummy': 26, 'bg_bridge': 26, 'bg_rails': 26, 'bg_target_tree': 26,
               'bg_jizo': 8, 'bg_stone_lantern': 8, 'bg_stone_ring': 8}
FRAMES = 8
FRAME_W, FRAME_H = 200, 300
FEET = (100, 282)          # where the hero's feet (the ring's centre) sit in every frame; scripts/ui/battle_intro.gd
SCALE = 0.8


def cells(im, count):
    """The frames, split on the dark gaps between them."""
    a = np.array(im.convert('L')).astype(int)
    lit = (a > 20).any(0)
    runs, start = [], None
    for x, on in enumerate(lit):
        if on and start is None:
            start = x
        if not on and start is not None:
            runs.append((start, x))
            start = None
    if start is not None:
        runs.append((start, len(lit)))
    if len(runs) != count:      # fall back to equal cells
        w = im.width // count
        runs = [(i * w, (i + 1) * w) for i in range(count)]
    return [im.crop((x0, 0, x1, im.height)) for x0, x1 in runs]


def ring_centre(frame):
    """The ring's centre in a frame with the full ring: the widest lit row in the bottom third."""
    a = np.array(frame.convert('L')).astype(int)
    h = a.shape[0]
    best, row = -1, int(h * 0.85)
    for y in range(int(h * 0.65), h):
        xs = np.nonzero(a[y] > 60)[0]
        if len(xs) and xs[-1] - xs[0] > best:
            best, row = xs[-1] - xs[0], y
    return frame.width // 2, row


def summon_burst(folders):
    os.makedirs(FX, exist_ok=True)
    im = gemini_open(find(folders, 'stone_summon_burst')).convert('RGB')
    a = np.array(im)
    a[:3] = 0                   # the picture's top rows are a light border, not light: no grey line over the frames
    im = Image.fromarray(a)
    frames = cells(im, FRAMES)
    cx, cy = ring_centre(frames[4])
    glow = Image.new('RGBA', (FRAME_W * FRAMES, FRAME_H))
    core = Image.new('RGBA', (FRAME_W * FRAMES, FRAME_H))
    for i, f in enumerate(frames):
        lum = np.array(f).astype(float).max(2) / 255.0        # brightness = how solid the light is
        lum[lum < 0.09] = 0.0                                  # the black (and its faint haze) stays see-through
        lum *= np.clip(np.arange(lum.shape[0]) / 60.0, 0, 1)[:, None] ** 1.5   # the beam fades out at the top
        size = (round(f.width * SCALE), round(f.height * SCALE))
        small = np.array(Image.fromarray((lum * 255).astype('uint8'), 'L').resize(size, Image.LANCZOS)).astype(float) / 255
        ox, oy = FEET[0] - round(cx * SCALE), FEET[1] - round(cy * SCALE)
        for layer, alpha in ((glow, small), (core, np.clip((small - 0.55) / 0.45, 0, 1) ** 1.5)):
            a = np.zeros((size[1], size[0], 4), 'uint8')
            a[..., :3] = 255
            a[..., 3] = (np.clip(alpha, 0, 1) * 255).astype('uint8')
            piece = Image.fromarray(a, 'RGBA')
            cell = Image.new('RGBA', (FRAME_W, FRAME_H))
            cell.alpha_composite(piece, (ox, oy)) if ox >= 0 and oy >= 0 else cell.paste(piece, (ox, oy), piece)
            layer.alpha_composite(cell, (i * FRAME_W, 0))
    glow.save(os.path.join(FX, 'summon_burst.png'))
    core.save(os.path.join(FX, 'summon_burst_core.png'))
    print('summon burst', len(frames), 'frames, ring at', (cx, cy))


def grove(folders):
    im = gemini_open(find(folders, 'bamboo_grove_battle_background')).convert('RGB').resize((640, 360), Image.LANCZOS)
    im.save(os.path.join(BG, 'bamboo_grove_background.png'), optimize=True)
    os.makedirs(PROPS, exist_ok=True)
    sheet = cut_out(gemini_open(find(folders, 'bamboo_grove_props')).convert('RGBA'))
    pieces = split(sheet, len(GROVE_PROPS))
    assert len(pieces) == len(GROVE_PROPS), len(pieces)
    for name, piece in zip(GROVE_PROPS, pieces):
        piece = defringe(clear_holes(piece, GROVE_HOLES[name]) if name in GROVE_HOLES else piece)
        piece.save(os.path.join(PROPS, name + '.png'))
        print(name, piece.size)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    summon_burst(sys.argv[1:])
    grove(sys.argv[1:])
