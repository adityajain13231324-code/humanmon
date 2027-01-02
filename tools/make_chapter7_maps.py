"""Chapter 7's three maps (docs/CHAPTER7.md): the Fading Road, Hollowmere and the Blank.

    python tools/chapter7_kit.py
    python tools/make_chapter7_maps.py

Each map is painted in full colour with the Chapter 7 kit (Hopewell's grass, trees and houses), then the Blank's erase
(chapter7_kit.drain) is laid over it:
  fading_road  48 -> 0: green where you come in through the Tear, a pencil sketch on white paper by the far end.
               Six powers on one road: STEP over the erased ravine and STILL through the Whiteout (the way on), and
               REVEAL, SMASH and GLOW for things off the road (GLOW lights the fog grove where Gojo waits). ECHO at the
               old milestone. Remy's camp heals you.
  hollowmere   the First Hand's town, erased long ago: every house, tree and stone is a sketch. The town's echoes still
               walk about. Hale heals you by the Lock. Jun waits under the Tear at the top of town.
               hollowmere_color_*.png keeps the town in full colour: once the Unwritten falls the colour comes back
               (an overlay shown on 'hollowmere_restored').
  the_blank    off the page: a white island in a pale void, and the Unwritten.
Writes the pictures to assets/overworld/chapter7/ and the maps to data/maps/ (Canvas.finish in chapter5_maps.py).
"""
import math
import os

import numpy as np
from PIL import Image

import chapter7_kit as kit7
from chapter5_maps import Canvas, T

ROOT = kit7.ROOT
RES = 'res://assets/overworld/kit/chapter7/props/'
ART = 'res://assets/overworld/chapter7/'
PAGE_TEX = 'res://assets/overworld/kit/chapter3/props/lib_page.png'
POTION_TEX = 'res://assets/overworld/route1/pickup_small_potion_32x32.png'
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter7')


def cells(x0, y0, w, h):
    return [(x, y) for x in range(x0, x0 + w) for y in range(y0, y0 + h)]


def forest(c, region, seed, kinds=('pine', 'round'), step=2):
    """Fills blocked cells with trees on a 2x2 lattice (each tree's foot on the lower-left cell)."""
    k = 0
    for y in range(region[1], region[1] + region[3], step):
        for x in range(region[0], region[0] + region[2], step):
            if (x, y) in c.walk or (x, y + 1) in c.walk:
                continue
            jitter = (k * 7) % 5 - 2
            img = kit7.tree(kinds[(x * 3 + y) % len(kinds)], seed * 100 + k)
            c.prop(img, x * T + 32 + jitter, (y + 2) * T - 2, above_from=(y + 1) * T - 8)
            k += 1


def drain_files(map_id, strength_fn, keep_colour=False):
    for layer in ('ground', 'above'):
        path = os.path.join(OUT, '%s_%s.png' % (map_id, layer))
        img = Image.open(path).convert('RGBA')
        if keep_colour:
            img.save(os.path.join(OUT, '%s_color_%s.png' % (map_id, layer)), optimize=True)
        s = strength_fn(img.width, img.height)
        kit7.drain(img, s).save(path, optimize=True)
    prev = Image.open(os.path.join(OUT, map_id + '_ground.png')).convert('RGBA')
    prev.alpha_composite(Image.open(os.path.join(OUT, map_id + '_above.png')).convert('RGBA'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', map_id + '.png'))


# ====================================================================== the Fading Road

FR_W, FR_H = 50, 30
FR_GAP = [(26, 11), (27, 11)]            # STEP: the one stretch of the erased ravine narrow enough to blink over
FR_STORM = [(18, 11), (19, 11), (18, 12), (19, 12)]   # STILL: the Whiteout in the rock pass
FR_REVEAL = (40, 6)                      # REVEAL: an ink-fake bush in the hedge round a nook north of the camp
FR_SMASH = (29, 22)                      # SMASH: white crystal in the doorway of a rock ring south of the road
FR_LANTERN = (12, 10)                    # GLOW: the old lantern at the edge of the fog grove
FR_FOG = [(10, 9), (11, 9)]              # the fog cells GLOW clears (the way into the grove)
FR_GOJO = (7, 5)


def fading_road():
    c = Canvas('fading_road', 'Fading Road', FR_W, FR_H, art='chapter7', base='grass*', kitmod=kit7)
    # open ground inside the tree walls
    c.fill(cells(2, 2, FR_W - 3, FR_H - 4), 'grass*', walk=True)
    # the road
    road = [(x, 15) for x in range(40, FR_W)] + [(x, 14) for x in range(40, FR_W)]
    road += [(40, y) for y in range(11, 15)] + [(41, y) for y in range(11, 15)]
    road += [(x, y) for x in range(28, 42) for y in (11, 12)]
    road += [(x, y) for x in range(20, 26) for y in (11, 12)]
    road += [(x, y) for x in range(2, 18) for y in (14, 15)] + [(16, y) for y in range(11, 15)] + [(17, y) for y in range(11, 15)]
    c.fill(road, 'path*', walk=True)
    c.fill([(0, 14), (1, 14), (0, 15), (1, 15)], 'path*', walk=True)          # the way out west
    c.fill([(48, 14), (49, 14), (48, 15), (49, 15)], 'path*', walk=True)      # the Tear you came through
    # the erased ravine: paper where the land was rubbed out, top to bottom
    c.fill([(x, y) for x in (26, 27) for y in range(2, FR_H - 2)], 'erased*', walk=False)
    c.fill(FR_GAP, 'erased*', walk=True)       # walkable in the file; the overworld blocks it (a STEP gap)
    # the rock pass with the Whiteout: rocks all round but the two-row pass
    rocks = [(x, y) for x in range(18, 20) for y in range(2, FR_H - 2) if (x, y) not in FR_STORM]
    c.fill(rocks, 'grass*', walk=False)
    c.fill(FR_STORM, 'path*', walk=True)
    for k, (x, y) in enumerate(rocks):
        if y % 2 == 0 or (x, y + 1) in FR_STORM or (x, y - 1) in FR_STORM:
            c.prop(Image.open(os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter2', 'props',
                                           'boulder_%s.png' % ('a' if (x + y) % 2 else 'b'))).convert('RGBA'),
                   x * T + 16, (y + 1) * T, cells=[(x, y)])
    boulder = lambda x, y: Image.open(os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter2', 'props',
                                                   'boulder_%s.png' % ('a' if (x + y) % 2 else 'b'))).convert('RGBA')
    # REVEAL: a hedge ring north of the camp; its south side has one ink-fake bush (walkable in the file)
    hedge = [(x, 2) for x in range(37, 44)] + [(37, y) for y in range(3, 7)] + [(43, y) for y in range(3, 7)] + \
            [(x, 6) for x in range(38, 43) if (x, 6) != FR_REVEAL]
    c.fill(hedge, 'grass*', walk=False)
    for (x, y) in hedge:
        c.prop(kit7.bush(x * 7 + y), x * T + 16, (y + 1) * T, cells=[(x, y)])
    c.fill([FR_REVEAL], 'grass*', walk=True)
    # SMASH: a ring of rocks south of the road, white crystal in its west doorway (walkable in the file)
    ring = [(x, 20) for x in range(29, 34)] + [(x, 25) for x in range(29, 34)] + [(29, y) for y in range(21, 25)] + \
           [(33, y) for y in range(21, 25)]
    ring = [r for r in ring if r != FR_SMASH]
    c.fill(ring, 'grass*', walk=False)
    for (x, y) in ring:
        c.prop(boulder(x, y), x * T + 16, (y + 1) * T, cells=[(x, y)])
    c.fill([FR_SMASH], 'grass*', walk=True)
    # GLOW: the fog grove in the north-west behind a wall of bushes; the lantern is outside it, the fog in the gap
    grove_wall = [(x, 9) for x in range(2, 14)] + [(13, y) for y in range(2, 9)]
    c.fill(grove_wall, 'grass*', walk=False)
    for (x, y) in grove_wall:
        if (x, y) in FR_FOG:
            continue
        c.prop(kit7.bush(x * 5 + y * 3), x * T + 16, (y + 1) * T, cells=[(x, y)])
    c.fill([FR_LANTERN], 'grass*', walk=False)
    # tall grass (the Fading Road's "tall grass": wild heroes)
    for r in ((34, 18, 6, 5), (8, 18, 6, 4), (20, 20, 5, 5), (44, 20, 4, 4)):
        for (x, y) in cells(*r):
            if (x, y) in c.walk:
                c.fill([(x, y)], 'tall*', terrain=',')
    # the camp: Remy's tent, a campfire
    c.prop(Image.open(os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter3', 'props', 'tent_a.png')).convert('RGBA'),
           44 * T, 10 * T, 8 * T + 8, cells=[(43, 9), (44, 9)])
    c.prop(Image.open(os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter3', 'props', 'campfire.png')).convert('RGBA'),
           45 * T + 16, 12 * T, cells=[(45, 11)])
    c.prop(kit7.prop('milestone'), 6 * T + 16, 14 * T, 13 * T - 8, cells=[(6, 13)])
    c.prop(kit7.prop('tear_small'), 48 * T + 24, 16 * T + 8, 13 * T, shadow=False)
    # a few standing trees inside
    for (x, y) in ((30, 5), (33, 7), (22, 5), (23, 26), (36, 26), (11, 25), (5, 21), (45, 25), (14, 4)):
        c.fill([(x, y), (x + 1, y)], 'grass*', walk=False)
        c.prop(kit7.tree('round' if (x + y) % 2 else 'pine', x + y), x * T + 32, (y + 1) * T, y * T - 24)
    # tree walls round the edges
    c.walk -= {(x, y) for x in range(FR_W) for y in range(FR_H) if x < 2 and y not in (14, 15)}
    forest(c, (0, 0, FR_W, 2), 1)
    forest(c, (0, FR_H - 2, FR_W, 2), 2)
    forest(c, (0, 2, 2, FR_H - 4), 3)
    return c


FR_SIGNS = [
    {'id': 'fr_milestone', 'cells': [[6, 13]]},
    {'id': 'fr_sign_camp', 'cells': [[46, 13]]},
    {'id': 'fr_sign_ravine', 'cells': [[29, 13]]},
]


def write_fading_road(c):
    c.finish({
        'music': 'fading_road', 'music_fallback': 'route1', 'ambience': 'wind', 'floor_sound': 'grass', 'tint': '#f2f4ff',
        'motes': 'pages',
        'warps': [{'x': 49, 'y': y, 'kind': 'step', 'to': 'comet_hollow', 'spawn': 'from_tear', 'quiet': True} for y in (14, 15)] +
                 [{'x': 0, 'y': y, 'kind': 'step', 'to': 'hollowmere', 'spawn': 'entrance', 'quiet': True} for y in (14, 15)],
        'spawns': {'entrance': [47, 15, 'left'], 'from_hollowmere': [1, 15, 'right']},
        'signs': FR_SIGNS,
        'reveal_walls': [{'id': 'fr_fake_hedge', 'x': FR_REVEAL[0], 'y': FR_REVEAL[1]}],
        # after the Blank falls, Remy and Vell lay planks over the ravine, so the middle of the road can be walked to
        'step_gaps': [{'id': 'fr_ravine', 'cells': [list(g) for g in FR_GAP], 'bridged_if': 'unwritten_defeated'}],
        'smash_rocks': [{'id': 'fr_white_crystal', 'x': FR_SMASH[0], 'y': FR_SMASH[1], 'kind': 'blank'}],
        'still_things': [{'id': 'fr_whiteout', 'cells': [list(s) for s in FR_STORM], 'texture': RES + 'whiteout.png', 'frames': 4,
                          'fps': 6, 'x': 18 * T, 'y': 11 * T - 8, 'freeze': 5,
                          'look': 'A whirl of torn white scraps fills the pass. Walk into it and it would erase your footsteps, and then your feet.'}],
        'glow_spots': [{'id': 'fr_old_lantern', 'cells': [list(FR_LANTERN)], 'flag': 'fr_lantern_lit', 'x': FR_LANTERN[0] * T + 16,
                        'y': (FR_LANTERN[1] + 1) * T - 48,
                        'texture': 'res://assets/overworld/kit/chapter4/props/spirit_lantern_cold.png',
                        'lit_texture': 'res://assets/overworld/kit/chapter4/props/spirit_lantern_lit.png',
                        'opens': [list(o) for o in FR_FOG],
                        'cold': ["An old lantern, cold. Beyond it the grove is full of white fog. Something in there is humming to itself."],
                        'ask': 'Light the old lantern with GLOW?',
                        'lit': ["The Soul Stone's light fills the lantern. The fog pulls back from it like a held breath."],
                        'done': ["The old lantern glows. The fog stays back."]}],
        'overlays': [{'texture': 'res://assets/overworld/field/mire_fog.png', 'x': 9 * T, 'y': 7 * T, 'hide_if': 'fr_lantern_lit', 'front': True},
                     {'texture': RES + 'ravine_planks.png', 'x': FR_GAP[0][0] * T - 4, 'y': FR_GAP[0][1] * T - 6,
                      'show_if': 'unwritten_defeated'}],
        'echo_spots': [{'id': 'echo_fr_milestone', 'cells': [[6, 13]]}],
        'pickups': [
            {'id': 'fr_star_salve', 'x': 40, 'y': 4, 'item': 'star_salve', 'texture': POTION_TEX,
             'lines': ['A Star Salve, tucked in the hedge where the ink could not reach.']},
            {'id': 'fr_revive', 'x': 31, 'y': 23, 'item': 'revive_shard', 'texture': POTION_TEX,
             'lines': ['A Revive Shard, grown over with white crystal.']},
            {'id': 'fr_big_potion', 'x': 22, 'y': 24, 'item': 'big_potion', 'texture': POTION_TEX,
             'lines': ['A Big Potion, half erased. It still works.']},
            {'id': 'fr_power_tonic', 'x': 4, 'y': 24, 'item': 'power_tonic', 'texture': POTION_TEX,
             'lines': ['A Power Tonic. The label is blank, but it fizzes.']},
        ],
        'npcs': [
            {'id': 'fr_remy', 'sprite': 'aide', 'x': 42, 'y': 11, 'facing': 'down', 'move': 'still'},
            {'id': 'fr_vell', 'sprite': 'ranger', 'x': 33, 'y': 10, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'fr_vell', 'level': 48, 'flag': 'fr_vell_won', 'background': 'fading_road', 'sight': 3},
            {'id': 'fr_sketch_twins', 'sprite': 'student', 'x': 11, 'y': 13, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'fr_sketch_twins', 'level': 43, 'flag': 'fr_sketch_twins_won', 'background': 'fading_road', 'sight': 3},
            {'id': 'fr_walker', 'sprite': 'jogger', 'x': 22, 'y': 14, 'facing': 'left', 'move': 'still', 'event': 'route_battle',
             'encounter': 'fr_walker', 'level': 46, 'flag': 'fr_walker_won', 'background': 'fading_road', 'sight': 4},
            {'id': 'fr_gojo', 'sprite_path': 'res://assets/battle/sheets/gojo.png', 'actor_kind': 'hero', 'glow': '#3a6ae8',
             'x': FR_GOJO[0], 'y': FR_GOJO[1], 'facing': 'down', 'move': 'still', 'event': 'trust_battle', 'encounter': 'trust_gojo_satoru',
             'level': 50, 'hero': 'gojo_satoru', 'join_level': 47, 'victory_flag': 'gojo_trusted', 'hide_if': 'gojo_trusted',
             'background': 'fading_road'},
        ],
    })


def check_fading_road(c):
    start = (47, 15)
    walls = FR_GAP + FR_STORM + [FR_REVEAL, FR_SMASH]
    r = c.reachable(start, extra_blocked=walls)
    assert (0, 15) not in r, 'the way west must need STEP and STILL'
    assert (42, 11) in r and (33, 10) in r, 'Remy and Vell are on the open road'
    assert (40, 4) not in r and (31, 23) not in r and FR_GOJO not in r
    open_all = set(c.walk) | set(FR_FOG)
    saved = c.walk
    c.walk = open_all
    full = c.reachable(start)
    c.walk = saved
    for cell in ((0, 15), (40, 4), (31, 23), FR_GOJO, (22, 24), (4, 24), (11, 13), (22, 14), (6, 14)):
        assert cell in full, '%s not reachable with every power' % (cell,)
    print('fading road: %d walkable, %d on foot, %d with every power' % (len(c.walk), len(r), len(full)))


# ====================================================================== Hollowmere

HM_W, HM_H = 40, 32
HM_LOCK = [(x, y) for x in range(17, 22) for y in (15, 16)]
HM_TEAR = [(19, 3), (20, 3)]
HOUSES = [  # (style, x, y) of the plot's top-left cell; the door is on the bottom row
    (0, 4, 4), (1, 28, 4), (2, 3, 21), (3, 30, 20), (1, 11, 24), (0, 23, 24)]
FIRST_HAND = 3      # index into HOUSES


def house_cells(style, x, y):
    w = [5, 4, 6, 5][style]
    h = [4, 4, 4, 5][style]
    return w, h, [(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)]


def hollowmere():
    c = Canvas('hollowmere', 'Hollowmere', HM_W, HM_H, art='chapter7', base='grass*', kitmod=kit7)
    c.fill(cells(2, 2, HM_W - 3, HM_H - 4), 'grass*', walk=True)
    # streets and the square
    c.fill([(x, y) for x in range(2, HM_W) for y in (17, 18)], 'path*', walk=True)
    c.fill([(x, y) for x in (19, 20) for y in range(3, HM_H - 2)], 'path*', walk=True)
    c.fill(cells(13, 11, 14, 11), 'flag*', walk=True)
    # the Lock in the middle of the square
    c.fill(HM_LOCK, 'flag*', walk=False)
    c.prop(kit7.prop('lock_stand'), 19 * T + 16, 17 * T, 14 * T + 8)
    # the Tear at the top of town
    c.fill([(x, y) for x in range(17, 23) for y in (2, 3)], 'erased*', walk=False)
    c.fill(HM_TEAR, 'erased*', walk=True)
    c.prop(kit7.prop('tear_big'), 20 * T, 4 * T + 8, 0, shadow=False)
    # houses
    for i, (style, x, y) in enumerate(HOUSES):
        w, h, cs = house_cells(style, x, y)
        c.fill(cs, 'grass*', walk=False)
        c.prop(kit7.prop('house_%d' % style), (x + w / 2) * T, (y + h) * T, (y + 1) * T)
    c.prop(kit7.prop('well'), 9 * T + 16, 16 * T, 15 * T - 20, cells=[(9, 15)])
    for (x, y) in ((25, 9), (12, 9), (35, 12), (5, 11), (36, 27), (27, 14)):
        c.fill([(x, y), (x + 1, y)], 'grass*', walk=False)
        c.prop(kit7.tree('round' if (x + y) % 2 else 'pine', x * 3 + y), x * T + 32, (y + 1) * T, y * T - 24)
    for (x, y) in ((15, 7), (24, 7), (8, 19), (32, 16)):
        c.fill([(x, y)], 'grass*', walk=False)
        c.prop(kit7.bush(x + y * 2), x * T + 16, (y + 1) * T, cells=[(x, y)])
    c.fill([(38, 17), (39, 17), (38, 18), (39, 18)], 'path*', walk=True)
    forest(c, (0, 0, HM_W, 2), 4)
    forest(c, (0, HM_H - 2, HM_W, 2), 5)
    forest(c, (0, 2, 2, HM_H - 4), 6)
    c.walk -= {(x, y) for x in (38, 39) for y in range(HM_H) if y not in (17, 18)}
    forest(c, (38, 2, 2, HM_H - 4), 7)
    return c


def door_of(i):
    style, x, y = HOUSES[i]
    w, h, _ = house_cells(style, x, y)
    door = [2, 1, 3, 2][style]
    return (x + door, y + h - 1)


def write_hollowmere(c):
    signs = [{'id': 'hm_sign_%d' % i, 'cells': [list(door_of(i))]} for i in range(len(HOUSES)) if i != FIRST_HAND]
    signs.append({'id': 'hm_first_hand_door', 'cells': [list(door_of(FIRST_HAND))]})
    signs.append({'id': 'hm_lock', 'cells': [list(cc) for cc in HM_LOCK]})
    signs.append({'id': 'hm_well', 'cells': [[9, 15]]})
    signs.append({'id': 'hm_gate', 'cells': [[37, 16]]})
    echo = 'res://assets/overworld/kit/chapter7/people/'
    npcs = [
        {'id': 'hm_hale', 'sprite': 'hale', 'x': 23, 'y': 19, 'facing': 'left', 'move': 'still'},
        {'id': 'hm_jun', 'sprite': 'rival_jun', 'x': 19, 'y': 5, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
         'encounter': 'hm_jun', 'level': 47, 'flag': 'rival_jun_7_won', 'background': 'hollowmere',
         'after_scene': 'jun_choice'},
    ]
    for (nid, sprite, x, y, facing) in (('hm_echo_baker', 'lady', 9, 19, 'up'), ('hm_echo_kid', 'kid', 15, 13, 'right'),
                                        ('hm_echo_elder', 'grandpa', 33, 18, 'left'), ('hm_echo_guard', 'ranger', 35, 17, 'left'),
                                        ('hm_echo_girl', 'girl', 26, 21, 'down')):
        npcs.append({'id': nid, 'sprite_path': echo + 'echo_%s.png' % sprite, 'x': x, 'y': y, 'facing': facing,
                     'move': 'still', 'hide_if': 'hollowmere_restored'})
        npcs.append({'id': nid + '_real', 'sprite': sprite, 'x': x, 'y': y, 'facing': facing, 'move': 'still',
                     'show_if': 'hollowmere_restored'})
    c.finish({
        'music': 'hollowmere', 'music_fallback': 'hopewell', 'music_after': {'flag': 'hollowmere_restored', 'music': 'hollowmere_restored'},
        'ambience': 'wind', 'floor_sound': 'path', 'tint': '#f4f4fa', 'motes': 'pages',
        'warps': [{'x': 39, 'y': y, 'kind': 'step', 'to': 'fading_road', 'spawn': 'from_hollowmere', 'quiet': True} for y in (17, 18)] +
                 [{'x': x, 'y': 3, 'kind': 'step', 'to': 'the_blank', 'spawn': 'entrance', 'quiet': True,
                   'require_flag': 'jun_crystal_broken',
                   'blocked_line': "The Tear hums. The white inside it is so bright it pushes you back. Not yet."} for x in (19, 20)],
        'spawns': {'entrance': [37, 18, 'left'], 'from_blank': [19, 5, 'down']},
        'signs': signs,
        'overlays': [{'texture': ART + 'hollowmere_color_ground.png', 'x': 0, 'y': 0, 'show_if': 'hollowmere_restored'},
                     {'texture': ART + 'hollowmere_color_above.png', 'x': 0, 'y': 0, 'show_if': 'hollowmere_restored', 'front': True}],
        'echo_spots': [{'id': 'echo_hm_lock', 'cells': [list(cc) for cc in HM_LOCK]},
                       {'id': 'echo_hm_first_hand', 'cells': [list(door_of(FIRST_HAND))]},
                       {'id': 'echo_hm_well', 'cells': [[9, 15]]}],
        'pickups': [
            {'id': 'hm_ether', 'x': 6, 'y': 28, 'item': 'ether', 'texture': POTION_TEX, 'lines': ['An Ether, drawn in pencil. It tastes real enough.']},
            {'id': 'hm_revive', 'x': 34, 'y': 6, 'item': 'revive_shard', 'texture': POTION_TEX, 'lines': ['A Revive Shard on a sketched windowsill.']},
        ],
        'npcs': npcs,
    })


def check_hollowmere(c):
    r = c.reachable((37, 18), extra_blocked=HM_TEAR)
    for cell in ((23, 19), (19, 5), (9, 19), (15, 13), (33, 18), (35, 17), (26, 21), (6, 28), (34, 6), (9, 16), (19, 14)):
        assert cell in r, '%s should be reachable in Hollowmere' % (cell,)
    for i in range(len(HOUSES)):
        d = door_of(i)
        assert (d[0], d[1] + 1) in r, 'house %d door must face open ground' % i
    print('hollowmere: %d walkable, %d reachable' % (len(c.walk), len(r)))


# ====================================================================== the Blank

BL_W, BL_H = 24, 20


def the_blank():
    c = Canvas('the_blank', 'The Blank', BL_W, BL_H, art='chapter7', base='blankvoid*', kitmod=kit7)
    for y in range(BL_H):
        for x in range(BL_W):
            dx, dy = (x + 0.5 - 12) / 9.5, (y + 0.5 - 9.5) / 7.2
            if dx * dx + dy * dy <= 1.0:
                c.fill([(x, y)], 'blank*', walk=True)
    c.fill([(x, y) for x in (11, 12) for y in range(14, BL_H)], 'blank*', walk=True)
    return c


def write_the_blank(c):
    c.finish({
        'music': 'the_blank', 'music_fallback': 'boss', 'ambience': 'library', 'floor_sound': 'path', 'covered': True, 'tint': '#eef2ff',
        'motes': 'pages',
        'warps': [{'x': x, 'y': BL_H - 1, 'kind': 'step', 'to': 'hollowmere', 'spawn': 'from_blank', 'quiet': True} for x in (11, 12)],
        'spawns': {'entrance': [12, 17, 'up']},
        'signs': [],
        'npcs': [{'id': 'bl_unwritten', 'sprite_path': 'res://assets/battle/sheets/unwritten.png', 'actor_kind': 'hero',
                  'x': 12, 'y': 6, 'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'unwritten',
                  'level': 50, 'flag': 'unwritten_defeated', 'hide_if': 'unwritten_defeated', 'background': 'the_blank',
                  'music': 'unwritten_battle', 'music_fallback': 'boss', 'after_scene': 'unwritten'}],
    })


def smooth_blank():
    """Redraws the Blank's floor as one smooth page-shaped island with an ink edge (the walk grid stays the same)."""
    from PIL import ImageDraw
    path = os.path.join(OUT, 'the_blank_ground.png')
    img = Image.open(path).convert('RGBA')
    void = Image.new('RGBA', img.size, (214, 220, 236, 255))
    vd = ImageDraw.Draw(void)
    r = np.random.default_rng(9)
    cols = [(232, 58, 58), (58, 106, 232), (63, 174, 90), (240, 138, 40), (160, 80, 224), (240, 196, 58)]
    for k in range(260):
        x, y = r.uniform(0, img.width), r.uniform(0, img.height)
        vd.point((x, y), fill=(236, 240, 250, 255) if k % 9 else cols[k % 6] + (255,))
    mask = Image.new('L', img.size, 0)
    md = ImageDraw.Draw(mask)
    cx, cy, rx, ry = 12 * T, 9.5 * T, 9.5 * T, 7.2 * T
    md.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)
    md.rectangle([11 * T, 14 * T, 13 * T, BL_H * T], fill=255)
    page = Image.new('RGBA', img.size, (250, 250, 253, 255))
    pd = ImageDraw.Draw(page)
    for y in range(0, img.height, 16):
        pd.line([(0, y), (img.width, y)], fill=(230, 233, 244, 255))
    out = void.copy()
    out.paste(page, (0, 0), mask)
    edge = mask.filter(__import__('PIL.ImageFilter', fromlist=['x']).FIND_EDGES)
    ink = Image.new('RGBA', img.size, (70, 72, 98, 255))
    out.paste(ink, (0, 0), edge.point(lambda v: 255 if v > 40 else 0))
    out.save(path, optimize=True)
    prev = out.copy()
    prev.alpha_composite(Image.open(os.path.join(OUT, 'the_blank_above.png')).convert('RGBA'))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'the_blank.png'))


# ====================================================================== pale people (Hollowmere's echoes)

def echo_people():
    out = os.path.join(kit7.KIT, 'people')
    os.makedirs(out, exist_ok=True)
    for name in ('lady', 'kid', 'grandpa', 'ranger', 'girl'):
        img = Image.open(os.path.join(ROOT, 'assets', 'overworld', 'people', name + '.png')).convert('RGBA')
        s = np.full((img.height, img.width), 0.82)
        pale = kit7.drain(img, s)
        a = np.array(pale)
        a[..., 3] = (a[..., 3].astype(float) * 0.82).astype(np.uint8)
        Image.fromarray(a, 'RGBA').save(os.path.join(out, 'echo_%s.png' % name))


def ravine_planks():
    """Rope-and-plank crossing over the Fading Road's ravine, laid once the Blank is beaten."""
    from PIL import ImageDraw
    w, h = 2 * T + 8, T + 12
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k, x in enumerate(range(4, w - 4, 7)):
        tone = (128 + (k * 37) % 24, 96 + (k * 23) % 18, 66)
        d.rectangle([x, 8, x + 5, h - 8], fill=tone + (255,))
        d.line([x, 8, x, h - 8], fill=(168, 130, 92, 255))
        d.line([x + 5, 8, x + 5, h - 8], fill=(86, 62, 42, 255))
    for y in (6, h - 8):
        d.line([0, y, w - 1, y], fill=(200, 182, 140, 255), width=2)
    for x in (0, w - 5):
        for y in (2, h - 14):
            d.rectangle([x, y, x + 4, y + 12], fill=(92, 66, 44, 255))
            d.line([x, y, x + 4, y], fill=(150, 116, 80, 255))
    kit7.save(img, 'props', 'ravine_planks')


def main():
    ravine_planks()
    echo_people()
    fr = fading_road()
    check_fading_road(fr)
    write_fading_road(fr)
    drain_files('fading_road', lambda w, h: kit7.strength_east_west(w, h, 5 * T, 46 * T, seed=3))
    hm = hollowmere()
    check_hollowmere(hm)
    write_hollowmere(hm)

    def hm_strength(w, h):
        s = np.full((h, w), 0.93)
        s[:, int(36 * T):] = np.linspace(0.93, 0.7, w - int(36 * T))[None, :]
        return s
    drain_files('hollowmere', hm_strength, keep_colour=True)
    bl = the_blank()
    write_the_blank(bl)
    smooth_blank()
    print('the blank: %d walkable' % len(bl.walk))


if __name__ == '__main__':
    main()
