"""The Lantern Lagoon at night (Chapter 4): where Lanternwick's lost lights drifted.

Marisol rows you out from the town pier and ties up at the south dock. Reed islets and broken boardwalks under the
stars; three lost lights bob on the water, each a little puzzle away:
  - west:  along the old boardwalk to the reed islet
  - east:  a STEP gap where the boardwalk sank
  - north-west: a raft of lily pads spinning in a whirlpool: STILL holds it so you can step across
Flick, the fading lantern-spirit, waits on the boardwalk by the dock. Jun stands on the far north islet: his crystal
pulls one of the lights out of the water, and it's his own memory.

    python tools/chapter4_kit.py         # first, if a kit piece changed
    python tools/make_lantern_lagoon.py

Writes data/maps/lantern_lagoon.json (keeps hand edits to people), the ground and above pictures in
assets/overworld/chapter4/, and tools/preview/lantern_lagoon.png.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import chapter4_kit as kit
from make_mire_path import stand
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 36, 28
MAP = os.path.join(ROOT, 'data', 'maps', 'lantern_lagoon.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'lantern_lagoon.png')
KIT = 'res://assets/overworld/kit/chapter4/props/'
ART = 'res://assets/overworld/chapter4/'

ISLETS = {'west': (3, 17, 6, 5), 'east': (28, 16, 5, 5), 'northwest': (2, 3, 6, 5), 'centre': (13, 9, 10, 6),
          'north': (14, 1, 8, 5)}
STEP_GAP = [(26, 22), (27, 22)]
WHIRL = [(8, 8), (9, 8)]
LIGHTS = {'lw_lost_light_1': (5, 19), 'lw_lost_light_2': (30, 17), 'lw_lost_light_3': (4, 5)}
SIGNS = {'lagoon_dock_sign': (15, 25)}


def islet_cells():
    out = set()
    for (x, y, w, h) in ISLETS.values():
        for xx in range(x, x + w):
            for yy in range(y, y + h):
                # round the corners off
                if (xx in (x, x + w - 1)) and (yy in (y, y + h - 1)):
                    continue
                out.add((xx, yy))
    return out


def board_cells():
    b = set()
    for x in range(16, 20):                     # the dock
        for y in range(24, 28):
            b.add((x, y))
    for y in range(15, 24):                     # north from the dock to the centre islet
        for x in (17, 18):
            b.add((x, y))
    for x in range(6, 17):                      # west to the reed islet
        b.add((x, 22))
    for x in range(19, 28):                     # east, sunk in the middle (STEP)
        b.add((x, 22))
    for y in range(18, 22):                     # up onto the east islet
        b.add((29, y))
    b.add((28, 22))
    b.add((29, 22))
    for x in range(10, 13):                     # the centre islet's west jetty to the whirlpool
        b.add((x, 8))
    b.add((12, 9))
    b.add((12, 10))
    for y in range(6, 9):                       # north to Jun's islet
        for x in (17, 18):
            b.add((x, y))
    b.add((6, 8))
    b.add((7, 8))
    for c in STEP_GAP + WHIRL:
        b.discard(c)
    return b


def walk_cells():
    w = islet_cells() | board_cells() | set(STEP_GAP) | set(WHIRL)
    for c in SIGNS.values():
        w.discard(c)
    w.discard((16, 27))
    w.discard((19, 27))
    return w


def build():
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    # the lagoon at night: deep blue-black water, blue-green reed islets, silver planks
    mt.P.update(
        grass=hexc('2e4a46'), grass_d=hexc('203834'), grass_l=hexc('3e5c56'), grass_hi=hexc('567870'), meadow=hexc('2a443e'),
        water=hexc('0e1a26'), water_d=hexc('08121c'), water_l=hexc('1e3446'), foam=hexc('3a5a6e'), bank=hexc('263028'),
        plank=hexc('5a5a66'), plank_d=hexc('383842'), plank_l=hexc('78788a'),
    )
    t = mt.Town()
    isl, b = islet_cells(), board_cells()
    for y in range(H):
        for x in range(W):
            c = (x, y)
            t.t[y][x] = '+' if c in b else ('.' if c in isl else '~')
    return t, isl, b


def paint_night(img, isl, b):
    d = ImageDraw.Draw(img)
    walk = isl | b
    # stars reflected in the water, and lily pads
    for y in range(H):
        for x in range(W):
            if (x, y) in walk:
                continue
            r = rng('lagoonstar', x, y)
            for _ in range(r.randint(0, 2)):
                px, py = x * T + r.randint(1, 30), y * T + r.randint(1, 30)
                d.point((px, py), fill=(200, 220, 255, 255) if r.random() < 0.5 else (120, 150, 200, 255))
            if r.random() < 0.07:
                lily = kit.prop('lily_' + 'abc'[r.randint(0, 2)])
                r_, g_, b_, a_ = lily.split()
                dark = Image.merge('RGBA', [c.point(lambda v: int(v * 0.5)) for c in (r_, g_, b_)] + [a_])
                img.alpha_composite(dark, (x * T, y * T))
    # the reed islets: dark reeds at their edges
    for (x, y) in sorted(isl):
        if any((x + dx, y + dy) not in walk for dx in (-1, 1) for dy in (-1, 1)) and rng('lreed', x, y).random() < 0.35:
            img.alpha_composite(kit.prop('reeds_' + 'abc'[(x + y) % 3]), (x * T, y * T - 16))
    # moonlight on the water: a soft pale path
    lay = new(img.width, img.height)
    ld = ImageDraw.Draw(lay)
    ld.ellipse([20 * T, 0, 34 * T, 12 * T], fill=(180, 200, 255, 26))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(30)))


def paint_gaps(img):
    d = ImageDraw.Draw(img)
    # the sunk boardwalk east: plank ends and the drowned boards under the water
    for (x, y) in STEP_GAP:
        for k in range(3):
            hline(d, x * T + 4, y * T + 8 + k * 8, 24, kit.BOG[2])
    for (x, y) in WHIRL:
        pass


def paint_dock(img, above):
    stand(img, above, kit.prop('ferry_boat'), 21 * T, 27 * T + 8, 26 * T, shadow=False)
    for (x, y) in ((16, 24), (19, 24), (16, 26), (19, 26)):
        rect(ImageDraw.Draw(img), x * T + (2 if x == 16 else T - 8), y * T, 6, 20, kit.INK)
    stand(img, above, kit.prop('gold_post'), 15 * T + 16, 24 * T, 23 * T + 8)


def still_things():
    return [{'id': 'lagoon_whirl', 'cells': [list(c) for c in WHIRL], 'texture': KIT + 'lily_whirl.png', 'frames': 8,
             'fps': 6, 'x': WHIRL[0][0] * T - 16, 'y': WHIRL[0][1] * T - 16, 'freeze': 5,
             'look': "A raft of lily pads spins round and round on a little whirlpool. Step on it now and you'd be thrown off."}]


def write_map():
    walk = walk_cells()
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['~'] * W for _ in range(H)]
    isl, b = islet_cells(), board_cells()
    for (x, y) in walk:
        blocked[y][x] = '.'
    for (x, y) in b | set(STEP_GAP) | set(WHIRL):
        terrain[y][x] = '+'
    for (x, y) in isl:
        terrain[y][x] = '.'
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    data = {
        'id': 'lantern_lagoon',
        'name': 'Lantern Lagoon',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': 'lantern_lagoon', 'music_fallback': 'windline_ridge', 'ambience': 'river',
        'ground': ART + 'lantern_lagoon_ground.png',
        'above': ART + 'lantern_lagoon_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [],
        'spawns': {'entrance': [17, 25, 'up'], 'from_ferry': [17, 25, 'up']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()],
        'npcs': old.get('npcs') or default_npcs(),
        'step_gaps': [{'id': 'lagoon_sunk_walk', 'cells': [list(c) for c in STEP_GAP]}],
        'still_things': still_things(),
        'overlays': [],
    }
    for k in ('music', 'music_fallback', 'ambience'):
        if k in old:
            data[k] = old[k]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    return data


def default_npcs():
    lights = [{'id': lid, 'sprite': 'lost_light', 'x': c[0], 'y': c[1], 'facing': 'down', 'move': 'still', 'hide_if': lid}
              for lid, c in LIGHTS.items()]
    return lights + [
        {'id': 'lagoon_marisol', 'sprite': 'kogane_fisher', 'x': 19, 'y': 25, 'facing': 'left', 'move': 'still'},
        {'id': 'lagoon_flick', 'sprite': 'flick', 'x': 18, 'y': 19, 'facing': 'down', 'move': 'still', 'hide_if': 'flick_met'},
        {'id': 'lagoon_jun', 'sprite': 'rival_jun', 'x': 17, 'y': 3, 'facing': 'down', 'move': 'still',
         'event': 'route_battle', 'event_if': 'lw_lights_found', 'encounter': 'lagoon_jun', 'level': 30,
         'flag': 'rival_jun_3_won', 'background': 'town_night', 'hide_if': 'lw_jun_memory',
         'leaves': {'to': [17, 7], 'flag': 'lw_jun_memory'}},
    ]


def main():
    t, isl, b = build()
    ground = mt.draw_ground(t)
    above = new(W * T, H * T)
    paint_night(ground, isl, b)
    paint_gaps(ground)
    paint_dock(ground, above)
    write_map()
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'lantern_lagoon_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'lantern_lagoon_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    print('lantern lagoon drawn:', len(walk_cells()), 'walkable cells')


if __name__ == '__main__':
    main()
