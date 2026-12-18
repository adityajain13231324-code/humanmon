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
        'wall_props': [('wall_window', 3.0), ('tool_wall', 7.5), ('wall_window', 11.0)],
        # kit picture, centre x in cells, bottom row, blocked cells
        'furniture': [
            ('bookshelf_a', 2.0, 4, [(1, 4), (2, 4)]),
            ('workbench', 7.5, 4, [(6, 4), (7, 4), (8, 4)]),
            ('fireplace', 13.25, 4, [(12, 4), (13, 4), (14, 4)]),
            ('ropeway_model', 7.5, 7, [(6, 6), (7, 6), (8, 6), (6, 7), (7, 7), (8, 7)]),
            ('crates', 13.5, 9, [(13, 9), (14, 9)]),
            ('barrel', 14.5, 8, [(14, 8)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
            ('bookshelf_b', 4.0, 4, [(3, 4), (4, 4)]),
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
        'wall_props': [('wall_window', 2.5), ('wall_window', 6.0), ('wall_window', 12.5)],
        'furniture': [
            ('counter', 3.0, 5, [(2, 5), (3, 5), (4, 5)]),
            ('fireplace', 8.5, 4, [(7, 4), (8, 4), (9, 4)]),
            ('bed_blue', 11.5, 5, [(11, 4), (11, 5)]),
            ('bed_red', 13.75, 5, [(13, 4), (13, 5), (14, 4), (14, 5)]),
            ('table_round', 6.0, 7, [(5, 7), (6, 7)]),
            ('table_round', 11.0, 8, [(10, 8), (11, 8)]),
            ('plant_pot', 1.5, 9, [(1, 9)]),
            ('plant_pot', 14.5, 9, [(14, 9)]),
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
            img.alpha_composite(kit.tile(names[(x * 3 + y) % 2] if (x + y) % 5 else names[0]), (x * T, y * T))
    for x in DOOR:
        img.alpha_composite(kit.tile(names[0]), (x * T, 10 * T))


def back_wall(img):
    d = ImageDraw.Draw(img)
    for y in range(WALL_TOP, FLOOR_TOP, T):
        for x in range(LEFT, RIGHT, T):
            img.alpha_composite(kit.tile('plaster'), (x, y))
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


def draw(room):
    img = Image.new('RGBA', (W * T, H * T), VOID + (255,) if len(VOID) == 3 else VOID)
    above = new(W * T, H * T)
    floor(img, room['floor'])
    back_wall(img)
    for (name, cx) in room['wall_props']:
        pic = kit.prop(name)
        img.alpha_composite(pic, (int(cx * T - pic.width / 2), FLOOR_TOP - 30 - pic.height))
    rug(img, room['rug'])
    for (name, cx, row, cells) in sorted(room['furniture'], key=lambda f: f[2]):
        place(img, above, kit.prop(name), cx, row)
    side_walls_and_frame(img)
    front_wall(img)
    light(img, room['light'])
    return img, above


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
