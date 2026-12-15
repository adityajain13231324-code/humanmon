"""The owner's Gemini pack 10: the Pagoda Trial (five floors and the roof) and seven Kogane rooms.

    python tools/make_pagoda_and_kogane_rooms.py <folder with the unzipped pack 10> [more folders]

The pack came as four zips (rooms; the pagoda; backgrounds, UI and the keeper's faces; sounds). Unzip them into the
scratchpad, never the project, and pass the folders. Nothing in them is run; only the PNG, WAV and OGG files are read.
Every picture goes through gemini_open() (the sparkle mark comes off). Prompts: docs/GEMINI_ASSET_PROMPTS_10.txt.
Plan: docs/PAGODA_TRIAL_AND_KOGANE_ROOMS_PLAN.md.

Gemini drew the rooms at 64 px per tile; the game's rooms are 32 px per tile, so each picture is halved. Every walk
grid below was drawn by hand over the picture (# = blocked, . = walkable; stairs and doors you walk into are blocked
cells with a door warp on them). The Pagoda floors have their red rope painted across the stairs up: it is cut out
into its own picture (<floor>_rope.png, laid over the room until the floor's guardian is beaten) and painted over
in the room picture, so the stairs are open underneath.

Writes:
  data/maps/pagoda_floor_1..5.json, pagoda_roof.json                 the Pagoda (rules: scripts/game/pagoda.gd)
  data/maps/kogane_home_1/3/10.json, kogane_inn, kogane_dojo, kogane_bathhouse, kogane_shrine_hall.json
  assets/overworld/pagoda/<id>_ground.png (+ _rope.png)            Pagoda floors
  assets/overworld/route1_destinations/<id>_ground.png             Kogane rooms
  assets/battle/backgrounds/pagoda_hall_background.png, pagoda_roof_background.png   (640x360)
  assets/ui/pagoda_lanterns.png                                    6 x 2 lanterns (unlit row, lit row)
  assets/ui/pagoda_plaque.png                                      the floor plaque (300 px wide)
  assets/portraits/pagoda_keeper.png (+ _proud, _serious)          64x64 faces
  tools/art/buildings/kg10_pagoda.png                              the five-storey pagoda for the town
  assets/sfx/pagoda_gong, stairs_wood, rope_drop, tea_pour, lantern_light.wav
  assets/music/pagoda_climb.ogg, pagoda_final_battle.ogg, pagoda_floor_jingle.ogg
  tools/preview/pack10_*.png                                       previews to check by eye
Then run tools/make_kogane_art.py (it fits the new pagoda and writes the town's doors).
To redo one step only (the whole run takes about 11 minutes): add --only <step>, e.g. --only plaque.
"""
import glob
import json
import os
import shutil
import sys
from collections import deque

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_pack_5 import clear_leaks, drop_specks, trim_halo  # noqa: E402
from use_gemini_packs_2_3 import cut_out, portrait, shrink  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAP_DIR = os.path.join(ROOT, 'data', 'maps')
PAGODA_DIR = os.path.join(ROOT, 'assets', 'overworld', 'pagoda')
ROOM_DIR = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview')
T = 32
TOWN = 'kogane_crossing'
SHEETS = 'res://assets/battle/sheets/'
STONE_HEX = {'power': '8e4fc9', 'space': '3c78d8', 'reality': 'd23c3c', 'soul': 'e8862a', 'mind': 'e6c229',
             'time': '3fae5a'}   # Stones.COLORS


def rect(x0, y0, x1, y1):
    return [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]


def cells(*pairs):
    return [list(p) for p in pairs]


# ------------------------------------------------------------------------------------------------- the Pagoda
# One guardian per floor (scripts/game/pagoda.gd FLOORS holds the same list for the rules).
# Fight levels tuned by a climb simulation (HP carries floor to floor, tea after floor 5): a Lv 13 team of
# four should clear it, a team of three sometimes, one hero never. See docs/IMPLEMENTATION_DECISIONS.md.
GUARDIANS = [
    ('hulk', 'hulk', 12, 'power'),
    ('boba_fett', 'boba_fett', 13, 'space'),
    ('loki', 'loki', 13, 'reality'),
    ('darth_vader', 'darth_vader', 13, 'soul'),
    ('itachi', 'shinobi/itachi', 14, 'mind'),
    ('minato', 'shinobi/minato', 16, 'time'),
]
UP_LOCKED = 'A red rope blocks the stairs up. The guardian of this floor is watching.'

FLOORS = {
    'pagoda_floor_1': dict(
        pic='kg10_pagoda_floor_1', name='Pagoda - Hall of Stone',
        grid=['##############',
              '##############',
              '##############',
              '##############',
              '#####....#####',
              '####........##',
              '####........##',
              '####.......###',
              '####.......###',
              '#####....#####',
              '######..######',
              '##############'],
        signs={'pagoda_drum': cells((2, 4), (3, 4), (4, 4)),
               'pagoda_stones': rect(2, 5, 3, 9) + cells((4, 9), (5, 10)),
               'pagoda_weights': cells((11, 7), (11, 8), (9, 9), (10, 9), (10, 10))},
        keeper=(8, 9, 'left')),
    'pagoda_floor_2': dict(
        pic='kg10_pagoda_floor_2', name='Pagoda - Hall of Distance',
        grid=['##############',
              '##############',
              '##############',
              '##############',
              '#####....#####',
              '###.........##',
              '###.........##',
              '#####.....####',
              '#####.....####',
              '####......####',
              '######..######',
              '##############'],
        signs={}),
    'pagoda_floor_3': dict(
        pic='kg10_pagoda_floor_3', name='Pagoda - Hall of Mirrors',
        grid=['##############',
              '##############',
              '##############',
              '##############',
              '####.......###',
              '###.........##',
              '###.........##',
              '####.......###',
              '####......####',
              '####......####',
              '######..######',
              '##############'],
        signs={}),
    'pagoda_floor_4': dict(
        pic='kg10_pagoda_floor_4', name='Pagoda - Hall of Embers',
        grid=['##############',
              '##############',
              '##############',
              '##############',
              '##############',
              '###.........##',
              '####.......###',
              '###.........##',
              '####.......###',
              '####......####',
              '######..######',
              '##############'],
        up_row=4, signs={}),
    'pagoda_floor_5': dict(
        pic='kg10_pagoda_floor_5', name='Pagoda - Hall of Still Water',
        grid=['##############',
              '##############',
              '##############',
              '##############',
              '#####....#####',
              '####......####',
              '##........####',
              '###.......####',
              '####.......###',
              '#####......###',
              '######..######',
              '##############'],
        signs={'pagoda_garden': cells((2, 4), (3, 4), (2, 5), (3, 5)),
               'pagoda_koi': cells((10, 5), (11, 5), (10, 6), (11, 6), (10, 7), (11, 7)),
               'pagoda_tea_corner': cells((3, 8), (3, 9), (4, 9), (3, 10), (4, 10))}),
    'pagoda_roof': dict(
        pic='kg10_pagoda_roof', name='Pagoda - The Sky Platform',
        grid=['##############',
              '##############',
              '##....##....##',
              '##..........##',
              '##..........##',
              '##..........##',
              '##..........##',
              '##..........##',
              '##......#...##',
              '##......#...##',
              '##############',
              '##############'],
        roof=True, signs={'pagoda_spire': cells((6, 2), (7, 2)),
                          'pagoda_hatch_lid': cells((8, 8), (8, 9))}),
}
# Where the red rope hangs in each picture (tiles: x0, y0, x1, y1). Only clearly red pixels inside count, so the
# red pillars beside the stairs (outside the box) are never touched.
ROPE_BOX = {
    'pagoda_floor_1': (5.9, 2.8, 8.1, 4.2),
    'pagoda_floor_2': (5.9, 3.2, 8.1, 4.5),
    'pagoda_floor_3': (5.9, 2.8, 8.1, 4.3),
    'pagoda_floor_4': (5.9, 4.05, 8.1, 5.0),   # stays below the sunset window
    'pagoda_floor_5': (5.9, 3.3, 8.1, 4.5),
}
# Floor 4's stairs are short (a landing above them), so the tread height is set by hand there.
TREAD = {'pagoda_floor_4': 19}


def pagoda_maps(folders):
    os.makedirs(PAGODA_DIR, exist_ok=True)
    ids = list(FLOORS)
    for i, fid in enumerate(ids):
        f = FLOORS[fid]
        grid = [list(r) for r in f['grid']]
        h, w = len(grid), len(grid[0])
        assert all(len(r) == w for r in grid), fid
        big = gemini_open(find(folders, f['pic'] + '.png')).convert('RGB')
        assert big.size == (w * 64, h * 64), (fid, big.size)
        warps = []
        if fid in ROPE_BOX:
            big, rope = cut_rope(big, ROPE_BOX[fid], TREAD.get(fid))
            rope = half(rope, True)
            ra = np.array(rope)
            specks = int(((ra[..., 3] > 0) & (ra[..., :3].min(axis=2) >= 170)).sum())
            assert specks == 0, (fid, 'pale specks on the rope picture', specks)   # the rope is all red and brown
            rope.save(os.path.join(PAGODA_DIR, fid + '_rope.png'), optimize=True)
        half(big).save(os.path.join(PAGODA_DIR, fid + '_ground.png'), optimize=True)
        roof = f.get('roof', False)
        if not roof:
            up = f.get('up_row', 3)
            for x in (6, 7):
                assert grid[up][x] == '#' and grid[up + 1][x] == '.', (fid, 'stairs up', x)
                warps.append(dict(x=x, y=up, kind='door', dir='up', quiet=True, to=ids[i + 1], spawn='entrance',
                                  require_flag='pagoda_climb_f%d' % (i + 1), blocked_line=UP_LOCKED))
            for x in (6, 7):
                assert grid[11][x] == '#' and grid[10][x] == '.', (fid, 'stairs down', x)
                warps.append(dict(x=x, y=11, kind='door', dir='down', quiet=True, to=TOWN, spawn='from_pagoda'))
            spawns = {'entrance': [6, 10, 'up']}
        else:   # the hatch in the floor: walk down into it
            for x in (6, 7):
                assert grid[9][x] == '.' and grid[8][x] == '.', (fid, 'hatch', x)
                grid[9][x] = '#'
                warps.append(dict(x=x, y=9, kind='door', dir='down', quiet=True, to=TOWN, spawn='from_pagoda'))
            spawns = {'entrance': [6, 8, 'up']}
        blocked = [''.join(r) for r in grid]
        hero, sheet, level, stone = GUARDIANS[i]
        gx, gy = (7, 5) if roof else (7, 6)
        npc = dict(id='pagoda_guardian_%d' % (i + 1), sprite='kogane_monk', sprite_path=SHEETS + sheet + '.png',
                   actor_kind='hero', glow='#' + STONE_HEX[stone], x=gx, y=gy, facing='down', move='still',
                   event='pagoda_battle', encounter='pagoda_' + hero, level=level,
                   victory_flag='pagoda_cleared' if roof else 'pagoda_climb_f%d' % (i + 1))
        if roof:
            npc.update(hero='minato', join_level=20, prize=2000, items={'revive_shard': 2, 'star_salve': 1},
                       hide_if='pagoda_cleared')   # he joins you (stays for his joining scene)
        npcs = [npc]
        if 'keeper' in f:
            kx, ky, kf = f['keeper']
            npcs.append(dict(id='pagoda_keeper', sprite='kogane_monk', x=kx, y=ky, facing=kf, move='still'))
        signs = []
        for sid, cl in f['signs'].items():
            for c in cl:
                assert blocked[c[1]][c[0]] == '#', (fid, sid, c)
            signs.append(dict(id=sid, cells=cl))
        check_room(fid, blocked, spawns, warps, npcs, [], signs)
        data = dict(id=fid, name=f['name'], width=w, height=h, tile=T, indoor=True, music='pagoda_climb',
                    ground='res://assets/overworld/pagoda/%s_ground.png' % fid, blocked=blocked,
                    terrain=['+' * w] * h, buildings=[], signs=signs, npcs=npcs, blots=[], spawns=spawns,
                    flowers=[], sparkles=[], warps=warps, counters=[])
        write_map(fid, data)


def cut_rope(big, box, period=None):
    """Splits the red rope off a floor picture: returns (picture with the rope painted over, rope on clear).
    The rope hangs in front of the stairs and is wrapped round the two posts. Each hidden pixel is copied from the
    same column a whole number of stair treads higher up (the treads repeat every `period` pixels), so the steps
    carry on behind it, and the posts (plain upright wood) just continue."""
    a = np.array(big).astype(int)
    x0, y0, x1, y1 = (round(v * 64) for v in box)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    red = (r > 100) & (g < r * 0.5) & (b < r * 0.5)   # the rope's deep red, not sunlit orange wood
    inside = np.zeros(red.shape, bool)
    inside[y0:y1, x0:x1] = True
    mask = red & inside
    lab, n = ndimage.label(mask)
    if n:   # the rope is one long piece (plus its wraps): drop stray red specks
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        mask = np.isin(lab, [k + 1 for k, s in enumerate(sizes) if s >= 12])
    assert mask.sum() > 300, ('no rope found', box, int(mask.sum()))
    # its dark outline too, but not the light grey or cream wall pixels right beside a knot: those belong to the
    # floor, and once the rope picture is shrunk they would show as a pale speck next to the rope
    lo = np.minimum(np.minimum(r, g), b)
    pale = (lo >= 140) & (np.maximum(np.maximum(r, g), b) - lo <= 40)
    mask = ndimage.binary_dilation(mask, iterations=3) & inside & ~(pale & ~red)
    rope = np.zeros(a.shape[:2] + (4,), np.uint8)
    rope[..., :3] = a
    rope[..., 3] = np.where(mask, 255, 0)
    period = period or tread_period(a, mask)
    out = a.copy()
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys, xs):
        for k in range(1, 8):
            sy = y - k * period
            if sy >= 0 and not mask[sy, x]:
                out[y, x] = a[sy, x]
                break
    return Image.fromarray(out.astype(np.uint8), 'RGB'), Image.fromarray(rope, 'RGBA')


def tread_period(a, mask):
    """How many pixels apart the stair treads are, measured on the stairs just above the rope."""
    ys, xs = np.nonzero(mask)
    top, left, right = ys.min(), xs.min(), xs.max()
    cx0, cx1 = left + (right - left) // 4, right - (right - left) // 4
    prof = a[max(0, top - 120):top, cx0:cx1].mean(axis=(1, 2))
    prof = prof - prof.mean()
    best, period = -1e18, 20
    for p in range(10, 44):
        c = float((prof[p:] * prof[:-p]).mean())
        if c > best:
            best, period = c, p
    return period


def half(im, alpha=False):
    w, h = im.width // 2, im.height // 2
    if alpha:
        return shrink(im, (w, h))
    return im.resize((w, h), Image.BOX)


# ------------------------------------------------------------------------------------------------ Kogane rooms
# id: picture, town door it belongs to (spawn from_<house>), grid, door columns + row, signs, people, counters
ROOMS = {
    'kogane_home_1': dict(
        pic='kg10_room_home_1', name="Fumi's House", house='house_1',
        grid=['############',
              '############',
              '############',
              '############',
              '###......###',
              '#####....###',
              '#####....###',
              '##........##',
              '##........##',
              '############'],
        doors=([5, 6], 9),
        signs={'kogane_home_futon': cells((2, 3), (2, 4)),
               'kogane_home_cat': cells((4, 3), (5, 3)),
               'kogane_home_scroll': cells((6, 3), (7, 3)),
               'kogane_home_bonsai': cells((8, 3)),
               'kogane_home_chest': cells((9, 4), (9, 5), (9, 6)),
               'kogane_home_table': cells((2, 5), (3, 5), (4, 5), (2, 6), (3, 6), (4, 6))},
        npcs=[dict(id='kogane_home_fumi', sprite='lady', x=5, y=6, facing='left', move='look')]),
    'kogane_home_3': dict(
        pic='kg10_room_home_3', name='Hoshi Family House', house='house_3',
        grid=['############',
              '############',
              '############',
              '############',
              '####...#.###',
              '###...##.###',
              '###...##.###',
              '###....#..##',
              '###.......##',
              '############'],
        doors=([5, 6], 9),
        signs={'kogane_home_kitchen': cells((2, 4), (3, 4), (2, 3), (3, 3)),
               'kogane_home_veg': cells((2, 5), (2, 6)),
               'kogane_home_jar': cells((2, 7), (2, 8)),
               'kogane_home_scroll': cells((6, 3), (7, 3)),
               'kogane_home_table': cells((6, 5), (7, 5), (6, 6), (7, 6), (7, 4), (7, 7)),
               'kogane_home_toys': cells((9, 4)),
               'kogane_home_dishes': cells((9, 5), (9, 6))},
        npcs=[dict(id='kogane_home_hoshi', sprite='kogane_shopper', x=3, y=5, facing='up', move='still'),
              dict(id='kogane_home_taro', sprite='kid', x=9, y=7, facing='left', move='look')]),
    'kogane_home_10': dict(
        pic='kg10_room_home_10', name="Tomo's Workshop", house='house_10',
        grid=['############',
              '############',
              '############',
              '############',
              '####..##..##',
              '#####..##.##',
              '#####.....##',
              '##........##',
              '##........##',
              '############'],
        doors=([5, 6], 9),
        signs={'kogane_home_lantern_line': cells((2, 3), (3, 3), (4, 3), (6, 3), (7, 3), (8, 3), (9, 3)),
               'kogane_home_bamboo': cells((2, 4), (3, 4)),
               'kogane_home_lanterns': rect(2, 5, 4, 6),
               'kogane_home_futon': cells((6, 4), (7, 4)),
               'kogane_home_tea': cells((7, 5), (8, 5))},
        npcs=[dict(id='kogane_home_tomo', sprite='grandpa', x=5, y=6, facing='left', move='still')]),
    'kogane_inn': dict(
        pic='kg10_room_inn', name='Kogane Inn', house='inn',
        grid=['##################',
              '##################',
              '##################',
              '##################',
              '##################',
              '##########..##.###',
              '#####..####..#####',
              '#####..####..#####',
              '#####...........##',
              '##.........#....##',
              '##################',
              '##################'],
        doors=([8, 9], 10),
        counters=[(13, 6), (14, 6), (15, 6), (13, 7), (14, 7), (15, 7)],
        signs={'kogane_inn_stairs': cells((2, 8), (3, 8), (4, 8)),
               'kogane_inn_bonsai': cells((5, 5)),
               'kogane_inn_screen': cells((6, 5), (7, 5), (8, 5)),
               'kogane_inn_hearth': cells((7, 6), (8, 6), (7, 7), (8, 7)),
               'kogane_inn_table': cells((9, 6), (10, 6), (9, 7), (10, 7)),
               'kogane_inn_hall': cells((10, 4), (11, 4)),
               'kogane_inn_keys': cells((12, 5), (13, 5)),
               'kogane_inn_shoes': cells((11, 9))},
        npcs=[dict(id='kogane_innkeeper', sprite='librarian', x=14, y=5, facing='down', move='still'),
              dict(id='kogane_inn_guest', sprite='ranger', x=5, y=7, facing='right', move='look')]),
    'kogane_dojo': dict(
        pic='kg10_room_dojo', name='Kogane Dojo', house='dojo',
        grid=['##################',
              '##################',
              '##################',
              '##################',
              '##################',
              '#####..####.######',
              '###...........####',
              '###...........####',
              '###...........####',
              '###.............##',
              '###...........####',
              '###.............##',
              '##################',
              '##################'],
        doors=([8, 9], 12),
        signs={'kogane_dojo_scroll': cells((6, 4), (11, 4)),
               'kogane_dojo_drum': cells((3, 5), (4, 5)),
               'kogane_dojo_altar': cells((7, 5), (8, 5), (9, 5), (10, 5)),
               'kogane_dojo_rack': cells((12, 5), (13, 5), (14, 5)),
               'kogane_dojo_dummy': cells((2, 6), (2, 7), (2, 10), (2, 11), (14, 6), (15, 6), (14, 7), (15, 7)),
               'kogane_dojo_bucket': cells((14, 8), (15, 8)),
               'kogane_dojo_mats': cells((2, 8), (2, 9), (14, 10), (15, 10))},
        npcs=[dict(id='kogane_dojo_master', sprite='kogane_elder', x=9, y=6, facing='down', move='still'),
              # Two sparring matches (once each, like Kaito's): a little XP and money before the Pagoda.
              dict(id='kogane_dojo_student_a', sprite='student', x=6, y=8, facing='right', move='still',
                   event='route_battle', encounter='kogane_dojo_aki', level=11, victory_flag='kogane_dojo_aki_won',
                   prize=220, background='kogane_dojo'),
              dict(id='kogane_dojo_student_b', sprite='jogger', x=11, y=8, facing='left', move='still',
                   event='route_battle', encounter='kogane_dojo_jo', level=12, victory_flag='kogane_dojo_jo_won',
                   prize=240, background='kogane_dojo')]),
    'kogane_bathhouse': dict(
        pic='kg10_room_bathhouse', name='Kogane Bathhouse', house='bathhouse',
        grid=['################',
              '################',
              '################',
              '################',
              '#######.########',
              '################',
              '####...##...####',
              '###.##...#.#####',
              '###......#.#####',
              '######......####',
              '################',
              '################'],
        doors=([7, 8], 10),
        counters=[(7, 5), (8, 5), (7, 6), (8, 6)],
        signs={'kogane_bath_lockers': rect(2, 4, 2, 9) + rect(13, 4, 13, 9),
               'kogane_bath_blue': cells((5, 5)),
               'kogane_bath_red': cells((10, 5)),
               'kogane_bath_mural': cells((4, 5), (6, 5), (9, 5), (11, 5)),
               'kogane_bath_scale': cells((12, 5), (12, 6)),
               'kogane_bath_bench': cells((4, 7), (5, 7), (3, 9), (4, 9), (5, 9), (11, 7), (11, 8)),
               'kogane_bath_towels': cells((9, 7), (9, 8)),
               'kogane_bath_fan': cells((12, 8), (12, 9))},
        npcs=[dict(id='kogane_bath_attendant', sprite='girl', x=7, y=4, facing='down', move='still'),
              dict(id='kogane_bath_guest', sprite='fisher', x=8, y=8, facing='left', move='look')]),
    'kogane_shrine_hall': dict(
        pic='kg10_room_shrine_hall', name='Kogane Shrine', house='shrine',
        grid=['##############',
              '##############',
              '##############',
              '##############',
              '##############',
              '##....##....##',
              '##..........##',
              '##..........##',
              '##..........##',
              '##############'],
        doors=([6, 7], 9),
        signs={'kogane_shrine_bell': cells((2, 4), (3, 4)),
               'kogane_shrine_lantern': cells((4, 4), (9, 4)),
               'kogane_shrine_altar': cells((5, 4), (6, 4), (7, 4), (8, 4)),
               'kogane_shrine_box': cells((6, 5), (7, 5)),
               'kogane_shrine_charms': cells((10, 4), (11, 4))},
        npcs=[dict(id='kogane_shrine_keeper', sprite='aide', x=9, y=6, facing='left', move='look')]),
}


def kogane_rooms(folders):
    for rid, r in ROOMS.items():
        grid = [list(row) for row in r['grid']]
        h, w = len(grid), len(grid[0])
        assert all(len(row) == w for row in grid), rid
        big = gemini_open(find(folders, r['pic'] + '.png')).convert('RGB')
        assert big.size == (w * 64, h * 64), (rid, big.size)
        half(big).save(os.path.join(ROOM_DIR, rid + '_ground.png'), optimize=True)
        cols, row = r['doors']
        warps = []
        for x in cols:
            assert grid[row][x] == '#' and grid[row - 1][x] == '.', (rid, 'door', x)
            grid[row][x] = '.'
            warps.append(dict(x=x, y=row, kind='step', to=TOWN, spawn='from_' + r['house']))
        spawns = {'entrance': [cols[0], row - 1, 'up']}
        blocked = [''.join(g) for g in grid]
        signs = []
        for sid, cl in r['signs'].items():
            for c in cl:
                assert blocked[c[1]][c[0]] == '#', (rid, sid, c, 'a sign must be on a blocked cell')
            signs.append(dict(id=sid, cells=cl))
        counters = [list(c) for c in r.get('counters', [])]
        check_room(rid, blocked, spawns, warps, r['npcs'], counters, signs)
        old_path = os.path.join(MAP_DIR, rid + '.json')
        old = json.load(open(old_path, encoding='utf-8')) if os.path.exists(old_path) else {}
        data = dict(id=rid, name=r['name'], width=w, height=h, tile=T, indoor=True,
                    music=old.get('music', 'kogane_crossing'),
                    ground='res://assets/overworld/route1_destinations/%s_ground.png' % rid, blocked=blocked,
                    terrain=['+' * w] * h, warps=warps, spawns=spawns, signs=signs, npcs=r['npcs'],
                    counters=counters, buildings=[], blots=[], flowers=[], sparkles=[])
        write_map(rid, data)
        # the old code-drawn roof layer for this room is no longer used
        above = os.path.join(ROOM_DIR, rid + '_above.png')
        for p in (above, above + '.import'):
            if os.path.exists(p):
                os.remove(p)


# ------------------------------------------------------------------------------------------------ checks + io
def reachable(blocked, start):
    h, w = len(blocked), len(blocked[0])
    seen, q = {tuple(start)}, deque([tuple(start)])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < w and 0 <= n[1] < h and n not in seen and blocked[n[1]][n[0]] == '.':
                seen.add(n)
                q.append(n)
    return seen


def check_room(rid, blocked, spawns, warps, npcs, counters, signs):
    """The way in reaches every exit, every person (or the counter in front of them) and a tile next to every sign.
    People stand in the way (they don't walk off), so their tiles count as blocked, the same as tests/run_tests.gd."""
    sx, sy = spawns['entrance'][:2]
    assert blocked[sy][sx] == '.', (rid, 'spawn blocked')
    people = {(n['x'], n['y']) for n in npcs}
    assert (sx, sy) not in people, (rid, 'someone stands on the way in')
    walls = [''.join('#' if (x, y) in people else c for x, c in enumerate(row)) for y, row in enumerate(blocked)]
    seen = reachable(walls, (sx, sy))
    step = {'up': (0, 1), 'down': (0, -1)}
    for wp in warps:
        if wp['kind'] == 'step':
            assert (wp['x'], wp['y']) in seen, (rid, 'exit not reachable', wp)
        else:          # a door you walk into: the cell in front of it must be reachable
            dx, dy = step[wp['dir']]
            assert (wp['x'] + dx, wp['y'] + dy) in seen, (rid, 'door not reachable', wp)
    cset = {tuple(c) for c in counters}
    for n in npcs:
        x, y = n['x'], n['y']
        assert blocked[y][x] == '.', (rid, n['id'], 'stands on a blocked cell')
        ok = False
        for dx, dy in ((0, 1), (1, 0), (-1, 0), (0, -1)):
            p = (x + dx, y + dy)
            if p in seen:
                ok = True
            elif p in cset:   # across a counter (one or two tiles deep)
                q = (p[0] + dx, p[1] + dy)
                ok = ok or q in seen or (q in cset and (q[0] + dx, q[1] + dy) in seen)
        assert ok, (rid, n['id'], 'nobody can reach them to talk')
    for sg in signs:
        assert any((c[0] + dx, c[1] + dy) in seen for c in sg['cells'] for dx, dy in ((0, 1), (1, 0), (-1, 0), (0, -1))), \
            (rid, sg['id'], 'nobody can reach it to read it')
    print('%-20s %2dx%-2d  walkable %3d, reachable %3d' % (rid, len(blocked[0]), len(blocked),
                                                        sum(r.count('.') for r in blocked), len(seen)))


def write_map(mid, data):
    with open(os.path.join(MAP_DIR, mid + '.json'), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write('\n')


def find(folders, name):
    for f in folders:
        hits = glob.glob(os.path.join(f, '**', name), recursive=True)
        if hits:
            return sorted(hits)[0]
    raise SystemExit('missing ' + name)


# ------------------------------------------------------------------------------------- pictures and sounds
def backgrounds(folders):
    out = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
    for name in ('pagoda_hall', 'pagoda_roof'):
        im = gemini_open(find(folders, 'kg10_battle_bg_%s.png' % name)).convert('RGB')
        im.resize((640, 360), Image.LANCZOS).save(os.path.join(out, name + '_background.png'), optimize=True)


LANTERN = (22, 32)   # one lantern on the climb meter (scripts/story/pagoda_scenes.gd draws them this size)


def lanterns(folders):
    im = cut_out(gemini_open(find(folders, 'kg10_ui_climb_lanterns.png')).convert('RGBA'))
    cw, ch = im.width / 6, im.height / 2
    lw, lh = LANTERN
    sheet = Image.new('RGBA', (lw * 6, lh * 2))
    for row in range(2):
        for col in range(6):
            cell = im.crop((round(col * cw), round(row * ch), round((col + 1) * cw), round((row + 1) * ch)))
            cell = drop_specks(cell)               # crops to the lantern too
            k = min(lw / cell.width, lh / cell.height)
            small = shrink(cell, (max(1, round(cell.width * k)), max(1, round(cell.height * k))))
            sheet.alpha_composite(small, (col * lw + (lw - small.width) // 2, row * lh + (lh - small.height) // 2))
    sheet.save(os.path.join(ROOT, 'assets', 'ui', 'pagoda_lanterns.png'), optimize=True)


PLAQUE_W = 300   # the floor plaque under the climb meter (scripts/story/pagoda_scenes.gd writes the floor on it)


def plaque(folders):
    im = cut_out(gemini_open(find(folders, 'kg10_ui_floor_plaque.png')).convert('RGBA'))
    im = trim_halo(drop_specks(_clean_edges(im)))
    k = PLAQUE_W / im.width
    shrink(im, (PLAQUE_W, max(1, round(im.height * k)))).save(os.path.join(ROOT, 'assets', 'ui', 'pagoda_plaque.png'), optimize=True)


def faces(folders):
    out = os.path.join(ROOT, 'assets', 'portraits')
    for tag in ('', '_proud', '_serious'):
        im = gemini_open(find(folders, 'kg10_portrait_pagoda_keeper%s.png' % tag)).convert('RGBA')
        portrait(paper_to_white(im)).save(os.path.join(out, 'pagoda_keeper%s.png' % tag))


def paper_to_white(im, tol=26):
    """The keeper was painted on cream paper, not white: the paper connected to the top and sides becomes pure
    white so the usual bust cut-out (cut_out, open at the bottom) removes it."""
    a = np.array(im)
    rgb = a[..., :3].astype(int)
    paper = np.median(np.concatenate([rgb[0, :], rgb[:, 0], rgb[:, -1]]), axis=0)
    near = np.abs(rgb - paper).max(axis=2) <= tol
    seed = np.zeros(near.shape, bool)
    seed[0, :] = seed[:, 0] = seed[:, -1] = True
    lab, _ = ndimage.label(near)
    keep = np.unique(lab[seed & near])
    bg = np.isin(lab, keep[keep > 0])
    a[bg, :3] = 255
    return Image.fromarray(a, 'RGBA')


def town_pagoda(folders):
    im = cut_out(gemini_open(find(folders, 'kg10_pagoda_five_storey.png')).convert('RGBA'))
    im = drop_specks(_clean_edges(im))
    # White sheet trapped between each porch lantern and the wall (the cut-out can't reach it from outside). Only
    # near-white grown from outside is cleared, inside the two porch boxes, so the cream wall panels stay.
    for box in ((0.0, 0.78, 0.32, 0.97), (0.68, 0.78, 1.0, 0.97)):
        im = clear_leaks(im, box, grow_min=228, grow_sat=22)
    im = trim_halo(im)
    im.save(os.path.join(ROOT, 'tools', 'art', 'buildings', 'kg10_pagoda.png'), optimize=True)


SOUNDS = {'gong.wav': 'sfx/pagoda_gong.wav', 'stairs_wood.wav': 'sfx/stairs_wood.wav',
          'rope_drop.wav': 'sfx/rope_drop.wav', 'tea_pour.wav': 'sfx/tea_pour.wav',
          'lantern_light.wav': 'sfx/lantern_light.wav', 'pagoda_climb.ogg': 'music/pagoda_climb.ogg',
          'pagoda_final_battle.ogg': 'music/pagoda_final_battle.ogg',
          'pagoda_floor_jingle.ogg': 'music/pagoda_floor_jingle.ogg'}


def sounds(folders):
    for src, dst in SOUNDS.items():
        shutil.copyfile(find(folders, src), os.path.join(ROOT, 'assets', dst))


def previews():
    os.makedirs(PREVIEW, exist_ok=True)
    for mid in list(FLOORS) + list(ROOMS):
        m = json.load(open(os.path.join(MAP_DIR, mid + '.json'), encoding='utf-8'))
        g = Image.open(os.path.join(ROOT, m['ground'].replace('res://', ''))).convert('RGBA')
        rope = os.path.join(PAGODA_DIR, mid + '_rope.png')
        shut = g.copy()
        if os.path.exists(rope):
            shut.alpha_composite(Image.open(rope).convert('RGBA'))
        over = Image.new('RGBA', g.size)
        for y, row in enumerate(m['blocked']):
            for x, c in enumerate(row):
                if c == '#':
                    over.paste((200, 30, 30, 70), (x * T, y * T, x * T + T, y * T + T))
        for wp in m['warps']:
            over.paste((40, 120, 240, 150), (wp['x'] * T + 4, wp['y'] * T + 4, wp['x'] * T + T - 4, wp['y'] * T + T - 4))
        for n in m['npcs']:
            over.paste((250, 220, 40, 200), (n['x'] * T + 8, n['y'] * T + 8, n['x'] * T + T - 8, n['y'] * T + T - 8))
        for s in m['signs']:
            for x, y in s['cells']:
                over.paste((40, 220, 90, 130), (x * T + 12, y * T + 12, x * T + T - 12, y * T + T - 12))
        grid = g.copy()
        grid.alpha_composite(over)
        sheet = Image.new('RGBA', (g.width * 3 + 16, g.height), (20, 20, 24, 255))
        sheet.alpha_composite(shut, (0, 0))
        sheet.alpha_composite(g, (g.width + 8, 0))
        sheet.alpha_composite(grid, (g.width * 2 + 16, 0))
        sheet.save(os.path.join(PREVIEW, 'pack10_%s.png' % mid))


STEPS = ['pagoda_maps', 'kogane_rooms', 'backgrounds', 'lanterns', 'plaque', 'faces', 'town_pagoda', 'sounds']


def main(folders, only=None):
    for step in STEPS:
        if only is None or step == only:
            globals()[step](folders)
    previews()
    print('done: now run python tools/make_kogane_art.py')


if __name__ == '__main__':
    args = sys.argv[1:]
    only = None
    if '--only' in args:   # e.g. --only plaque: redo one step (gemini_open is slow, the whole run takes ~11 minutes)
        i = args.index('--only')
        only = args[i + 1]
        del args[i:i + 2]
        if only not in STEPS:
            raise SystemExit('steps: ' + ', '.join(STEPS))
    if not args:
        raise SystemExit(__doc__)
    main(args, only)
