"""No white edges: checks every cut-out picture and every outdoor map for leftover white background.

    python tests/white_edges_test.py          (also run by tools/check_everything.py)

Gemini draws on a white sheet. When a cut-out keeps a bit of it, the game shows a white line round a house or prop,
a white patch inside it, or white bleeding onto the grass. Three rules catch the three ways that has happened:

  1. RIM: a pale line on the outer edge of a picture, sitting outside a darker outline (a bit of the white sheet
     the cut-out left behind; the mill and the pack 6 props had one). A pale part of the object itself, like
     Batman's grey suit or Kratos's skin, has no darker outline just inside it, so it doesn't count.
  2. TRAPPED: a pure-white patch inside a cut-out that doesn't touch the see-through outside (white sheet caught
     between a branch and a roof, between bench slats). Pictures whose big white areas are paint are listed in
     MEANT_WHITE with the reason.
  3. GRASS: white touching grass on a town picture (ground with the above layer on top), away from water, in a patch
     bigger than a pair of flowers or a stall awning's stripes. Shoreline foam is next to water, so it is skipped.

Drawn effects (lightning, webs, speed lines, light bursts in assets/battle/move_strips and fx, and the hero battle
sheets) are meant to be white at their edges and are not checked. It also checks every walking sheet on the map
(assets/overworld/people, 3x4 frames of 32x48): each frame's figure stands in the middle of its frame, with no
sliver of the next pose at the frame's edge (Kratos and Rival Jun were cut from the wrong places once). And every
pixel fix made by hand (tools/hand_fixes.json: a broken hair outline, buns and soles with no outline at the frame's
edge, white paper between Kaito's hair spikes) must still be in its picture. The test first runs each rule on a picture made
broken on purpose, so a rule that stopped working fails loudly instead of passing everything.
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CUTOUT_DIRS = ['assets/overworld', 'assets/ui', 'assets/portraits', 'assets/battle/trainers',
               'tools/art/buildings', 'tools/art/props']
TRAPPED_DIRS = ['tools/art/buildings', 'tools/art/props']   # full-size cut-outs, where trapped sheet shows up
RIM_LIMIT = 20        # pixels in one pale rim; the largest meant one today is 13 (the notice board's papers)
TRAPPED_LIMIT = 150   # pixels of enclosed pure white in a full-size cut-out
GRASS_LIMIT = 60      # pixels of white on grass; flower pairs are 28, the stall awning stripes 38
MEANT_WHITE = {
    'hw_blue_house': 'white wooden siding',
    'hw_red_house': 'cream plaster wall',
    'hw_lab': 'white lab walls',
    'hw_brick_house': 'the attic window\'s painted white frame',
    'kg9_mill': 'the water wheel\'s foam',
}
EIGHT = np.ones((3, 3), bool)

checks = 0
failures = []


def check(ok, what):
    global checks
    checks += 1
    if not ok:
        failures.append(what)
        print('FAIL ' + what)


def rgba(path):
    return np.array(Image.open(path).convert('RGBA')).astype(int)


def biggest(mask):
    """Size and centre (x, y) of the largest 8-connected patch in mask."""
    lab, n = ndimage.label(mask, structure=EIGHT)
    if not n:
        return 0, None
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    i = int(np.argmax(sizes)) + 1
    ys, xs = np.nonzero(lab == i)
    return int(sizes.max()), (int(xs.mean()), int(ys.mean()))


def rim(a):
    """Pale pixels on the outer edge with a much darker solid pixel close inside: left-over white sheet."""
    al = a[..., 3]
    solid = al >= 128
    edge = solid & ndimage.binary_dilation(al < 32)
    rgb = a[..., :3]
    lum, mn = rgb.mean(axis=2), rgb.min(axis=2)
    sat = rgb.max(axis=2) - mn
    darkest = ndimage.grey_erosion(np.where(solid, lum, 999), size=(5, 5))
    return biggest(edge & (mn >= 200) & (sat <= 40) & (lum - darkest >= 70))


def trapped(a):
    """The largest pure-white patch that is closed in on every side by the object."""
    al = a[..., 3]
    rgb = a[..., :3]
    mn = rgb.min(axis=2)
    white = (al >= 128) & (mn >= 246) & (rgb.max(axis=2) - mn <= 10)
    outside = ndimage.binary_dilation(al < 32, structure=EIGHT)
    lab, n = ndimage.label(white, structure=EIGHT)
    best, where = 0, None
    for i, sl in enumerate(ndimage.find_objects(lab)):
        part = lab[sl] == i + 1
        if outside[sl][part].any() or part.sum() <= best:
            continue
        ys, xs = np.nonzero(part)
        best, where = int(part.sum()), (sl[1].start + int(xs.mean()), sl[0].start + int(ys.mean()))
    return best, where


def on_grass(a):
    """The largest patch of white touching grass, away from water (foam is meant to be white)."""
    rgb = a[..., :3]
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    white = (rgb.min(axis=2) > 215) & (rgb.max(axis=2) - rgb.min(axis=2) < 35)
    grass = (g > r + 25) & (g > b + 25)
    water = (b > r + 40) & (b > g + 10)
    return biggest(white & ndimage.binary_dilation(grass) & ~ndimage.binary_dilation(water, iterations=4))


def self_test():
    """Each rule must catch a picture broken on purpose, and leave a clean one alone."""
    house = np.zeros((60, 60, 4), int)
    house[20:44, 20:44] = (40, 30, 30, 255)            # dark outline
    house[22:42, 22:42] = (150, 100, 60, 255)          # wood
    good = house.copy()
    house[19, 18:46] = (255, 255, 255, 255)            # a white rim above the outline
    check(rim(house)[0] >= RIM_LIMIT, 'self-test: the rim rule catches a white line round a dark outline')
    check(rim(good)[0] == 0, 'self-test: the rim rule leaves a clean picture alone')
    pale = good.copy()
    pale[20:44, 20:44] = (225, 225, 230, 255)          # a pale object with no outline (a grey suit)
    check(rim(pale)[0] == 0, 'self-test: the rim rule leaves a pale object without a dark outline alone')
    box = good.copy()
    box[26:38, 26:38] = (255, 255, 255, 255)
    check(trapped(box)[0] >= TRAPPED_LIMIT - 10, 'self-test: the trapped rule catches white closed inside')
    check(trapped(good)[0] == 0, 'self-test: the trapped rule leaves a clean picture alone')
    # the shrink every cut-out goes through keeps edge colours true (it used to make them up to twice too bright:
    # Pillow premultiplies RGBA itself, and the tool premultiplied again, which left a light rim round everything)
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import gemini_buildings
    import use_gemini_packs_2_3
    edge = np.zeros((2, 2, 4), np.uint8)
    edge[0] = (100, 60, 50, 255)                       # top half solid, bottom half see-through
    for name, fn in (('pack shrink', lambda im: use_gemini_packs_2_3.shrink(im, (1, 1))),
                     ('building shrink', lambda im: gemini_buildings.shrink(im, (1, 1))),
                     ('sharp building shrink', lambda im: gemini_buildings.shrink(im, (1, 1), sharp=True))):
        px = np.array(fn(Image.fromarray(edge, 'RGBA'))).astype(int)[0, 0]
        check(px[3] == 255 and abs(px[:3] - np.array([100, 60, 50])).max() <= 3,
              'self-test: the %s keeps an edge pixel its own colour (got %s)' % (name, tuple(px[:3])))
    field = np.zeros((80, 80, 4), int)
    field[...] = (90, 170, 70, 255)
    field[10:14, 10:14] = (250, 250, 250, 255)         # a flower
    field[0:80, 70:80] = (70, 120, 220, 255)           # water
    field[30:80, 68:70] = (245, 245, 250, 255)         # foam on the shore
    check(on_grass(field)[0] < GRASS_LIMIT, 'self-test: the grass rule leaves flowers and shore foam alone')
    field[50:52, 5:45] = (255, 255, 255, 255)          # a white rim on the grass
    check(on_grass(field)[0] >= GRASS_LIMIT, 'self-test: the grass rule catches white bleeding onto grass')
    sheet = np.zeros((192, 96, 4), int)
    for r in range(4):
        for c in range(3):
            sheet[r * 48 + 4:r * 48 + 46, c * 32 + 6:c * 32 + 26, 3] = 255
    check(walk_frames(sheet) == (0.0, 0), 'self-test: the walking rule leaves a well-cut sheet alone')
    sheet = np.zeros((192, 96, 4), int)
    for r in range(4):
        for c in range(3):
            sheet[r * 48 + 4:r * 48 + 46, c * 24 + 4:c * 24 + 20, 3] = 255   # cut on a 24 px grid, like Kratos was
    off, stray = walk_frames(sheet)
    check(off > WALK_OFF_CENTRE and stray > WALK_SLIVER, 'self-test: the walking rule catches a sheet cut in the wrong places')


WALK_OFF_CENTRE = 4      # px a walking frame's figure may sit off the middle (a cape or a stride, not a bad cut)
WALK_SLIVER = 4          # px of stray picture allowed touching a frame's left or right edge


def walk_frames(a):
    """The worst (px off the middle, stray px at a frame edge) over the 12 frames of a 96x192 walking sheet."""
    solid = a[..., 3] > 0
    worst, stray = 0.0, 0
    for r in range(4):
        for c in range(3):
            f = solid[r * 48:(r + 1) * 48, c * 32:(c + 1) * 32]
            if not f.any():
                continue
            lab, n = ndimage.label(f)
            sizes = ndimage.sum(f, lab, range(1, n + 1))
            main = int(np.argmax(sizes)) + 1
            xs = np.nonzero((lab == main).any(0))[0]
            worst = max(worst, abs((xs.min() + xs.max()) / 2 - 15.5))
            for k in range(1, n + 1):
                cols = np.nonzero((lab == k).any(0))[0]
                if k != main and (cols.min() == 0 or cols.max() == 31):
                    stray += int(sizes[k - 1])
    return worst, stray


def walkers():
    seen = 0
    for path in sorted(glob.glob(os.path.join(ROOT, 'assets', 'overworld', 'people', '**', '*.png'), recursive=True)):
        if Image.open(path).size != (96, 192):
            continue
        seen += 1
        rel = os.path.relpath(path, ROOT).replace('\\', '/')
        off, stray = walk_frames(rgba(path))
        check(off <= WALK_OFF_CENTRE, '%s: a walking frame figure is %.1f px off the middle' % (rel, off))
        check(stray <= WALK_SLIVER, '%s: %d px of another pose stick into a walking frame' % (rel, stray))
    check(seen >= 50, 'found the walking sheets (%d)' % seen)


def cutouts():
    seen = 0
    for d in CUTOUT_DIRS:
        for path in sorted(glob.glob(os.path.join(ROOT, d, '**', '*.png'), recursive=True)):
            a = rgba(path)
            if (a[..., 3] >= 128).all():
                continue                                # no see-through part: nothing to have a rim
            seen += 1
            rel = os.path.relpath(path, ROOT).replace('\\', '/')
            size, at = rim(a)
            check(size < RIM_LIMIT, '%s has a white rim of %d px at %s' % (rel, size, at))
            name = os.path.splitext(os.path.basename(path))[0]
            if any(rel.startswith(t) for t in TRAPPED_DIRS) and name not in MEANT_WHITE:
                size, at = trapped(a)
                check(size < TRAPPED_LIMIT, '%s has %d px of white sheet trapped inside at %s' % (rel, size, at))
    check(seen > 100, 'found the cut-out pictures (%d)' % seen)


def hand_fixes():
    """Every pixel fix in tools/hand_fixes.json is still in its picture (a tool that remakes it puts them back)."""
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import apply_hand_fixes
    fixes = apply_hand_fixes.load()
    for rel, fix in fixes.items():
        bad = apply_hand_fixes.wrong_pixels(rel, fix)
        check(not bad, '%s lost %d hand-fixed pixels (first at %s): run python tools/apply_hand_fixes.py' % (rel, len(bad), bad[:1]))
    check(len(fixes) >= 12, 'found the hand fixes (%d pictures)' % len(fixes))


def maps():
    seen = 0
    for path in sorted(glob.glob(os.path.join(ROOT, 'data', 'maps', '*.json'))):
        m = json.load(open(path, encoding='utf-8'))
        if m.get('indoor') or not m.get('ground'):
            continue
        ground = os.path.join(ROOT, m['ground'].replace('res://', ''))
        if not os.path.exists(ground):
            continue
        img = Image.open(ground).convert('RGBA')
        if m.get('above') and os.path.exists(os.path.join(ROOT, m['above'].replace('res://', ''))):
            img.alpha_composite(Image.open(os.path.join(ROOT, m['above'].replace('res://', ''))).convert('RGBA'))
        seen += 1
        size, at = on_grass(np.array(img).astype(int))
        tile = (at[0] // 32, at[1] // 32) if at else None
        check(size < GRASS_LIMIT, '%s has %d px of white on the grass at tile %s' % (m.get('id', path), size, tile))
    check(seen >= 5, 'found the town pictures (%d)' % seen)


if __name__ == '__main__':
    self_test()
    cutouts()
    walkers()
    hand_fixes()
    maps()
    print('WHITE EDGES: %d checks, %d failures' % (checks, len(failures)))
    sys.exit(1 if failures else 0)
