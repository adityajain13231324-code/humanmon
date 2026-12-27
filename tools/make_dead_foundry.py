"""The Dead Foundry (Chapter 5): behind Ironmouth's great gate (40 x 32).

South to north:
  - the casting hall: ash heaps with wild heroes, the Smelter Blots, a dead furnace glowing purple again, and a
    junk wall (SMASH, later) with an alcove behind it
  - the belt hall: every belt runs south, back to the door. Three belt lanes run north; two of them drop you on belts
    that carry you to the gap in the north wall, the third is a dead end with an Ether at the end of it
  - the press corridor: a stamping press slams down across it. STILL holds it up while you walk under.
  - the landing: Scrap Knight Valdis, then a channel of molten ink. STEP across it to the stairs up to the crucible.

    python tools/chapter5_kit.py
    python tools/make_dead_foundry.py
"""
from chapter5_maps import Canvas, T

W, H = 40, 32
DOOR = (18, 19)                   # the gap columns used all the way up (entrance, hall gaps, corridor, stairs)
BELT_ROWS = range(14, 22)
UP_LANES = (9, 22, 31)
CHANNEL_ROW = 5
RES = 'res://assets/overworld/kit/chapter5/props/'


def slides():
    out = {}
    for y in BELT_ROWS:
        for x in range(5, 35):
            out[(x, y)] = 'down'
        for x in UP_LANES:
            out[(x, y)] = 'up'
    for x in range(5, 18):
        out[(x, 13)] = 'right'
    for x in range(20, 27):
        out[(x, 13)] = 'left'
    for x in range(27, 34):
        out[(x, 13)] = 'right'
    return out


def build():
    c = Canvas('dead_foundry', 'The Dead Foundry', W, H, art='chapter5', base='brick*')
    c.fill((4, 23, 32, 8), 'iron*', walk=True)                         # the casting hall
    c.fill([(x, 31) for x in DOOR], 'iron*', walk=True)
    c.fill((5, 22, 30, 1), 'iron*', walk=True)                         # the walkway under the belts
    c.fill((5, 13, 30, 9), 'iron*', walk=True)                         # the belt hall
    c.fill([(18, 13)], 'iron_0', walk=True)
    c.fill([(x, 12) for x in DOOR], 'iron*', walk=True)
    c.fill((18, 6, 2, 6), 'iron*', walk=True)                           # the press corridor
    c.fill((6, 6, 28, 3), 'iron*', walk=True)                           # the landing
    c.fill((6, CHANNEL_ROW, 28, 1), 'molten*', walk=False)               # the molten channel
    c.fill([(x, CHANNEL_ROW) for x in DOOR], 'molten_0', walk=True)      # the STEP gap (blocked by the overworld)
    c.fill((14, 2, 10, 3), 'iron*', walk=True)                          # the stair platform
    c.fill([(x, 1) for x in DOOR], 'iron*', walk=True)
    c.fill((36, 25, 2, 4), 'iron*', walk=True)                          # the alcove behind the junk wall
    c.fill([(35, 27)], 'iron*', walk=True)
    sl = slides()
    for (x, y), d in sl.items():
        c.fill([(x, y)], 'belt_' + d)
    for r in ((5, 25, 8, 5), (27, 25, 8, 5)):
        for x in range(r[0], r[0] + r[2]):
            for y in range(r[1], r[1] + r[3]):
                c.fill([(x, y)], 'yard*', terrain=',')                  # ash heaps (wild heroes)
    c.prop('furnace', 24 * T, 24 * T + 6, 23 * T, cells=[(23, 23), (24, 23), (25, 23)], shadow=False)
    for (px, py) in ((6, 23), (33, 23), (8, 6), (30, 6)):
        c.prop('chain_hook', px * T + 16, py * T + 30, None, shadow=False)
    c.prop('anvil', 15 * T, 27 * T + 4, cells=[(14, 26), (15, 26)])
    c.prop('oil_barrel_b', 22.5 * T, 30 * T - 2, cells=[(22, 29)])
    c.prop('scrap_pile_b', 10.5 * T, 8 * T + 2, 7 * T, cells=[(10, 7)])
    c.prop('crate_stack_c', 28 * T, 9 * T, 8 * T, cells=[(27, 8), (28, 8)])
    return c, sl


def write(c, sl):
    press_y = 9
    data = {
        'music': 'dead_foundry', 'music_fallback': 'sable_ink_cave', 'ambience': 'cave', 'covered': True, 'tint': '#c9b3ad', 'motes': 'embers', 'floor_sound': 'path',
        'slides': [{'dir': d, 'cells': [list(k) for k, v in sl.items() if v == d], 'off_if': 'iron_warden_defeated'} for d in ('down', 'up', 'left', 'right')],
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'ironmouth', 'spawn': 'from_foundry', 'quiet': True} for x in DOOR] +
                 [{'x': x, 'y': 1, 'kind': 'step', 'to': 'foundry_crucible', 'spawn': 'entrance', 'quiet': True} for x in DOOR],
        'spawns': {'entrance': [18, 30, 'up'], 'from_crucible': [18, 2, 'down']},
        'signs': [{'id': 'df_belt_sign', 'cells': [[4, 22]]}, {'id': 'df_press_sign', 'cells': [[17, 11]]},
                  {'id': 'df_furnace', 'cells': [[23, 23], [24, 23], [25, 23]]}],
        'step_gaps': [{'id': 'df_channel', 'cells': [[x, CHANNEL_ROW] for x in DOOR]}],
        'still_things': [{'id': 'df_press', 'cells': [[x, press_y] for x in DOOR], 'texture': RES + 'press.png', 'frames': 4,
                          'fps': 5, 'x': 18 * T, 'y': (press_y + 1) * T - 64, 'freeze': 5,
                          'look': 'A stamping press the size of a cart slams down across the corridor, again and again.',
                          'hide_if': 'iron_warden_defeated'}],
        'smash_rocks': [{'id': 'df_junk_alcove', 'x': 35, 'y': 27, 'kind': 'junk'}],
        'pickups': [
            {'id': 'df_ether', 'x': 34, 'y': 13, 'item': 'ether', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['An Ether, caught where the belt ends.']},
            {'id': 'df_revive', 'x': 37, 'y': 26, 'item': 'revive_shard', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['A Revive Shard in a foreman\'s old lunch box.']},
            {'id': 'df_big_potion', 'x': 7, 'y': 7, 'item': 'big_potion', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['A Big Potion by the cold moulds.']},
        ],
        'npcs': [
            {'id': 'df_smelter_blots', 'sprite_path': 'res://assets/battle/sheets/scrawl_blot.png', 'actor_kind': 'hero', 'x': 19, 'y': 25,
             'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'df_smelter_blots', 'level': 37,
             'flag': 'df_smelter_blots_won', 'hide_if': 'df_smelter_blots_won', 'background': 'dead_foundry', 'sight': 3},
            {'id': 'df_valdis', 'sprite': 'kogane_gate', 'x': 25, 'y': 7, 'facing': 'left', 'move': 'still', 'event': 'route_battle',
             'encounter': 'df_valdis', 'level': 36, 'flag': 'df_valdis_won', 'background': 'dead_foundry', 'sight': 5},
        ],
    }
    return c.finish(data)


def check(c, sl):
    gap = [(x, CHANNEL_ROW) for x in DOOR]
    press = [(x, 9) for x in DOOR]
    junk = [(35, 27)]
    r = c.reachable((18, 30), extra_blocked=gap + press + junk, slides=sl)
    assert (18, 10) in r, 'the press corridor is not reachable through the belt hall'
    assert (34, 13) in r, 'the belt dead end (Ether) is not reachable'
    assert (18, 3) not in r, 'the stair platform must need STEP'
    r2 = c.reachable((18, 30), extra_blocked=junk, slides=sl)
    assert (18, 2) in r2, 'the stairs are not reachable with STILL and STEP'
    back = c.reachable((18, 2), slides=sl)
    assert (18, 30) in back, 'the way back south is not reachable'
    print('dead foundry: %d walkable, %d reachable before STILL' % (len(c.walk), len(r)))


def main():
    c, sl = build()
    check(c, sl)
    write(c, sl)


if __name__ == '__main__':
    main()
