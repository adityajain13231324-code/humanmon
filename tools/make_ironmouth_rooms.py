"""The rooms of Ironmouth (Chapter 5), drawn with the Chapter 2 room drawer (tools/make_haven_rooms.py) and furniture
from the Chapter 2 to 5 kits.

  ironmouth_center   The Center: Nurse Brigid heals your team (and offers the PC box).
  ironmouth_mart     The Mart: Clerk Otto (shop "ironmouth").
  ironmouth_garage   Sprocket's Garage: a workbench, a half-built robot, tyres.
  ironmouth_office   Dagny's Yard Office: the shift board, a desk, the foundry key on a hook.

    python tools/chapter5_kit.py
    python tools/make_ironmouth_rooms.py
"""
import json
import os

import chapter2_kit as k2
import chapter3_kit as k3
import chapter4_kit as k4
import chapter5_kit as k5
import make_haven_rooms as hr

OUT = os.path.join(hr.ROOT, 'assets', 'overworld', 'chapter5', 'rooms')


class Kits:
    def __getattr__(self, name):
        return getattr(k2, name)

    @staticmethod
    def prop(name):
        for mod in (k5, k4, k3):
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
    'ironmouth_center': {
        'name': 'Ironmouth Center', 'back_to': ('ironmouth', 'from_center'),
        'floor': ('soft_checker', 'soft_checker'), 'wallpaper': 'teal',
        'wall_props': [('wall_window', 3.0), ('shelf_jars', 7.5, 92), ('wall_window', 12.0)],
        'furniture': [
            ('counter', 7.5, 5, [(6, 5), (7, 5), (8, 5)]),
            ('bed_blue', 2.0, 5, [(1, 4), (2, 4), (1, 5), (2, 5)]),
            ('bed_red', 13.5, 5, [(13, 4), (14, 4), (13, 5), (14, 5)]),
            ('oil_barrel_c', 1.5, 9, [(1, 9)]),
            ('plant_pot', 14.5, 9, [(14, 9)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (7, 8)],
        'signs': {}, 'counters': [[7, 5]],
        'npcs': [{'id': 'im_brigid', 'sprite': 'nurse', 'x': 7, 'y': 4, 'facing': 'down', 'move': 'still'}],
        'light': (7.5, 4),
    },
    'ironmouth_mart': {
        'name': 'Ironmouth Mart', 'back_to': ('ironmouth', 'from_mart'),
        'floor': ('floor_wood_a', 'floor_wood_b'), 'wallpaper': None,
        'wall_props': [('shelf_jars', 3.0, 92), ('tool_wall', 6.5, 96), ('wall_window', 9.5), ('shelf_plates', 12.5, 92)],
        'furniture': [
            ('counter', 7.5, 5, [(6, 5), (7, 5), (8, 5)]),
            ('crate_stack_a', 2.0, 5, [(1, 5), (2, 5)]),
            ('oil_barrel_a', 13.0, 5, [(13, 5)]),
            ('crates', 13.5, 9, [(13, 9), (14, 9)]),
            ('oil_barrel_b', 1.5, 9, [(1, 9)]),
        ],
        'rug': [], 'signs': {}, 'counters': [[7, 5]],
        'npcs': [{'id': 'im_otto', 'sprite': 'kogane_mart_clerk', 'x': 7, 'y': 4, 'facing': 'down', 'move': 'still',
                  'event': 'shop', 'shop': 'ironmouth'}],
        'light': (7.5, 4),
    },
    'ironmouth_garage': {
        'name': "Sprocket's Garage", 'back_to': ('ironmouth', 'from_garage'),
        'floor': ('floor_wood_b', 'floor_wood_a'), 'wallpaper': None,
        'wall_props': [('tool_wall', 3.5, 96), ('wall_window', 8.0), ('tool_wall', 12.0, 96)],
        'furniture': [
            ('anvil', 3.0, 5, [(2, 5), (3, 5)]),
            ('robot_head_b', 12.0, 5, [(11, 5), (12, 5), (13, 5)]),
            ('scrap_pile_a', 2.0, 9, [(1, 9), (2, 9)]),
            ('oil_barrel_a', 14.0, 9, [(14, 9)]),
            ('crates', 8.5, 4, [(8, 4), (9, 4)]),
        ],
        'rug': [], 'signs': {'im_garage_robot': [(11, 5), (12, 5), (13, 5)]},
        'npcs': [{'id': 'im_sprocket_mum', 'sprite': 'lady', 'x': 6, 'y': 6, 'facing': 'down', 'move': 'still'}],
        'light': (8.0, 6),
    },
    'ironmouth_office': {
        'name': 'Yard Office', 'back_to': ('ironmouth', 'from_office'),
        'floor': ('floor_wood_a', 'floor_wood_b'), 'wallpaper': 'stripes',
        'wall_props': [('wall_window', 2.5), ('key_rack', 6.0, 96), ('frame_hills', 9.5, 92), ('wall_window', 13.0)],
        'furniture': [
            ('table_round', 7.5, 6, [(7, 6), (8, 6)]),
            ('bookshelf_a', 2.0, 4, [(1, 4), (2, 4)]),
            ('crate_stack_b', 13.5, 5, [(13, 5), (14, 5)]),
            ('oil_barrel_c', 14.0, 9, [(14, 9)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
        ],
        'rug': [(x, y) for x in range(6, 10) for y in (8, 9)],
        'signs': {'im_shift_board': [(1, 4), (2, 4)]}, 'counters': [[7, 6], [8, 6]],   # talk to Dagny across her desk
        'npcs': [{'id': 'im_dagny', 'sprite': 'ranger', 'x': 8, 'y': 5, 'facing': 'down', 'move': 'still'}],
        'light': (7.5, 6),
    },
}


def write_map(rid, room):
    hr.write_map(rid, room)
    path = os.path.join(hr.ROOT, 'data', 'maps', rid + '.json')
    data = json.load(open(path, encoding='utf-8'))
    data['ground'] = 'res://assets/overworld/chapter5/rooms/%s_ground.png' % rid
    data['above'] = 'res://assets/overworld/chapter5/rooms/%s_above.png' % rid
    data['music'] = 'ironmouth'
    data['floor_sound'] = 'wood'
    data['music_fallback'] = 'town'
    data['npcs'] = room['npcs']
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
