"""The Skysteps: broken islands above Skystep Haven, climbing to the Rift (Chapter 2).

Small floating islands joined by plank bridges zigzag up from Haven's north bridge to a ruined stone ring at the top,
where the sky is torn open: the Rift. The Rift Warden waits in the ring. Wild heroes drift between the islands, two
sky trainers block the way, and a side island holds a prize.

    python tools/make_skysteps.py

Writes data/maps/skysteps.json (keeps hand edits to people), the ground and above pictures in
assets/overworld/route1_destinations/, and tools/preview/skysteps.png.
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import make_kogane_art as kg
import sky_islands as sk
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 36, 34
MAP = os.path.join(ROOT, 'data', 'maps', 'skysteps.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'skysteps.png')

ISLANDS = {
    'a': sk.oval(7.5, 28.0, 4.4, 3.0, W, H, 0.12, 'stepA'),
    'b': sk.oval(20.0, 28.0, 3.8, 2.7, W, H, 0.12, 'stepB'),
    'c': sk.oval(20.0, 19.0, 4.0, 3.2, W, H, 0.1, 'stepC'),
    'd': sk.oval(31.0, 18.5, 3.4, 2.8, W, H, 0.15, 'stepD'),
    'e': sk.oval(8.0, 18.5, 4.2, 2.9, W, H, 0.12, 'stepE'),
    'f': sk.oval(8.0, 8.0, 3.8, 2.7, W, H, 0.12, 'stepF'),
    'g': sk.oval(24.0, 5.5, 7.8, 3.6, W, H, 0.06, 'stepG'),
}
BRIDGES = [
    ([(x, y) for x in range(12, 17) for y in (27, 28)], True),     # a -> b
    ([(x, y) for x in (19, 20) for y in range(22, 26)], False),    # b -> c
    ([(x, y) for x in range(24, 28) for y in (18, 19)], True),     # c -> d (side island)
    ([(x, y) for x in range(12, 18) for y in (18, 19)], True),     # c -> e
    ([(x, y) for x in (7, 8) for y in range(11, 16)], False),      # e -> f
    ([(x, y) for x in range(12, 19) for y in (6, 7)], True),       # f -> g
    ([(x, y) for x in (7, 8) for y in range(31, 34)], False),      # a -> back down to Haven
]
RING = (24, 5)                    # middle of the stone ring on the top island
WARDEN = (24, 4)
SIGNS = {'skysteps_sign': (5, 26), 'skysteps_rift_sign': (18, 5), 'skysteps_wind_sign': (22, 17)}
STONES_RING = [(20, 3), (28, 3), (19, 6), (29, 6), (21, 8), (27, 8)]   # standing stones (blocked)
GRASS = [[4, 27, 4, 2], [18, 27, 3, 2], [20, 19, 3, 2], [5, 19, 3, 2], [5, 8, 2, 2]]   # wild hero patches
PRIZE = (32, 18)
RIFT_AT = [0, 0]                  # where the Rift picture sits (set when drawn)
POLES = [(10, 26, 0), (22, 20, 2), (10, 6, 3)]   # prayer-flag poles (blocked)


def all_islands():
    out = set()
    for v in ISLANDS.values():
        out |= v
    return out


def walk_grid():
    isl = all_islands()
    rim = {c for c in isl if any((c[0] + dx, c[1] + dy) not in isl for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    walk = isl - rim
    for cells, horiz in BRIDGES:
        walk |= set(cells)
        for (x, y) in cells:                    # the bridge heads cross the rim
            for dx, dy in (((1, 0), (-1, 0)) if horiz else ((0, 1), (0, -1))):
                n = (x + dx, y + dy)
                if n in isl:
                    walk.add(n)
    walk -= set(SIGNS.values()) | set(STONES_RING) | {(x, y) for x, y, _s in POLES}
    return walk, isl


def town():
    walk, isl = walk_grid()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            t.t[y][x] = '.'
    # worn trails between the bridge heads
    trail = set()
    for (x0, y0, x1, y1) in ((7, 31, 7, 27), (7, 27, 12, 27), (17, 27, 19, 27), (19, 27, 19, 21), (19, 21, 19, 18),
                             (12, 18, 19, 18), (7, 18, 12, 18), (7, 9, 7, 18), (7, 7, 12, 7), (18, 7, 24, 7), (24, 7, 24, 5)):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                trail.add((x, y))
                trail.add((x + 1, y) if x0 == x1 else (x, y + 1))
    for c in trail:
        if c in isl:
            t.t[c[1]][c[0]] = '='
    for (x, y) in [(10, 29), (5, 28), (21, 29), (18, 20), (31, 17), (9, 19), (6, 20), (9, 9), (21, 5), (27, 5)]:
        if (x, y) in walk and t.t[y][x] == '.':
            t.t[y][x] = '*'
    for sid, c in SIGNS.items():
        t.obj('sign', *c)
    for (x, y) in sorted(isl - walk - set(SIGNS.values()) - set(STONES_RING)):
        r = rng('stree', x, y).random()
        if r < 0.10:
            t.objs.append(dict(kind='small_pine', x=x, y=y, w=1, h=1, blocks=True))
        elif r < 0.22:
            t.obj('rock' if r < 0.16 else 'bush', x, y)
    return t, walk, isl


def paint_tufts(img, patches):
    """Patches of long wind-combed grass where wild heroes turn up."""
    d = ImageDraw.Draw(img)
    for (px, py, pw, ph) in patches:
        for x in range(px, px + pw):
            for y in range(py, py + ph):
                for k in range(5):
                    r = rng('stuft', x, y, k)
                    bx, by = x * T + r.randint(2, 26), y * T + r.randint(6, 28)
                    for j in range(3):
                        d.line([(bx + j * 2, by), (bx + j * 2 + 3, by - 7 - j)], fill=hexc('3f8a3c') if j % 2 else hexc('6fbf54'))


def paint_ring(img, above):
    """The ruined stone ring on the top island: six standing stones, a cracked stone floor, and above it the Rift,
    a tear in the sky with the stars of somewhere else showing through."""
    d, a = ImageDraw.Draw(img), ImageDraw.Draw(above)
    cx, cy = RING[0] * T + 16, RING[1] * T + 20
    # cracked stone floor
    ellipse(d, cx - 92, cy - 40, 184, 92, hexc('8e8c88'))
    ellipse(d, cx - 88, cy - 37, 176, 84, hexc('a8a49c'))
    for k in range(9):
        r = rng('ringcrack', k)
        x0, y0 = cx + r.randint(-70, 70), cy + r.randint(-28, 36)
        d.line([(x0, y0), (x0 + r.randint(-18, 18), y0 + r.randint(-10, 10)), (x0 + r.randint(-26, 26), y0 + r.randint(-14, 14))],
               fill=hexc('6a6862'), width=1)
    for ang in range(0, 360, 30):
        rr = math.radians(ang)
        ellipse(d, cx + math.cos(rr) * 64 - 3, cy + math.sin(rr) * 26 - 2, 6, 4, hexc('5aa0e0'))
    # the standing stones
    for (x, y) in STONES_RING:
        sx, sy = x * T + 6, y * T - 18
        rect(d, sx + 2, sy + 44, 22, 6, (30, 40, 60, 70))
        d.polygon([(sx, sy + 46), (sx + 2, sy + 6), (sx + 10, sy), (sx + 20, sy + 4), (sx + 22, sy + 46)], fill=hexc('8e8c88'))
        d.polygon([(sx + 2, sy + 6), (sx + 10, sy), (sx + 12, sy + 46), (sx, sy + 46)], fill=hexc('aeaca6'))
        for k in range(3):
            hline(d, sx + 5, sy + 14 + k * 9, 10, hexc('5aa0e0'))      # rune grooves, faint blue
        a.polygon([(sx + 2, sy + 6), (sx + 10, sy), (sx + 20, sy + 4), (sx + 22, sy + 12), (sx + 1, sy + 12)], fill=hexc('9c9a94'))


def paint_rift(img):
    """The Rift: a jagged tear in the sky behind the top island, with the stars of somewhere else showing through.
    It hangs in the open sky just east of the stone ring."""
    cx = 34 * T + 2
    # the Rift: a jagged tear hanging in the sky above the ring
    rift = new(W * T, H * T)
    rd = ImageDraw.Draw(rift)
    top = 70
    pts_l, pts_r = [], []
    for k in range(13):
        y = top + k * 9
        wob = rng('rift', k).randint(-7, 7)
        half = 6 + int(math.sin(k / 12 * math.pi) * 38)
        pts_l.append((cx - half + wob, y))
        pts_r.append((cx + half // 2 + wob + 6, y))
    poly = pts_l + list(reversed(pts_r))
    glow = new(W * T, H * T)
    ImageDraw.Draw(glow).polygon(poly, fill=(90, 160, 255, 160))
    rift.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)))
    rd.polygon(poly, fill=hexc('10123a'))
    inner = [(x + (cx - x) * 0.3, y) for x, y in poly]
    rd.polygon(inner, fill=hexc('22205a'))
    for k in range(30):
        r = rng('riftstar', k)
        sx, sy = cx + r.randint(-30, 18), top + r.randint(8, 100)
        rd.point((sx, sy), fill=hexc('ffffff') if k % 3 else hexc('9ac8ff'))
    rd.line(pts_l, fill=hexc('8ac8ff'), width=1)
    rd.line(pts_r, fill=hexc('8ac8ff'), width=1)
    img.alpha_composite(rift)
    # the healed scar for after the Warden: a thin silver line where the tear was
    scar = new(W * T, H * T)
    sd = ImageDraw.Draw(scar)
    mid = [((l[0] + r[0]) // 2, l[1]) for l, r in zip(pts_l, pts_r)]
    sd.line(mid, fill=(220, 236, 255, 200), width=2)
    sd.line(mid, fill=(255, 255, 255, 230), width=1)
    return scar


def main():
    t, walk, isl = town()
    ground = mt.draw_ground(t)
    r1.TALL.clear()
    r1.paint_meadow(ground, t)
    above = new(W * T, H * T)
    sky = sk.sky(W, H, seed=11, sea_from=0.86)
    sk.puffs(sky, W, H, seed=11, n=14)
    sk.apply_sky(ground, isl, sky, W, H)
    sk.undersides(ground, isl, W, H, seed=11)
    sk.chains(ground, [(20 * T, 31 * T, 70), (31 * T, 22 * T, 90), (8 * T, 22 * T, 80)])
    for cells, horiz in BRIDGES:
        sk.rope_bridge(ground, above, cells, horizontal=horiz)
    paint_tufts(ground, GRASS)
    paint_ring(ground, above)
    rift = new(W * T, H * T)
    scar = paint_rift(rift)
    box = rift.getbbox()
    rift.crop(box).save(os.path.join(OUT, 'skysteps_rift.png'))
    scar.crop(box).save(os.path.join(OUT, 'skysteps_rift_scar.png'))
    RIFT_AT[:] = [box[0], box[1]]
    kg.render = lambda tt, o: r1.render(tt, o)
    kg.W, kg.H = W, H
    kg.ABOVE = ('small_pine', 'sign')
    above.alpha_composite(kg.draw_objects(ground, t))
    # prayer flags on poles along the climb
    for (x, y, seed) in POLES:
        top = sk.flag_pole(ground, above, x, y, 74, seed)
        sk.flag_line(above, top, (top[0] + 70, top[1] + 30), seed=seed, sag=10)
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'skysteps_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'skysteps_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    prev.save(PREVIEW)
    write_map(t, walk)
    print('skysteps drawn:', len(t.objs), 'objects,', len(walk), 'walkable cells')


def write_map(t, walk):
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['.'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    for (x, y, _s) in POLES:            # the flag poles stand on the ground
        blocked[y][x] = '#'
    for y in range(H):
        for x in range(W):
            ch = t.t[y][x]
            terrain[y][x] = '=' if ch == '=' else ('*' if ch == '*' else '.')
    for cells, horiz in BRIDGES:
        for (x, y) in cells:
            terrain[y][x] = '+'
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    data = {
        'id': 'skysteps',
        'name': 'The Skysteps',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': old.get('music', 'windline_ridge'),
        'ambience': old.get('ambience', 'wind'),
        'ground': 'res://assets/overworld/route1_destinations/skysteps_ground.png',
        'above': 'res://assets/overworld/route1_destinations/skysteps_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'skystep_haven', 'spawn': 'from_skysteps', 'quiet': True} for x in (7, 8)],
        'spawns': {'entrance': [7, 31, 'up']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()],
        'npcs': old.get('npcs') or default_npcs(),
        'overlays': [{'texture': 'res://assets/overworld/route1_destinations/skysteps_rift.png', 'x': RIFT_AT[0], 'y': RIFT_AT[1],
                      'hide_if': 'rift_warden_defeated', 'pulse': True},
                     {'texture': 'res://assets/overworld/route1_destinations/skysteps_rift_scar.png', 'x': RIFT_AT[0], 'y': RIFT_AT[1],
                      'show_if': 'rift_warden_defeated'}],
        'pickups': [{'id': 'skysteps_star_salve', 'x': PRIZE[0], 'y': PRIZE[1], 'item': 'star_salve',
                     'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
                     'lines': ['A Star Salve was wedged in a crack on the lonely island, out of the wind.']}],
    }
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def default_npcs():
    return [
        {'id': 'skysteps_rook', 'sprite': 'route1_kenji', 'x': 20, 'y': 21, 'facing': 'down', 'move': 'still',
         'event': 'route_battle', 'encounter': 'skysteps_rook', 'level': 16, 'flag': 'skysteps_rook_won', 'background': 'skysteps'},
        {'id': 'skysteps_ines', 'sprite': 'route1_mara', 'x': 9, 'y': 17, 'facing': 'right', 'move': 'still',
         'event': 'route_battle', 'encounter': 'skysteps_ines', 'level': 17, 'flag': 'skysteps_ines_won', 'background': 'skysteps'},
        {'id': 'skysteps_rift_warden', 'sprite_path': 'res://assets/battle/sheets/rift_warden.png', 'actor_kind': 'hero',
         'x': WARDEN[0], 'y': WARDEN[1], 'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'rift_warden',
         'level': 20, 'flag': 'rift_warden_defeated', 'hide_if': 'rift_warden_defeated', 'background': 'skysteps', 'music': 'boss'},
        {'id': 'skysteps_jun', 'sprite': 'rival_jun', 'x': 22, 'y': 7, 'facing': 'up', 'move': 'still',
         'show_if': 'rift_warden_defeated'},
    ]


if __name__ == '__main__':
    main()
