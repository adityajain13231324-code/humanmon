"""The rooms inside Skystep Haven (Chapter 2): Pell's Workshop and the Skystep Lodge.

Both are drawn from the Chapter 2 kit (tools/chapter2_kit.py): plank floor tiles, plaster walls with timber posts,
and separate furniture pictures placed on the grid with room to walk between them.

  haven_workshop   Pell's Workshop. A workbench under a wall of tools, a model of the whole ropeway on the big table,
                   a stove, shelves of parts, and Pell's cat asleep on the rug. Fen, Pell's apprentice, minds it.
  haven_lodge      The Skystep Lodge. Big Lou's counter, a fire, two guest beds by the windows and tables for
                   travellers. Opens once the Rift is shut and the islands stop drifting; you can rest here.

    python tools/chapter2_kit.py       # first, if a kit piece changed
    python tools/make_haven_rooms.py

Writes data/maps/haven_workshop.json and haven_lodge.json (keeps the people already in them), the room pictures in
assets/overworld/route1_destinations/, and previews in tools/preview/.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter2_kit as kit
import room_decor
from pixelart import hexc, shade, new, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 32
W, H = 16, 12
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview')

VOID = hexc('1e1a24')
LEFT, RIGHT = 1 * T, 15 * T            # inner edges of the side walls
WALL_TOP = 1 * T + 8                   # top of the back wall
FLOOR_TOP = 4 * T - 6                  # where the floor meets the back wall
FLOOR_BOT = 10 * T + 6                 # the front wall band starts here
DOOR = (7, 8)                          # the door columns at the bottom
FLOOR = {(x, y) for x in range(1, 15) for y in range(4, 10)} | {(x, y) for x in DOOR for y in (10, 11)}

ROOMS = {
    'haven_workshop': {
        'name': "Pell's Workshop",
        'back_to': ('skystep_haven', 'from_workshop'),
        'floor': ('floor_wood_a', 'floor_wood_b'),
        # wall pieces: picture, centre x in cells, (optional) where its bottom sits in pixels
        'wall_props': [('frame_ropeway', 5.35), ('tool_wall', 7.5), ('blueprint', 9.85, 90),
                       ('wall_window', 11.3), ('wall_sconce', 5.35, 112), ('hanging_plant', 1.0, 80)],
        # kit picture, centre x in cells, bottom row, blocked cells
        'furniture': [
            ('bookshelf_a', 2.0, 4, [(1, 4), (2, 4)]),
            ('bookshelf_b', 4.0, 4, [(3, 4), (4, 4)]),
            ('workbench', 7.5, 4, [(6, 4), (7, 4), (8, 4)]),
            ('tool_chest', 10.0, 4, [(10, 4)]),
            ('fireplace', 13.25, 4, [(12, 4), (13, 4), (14, 4)]),
            ('ropeway_model', 7.5, 7, [(6, 6), (7, 6), (8, 6), (6, 7), (7, 7), (8, 7)]),
            ('drafting_table', 2.75, 7, [(2, 7), (3, 7)]),
            ('stool', 3.0, 8, []),
            ('parts_bins', 1.75, 6, [(1, 6)]),
            ('cat_bed', 13.0, 7, []),
            ('sawhorse_planks', 10.9, 9, [(10, 9), (11, 9)]),
            ('crates', 13.5, 9, [(13, 9), (14, 9)]),
            ('barrel', 14.5, 8, [(14, 8)]),
            ('trunk', 4.6, 9, [(4, 9)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
            ('book_pile', 5.2, 4, []),
        ],
        'rug': [(x, y) for x in range(11, 14) for y in (6, 7)],
        'signs': {'haven_workshop_model': [(6, 7), (7, 7), (8, 7)], 'haven_workshop_bench': [(6, 4), (7, 4), (8, 4)],
                  'haven_workshop_shelf': [(1, 4), (2, 4), (3, 4), (4, 4)]},
        'npcs': [
            {'id': 'haven_fen', 'sprite': 'kogane_student', 'x': 10, 'y': 5, 'facing': 'left', 'move': 'look'},
            {'id': 'haven_pell_cat', 'sprite': 'haven_cat', 'x': 12, 'y': 7, 'facing': 'down', 'move': 'wander', 'radius': 1},
        ],
        'light': (13.25, 4),
    },
    'haven_lodge': {
        'name': 'Skystep Lodge',
        'back_to': ('skystep_haven', 'from_lodge'),
        'floor': ('floor_wood_b', 'floor_wood_a'),
        'wallpaper': 'stripes',
        'wall_props': [('bottle_shelf', 3.0, 100), ('key_rack', 1.45, 70), ('wall_window', 5.6),
                       ('wall_sconce', 6.85, 108), ('wall_sconce', 10.15, 108), ('frame_sea', 12.25, 86),
                       ('garland', 8.5, 66)],
        'furniture': [
            ('counter', 3.0, 5, [(2, 5), (3, 5), (4, 5)]),
            ('fireplace', 8.5, 4, [(7, 4), (8, 4), (9, 4)]),
            ('bed_blue', 10.75, 5, [(10, 4), (11, 4), (10, 5), (11, 5)]),
            ('nightstand', 12.25, 4, [(12, 4)]),
            ('bed_red', 13.75, 5, [(13, 4), (13, 5), (14, 4), (14, 5)]),
            ('chair_down', 4.0, 6, []),
            ('chair_down', 6.0, 6, []),
            ('dining_table', 5.0, 7, [(4, 7), (5, 7), (6, 7)]),
            ('chair_up', 5.0, 8, [(5, 8)]),
            ('table_round', 11.0, 8, [(10, 8), (11, 8)]),
            ('coat_rack', 1.5, 7, [(1, 7)]),
            ('suitcases', 14.5, 7, [(14, 7)]),
            ('umbrella_stand', 6.3, 9, [(6, 9)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
            ('fern_tall', 14.5, 9, [(14, 9)]),
            ('barrel', 4.5, 9, [(4, 9)]),
        ],
        'rug': [(x, y) for x in range(7, 10) for y in (6, 7)],
        'signs': {'haven_lodge_book': [(2, 5)]},
        'counters': [[3, 5]],
        'npcs': [
            {'id': 'haven_lou_inside', 'sprite': 'mayor', 'x': 3, 'y': 4, 'facing': 'down', 'move': 'still', 'event': 'inn_rest'},
            {'id': 'haven_lodge_guest', 'sprite': 'kogane_traveller', 'x': 10, 'y': 7, 'facing': 'down', 'move': 'look'},
        ],
        'light': (8.5, 4),
    },
}


def floor(img, names):
    for y in range(3, 10):
        for x in range(1, 15):
            img.alpha_composite(get_tile(names[(x * 3 + y) % 2] if (x + y) % 5 else names[0]), (x * T, y * T))
    for x in DOOR:
        img.alpha_composite(get_tile(names[0]), (x * T, 10 * T))


def get_tile(name):
    return room_decor.tile(name) or kit.tile(name)


def wallpaper(img, kind):
    """A pattern over the plaster between the beam and the wainscot."""
    if not kind:
        return
    d = ImageDraw.Draw(img)
    top, bot = WALL_TOP, FLOOR_TOP - 25
    base, a, b = {'stripes': (room_decor.CREAM[3], room_decor.CREAM[2], None),
                  'teal': (room_decor.k.TEAL[3], room_decor.k.TEAL[2], room_decor.OCHRE[4]),
                  'lemon': (room_decor.k.ramp('8a7a3a', 'c0a850', 'e8d27c', 'f4e6a6', 'fff6d4')[3],
                            room_decor.k.ramp('8a7a3a', 'c0a850', 'e8d27c', 'f4e6a6', 'fff6d4')[2], room_decor.NAVY[3]),
                  'rose': (room_decor.k.ramp('6a3a3a', '9a5a56', 'c8847a', 'e4b0a4', 'f6dcd2')[3],
                           room_decor.k.ramp('6a3a3a', '9a5a56', 'c8847a', 'e4b0a4', 'f6dcd2')[2], room_decor.CREAM[4])}[kind]
    rect(d, LEFT, top, RIGHT - LEFT, bot - top, base)
    for x in range(LEFT + 6, RIGHT, 16):
        rect(d, x, top, 4, bot - top, a)
        if b:
            for y in range(top + 8, bot - 4, 16):
                cx = x + 10
                d.polygon([(cx, y - 2), (cx + 2, y), (cx, y + 2), (cx - 2, y)], fill=b)


def back_wall(img):
    d = ImageDraw.Draw(img)
    for y in range(WALL_TOP, FLOOR_TOP, T):
        for x in range(LEFT, RIGHT, T):
            img.alpha_composite(kit.tile('plaster'), (x, y))
    wallpaper(img, _CURRENT.get('wallpaper'))
    # a timber beam along the top, posts every few cells, and a plank wainscot along the bottom
    rect(d, LEFT, WALL_TOP - 8, RIGHT - LEFT, 10, kit.INK)
    rect(d, LEFT, WALL_TOP - 7, RIGHT - LEFT, 8, kit.TIMBER[2])
    hline(d, LEFT, WALL_TOP - 7, RIGHT - LEFT, kit.TIMBER[4])
    for x in range(LEFT, RIGHT + 1, 4 * T + 16):
        px = min(x, RIGHT - 8)
        rect(d, px, WALL_TOP, 8, FLOOR_TOP - WALL_TOP, kit.INK)
        rect(d, px + 1, WALL_TOP, 6, FLOOR_TOP - WALL_TOP, kit.TIMBER[2])
        vline(d, px + 1, WALL_TOP, FLOOR_TOP - WALL_TOP, kit.TIMBER[4])
    wy = FLOOR_TOP - 22
    rect(d, LEFT, wy, RIGHT - LEFT, 22, kit.INK)
    rect(d, LEFT, wy + 1, RIGHT - LEFT, 20, kit.PLANK[2])
    hline(d, LEFT, wy + 1, RIGHT - LEFT, kit.PLANK[3])
    for x in range(LEFT + 10, RIGHT, 14):
        vline(d, x, wy + 3, 17, kit.PLANK[1])
    rect(d, LEFT, wy - 3, RIGHT - LEFT, 3, kit.TIMBER[1])
    # the shadow along the foot of the wall
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).rectangle([LEFT, FLOOR_TOP, RIGHT, FLOOR_TOP + 8], fill=(30, 16, 8, 60))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))


def side_walls_and_frame(img):
    d = ImageDraw.Draw(img)
    for x in (LEFT - 10, RIGHT):
        rect(d, x, WALL_TOP - 10, 10, FLOOR_BOT + 14 - (WALL_TOP - 10), kit.INK)
        rect(d, x + 1, WALL_TOP - 9, 8, FLOOR_BOT + 12 - (WALL_TOP - 10), kit.TIMBER[1])
        vline(d, x + (2 if x < LEFT else 7), WALL_TOP - 9, FLOOR_BOT + 12 - (WALL_TOP - 10), kit.TIMBER[3])
    rect(d, LEFT - 10, WALL_TOP - 12, RIGHT - LEFT + 20, 5, kit.INK)
    rect(d, LEFT - 10, WALL_TOP - 11, RIGHT - LEFT + 20, 3, kit.TIMBER[1])


def front_wall(img):
    """The front wall band with the doorway, a doormat on row 10 and a stone step outside on row 11."""
    d = ImageDraw.Draw(img)
    y0 = FLOOR_BOT
    for x0, x1 in ((LEFT - 10, DOOR[0] * T), ((DOOR[1] + 1) * T, RIGHT + 10)):
        rect(d, x0, y0, x1 - x0, 16, kit.INK)
        rect(d, x0 + 1, y0 + 1, x1 - x0 - 2, 13, kit.TIMBER[2])
        hline(d, x0 + 1, y0 + 1, x1 - x0 - 2, kit.TIMBER[4])
    for x in (DOOR[0] * T - 8, (DOOR[1] + 1) * T):
        rect(d, x, y0 - 8, 8, 24, kit.INK)
        rect(d, x + 1, y0 - 7, 6, 22, kit.TIMBER[2])
    mx, my = DOOR[0] * T + 6, 10 * T + 2
    rect(d, mx, my, 2 * T - 12, 22, kit.INK)
    rect(d, mx + 1, my + 1, 2 * T - 14, 20, hexc('b0503c'))
    for x in range(mx + 4, mx + 2 * T - 14, 4):
        vline(d, x, my + 3, 16, hexc('8e3a2c'))
    hline(d, mx + 3, my + 3, 2 * T - 18, hexc('d8b060'))
    hline(d, mx + 3, my + 18, 2 * T - 18, hexc('d8b060'))
    sx, sy = DOOR[0] * T - 2, FLOOR_BOT + 18
    for i, (px, pw) in enumerate(((sx, 34), (sx + 34, 34))):
        rect(d, px, sy, pw, 24, kit.INK)
        rect(d, px + 1, sy + 1, pw - 2, 22, kit.STONE[2])
        hline(d, px + 2, sy + 1, pw - 4, kit.STONE[3])
        hline(d, px + 2, sy + 21, pw - 4, kit.STONE[1])


def rug(img, cells):
    for (x, y) in cells:
        img.alpha_composite(kit.tile('rug'), (x * T, y * T))
    xs = [c[0] for c in cells]
    ys = [c[1] for c in cells]
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = min(xs) * T, min(ys) * T, (max(xs) + 1) * T, (max(ys) + 1) * T
    d.rectangle([x0, y0, x1 - 1, y1 - 1], outline=kit.INK)
    for x in range(x0 + 2, x1 - 1, 4):            # tassels
        vline(d, x, y0 - 3, 3, hexc('d8b060'))
        vline(d, x, y1, 3, hexc('d8b060'))


def place(img, above, pic, cx, bottom_row):
    x, bottom = int(cx * T - pic.width / 2), (bottom_row + 1) * T
    y = bottom - pic.height
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).ellipse([x + 2, bottom - 8, x + pic.width - 2, bottom + 4], fill=(30, 16, 8, 70))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
    img.alpha_composite(pic, (x, y))
    split = bottom_row * T + 6                    # anything higher than the top of its row covers people behind it
    if bottom_row > 4 and split > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, split - y)), (x, y))


def light(img, at):
    """Warm firelight pooling out from the stove or hearth, cooler shade in the far corners."""
    lx, ly = at[0] * T, (at[1] + 1) * T
    glow = new(img.width, img.height)
    ImageDraw.Draw(glow).ellipse([lx - 150, ly - 70, lx + 150, ly + 140], fill=(255, 196, 120, 46))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)))
    day = new(img.width, img.height)
    ImageDraw.Draw(day).ellipse([6 * T, 9 * T, 10 * T, 13 * T], fill=(255, 244, 210, 30))
    img.alpha_composite(day.filter(ImageFilter.GaussianBlur(20)))


_CURRENT = {}


def draw(room):
    _CURRENT.clear()
    _CURRENT.update(room)
    img = Image.new('RGBA', (W * T, H * T), VOID + (255,) if len(VOID) == 3 else VOID)
    above = new(W * T, H * T)
    floor(img, room['floor'])
    back_wall(img)
    for wp in room['wall_props']:
        name, cx = wp[0], wp[1]
        bottom = wp[2] if len(wp) > 2 else FLOOR_TOP - 30      # an optional height: where the piece's bottom sits
        pic = get_prop(name)
        img.alpha_composite(pic, (int(cx * T - pic.width / 2), int(bottom - pic.height)))
    for r in room.get('runners', []):
        runner(img, *r)
    rug(img, room['rug'])
    for (name, cx, row, cells) in sorted(room['furniture'], key=lambda f: f[2]):
        place(img, above, get_prop(name), cx, row)
    side_walls_and_frame(img)
    front_wall(img)
    light(img, room['light'])
    windows_light(img, [wp[1] for wp in room['wall_props'] if wp[0] == 'wall_window'])
    corners(img)
    return img, above


def get_prop(name):
    """A small piece drawn by tools/room_decor.py, or a kit picture."""
    return room_decor.prop(name) or kit.prop(name)


def runner(img, x0, y0, x1, y1, pal=None):
    """A woven runner rug in pixels (cells x0..x1, y0..y1 inclusive), drawn in code so any size fits."""
    pal = pal or room_decor.NAVY
    d = ImageDraw.Draw(img)
    X0, Y0, X1, Y1 = x0 * T + 4, y0 * T + 6, (x1 + 1) * T - 4, (y1 + 1) * T - 6
    rect(d, X0, Y0, X1 - X0, Y1 - Y0, kit.INK)
    rect(d, X0 + 1, Y0 + 1, X1 - X0 - 2, Y1 - Y0 - 2, pal[2])
    d.rectangle([X0 + 4, Y0 + 4, X1 - 5, Y1 - 5], outline=pal[4])
    d.rectangle([X0 + 7, Y0 + 7, X1 - 8, Y1 - 8], outline=pal[1])
    for x in range(X0 + 12, X1 - 12, 12):
        cy = (Y0 + Y1) // 2
        d.polygon([(x, cy - 4), (x + 4, cy), (x, cy + 4), (x - 4, cy)], fill=room_decor.CREAM[3])
    for x in range(X0 + 2, X1 - 1, 4):
        vline(d, x, Y0 - 3, 3, room_decor.CREAM[2])
        vline(d, x, Y1, 3, room_decor.CREAM[2])


def windows_light(img, xs):
    """Soft daylight falling from each window across the floor."""
    lay = new(img.width, img.height)
    d = ImageDraw.Draw(lay)
    for cx in xs:
        x = cx * T
        d.polygon([(x - 18, FLOOR_TOP + 2), (x + 18, FLOOR_TOP + 2), (x + 56, FLOOR_TOP + 120), (x + 6, FLOOR_TOP + 120)],
                  fill=(255, 246, 214, 34))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(6)))


def corners(img):
    """A little shade along the side walls and in the front corners, so the room has depth."""
    lay = new(img.width, img.height)
    d = ImageDraw.Draw(lay)
    for x0 in (LEFT, RIGHT - 18):
        d.rectangle([x0, FLOOR_TOP, x0 + 18, FLOOR_BOT], fill=(20, 10, 6, 40))
    for (x0, x1) in ((LEFT, LEFT + 90), (RIGHT - 90, RIGHT)):
        d.ellipse([x0 - 40, FLOOR_BOT - 60, x1 + 40, FLOOR_BOT + 40], fill=(20, 10, 6, 34))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(10)))


def grid(room):
    blocked = [['#'] * W for _ in range(H)]
    for (x, y) in FLOOR:
        blocked[y][x] = '.'
    for (_n, _c, _r, cells) in room['furniture']:
        for (x, y) in cells:
            blocked[y][x] = '#'
    return [''.join(r) for r in blocked]


def write_map(rid, room):
    path = os.path.join(ROOT, 'data', 'maps', rid + '.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    to, spawn = room['back_to']
    data = {
        'id': rid, 'name': room['name'], 'width': W, 'height': H, 'tile': T, 'indoor': True,
        'music': old.get('music', 'skystep_haven'), 'music_fallback': old.get('music_fallback', 'town'),
        'ground': 'res://assets/overworld/route1_destinations/%s_ground.png' % rid,
        'above': 'res://assets/overworld/route1_destinations/%s_above.png' % rid,
        'blocked': grid(room),
        'terrain': ['i' * W for _ in range(H)],
        'warps': [{'x': x, 'y': 11, 'kind': 'step', 'to': to, 'spawn': spawn} for x in DOOR],
        'spawns': {'entrance': [DOOR[0], 10, 'up']},
        'signs': [{'id': k, 'cells': [list(c) for c in v]} for k, v in room['signs'].items()],
        'npcs': old.get('npcs') or room['npcs'],
    }
    if room.get('counters'):
        data['counters'] = room['counters']
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def preview(rid, img, above, room):
    out = img.copy()
    for n in room['npcs']:
        p = os.path.join(ROOT, 'assets', 'overworld', 'people', n['sprite'] + '.png')
        if os.path.exists(p):
            s = Image.open(p).convert('RGBA').crop((0, 0, 32, 48))
            out.alpha_composite(s, (n['x'] * T, n['y'] * T - 16))
    out.alpha_composite(above)
    os.makedirs(PREVIEW, exist_ok=True)
    out.save(os.path.join(PREVIEW, rid + '.png'))


def main():
    os.makedirs(OUT, exist_ok=True)
    for rid, room in ROOMS.items():
        img, above = draw(room)
        img.save(os.path.join(OUT, rid + '_ground.png'), optimize=True)
        above.save(os.path.join(OUT, rid + '_above.png'), optimize=True)
        write_map(rid, room)
        preview(rid, img, above, room)
        print('drew', rid)


if __name__ == '__main__':
    main()
