"""Hopewell Town: lays out the map and draws it as original pixel art (no outside files).

Run:  python tools/make_town.py
Writes:
  assets/overworld/hopewell_ground.png   everything flat + buildings/trees/props (drawn under people)
  assets/overworld/hopewell_above.png    the parts that hang over people (tree tops, lamp heads, roofs' tops)
  assets/overworld/hopewell_lights.png   night lights (lit windows, porch lights, street-lamp glow), added on top at night
  assets/overworld/anim_flowers.png      2-frame flower tiles (shared legacy palette)
  assets/overworld/hopewell_anim_flowers.png  2-frame flowers with the vibrant Hopewell palette
  assets/overworld/anim_sparkle.png      water sparkle frames
  assets/overworld/grass_front.png       tall-grass blades drawn over a person's legs
  data/maps/hopewell_town.json           blocked cells, buildings, doors, signs, people, Blots
  tools/preview/town_*.png               previews for checking by eye (not used by the game)
Tiles are 32x32 (the game draws at 640x360, "2x pixels").
"""
import json
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from pixelart import (hexc, shade, mix, new, outline, paste, rect, hline, vline, ellipse, rng,
                      draw_text, text_width, INK)
import gemini_buildings as gb

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG_DIR = os.path.join(ROOT, 'assets', 'overworld')
MAP_PATH = os.path.join(ROOT, 'data', 'maps', 'hopewell_town.json')
PREV_DIR = os.path.join(ROOT, 'tools', 'preview')
T = 32
W, H = 60, 46
PW, PH = W * T, H * T

P = dict(
    grass=hexc('82d458'), grass_d=hexc('46943c'), grass_l=hexc('9ee472'), grass_hi=hexc('c4f29c'), meadow=hexc('72c64c'),
    tall=hexc('5aac4a'), tall_d=hexc('3a7c36'), tall_l=hexc('8ed06a'),
    path=hexc('d8b47c'), path_d=hexc('9a6e45'), path_s=hexc('c99b63'), path_l=hexc('ebd19b'), path_shadow=hexc('39753f'),
    sand=hexc('f4e6b4'), sand_d=hexc('dcc892'), sand_l=hexc('fff6d8'),
    water=hexc('5ea8e6'), water_d=hexc('3e88cc'), water_l=hexc('a6d8f6'), foam=hexc('e4f6ff'), bank=hexc('cdb27a'),
    stone=hexc('dcd4c4'), stone_d=hexc('b2a896'), stone_l=hexc('f2ece0'), curb=hexc('9c9282'),
    plank=hexc('c48c52'), plank_d=hexc('8c5c30'), plank_l=hexc('dcaa70'),
    leaf=hexc('4c9a48'), leaf_d=hexc('2f6e36'), leaf_l=hexc('7cc462'), trunk=hexc('8a5a32'),
    white=hexc('f8f8f2'),
)


# ================================================================== layout

class Town:
    def __init__(self):
        self.t = [['.'] * W for _ in range(H)]
        self.objs = []
        self.occ = [[None] * W for _ in range(H)]
        self.buildings = []
        self.signs = []
        self.npcs = []
        self.blots = []
        self.decals = []   # ground decals: doormats
        self.skipped = []  # trees left out by tree() (printed so the layout can be tidied)

    def fill(self, x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if 0 <= xx < W and 0 <= yy < H:
                    self.t[yy][xx] = ch

    def obj(self, kind, x, y, w=1, h=1, blocks=True, **kw):
        o = dict(kind=kind, x=x, y=y, w=w, h=h, blocks=blocks, **kw)
        if blocks:
            for yy in range(y, y + h):
                for xx in range(x, x + w):
                    assert 0 <= xx < W and 0 <= yy < H, (kind, x, y)
                    assert self.occ[yy][xx] is None, 'overlap: %s at %d,%d with %s' % (kind, xx, yy, self.occ[yy][xx])
                    self.occ[yy][xx] = kind
        self.objs.append(o)
        return o

    def free(self, x, y):
        return 0 <= x < W and 0 <= y < H and self.occ[y][x] is None and self.t[y][x] != '~'

    def tree(self, x, y, variant='round'):
        """A 2x2 tree. Skipped (with a note) where it would look wrong: standing on a street, the beach or water,
        its leaves hanging over a street, or its top overlapping a house's roof or a bush."""
        cells = [(xx, yy) for xx in (x, x + 1) for yy in (y, y + 1)]
        if not all(self.free(xx, yy) for xx, yy in cells):
            return
        if any(self.t[yy][xx] in '=#:+' for xx, yy in cells):
            self.skipped.append((x, y, 'on a street'))
            return
        if y > 0 and any(self.t[y - 1][xx] in '=#:+~' for xx in (x, x + 1)):
            self.skipped.append((x, y, 'leaves over a street'))
            return
        tx0, ty0, tx1, ty1 = x * 32, y * 32 - 16, x * 32 + 64, y * 32 + 64
        for o in self.objs:
            if o['kind'] not in ('building', 'bush', 'lamp', 'sign', 'mailbox', 'bench', 'board'):
                continue
            ox0, oy0 = o['x'] * 32, o['y'] * 32 - (o['spec'].get('over', 0) + 44 if o['kind'] == 'building' else 24)
            ox1, oy1 = (o['x'] + o['w']) * 32, (o['y'] + o['h']) * 32
            if o['kind'] == 'building':
                ox0, ox1 = ox0 - 14, ox1 + 14
            if min(tx1, ox1) - max(tx0, ox0) > 6 and min(ty1, oy1) - max(ty0, oy0) > 6:
                self.skipped.append((x, y, 'overlaps a %s' % o['kind']))
                return
        self.obj('tree', x, y, 2, 2, variant=variant)

    def building(self, bid, name, x, y, spec):
        o = self.obj('building', x, y, spec['w'], spec['h'], spec=spec, bid=bid)
        doors = [[x + c, y + spec['h'] - 1] for c in spec['doors']]
        self.buildings.append(dict(id=bid, name=name, x=x, y=y, w=spec['w'], h=spec['h'], doors=doors))
        if not spec.get('gemini'):   # the Gemini buildings have their own steps; a mat would sit out on the road
            for dx, dy in doors:
                self.decals.append(('mat', dx, dy + 1))
        return o

    def sign(self, sid, x, y, kind='sign'):
        self.obj(kind, x, y, 2 if kind == 'board' else 1, 1)
        self.signs.append(dict(id=sid, cells=[[x + i, y] for i in range(2 if kind == 'board' else 1)]))

    def fence_line(self, x0, y0, x1, y1, style='wood', skip=()):
        for yy in range(y0, y1 + 1):
            for xx in range(x0, x1 + 1):
                if (xx, yy) not in skip:
                    self.obj('fence', xx, yy, style=style)

    def npc(self, nid, sprite, x, y, facing='down', move='still', **kw):
        self.npcs.append(dict(id=nid, sprite=sprite, x=x, y=y, facing=facing, move=move, **kw))

    def blot(self, bid, x, y, encounter, level):
        self.blots.append(dict(id=bid, x=x, y=y, encounter=encounter, level=level))


# Building looks. w/h = footprint in tiles. doors = door columns. over = pixels drawn above the footprint.
B = {
    'player_house': dict(curtains=hexc('f4c0c8'), w=5, h=4, roof='gable', roof_c=hexc('d85c4a'), wall='siding', wall_c=hexc('f6eacb'), doors=[2],
                         door_c=hexc('a8643a'), windows=[1, 3], chimney=True, over=14, flowerbox=True, shutters=hexc('5a8ad0'),
                         dormers=[1], pots=True),
    'neighbor_house': dict(curtains=hexc('c8e0f4'), w=5, h=4, roof='gable', roof_c=hexc('4a7cc8'), wall='siding', wall_c=hexc('eaf0f4'), doors=[2],
                           door_c=hexc('6a4a8a'), windows=[1, 3], gable=True, flowerbox=True, vent=0.6, pots=True),
    'house_a': dict(curtains=hexc('f8e8a8'), w=5, h=4, roof='gable', roof_c=hexc('5aa65a'), wall='brick', wall_c=hexc('e8b890'), doors=[1],
                    door_c=hexc('5a7a3a'), windows=[2.6, 3.55], chimney=True, over=14, flowerbox=True, dormers=[1], pots=True),
    'house_b': dict(curtains=hexc('d8c8f0'), w=5, h=4, roof='gable', roof_c=hexc('9468ba'), wall='siding', wall_c=hexc('fbf2e2'), doors=[3],
                    door_c=hexc('b05050'), windows=[0.55, 1.75], gable=True, shutters=hexc('9468ba'), flowerbox=True, vent=0.7,
                    pots=True),
    'lab': dict(w=8, h=5, roof='flat', roof_c=hexc('b6c6d6'), wall='panel', wall_c=hexc('f4f6f8'), stripe=hexc('4a8ad8'),
                doors=[3, 4], door_style='glass', windows=[1, 2, 5, 6], window_style='wide', sign='HALE LAB',
                sign_c=hexc('2c5aa0'), solar=True, dish=True, over=20, ac=[150]),
    'center': dict(w=7, h=5, roof='gable', roof_c=hexc('36a69e'), wall='plain', wall_c=hexc('fbfbf6'), stripe=hexc('36a69e'),
                   doors=[3], door_style='glass', windows=[0.9, 1.9, 4.1, 5.1], window_style='wide', sign='HUMANMON CENTER',
                   sign_c=hexc('1e7a72'), emblem=True, dormers=[1, 5]),
    'mart': dict(w=6, h=4, roof='flat', roof_c=hexc('5ab070'), wall='plain', wall_c=hexc('f8f4e6'), doors=[2],
                 door_style='glass', windows=[[0.6, 44], 4], window_style='shop', awning=(hexc('48a060'), hexc('f8f8f0')),
                 sign='MART', sign_c=hexc('2e7a44'), ac=[18, 150]),
    'cafe': dict(curtains=hexc('f8d0c0'), w=5, h=4, roof='gable', roof_c=hexc('b4744a'), wall='plain', wall_c=hexc('f9e4d4'), doors=[2],
                 door_c=hexc('7a4a2a'), windows=[1, 3], awning=(hexc('f088a8'), hexc('fff4f0')), sign='CAFE',
                 sign_c=hexc('a04a68'), chimney=True, over=14),
    'comics': dict(w=5, h=4, roof='flat', roof_c=hexc('7452aa'), wall='plain', wall_c=hexc('f8d850'), doors=[3],
                   door_c=hexc('d84040'), windows=[0.85, 1.95], window_style='comics', sign='COMICS', sign_c=hexc('d83838'),
                   burst=True, ac=[122]),
    'library': dict(w=7, h=5, roof='gable', roof_c=hexc('3e7a5a'), wall='brick', wall_c=hexc('c27050'), doors=[3],
                    door_c=hexc('6a3e24'), windows=[0.75, 1.75, 4.25, 5.25], window_style='arch', columns=True, sign='LIBRARY',
                    sign_c=hexc('3e5a3a'), dormers=[1.25, 4.75]),
    'school': dict(w=8, h=5, roof='gable', roof_c=hexc('dc843a'), wall='brick', wall_c=hexc('e09a72'), doors=[3, 4],
                   door_c=hexc('3a5a8a'), windows=[1, 2, 5, 6], clock=True, flag=True, sign='SCHOOL',
                   sign_c=hexc('3a5a8a'), over=26, dormers=[1.5, 6]),
    'town_hall': dict(w=8, h=5, roof='gable', roof_c=hexc('66788e'), wall='stone', wall_c=hexc('e4dccc'), doors=[3, 4],
                      door_c=hexc('6a4028'), windows=[1, 6], window_style='arch', columns=True, tower=True,
                      sign='TOWN HALL', sign_c=hexc('4a4a5a'), over=32, dormers=[1, 6]),
}


# Every building is a Gemini pack 5 picture (tools/gemini_buildings.py), shrunk onto the plot above. Fitting it
# moves the door to where Gemini drew it and sets how far the roof rises above the plot (over).
GEMINI = {'player_house': 'hw_red_house', 'neighbor_house': 'hw_blue_house', 'house_a': 'hw_brick_house',
          'house_b': 'hw_porch_house', 'lab': 'hw_lab', 'center': 'hw_center', 'mart': 'hw_mart',
          'comics': 'hw_comics', 'cafe': 'hw_cafe', 'school': 'hw_school', 'town_hall': 'hw_town_hall',
          'library': 'hw_library'}
FITTED = {}
for _bid, _pic in GEMINI.items():
    _b = B[_bid]
    FITTED[_bid] = gb.fit(_pic, _b['w'], _b['h'], sign=_b.get('sign'), sign_c=_b.get('sign_c'))
    _b['doors'] = FITTED[_bid].doors
    _b['over'] = FITTED[_bid].over
    _b['chimney'] = FITTED[_bid].smoke is not None
    _b['gemini'] = _bid


def layout():
    t = Town()
    # ---- terrain ----
    t.fill(0, 39, W, 3, ':')            # beach
    t.fill(0, 42, W, 4, '~')            # sea
    t.fill(29, 42, 2, 3, '+')           # dock
    t.fill(3, 19, 54, 2, '=')           # Upper Street
    t.fill(3, 29, 54, 2, '=')           # Main Street
    t.fill(3, 37, 54, 2, '=')           # Shore Street
    t.fill(29, 0, 2, 30, '=')           # Hero Avenue (north gate -> square)
    t.fill(3, 19, 2, 20, '=')           # west lane
    t.fill(55, 19, 2, 20, '=')          # east lane
    t.fill(23, 31, 2, 6, '=')           # lane by the school
    t.fill(36, 31, 2, 6, '=')           # lane by the library
    t.fill(23, 21, 14, 8, '#')          # town square
    t.fill(16, 3, 5, 4, '~')            # meadow pond
    t.fill(17, 2, 3, 1, '~')
    t.fill(15, 4, 1, 2, '~')
    t.fill(50, 14, 6, 4, '~')           # duck pond
    t.fill(51, 13, 3, 1, '~')
    t.fill(56, 15, 1, 2, '~')
    # tall grass in the North Meadow (where the Blots live)
    t.fill(4, 4, 10, 6, ',')
    t.fill(40, 3, 14, 6, ',')
    t.fill(22, 6, 5, 4, ',')
    t.fill(33, 7, 5, 4, ',')
    # flowers
    for (x, y, w, h) in [(14, 2, 2, 1), (21, 4, 1, 2), (15, 7, 3, 1), (2, 13, 4, 1), (12, 13, 4, 1),
                         (19, 14, 3, 2), (33, 14, 4, 2), (49, 18, 2, 1), (54, 18, 2, 1), (26, 31, 8, 1),
                         (10, 22, 3, 1), (44, 22, 3, 1), (52, 22, 3, 2), (38, 33, 1, 3), (5, 33, 1, 3)]:
        t.fill(x, y, w, h, '*')
    for (x, y) in [(6, 18), (12, 18), (5, 28), (9, 22)]:
        t.fill(x, y, 1, 1, '*')

    # ---- buildings ----
    t.building('player_house', "Your House", 6, 15, B['player_house'])
    t.building('neighbor_house', "Neighbor's House", 13, 15, B['neighbor_house'])
    t.building('lab', "Professor Hale's Lab", 40, 14, B['lab'])
    t.building('house_a', "The Greens' House", 5, 25, B['house_a'])
    t.building('center', "Humanmon Center", 14, 24, B['center'])
    t.building('mart', "Hopewell Mart", 38, 25, B['mart'])
    t.building('comics', "Panel & Page Comics", 46, 25, B['comics'])
    t.building('cafe', "Sunny Side Cafe", 6, 33, B['cafe'])
    t.building('school', "Hopewell School", 13, 32, B['school'])
    t.building('town_hall', "Town Hall", 26, 32, B['town_hall'])
    t.building('library', "Library", 39, 32, B['library'])
    t.building('house_b', "The Parks' House", 48, 33, B['house_b'])

    # ---- the North Meadow fence, gate and Route 1 barricade ----
    t.fence_line(2, 12, 57, 12, style='wood', skip={(29, 12)})
    for x in range(28, 32):
        t.obj('barricade', x, 1)
    t.sign('route_sign', 31, 2)
    t.sign('meadow_sign', 31, 11)

    # ---- town square ----
    t.obj('fountain', 28, 23, 4, 3)
    for (x, y) in [(24, 22), (35, 22), (24, 27), (35, 27)]:
        t.obj('lamp', x, y)
    t.obj('bench', 25, 25, 2, 1)
    t.obj('bench', 33, 25, 2, 1)
    t.sign('notice_board', 32, 21, kind='board')
    t.obj('planter', 26, 21, 2, 1)
    t.obj('planter', 26, 28, 2, 1)
    t.obj('planter', 32, 28, 2, 1)

    # ---- signs, mailboxes, props ----
    t.sign('town_sign', 31, 14)
    t.sign('player_mailbox', 11, 18, kind='mailbox')
    t.sign('neighbor_mailbox', 18, 18, kind='mailbox')
    t.sign('beach_sign', 27, 39)
    t.sign('pond_sign', 49, 15)
    for (x, y) in [(22, 19 - 1), (37, 18), (22, 30 + 1), (12, 30 + 1), (46, 31), (54, 36), (5, 36 - 1)]:
        pass
    for (x, y) in [(21, 23), (37, 23), (12, 33), (25, 35), (34, 35), (46, 36), (3, 18), (56, 18), (28, 18), (31, 18)]:
        t.obj('lamp', x, y)
    t.obj('table', 11, 34)
    t.obj('table', 12, 35, over_c=hexc('3c9ad0'))
    t.obj('crate', 44, 27)
    t.obj('crate', 44, 28)
    t.obj('barrel', 45, 28)
    t.obj('bin', 37, 28)
    t.obj('bin', 21, 28)
    t.obj('bench', 52, 26, 2, 1)
    t.obj('bench', 52, 18, 2, 1)
    t.obj('rowboat', 31, 43, 2, 1)
    t.obj('umbrella', 18, 40)
    t.obj('umbrella', 41, 40, over_c=hexc('40a0e0'))
    t.obj('sandcastle', 45, 40)
    for (x, y) in [(6, 41), (53, 40), (34, 41), (9, 10), (38, 4), (27, 3)]:
        t.obj('rock', x, y)
    # hedges along the house gardens
    for x in (5, 11, 12, 19):
        t.obj('bush', x, 16)
    for x in (4, 10):
        t.obj('bush', x, 27)
    for (x, y) in [(13, 27), (21, 25), (37, 26), (45, 26), (51, 27), (11, 32), (25, 33), (34, 33), (47, 35), (53, 35)]:
        t.obj('bush', x, y)

    # ---- trees: border forest, then town trees ----
    for y in range(0, 38, 2):
        t.tree(0, y, 'pine' if y % 4 == 0 else 'round')
        t.tree(58, y, 'pine' if y % 4 == 2 else 'round')
    for x in range(2, 28, 2):
        t.tree(x, 0, 'pine' if x % 4 == 0 else 'round')
    for x in range(32, 58, 2):
        t.tree(x, 0, 'pine' if x % 4 == 2 else 'round')
    for (x, y, v) in [(15, 8, 'round'), (21, 2, 'pine'), (38, 9, 'round'), (46, 9, 'pine'), (55, 9, 'round'),
                      (2, 2, 'round'), (24, 2, 'round'), (34, 2, 'pine'), (55, 2, 'pine'), (18, 9, 'pine'),
                      (2, 10, 'pine'),
                      (22, 13, 'round'), (25, 13, 'round'), (35, 16, 'round'), (37, 13, 'pine'), (47, 12 + 1, 'round'),
                      (2, 21, 'round'), (6, 21, 'round'), (13, 21, 'round'), (17, 21, 'pine'), (40, 21, 'round'),
                      (48, 21, 'pine'), (55, 22, 'round'), (52, 23, 'round'), 
                      (53, 25 + 3, 'pine'), (2, 31, 'round'), (53, 31, 'round'), (11, 25, 'round'),
                      (2, 35, 'pine'), (20, 13, 'pine'), (44, 22 - 1, 'round')]:
        t.tree(x, y, v)

    # ---- greenery where trees can't go (next to the streets), and small street details ----
    def try_obj(kind, x, y, w=1, h=1, **kw):
        cells = [(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)]
        if all(t.free(xx, yy) and t.t[yy][xx] not in '=#:+~,' for xx, yy in cells):
            t.obj(kind, x, y, w, h, **kw)
    for (x, y) in [(6, 22), (7, 22), (12, 22), (13, 23), (19, 22), (20, 23), (39, 22), (40, 22), (47, 22),
                   (48, 23), (43, 22), (54, 24), (54, 23), (53, 32), (2, 22), (2, 32), (2, 36), (8, 14), (9, 14),
                   (22, 32), (22, 34), (46, 32), (21, 27)]:
        try_obj('bush', x, y)
    for (x, y) in [(22, 22), (38, 21), (22, 36), (37, 36), (5, 31), (54, 31)]:
        try_obj('hydrant', x, y)
    for (x, y) in [(7, 18), (10, 18), (14, 18), (17, 18), (37, 27), (16, 28), (19, 28), (39, 29 - 1), (47, 28),
                   (8, 36), (14, 36), (28, 36), (31, 36), (42, 36), (50, 36), (9, 28)]:
        try_obj('flowerpot', x, y)
    for (x, y) in [(20, 35), (21, 35)]:
        try_obj('bike', x, y)
    for (x, y) in [(36, 4), (12, 11), (47, 10), (56, 11)]:
        try_obj('stump', x, y)
    t.obj('bench', 47, 17, 2, 1) if all(t.free(xx, 17) for xx in (47, 48)) else None
    # crosswalks where Hero Avenue meets the streets, manholes, stepping stones to the back gardens
    for y in (19, 20):
        t.decals.append(('cross_v', 27, y))
        t.decals.append(('cross_v', 32, y))
    for x in (29, 30):
        t.decals.append(('cross_h', x, 18))
    for (x, y) in [(10, 30), (45, 20), (33, 38), (16, 38), (56, 25)]:
        t.decals.append(('manhole', x, y))
    for (x, y) in [(20, 16), (20, 17), (12, 26), (12, 27)]:
        if t.free(x, y):
            t.decals.append(('stones', x, y))

    # ---- people (dialogue lives in data/story/hopewell_dialogue.json) ----
    t.npc('mom', 'mom', 10, 19, 'left', hide_if='has_starter')
    t.npc('ranger', 'ranger', 29, 12, 'down', after_flag='has_starter', after_x=28, after_y=13, after_facing='right')
    t.npc('grandpa', 'grandpa', 27, 24, 'right')
    t.npc('girl', 'girl', 11, 37, 'down', move='look')
    # Toby, Maya, Ms. Reed and Mayor Hart now wait inside their buildings (tools/make_gemini_rooms.py)
    t.npc('lady', 'lady', 52, 19, 'up')
    t.npc('fisher', 'fisher', 30, 44, 'down')
    t.npc('jogger', 'jogger', 34, 21, 'left', move='wander', radius=2)
    t.npc('neighbor', 'player_plain', 16, 19, 'down', move='hidden')   # placeholder for a later story beat

    # ---- Blots in the North Meadow ----
    t.blot('blot_1', 7, 6, 'first_fight', 2)
    t.blot('blot_2', 11, 8, 'first_fight', 3)
    t.blot('blot_3', 24, 7, 'first_fight', 3)
    t.blot('blot_4', 35, 9, 'blot_pair', 3)
    t.blot('blot_5', 44, 5, 'blot_pair', 4)
    t.blot('blot_6', 50, 4, 'big_blot', 5)
    return t


# ================================================================== ground

def tile_mask(t, chars):
    m = np.zeros((H, W), bool)
    for y in range(H):
        for x in range(W):
            m[y, x] = t.t[y][x] in chars
    return m


def to_px(m, smooth=0):
    img = Image.fromarray((m * 255).astype('uint8')).resize((PW, PH), Image.NEAREST)
    if smooth:
        img = img.filter(ImageFilter.GaussianBlur(smooth))
    return np.array(img) >= 128


def morph(mask, n, grow):
    img = Image.fromarray((mask * 255).astype('uint8'))
    img = img.filter(ImageFilter.MaxFilter(2 * n + 1) if grow else ImageFilter.MinFilter(2 * n + 1))
    return np.array(img) >= 128


def draw_ground(t):
    arr = np.zeros((PH, PW, 4), np.uint8)
    arr[:, :] = P['grass']
    img = Image.fromarray(arr, 'RGBA')
    d = ImageDraw.Draw(img)
    # 4 varied GBA grass treatments (soft dappled patches, 3-5 blade tuft clusters, tiny wildflowers)
    for y in range(H):
        for x in range(W):
            r = rng('grass', x, y)
            variant = r.randint(0, 3)
            tx0, ty0 = x * T, y * T
            # Subtle organic 3-5px dappled grass blades (no boxy or circular stamps!)
            if variant == 1:
                for ox, oy in [(6, 10), (14, 18), (22, 12)]:
                    d.rectangle([tx0 + ox, ty0 + oy, tx0 + ox + 2, ty0 + oy + 1], fill=P['grass_l'])
            for _ in range(r.randint(2, 4)):
                px, py = tx0 + r.randint(3, 24), ty0 + r.randint(4, 26)
                d.point((px, py + 2), fill=P['grass_d'])
                d.point((px + 1, py + 1), fill=P['grass_d'])
                d.point((px + 2, py + 2), fill=P['grass_d'])
                d.point((px + 3, py), fill=P['grass_d'])
                d.point((px + 4, py + 2), fill=P['grass_d'])
                d.point((px + 1, py + 2), fill=P['grass_l'])
                d.point((px + 3, py + 1), fill=P['grass_hi'])
            if variant == 3 and r.random() < 0.45:
                fx, fy = tx0 + r.randint(6, 22), ty0 + r.randint(6, 22)
                fcol = (248, 232, 110, 255) if r.random() < 0.5 else (255, 250, 235, 255)
                for ox, oy in [(0, 0), (4, 2), (2, -3)]:
                    d.point((fx + ox, fy + oy + 1), fill=P['grass_d'])
                    d.point((fx + ox, fy + oy), fill=fcol)
    arr = np.array(img)

    def paint(mask, c):
        arr[mask] = c

    # sand
    sand = to_px(tile_mask(t, ':~+'), 0) & ~to_px(tile_mask(t, '~+'), 0)
    sand = to_px(tile_mask(t, ':'), 6) | (to_px(tile_mask(t, ':'), 0))
    paint(sand, P['sand'])
    r = rng('sand')
    ys, xs = np.nonzero(sand)
    for i in range(0, len(xs), 37):
        j = r.randrange(len(xs))
        arr[ys[j], xs[j]] = P['sand_d'] if r.random() < 0.7 else P['sand_l']
    # paths with rounded corners, darker rim, worn lighter center, overhanging grass blades & pebble clusters
    pm = to_px(tile_mask(t, '=#'), 6)
    edge_outer = morph(pm, 2, True) & ~pm & ~sand
    paint(edge_outer, P['path_shadow'])
    paint(pm, P['path'])
    inner = morph(pm, 2, False)
    worn = morph(pm, 7, False)
    paint(pm & ~inner, P['path_d'])
    paint(morph(pm, 4, False) & ~worn, P['path_s'])
    paint(worn, P['path_l'])
    ys, xs = np.nonzero(inner)
    for i in range(0, len(xs), 140):
        j = r.randrange(len(xs))
        px, py = int(xs[j]), int(ys[j])
        if 1 <= px < PW - 2 and 1 <= py < PH - 2:
            arr[py, px] = P['path_d']
            arr[py, px + 1] = P['path_d']
            arr[py + 1, px] = P['path_s']
            arr[py - 1, px + 1] = P['path_l']
    ey, ex = np.nonzero(pm & ~morph(pm, 1, False))
    for i in range(0, len(ex), 11):
        px, py = int(ex[i]), int(ey[i])
        if py > 1 and not pm[py - 1, px] and not sand[py - 1, px]:
            arr[py, px] = P['grass_d']
            if py + 1 < PH:
                arr[py + 1, px] = P['grass']
    img = Image.fromarray(arr, 'RGBA')
    d = ImageDraw.Draw(img)
    # town square: crisp stone tiles with a curb
    for y in range(H):
        for x in range(W):
            if t.t[y][x] != '#':
                continue
            tile = new(T, T)
            td = ImageDraw.Draw(tile)
            for sy in (0, 16):
                for sx in ((0, 16) if sy == 0 else (-8, 8, 24)):
                    rr = rng('stone', x, y, sx, sy)
                    c = shade(P['stone'], 0.95 + rr.random() * 0.1)
                    rect(td, sx, sy, 16, 16, c)
                    hline(td, sx, sy, 15, P['stone_l'])
                    vline(td, sx, sy, 15, P['stone_l'])
                    hline(td, sx, sy + 15, 16, P['stone_d'])
                    vline(td, sx + 15, sy, 16, P['stone_d'])
            img.alpha_composite(tile, (x * T, y * T))
            for (nx, ny, side) in [(x, y - 1, 'n'), (x, y + 1, 's'), (x - 1, y, 'w'), (x + 1, y, 'e')]:
                if not (0 <= nx < W and 0 <= ny < H) or t.t[ny][nx] not in '#':
                    if t.t[ny][nx] == '=' if 0 <= nx < W and 0 <= ny < H else False:
                        continue
                    if side == 'n':
                        rect(d, x * T, y * T, T, 3, P['curb'])
                    if side == 's':
                        rect(d, x * T, y * T + T - 3, T, 3, P['curb'])
                    if side == 'w':
                        rect(d, x * T, y * T, 3, T, P['curb'])
                    if side == 'e':
                        rect(d, x * T + T - 3, y * T, 3, T, P['curb'])
    arr = np.array(img)
    # water: bank, foam edge, deep edge, waves
    wm_tiles = tile_mask(t, '~+')
    wm = to_px(wm_tiles, 11)
    sea = to_px(tile_mask(t, '~+') & (np.arange(H)[:, None] >= 42), 0)
    wm = wm | sea
    paint(morph(wm, 3, True) & ~wm, P['bank'])
    paint(morph(wm, 1, True) & ~wm, shade(P['bank'], 0.85))
    paint(wm, P['water'])
    e1 = morph(wm, 2, False)
    paint(wm & ~e1, P['foam'])
    e2 = morph(wm, 5, False)
    paint(e1 & ~e2, P['water_l'])
    img = Image.fromarray(arr, 'RGBA')
    d = ImageDraw.Draw(img)
    for y in range(H):
        for x in range(W):
            if t.t[y][x] == '~':
                rr = rng('wave', x, y)
                for _ in range(2):
                    px, py = x * T + rr.randint(2, 22), y * T + rr.randint(4, 26)
                    if e2[min(py, PH - 1), min(px, PW - 1)] and e2[min(py, PH - 1), min(px + 8, PW - 1)]:
                        hline(d, px, py, 6, P['water_l'])
                        hline(d, px + 2, py + 1, 4, P['water_d'])
    # dock planks
    for y in range(H):
        for x in range(W):
            if t.t[y][x] == '+':
                rect(d, x * T, y * T, T, T, P['plank'])
                for k in range(0, T, 8):
                    vline(d, x * T + k, y * T, T, P['plank_d'])
                    vline(d, x * T + k + 1, y * T, T, P['plank_l'])
                    d.point((x * T + k + 4, y * T + 4), fill=P['plank_d'])
                    d.point((x * T + k + 4, y * T + 27), fill=P['plank_d'])
                if y + 1 < H and t.t[y + 1][x] != '+':
                    rect(d, x * T, y * T + T - 4, T, 4, P['plank_d'])
                    rect(d, x * T + 2, y * T + T, 4, 8, P['plank_d'])
                    rect(d, x * T + T - 6, y * T + T, 4, 8, P['plank_d'])
                if x - 1 >= 0 and t.t[y][x - 1] != '+':
                    rect(d, x * T, y * T, 3, T, P['plank_d'])
                if x + 1 < W and t.t[y][x + 1] != '+':
                    rect(d, x * T + T - 3, y * T, 3, T, P['plank_d'])
    # tall grass and flowers
    for y in range(H):
        for x in range(W):
            if t.t[y][x] == ',':
                img.alpha_composite(tall_grass_tile(), (x * T, y * T))
            elif t.t[y][x] == '*':
                img.alpha_composite(flower_tile((x + y) % 2, 0), (x * T, y * T))
    for dec in t.decals:
        kind, x, y = dec[0], dec[1], dec[2]
        if kind == 'mat':           # doormats
            rect(d, x * T + 6, y * T + 1, 20, 8, hexc('b84a3a'))
            rect(d, x * T + 7, y * T + 2, 18, 1, hexc('d86a50'))
            rect(d, x * T + 6, y * T + 8, 20, 1, hexc('8a3428'))
        elif kind == 'cross_v':     # crosswalk stripes across a street that runs left-right
            for k in range(0, T, 8):
                rect(d, x * T + 4, y * T + k + 1, T - 8, 4, hexc('fbf6e8'))
        elif kind == 'cross_h':     # crosswalk stripes across a street that runs up-down
            for k in range(0, T, 8):
                rect(d, x * T + k + 1, y * T + 4, 4, T - 8, hexc('fbf6e8'))
        elif kind == 'manhole':
            ellipse(d, x * T + 6, y * T + 8, 20, 16, hexc('8a8a92'))
            ellipse(d, x * T + 8, y * T + 10, 16, 12, hexc('a2a2aa'))
            for k in range(3):
                hline(d, x * T + 11, y * T + 13 + k * 3, 10, hexc('8a8a92'))
        elif kind == 'stones':      # stepping stones on grass
            for (sx, sy) in [(6, 5), (18, 12), (8, 21)]:
                ellipse(d, x * T + sx, y * T + sy, 10, 7, hexc('b8b4a8'))
                ellipse(d, x * T + sx + 1, y * T + sy, 8, 5, hexc('d4d0c4'))
    return img


def tall_grass_tile(front_only=False):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    if not front_only:
        rect(d, 0, 0, T, T, P['tall'])
    rows = [(1, 0), (16, 8)] if not front_only else [(16, 8)]
    for (ry, off) in rows:
        for cx in range(-8 + off, T + 8, 16):
            # one clump: three blades
            for (bx, bh) in [(-5, 11), (0, 14), (5, 11)]:
                x0 = cx + bx
                d.polygon([(x0 - 3, ry + 15), (x0, ry + 15 - bh), (x0 + 3, ry + 15)], fill=P['tall_l'])
                d.line([(x0, ry + 15 - bh), (x0 + 3, ry + 15)], fill=P['tall_d'])
                d.line([(x0 - 3, ry + 15), (x0, ry + 15 - bh)], fill=P['tall_d'])
            hline(d, cx - 8, ry + 15, 16, P['tall_d'])
    if front_only:
        # only the lower part covers a person's feet
        mask = new(T, T)
        rect(ImageDraw.Draw(mask), 0, 18, T, T - 18, (255, 255, 255, 255))
        out = new(T, T)
        out.paste(img, (0, 0), mask)
        return out
    return img


def flower_tile(variant, f, grass=None, grass_dark=None):
    img = new(T, T, P['grass'] if grass is None else grass)
    grass_dark = P['grass_d'] if grass_dark is None else grass_dark
    d = ImageDraw.Draw(img)
    petal = [hexc('f8f8f8'), hexc('f06070')][variant]
    for (cx, cy) in [(9, 9), (23, 22)]:
        o = 1 if f else 0
        pts = [(0, -3), (3, 0), (0, 3), (-3, 0)] if not f else [(2, -2), (2, 2), (-2, 2), (-2, -2)]
        for (px, py) in pts:
            ellipse(d, cx + px - 2, cy + py - 2, 4, 4, petal)
            d.point((cx + px, cy + py + 1), fill=shade(petal, 0.8))
        rect(d, cx - 1, cy - 1, 2, 2, hexc('f8c830'))
        d.point((cx - 4, cy + 6), fill=grass_dark)
        d.point((cx + 4 - o, cy + 6), fill=grass_dark)
    return img


# ================================================================== props

def obj_tree(variant, seed):
    img = new(64, 80)
    d = ImageDraw.Draw(img)
    r = rng('tree', seed)
    leaf = shade(P['leaf'], 0.95 + r.random() * 0.1)
    if variant == 'pine':
        # trunk
        rect(d, 28, 62, 8, 14, P['trunk'])
        rect(d, 32, 62, 4, 14, shade(P['trunk'], 0.75))
        layers = [(6, 52, 58, 16), (10, 40, 54, 14), (14, 26, 50, 14), (20, 12, 44, 14), (26, 2, 38, 12)]
        for (x0, y0, x1, hh) in layers:
            d.polygon([(x0, y0 + hh), (32, y0 - 6), (x1, y0 + hh)], fill=shade(leaf, 0.82))
            d.polygon([(x0 + 3, y0 + hh - 3), (32, y0 - 6), (x1 - 8, y0 + hh - 3)], fill=leaf)
            d.polygon([(x0 + 8, y0 + hh - 6), (30, y0 - 2), (34, y0 + hh - 8)], fill=P['leaf_l'])
            hline(d, x0 + 2, y0 + hh, x1 - x0 - 3, P['leaf_d'])
    else:
        rect(d, 26, 52, 12, 22, P['trunk'])
        rect(d, 33, 52, 5, 22, shade(P['trunk'], 0.75))
        rect(d, 23, 72, 18, 4, P['trunk'])
        rect(d, 27, 56, 2, 6, shade(P['trunk'], 1.2))
        blobs = [(6, 6, 52, 50), (1, 18, 26, 26), (37, 18, 26, 26), (14, 0, 36, 26), (10, 30, 44, 26)]
        for b in blobs:
            ellipse(d, b[0], b[1], b[2], b[3], P['leaf_d'])
        for b in blobs:
            ellipse(d, b[0] + 1, b[1], b[2] - 3, b[3] - 4, leaf)
        for b in [(12, 6, 22, 14), (6, 20, 14, 10), (30, 4, 14, 8)]:
            ellipse(d, b[0], b[1], b[2], b[3], P['leaf_l'])
        for _ in range(14):
            x0, y0 = r.randint(8, 52), r.randint(8, 48)
            d.arc([x0, y0, x0 + 6, y0 + 5], 20, 160, fill=P['leaf_d'])
    return outline(img, hexc('24442c'))


def obj_bush(seed):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    r = rng('bush', seed)
    ellipse(d, 1, 8, 30, 23, P['leaf_d'])
    ellipse(d, 2, 7, 27, 20, P['leaf'])
    ellipse(d, 6, 9, 10, 6, P['leaf_l'])
    ellipse(d, 17, 12, 7, 4, P['leaf_l'])
    if r.random() < 0.5:
        for _ in range(3):
            x0, y0 = r.randint(6, 24), r.randint(12, 24)
            rect(d, x0, y0, 2, 2, hexc('e85060'))
    return outline(img, hexc('24442c'))


def obj_fence(style, n, s, e, w):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    if style == 'white':
        c, cd = P['white'], hexc('c8c8c0')
    else:
        c, cd = hexc('b07a44'), hexc('7a5028')
    # rails
    if e or w:
        x0 = 0 if w else 14
        x1 = T if e else 18
        rect(d, x0, 12, x1 - x0, 3, c)
        rect(d, x0, 21, x1 - x0, 3, c)
        hline(d, x0, 14, x1 - x0, cd)
        hline(d, x0, 23, x1 - x0, cd)
        if style == 'white':
            for px in range(2, T, 8):
                if x0 <= px < x1:
                    d.polygon([(px, 28), (px, 9), (px + 2, 6), (px + 4, 9), (px + 4, 28)], fill=c)
                    vline(d, px + 3, 9, 19, cd)
    if n or s:
        y0 = 0 if n else 8
        y1 = T if s else 28
        rect(d, 13, y0, 6, y1 - y0, c)
        vline(d, 18, y0, y1 - y0, cd)
    # post
    rect(d, 12, 6, 8, 23, c)
    rect(d, 12, 6, 8, 2, shade(c, 1.15))
    vline(d, 19, 6, 23, cd)
    return outline(img, hexc('3a2a20'))


def obj_lamp():
    img = new(T, 64)
    d = ImageDraw.Draw(img)
    pole = hexc('3c4658')
    rect(d, 10, 56, 12, 6, pole)
    rect(d, 12, 53, 8, 4, pole)
    rect(d, 14, 14, 4, 40, pole)
    vline(d, 14, 14, 40, shade(pole, 1.4))
    d.polygon([(8, 8), (16, 2), (24, 8)], fill=pole)
    rect(d, 9, 8, 14, 10, hexc('fff2a0'))
    rect(d, 10, 9, 4, 8, hexc('fffce8'))
    rect(d, 9, 17, 14, 2, pole)
    vline(d, 16, 8, 10, pole)
    return outline(img)


def obj_sign():
    img = new(T, T)
    d = ImageDraw.Draw(img)
    wood, wd = hexc('c89058'), hexc('8a5a30')
    rect(d, 14, 18, 4, 12, wd)
    rect(d, 3, 5, 26, 15, wood)
    rect(d, 3, 5, 26, 2, shade(wood, 1.2))
    for yy in (10, 14):
        hline(d, 7, yy, 18, wd)
    rect(d, 3, 18, 26, 2, wd)
    return outline(img)


def obj_mailbox():
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 14, 18, 4, 12, hexc('6a4a30'))
    c = hexc('d84a40')
    rect(d, 7, 9, 18, 10, c)
    ellipse(d, 7, 5, 18, 9, c)
    rect(d, 7, 14, 18, 5, shade(c, 0.85))
    rect(d, 9, 8, 6, 2, shade(c, 1.3))
    rect(d, 24, 5, 2, 8, hexc('f8d040'))
    rect(d, 24, 5, 5, 3, hexc('f8d040'))
    return outline(img)


def obj_bench():
    img = new(64, T)
    d = ImageDraw.Draw(img)
    wood, wd, metal = hexc('c8884c'), hexc('8a5a30'), hexc('404858')
    for x0 in (6, 54):
        rect(d, x0, 8, 4, 22, metal)
    for yy in (7, 12):
        rect(d, 4, yy, 56, 4, wood)
        hline(d, 4, yy + 3, 56, wd)
    rect(d, 2, 19, 60, 5, wood)
    rect(d, 2, 19, 60, 1, shade(wood, 1.25))
    hline(d, 2, 23, 60, wd)
    return outline(img)


def obj_fountain():
    img = new(128, 112)
    d = ImageDraw.Draw(img)
    st, sd, sl = P['stone'], P['stone_d'], P['stone_l']
    ellipse(d, 2, 50, 124, 60, sd)
    ellipse(d, 2, 46, 124, 58, st)
    ellipse(d, 6, 48, 116, 50, sl)
    ellipse(d, 12, 54, 104, 42, P['water_d'])
    ellipse(d, 14, 54, 100, 38, P['water'])
    ellipse(d, 26, 60, 30, 8, P['water_l'])
    # pedestal and top bowl
    rect(d, 56, 26, 16, 50, sd)
    rect(d, 58, 26, 10, 50, st)
    ellipse(d, 36, 18, 56, 18, sd)
    ellipse(d, 36, 16, 56, 16, st)
    ellipse(d, 42, 18, 44, 10, P['water'])
    # water spout
    rect(d, 62, 4, 4, 16, P['water_l'])
    rect(d, 63, 2, 2, 4, P['foam'])
    for (x0, x1) in [(40, 64), (64, 88)]:
        d.arc([x0 - 2, 2, x1 + 2, 34], 180, 360, fill=P['foam'])
    for (x0, y0) in [(36, 28), (90, 28)]:
        vline(d, x0, y0, 30, P['water_l'])
    return outline(img)


def obj_board():
    img = new(64, 48)
    d = ImageDraw.Draw(img)
    wood, wd = hexc('a8703c'), hexc('6a4424')
    rect(d, 6, 20, 4, 26, wd)
    rect(d, 54, 20, 4, 26, wd)
    rect(d, 2, 6, 60, 30, wood)
    rect(d, 5, 9, 54, 24, hexc('c8a070'))
    d.polygon([(0, 7), (32, 0), (64, 7)], fill=hexc('8a4a3a'))
    for (x0, y0, c) in [(8, 12, hexc('f8f8f0')), (24, 11, hexc('f8e890')), (40, 13, hexc('f8f8f0')), (14, 22, hexc('a8d8f8'))]:
        rect(d, x0, y0, 13, 10, c)
        for k in range(3):
            hline(d, x0 + 2, y0 + 2 + k * 3, 9, hexc('888888'))
        d.point((x0 + 6, y0), fill=hexc('d84040'))
    return outline(img)


def obj_table(c):
    img = new(T, 56)
    d = ImageDraw.Draw(img)
    rect(d, 15, 12, 2, 32, hexc('606060'))
    ellipse(d, 4, 36, 24, 8, hexc('f0f0e8'))
    rect(d, 12, 44, 8, 10, hexc('808080'))
    d.pieslice([1, 0, 31, 24], 180, 360, fill=c)
    for k in range(4):
        d.pieslice([1, 0, 31, 24], 180 + k * 45, 180 + k * 45 + 22, fill=P['white'])
    hline(d, 1, 12, 30, shade(c, 0.7))
    return outline(img)


def obj_simple(kind, seed=0, c=None):
    img = new(T, T)
    d = ImageDraw.Draw(img)
    if kind == 'crate':
        w = hexc('c89458')
        rect(d, 3, 6, 26, 24, w)
        d.rectangle([3, 6, 28, 29], outline=hexc('8a5a30'))
        d.line([(4, 7), (27, 28)], fill=hexc('8a5a30'), width=2)
        hline(d, 4, 7, 24, shade(w, 1.2))
    elif kind == 'barrel':
        w = hexc('b07040')
        ellipse(d, 5, 4, 22, 26, w)
        rect(d, 5, 10, 22, 2, hexc('606070'))
        rect(d, 5, 22, 22, 2, hexc('606070'))
        rect(d, 9, 6, 3, 20, shade(w, 1.25))
    elif kind == 'bin':
        g = hexc('5a8a6a')
        rect(d, 8, 9, 16, 20, g)
        rect(d, 6, 6, 20, 4, shade(g, 0.8))
        for xx in (12, 16, 20):
            vline(d, xx, 12, 14, shade(g, 0.8))
    elif kind == 'rock':
        g = hexc('9a9ca4')
        ellipse(d, 3, 10, 26, 20, shade(g, 0.8))
        ellipse(d, 3, 8, 24, 18, g)
        ellipse(d, 8, 10, 9, 5, shade(g, 1.3))
    elif kind == 'barricade':
        rect(d, 4, 10, 4, 20, hexc('6a4a30'))
        rect(d, 24, 10, 4, 20, hexc('6a4a30'))
        rect(d, 0, 10, 32, 9, P['white'])
        for xx in range(-8, 32, 10):
            d.polygon([(xx, 19), (xx + 5, 10), (xx + 10, 10), (xx + 5, 19)], fill=hexc('d84040'))
        rect(d, 0, 10, 32, 1, shade(P['white'], 0.9))
    elif kind == 'hydrant':
        r_ = hexc('d84040')
        rect(d, 11, 12, 10, 16, r_)
        rect(d, 9, 10, 14, 4, shade(r_, 0.8))
        ellipse(d, 11, 6, 10, 8, r_)
        rect(d, 7, 16, 4, 4, shade(r_, 0.8))
        rect(d, 21, 16, 4, 4, shade(r_, 0.8))
        rect(d, 13, 13, 2, 12, shade(r_, 1.3))
        rect(d, 9, 27, 14, 3, shade(r_, 0.6))
    elif kind == 'flowerpot':
        pot = hexc('c8703c')
        rect(d, 9, 18, 14, 11, pot)
        rect(d, 7, 16, 18, 4, shade(pot, 1.15))
        for (fx, fy, fc) in [(9, 9, 'f06070'), (16, 6, 'f8d040'), (20, 11, 'f8f8f8'), (13, 12, 'b070e0')]:
            ellipse(d, fx, fy, 6, 6, hexc(fc))
            d.point((fx + 3, fy + 3), fill=hexc('fff0a0'))
        for lx in (11, 17, 21):
            vline(d, lx, 12, 5, hexc('3e8a3a'))
    elif kind == 'stump':
        w_ = hexc('a8703f')
        ellipse(d, 6, 18, 20, 11, shade(w_, 0.7))
        rect(d, 6, 14, 20, 10, w_)
        ellipse(d, 6, 9, 20, 10, hexc('d8b078'))
        ellipse(d, 11, 11, 10, 5, hexc('c09060'))
        d.point((16, 13), fill=hexc('8a5a30'))
    elif kind == 'bike':
        fr = hexc('3c78d8')
        for wx in (5, 19):
            d.ellipse([wx, 16, wx + 10, 26], outline=hexc('303038'), width=2)
        d.line([(10, 21), (16, 14), (24, 21)], fill=fr, width=2)
        d.line([(16, 14), (14, 21)], fill=fr, width=2)
        d.line([(16, 14), (22, 12)], fill=fr, width=2)
        rect(d, 12, 11, 5, 2, hexc('303038'))
        rect(d, 21, 10, 4, 2, hexc('303038'))
    elif kind == 'sandcastle':
        s = hexc('e0c47c')
        rect(d, 6, 16, 20, 14, s)
        for xx in (6, 12, 18, 23):
            rect(d, xx, 12, 3, 4, s)
        rect(d, 13, 8, 6, 10, shade(s, 1.1))
        rect(d, 14, 22, 4, 8, shade(s, 0.7))
        vline(d, 16, 2, 7, hexc('606060'))
        rect(d, 17, 2, 5, 3, hexc('e04040'))
    if kind == 'sandcastle':
        return outline(img, hexc('6a5030'))
    if kind == 'bike':
        return img
    return outline(img)


def obj_planter():
    img = new(64, T)
    d = ImageDraw.Draw(img)
    wood = hexc('a06a40')
    rect(d, 2, 14, 60, 16, wood)
    rect(d, 2, 14, 60, 2, shade(wood, 1.25))
    rect(d, 4, 10, 56, 5, P['leaf'])
    r = rng('planter')
    for x0 in range(6, 58, 6):
        c = [hexc('f06070'), hexc('f8d040'), hexc('f8f8f8'), hexc('c070e0')][r.randrange(4)]
        ellipse(d, x0, 6 + r.randint(0, 3), 5, 5, c)
    return outline(img)


def obj_umbrella(c):
    img = new(T, 56)
    d = ImageDraw.Draw(img)
    vline(d, 16, 10, 44, hexc('e8e8e8'))
    vline(d, 15, 10, 44, hexc('b0b0b0'))
    d.pieslice([0, 0, 31, 26], 180, 360, fill=c)
    for k in range(0, 4, 2):
        d.pieslice([0, 0, 31, 26], 180 + k * 45, 180 + k * 45 + 45, fill=P['white'])
    hline(d, 0, 13, 32, shade(c, 0.7))
    ellipse(d, 6, 48, 20, 6, (0, 0, 0, 50))
    return outline(img)


def obj_rowboat():
    img = new(64, T)
    d = ImageDraw.Draw(img)
    hull = hexc('b06838')
    ellipse(d, 2, 6, 60, 22, shade(hull, 0.75))
    ellipse(d, 2, 4, 60, 20, hull)
    ellipse(d, 8, 7, 48, 13, hexc('dca870'))
    rect(d, 24, 7, 4, 13, shade(hull, 0.9))
    rect(d, 38, 7, 4, 13, shade(hull, 0.9))
    return outline(img)


# ================================================================== buildings

_LIGHTS = []   # lights of the building being drawn: ('window', x, y, w, h) / ('porch', x, y) in its own pixels


def shade_rect(img, x, y, w, h, rgba):
    """Blends a see-through colour over part of an image (ImageDraw would overwrite instead)."""
    if w <= 0 or h <= 0:
        return
    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rectangle([x, y, x + w - 1, y + h - 1], fill=rgba)
    img.alpha_composite(layer)


def draw_wall(d, x, y, w, h, b):
    c = b['wall_c']
    style = b['wall']
    rect(d, x, y, w, h, c)
    if style == 'siding':
        for yy in range(y + 5, y + h, 6):
            hline(d, x, yy, w, shade(c, 0.86))
            hline(d, x, yy + 1, w, shade(c, 1.06))
    elif style == 'brick':
        for i, yy in enumerate(range(y, y + h, 6)):
            hline(d, x, yy, w, shade(c, 1.15))
            off = 0 if i % 2 == 0 else 6
            for xx in range(x + off, x + w, 12):
                vline(d, xx, yy, 6, shade(c, 1.15))
            hline(d, x, yy + 5, w, shade(c, 0.85))
    elif style == 'stone':
        for i, yy in enumerate(range(y, y + h, 10)):
            hline(d, x, yy, w, shade(c, 0.8))
            off = 0 if i % 2 == 0 else 10
            for xx in range(x + off, x + w, 20):
                vline(d, xx, yy, 10, shade(c, 0.8))
                vline(d, xx + 1, yy + 1, 8, shade(c, 1.08))
    elif style == 'panel':
        for xx in range(x + 16, x + w, 16):
            vline(d, xx, y, h, shade(c, 0.9))
    if b.get('stripe'):
        rect(d, x, y + 4, w, 4, b['stripe'])
        hline(d, x, y + 4, w, shade(b['stripe'], 1.2))
    # light from the top-left
    rect(d, x, y, 2, h, shade(c, 1.08))
    rect(d, x + w - 3, y, 3, h, shade(c, 0.82))


def draw_window(d, cx, y, b, ww=22, wh=20, force_w=None):
    style = b.get('window_style', 'normal')
    trim = hexc('fbfbf6') if b['wall'] != 'plain' else shade(b['wall_c'], 0.7)
    glass, glass_l = hexc('9ccff0'), hexc('dff3ff')
    if style == 'wide':
        ww, wh = 28, 22
    if style == 'shop':
        ww, wh = 56, 24
    if style == 'comics':
        ww, wh = 26, 24
    if force_w:
        ww = force_w
    x = cx - ww // 2
    # a stone lintel over windows in brick and stone walls, a painted header on the rest
    if style not in ('arch', 'shop') and not b.get('awning'):
        if b['wall'] in ('brick', 'stone'):
            rect(d, x - 3, y - 4, ww + 6, 4, P['stone_l'])
            hline(d, x - 3, y - 1, ww + 6, P['stone'])
        else:
            rect(d, x - 2, y - 3, ww + 4, 3, shade(trim, 0.92))
    if style == 'arch':
        d.pieslice([x, y - 6, x + ww - 1, y + 10], 180, 360, fill=trim)
        d.pieslice([x + 2, y - 4, x + ww - 3, y + 10], 180, 360, fill=glass)
    rect(d, x, y, ww, wh, trim)
    rect(d, x + 2, y + 2, ww - 4, wh - 4, glass)
    _LIGHTS.append(('window', x + 2, y + 2, ww - 4, wh - 4))
    if b.get('curtains') and style in ('normal', 'arch'):
        cc = b['curtains']
        d.polygon([(x + 2, y + 2), (x + 8, y + 2), (x + 4, y + wh - 3), (x + 2, y + wh - 3)], fill=cc)
        d.polygon([(x + ww - 3, y + 2), (x + ww - 9, y + 2), (x + ww - 5, y + wh - 3), (x + ww - 3, y + wh - 3)], fill=cc)
        hline(d, x + 2, y + 2, ww - 4, shade(cc, 0.75))
    if style == 'shop':
        for k in range(3):
            rect(d, x + 4, y + 7 + k * 6, ww - 8, 1, shade(trim, 0.8))
        r = rng('shop', cx)
        for k in range(3):
            for xx in range(x + 5, x + ww - 6, 6):
                rect(d, xx, y + 3 + k * 6, 4, 4, [hexc('f06060'), hexc('60b0f0'), hexc('f8d040'), hexc('70c070')][r.randrange(4)])
    elif style == 'comics':
        for k, c in enumerate([hexc('e04040'), hexc('4070e0'), hexc('f0c030')]):
            rect(d, x + 3 + k * 7, y + 4 + (k % 2) * 2, 6, 9, c)
            rect(d, x + 4 + k * 7, y + 6 + (k % 2) * 2, 4, 2, P['white'])
    else:
        vline(d, cx, y + 2, wh - 4, trim)
        hline(d, x + 2, y + wh // 2, ww - 4, trim)
    d.line([(x + 4, y + wh - 5), (x + 9, y + 4)], fill=glass_l, width=2)
    rect(d, x - 2, y + wh, ww + 4, 3, shade(trim, 0.85))
    if b.get('shutters'):
        rect(d, x - 6, y, 5, wh, b['shutters'])
        rect(d, x + ww + 1, y, 5, wh, b['shutters'])
        for yy in range(y + 2, y + wh - 1, 3):
            hline(d, x - 5, yy, 3, shade(b['shutters'], 0.8))
            hline(d, x + ww + 2, yy, 3, shade(b['shutters'], 0.8))
    if b.get('flowerbox'):
        rect(d, x - 1, y + wh + 2, ww + 2, 5, hexc('9a6038'))
        for xx in range(x, x + ww, 4):
            ellipse(d, xx, y + wh - 1, 4, 4, [hexc('f06070'), hexc('f8f8f8'), hexc('f8d040')][(xx // 4) % 3])


def draw_door(d, cx, bottom, b, wide=False):
    style = b.get('door_style', 'wood')
    ww = 40 if wide else 20
    hh = 30
    x, y = cx - ww // 2, bottom - hh
    frame = shade(b['wall_c'], 0.62)
    rect(d, x - 2, y - 2, ww + 4, hh + 2, frame)
    if style == 'glass':
        rect(d, x, y, ww, hh, hexc('5a6a7a'))
        rect(d, x + 2, y + 2, ww // 2 - 3, hh - 2, hexc('9ccff0'))
        rect(d, x + ww // 2 + 1, y + 2, ww // 2 - 3, hh - 2, hexc('9ccff0'))
        d.line([(x + 4, y + hh - 4), (x + 8, y + 6)], fill=hexc('dff3ff'), width=2)
        d.line([(x + ww // 2 + 4, y + hh - 4), (x + ww // 2 + 8, y + 6)], fill=hexc('dff3ff'), width=2)
    else:
        c = b.get('door_c', hexc('a0603a'))
        rect(d, x, y, ww, hh, c)
        if wide:
            vline(d, cx, y, hh, shade(c, 0.6))
        for px in ([x + 3, cx + 3] if wide else [x + 3]):
            d.rectangle([px, y + 4, px + ww // (2 if wide else 1) - 7, y + 12], outline=shade(c, 0.75))
            d.rectangle([px, y + 15, px + ww // (2 if wide else 1) - 7, y + hh - 4], outline=shade(c, 0.75))
        rect(d, x + ww - 6, y + 16, 2, 3, hexc('f8d040'))
        if wide:
            rect(d, cx - 5, y + 16, 2, 3, hexc('f8d040'))
        rect(d, x, y, ww, 1, shade(c, 1.25))
    rect(d, x - 4, bottom, ww + 8, 3, P['stone'])
    hline(d, x - 4, bottom, ww + 8, P['stone_l'])


def draw_sign_board(img, cx, y, text, c):
    d = ImageDraw.Draw(img)
    tw = text_width(text)
    x = cx - (tw + 10) // 2
    rect(d, x, y, tw + 10, 13, shade(c, 0.6))
    rect(d, x + 1, y + 1, tw + 8, 11, c)
    hline(d, x + 1, y + 1, tw + 8, shade(c, 1.25))
    draw_text(img, x + 5, y + 3, text, P['white'])


def draw_roof(img, b, x, y, w, h):
    d = ImageDraw.Draw(img)
    c = b['roof_c']
    if b['roof'] == 'flat':
        rect(d, x, y, w, h, shade(c, 0.8))
        rect(d, x + 4, y + 3, w - 8, h - 10, c)
        for yy in range(y + 10, y + h - 8, 10):
            hline(d, x + 6, yy, w - 12, shade(c, 0.93))
        rect(d, x, y + h - 7, w, 7, shade(c, 0.65))
        hline(d, x, y + h - 7, w, shade(c, 1.15))
        hline(d, x + 4, y + 3, w - 8, shade(c, 1.15))
        return
    rect(d, x, y, w, h, c)
    row = 7
    for i, yy in enumerate(range(y + 4, y + h - 5, row)):
        hline(d, x, yy, w, shade(c, 1.1))
        hline(d, x, yy + row - 1, w, shade(c, 0.78))
        off = 0 if i % 2 == 0 else 5
        for xx in range(x + off, x + w, 10):
            vline(d, xx, yy + 2, row - 2, shade(c, 0.82))
    rect(d, x, y, w, 4, shade(c, 1.2))
    hline(d, x, y + 4, w, shade(c, 0.7))
    rect(d, x, y, w, 3, shade(c, 0.6))
    for xx in range(x + 3, x + w - 4, 8):
        rect(d, xx, y + 1, 5, 1, shade(c, 0.85))
    rect(d, x, y + h - 6, w, 6, shade(c, 0.62))
    hline(d, x, y + h - 6, w, shade(c, 0.9))
    rect(d, x, y, 2, h, shade(c, 0.8))
    rect(d, x + w - 2, y, 2, h, shade(c, 0.7))


def draw_pot(d, x, bottom):
    """A clay pot with a little shrub, set beside a front door."""
    rect(d, x + 1, bottom - 8, 8, 8, hexc('c0643c'))
    rect(d, x, bottom - 10, 10, 3, hexc('d87a4a'))
    vline(d, x + 7, bottom - 7, 6, hexc('9a4a2c'))
    ellipse(d, x - 1, bottom - 17, 12, 10, P['leaf_d'])
    ellipse(d, x, bottom - 17, 10, 7, P['leaf'])
    rect(d, x + 3, bottom - 15, 2, 2, P['leaf_l'])


def draw_dormer(d, cx, y, b):
    """A small window poking out of a sloped roof (y = tip of its little roof)."""
    rc, wc = b['roof_c'], b['wall_c']
    trim = hexc('fbfbf6')
    rect(d, cx - 11, y + 8, 22, 17, wc)
    rect(d, cx + 7, y + 8, 4, 17, shade(wc, 0.82))
    rect(d, cx - 8, y + 11, 16, 12, trim)
    rect(d, cx - 6, y + 13, 12, 8, hexc('9ccff0'))
    vline(d, cx, y + 13, 8, trim)
    d.line([(cx - 4, y + 19), (cx - 2, y + 14)], fill=hexc('dff3ff'), width=1)
    _LIGHTS.append(('window', cx - 6, y + 13, 12, 8))
    d.polygon([(cx - 15, y + 11), (cx, y), (cx + 15, y + 11)], fill=shade(rc, 0.95))
    d.polygon([(cx, y), (cx + 15, y + 11), (cx + 4, y + 11)], fill=shade(rc, 0.78))
    d.line([(cx - 15, y + 11), (cx, y)], fill=shade(rc, 0.55), width=2)
    d.line([(cx, y), (cx + 15, y + 11)], fill=shade(rc, 0.55), width=2)
    rect(d, cx - 11, y + 25, 22, 2, shade(rc, 0.55))


def draw_vent(d, x, y):
    """A small vent pipe on a roof."""
    rect(d, x, y, 6, 11, hexc('8a929c'))
    vline(d, x + 4, y, 11, hexc('6a727c'))
    rect(d, x - 2, y - 3, 10, 4, hexc('5a626c'))
    rect(d, x - 2, y + 10, 10, 2, hexc('5a626c'))


def draw_ac(d, x, y):
    """An air-conditioning box on a flat roof."""
    rect(d, x, y, 24, 15, hexc('c8ccd0'))
    rect(d, x, y, 24, 2, hexc('e4e8ec'))
    rect(d, x, y + 13, 24, 2, hexc('8a9098'))
    ellipse(d, x + 3, y + 3, 10, 10, hexc('707880'))
    ellipse(d, x + 5, y + 5, 6, 6, hexc('a0a8b0'))
    for yy in range(y + 4, y + 12, 2):
        hline(d, x + 15, yy, 6, hexc('8a9098'))


def draw_building(b):
    _LIGHTS.clear()
    w, h = b['w'] * T, b['h'] * T
    over = b.get('over', 0)
    img = new(w, h + over)
    d = ImageDraw.Draw(img)
    top = over
    wall_h = 2 * T
    wall_y = top + h - wall_h
    roof_y, roof_h = top + 2, h - wall_h + 2
    draw_wall(d, 5, wall_y, w - 10, wall_h - 2, b)
    rect(d, 5, top + h - 6, w - 10, 6, shade(b['wall_c'], 0.66))
    hline(d, 5, top + h - 6, w - 10, shade(b['wall_c'], 0.8))
    for i, xx in enumerate(range(12, w - 8, 14)):
        vline(d, xx + (i % 2) * 3, top + h - 5, 5, shade(b['wall_c'], 0.52))
    if b.get('columns'):
        for col in [c for c in range(b['w'] + 1) if c not in (0, b['w'])]:
            if col in [dc for dc in b['doors']] or col in [dc + 1 for dc in b['doors']]:
                px = col * T - 4
                rect(d, px, wall_y + 2, 8, wall_h - 8, P['white'])
                rect(d, px - 2, wall_y + 2, 12, 3, P['stone_l'])
                rect(d, px - 2, top + h - 9, 12, 3, P['stone_l'])
                vline(d, px + 6, wall_y + 5, wall_h - 14, hexc('c8c8c0'))
    if b.get('awning'):
        c1, c2 = b['awning']
        ay = wall_y + 2
        for i, xx in enumerate(range(5, w - 5, 8)):
            rect(d, xx, ay, 8, 10, c1 if i % 2 == 0 else c2)
            d.pieslice([xx, ay + 6, xx + 7, ay + 13], 0, 180, fill=c1 if i % 2 == 0 else c2)
        hline(d, 5, ay, w - 10, shade(c1, 0.8))
    for col in b.get('windows', []):
        fw = None
        if isinstance(col, (list, tuple)):
            col, fw = col
        draw_window(d, int(col * T + T // 2), wall_y + (18 if b.get('awning') else 14), b, force_w=fw)
    doors = b['doors']
    if len(doors) == 2:
        draw_door(d, (doors[0] + 1) * T, top + h - 4, b, wide=True)
        lamp_x = (doors[0] + 1) * T + 26
    else:
        draw_door(d, doors[0] * T + T // 2, top + h - 4, b)
        lamp_x = doors[0] * T + T // 2 + (22 if b.get('columns') else 15)
        if b.get('pots'):
            draw_pot(d, doors[0] * T + T // 2 - 25, top + h - 5)
            draw_pot(d, doors[0] * T + T // 2 + 15, top + h - 5)
    # a little porch light by the door (it glows at night)
    ly = top + h - 30
    rect(d, lamp_x, ly, 5, 7, hexc('3c4658'))
    rect(d, lamp_x + 1, ly + 1, 3, 4, hexc('fff2a0'))
    _LIGHTS.append(('porch', lamp_x + 2, ly + 3))
    # drainpipe on homes
    if b['roof'] == 'gable' and not b.get('columns'):
        vline(d, w - 9, wall_y, wall_h - 6, shade(b['wall_c'], 0.7))
        vline(d, w - 8, wall_y, wall_h - 6, shade(b['wall_c'], 0.85))
        rect(d, w - 11, top + h - 8, 5, 2, shade(b['wall_c'], 0.6))
    # soft shading: the base of the wall is a little darker
    shade_rect(img, 5, top + h - 14, w - 10, 8, (20, 20, 40, 40))
    draw_roof(img, b, 2, roof_y, w - 4, roof_h)
    # the roof throws a shadow onto the wall, and is lit from above
    shade_rect(img, 5, roof_y + roof_h, w - 10, 5, (20, 16, 30, 70))
    shade_rect(img, 2, roof_y + roof_h // 2, w - 4, roof_h // 2 - 6, (10, 10, 30, 22))
    shade_rect(img, 2, roof_y + 4, w - 4, 3, (255, 255, 255, 40))
    r = rng('roof', b['roof_c'], w)
    for _ in range(w // 6):
        px, py = r.randrange(4, w - 6), r.randrange(roof_y + 6, roof_y + roof_h - 8)
        rect(d, px, py, 2, 1, shade(b['roof_c'], 0.85 if r.random() < 0.5 else 1.12))
    # gable on the front of a house roof
    if b.get('gable'):
        gc = doors[0] * T + T // 2
        gw = 60
        base = roof_y + roof_h - 6
        d.polygon([(gc - gw // 2, base), (gc, roof_y + 10), (gc + gw // 2, base)], fill=b['wall_c'])
        d.line([(gc - gw // 2, base), (gc, roof_y + 10)], fill=shade(b['roof_c'], 0.6), width=3)
        d.line([(gc, roof_y + 10), (gc + gw // 2, base)], fill=shade(b['roof_c'], 0.6), width=3)
        ellipse(d, gc - 6, base - 18, 12, 12, shade(b['wall_c'], 0.7))
        ellipse(d, gc - 4, base - 16, 8, 8, hexc('9ccff0'))
    for col in b.get('dormers', []):
        draw_dormer(d, int(col * T + T // 2), roof_y + roof_h - 44, b)
    if b.get('vent') is not None:
        draw_vent(d, int(b['vent'] * T), roof_y + 14)
    for ax in b.get('ac', []):
        draw_ac(d, ax, roof_y + (34 if b.get('solar') else 14))
    if b.get('chimney'):
        cx = w - T - 6
        rect(d, cx, top - 12, 14, 26, hexc('b05a44'))
        rect(d, cx - 2, top - 14, 18, 4, hexc('7a3a2c'))
        for yy in range(top - 8, top + 14, 5):
            hline(d, cx, yy, 14, hexc('8a4434'))
    if b.get('solar'):
        for k in range(3):
            px = 14 + k * 30
            rect(d, px, roof_y + 10, 26, 18, hexc('2a3c78'))
            for gx in range(px + 6, px + 26, 7):
                vline(d, gx, roof_y + 10, 18, hexc('5a74b8'))
            hline(d, px, roof_y + 19, 26, hexc('5a74b8'))
    if b.get('dish'):
        dx = w - 48
        rect(d, dx + 12, top - 2, 4, 14, hexc('707880'))
        d.pieslice([dx, top - 20, dx + 28, top + 4], 160, 340, fill=hexc('e0e4e8'))
        d.line([(dx + 14, top - 8), (dx + 22, top - 18)], fill=hexc('707880'), width=2)
        rect(d, dx + 21, top - 20, 3, 3, hexc('d84040'))
    if b.get('emblem'):
        ex, ey = w // 2, roof_y + roof_h // 2 - 4
        ellipse(d, ex - 15, ey - 15, 30, 30, hexc('1e6a64'))
        ellipse(d, ex - 13, ey - 13, 26, 26, P['white'])
        stones = [hexc('e6c229'), hexc('e8862a'), hexc('8e4fc9'), hexc('3c78d8'), hexc('d23c3c'), hexc('3fae5a')]
        import math
        for k, c in enumerate(stones):
            a = math.radians(-90 + k * 60)
            sx, sy = ex + int(8 * math.cos(a)), ey + int(8 * math.sin(a))
            ellipse(d, sx - 3, sy - 3, 6, 6, c)
        ellipse(d, ex - 3, ey - 3, 6, 6, hexc('f0c030'))
    if b.get('burst'):
        import math
        bx, by = w // 2, roof_y + roof_h // 2 - 2
        pts = []
        for k in range(16):
            rr = 18 if k % 2 == 0 else 10
            a = math.radians(k * 22.5)
            pts.append((bx + rr * math.cos(a) * 1.5, by + rr * math.sin(a)))
        d.polygon(pts, fill=hexc('f8e040'), outline=hexc('d83838'))
        draw_text(img, bx - 8, by - 3, 'POW', hexc('d83838'))
    if b.get('clock'):
        cx, cy = w // 2, roof_y + 16
        ellipse(d, cx - 11, cy - 11, 22, 22, shade(b['roof_c'], 0.55))
        ellipse(d, cx - 9, cy - 9, 18, 18, P['white'])
        vline(d, cx, cy - 6, 6, INK)
        hline(d, cx, cy, 5, INK)
    if b.get('flag'):
        fx = w - 22
        vline(d, fx, top - 26, 40, hexc('9098a0'))
        rect(d, fx + 1, top - 26, 14, 9, hexc('3c78d8'))
        rect(d, fx + 1, top - 22, 14, 2, P['white'])
    if b.get('tower'):
        tx = w // 2
        top = top + 10      # the tower sits a little lower so its dome stays inside the building's picture
        # the tower reaches up to the dome's base (top - 14), so no roof shows between them
        rect(d, tx - 22, top - 14, 44, roof_h + 4, shade(b['wall_c'], 0.92))
        rect(d, tx + 14, top - 14, 8, roof_h + 4, shade(b['wall_c'], 0.78))
        d.pieslice([tx - 24, top - 34, tx + 24, top + 6], 180, 360, fill=b['roof_c'])
        d.pieslice([tx - 20, top - 32, tx + 4, top + 2], 200, 260, fill=shade(b['roof_c'], 1.25))
        rect(d, tx - 1, top - 40, 2, 8, hexc('f0c030'))
        ellipse(d, tx - 11, top + 2, 22, 22, shade(b['wall_c'], 0.6))
        ellipse(d, tx - 9, top + 4, 18, 18, P['white'])
        vline(d, tx, top + 7, 6, INK)
        hline(d, tx, top + 13, 5, INK)
    if b.get('sign'):
        draw_sign_board(img, w // 2 if len(doors) == 2 or b.get('tower') else doors[0] * T + T // 2,
                        wall_y + (1 if not b.get('awning') else 13) - (0 if not b.get('awning') else 12),
                        b['sign'], b['sign_c'])
    img = outline(img, INK)
    return img


# ================================================================== compose

def fence_dirs(t, x, y):
    def f(xx, yy):
        return 0 <= xx < W and 0 <= yy < H and t.occ[yy][xx] == 'fence'
    return f(x, y - 1), f(x, y + 1), f(x + 1, y), f(x - 1, y)


def render_obj(t, o):
    k = o['kind']
    seed = (o['x'], o['y'])
    if k == 'building':
        if o['spec'].get('gemini'):
            return FITTED[o['spec']['gemini']].img
        return draw_building(o['spec'])
    if k == 'tree':
        return obj_tree(o.get('variant', 'round'), seed)
    if k == 'bush':
        return obj_bush(seed)
    if k == 'fence':
        return obj_fence(o.get('style', 'wood'), *fence_dirs(t, o['x'], o['y']))
    if k == 'lamp':
        return obj_lamp()
    if k == 'sign':
        return obj_sign()
    if k == 'mailbox':
        return obj_mailbox()
    if k == 'bench':
        return obj_bench()
    if k == 'fountain':
        return obj_fountain()
    if k == 'board':
        return obj_board()
    if k == 'table':
        return obj_table(o.get('over_c', hexc('e05050')))
    if k == 'planter':
        return obj_planter()
    if k == 'umbrella':
        return obj_umbrella(o.get('over_c', hexc('f06060')))
    if k == 'rowboat':
        return obj_rowboat()
    return obj_simple(k, seed)


LIGHT_WARM = (255, 206, 120)


def compose(t):
    ground = draw_ground(t)
    above = new(PW, PH)
    t.lights = []   # ('window', x, y, w, h) / ('porch', x, y) / ('lamp', x, y, base_y) in map pixels
    t.smoke = []    # chimney tops [x, y]
    shadows = new(PW, PH)
    gd = ImageDraw.Draw(shadows)
    # soft shadows under trees and buildings
    for o in t.objs:
        x, y = o['x'] * T, o['y'] * T
        if o['kind'] == 'tree':
            gd.ellipse([x + 4, y + 40, x + 62, y + 66], fill=(20, 60, 30, 70))
        elif o['kind'] == 'building' and o['spec'].get('gemini'):
            f = FITTED[o['spec']['gemini']]
            shadows.alpha_composite(f.shadow, (x + (o['w'] * T - f.img.width) // 2, y + o['h'] * T - f.img.height))
        elif o['kind'] == 'building':
            gd.rectangle([x + 6, y + o['h'] * T, x + o['w'] * T - 2, y + o['h'] * T + 5], fill=(20, 50, 30, 60))
    ground.alpha_composite(shadows)
    t.objmask = new(PW, PH)   # every object's pixels: the swaying flowers must never be drawn over these
    for o in sorted(t.objs, key=lambda o: (o['y'] + o['h'], o['x'])):
        img = render_obj(t, o)
        fx, fy = o['x'] * T, o['y'] * T
        fw, fh = o['w'] * T, o['h'] * T
        ix = fx + (fw - img.width) // 2
        iy = fy + fh - img.height
        if o['kind'] == 'building' and o['spec'].get('gemini'):
            f = FITTED[o['spec']['gemini']]
            t.lights.append(('glass', f.glass, ix, iy, o['spec']['gemini']))
            for lx, ly in f.lamps:
                t.lights.append(('porch', ix + int(lx), iy + int(ly)))
            if f.smoke:
                t.smoke.append([ix + int(f.smoke[0]), iy + int(f.smoke[1])])
        elif o['kind'] == 'building':
            for L in _LIGHTS:
                t.lights.append((L[0], ix + L[1], iy + L[2]) + tuple(L[3:]))
            if o['spec'].get('chimney'):
                t.smoke.append([ix + o['w'] * T - T - 6 + 7, iy + o['spec'].get('over', 0) - 16])
        elif o['kind'] == 'lamp':
            t.lights.append(('lamp', ix + 16, iy + 13, fy + fh - 4))
        if iy >= 0:
            t.objmask.alpha_composite(img, (ix, iy))
        else:
            t.objmask.alpha_composite(img.crop((0, -iy, img.width, img.height)), (ix, 0))
        ground.alpha_composite(img, (ix, max(0, iy))) if iy >= 0 else ground.alpha_composite(img.crop((0, -iy, img.width, img.height)), (ix, 0))
        over = fy - iy
        if over > 0:
            part = img.crop((0, 0, img.width, over))
            if iy < 0:
                part = part.crop((0, -iy, part.width, part.height))
            above.alpha_composite(part, (ix, max(0, iy)))
    return ground, above


def pool(halo, cx, cy, rx, ry, col, peak):
    """A pool of lamplight that fades out smoothly (brightest in the middle, nothing at the edge), instead of a
    flat disc. Drawn into the halo layer."""
    x0, y0 = int(cx - rx), int(cy - ry)
    w, h = int(rx * 2) + 1, int(ry * 2) + 1
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt(((xx - rx) / rx) ** 2 + ((yy - ry) / ry) ** 2)
    a = np.clip(1 - d, 0, 1) ** 1.8 * peak
    spot = Image.new('RGBA', (w, h), col + (0,))
    spot.putalpha(Image.fromarray(a.astype('uint8')))
    halo.alpha_composite(spot, (x0, y0)) if x0 >= 0 and y0 >= 0 else halo.paste(spot, (x0, y0), spot)


def draw_lights(t):
    """Night light map: warm glass in every window, porch lights and pools of light under street lamps.
    The game adds this on top of the darkened town (additive), stronger as night falls."""
    glow = Image.new('RGBA', (PW, PH), (0, 0, 0, 0))
    halo = Image.new('RGBA', (PW, PH), (0, 0, 0, 0))
    g, hd = ImageDraw.Draw(glow), ImageDraw.Draw(halo)
    hd_img = halo
    r = rng('lights')
    for L in t.lights:
        if L[0] == 'window':
            _, x, y, w, h = L
            if r.random() < 0.18:     # a few rooms stay dark
                continue
            g.rectangle([x, y, x + w - 1, y + h - 1], fill=LIGHT_WARM + (230,))
            hd.rectangle([x - 4, y - 4, x + w + 3, y + h + 10], fill=LIGHT_WARM + (90,))
        elif L[0] == 'glass':
            # every pane of a Gemini building's glass, one window at a time (a few rooms stay dark)
            from scipy import ndimage
            _, mask, x, y, bid = L
            lab, n = ndimage.label(mask)
            rw = rng('glass', bid)
            keep = np.zeros_like(mask)
            for i in range(1, n + 1):
                if rw.random() >= 0.18:
                    keep |= lab == i
            if keep.any():
                lit = Image.new('RGBA', (mask.shape[1], mask.shape[0]), LIGHT_WARM + (0,))
                lit.putalpha(Image.fromarray((keep * 190).astype('uint8')))
                glow.alpha_composite(lit, (x, y))
                soft = Image.fromarray((ndimage.binary_dilation(keep, iterations=3) * 60).astype('uint8'))
                hl = Image.new('RGBA', lit.size, LIGHT_WARM + (0,))
                hl.putalpha(soft)
                halo.alpha_composite(hl, (x, y))
        elif L[0] == 'porch':
            _, x, y = L
            g.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(255, 240, 190, 255))
            pool(hd_img, x, y + 8, 26, 22, LIGHT_WARM, 140)
        elif L[0] == 'lamp':
            _, x, y, base = L
            g.rectangle([x - 7, y - 5, x + 6, y + 4], fill=(255, 244, 200, 255))
            pool(hd_img, x, y, 24, 24, LIGHT_WARM, 200)           # around the lamp head
            pool(hd_img, x, base, 58, 28, LIGHT_WARM, 165)        # and a soft pool on the ground
    halo = halo.filter(ImageFilter.GaussianBlur(4))
    halo.alpha_composite(glow)
    return halo


def blocked_grid(t):
    rows = []
    for y in range(H):
        row = ''
        for x in range(W):
            b = t.t[y][x] == '~' or t.occ[y][x] is not None
            row += '#' if b else '.'
        rows.append(row)
    return rows


def write_anim(t):
    for name, grass, grass_dark in [
        ('anim_flowers.png', hexc('84cc68'), hexc('60ac50')),
        ('hopewell_anim_flowers.png', P['grass'], P['grass_d']),
    ]:
        fl = new(2 * T, 2 * T)
        for v in range(2):
            for f in range(2):
                fl.alpha_composite(flower_tile(v, f, grass, grass_dark), (f * T, v * T))
        fl.save(os.path.join(IMG_DIR, name))
    sp = new(4 * 16, 16)
    d = ImageDraw.Draw(sp)
    for f, size in enumerate([0, 1, 3, 1]):
        cx, cy = f * 16 + 8, 8
        if size:
            hline(d, cx - size - 1, cy, 2 * size + 3, P['foam'])
            vline(d, cx, cy - size - 1, 2 * size + 3, P['foam'])
            d.point((cx, cy), fill=(255, 255, 255, 255))
    sp.save(os.path.join(IMG_DIR, 'anim_sparkle.png'))
    tall_grass_tile(front_only=True).save(os.path.join(IMG_DIR, 'grass_front.png'))
    # a swaying flower is a whole grass tile, so skip any tile a house, tree or prop covers
    alpha = t.objmask.getchannel('A')
    flowers = [[x, y, (x + y) % 2] for y in range(H) for x in range(W)
               if t.t[y][x] == '*' and alpha.crop((x * T, y * T, x * T + T, y * T + T)).getbbox() is None]
    sparkles = []
    for y in range(H):
        for x in range(W):
            if t.t[y][x] == '~':
                r = rng('spark', x, y)
                if r.random() < 0.35:
                    sparkles.append([x * T + r.randint(6, 26), y * T + r.randint(8, 24), r.randrange(8)])
    for o in t.objs:
        if o['kind'] == 'fountain':
            fx, fy = o['x'] * T, o['y'] * T + o['h'] * T - 112
            for k, (px, py) in enumerate([(30, 76), (64, 84), (96, 74), (50, 64), (80, 66), (64, 24)]):
                sparkles.append([fx + px, fy + py, k])
    return flowers, sparkles


ENTERABLE = {'player_house': 'house_1f', 'lab': 'lab', 'center': 'center', 'mart': 'mart',
             # Gemini rooms (tools/make_gemini_rooms.py)
             'neighbor_house': 'neighbor_house', 'cafe': 'cafe', 'comics': 'comics',
             'library': 'library', 'school': 'school', 'town_hall': 'town_hall'}


def main():
    os.makedirs(IMG_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(MAP_PATH), exist_ok=True)
    os.makedirs(PREV_DIR, exist_ok=True)
    t = layout()
    for b in t.buildings:          # plot columns the Gemini picture leaves empty stay walkable
        for c in FITTED[b['id']].empty_cols if b['id'] in FITTED else []:
            for yy in range(b['y'], b['y'] + b['h']):
                t.occ[yy][b['x'] + c] = None
    ground, above = compose(t)
    ground.save(os.path.join(IMG_DIR, 'hopewell_ground.png'), optimize=True)
    above.save(os.path.join(IMG_DIR, 'hopewell_above.png'), optimize=True)
    lights = draw_lights(t)
    lights.save(os.path.join(IMG_DIR, 'hopewell_lights.png'), optimize=True)
    flowers, sparkles = write_anim(t)
    # doors you can walk through (insides are made by tools/make_interiors.py)
    warps, spawns = [], {'home': [8, 19, 'down']}
    for b in t.buildings:
        if b['id'] in ENTERABLE:
            for dx, dy in b['doors']:
                warps.append(dict(x=dx, y=dy, kind='door', to=ENTERABLE[b['id']], spawn='entrance'))
            spawns['from_' + b['id']] = [b['doors'][0][0], b['doors'][0][1] + 1, 'down']
    data = {
        'id': 'hopewell_town',
        'name': 'Hopewell Town',
        'width': W, 'height': H, 'tile': T,
        'ground': 'res://assets/overworld/hopewell_ground.png',
        'above': 'res://assets/overworld/hopewell_above.png',
        'lights': 'res://assets/overworld/hopewell_lights.png',
        'smoke': t.smoke,
        'blocked': blocked_grid(t),
        'terrain': [''.join(r) for r in t.t],
        'buildings': t.buildings,
        'signs': t.signs,
        'npcs': t.npcs,
        'blots': t.blots,
        'spawns': spawns,
        'warps': warps,
        'flowers': flowers,
        'sparkles': sparkles,
        'baked_depth': True,     # the buildings are shaded pictures with baked shadows: no BuildingDepth overlay
    }
    if os.path.exists(MAP_PATH):
        # The map file also holds things added later by hand or by other work (the west trail, the Route 1 exit,
        # field pickups, cutscene walls). Keep all of that and update only the building parts: doors, door warps,
        # the spots you appear at when leaving a building, chimney smoke, and flowers a building now covers.
        old = json.load(open(MAP_PATH, encoding='utf-8'))
        doors_to = {w['to'] for w in warps}
        old['warps'] = [w for w in old.get('warps', []) if not (w.get('kind') == 'door' and w.get('to') in doors_to)] + warps
        old.setdefault('spawns', {}).update({k: v for k, v in spawns.items() if k.startswith('from_')})
        old['buildings'] = t.buildings
        old['smoke'] = t.smoke
        old['baked_depth'] = True
        grid = [list(r) for r in old['blocked']]
        for b in t.buildings:
            for yy in range(b['y'], b['y'] + b['h']):
                for xx in range(b['x'], b['x'] + b['w']):
                    grid[yy][xx] = data['blocked'][yy][xx]
        old['blocked'] = [''.join(r) for r in grid]
        free = {tuple(f) for f in flowers}
        old['flowers'] = [f for f in old.get('flowers', []) if tuple(f) in free]
        data = old
    with open(MAP_PATH, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
    # previews
    prev = ground.copy()
    prev.alpha_composite(above)
    prev.resize((PW // 2, PH // 2), Image.LANCZOS).save(os.path.join(PREV_DIR, 'town_full.png'))
    prev.save(os.path.join(PREV_DIR, 'town_full_1x.png'))
    night = prev.copy()
    dark = Image.new('RGBA', night.size, (40, 46, 96, 255))
    night = Image.blend(night.convert('RGB'), dark.convert('RGB'), 0.55).convert('RGBA')
    night = Image.fromarray(np.minimum(255, np.array(night).astype(int) + np.array(lights).astype(int) * np.array(lights)[:, :, 3:4] // 255).astype('uint8'))
    night.resize((PW // 2, PH // 2), Image.LANCZOS).save(os.path.join(PREV_DIR, 'town_night.png'))
    for sk in t.skipped:
        print('  tree left out at %d,%d (%s)' % sk)
    print('town %dx%d tiles, %d buildings, %d objects, %d npcs, %d blots' % (W, H, len(t.buildings), len(t.objs), len(t.npcs), len(t.blots)))


if __name__ == '__main__':
    main()
