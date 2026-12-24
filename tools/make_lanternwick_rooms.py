"""The rooms of Lanternwick (Chapter 4), drawn with the Chapter 2 room drawer (tools/make_haven_rooms.py) and furniture
from the Chapter 4, 3 and 2 kits and tools/room_decor.py.

  lanternwick_hall     The Lantern Hall. Shelves of little lanterns, one for each person in town; most are grey.
  lanternwick_inn      The Wick Inn. Innkeeper Rue's counter (rest here), a fire, tables, and a stranger in a trenchcoat
                       who keeps to the corner (he's a hero who joins after the Warden; for now a quiet guest).
  lanternwick_sedge    Sedge's home: nets on the wall, a stove, a chair by the window.
  lanternwick_clinic   The Clinic Boat. Nurse Fenna heals your team. Two cots.
  lanternwick_mart     The Mart Boat. Clerk Hesper's counter (shop "lanternwick").
  lanternwick_juniper  Juniper's home: the frog tank, a bunk, Juniper's mum.
  lanternwick_ferry    The Ferry House: Marisol's chart of the lagoon, oars, a bench.

    python tools/chapter4_kit.py
    python tools/make_lanternwick_rooms.py

Writes data/maps/lanternwick_*.json (keeps the people already in them), the room pictures in
assets/overworld/chapter4/rooms/ and previews in tools/preview/.
"""
import json
import os

import chapter2_kit as k2
import chapter3_kit as k3
import chapter4_kit as k4
import make_haven_rooms as hr

T = 32
OUT = os.path.join(hr.ROOT, 'assets', 'overworld', 'chapter4', 'rooms')


class Kits:
    """Looks a piece up in the Chapter 4 kit, then Chapter 3, then Chapter 2."""

    def __getattr__(self, name):
        return getattr(k2, name)

    @staticmethod
    def prop(name):
        for mod in (k4, k3):
            if os.path.exists(os.path.join(mod.KIT, 'props', name + '.png')):
                return mod.prop(name)
        return k2.prop(name)

    @staticmethod
    def tile(name):
        path = os.path.join(k3.KIT, 'tiles', name + '.png')
        return k3.tile(name) if os.path.exists(path) else k2.tile(name)


hr.kit = Kits()
_rug = hr.rug
hr.rug = lambda img, cells: _rug(img, cells) if cells else None

ROOMS = {
    'lanternwick_hall': {
        'name': 'Lantern Hall', 'back_to': ('lanternwick', 'from_hall'),
        'floor': ('floor_wood_a', 'floor_wood_b'), 'wallpaper': 'rose',
        'wall_props': [('wall_window', 3.0), ('wall_sconce', 5.0, 108), ('frame_portrait', 7.5, 92), ('wall_sconce', 10.0, 108),
                       ('wall_window', 12.0)],
        'furniture': [
            ('lantern_shelf_a', 2.5, 4, [(1, 4), (2, 4), (3, 4)]),
            ('lantern_shelf_b', 12.5, 4, [(12, 4), (13, 4), (14, 4)]),
            ('table_round', 7.5, 5, [(7, 5), (8, 5)]),
            ('floor_lantern', 5.0, 4, [(5, 4)]),
            ('floor_lantern', 10.0, 4, [(10, 4)]),
            ('bench_long', 3.5, 8, [(3, 8), (4, 8)]),
            ('bench_long', 11.5, 8, [(11, 8), (12, 8)]),
            ('fern_tall', 1.5, 9, [(1, 9)]),
            ('plant_pot', 14.5, 9, [(14, 9)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (7, 8)],
        'signs': {'lw_hall_shelves': [(1, 4), (2, 4), (3, 4), (12, 4), (13, 4), (14, 4)]},
        'npcs': [{'id': 'lw_hall_keeper', 'sprite': 'librarian', 'x': 7, 'y': 6, 'facing': 'down', 'move': 'still'}],
        'light': (7.5, 5),
    },
    'lanternwick_inn': {
        'name': 'The Wick Inn', 'back_to': ('lanternwick', 'from_inn'),
        'floor': ('floor_wood_a', 'floor_wood_b'), 'wallpaper': 'stripes',
        'wall_props': [('wall_window', 2.5), ('frame_sea', 5.0, 92), ('bottle_shelf', 7.5, 96), ('key_rack', 10.0, 96),
                       ('wall_window', 12.5)],
        'furniture': [
            ('counter', 7.5, 5, [(6, 5), (7, 5), (8, 5)]),
            ('fireplace', 13.25, 4, [(12, 4), (13, 4), (14, 4)]),
            ('barrel', 2.0, 4, [(1, 4), (2, 4)]),
            ('table_round', 3.0, 7, [(2, 7), (3, 7)]),
            ('chair_down', 4.4, 7, []),
            ('table_round', 12.0, 8, [(11, 8), (12, 8)]),
            ('chair_up', 13.4, 8, []),
            ('coat_rack', 1.5, 9, [(1, 9)]),
            ('crates', 14.0, 9, [(13, 9), (14, 9)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (7, 8)],
        'signs': {'lw_inn_fire': [(12, 4), (13, 4), (14, 4)]},
        'counters': [[7, 5]],
        'npcs': [{'id': 'lw_rue', 'sprite': 'barista', 'x': 7, 'y': 4, 'facing': 'down', 'move': 'still', 'event': 'inn_rest'},
                 {'id': 'lw_trenchcoat', 'sprite': 'kogane_traveller', 'x': 13, 'y': 7, 'facing': 'left', 'move': 'still'}],
        'light': (7.5, 4),
    },
    'lanternwick_sedge': {
        'name': "Sedge's Home", 'back_to': ('lanternwick', 'from_sedge'),
        'floor': ('floor_wood_b', 'floor_wood_a'), 'wallpaper': None,
        'wall_props': [('net_wall', 4.0, 96), ('wall_window', 8.0), ('frame_sea', 11.0, 92)],
        'furniture': [
            ('bed_blue', 13.0, 5, [(12, 4), (13, 4), (12, 5), (13, 5)]),
            ('fireplace', 2.25, 4, [(1, 4), (2, 4), (3, 4)]),
            ('table_round', 7.5, 7, [(7, 7), (8, 7)]),
            ('chair_up', 6.2, 7, []),
            ('trunk', 13.5, 9, [(13, 9)]),
            ('barrel', 1.5, 9, [(1, 9)]),
        ],
        'rug': [],
        'signs': {'lw_sedge_net': [(3, 4), (4, 4), (5, 4)]},
        'npcs': [{'id': 'lw_sedge_cat', 'sprite': 'haven_cat', 'x': 9, 'y': 8, 'facing': 'down', 'move': 'wander', 'radius': 1}],
        'light': (2.5, 5),
    },
    'lanternwick_clinic': {
        'name': 'Clinic Boat', 'back_to': ('lanternwick', 'from_clinic'),
        'floor': ('soft_checker', 'soft_checker'), 'wallpaper': 'teal',
        'wall_props': [('wall_window', 3.0), ('shelf_jars', 7.5, 92), ('wall_window', 12.0)],
        'furniture': [
            ('counter', 7.5, 5, [(6, 5), (7, 5), (8, 5)]),
            ('bed_blue', 2.0, 5, [(1, 4), (2, 4), (1, 5), (2, 5)]),
            ('bed_red', 13.5, 5, [(13, 4), (14, 4), (13, 5), (14, 5)]),
            ('fern_tall', 1.5, 9, [(1, 9)]),
            ('plant_pot', 14.5, 9, [(14, 9)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (7, 8)],
        'signs': {},
        'counters': [[7, 5]],
        'npcs': [{'id': 'lw_fenna', 'sprite': 'nurse', 'x': 7, 'y': 4, 'facing': 'down', 'move': 'still'}],
        'light': (7.5, 4),
    },
    'lanternwick_mart': {
        'name': 'Mart Boat', 'back_to': ('lanternwick', 'from_mart'),
        'floor': ('floor_wood_a', 'floor_wood_b'), 'wallpaper': 'lemon',
        'wall_props': [('shelf_jars', 3.0, 92), ('shelf_books', 5.5, 92), ('wall_window', 9.0), ('shelf_plates', 12.5, 92)],
        'furniture': [
            ('counter', 7.5, 5, [(6, 5), (7, 5), (8, 5)]),
            ('crate_apples', 2.0, 5, [(2, 5)]),
            ('crate_oranges', 3.2, 5, [(3, 5)]),
            ('barrel', 13.0, 5, [(13, 5)]),
            ('basket_bread', 11.5, 8, []),
            ('crates', 13.5, 9, [(13, 9), (14, 9)]),
            ('flour_sacks', 1.5, 9, [(1, 9)]),
        ],
        'rug': [],
        'signs': {},
        'counters': [[7, 5]],
        'npcs': [{'id': 'lw_hesper', 'sprite': 'kogane_mart_clerk', 'x': 7, 'y': 4, 'facing': 'down', 'move': 'still',
                  'event': 'shop', 'shop': 'lanternwick'}],
        'light': (7.5, 4),
    },
    'lanternwick_juniper': {
        'name': "Juniper's Home", 'back_to': ('lanternwick', 'from_juniper'),
        'floor': ('floor_wood_b', 'floor_wood_a'), 'wallpaper': 'teal',
        'wall_props': [('wall_window', 3.0), ('frame_hills', 6.0, 92), ('wall_window', 12.0)],
        'furniture': [
            ('frog_tank', 9.0, 4, [(8, 4), (9, 4)]),
            ('bed_red', 13.5, 5, [(13, 4), (14, 4), (13, 5), (14, 5)]),
            ('table_round', 3.0, 7, [(2, 7), (3, 7)]),
            ('chair_down', 4.3, 7, []),
            ('basket_yarn', 11.5, 8, []),
            ('plant_pot', 1.5, 9, [(1, 9)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (7, 8)],
        'signs': {'lw_frog_tank': [(8, 4), (9, 4)]},
        'npcs': [{'id': 'lw_juniper_mum', 'sprite': 'lady', 'x': 4, 'y': 5, 'facing': 'down', 'move': 'still'}],
        'light': (3.0, 6),
    },
    'lanternwick_ferry': {
        'name': 'Ferry House', 'back_to': ('lanternwick', 'from_ferry'),
        'floor': ('floor_wood_a', 'floor_wood_b'), 'wallpaper': None,
        'wall_props': [('lagoon_chart', 4.0, 92), ('net_wall', 9.0, 96), ('wall_window', 13.0)],
        'furniture': [
            ('bench_long', 3.5, 7, [(3, 7), (4, 7)]),
            ('table_round', 11.5, 7, [(11, 7), (12, 7)]),
            ('barrel', 14.0, 4, [(14, 4)]),
            ('crates', 1.5, 4, [(1, 4), (2, 4)]),
            ('umbrella_stand', 6.0, 9, [(6, 9)]),
            ('trunk', 13.5, 9, [(13, 9)]),
        ],
        'rug': [],
        'signs': {'lw_ferry_chart': [(3, 4), (4, 4)]},
        'npcs': [{'id': 'lw_ferry_boy', 'sprite': 'kogane_kid2', 'x': 9, 'y': 6, 'facing': 'down', 'move': 'still'}],
        'light': (11.5, 7),
    },
}


def write_map(rid, room):
    hr.write_map(rid, room)
    path = os.path.join(hr.ROOT, 'data', 'maps', rid + '.json')
    data = json.load(open(path, encoding='utf-8'))
    data['ground'] = 'res://assets/overworld/chapter4/rooms/%s_ground.png' % rid
    data['above'] = 'res://assets/overworld/chapter4/rooms/%s_above.png' % rid
    if data.get('music') == 'skystep_haven':
        data['music'] = 'lanternwick'
    data['music_fallback'] = 'town'
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def main():
    os.makedirs(OUT, exist_ok=True)
    for rid, room in ROOMS.items():
        hr.wallpaper_kind = room.get('wallpaper')
        img, above = hr.draw(room)
        img.save(os.path.join(OUT, rid + '_ground.png'), optimize=True)
        above.save(os.path.join(OUT, rid + '_above.png'), optimize=True)
        write_map(rid, room)
        hr.preview(rid, img, above, room)
        print('drew', rid)


if __name__ == '__main__':
    main()
