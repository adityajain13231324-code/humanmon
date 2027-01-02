"""Clockspire's Old Quarter: the twisty back streets west of the plaza (Chapter 3).

    python tools/chapter3_kit.py                    # first, if a kit piece changed
    python tools/make_clockspire_old_quarter.py

  east      the Lanes: two rows of tall old houses with narrow alleys between them, a back lane behind them (half of it
            sealed off by hard ink: REVEAL), and a little square with a well at the bottom
  middle    the Old Canal, crossed by the Lamplighter's Bridge; further down the Tinker's Bridge has fallen in, so the
            only way over is to STEP (Space Stone)
  west      the Hedge Maze, with a sundial in the middle; the Lane kids play hide-and-seek in its dead ends
            (ClockspireScenes hides them in different dead ends every visit)
  southwest the Tinker's Yard, across the fallen bridge: Old Hob, who built the tower's clockwork, and a secret

Writes data/maps/clockspire_old_quarter.json (keeps the people already in it), the ground and above pictures in
assets/overworld/route1_destinations/ and tools/preview/clockspire_old_quarter.png. The map lists its maze dead ends
under "hide_spots" for the hide-and-seek game.
"""
import json
import os

from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
import chapter3_kit as kit
from town_skyline import draw_skyline
import make_clockspire as cs
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng, shade_rect

ROOT = r1.ROOT
T = 32
W, H = 40, 30
ID = 'clockspire_old_quarter'
MAP = os.path.join(ROOT, 'data', 'maps', ID + '.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', ID + '.png')
KIT = cs.KIT

CANAL_X = (18, 19)
MAIN_ROWS = (12, 13)                   # the main street and the Lamplighter's Bridge
GAP_ROWS = (22, 23)                    # the fallen Tinker's Bridge (STEP)
GATE_ROWS = (12, 13)                   # the east gate back to the plaza
MAZE = (2, 2, 15, 17)                  # x, y, w, h: the Hedge Maze (x 2..16, rows 2..18)
YARD = (2, 21, 16, 7)                  # the Tinker's Yard (x 2..17, rows 21..27)
# (id, name, kit picture, x, y, w, h, door column)
BUILDINGS = [
    ('oq_house_1', 'Pendulum House', 'oq_house_1', 21, 5, 5, 4, 2),
    ('oq_foundry', 'The Old Bell Foundry', 'oq_foundry', 27, 5, 5, 4, 2),
    ('oq_house_2', 'Weathervane House', 'oq_house_2', 33, 5, 5, 4, 2),
    ('oq_house_3', 'Cuckoo Cottage', 'oq_house_3', 21, 15, 5, 4, 1),
    ('oq_workshop', 'Tamsin\'s Old Workshop', 'oq_workshop', 27, 15, 6, 4, 2),
    ('oq_house_4', 'Lantern House', 'oq_house_4', 33, 15, 5, 4, 3),
]
REVEAL = (32, 4)                       # hard ink seals the alley into the back lane's east end
CRATES = [(32, 2), (32, 3)]            # stacked crates split the back lane in two
WELL = [(28, 24), (29, 24)]
BENCHES = [(22, 25), (34, 25)]
LAMPS = [(20, 10), (37, 10), (20, 21), (37, 21)]
TREES_SQ = [(24, 22), (35, 22)]
SUNDIAL = (9, 9)
YARD_PROPS = {'workbench_clock': (6, 22), 'gear_big': (12, 22), 'gear_mid': (15, 25), 'plank_pile_a': (3, 26),
              'grandfather_a': (3, 21), 'grandfather_b': (4, 21), 'handcar': (12, 26), 'plank_pile_b': (6, 26),
              'gear_small': (16, 21)}
SIGNS = {'oq_sign': (36, 11), 'oq_sundial': SUNDIAL, 'oq_maze_sign': (21, 14), 'oq_yard_note': (9, 23),
         'oq_canal_sign': (20, 24)}


def cells_of(box):
    x, y, w, h = box
    return {(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)}


def maze():
    """Carves a maze on the odd cells of MAZE (a fixed seed, so it's the same every time). Returns the corridor
    cells and the dead ends."""
    mx, my, mw, mh = MAZE
    nodes = [(x, y) for x in range(mx + 1, mx + mw, 2) for y in range(my + 1, my + mh, 2)]
    nodeset = set(nodes)
    r = rng('oq_maze', 3)
    open_ = set()
    start = (mx + mw - 2, 13)
    stack, seen = [start], {start}
    open_.add(start)
    while stack:
        x, y = stack[-1]
        nb = [(x + dx, y + dy) for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)) if (x + dx, y + dy) in nodeset and (x + dx, y + dy) not in seen]
        if not nb:
            stack.pop()
            continue
        n = nb[r.randrange(len(nb))]
        open_.add(((x + n[0]) // 2, (y + n[1]) // 2))
        open_.add(n)
        seen.add(n)
        stack.append(n)
    # a few extra openings so it has loops, not one single path
    for (x, y) in ((6, 6), (12, 10), (4, 15), (10, 17), (14, 4)):
        open_.add((x, y))
    # the way in from the bridge, and a clearing round the sundial
    open_ |= {(16, 12), (16, 13), (15, 12)}
    open_ |= {(SUNDIAL[0] + dx, SUNDIAL[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    dead = []
    for (x, y) in sorted(open_):
        if (x, y) in nodeset and (x, y) != start:
            n = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (x + dx, y + dy) in open_)
            if n == 1 and abs(x - SUNDIAL[0]) + abs(y - SUNDIAL[1]) > 2:
                dead.append((x, y))
    return open_, dead


def walk_grid(corridors):
    walk = set()
    # east: everything inside the walls, minus buildings and props
    walk |= {(x, y) for x in range(20, 38) for y in range(2, 28)}
    walk |= {(38, y) for y in GATE_ROWS} | {(39, y) for y in GATE_ROWS}
    walk |= {(x, y) for x in CANAL_X for y in MAIN_ROWS}          # the bridge
    walk |= {(17, y) for y in MAIN_ROWS}
    walk |= corridors
    walk |= cells_of(YARD)
    for (bid, name, spr, x, y, w, h, dc) in BUILDINGS:
        walk -= cells_of((x, y, w, h))
    walk -= set(WELL) | set(LAMPS) | {c for b in BENCHES for c in (b, (b[0] + 1, b[1]))}
    walk -= {(x + dx, y + dy) for (x, y) in TREES_SQ for dx in (0, 1) for dy in (0, 1)}
    walk -= set(SIGNS.values()) | set(CRATES)
    walk -= {(x + dx, y) for k, (x, y) in YARD_PROPS.items() for dx in ((0, 1, 2) if k in ('gear_big', 'workbench_clock') else (0, 1))}
    # the alleys: the back lane is reached through the gaps at x 26 and x 32 only
    return walk


def paint_hedge(img, above, x, y, open_):
    d = ImageDraw.Draw(img)
    green = [hexc('1f4a2a'), hexc('2b6a34'), hexc('3c8a3e'), hexc('58a84a'), hexc('86c868')]
    px, py = x * T, y * T
    rect(d, px, py + 6, T, T - 6, green[1])
    r = rng('hedge', x, y)
    for _ in range(18):
        lx, ly = px + r.randrange(2, T - 6), py + 8 + r.randrange(0, T - 14)
        ellipse(d, lx, ly, 6, 5, green[2 + r.randrange(2)])
    hline(d, px, py + T - 2, T, green[0])
    # the top of the hedge stands up over the cell above (drawn on the above layer if that's a path)
    top = above if (x, y - 1) in open_ else img
    t = ImageDraw.Draw(top)
    rect(t, px, py - 4, T, 10, green[2])
    for k in range(0, T, 6):
        ellipse(t, px + k, py - 6 + (k % 4), 7, 6, green[3])
    hline(t, px, py - 6, T, green[4])


def main():
    corridors, dead = maze()
    walk = walk_grid(corridors)
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            t.t[y][x] = '~' if (x in CANAL_X and 2 <= y < 28 and y not in MAIN_ROWS) else '.'
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    above = new(W * T, H * T)
    d = ImageDraw.Draw(ground)
    # cobbles on the east side, the yard and the bank path; grass in the maze corridors
    cob = {(x, y) for x in range(20, W) for y in range(2, 28)} | cells_of(YARD) | {(17, y) for y in MAIN_ROWS}
    names = ['cobble_a', 'cobble_b', 'cobble_c']
    for (x, y) in sorted(cob):
        ground.alpha_composite(kit.tile(names[(x * 5 + y * 3) % 3]), (x * T, y * T))
    for (x, y) in cells_of((20, 2, 18, 2)):
        ground.alpha_composite(kit.tile('cobble_dark'), (x * T, y * T))   # the back lane: older, darker setts
    # the canal's stone banks
    for y in range(2, 28):
        for (x, side) in ((17, 1), (20, -1)):
            if y in MAIN_ROWS:
                continue
            ex = x * T + (T - 6 if side > 0 else 0)
            rect(d, ex, y * T, 6, T, kit.GRANITE[2])
            vline(d, ex + (0 if side > 0 else 5), y * T, T, kit.GRANITE[0])
            hline(d, ex, y * T, 6, kit.GRANITE[3])
    # the Lamplighter's Bridge: a stone arch over the canal
    bx0, bx1 = 17 * T, 21 * T
    for y in MAIN_ROWS:
        for x in range(17, 21):
            ground.alpha_composite(kit.tile('cobble_c'), (x * T, y * T))
    # parapets only over the water and its banks (they used to run on over the maze hedge): a low stone wall each
    # side with a cap, posts at the ends, and the arch's shadow on the water (2027-01-02)
    px0, px1 = 17 * T + 18, 21 * T - 10
    top_y, bot_y = MAIN_ROWS[0] * T, (MAIN_ROWS[1] + 1) * T
    for (yy, dd) in ((top_y - 10, ImageDraw.Draw(above)), (bot_y - 2, d)):
        rect(dd, px0, yy, px1 - px0, 10, kit.SAND[2])
        rect(dd, px0, yy, px1 - px0, 3, kit.SAND[4])
        hline(dd, px0, yy + 9, px1 - px0, kit.SAND[0])
        for xx in range(px0 + 6, px1 - 4, 12):
            vline(dd, xx, yy + 3, 6, kit.SAND[1])
        for ex in (px0 - 4, px1 - 4):
            rect(dd, ex, yy - 4, 8, 14, kit.SAND[3])
            rect(dd, ex, yy - 4, 8, 2, kit.SAND[4])
            vline(dd, ex + 7, yy - 4, 14, kit.SAND[1])
    for x in CANAL_X:
        shade_rect(d, x * T, bot_y + 8, T, 6, (20, 40, 70, 110))
        shade_rect(d, x * T, top_y - 12, T, 2, (255, 255, 255, 60))
    a = ImageDraw.Draw(above)
    # the fallen Tinker's Bridge: two broken stubs and planks in the water
    for y in GAP_ROWS:
        rect(d, 17 * T, y * T + 4, T - 4, T - 8, kit.TIMBER[2] if hasattr(kit, 'TIMBER') else hexc('8a5a34'))
        rect(d, 20 * T + 4, y * T + 4, T - 4, T - 8, kit.TIMBER[2] if hasattr(kit, 'TIMBER') else hexc('8a5a34'))
    for k, (px, py) in enumerate(((18 * T + 6, 22 * T + 12), (19 * T + 2, 23 * T + 6))):
        d.polygon([(px, py), (px + 22, py - 4), (px + 24, py + 4), (px + 2, py + 8)], fill=hexc('6a4426'))
    # hedges
    mx, my, mw, mh = MAZE
    hedge = [(x, y) for x in range(mx, mx + mw) for y in range(my, my + mh) if (x, y) not in corridors]
    hedge += [(x, y) for x in range(2, 18) for y in (19, 20)]                       # between maze and yard
    hedge += [(17, y) for y in range(2, 21) if y not in MAIN_ROWS]                 # along the canal bank
    for (x, y) in sorted(hedge, key=lambda c: c[1]):
        paint_hedge(ground, above, x, y, corridors)
    # walls: rooftops to the north, sandstone walls west and south, the gate east
    draw_skyline(ground, 0, W * T, 2 * T - 8, 'old quarter roofs', kit)
    for (x0, y0, w, h) in ((0, 2 * T - 12, W * T, 14), (0, 2 * T, 2 * T, (H - 2) * T), (0, 28 * T, W * T, 2 * T),
                           ((W - 2) * T, 2 * T, 2 * T, (GATE_ROWS[0] - 2) * T),
                           ((W - 2) * T, (GATE_ROWS[1] + 1) * T, 2 * T, (28 - GATE_ROWS[1] - 1) * T)):
        rect(d, x0, y0, w, h, kit.SAND[2])
        for yy in range(y0, y0 + h, 10):
            hline(d, x0, yy, w, kit.SAND[1])
            off = 0 if (yy // 10) % 2 == 0 else 12
            for xx in range(x0 + off, x0 + w, 24):
                vline(d, xx, yy, 10, kit.SAND[1])
    # the gate arch back to the plaza (on the above layer, you walk under it)
    gy = GATE_ROWS[0] * T - 30
    rect(a, (W - 2) * T, gy, 2 * T, 24, kit.SAND[2])
    a.arc([(W - 2) * T + 2, gy + 6, W * T - 2, gy + 50], 180, 360, fill=kit.SAND[0], width=3)
    # buildings and props, back to front
    items = []
    for (bid, name, spr, x, y, w, h, dc) in BUILDINGS:
        items.append(((y + h) * T, kit.prop(spr), (x + w / 2) * T, (y + h) * T, True, (y + 1) * T))
    for c in LAMPS:
        items.append(((c[1] + 1) * T, kit.prop('lamp_iron'), c[0] * T + 16, (c[1] + 1) * T, False, c[1] * T + 4))
    for c in BENCHES:
        items.append(((c[1] + 1) * T, kit.prop('bench_iron'), c[0] * T + T, (c[1] + 1) * T, False, None))
    for (x, y) in TREES_SQ:
        items.append(((y + 2) * T, mt.obj_tree('round', (x, y)), (x + 1) * T, (y + 2) * T, True, y * T + 8))
    for (x, y) in CRATES:
        items.append(((y + 1) * T, kit.k2.prop('crates'), x * T + 16, (y + 1) * T, False, y * T + 4))
    for k, (x, y) in YARD_PROPS.items():
        pic = kit.prop(k)
        items.append(((y + 1) * T, pic, x * T + pic.width / 2, (y + 1) * T, False, y * T))
    sign = kit.k2.prop('signpost')
    for k, c in SIGNS.items():
        if k == 'oq_sundial':
            continue
        items.append(((c[1] + 1) * T, sign, c[0] * T + 16, (c[1] + 1) * T, False, c[1] * T))
    items.sort(key=lambda it: it[0])
    for (_, pic, cx, bottom, big, above_from) in items:
        cs.stand(ground, above, pic, cx, bottom, above_from, big=big)
    # the well and the sundial, drawn here
    wx, wy = WELL[0][0] * T, WELL[0][1] * T
    ellipse(d, wx + 4, wy + 6, 56, 26, kit.GRANITE[1])
    ellipse(d, wx + 8, wy + 9, 48, 18, kit.GRANITE[3])
    ellipse(d, wx + 14, wy + 12, 36, 12, hexc('2a4a6a'))
    rect(a, wx + 6, wy - 30, 4, 40, kit.TIMBER[1] if hasattr(kit, 'TIMBER') else hexc('6a4426'))
    rect(a, wx + 54, wy - 30, 4, 40, kit.TIMBER[1] if hasattr(kit, 'TIMBER') else hexc('6a4426'))
    a.polygon([(wx, wy - 28), (wx + 32, wy - 46), (wx + 64, wy - 28)], fill=kit.COPPER[2])
    sx, sy = SUNDIAL[0] * T, SUNDIAL[1] * T
    ellipse(d, sx + 2, sy + 10, 28, 18, kit.GRANITE[2])
    ellipse(d, sx + 4, sy + 11, 24, 14, kit.SAND[3])
    d.polygon([(sx + 16, sy + 4), (sx + 16, sy + 18), (sx + 24, sy + 18)], fill=kit.BRASS[2] if hasattr(kit, 'BRASS') else hexc('c89a3a'))
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, ID + '_ground.png'), optimize=True)
    # Hob's plank bridge over the gap, shown once you've met him (he lays it so you needn't STEP back)
    pl = Image.new('RGBA', (2 * T, 2 * T), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pl)
    for i in range(0, 2 * T, 8):
        r = rng('oqplank', i)
        shade = hexc('9a6a3e') if (i // 8) % 2 == 0 else hexc('86592f')
        pd.rectangle([i, 6 + r.randint(0, 2), i + 6, 2 * T - 7 - r.randint(0, 2)], fill=shade)
        pd.line([i, 8, i, 2 * T - 9], fill=hexc('5e3c1e'))
    for yy in (4, 2 * T - 6):
        pd.rectangle([0, yy, 2 * T - 1, yy + 1], fill=hexc('d8c49a'))   # rope rails
    pl.save(os.path.join(OUT, ID + '_planks.png'), optimize=True)
    above.save(os.path.join(OUT, ID + '_above.png'), optimize=True)
    write_map(walk, corridors, dead)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    print('old quarter drawn: %d walkable cells, %d dead ends in the maze' % (len(walk), len(dead)))


def write_map(walk, corridors, dead):
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    blocked = [['.' if (x, y) in walk else '#' for x in range(W)] for y in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if x in CANAL_X and 2 <= y < 28 and y not in MAIN_ROWS:
                terrain[y][x] = '~'
            elif (x, y) in walk and (x, y) not in corridors and x >= 2:
                terrain[y][x] = '='
    # the fallen bridge: open air over the water you can STEP across (left as '.' so the gap rule blocks it)
    gap = [[x, y] for x in CANAL_X for y in GAP_ROWS]
    for (x, y) in gap:
        blocked[y][x] = '.'
    warps = [{'x': 39, 'y': y, 'kind': 'step', 'to': 'clockspire', 'spawn': 'from_old_quarter', 'quiet': True} for y in GATE_ROWS]
    buildings = [dict(id=bid, name=name, x=x, y=y, w=w, h=h, doors=[[x + dc, y + h - 1]])
                 for (bid, name, spr, x, y, w, h, dc) in BUILDINGS]
    data = dict(old)
    data.update({
        'id': ID, 'name': 'Old Quarter', 'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': old.get('music', 'clockspire'), 'music_fallback': old.get('music_fallback', 'town'),
        'ambience': old.get('ambience', 'town'),
        'ground': 'res://assets/overworld/route1_destinations/%s_ground.png' % ID,
        'above': 'res://assets/overworld/route1_destinations/%s_above.png' % ID,
        'blocked': [''.join(r) for r in blocked], 'terrain': [''.join(r) for r in terrain],
        'warps': warps,
        'spawns': {'entrance': [37, 12, 'left'], 'from_plaza': [37, 12, 'left']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()] +
                 [{'id': 'oq_well', 'cells': [list(c) for c in WELL]}],
        'buildings': buildings,
        'reveal_walls': [{'id': 'oq_backlane_ink', 'x': REVEAL[0], 'y': REVEAL[1]}],
        'step_gaps': [{'id': 'tinkers_bridge', 'cells': gap, 'bridged_if': 'oq_hob_met'}],
        'overlays': [{'texture': 'res://assets/overworld/route1_destinations/%s_planks.png' % ID,
                      'x': CANAL_X[0] * T, 'y': GAP_ROWS[0] * T, 'show_if': 'oq_hob_met'}],
        'hide_spots': [list(c) for c in dead[1:]],   # the first dead end holds the Ether
        'pickups': [
            {'id': 'oq_backlane_tonic', 'x': 36, 'y': 2, 'item': 'power_tonic',
             'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['A Power Tonic, hidden behind the ink at the end of the back lane.']},
            {'id': 'oq_maze_ether', 'x': dead[0][0], 'y': dead[0][1], 'item': 'ether',
             'texture': 'res://assets/overworld/route1/pickup_ether_32x32.png',
             'lines': ['An Ether, dropped in a corner of the Hedge Maze. Someone got very lost here once.']},
            {'id': 'oq_yard_shard', 'x': 15, 'y': 27, 'item': 'revive_shard',
             'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
             'lines': ['A Revive Shard in a tin marked "HOB. DO NOT TOUCH." Hob waves at you to take it.']},
        ],
        'npcs': old.get('npcs') or default_npcs(),
    })
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def default_npcs():
    return [
        {'id': 'oq_seeker', 'sprite': 'kid', 'x': 22, 'y': 11, 'facing': 'left', 'move': 'still'},
        {'id': 'oq_hide_1', 'sprite': 'kogane_kid2', 'x': 15, 'y': 3, 'facing': 'down', 'move': 'still'},
        {'id': 'oq_hide_2', 'sprite': 'girl', 'x': 3, 'y': 17, 'facing': 'down', 'move': 'still'},
        {'id': 'oq_hide_3', 'sprite': 'kogane_girl', 'x': 3, 'y': 3, 'facing': 'down', 'move': 'still'},
        {'id': 'oq_painter', 'sprite': 'kogane_painter', 'x': 31, 'y': 22, 'facing': 'up', 'move': 'still'},
        {'id': 'oq_cat', 'sprite': 'haven_cat', 'x': 24, 'y': 3, 'facing': 'left', 'move': 'still',
         'stages': [{'if': ['clock_warden_defeated'], 'move': 'wander'}]},
        {'id': 'oq_lamplighter', 'sprite': 'grandpa', 'x': 20, 'y': 11, 'facing': 'down', 'move': 'still'},
        {'id': 'oq_hob', 'sprite': 'route1_caretaker', 'x': 9, 'y': 25, 'facing': 'down', 'move': 'still'},
        {'id': 'oq_student', 'sprite': 'student', 'x': 24, 'y': 20, 'facing': 'down', 'move': 'still',
         'stages': [{'if': ['clock_warden_defeated'], 'move': 'wander'}]},
        # the lamplighter's twins: a double battle (encounter oq_twins)
        {'id': 'oq_twin_nell', 'sprite': 'kogane_girl', 'x': 30, 'y': 10, 'facing': 'down', 'move': 'still',
         'event': 'route_battle', 'encounter': 'oq_twins', 'level': 19, 'flag': 'oq_twins_won', 'background': 'clockspire'},
        {'id': 'oq_twin_nate', 'sprite': 'kogane_kid2', 'x': 31, 'y': 10, 'facing': 'down', 'move': 'still'},
    ]


if __name__ == '__main__':
    main()
