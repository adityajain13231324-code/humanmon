"""The Clockspire Grand Library (Chapter 3): four rooms drawn in code, and the puzzles that live in them.

  library_atrium       the ground floor. Archivist Odile at her desk, reading tables, the card catalog, a globe,
                       the founding plaque, and carpeted stairs up to the Stacks.
  library_stacks       the Stacks. Its great clock has a crank: turn it and the free-standing shelves roll on brass
                       rails to follow the hour (3, 6, 9, 12). At 6 the west nook opens, at 9 the east nook, at 12
                       the shelf in front of the red book rolls aside. Pull the red book and a bookcase swings in to
                       show the hidden reading room. The stairs to the Observatory open once Odile has her pages.
  library_hidden       the hidden reading room: candles, the Forbidden Chronicle, the last lost page.
  library_observatory  the Observatory under the dome: a telescope, a star chart, and Odile's two apprentices, who
                       want a double battle.

Odile lost three pages of the Chronicle of the Stopped Hour in the Stacks (pickups with "key": true, so they
are story flags, not bag items). Bring all three back and she opens the Observatory.

Drawn with the room drawer (tools/make_haven_rooms.py) and pieces from tools/library_decor.py, then the moving
shelves and the swinging bookcase are written as map overlays that block their cells while they show
(scripts/game/grand_library.gd turns the hour; overworld_screen.gd draws and blocks them).

    python tools/chapter3_kit.py          # first, if a kit piece changed (the library's front is cs_library)
    python tools/make_grand_library.py

Writes data/maps/library_*.json, the room pictures and the overlay pictures in
assets/overworld/route1_destinations/ and assets/overworld/kit/chapter3/props/, and previews in tools/preview/.
"""
import json
import os

from PIL import ImageDraw

import chapter2_kit as k2
import chapter3_kit as k3
import library_decor as ld
import make_haven_rooms as hr
import room_decor

T = 32
PROPS_OUT = os.path.join(hr.ROOT, 'assets', 'overworld', 'kit', 'chapter3', 'props')
RES_PROPS = 'res://assets/overworld/kit/chapter3/props/'


class Kits:
    """Library pieces first, then the Chapter 3 kit, then Chapter 2 (as make_clockspire_rooms does)."""

    def __getattr__(self, name):
        return getattr(k2, name)

    @staticmethod
    def prop(name):
        pic = ld.prop(name)
        if pic is not None:
            return pic
        path = os.path.join(k3.KIT, 'props', name + '.png')
        return k3.prop(name) if os.path.exists(path) else k2.prop(name)

    @staticmethod
    def tile(name):
        path = os.path.join(k3.KIT, 'tiles', name + '.png')
        return k3.tile(name) if os.path.exists(path) else k2.tile(name)


hr.kit = Kits()
hr.get_prop = lambda name: ld.prop(name) or room_decor.prop(name) or hr.kit.prop(name)
_rug = hr.rug
hr.rug = lambda img, cells: _rug(img, cells) if cells else None

HOURS = (3, 6, 9, 12)


def lib_shelf_h():
    """A low moving bookcase seen from the front, 2 cells wide (the one in front of the red book)."""
    from PIL import Image
    im = Image.new('RGBA', (64, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    k2.bevel(d, 2, 6, 60, 50, ld.WALNUT)
    ld.rect(d, 4, 0, 56, 9, ld.INK)
    ld.rect(d, 5, 1, 54, 7, ld.WALNUT[3])
    for i in range(2):
        y0 = 12 + i * 20
        ld.rect(d, 6, y0, 52, 16, ld.WALNUT[0])
        ld._books(d, 7, y0 + 1, 50, 15, 60 + i)
        ld.rect(d, 5, y0 + 16, 54, 3, ld.WALNUT[3])
    for x in (8, 52):
        ld.rect(d, x, 56, 4, 4, ld.INK)
        ld.rect(d, x + 1, 57, 2, 2, ld.BRASS[3])
    return im


ld.PROPS['lib_shelf_h'] = lib_shelf_h


def shelf_overlay(name, cx_cell, bottom_row, blocks, **flags):
    pic = ld.prop(name)
    return dict(texture=RES_PROPS + name + '.png', x=int(cx_cell * T - pic.width / 2), y=(bottom_row + 1) * T - pic.height,
                blocks=[list(c) for c in blocks], **flags)


ROOMS = {
    'library_atrium': {
        'name': 'Grand Library',
        'back_to': ('clockspire', 'from_library'),
        'floor': ('parquet_a', 'parquet_b'),
        'wallpaper': 'stripes',
        'wall_props': [('wall_sconce', 5.0, 108), ('wall_sconce', 10.0, 108), ('frame_portrait', 7.5, 92),
                       ('hanging_plant', 1.0, 80)],
        'furniture': [
            ('lib_case', 2.0, 4, [(1, 4), (2, 4)]),
            ('lib_case_b', 4.0, 4, [(3, 4), (4, 4)]),
            ('lib_case_narrow', 5.5, 4, [(5, 4)]),
            ('grandfather_a', 9.5, 4, [(9, 4)]),
            ('lib_case', 11.0, 4, [(10, 4), (11, 4)]),
            ('lib_case_narrow', 12.5, 4, [(12, 4)]),
            ('lib_stair_up', 14.0, 4, []),
            ('lib_desk', 7.5, 6, [(6, 6), (7, 6), (8, 6)]),
            ('lib_globe', 1.5, 6, [(1, 6)]),
            ('lib_card_catalog', 3.0, 7, [(2, 7), (3, 7)]),
            ('lib_reading_table', 12.0, 7, [(11, 7), (12, 7), (13, 7)]),
            ('chair_down', 11.3, 6, []),
            ('chair_down', 12.7, 6, []),
            ('lib_lectern', 5.5, 8, [(5, 8)]),
            ('lib_candelabra', 9.5, 8, [(9, 8)]),
            ('fern_tall', 1.5, 9, [(1, 9)]),
            ('fern_tall', 14.5, 9, [(14, 9)]),
        ],
        'runners': [(6, 8, 9, 9, None)],
        'rug': [],
        'signs': {'library_founding': [(5, 8)], 'library_globe': [(1, 6)], 'library_catalog': [(2, 7), (3, 7)],
                  'library_atrium_clock': [(9, 4)], 'library_atrium_shelves': [(1, 4), (2, 4), (3, 4), (4, 4), (10, 4), (11, 4)]},
        'counters': [[7, 6]],
        'npcs': [
            {'id': 'library_odile', 'sprite': 'aide', 'x': 7, 'y': 5, 'facing': 'down', 'move': 'still'},
            {'id': 'library_reader', 'sprite': 'grandpa', 'x': 12, 'y': 8, 'facing': 'up', 'move': 'still'},
        ],
        'light': (7.5, 6),
        'stairs': [{'cells': [(13, 4), (14, 4)], 'to': 'library_stacks', 'spawn': 'entrance'}],
        'spawns': {'from_stacks': [13, 5, 'down']},
    },
    'library_stacks': {
        'name': 'Grand Library - The Stacks',
        'back_to': ('library_atrium', 'from_stacks'),
        'floor': ('floor_wood_a', 'floor_wood_b'),
        'wallpaper': 'teal',
        'wall_props': [('wall_sconce', 3.0, 108), ('wall_sconce', 12.0, 108)],
        'furniture': [
            ('lib_case', 2.0, 4, [(1, 4), (2, 4)]),
            ('lib_case_narrow', 3.5, 4, [(3, 4)]),
            ('lib_stair_up', 5.0, 4, []),
            ('lib_dial', 8.1, 4, [(7, 4), (8, 4)]),
            ('lib_case_narrow', 9.5, 4, [(9, 4)]),
            ('lib_case_red', 11.0, 4, [(10, 4), (11, 4)]),
            ('lib_case_narrow', 12.5, 4, [(12, 4)]),
            ('lib_case_b', 14.0, 4, [(13, 4), (14, 4)]),
            ('lib_card_catalog', 2.0, 7, [(1, 7), (2, 7)]),
            ('lib_card_catalog', 14.0, 7, [(13, 7), (14, 7)]),
            ('lib_reading_table', 7.5, 8, [(6, 8), (7, 8), (8, 8)]),
            ('lib_candelabra', 5.5, 8, [(5, 8)]),
            ('lib_lectern', 10.5, 8, [(10, 8)]),
            ('lib_ladder', 1.4, 4, []),
        ],
        'rug': [],
        'runners': [],
        'signs': {'library_dial': [(7, 4), (8, 4)], 'library_red_book': [(10, 4), (11, 4)],
                  'library_stacks_note': [(10, 8)], 'library_stacks_shelves': [(9, 4), (1, 4), (2, 4), (13, 4), (14, 4)]},
        'npcs': [],
        'light': (7.5, 6),
        'stairs': [{'cells': [(4, 4), (5, 4)], 'to': 'library_observatory', 'spawn': 'entrance',
                    'require_flag': 'library_pages_returned',
                    'blocked_line': "A velvet rope hangs across the stairs. A card on it reads: 'Observatory. By the Archivist's leave only.'"},
                   {'cells': [(6, 4)], 'to': 'library_hidden', 'spawn': 'entrance', 'require_flag': 'library_secret_open',
                    'blocked_line': 'A narrow bookcase. Its books are glued in place.'}],
        'spawns': {'from_observatory': [4, 5, 'down'], 'from_hidden': [6, 5, 'down']},
        'secret_door': 6,
        'rails': [(3, 5, 4), (12, 5, 4), (10, 5, 2), (11, 5, 2)],
        'pickups': [
            {'id': 'library_page_1', 'x': 1, 'y': 5, 'key': True, 'texture': RES_PROPS + 'lib_page.png',
             'lines': ['You found a lost page of the Chronicle of the Stopped Hour!',
                       "'...and at the sixth hour the west wing opened, and the reader found the first of the seven bells...'"]},
            {'id': 'library_page_2', 'x': 14, 'y': 5, 'key': True, 'texture': RES_PROPS + 'lib_page.png',
             'lines': ['You found a lost page of the Chronicle of the Stopped Hour!',
                       "'...the star broke over Clockspire at seventeen past four, and a green light went into the tower...'"]},
        ],
        'overlays': [
            shelf_overlay('lib_shelf_v', 3.5, 6, [(3, 5), (3, 6)], hide_if='library_hour_6', shelf='west'),
            shelf_overlay('lib_shelf_v', 3.5, 8, [(3, 7), (3, 8)], show_if='library_hour_6', shelf='west'),
            shelf_overlay('lib_shelf_v', 12.5, 6, [(12, 5), (12, 6)], hide_if='library_hour_9', shelf='east'),
            shelf_overlay('lib_shelf_v', 12.5, 8, [(12, 7), (12, 8)], show_if='library_hour_9', shelf='east'),
            shelf_overlay('lib_shelf_h', 11.0, 5, [(10, 5), (11, 5)], hide_if='library_hour_12', shelf='red'),
            shelf_overlay('lib_shelf_h', 11.0, 6, [(10, 6), (11, 6)], show_if='library_hour_12', shelf='red'),
            shelf_overlay('lib_secret_closed', 6.5, 4, [(6, 4)], hide_if='library_secret_open', shelf='secret'),
        ],
    },
    'library_hidden': {
        'name': 'Grand Library - Hidden Reading Room',
        'back_to': ('library_stacks', 'from_hidden'),
        'floor': ('floor_wood_a', 'floor_wood_b'),
        'wallpaper': 'rose',
        'wall_props': [('frame_portrait', 4.0, 92), ('wall_map', 11.0, 96), ('wall_sconce', 7.5, 108)],
        'furniture': [
            ('lib_case_narrow', 1.5, 4, [(1, 4)]),
            ('lib_case', 3.0, 4, [(2, 4), (3, 4)]),
            ('lib_case_b', 13.0, 4, [(12, 4), (13, 4)]),
            ('lib_case_narrow', 14.5, 4, [(14, 4)]),
            ('lib_lectern', 7.5, 5, [(7, 5)]),
            ('lib_candelabra', 6.0, 5, [(6, 5)]),
            ('lib_candelabra', 9.0, 5, [(9, 5)]),
            ('lib_reading_table', 3.0, 8, [(2, 8), (3, 8), (4, 8)]),
            ('chair_up', 3.0, 9, []),
            ('trunk', 13.0, 8, [(13, 8)]),
            ('book_pile', 11.5, 8, []),
            ('crates', 14.0, 6, [(14, 6)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (6, 7)],
        'runners': [],
        'signs': {'library_forbidden_chronicle': [(7, 5)], 'library_hidden_trunk': [(13, 8)],
                  'library_hidden_desk': [(2, 8), (3, 8), (4, 8)]},
        'npcs': [],
        'light': (7.5, 5),
        'pickups': [
            {'id': 'library_page_3', 'x': 11, 'y': 6, 'key': True, 'texture': RES_PROPS + 'lib_page.png',
             'lines': ['You found the last lost page of the Chronicle of the Stopped Hour!',
                       "'...the Keeper of the Hour sealed the green light in the tower's heart, and the town stood still to hold it.'"]},
            {'id': 'library_hidden_shard', 'x': 1, 'y': 6, 'item': 'revive_shard',
             'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
             'lines': ['A Revive Shard was tucked inside a hollowed-out dictionary.']},
        ],
    },
    'library_observatory': {
        'name': 'Grand Library - Observatory',
        'back_to': ('library_stacks', 'from_observatory'),
        'floor': ('parquet_a', 'parquet_b'),
        'wallpaper': 'teal',
        'wall_props': [('lib_star_map', 7.5, 102), ('wall_window', 3.0), ('wall_window', 12.0)],
        'furniture': [
            ('lib_case', 2.0, 4, [(1, 4), (2, 4)]),
            ('lib_case_b', 14.0, 4, [(13, 4), (14, 4)]),
            ('telescope', 7.5, 6, [(7, 6), (8, 6)]),
            ('lib_globe', 4.5, 5, [(4, 5)]),
            ('lib_reading_table', 12.0, 8, [(11, 8), (12, 8), (13, 8)]),
            ('lib_candelabra', 2.5, 8, [(2, 8)]),
            ('fern_tall', 14.5, 6, [(14, 6)]),
        ],
        'rug': [(x, y) for x in range(5, 11) for y in (7, 8)],
        'runners': [],
        'signs': {'library_telescope': [(7, 6), (8, 6)], 'library_star_globe': [(4, 5)],
                  'library_observatory_notes': [(11, 8), (12, 8), (13, 8)]},
        'npcs': [
            {'id': 'library_wren', 'sprite': 'kogane_student', 'x': 6, 'y': 8, 'facing': 'down', 'move': 'still',
             'event': 'route_battle', 'encounter': 'library_apprentices', 'level': 24,
             'victory_flag': 'library_apprentices_won', 'prize': 900, 'background': 'clockspire'},
            {'id': 'library_folio', 'sprite': 'kid', 'x': 9, 'y': 8, 'facing': 'down', 'move': 'still'},
        ],
        'light': (7.5, 6),
    },
}




def dress(rid, room, img):
    """Room-specific drawing on top of the drawer's work: the secret doorway and the shelves' brass rails."""
    if room.get('secret_door') is not None:
        x = room['secret_door']
        pic = ld.prop('lib_secret_open')
        img.alpha_composite(pic, (x * T, 5 * T - pic.height))
    for (x, row, length) in room.get('rails', []):
        rail = ld.prop('lib_shelf_rail')
        for i in range(0, length, 3):
            part = rail.crop((0, 0, rail.width, min(3, length - i) * T))
            img.alpha_composite(part, (x * T, (row + i) * T))


def write_map(rid, room):
    hr.write_map(rid, room)
    path = os.path.join(hr.ROOT, 'data', 'maps', rid + '.json')
    data = json.load(open(path, encoding='utf-8'))
    data['music'] = 'clockspire'
    data['music_fallback'] = 'town'
    data['npcs'] = room['npcs']
    for st in room.get('stairs', []):
        for (x, y) in st['cells']:
            w = {'x': x, 'y': y, 'kind': 'door', 'dir': 'up', 'to': st['to'], 'spawn': st['spawn'], 'quiet': True}
            for k in ('require_flag', 'blocked_line'):
                if k in st:
                    w[k] = st[k]
            data['warps'].append(w)
            row = list(data['blocked'][y])
            row[x] = '.'
            data['blocked'][y] = ''.join(row)
    if room.get('secret_door') is not None:
        x = room['secret_door']
        row = list(data['blocked'][4])
        row[x] = '.'
        data['blocked'][4] = ''.join(row)
    data['spawns'].update(room.get('spawns', {}))
    data['pickups'] = room.get('pickups', [])
    data['overlays'] = room.get('overlays', [])
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def main():
    os.makedirs(hr.OUT, exist_ok=True)
    os.makedirs(PROPS_OUT, exist_ok=True)
    for name in ('lib_shelf_v', 'lib_shelf_h', 'lib_secret_closed', 'lib_page'):
        ld.prop(name).save(os.path.join(PROPS_OUT, name + '.png'))
    for rid, room in ROOMS.items():
        img, above = hr.draw(room)
        dress(rid, room, img)
        img.save(os.path.join(hr.OUT, rid + '_ground.png'), optimize=True)
        above.save(os.path.join(hr.OUT, rid + '_above.png'), optimize=True)
        write_map(rid, room)
        # preview with the shelves as they stand at three o'clock
        prev = img.copy()
        for o in room.get('overlays', []):
            if 'show_if' not in o:
                from PIL import Image
                prev.alpha_composite(Image.open(os.path.join(PROPS_OUT, os.path.basename(o['texture']))).convert('RGBA'),
                                     (o['x'], o['y']))
        for p in room.get('pickups', []):
            from PIL import Image
            path = p['texture'].replace('res://', hr.ROOT + '/')
            prev.alpha_composite(Image.open(path).convert('RGBA'), (p['x'] * T, p['y'] * T))
        hr.preview(rid, prev, above, room)
        print('drew', rid)


if __name__ == '__main__':
    main()
