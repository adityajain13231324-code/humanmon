"""The Mirror Grove, floor 3 (Chapter 4): the Warden's Pool (22 x 18).

A round black pool, perfectly still, ringed with pale stone, under silver mirror trees. A lantern altar stands at the
north edge; the Lantern Warden waits beside it, holding its lantern over the water. Once it is beaten the hooded
writer's last sketch shows on the altar stone (an iron gate: Chapter 5).

    python tools/chapter4_kit.py
    python tools/make_mirror_pool.py
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter4_kit as kit
import make_route1_art as r1
from make_mire_path import stand
from pixelart import hexc, shade, mix, new, rect, hline, vline, rng

ROOT = r1.ROOT
T = 32
W, H = 22, 18
ART = 'res://assets/overworld/chapter4/'
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
POOL_C = (11.0, 9.5)           # the pool's middle, in tiles
POOL_R = (5.2, 3.6)            # its radii
ENTRY_X = (10, 11)
ALTAR = (10, 3)                # two tiles wide


def ellipse(d, cx, cy, rx, ry, c):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)


def in_pool(x, y):
    dx, dy = (x + 0.5 - POOL_C[0]) / POOL_R[0], (y + 0.5 - POOL_C[1]) / POOL_R[1]
    return dx * dx + dy * dy <= 1.0


def floor_cells():
    f = set()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            dx, dy = (x + 0.5 - 11) / 9.6, (y + 0.5 - 9.2) / 7.6
            if dx * dx + dy * dy <= 1.0:
                f.add((x, y))
    for x in ENTRY_X:
        for y in range(H - 3, H):
            f.add((x, y))
    return f


def blocked(floor):
    b = set()
    for y in range(H):
        for x in range(W):
            if (x, y) not in floor or in_pool(x, y):
                b.add((x, y))
    for x in (ALTAR[0], ALTAR[0] + 1):
        b.add((x, ALTAR[1]))
    return b


def paint(floor, block):
    img = new(W * T, H * T)
    above = new(W * T, H * T)
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, W * T, H * T, hexc('0e1018'))
    for (x, y) in floor:                          # pale stone, moss in the cracks
        r = rng('mpf', x, y)
        c = mix(hexc('4a4c58'), hexc('5c5e6a'), r.random())
        rect(d, x * T, y * T, T, T, c)
        hline(d, x * T, y * T, T, shade(c, 0.8))
        vline(d, x * T, y * T, T, shade(c, 0.85))
        if r.random() < 0.3:
            rect(d, x * T + r.randint(2, 26), y * T + r.randint(2, 26), 4, 2, kit.MOSS[1])
    # the pool: a stone rim, then black water with faint rings and the reflected lantern light
    cx, cy = POOL_C[0] * T, POOL_C[1] * T
    rx, ry = POOL_R[0] * T, POOL_R[1] * T
    ellipse(d, cx, cy, rx + 10, ry + 9, hexc('84848e'))
    ellipse(d, cx, cy, rx + 4, ry + 3, hexc('2a2c36'))
    ellipse(d, cx, cy, rx, ry, hexc('05060a'))
    for k in range(1, 5):
        d.ellipse([cx - rx * k / 5, cy - ry * k / 5, cx + rx * k / 5, cy + ry * k / 5], outline=hexc('10131e'))
    glow = new(W * T, H * T)
    ImageDraw.Draw(glow).ellipse([cx - 60, cy - 70, cx + 60, cy - 10], fill=(240, 138, 42, 50))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(16)))
    d = ImageDraw.Draw(img)
    # the lantern altar: a low stone block with an iron lantern stand
    ax, ay = ALTAR[0] * T, ALTAR[1] * T
    rect(d, ax + 2, ay + 4, 2 * T - 4, T - 4, hexc('6a6c78'))
    rect(d, ax + 2, ay + 4, 2 * T - 4, 6, hexc('9a9ca8'))
    rect(d, ax + 4, ay + T - 4, 2 * T - 8, 4, hexc('3a3c48'))
    stand(img, above, kit.prop('grove_lamp_unlit'), ax + T, ay + 6, ay - 10, shadow=False)
    # mirror trees all round the edge
    for y in range(H):
        for x in range(W):
            if (x, y) in floor:
                continue
            near = any((x + dx, y + dy) in floor for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if not near and (x + y) % 2:
                continue
            pic = kit.prop('mirror_tree_' + 'abc'[(x * 5 + y) % 3])
            pic = pic.resize((int(pic.width * 1.5), int(pic.height * 1.5)), Image.NEAREST)
            stand(img, above, pic, x * T + 16 + rng('mpo', x, y).randint(-4, 4), (y + 1) * T + 4, y * T + 8, shadow=False)
    for x in ENTRY_X:                              # the steps up to the Mirror Hall
        for y in range(H - 2, H):
            rect(d, x * T, y * T, T, T, hexc('4a4c58'))
    return img, above


def sketch():
    """The hooded writer's last sketch: an iron gate, in ink, on the altar stone (shows after the Warden)."""
    g = new(2 * T, 28)
    d = ImageDraw.Draw(g)
    ink = (30, 24, 60, 220)
    for i in range(6):
        vline(d, 10 + i * 9, 4, 22, ink)
    hline(d, 6, 6, 52, ink)
    hline(d, 6, 22, 52, ink)
    d.arc([6, -6, 58, 16], 200, 340, fill=ink)
    for i in range(6):
        d.point((12 + i * 9, 2), fill=ink)
    return g


def write(floor, block):
    path = os.path.join(ROOT, 'data', 'maps', 'mirror_grove_pool.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    rows = [''.join('#' if (x, y) in block else '.' for x in range(W)) for y in range(H)]
    data = {
        'id': 'mirror_grove_pool', 'name': "Mirror Grove: Warden's Pool",
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': 'mirror_grove', 'music_fallback': 'sable_ink_cave', 'ambience': 'cave',
        'ground': ART + 'mirror_grove_pool_ground.png', 'above': ART + 'mirror_grove_pool_above.png',
        'blocked': rows,
        'terrain': ['.' * W for _ in range(H)],
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'mirror_grove_hall', 'spawn': 'from_pool', 'quiet': True}
                  for x in ENTRY_X],
        'spawns': {'entrance': [ENTRY_X[0], H - 2, 'up']},
        'signs': [{'id': 'mp_altar', 'cells': [[ALTAR[0], ALTAR[1]], [ALTAR[0] + 1, ALTAR[1]]]}],
        'overlays': [{'texture': ART + 'mirror_pool_sketch.png', 'x': ALTAR[0] * T, 'y': ALTAR[1] * T + 6,
                      'show_if': 'lantern_warden_defeated'}],
        'npcs': old.get('npcs') or [
            {'id': 'pool_lantern_warden', 'sprite_path': 'res://assets/battle/sheets/lantern_warden.png',
             'actor_kind': 'hero', 'x': 12, 'y': 4, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'lantern_warden', 'level': 34, 'flag': 'lantern_warden_defeated',
             'hide_if': 'lantern_warden_defeated', 'background': 'warden_pool', 'music': 'lantern_warden_battle',
             'music_fallback': 'boss', 'after_scene': 'lantern_warden'}],
    }
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def main():
    floor = floor_cells()
    block = blocked(floor)
    img, above = paint(floor, block)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, 'mirror_grove_pool_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'mirror_grove_pool_above.png'), optimize=True)
    sketch().save(os.path.join(OUT, 'mirror_pool_sketch.png'), optimize=True)
    write(floor, block)
    prev = img.copy()
    prev.alpha_composite(above)
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'mirror_grove_pool.png'))
    walk = len(floor - block)
    print("warden's pool: %d walkable tiles" % walk)


if __name__ == '__main__':
    main()
