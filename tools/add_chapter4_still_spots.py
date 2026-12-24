"""Chapter 4's STILL and GLOW spots back in old places (the plan's "new powers that reopen old places").

  Kogane water wheel   It turns all day by the mill. STILL it, step across its paddles and its hub, and a cave mouth in
                       the mill's stone footing leads into the Wheel Cave: a Star Salve and a rare wild spot.
  Gear Hall pendulum   (tools/make_stopped_tower.py) once time runs again it swings low over a hatch and a Revive Shard.
  Haven windmill       (here) once the Skystep Haven windmill is mended, its vanes sweep past a ledge with an item.

    python tools/add_chapter4_still_spots.py

Patches data/maps/kogane_crossing.json and data/maps/windline_cable_trail.json in place (only the fields named below)
and draws the Wheel Cave (data/maps/kogane_wheel_cave.json and its pictures).
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

import make_route1_art as r1
from pixelart import hexc, shade, mix, new, rect, hline, vline, rng

ROOT = r1.ROOT
T = 32
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
ART = 'res://assets/overworld/chapter4/'

# ------------------------------------------------------------------ Kogane: the water wheel
KOGANE = os.path.join(ROOT, 'data', 'maps', 'kogane_crossing.json')
WHEEL_CELLS = [(46, 9), (46, 8)]      # paddles, then the hub: blocked while it turns
CAVE_MOUTH = (45, 8)                  # in the mill's stone footing, behind the wheel
WHEEL_NODE = 'wheel_46_8'             # route_life's turning rim (scripts/overworld/route_life.gd)
KOGANE_FLOATS = [(48, 3), (49, 6), (47, 9), (48, 11), (50, 2)]
KOGANE_BUNTING = [(30, 12), (52, 12)]

# ------------------------------------------------------------------ the Wheel Cave
CW, CH = 14, 10
CAVE = os.path.join(ROOT, 'data', 'maps', 'kogane_wheel_cave.json')


def ellipse(d, cx, cy, rx, ry, c):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)


def cave_mouth():
    """A low dark arch in grey stone footing, one tile (drawn as an overlay under the wheel)."""
    img = new(T, T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 4, T, T - 4, hexc('6a6a72'))
    for k in range(4):
        hline(d, 0, 8 + k * 6, T, hexc('55555d'))
    d.ellipse([4, 8, T - 4, T + 14], fill=hexc('15161c'))
    d.ellipse([7, 12, T - 7, T + 14], fill=hexc('0a0b10'))
    return img


def cave_floor():
    f = set()
    for y in range(2, CH - 1):
        for x in range(1, CW - 1):
            dx, dy = (x + 0.5 - 7) / 6.2, (y + 0.5 - 5.6) / 4.0
            if dx * dx + dy * dy <= 1.0:
                f.add((x, y))
    f.update({(6, CH - 1), (7, CH - 1)})
    return f


STREAM = [(x, 3) for x in range(9, 13)] + [(12, 4), (12, 5)]
SHARD = (3, 4)
PATCH = [3, 5, 4, 3]               # the moss patch where a rare hero can turn up


def draw_cave(floor):
    img = new(CW * T, CH * T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, CW * T, CH * T, hexc('121318'))
    for (x, y) in floor:
        r = rng('wcf', x, y)
        c = mix(hexc('3a3c44'), hexc('46484f'), r.random())
        rect(d, x * T, y * T, T, T, c)
        if r.random() < 0.25:
            ellipse(d, x * T + r.randint(6, 26), y * T + r.randint(6, 26), 3, 2, hexc('5a5c66'))
    # a moss patch where a rare hero turns up
    px, py, pw, ph = PATCH
    for y in range(py, py + ph):
        for x in range(px, px + pw):
            if (x, y) in floor:
                for k in range(10):
                    r = rng('wcm', x, y, k)
                    ellipse(d, x * T + r.randint(2, 30), y * T + r.randint(2, 30), 4, 3, mix(hexc('2f5a36'), hexc('4a8a4e'), r.random()))
    # the little underground stream the wheel's water feeds
    for (x, y) in STREAM:
        rect(d, x * T, y * T + 6, T, T - 12, hexc('1e3a5a'))
        hline(d, x * T, y * T + 10, T, hexc('4a7ab0'))
    # light from the mouth
    glow = new(CW * T, CH * T)
    ImageDraw.Draw(glow).polygon([(6 * T, CH * T), (8 * T, CH * T), (10 * T, 4 * T), (4 * T, 4 * T)], fill=(200, 220, 255, 26))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(12)))
    return img


def write_cave(floor):
    old = json.load(open(CAVE, encoding='utf-8')) if os.path.exists(CAVE) else {}
    rows = []
    for y in range(CH):
        rows.append(''.join('.' if (x, y) in floor and (x, y) not in STREAM else '#' for x in range(CW)))
    data = {
        'id': 'kogane_wheel_cave', 'name': 'The Wheel Cave', 'width': CW, 'height': CH, 'tile': T, 'indoor': True,
        'music': old.get('music', 'sable_ink_cave'), 'music_fallback': 'sable_ink_cave',
        'ground': ART + 'kogane_wheel_cave_ground.png', 'above': '',
        'blocked': rows, 'terrain': ['.' * CW for _ in range(CH)],
        'warps': [{'x': x, 'y': CH - 1, 'kind': 'step', 'to': 'kogane_crossing', 'spawn': 'from_wheel_cave', 'quiet': True}
                  for x in (6, 7)],
        'spawns': {'entrance': [6, CH - 2, 'up']},
        'signs': [],
        'npcs': old.get('npcs', []),
        'pickups': [{'id': 'wheel_cave_salve', 'x': SHARD[0], 'y': SHARD[1], 'item': 'star_salve',
                     'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
                     'lines': ['A Star Salve in a little clay pot, tucked where the wheel\'s spray never reaches.']}],
    }
    with open(CAVE, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def patch_kogane():
    d = json.load(open(KOGANE, encoding='utf-8'))
    rows = [list(r) for r in d['blocked']]
    for (x, y) in WHEEL_CELLS + [CAVE_MOUTH]:
        rows[y][x] = '.'
    d['blocked'] = [''.join(r) for r in rows]
    d['warps'] = [w for w in d['warps'] if w.get('to') != 'kogane_wheel_cave'] + [
        {'x': CAVE_MOUTH[0], 'y': CAVE_MOUTH[1], 'kind': 'step', 'to': 'kogane_wheel_cave', 'spawn': 'entrance', 'quiet': True}]
    d['spawns']['from_wheel_cave'] = [WHEEL_CELLS[0][0], WHEEL_CELLS[0][1] + 1, 'down']
    d['overlays'] = [o for o in d.get('overlays', []) if 'wheel_cave_mouth' not in o.get('texture', '')] + [
        {'texture': ART + 'kogane_wheel_cave_mouth.png', 'x': CAVE_MOUTH[0] * T, 'y': CAVE_MOUTH[1] * T}]
    # the Lantern Festival lights Kogane too: lanterns floating down the river and bunting over the street
    fest = [o for o in d.get('overlays', []) if o.get('show_if') == 'lw_festival_night']
    d['overlays'] = [o for o in d['overlays'] if o not in fest]
    k4 = 'res://assets/overworld/kit/chapter4/props/'
    colours = ['reality', 'space', 'time', 'mind', 'power', 'soul']
    for k, (x, y) in enumerate(KOGANE_FLOATS):
        assert d['terrain'][y][x] == '~', (x, y)
        d['overlays'].append({'texture': k4 + 'tree_light_%s.png' % colours[k % 6], 'x': x * T - 6, 'y': y * T - 16,
                              'show_if': 'lw_festival_night', 'pulse': True})
    for (x, y) in KOGANE_BUNTING:
        d['overlays'].append({'texture': k4 + 'bunting_6.png', 'x': x * T, 'y': y * T - 6, 'show_if': 'lw_festival_night', 'front': True})
    d['still_things'] = [{'id': 'kogane_wheel', 'cells': [list(c) for c in WHEEL_CELLS], 'pauses': [WHEEL_NODE],
                          'freeze': 6, 'look': 'The mill\'s water wheel turns and turns, slapping the river. Behind it, '
                          'in the stone footing, is that a cave?'}]
    with open(KOGANE, 'w', encoding='utf-8') as f:
        json.dump(d, f, indent=1, ensure_ascii=False)
        f.write('\n')


# ------------------------------------------------------------------ the Windline windmill
CABLE = os.path.join(ROOT, 'data', 'maps', 'windline_cable_trail.json')
LEDGE = [(24, 6), (25, 6)]           # the wall top east of the windmill's door path: the vanes' gale sweeps it
LEDGE_ITEM = (26, 6)
SAILS = 'res://assets/overworld/kit/chapter2/props/windmill_sails_clean.png'


def patch_windmill():
    d = json.load(open(CABLE, encoding='utf-8'))
    rows = [list(r) for r in d['blocked']]
    for (x, y) in LEDGE + [LEDGE_ITEM]:
        rows[y][x] = '.'
    d['blocked'] = [''.join(r) for r in rows]
    d['pickups'] = [p for p in d.get('pickups', []) if p.get('id') != 'cable_ledge_tonic'] + [
        {'id': 'cable_ledge_tonic', 'x': LEDGE_ITEM[0], 'y': LEDGE_ITEM[1], 'item': 'power_tonic',
         'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png',
         'lines': ['A Power Tonic, left on the wall top by whoever last oiled the vanes.']}]
    d['still_things'] = [{'id': 'cable_windmill', 'cells': [list(c) for c in LEDGE], 'pauses': [SAILS],
                          'freeze': 6,
                          'look': 'The mended vanes throw a gale along the wall top. Nobody could keep their footing up there.'}]
    with open(CABLE, 'w', encoding='utf-8') as f:
        json.dump(d, f, indent=1, ensure_ascii=False)
        f.write('\n')


# ------------------------------------------------------------------ GLOW: the Kogane shrine's carved circles
SHRINE = os.path.join(ROOT, 'data', 'maps', 'kogane_shrine_hall.json')
STONE_COLOURS = ['e0343e', '3a7cf0', '3ac46a', 'f0c43a', 'a050e0', 'f08a2a']


def shrine_circles():
    """Six little circles across the offering box's front, each lit in a Stone's colour (64 x 32)."""
    img = new(2 * T, T)
    for k, c in enumerate(STONE_COLOURS):
        cx = 10 + k * 9
        glow = new(2 * T, T)
        ImageDraw.Draw(glow).ellipse([cx - 6, 16, cx + 6, 28], fill=(*tuple(hexc(c))[:3], 120))
        img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(2)))
        ImageDraw.Draw(img).ellipse([cx - 3, 19, cx + 3, 25], fill=hexc(c))
    return img


def patch_shrine():
    d = json.load(open(SHRINE, encoding='utf-8'))
    d['glow_spots'] = [{'id': 'kogane_shrine_circles', 'cells': [[6, 5], [7, 5]], 'flag': 'kogane_shrine_glow',
                        'x': 6 * T, 'y': 5 * T, 'texture': '', 'lit_texture': ART + 'kogane_shrine_circles_lit.png',
                        'cold': ['The offering box. Six little circles are carved into its front, one for each Stone. '
                                 'They are worn almost smooth.'],
                        'ask': 'Shine GLOW on the carved circles?',
                        'lit': ['The six circles light up one by one, in the six colours of the Stones...',
                                'Click. A hidden drawer slides out of the offering box. Inside, wrapped in red paper: a charm.'],
                        'done': ['The six carved circles glow faintly, each in its own colour.'],
                        'give': {'soul_charm': 1}}]
    with open(SHRINE, 'w', encoding='utf-8') as f:
        json.dump(d, f, indent=1, ensure_ascii=False)
        f.write('\n')


def main():
    os.makedirs(OUT, exist_ok=True)
    cave_mouth().save(os.path.join(OUT, 'kogane_wheel_cave_mouth.png'), optimize=True)
    floor = cave_floor()
    draw_cave(floor).save(os.path.join(OUT, 'kogane_wheel_cave_ground.png'), optimize=True)
    write_cave(floor)
    patch_kogane()
    patch_windmill()
    shrine_circles().save(os.path.join(OUT, 'kogane_shrine_circles_lit.png'), optimize=True)
    patch_shrine()
    print('Kogane water wheel and the Wheel Cave done')


if __name__ == '__main__':
    main()
