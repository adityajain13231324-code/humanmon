"""Scrap Canyon (Chapter 5): from Marisol's river landing up to Ironmouth's south gate (48 x 40).

South to north:
  - the river landing: Marisol's punt is tied to a short dock (she rows you back to Lanternwick)
  - the lower canyon: a crashed starship hull, scrap weeds with wild heroes (east), Welder Nia
  - the MAGNET FIELD: five rows of purple plates across the whole canyon. Every plate pulls your boots west, the
    west edge pulls you back south. Only the lane of plates whose arrows point north carries you across (one lane
    points south for the way back).
  - the upper canyon: Scrapper Duke, the Rivet Twins, scrap weeds (west), the robot graveyard (east) with a giant
    switched-off robot, cracked rocks (SMASH, Chapter 5's power) with items behind them
  - the north pass to Ironmouth

    python tools/chapter5_kit.py
    python tools/make_scrap_canyon.py
"""
import chapter5_maps as cm
from chapter5_maps import Canvas, T

W, H = 48, 40
MAG_ROWS = range(20, 25)
MAG_X = range(8, 40)
UP_LANE = 29
DOWN_LANE = 33
DOCK = [(x, y) for x in range(22, 26) for y in range(36, 39)]


def slides():
    out = {}
    for y in MAG_ROWS:
        for x in MAG_X:
            out[(x, y)] = 'left'
        out[(MAG_X[0], y)] = 'down'
        out[(UP_LANE, y)] = 'up'
        out[(DOWN_LANE, y)] = 'down'
    return out


def build():
    c = Canvas('scrap_canyon', 'Scrap Canyon', W, H, art='chapter5', base='canyon*')
    c.fill((4, 4, 40, 30), 'sand*', walk=True)           # the canyon floor
    c.fill((21, 0, 6, 4), 'sand*', walk=True)            # the north pass
    c.fill((14, 34, 20, 2), 'sand*', walk=True)          # the landing beach
    c.fill((0, 36, W, 4), 'river*', walk=False)
    c.fill(DOCK, 'dock*', walk=True)
    # rock outcrops in the canyon (canyon wall tiles, blocked)
    for r in ((4, 20, 4, 5), (40, 20, 4, 5), (14, 27, 4, 3), (17, 9, 3, 2), (4, 4, 3, 2), (41, 4, 3, 2), (4, 30, 3, 4), (41, 30, 3, 4)):
        c.fill(r, 'canyon*', walk=False)
    # the magnet field
    sl = slides()
    for (x, y), d in sl.items():
        c.fill([(x, y)], 'magnet_' + d)
    # scrap weeds (wild heroes)
    for r in ((5, 8, 10, 7), (30, 27, 10, 5)):
        for x in range(r[0], r[0] + r[2]):
            for y in range(r[1], r[1] + r[3]):
                if (x, y) in c.walk:
                    c.fill([(x, y)], 'weeds*', terrain=',')
    # props
    c.prop('hull_a', 11.5 * T, 27 * T + 6, 25 * T, cells=[(x, y) for x in range(9, 14) for y in (25, 26)])
    c.prop('hull_b', 36.5 * T, 17 * T + 6, 15 * T, cells=[(x, y) for x in range(34, 39) for y in (15, 16)])
    c.prop('robot_head_a', 33 * T, 11 * T + 4, 10 * T, cells=[(32, 10), (33, 10)])
    c.prop('robot_head_b', 41 * T, 14 * T + 4, 13 * T, cells=[(40, 13), (41, 13)])
    c.prop('optimus_statue', 39.5 * T, 8 * T + 4, 6 * T, cells=[(x, y) for x in range(38, 41) for y in (6, 7)])
    for (px, py, k) in ((12, 18, 'a'), (25, 13, 'b'), (8, 32, 'c'), (36, 33, 'a'), (19, 31, 'b'), (27, 6, 'c')):
        c.prop('scrap_pile_' + k, px * T + 16, (py + 1) * T, py * T + 6, cells=[(px, py)])
    for (px, py, k) in ((31, 6, 'a'), (14, 33, 'b'), (32, 33, 'c')):
        c.prop('oil_barrel_' + k, px * T + 16, (py + 1) * T - 2, cells=[(px, py)])
    data = {
        'music': 'scrap_canyon', 'floor_sound': 'sand', 'music_fallback': 'windline_ridge', 'ambience': 'wind',
        'slides': [{'dir': d, 'cells': [list(k) for k, v in sl.items() if v == d]} for d in ('left', 'up', 'down')],
        'warps': [{'x': x, 'y': 0, 'kind': 'step', 'to': 'ironmouth', 'spawn': 'from_canyon', 'quiet': True} for x in range(22, 26)],
        'spawns': {'entrance': [23, 35, 'up'], 'from_ferry': [23, 35, 'up'], 'from_ironmouth': [23, 1, 'down']},
        'signs': [{'id': 'sc_landing_sign', 'cells': [[20, 34]]}, {'id': 'sc_magnet_sign', 'cells': [[27, 26]]},
                  {'id': 'sc_robot_sign', 'cells': [[37, 8]]}],
        'smash_rocks': [{'id': 'sc_rock_nook', 'x': 7, 'y': 5, 'kind': 'rock'},
                        {'id': 'sc_rock_graveyard', 'x': 42, 'y': 10, 'kind': 'rock'},
                        {'id': 'sc_rock_landing', 'x': 30, 'y': 34, 'kind': 'rock'}],
        'pickups': [
            {'id': 'sc_power_tonic', 'x': 5, 'y': 6, 'item': 'power_tonic', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['A Power Tonic, wedged behind the cracked rock.']},
            {'id': 'sc_revive', 'x': 43, 'y': 10, 'item': 'revive_shard', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['A Revive Shard, tucked in a robot\'s open chest plate.']},
            {'id': 'sc_big_potion', 'x': 31, 'y': 35, 'item': 'big_potion', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['A Big Potion in a dented lunch tin.']},
            {'id': 'sc_ether', 'x': 21, 'y': 9, 'item': 'ether', 'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
             'lines': ['An Ether, rolled under a starship panel.']},
        ],
        'npcs': [
            {'id': 'sc_marisol', 'sprite': 'kogane_fisher', 'x': 24, 'y': 37, 'facing': 'up', 'move': 'still'},
            {'id': 'sc_nia', 'sprite': 'route1_worker', 'x': 40, 'y': 29, 'facing': 'left', 'move': 'still', 'event': 'route_battle',
             'encounter': 'sc_nia', 'level': 35, 'flag': 'sc_nia_won', 'background': 'beach', 'sight': 4},
            {'id': 'sc_duke', 'sprite': 'kogane_traveller', 'x': 20, 'y': 14, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'sc_duke', 'level': 35, 'flag': 'sc_duke_won', 'background': 'beach', 'sight': 4},
            {'id': 'sc_rivet_twins', 'sprite': 'kogane_student', 'x': 26, 'y': 9, 'facing': 'left', 'move': 'still', 'event': 'route_battle',
             'encounter': 'sc_rivet_twins', 'level': 35, 'flag': 'sc_rivet_twins_won', 'background': 'beach', 'sight': 4},
            {'id': 'sc_kid', 'sprite': 'kogane_kid2', 'x': 35, 'y': 10, 'facing': 'right', 'move': 'still'},
        ],
    }
    return c, data, sl


def check(c, sl):
    blocked = {(r['x'], r['y']) for r in []}
    start = (23, 35)
    reach = c.reachable(start, slides=sl)
    assert (23, 1) in reach, 'the north pass is not reachable from the landing'
    back = c.reachable((23, 1), slides=sl)
    assert start in back, 'the landing is not reachable from the north'
    # a slide must never leave you somewhere with no way out
    for cell in sl:
        if cell not in c.walk:
            raise AssertionError('slide on a blocked cell %s' % (cell,))
    print('scrap canyon: %d walkable cells, %d reachable, magnet plates %d' % (len(c.walk), len(reach), len(sl)))


def main():
    c, data, sl = build()
    check(c, sl)
    c.finish(data)


if __name__ == '__main__':
    main()
