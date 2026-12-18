"""The rooms inside Clockspire (Chapter 3): Tamsin's clock shop and Matteo's bakery.

Drawn with the Chapter 2 room drawer (tools/make_haven_rooms.py: walls, floor, front wall, firelight) and furniture
from both kits (Chapter 3 pieces first, then Chapter 2 ones).

  clockspire_clockshop   Tamsin's Clocks. Two grandfather clocks, a wall of clocks all showing 4:17, her workbench
                         (she talks across it), a music box on a table, and Ticker, her clockwork songbird.
  clockspire_bakery      Matteo's Bakery. A domed bread oven, shelves of loaves, the glass counter, two little tables,
                         and Old Bess, who has been waiting for the same loaf for thirty years. Once time runs again
                         a cake appears on the counter (a story overlay).

    python tools/chapter3_kit.py          # first, if a kit piece changed
    python tools/make_clockspire_rooms.py

Writes data/maps/clockspire_clockshop.json and clockspire_bakery.json (keeps the people already in them), the
room pictures in assets/overworld/route1_destinations/, and previews in tools/preview/.
"""
import json
import os

import chapter2_kit as k2
import chapter3_kit as k3
import make_haven_rooms as hr

T = 32


class BothKits:
    """Looks a piece up in the Chapter 3 kit first, then the Chapter 2 one; everything else comes from Chapter 2."""

    def __getattr__(self, name):
        return getattr(k2, name)

    @staticmethod
    def prop(name):
        path = os.path.join(k3.KIT, 'props', name + '.png')
        return k3.prop(name) if os.path.exists(path) else k2.prop(name)

    @staticmethod
    def tile(name):
        path = os.path.join(k3.KIT, 'tiles', name + '.png')
        return k3.tile(name) if os.path.exists(path) else k2.tile(name)


hr.kit = BothKits()
_rug = hr.rug
hr.rug = lambda img, cells: _rug(img, cells) if cells else None

ROOMS = {
    'clockspire_clockshop': {
        'name': "Tamsin's Clocks",
        'back_to': ('clockspire', 'from_clockshop'),
        'floor': ('parquet_a', 'parquet_b'),
        'wallpaper': 'teal',
        'wall_props': [('clock_wall', 4.0), ('cuckoo_clock', 6.3, 96), ('wall_window', 8.0), ('cuckoo_clock', 9.7, 96),
                       ('clock_wall', 12.0), ('wall_sconce', 2.6, 108), ('wall_sconce', 13.4, 108)],
        'furniture': [
            ('grandfather_a', 1.5, 4, [(1, 4)]),
            ('bookshelf_a', 3.5, 4, [(3, 4), (4, 4)]),
            ('book_pile', 5.3, 4, []),
            ('grandfather_b', 14.5, 4, [(14, 4)]),
            ('parts_bins', 10.0, 4, [(10, 4)]),
            ('case_watches', 12.0, 4, [(11, 4), (12, 4)]),
            ('workbench_clock', 7.5, 5, [(6, 5), (7, 5), (8, 5)]),
            ('stool', 9.0, 5, []),
            ('case_tins', 2.5, 6, [(2, 6), (3, 6)]),
            ('table_round', 11.5, 7, [(11, 7), (12, 7)]),
            ('music_box', 11.5, 7, []),
            ('chair_down', 13.2, 7, []),
            ('trunk', 10.6, 9, [(10, 9)]),
            ('umbrella_stand', 6.3, 9, [(6, 9)]),
            ('fern_tall', 14.5, 7, [(14, 7)]),
            ('floor_lantern', 5.0, 9, [(5, 9)]),
            ('crates', 13.5, 9, [(13, 9), (14, 9)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
        ],
        'rug': [(x, y) for x in range(5, 10) for y in (7, 8)],
        'signs': {'cs_shop_grandfather': [(1, 4), (14, 4)], 'cs_shop_music_box': [(11, 7), (12, 7)],
                  'cs_shop_shelf': [(3, 4), (4, 4)]},
        'counters': [[7, 5]],
        'npcs': [
            {'id': 'cs_tamsin', 'sprite': 'librarian', 'x': 7, 'y': 4, 'facing': 'down', 'move': 'still'},
            {'id': 'cs_ticker', 'sprite': 'clockwork_bird', 'x': 3, 'y': 8, 'facing': 'down', 'move': 'wander', 'radius': 1},
        ],
        'light': (7.5, 5),
    },
    'clockspire_bakery': {
        'name': "Matteo's Bakery",
        'back_to': ('clockspire', 'from_bakery'),
        'floor': ('soft_checker', 'soft_checker'),
        'wallpaper': 'lemon',
        'wall_props': [('hanging_plant', 1.5, 90), ('wall_window', 3.2), ('pot_rack', 5.0, 96),
                       ('menu_board', 10.0, 92), ('wall_window', 12.0), ('garland', 7.5, 64)],
        'furniture': [
            ('bread_shelf_a', 2.0, 4, [(1, 4), (2, 4)]),
            ('flour_sacks', 4.25, 4, [(4, 4)]),
            ('oven', 7.5, 4, [(6, 4), (7, 4), (8, 4)]),
            ('case_cakes', 11.0, 4, [(10, 4), (11, 4)]),
            ('bread_shelf_b', 14.0, 4, [(13, 4), (14, 4)]),
            ('bakery_counter', 7.5, 6, [(6, 6), (7, 6), (8, 6)]),
            ('basket_bread', 4.6, 6, []),
            ('table_round', 3.0, 8, [(2, 8), (3, 8)]),
            ('basket_flowers', 3.0, 7, []),
            ('table_round', 12.0, 8, [(11, 8), (12, 8)]),
            ('chalkboard_easel', 4.6, 9, [(4, 9)]),
            ('fern_tall', 14.5, 7, [(14, 7)]),
            ('barrel', 14.5, 9, [(14, 9)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
        ],
        'rug': [],
        'runners': [(6, 8, 8, 9, None)],
        'signs': {'cs_bakery_oven': [(6, 4), (8, 4)], 'cs_bakery_shelves': [(1, 4), (2, 4), (13, 4), (14, 4)]},
        'counters': [[7, 6]],
        'npcs': [
            {'id': 'cs_matteo', 'sprite': 'route1_tea_master', 'x': 7, 'y': 5, 'facing': 'down', 'move': 'still'},
            {'id': 'cs_bess', 'sprite': 'kogane_elder', 'x': 10, 'y': 7, 'facing': 'up', 'move': 'still'},
        ],
        'light': (7.5, 4),
        # the cake on the counter once the clocks run again (x, y in pixels from the room's top-left)
        'overlays': [{'texture': 'res://assets/overworld/kit/chapter3/props/cake.png', 'x': 7 * T - 4, 'y': 6 * T - 40,
                      'show_if': 'clock_warden_defeated'}],
    },
}


def write_map(rid, room):
    hr.write_map(rid, room)
    path = os.path.join(hr.ROOT, 'data', 'maps', rid + '.json')
    data = json.load(open(path, encoding='utf-8'))
    data['music'] = 'clockspire' if data.get('music') == 'skystep_haven' else data.get('music', 'clockspire')
    data['music_fallback'] = 'town'
    if room.get('overlays'):
        data['overlays'] = room['overlays']
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def main():
    os.makedirs(hr.OUT, exist_ok=True)
    for rid, room in ROOMS.items():
        img, above = hr.draw(room)
        img.save(os.path.join(hr.OUT, rid + '_ground.png'), optimize=True)
        above.save(os.path.join(hr.OUT, rid + '_above.png'), optimize=True)
        write_map(rid, room)
        hr.preview(rid, img, above, room)
        print('drew', rid)


if __name__ == '__main__':
    main()
