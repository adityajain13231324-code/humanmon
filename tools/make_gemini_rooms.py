"""Turns the owner's Gemini room pictures into enterable Story Mode maps.

    python tools/make_gemini_rooms.py <folder with the unzipped Gemini pack>

The folder is the unzipped "pixel_art_rpg_game_ready gemini assets.zip" (it has 06_interior_maps/)
and, for the two shopkeepers, "humanmon_assets_bundle_part2.zip" (02_town1_characters_overworld/).
Pass both folders if they are separate. Nothing in them is run; only the PNGs are read.

The walkable grids that came with the pack didn't match the pictures, so every grid below was drawn
by hand on top of the picture (# = blocked, . = walkable). Rooms are 32 px per tile.
Writes assets/overworld/interiors/<id>_ground.png, data/maps/<id>.json and people sheets.
"""
import glob
import json
import os
import sys
from collections import deque

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402  (every Gemini picture loses its sparkle mark)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG_DIR = os.path.join(ROOT, 'assets', 'overworld', 'interiors')
PEOPLE_DIR = os.path.join(ROOT, 'assets', 'overworld', 'people')
MAP_DIR = os.path.join(ROOT, 'data', 'maps')


def cells(*pairs):
    return [list(p) for p in pairs]


def rect(x0, y0, x1, y1):
    return [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]


# id: picture, town building it belongs to, grid, door columns (bottom row), signs, npcs
ROOMS = {
    'cafe': dict(
        pic='01_sunny_side_cafe', name='Sunny Side Cafe', building='cafe',
        grid=['##############',
              '##############',
              '##############',
              '###....#######',
              '##........##.#',
              '##...####....#',
              '##.#.####.####',
              '#####.......##',
              '##.#........##',
              '######..######'],
        doors=[6, 7],
        # Rosa stands at the end of the counter (12, 4): talk to her across it from (9, 4), or from below at (12, 5)
        counters=[(10, 4), (11, 4)],
        signs={'cafe_case': cells((7, 3), (8, 3)),
               'cafe_counter': cells((9, 3), (10, 3), (11, 3), (10, 4), (11, 4)),
               'cafe_sofa': cells((1, 4), (1, 5), (1, 6)),
               'cafe_tables': rect(5, 5, 8, 6) + rect(10, 6, 12, 6) + rect(2, 7, 4, 7)},
        npcs=[dict(id='barista', sprite='barista', x=12, y=4, facing='left', move='look')]),
    'comics': dict(
        pic='02_panel_and_page_comics', name='Panel & Page Comics', building='comics',
        foreground_regions=[[24, 146, 120, 42]],  # glass case in front of the clerk
        grid=['############',
              '############',
              '############',
              '############',
              '##........##',
              '#####...##.#',
              '#####...##.#',
              '###.....##.#',
              '####.......#',
              '#####..#####'],
        doors=[5, 6],
        signs={'comics_shelves': rect(1, 3, 10, 3),
               'comics_case': rect(1, 5, 4, 6),
               'comics_rack': rect(8, 5, 9, 7),
               'comics_beanbag': cells((10, 4)),
               'comics_box': cells((1, 7), (2, 7), (3, 8))},
        npcs=[dict(id='comics_owner', sprite='comics_owner', x=2, y=4, facing='down', move='look'),
              dict(id='kid', sprite='kid', x=9, y=8, facing='up', move='look')]),
    'library': dict(
        pic='03_library', name='Library', building='library',
        grid=['################',
              '################',
              '################',
              '################',
              '#..###....#..###',
              '###......###.###',
              '###..###..##.###',
              '####.###..##.###',
              '####......##.###',
              '####......##.###',
              '##.............#',
              '#######..#######'],
        doors=[7, 8],
        signs={'library_shelves': rect(1, 3, 2, 3) + rect(6, 3, 11, 3) + rect(1, 5, 2, 6) + rect(1, 7, 3, 8)
               + rect(10, 6, 11, 9) + rect(13, 5, 14, 9),
               'library_desk': cells((3, 4), (4, 4), (5, 4)),
               'library_stairs': cells((13, 4), (14, 4), (12, 3), (13, 3)),
               'library_globe': cells((9, 5), (10, 5), (11, 5), (10, 4)),
               'library_reading': rect(5, 6, 7, 7),
               'library_kids': cells((1, 9), (2, 9), (3, 9), (1, 10))},
        npcs=[dict(id='librarian', sprite='librarian', x=6, y=4, facing='down', move='still')]),
    'school': dict(
        pic='04_hopewell_school_classroom', name='Hopewell School', building='school',
        grid=['##############',
              '##############',
              '##############',
              '###..####....#',
              '##.##.##.##..#',
              '##.##.##.##.##',
              '##.##.##.##.##',
              '##.##.##.##..#',
              '##.##.##.##..#',
              '##..........##',
              '######..######'],
        doors=[6, 7],
        signs={'school_board': cells((3, 2), (4, 2), (9, 2), (10, 2), (11, 2), (12, 2)),
               'school_teacher_desk': cells((5, 3), (6, 3), (7, 3), (8, 3), (6, 4), (7, 4)),
               'school_desks': rect(3, 4, 4, 8) + rect(6, 5, 7, 8) + rect(9, 4, 10, 8),
               'school_cubbies': rect(1, 3, 1, 8) + cells((2, 3)),
               'school_terrarium': cells((12, 5), (12, 6)),
               'school_plant': cells((1, 9), (12, 9))},
        npcs=[dict(id='student', sprite='student', x=8, y=5, facing='left', move='look')]),
    'town_hall': dict(
        pic='05_town_hall_lobby', name='Town Hall', building='town_hall',
        grid=['################',
              '################',
              '################',
              '################',
              '#####.####.#####',
              '#...#.####.#####',
              '##............##',
              '##............##',
              '##............##',
              '##............##',
              '#..............#'],
        doors=[7, 8],
        signs={'hall_trophies': rect(1, 3, 3, 4),
               'hall_desk': rect(6, 4, 9, 5),
               'hall_painting': cells((5, 3), (10, 3)),
               'hall_model': rect(12, 4, 14, 5),
               'hall_benches': rect(1, 6, 1, 9) + rect(14, 6, 14, 9),
               'hall_pillars': cells((4, 4), (4, 5), (11, 4), (11, 5))},
        npcs=[dict(id='mayor', sprite='mayor', x=8, y=6, facing='down', move='look')]),
    'neighbor_house': dict(
        pic='07_neighbors_house', name="Neighbor's House", building='neighbor_house',
        grid=['############',
              '############',
              '############',
              '####..##.#.#',
              '#####...#..#',
              '##.###.###.#',
              '##.#.......#',
              '##.........#',
              '#####..#####'],
        doors=[5, 6],
        signs={'neighbor_kitchen': cells((2, 2), (3, 2), (4, 2), (5, 2), (2, 3), (3, 3)),
               'neighbor_cat': cells((6, 3), (7, 3)),
               'neighbor_piano': cells((9, 3), (9, 2), (10, 2)),
               'neighbor_tv': cells((8, 4)),
               'neighbor_sofa': cells((7, 5), (8, 5), (9, 5)),
               'neighbor_table': cells((2, 4), (3, 4), (4, 4), (3, 5), (4, 5), (5, 5), (3, 6))},
        npcs=[dict(id='neighbor_hollis', sprite='lady', x=4, y=6, facing='left', move='look')]),
    'lab': dict(
        pic='10_professor_hales_lab', name="Prof. Hale's Lab", building='lab',
        grid=['################',
              '################',
              '################',
              '##..#.####....##',
              '####...........#',
              '####...##...####',
              '####...##...####',
              '#####........###',
              '#####.......####',
              '#####.......####',
              '#.............##',
              '#######..#######'],
        doors=[7, 8],
        # the round Stones table: Hale stands behind it and you talk to him across it (two tiles deep)
        counters=[(7, 5), (8, 5), (7, 6), (8, 6)],
        signs={'lab_table': cells((7, 5), (8, 5), (7, 6), (8, 6)),
               'lab_computer': cells((6, 3), (7, 3), (8, 3), (9, 3)),
               'lab_whiteboard': cells((2, 2), (3, 2), (1, 3), (4, 3)),
               'lab_bench': rect(1, 4, 3, 6),
               'lab_scanner': rect(12, 5, 14, 6) + rect(12, 8, 13, 9) + cells((13, 7), (14, 7), (14, 8)),
               'lab_telescope': cells((14, 3), (13, 2), (14, 2)),
               'lab_books': rect(1, 7, 4, 9)},
        npcs=[dict(id='hale', sprite='hale', x=8, y=4, facing='down', move='still'),
              dict(id='aide', sprite='aide', x=4, y=5, facing='left', move='look')]),
    'center': dict(
        pic='11_humanmon_center', name='Humanmon Center', building='center',
        grid=['############',
              '############',
              '##..#..#.###',
              '##..#####..#',
              '##.........#',
              '###......###',
              '###......###',
              '##.........#',
              '#####..#####'],
        doors=[5, 6],
        counters=[(4, 3), (5, 3), (6, 3), (7, 3), (8, 3)],
        signs={'center_machine': cells((4, 3), (7, 3), (8, 3), (4, 2), (7, 2)),
               'center_pc': cells((9, 2), (10, 2)),
               'center_sofa': cells((1, 3), (1, 4), (1, 5), (1, 6)),
               'center_table': cells((2, 5), (2, 6)),
               'center_shelf': cells((9, 5), (10, 5), (9, 6), (10, 6))},
        npcs=[dict(id='nurse', sprite='nurse', x=5, y=2, facing='down', move='still'),
              dict(id='center_guest', sprite='grandpa', x=3, y=6, facing='up', move='look')]),
    'mart': dict(
        pic='12_hopewell_mart', name='Hopewell Mart', building='mart',
        grid=['############',
              '############',
              '############',
              '#..#..##.##.',
              '####..##.##.',
              '####..##.##.',
              '#...........',
              '#.........##',
              '#####..#####'],
        doors=[5, 6],
        counters=[(3, 3), (3, 4), (3, 5), (1, 4), (2, 4), (1, 5), (2, 5)],
        signs={'mart_shelf': cells((7, 2), (8, 2), (11, 2)) + rect(6, 3, 7, 5) + rect(9, 3, 10, 5),
               'mart_baskets': cells((10, 7), (11, 7))},
        npcs=[dict(id='clerk', sprite='clerk', x=2, y=3, facing='down', move='still', event='shop', shop='hopewell'),
              dict(id='shopper', sprite='shopper', x=8, y=4, facing='left', move='look')]),
    'bedroom': dict(
        pic='06_your_bedroom_upstairs', name='Your Room', building=None,
        grid=['##########',
              '##########',
              '##########',
              '###..#####',
              '##...#####',
              '#......###',
              '#........#',
              '##########'],
        doors=[],
        stairs=[(1, 6), (2, 6), (3, 6)],
        spawn=[4, 5, 'left'],
        signs={'bedroom_bed': rect(7, 3, 8, 5),
               'bedroom_desk': cells((1, 3), (1, 4), (2, 3)),
               'bedroom_tv': rect(5, 3, 6, 4),
               'bedroom_window': cells((3, 2), (4, 2))},
        npcs=[]),
}

# Gemini town NPC sheets (4 directions, 1 frame each, 48x48) -> our 3x4 sheets of 32x48 (no step frames)
PEOPLE = {'barista': '13_cafe_barista', 'comics_owner': '14_comic_shop_owner'}


def find(folders, pattern):
    for f in folders:
        hits = glob.glob(os.path.join(f, '**', pattern), recursive=True)
        if hits:
            return sorted(hits)[0]
    raise SystemExit('missing ' + pattern)


def person_sheet(src):
    im = gemini_open(src).convert('RGBA')
    out = Image.new('RGBA', (96, 192))
    for row in range(4):           # Gemini order: down, up, left, right (same as ours)
        fr = im.crop((row * 48, 0, row * 48 + 48, 48))
        bb = fr.getbbox()
        cx = (bb[0] + bb[2]) // 2
        x0 = max(0, min(16, cx - 16))
        cut = fr.crop((x0, 0, x0 + 32, 48))
        for col in range(3):
            out.alpha_composite(cut, (col * 32, row * 48))
    return out


def reachable(grid, start):
    h, w = len(grid), len(grid[0])
    seen, q = {tuple(start)}, deque([tuple(start)])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < w and 0 <= n[1] < h and n not in seen and grid[n[1]][n[0]] == '.':
                seen.add(n)
                q.append(n)
    return seen


def main(folders):
    os.makedirs(IMG_DIR, exist_ok=True)
    for rid, r in ROOMS.items():
        src = find(folders, r['pic'] + '_*.png')
        img = gemini_open(src).convert('RGB')
        grid = r['grid']
        h, w = len(grid), len(grid[0])
        assert all(len(row) == w for row in grid), rid
        assert img.size == (w * 32, h * 32), (rid, img.size)
        img.save(os.path.join(IMG_DIR, rid + '_ground.png'), optimize=True)
        warps, spawns = [], {}
        for x in r['doors']:
            assert grid[h - 1][x] == '.', (rid, x)
            warps.append(dict(x=x, y=h - 1, kind='step', to='hopewell_town', spawn='from_' + r['building']))
        if r['doors']:
            spawns['entrance'] = [r['doors'][0], h - 2, 'up']
        for x, y in r.get('stairs', []):
            warps.append(dict(x=x, y=y, kind='step', to='house_1f', spawn='from_bedroom'))
        if 'spawn' in r:
            spawns['entrance'] = r['spawn']
        sx, sy = spawns['entrance'][:2]
        assert grid[sy][sx] == '.', (rid, 'spawn blocked')
        seen = reachable(grid, (sx, sy))
        for wp in warps:
            assert (wp['x'], wp['y']) in seen, (rid, 'exit not reachable', wp)
        signs = []
        for sid, cl in r['signs'].items():
            for c in cl:
                assert grid[c[1]][c[0]] == '#', (rid, sid, c, 'sign must be on a blocked cell')
            signs.append(dict(id=sid, cells=cl))
        for n in r['npcs']:
            behind_counter = any(tuple(c) in [tuple(x) for x in r.get('counters', [])]
                                 for c in [(n['x'] + dx, n['y'] + dy) for dx, dy in ((0, 1), (1, 0), (-1, 0))])
            assert (n['x'], n['y']) in seen or behind_counter, (rid, n['id'])
        data = {
            'id': rid, 'name': r['name'], 'width': w, 'height': h, 'tile': 32, 'indoor': True,
            'ground': 'res://assets/overworld/interiors/%s_ground.png' % rid,
            'blocked': grid,
            'terrain': ['i' * w] * h,
            'buildings': [], 'signs': signs, 'npcs': r['npcs'], 'blots': [],
            'spawns': spawns, 'flowers': [], 'sparkles': [], 'warps': warps,
            'counters': [list(c) for c in r.get('counters', [])],
        }
        if r.get('foreground_regions'):
            data['foreground_regions'] = r['foreground_regions']
        with open(os.path.join(MAP_DIR, rid + '.json'), 'w', encoding='utf-8') as f:
            json.dump(data, f, indent=1)
        print('%-15s %2dx%-2d  walkable %3d, reachable %3d' % (rid, w, h, sum(row.count('.') for row in grid), len(seen)))
    for pid, name in PEOPLE.items():
        person_sheet(find(folders, name + '_192x48.png')).save(os.path.join(PEOPLE_DIR, pid + '.png'))
        print('person', pid)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    main(sys.argv[1:])
