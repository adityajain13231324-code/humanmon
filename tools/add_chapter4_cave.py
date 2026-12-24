"""Chapter 4's way in: the gap at the back of Sable Ink Cave (Jun's hook at the end of Chapter 3).

The cave's north-west pocket, just behind the Ink Warden's ring, gets a short passage north: a fall of rubble
(gone once Jun has told you about the gap, flag cs_jun_left), a STEP gap one cell across, and two floor cells that
lead up into the Drowned Stair and down to the Mire Path. Fresh ink on the wall beside the gap: a lantern inside six
circles, the hooded writer's first sketch.

    python tools/chapter4_kit.py         # first, for the rubble and the sketch
    python tools/add_chapter4_cave.py    # patches data/maps/sable_ink_cave.json and redraws the cave picture

Safe to run again: it only ever sets the same cells and entries.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

import make_sable_art as sable
import chapter4_kit as kit
from pixelart import hexc, new, rect, hline, ellipse, rng

ROOT = sable.ROOT
MAP = sable.MAP
T = 32
PASSAGE = [(7, 2), (8, 2), (7, 3), (8, 3)]
GAP = [(7, 4), (8, 4)]
RUBBLE = [(7, 5), (8, 5)]
SKETCH = (6, 4)          # the wall cell the sketch is drawn on (you read it from (7, 5), facing left... or up)
SKETCH_SIGN = (6, 5)


def patch_map():
    m = json.load(open(MAP, encoding='utf-8'))
    blocked = [list(r) for r in m['blocked']]
    terrain = [list(r) for r in m['terrain']]
    for (x, y) in PASSAGE + GAP:
        blocked[y][x] = '.'
        terrain[y][x] = '.'
    m['blocked'] = [''.join(r) for r in blocked]
    m['terrain'] = [''.join(r) for r in terrain]
    warps = [w for w in m.get('warps', []) if w.get('to') != 'mire_path']
    warps += [{'x': x, 'y': 2, 'kind': 'step', 'to': 'mire_path', 'spawn': 'from_cave', 'quiet': True} for x in (7, 8)]
    m['warps'] = warps
    m.setdefault('spawns', {})['from_mire'] = [7, 3, 'down']
    m['step_gaps'] = [g for g in m.get('step_gaps', []) if g.get('id') != 'sable_mire_gap'] + \
        [{'id': 'sable_mire_gap', 'cells': [list(c) for c in GAP]}]
    m['overlays'] = [o for o in m.get('overlays', []) if 'cave_rubble' not in str(o.get('texture', ''))] + \
        [{'texture': 'res://assets/overworld/kit/chapter4/props/cave_rubble.png', 'x': 7 * T, 'y': 5 * T - 14,
          'blocks': [list(c) for c in RUBBLE], 'hide_if': 'cs_jun_left'}]
    m['signs'] = [s for s in m.get('signs', []) if s.get('id') != 'sable_ink_sketch'] + \
        [{'id': 'sable_ink_sketch', 'cells': [list(SKETCH_SIGN)]}]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(m, f, indent=1)
        f.write('\n')


def paint_extra():
    path = os.path.join(sable.OUT, 'sable_ink_cave_ground.png')
    img = Image.open(path).convert('RGBA')
    d = ImageDraw.Draw(img)
    # the gap: a black drop with cold marsh air rising out of it
    for (x, y) in GAP:
        x0, y0 = x * T, y * T
        rect(d, x0, y0 + 2, T, T - 4, hexc('07060b'))
        hline(d, x0, y0 + 2, T, sable.FLOOR_D)
        hline(d, x0, y0 + T - 3, T, sable.FACE_D)
        r = rng('gapedge', x)
        for k in range(4):                                    # crumbled lips
            ellipse(d, x0 + r.randint(0, 24), y0 + T - 6, 7, 4, sable.FLOOR_D)
    mist = new(img.width, img.height)
    md = ImageDraw.Draw(mist)
    for k in range(6, 0, -1):
        rad = k * 9
        md.ellipse([8 * T - rad, 3 * T - rad * 0.8, 8 * T + rad, 3 * T + rad * 0.8], fill=(120, 170, 130, 12))
    img.alpha_composite(mist.filter(ImageFilter.GaussianBlur(4)))
    # the passage's top fades into the dark of the Drowned Stair
    for k in range(12):
        lay = new(img.width, img.height)
        ImageDraw.Draw(lay).rectangle([7 * T, 2 * T, 9 * T - 1, 2 * T + 18 - k], fill=(8, 10, 12, 18))
        img.alpha_composite(lay)
    # a dark tunnel mouth in the face above the passage: the way down to the Drowned Stair
    d = ImageDraw.Draw(img)
    x0, x1 = 7 * T + 4, 9 * T - 4
    d.rectangle([x0, 1 * T + 2, x1, 2 * T + 4], fill=hexc('0a090f'))
    d.pieslice([x0, 1 * T - 12, x1, 1 * T + 20], 180, 360, fill=hexc('0a090f'))
    d.arc([x0 - 3, 1 * T - 15, x1 + 3, 1 * T + 23], 180, 360, fill=sable.FACE_L, width=3)
    for (px, py) in ((x0 - 4, 1 * T + 4), (x1 + 1, 1 * T + 4)):
        rect(d, px, py, 4, T - 2, sable.FACE_L)
    for k in range(5):                                        # steps going down into the dark
        hline(d, x0 + 6, 1 * T + 10 + k * 5, x1 - x0 - 12, (60 - k * 10, 62 - k * 10, 70 - k * 10, 255))
    # the sketch on the wall beside the gap
    sk = kit.ink_sketch()
    img.alpha_composite(sk, (SKETCH[0] * T - 6, SKETCH[1] * T - 4))
    img.save(path, optimize=True)


def main():
    patch_map()
    sable.main()
    paint_extra()
    print('sable ink cave: gap to the Mire Path added')


if __name__ == '__main__':
    main()
