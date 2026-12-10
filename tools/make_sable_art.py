"""Sable Ink Cave redrawn as crisp pixel art (a handheld-RPG style cave in the project's own palette).

Laid out from the cave's walk grid in data/maps/sable_ink_cave.json: every walkable cell is cave floor, and the walls,
the ink pool and the dark beyond are drawn on blocked cells, so nothing about walking changes.

    python tools/make_sable_art.py

Writes:
  assets/overworld/route1_destinations/sable_ink_cave_ground.png
  tools/preview/sable_full.png (+ _1x)
"""
import json
import math
import os
from collections import deque

import numpy as np
from PIL import Image, ImageDraw

import make_town as mt
import make_route1_art as r1
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
MAP = os.path.join(ROOT, 'data', 'maps', 'sable_ink_cave.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
T = 32

VOID = hexc('17151f')
FLOOR, FLOOR_D, FLOOR_L = hexc('7e7c8a'), hexc('64626f'), hexc('9a98a6')
ROCK, ROCK_D, ROCK_L = hexc('56525f'), hexc('3c3946'), hexc('716d7c')
FACE, FACE_D, FACE_L = hexc('4a4655'), hexc('302d3a'), hexc('686476')
INK, INK_D, INK_L = hexc('2a2650'), hexc('1c1a3a'), hexc('474088')
CRYSTAL, CRYSTAL_L = hexc('8a5ad8'), hexc('c8a8f8')
VEIN, VEIN_L = hexc('7a4ab8'), hexc('c09af0')
PUDDLE, PUDDLE_L = hexc('5c6a86'), hexc('a8b8d4')

INK_BOX = (range(9, 21), range(18, 26))       # the big ink pool in the lower chamber
ARENA = (7.5, 8.5, 3.1)                         # the Ink Warden's chamber: a ring stained into the floor
EXIT = (35, 23)
CAIRN = (25, 22)
ETCHING = (17, 6)
SHAFTS = ((26, 12), (14, 16))                  # floor cells lit from a crack above


def load():
    m = json.load(open(MAP, encoding='utf-8'))
    W, H = m['width'], m['height']
    floor = {(x, y) for y in range(H) for x in range(W) if m['blocked'][y][x] == '.'}
    dist = {c: 0 for c in floor}
    q = deque(floor)
    while q:
        x, y = q.popleft()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                n = (x + dx, y + dy)
                if 0 <= n[0] < W and 0 <= n[1] < H and n not in dist:
                    dist[n] = dist[(x, y)] + 1
                    q.append(n)
    return m, W, H, floor, dist


def paint(img, W, H, floor, dist):
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, W * T, H * T, VOID)
    ink = {c for c in dist if dist[c] > 0 and c[0] in INK_BOX[0] and c[1] in INK_BOX[1]}
    rock = {c for c in dist if 0 < dist[c] <= 3 and c not in ink}
    # ---- rock tops: lumpy stone, fading into the dark further from the floor
    for (x, y) in rock:
        x0, y0 = x * T, y * T
        k = 1
        near = min(abs(x - 14.5) / 9.0 + abs(y - 22.0) / 6.0, 1.0)  # 0 at the ink pool, 1 far away
        base = mix(mix(ROCK, INK, 0.28 * (1 - near)), ROCK_L if rng('stone', x, y).random() < 0.5 else ROCK_D, 0.08)
        rect(d, x0, y0, T, T, base)
        r = rng('srock', x, y)
        for _ in range(3):
            px, py = x0 + r.randint(0, 22), y0 + r.randint(0, 22)
            w = r.randint(7, 12)
            ellipse(d, px, py + 2, w, w - 2, mix(base, VOID, 0.35))
            ellipse(d, px, py, w, w - 3, mix(base, ROCK_L, 0.35 if k == 1 else 0.15))
    # soften the rock's outer edge into the dark
    m = np.zeros((H, W), bool)
    for (x, y) in rock | ink | floor:
        m[y, x] = True
    mask = mt.to_px(m, 6)
    edge = mask & ~mt.morph(mask, 3, False)
    arr = np.array(img)
    arr[~mask] = VOID
    arr[edge] = mix(ROCK_D, VOID, 0.4)
    img.paste(Image.fromarray(arr, 'RGBA'))
    d = ImageDraw.Draw(img)
    # ---- floor: rounded outline, a dark seam where it meets the walls, then texture
    fm = np.zeros((H, W), bool)
    for (x, y) in floor:
        fm[y, x] = True
    fmask = mt.to_px(fm, 5)
    seam = fmask & ~mt.morph(fmask, 3, False)
    arr = np.array(img)
    arr[fmask] = FLOOR
    arr[seam] = FLOOR_D
    img.paste(Image.fromarray(arr, 'RGBA'))
    d = ImageDraw.Draw(img)
    for (x, y) in floor:
        x0, y0 = x * T, y * T
        r = rng('sfloor', x, y)
        if r.random() < 0.3:                                     # a slightly darker patch of floor
            w, h = r.randint(12, 22), r.randint(8, 12)
            ellipse(d, x0 + r.randint(0, T - w), y0 + r.randint(0, T - h), w, h, mix(FLOOR, FLOOR_D, 0.4))
        for _ in range(r.randint(1, 3)):
            px, py = x0 + r.randint(4, 24), y0 + r.randint(4, 24)
            roll = r.random()
            if roll < 0.4:                                       # pebble
                ellipse(d, px, py + 1, 5, 4, FLOOR_D)
                ellipse(d, px, py, 5, 3, FLOOR_L)
            elif roll < 0.7:                                     # hairline crack
                d.line([(px, py), (px + r.randint(3, 6), py + r.randint(-2, 3))], fill=FLOOR_D)
            else:                                                # speck
                d.point((px, py), fill=FLOOR_L)
        if r.random() < 0.06 and (x, y) != EXIT:                 # a drip of ink on the floor
            px, py = x0 + r.randint(6, 18), y0 + r.randint(8, 20)
            ellipse(d, px, py, 9, 5, INK_D)
            ellipse(d, px + 2, py + 1, 4, 2, INK_L)
    # ---- walls: a tall stone face wherever rock rises above the floor to the south of it
    for (x, y) in rock:
        x0, y0 = x * T, y * T
        if (x, y + 1) in floor:
            top = y0 - 14 if (x, y - 1) in rock else y0 + 2       # a tall face: about a tile and a half
            rect(d, x0, top, T, y0 + T - top, FACE)
            for k in range(0, T, 8):                              # vertical ridges of rock
                rr = rng('sface', x, y, k)
                off = rr.randint(0, 2)
                rect(d, x0 + k + off, top + 4 + rr.randint(0, 5), 3, y0 + T - top - 10, FACE_L)
                vline(d, x0 + k + off + 3, top + 6 + rr.randint(0, 5), y0 + T - top - 12, FACE_D)
                if rr.random() < 0.5:
                    hline(d, x0 + k, top + 12 + rr.randint(0, 14), 6, FACE_D)
            rv = rng('svein', x, y)
            if rv.random() < 0.30:                                # a purple ink vein seeping down the rock
                vx, vy = x0 + rv.randint(4, 24), top + rv.randint(4, 10)
                for _ in range(rv.randint(4, 7)):
                    nx, ny = vx + rv.randint(-3, 3), vy + rv.randint(3, 6)
                    d.line([(vx, vy), (nx, ny)], fill=VEIN, width=2)
                    d.point((vx, vy), fill=VEIN_L)
                    vx, vy = nx, min(ny, y0 + T - 6)
            hline(d, x0, top, T, ROCK_L)
            hline(d, x0, top + 1, T, FACE_L)
            rect(d, x0, y0 + T - 4, T, 4, FACE_D)
        if (x, y - 1) in floor:                                  # rock below the floor: a lit lip
            hline(d, x0, y0, T, ROCK_L)
            hline(d, x0, y0 + 1, T, mix(ROCK_L, ROCK, 0.5))
        if (x - 1, y) in floor:
            vline(d, x0, y0, T, ROCK_L)
        if (x + 1, y) in floor:
            vline(d, x0 + T - 1, y0, T, ROCK_D)
    # ---- the ink pool: deep and still, with a rim of wet stone
    im = np.zeros((H, W), bool)
    for (x, y) in ink:
        im[y, x] = True
    imask = mt.to_px(im, 12)
    rim = imask & ~mt.morph(imask, 3, False)
    inner = mt.morph(imask, 8, False)
    arr = np.array(img)
    arr[imask] = INK
    arr[inner] = INK_D
    arr[rim] = ROCK_D
    img.paste(Image.fromarray(arr, 'RGBA'))
    d = ImageDraw.Draw(img)
    for (x, y) in ink:
        r = rng('sink', x, y)
        for _ in range(2):
            px, py = x * T + r.randint(2, 20), y * T + r.randint(4, 26)
            if inner[min(py, H * T - 1), min(px + 8, W * T - 1)] and inner[py, px]:
                hline(d, px, py, 8, INK_L)
                hline(d, px + 2, py + 1, 4, INK)
    return rock, ink


def paint_decor(img, W, H, floor, rock, dist):
    d = ImageDraw.Draw(img)
    # the arena ring in the Warden's chamber
    cx, cy, R = ARENA[0] * T, ARENA[1] * T, ARENA[2] * T
    for a in range(0, 360, 3):
        t = math.radians(a)
        for rr in (R, R - 4):
            px, py = int(cx + math.cos(t) * rr), int(cy + math.sin(t) * rr * 0.8)
            if (px // T, py // T) in floor:
                rect(d, px, py, 3, 2, INK_D if rr == R else mix(INK, FLOOR, 0.4))
    # stalagmites and crystals on rock beside the floor (never on the wall faces, never at the exit)
    crystals = []
    for (x, y) in sorted(rock):
        if dist[(x, y)] != 1 or (x, y + 1) in floor or abs(x - EXIT[0]) + abs(y - EXIT[1]) < 3:
            continue
        r = rng('sdeco', x, y)
        x0, y0 = x * T, y * T
        roll = r.random()
        if roll < 0.24:
            for (ox, h, w) in ((8, 20, 9), (17, 13, 7)):
                d.polygon([(x0 + ox - w // 2, y0 + 28), (x0 + ox, y0 + 28 - h), (x0 + ox + w // 2, y0 + 28)], fill=FACE)
                d.line([(x0 + ox, y0 + 28 - h), (x0 + ox - w // 2, y0 + 28)], fill=ROCK_L)
            hline(d, x0 + 2, y0 + 28, 24, FACE_D)
        elif roll < 0.38:
            crystals.append((x0 + 16, y0 + 18))
            for (ox, h) in ((10, 14), (16, 18), (21, 11)):
                d.polygon([(x0 + ox - 3, y0 + 26), (x0 + ox, y0 + 26 - h), (x0 + ox + 3, y0 + 26)], fill=CRYSTAL)
                vline(d, x0 + ox - 1, y0 + 26 - h + 4, h - 6, CRYSTAL_L)
            hline(d, x0 + 6, y0 + 26, 20, FACE_D)
    # the cairn (a readable stack of stones)
    x0, y0 = CAIRN[0] * T, CAIRN[1] * T
    ellipse(d, x0 + 3, y0 + 24, 26, 8, FACE_D)
    for (ox, oy, w, h) in ((4, 18, 24, 10), (7, 10, 18, 9), (10, 3, 12, 8)):
        ellipse(d, x0 + ox, y0 + oy + 1, w, h, FACE_D)
        ellipse(d, x0 + ox, y0 + oy, w, h - 1, ROCK_L)
        hline(d, x0 + ox + 3, y0 + oy + 2, w - 8, mix(ROCK_L, FLOOR_L, 0.6))
    # the etching on the wall: a carved ring with a faint glow
    ex, ey = ETCHING[0] * T + T // 2, ETCHING[1] * T + 16
    d.ellipse([ex - 11, ey - 11, ex + 11, ey + 11], outline=hexc('7fb8c8'), width=2)
    d.ellipse([ex - 6, ey - 6, ex + 6, ey + 6], outline=hexc('5a8a9a'), width=1)
    d.line([(ex - 11, ey), (ex + 11, ey)], fill=hexc('5a8a9a'))
    # still water: a few flat puddles on open floor (walkable, just shiny)
    for (x, y) in sorted(floor):
        r = rng('spuddle', x, y)
        if r.random() < 0.05 and abs(x - EXIT[0]) + abs(y - EXIT[1]) > 3 and (x, y) != CAIRN:
            px, py = x * T + r.randint(4, 12), y * T + r.randint(8, 16)
            w, h = r.randint(14, 20), r.randint(6, 9)
            ellipse(d, px, py + 1, w, h, FLOOR_D)
            ellipse(d, px, py, w, h - 1, PUDDLE)
            hline(d, px + 3, py + 2, w // 3, PUDDLE_L)
            d.point((px + w - 5, py + h - 4), fill=PUDDLE_L)
    glow = new(W * T, H * T)
    gd = ImageDraw.Draw(glow)
    # crystals give off a soft violet light
    for (gx, gy) in crystals:
        for k in range(6, 0, -1):
            rad = k * 7
            gd.ellipse([gx - rad, gy - rad * 0.7, gx + rad, gy + rad * 0.7], fill=(170, 120, 255, 11))
    # two shafts of pale light from cracks in the ceiling
    for (sx, sy) in SHAFTS:
        if (sx, sy) not in floor:
            continue
        bx, by = sx * T + T // 2, sy * T + T // 2
        gd.polygon([(bx - 30, by - 150), (bx - 6, by - 150), (bx + 26, by + 6), (bx - 18, by + 6)], fill=(220, 230, 255, 26))
        gd.polygon([(bx - 24, by - 150), (bx - 12, by - 150), (bx + 14, by + 4), (bx - 8, by + 4)], fill=(235, 240, 255, 22))
        gd.ellipse([bx - 24, by - 6, bx + 26, by + 12], fill=(225, 232, 255, 40))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    # daylight spilling in from the exit to the fork
    glow = new(W * T, H * T)
    gd = ImageDraw.Draw(glow)
    gx, gy = EXIT[0] * T + T, EXIT[1] * T + T // 2
    for k in range(10, 0, -1):
        rad = k * 13
        gd.ellipse([gx - rad, gy - rad * 0.55, gx + rad, gy + rad * 0.55], fill=(255, 222, 150, 16))
    gd.rectangle([EXIT[0] * T + 22, EXIT[1] * T - 4, EXIT[0] * T + T, EXIT[1] * T + T + 2], fill=(255, 246, 214, 170))
    img.alpha_composite(glow)


def main():
    m, W, H, floor, dist = load()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    img = new(W * T, H * T)
    rock, ink = paint(img, W, H, floor, dist)
    paint_decor(img, W, H, floor, rock, dist)
    img.save(os.path.join(OUT, 'sable_ink_cave_ground.png'), optimize=True)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(os.path.join(ROOT, 'tools', 'preview', 'sable_full.png'))
    img.save(os.path.join(ROOT, 'tools', 'preview', 'sable_full_1x.png'))
    print('sable redrawn:', len(floor), 'floor cells,', len(rock), 'rock,', len(ink), 'ink')


if __name__ == '__main__':
    main()
