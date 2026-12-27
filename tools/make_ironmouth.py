"""Ironmouth (Chapter 5): the rail-yard town at the top of Scrap Canyon (48 x 40).

  - the south gate, in from Scrap Canyon
  - the lower yard: the Center (Nurse Brigid) and the Mart (Clerk Otto), two shut homes, the rail spur
  - the main rail line across the middle of town
  - the upper yard: Sprocket's Garage, Dagny's Yard Office, Rook's scrap statue in the square
  - Big Lou's crane, which swings you over the crate wall into the scrapyard ring (Hulk's trust test)
  - the north: the Dead Foundry's great gate, welded shut with ink until Dagny opens it (im_gate_open)

    python tools/chapter5_kit.py
    python tools/make_ironmouth.py
"""
from chapter5_maps import Canvas, T

W, H = 48, 40
RES = 'res://assets/overworld/kit/chapter5/props/'
# id, kit picture, x, y, w, h (footprint), room (None = shut), name
BUILDINGS = [
    ('im_center', 'shed_center', 4, 27, 5, 2, 'ironmouth_center', 'Ironmouth Center'),
    ('im_mart', 'shed_mart', 38, 27, 5, 2, 'ironmouth_mart', 'Ironmouth Mart'),
    ('im_garage', 'shed_garage', 4, 15, 5, 2, 'ironmouth_garage', "Sprocket's Garage"),
    ('im_office', 'shed_office', 36, 15, 6, 2, 'ironmouth_office', 'Yard Office'),
    ('im_home_a', 'shed_home_a', 14, 31, 4, 2, None, 'A Yard House'),
    ('im_home_b', 'shed_home_b', 30, 31, 4, 2, None, 'A Yard House'),
    ('im_warehouse', 'shed_warehouse', 4, 5, 7, 3, None, 'Warehouse 9'),
]
GATE = (20, 0, 8, 4)               # the foundry gate's frame (x, y, w, h); the way through is columns 22-25
GATE_COLS = range(22, 26)
YARD_RING = (31, 3, 15, 9)         # the scrapyard ring behind the crate wall (x, y, w, h)
LAMPS = [(3, 23), (13, 23), (21, 23), (27, 23), (35, 23), (44, 23), (19, 34), (28, 34), (12, 13), (34, 13), (19, 6), (28, 6)]
SPARKS = [(10, 14), (35, 13), (16, 4), (43, 20)]
STACKS = [(8, 'a'), (16, 'b'), (33, 'a'), (41, 'b')]   # smokestacks behind the outer wall (column, look)


def door_cell(b):
    _id, _pic, x, y, w, h = b[:6]
    return (x + w // 2, y + h - 1)


def build():
    c = Canvas('ironmouth', 'Ironmouth', W, H, art='chapter5', base='canyon*')
    c.fill((2, 2, 44, 36), 'yard*', walk=True)
    c.fill((21, 36, 6, 4), 'yard*', walk=True)           # the south gate road
    c.fill((2, 0, 44, 2), 'brick*', walk=False)          # the foundry's outer wall
    c.fill((2, 2, 18, 2), 'brick*', walk=False)
    c.fill((28, 2, 3, 2), 'brick*', walk=False)
    c.fill((20, 0, 8, 4), 'iron*', walk=False)
    c.fill([(x, y) for x in GATE_COLS for y in range(0, 4)], 'iron*', walk=True)
    c.fill([(x, 22) for x in range(2, 46)], 'rail_h')
    c.fill([(12, y) for y in range(23, 36)], 'rail_v')
    c.fill((20, 15, 8, 6), 'iron*')                      # the square's iron deck
    # the scrapyard ring: a crate wall along its south and west edges (Lou's crane is the only way in)
    rx, ry, rw, rh = YARD_RING
    c.fill((rx, ry, rw, rh), 'sand*', walk=True)
    for x in range(rx - 1, rx + rw):
        c.walk.discard((x, ry + rh))
    for y in range(ry, ry + rh + 1):
        c.walk.discard((rx - 1, y))
    for x in range(rx - 1, rx + rw, 2):
        c.prop('crate_stack_' + 'abc'[x % 3], x * T + 32, (ry + rh + 1) * T, (ry + rh) * T + 4)
    for y in range(ry, ry + rh, 2):
        c.prop('crate_stack_' + 'abc'[y % 3], (rx - 1) * T + 16, (y + 2) * T, (y + 1) * T)
    for (px, py, k) in ((34, 4, 'a'), (43, 5, 'b'), (40, 9, 'c'), (33, 8, 'b')):
        c.prop('scrap_pile_' + k, px * T + 16, (py + 1) * T, py * T + 6, cells=[(px, py)])
    # buildings
    for b in BUILDINGS:
        bid, pic, x, y, w, h, room, name = b
        for xx in range(x, x + w):
            for yy in range(y - 1, y + h):
                c.walk.discard((xx, yy))
        img = __import__('chapter5_kit').prop(pic)
        c.props.append(((y + h) * T + 2, img, (x + w / 2) * T, (y + 1) * T - 8, True))
    # the crane, the statue, crates and barrels round town
    c.prop('crane', 28.5 * T, 13 * T, 9 * T, cells=[(27, 12), (28, 12)])
    c.prop('hero_statue', 24 * T, 18 * T, 16 * T, cells=[(23, 17), (24, 17)])
    c.prop('anvil', 9.5 * T, 18 * T + 6, cells=[(9, 17)])
    for (px, py, k) in ((14, 25, 'a'), (33, 25, 'b'), (44, 34, 'c'), (2, 34, 'a'), (16, 12, 'b')):
        c.prop('crate_stack_' + k, px * T + 22, (py + 1) * T, py * T + 6, cells=[(px, py), (px + 1, py)])
    for (px, py, k) in ((10, 25, 'a'), (36, 34, 'b'), (18, 9, 'c'), (29, 9, 'a'), (44, 14, 'b')):
        c.prop('oil_barrel_' + k, px * T + 16, (py + 1) * T - 2, cells=[(px, py)])
    # life round the yard (polish pass, Dec 27 2026): smokestacks behind the outer wall, pipe runs, carts on the
    # spur, oil puddles, more scrap. Every one stays off the roads, doors and the people's walks (check() and
    # run_tests prove the town is still walkable).
    for (x, k) in STACKS:
        c.prop('smokestack_' + k, x * T + 16, 4 * T - 4, 2 * T, shadow=False)
    for (px, py, k) in ((12, 4, 'a'), (14, 4, 'b')):
        c.prop('steam_pipe_' + k, px * T + 32, (py + 1) * T, py * T + 8, cells=[(px, py), (px + 1, py)])
    c.prop('minecart_a', 12 * T + 16, 34 * T - 2, 33 * T, cells=[(12, 33)])
    c.prop('minecart_b', 41 * T + 16, 23 * T - 2, 22 * T, cells=[(41, 22)])
    for (px, py, k) in ((17, 6, 'b'), (41, 19, 'a'), (29, 28, 'c'), (6, 21, 'b'), (44, 30, 'a')):
        c.prop('scrap_pile_' + k, px * T + 16, (py + 1) * T, py * T + 6, cells=[(px, py)])
    for (px, py, k) in ((19, 28, 'c'), (31, 6, 'b'), (2, 10, 'a')):
        c.prop('oil_barrel_' + k, px * T + 16, (py + 1) * T - 2, cells=[(px, py)])
    for (px, py, k) in ((9, 24, 'a'), (30, 24, 'b'), (17, 19, 'a'), (37, 31, 'b'), (24, 30, 'a'), (14, 8, 'b')):
        c.prop('oil_puddle_' + k, px * T + 16, py * T + 24, shadow=False)
    for (x, y) in LAMPS:
        c.prop('work_lamp_lit', x * T + 16, (y + 1) * T - 4, y * T + 4, cells=[(x, y)], shadow=False)
    # the foundry gate frame stands in the ground picture open; the shut gate is an overlay until Dagny opens it
    c.prop('foundry_gate_open', 24 * T, 4 * T + 4, 2 * T, shadow=False)
    return c


def write(c):
    warps = [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'scrap_canyon', 'spawn': 'from_ironmouth', 'quiet': True} for x in range(22, 26)]
    warps += [{'x': x, 'y': 0, 'kind': 'step', 'to': 'dead_foundry', 'spawn': 'entrance', 'quiet': True} for x in GATE_COLS]
    spawns = {'entrance': [23, 37, 'up'], 'from_canyon': [23, 37, 'up'], 'from_foundry': [23, 1, 'down'],
              'scrapyard': [32, 10, 'right'], 'yard_side': [26, 13, 'up']}
    buildings = []
    for b in BUILDINGS:
        bid, _p, x, y, w, h, room, name = b
        dc = door_cell(b)
        buildings.append({'id': bid, 'name': name, 'x': x, 'y': y, 'w': w, 'h': h, 'doors': [list(dc)]})
        if room:
            warps.append({'x': dc[0], 'y': dc[1], 'kind': 'door', 'dir': 'up', 'to': room, 'spawn': 'entrance'})
            spawns['from_' + room.replace('ironmouth_', '')] = [dc[0], dc[1] + 1, 'down']
    overlays = [{'texture': RES + 'foundry_gate_shut.png', 'x': 24 * T - 64, 'y': 4 * T + 4 - 106,
                 'blocks': [[x, 2] for x in GATE_COLS], 'hide_if': 'im_gate_open', 'front': True}]
    for (x, y) in SPARKS:
        overlays.append({'texture': RES + 'spark_a.png', 'x': x * T + 4, 'y': y * T - 10, 'show_if': 'stone_awake_soul', 'pulse': True})
    data = {
        'music': 'ironmouth', 'floor_sound': 'path', 'music_fallback': 'town', 'ambience': 'town',
        'music_after': {'flag': 'foundry_cooled', 'music': 'ironmouth_cooled'},
        'buildings': buildings, 'warps': warps, 'spawns': spawns,
        'signs': [{'id': 'im_town_sign', 'cells': [[21, 35]]}, {'id': 'im_statue_plaque', 'cells': [[23, 17], [24, 17]]},
                  {'id': 'im_gate_sign', 'cells': [[21, 4]]}, {'id': 'im_crane_sign', 'cells': [[29, 13]]}],
        'overlays': overlays,
        'smoke': [[x * T + 16, 4 * T - 4 - 110] for (x, _k) in STACKS],
        'pickups': [{'id': 'im_yard_salve', 'x': 44, 'y': 4, 'item': 'star_salve',
                     'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
                     'lines': ['A Star Salve in a tin, hidden under a car door.']}],
        'npcs': [
            {'id': 'im_lou', 'sprite': 'route1_worker', 'x': 26, 'y': 13, 'facing': 'down', 'move': 'still'},
            {'id': 'im_lou_yard', 'sprite': 'route1_worker', 'x': 32, 'y': 11, 'facing': 'right', 'move': 'still'},
            {'id': 'im_sprocket', 'sprite': 'kogane_girl', 'x': 8, 'y': 18, 'facing': 'left', 'move': 'look'},
            {'id': 'im_rook', 'sprite': 'kogane_painter', 'x': 21, 'y': 18, 'facing': 'right', 'move': 'still'},
            {'id': 'im_hulk', 'sprite_path': 'res://assets/battle/sheets/hulk.png', 'actor_kind': 'hero', 'glow': '#a050e0',
             'x': 38, 'y': 6, 'facing': 'down', 'move': 'still', 'event': 'trust_battle', 'encounter': 'trust_hulk', 'level': 44,
             'hero': 'hulk', 'join_level': 36, 'hide_if': 'hulk_trusted', 'victory_flag': 'hulk_trusted', 'background': 'ironmouth_yard'},
            {'id': 'im_jun', 'sprite': 'rival_jun', 'x': 23, 'y': 5, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'im_jun', 'level': 33, 'flag': 'rival_jun_5_won', 'background': 'north_rail', 'show_if': 'im_gate_open',
             'hide_if': 'im_jun_left', 'leaves': {'to': [23, 1], 'flag': 'im_jun_left'}},
            {'id': 'im_worker_a', 'sprite': 'route1_worker', 'x': 18, 'y': 25, 'facing': 'down', 'move': 'wander', 'radius': 2},
            {'id': 'im_worker_b', 'sprite': 'kogane_farmer', 'x': 30, 'y': 20, 'facing': 'left', 'move': 'wander', 'radius': 2},
            {'id': 'im_kid', 'sprite': 'kid', 'x': 15, 'y': 10, 'facing': 'down', 'move': 'wander', 'radius': 2},
            {'id': 'im_welder', 'sprite': 'grandpa', 'x': 34, 'y': 26, 'facing': 'down', 'move': 'still'},
            {'id': 'im_guard', 'sprite': 'kogane_gate', 'x': 26, 'y': 36, 'facing': 'left', 'move': 'still'},
        ],
    }
    return c.finish(data)


def check(c):
    start = (23, 37)
    reach = c.reachable(start, extra_blocked=[(x, 2) for x in GATE_COLS])
    for b in BUILDINGS:
        dc = door_cell(b)
        assert (dc[0], dc[1] + 1) in reach, 'door of %s not reachable' % b[0]
    assert (32, 10) not in reach, 'the scrapyard ring must only be reached by crane'
    assert (26, 13) in reach
    reach2 = c.reachable(start)
    assert (23, 1) in reach2, 'the foundry gate is not reachable once open'
    ring = c.reachable((32, 10))
    assert (38, 7) in ring
    print('ironmouth: %d walkable, %d reachable from the gate, ring %d' % (len(c.walk), len(reach), len(ring)))


def main():
    c = build()
    check(c)
    write(c)


if __name__ == '__main__':
    main()
