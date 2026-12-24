"""The Mirror Grove (Chapter 4): the Lantern Warden's lair, south of Lanternwick past the fog wall.

  mirror_grove_maze  Floor 1, the Fog Maze (36 x 30). Dark: only your lamp lights the way, and its oil runs down as you
                     walk (about 60 steps). Hanging lanterns along the way: light one and your lamp is full again; run
                     dry and you feel your way back to the last lantern you lit (never the floor's start). Blue wisps
                     hang over dead ends. Fog Hermit Ivo (Lv 31). Steps down at the far end.

    python tools/chapter4_kit.py
    python tools/make_mirror_grove.py

Writes data/maps/mirror_grove_maze.json (keeps hand edits to people), its pictures in assets/overworld/chapter4/, the
maze's dark-map settings in data/maps/map_glows.json, and tools/preview/mirror_grove_maze.png.
"""
import json
import os
import random
from collections import deque

from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import chapter4_kit as kit
from make_mire_path import stand
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
KIT = 'res://assets/overworld/kit/chapter4/props/'
ART = 'res://assets/overworld/chapter4/'
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
GLOWS = os.path.join(ROOT, 'data', 'maps', 'map_glows.json')

MW, MH = 36, 30
CI, CJ = 11, 9                       # maze cells across and down (each a 2 x 2 corridor, walls 1 tile)
ENTRY_I, EXIT_I = 5, 5               # the maze cell column of the way in (bottom) and the steps down (top)
OIL = 60
SPIRIT_CELL = (1 + 3 * ENTRY_I - 1, MH - 3)   # beside the way in: the maze's spirit lantern (GLOW)


def cell_tiles(i, j):
    x, y = 1 + 3 * i, 1 + 3 * j
    return [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]


def carve():
    """A maze of 2-wide corridors: depth-first from the way in, with a few extra openings so it isn't a single tree."""
    r = random.Random(4417)
    seen = {(ENTRY_I, CJ - 1)}
    stack = [(ENTRY_I, CJ - 1)]
    opened = set()
    while stack:
        i, j = stack[-1]
        nbrs = [(i + di, j + dj) for (di, dj) in ((1, 0), (-1, 0), (0, 1), (0, -1))
                if 0 <= i + di < CI and 0 <= j + dj < CJ and (i + di, j + dj) not in seen]
        if not nbrs:
            stack.pop()
            continue
        n = r.choice(nbrs)
        opened.add(frozenset([(i, j), n]))
        seen.add(n)
        stack.append(n)
    for _ in range(8):                                   # a few loops
        i, j = r.randrange(CI - 1), r.randrange(CJ - 1)
        n = (i + 1, j) if r.random() < 0.5 else (i, j + 1)
        opened.add(frozenset([(i, j), n]))
    return opened


def floor_cells(opened):
    f = set()
    for i in range(CI):
        for j in range(CJ):
            f.update(cell_tiles(i, j))
    for pair in opened:
        (a, b) = sorted(pair)
        (i, j), (k, l) = a, b
        if k == i + 1:                                   # wall column between (i, j) and (i + 1, j)
            x = 3 + 3 * i
            f.update({(x, 1 + 3 * j), (x, 2 + 3 * j)})
        else:                                            # wall row between (i, j) and (i, j + 1)
            y = 3 + 3 * j
            f.update({(1 + 3 * i, y), (2 + 3 * i, y)})
    # the way in from the bottom edge, the steps down at the top
    ex = 1 + 3 * ENTRY_I
    for y in range(3 * CJ, MH):
        f.update({(ex, y), (ex + 1, y)})
    return f


def solution(floor, start, goal):
    prev = {start: None}
    q = deque([start])
    while q:
        c = q.popleft()
        if c == goal:
            break
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + d[0], c[1] + d[1])
            if n in floor and n not in prev:
                prev[n] = c
                q.append(n)
    path, c = [], goal
    while c is not None:
        path.append(c)
        c = prev.get(c)
    return path[::-1]


def place_lamps(floor, path):
    """A lantern every ~20 steps along the way through, on a wall tile right beside the corridor (the first one a few
    steps in from the start). Facing it from `stand` lights it."""
    lamps = []
    used = set()
    k = 3
    while k < len(path):
        placed = False
        for kk in range(k, min(k + 8, len(path))):
            c = path[kk]
            for d in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                w = (c[0] + d[0], c[1] + d[1])
                if w not in floor and 0 < w[0] < MW - 1 and 0 < w[1] < MH - 1 and w not in used:
                    face = {(-1, 0): 'left', (1, 0): 'right', (0, -1): 'up', (0, 1): 'down'}[d]
                    lamps.append({'id': 'mg_lamp_%d' % len(lamps), 'x': w[0], 'y': w[1], 'stand': list(c), 'face': face})
                    used.add(w)
                    placed = True
                    break
            if placed:
                k = kk + 20
                break
        if not placed:
            k += 4
    return lamps


def dead_ends(opened):
    """Maze cells with one way out: a wisp hangs over each (the blue lights that lead you astray)."""
    out = []
    for i in range(CI):
        for j in range(CJ):
            n = sum(1 for pair in opened if (i, j) in pair)
            if n == 1 and (i, j) not in ((ENTRY_I, CJ - 1), (EXIT_I, 0)):
                x, y = cell_tiles(i, j)[0]
                out.append((x, y))
    return out


def paint(floor, lamps, wisps):
    mt.W, mt.H, mt.PW, mt.PH = MW, MH, MW * T, MH * T
    img = Image.new('RGBA', (MW * T, MH * T), hexc('141a22'))
    above = new(MW * T, MH * T)
    d = ImageDraw.Draw(img)
    floor_col = hexc('4a5660')
    for (x, y) in floor:
        r = rng('mgfloor', x, y)
        base = mix(floor_col, hexc('5a6a70'), r.random() * 0.5)
        rect(d, x * T, y * T, T, T, base)
        for _ in range(3):
            px, py = x * T + r.randint(2, 28), y * T + r.randint(2, 28)
            d.point((px, py), fill=kit.GLASS4[3] if r.random() < 0.3 else shade(base, 0.8))
        if r.random() < 0.12:                              # a sliver of fallen mirror leaf
            ellipse(d, x * T + r.randint(4, 20), y * T + r.randint(4, 22), 6, 3, kit.GLASS4[2])
    # mossy edge where the floor meets the trees
    for (x, y) in floor:
        for (dx, dy, side) in ((0, -1, 'n'), (-1, 0, 'w'), (1, 0, 'e')):
            if (x + dx, y + dy) not in floor:
                if side == 'n':
                    rect(d, x * T, y * T, T, 4, kit.MOSS[1])
                elif side == 'w':
                    rect(d, x * T, y * T, 3, T, kit.MOSS[1])
                else:
                    rect(d, x * T + T - 3, y * T, 3, T, kit.MOSS[1])
    # walls: mirror trees, standing in rows; their crowns go over people walking behind
    lamp_cells = {(l['x'], l['y']) for l in lamps} | {SPIRIT_CELL}
    for y in range(MH):
        for x in range(MW):
            if (x, y) in floor or (x, y) in lamp_cells:
                continue
            pic = kit.prop('mirror_tree_' + 'abc'[(x * 3 + y) % 3])
            pic = pic.resize((int(pic.width * 1.5), int(pic.height * 1.5)), Image.NEAREST)
            ox = rng('mgoff', x, y).randint(-4, 4)
            stand(img, above, pic, x * T + 16 + ox, (y + 1) * T + 4, y * T + 8, shadow=False)
    for l in lamps:
        stand(img, None, kit.prop('grove_lamp_unlit'), l['x'] * T + 16, (l['y'] + 1) * T, None, shadow=False)
    # the steps down, top middle
    sx = 1 + 3 * EXIT_I
    img.alpha_composite(kit.prop('stair_down'), (sx * T, 1 * T - 6))
    return img, above


def write(floor, lamps, wisps):
    path = os.path.join(ROOT, 'data', 'maps', 'mirror_grove_maze.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    blocked = [['#'] * MW for _ in range(MH)]
    for (x, y) in floor:
        blocked[y][x] = '.'
    ex = 1 + 3 * ENTRY_I
    sx = 1 + 3 * EXIT_I
    data = {
        'id': 'mirror_grove_maze', 'name': 'Mirror Grove: Fog Maze',
        'width': MW, 'height': MH, 'tile': T, 'indoor': False,
        'music': 'mirror_grove', 'music_fallback': 'sable_ink_cave', 'ambience': 'cave',
        'ground': ART + 'mirror_grove_maze_ground.png', 'above': ART + 'mirror_grove_maze_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': ['.' * MW for _ in range(MH)],
        'warps': [{'x': x, 'y': MH - 1, 'kind': 'step', 'to': 'lanternwick', 'spawn': 'from_grove', 'quiet': True}
                  for x in (ex, ex + 1)] +
                 [{'x': x, 'y': 1, 'kind': 'step', 'to': 'mirror_grove_hall', 'spawn': 'entrance', 'quiet': True}
                  for x in (sx, sx + 1)],
        'spawns': {'entrance': [ex, MH - 2, 'up'], 'from_hall': [sx, 2, 'down']},
        'signs': [],
        'glow_spots': [dict(spirit('mg_spirit_lantern', SPIRIT_CELL, 'mg_spirit_lit', 'the Fog Maze'), front=True)],   # in front of the treetops
        'npcs': old.get('npcs') or default_npcs(floor),
        'oil': {'max': OIL, 'lamps': lamps, 'start': [ex, MH - 2], 'wisps': [list(c) for c in wisps],
                'lit_texture': KIT + 'grove_lamp_lit.png', 'wisp_texture': KIT + 'wisp.png'},
    }
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def spirit(id_, cell, flag, where):
    """A spirit lantern (GLOW): light it and the Rift can bring you to this floor."""
    return {'id': id_, 'cells': [list(cell)], 'flag': flag, 'x': cell[0] * 32, 'y': (cell[1] + 1) * 32 - 48,
            'texture': KIT + 'spirit_lantern_cold.png', 'lit_texture': KIT + 'spirit_lantern_lit.png',
            'cold': ['A glass lantern on a stone post, cold and empty. The glass is warm to the touch, as if waiting.'],
            'ask': 'Light the spirit lantern with GLOW?',
            'lit': ['The Soul Stone\'s light pours into the glass. The lantern burns orange, and stays lit.',
                    '(The Rift can find ' + where + ' now: open the Town Map anywhere and travel straight here.)'],
            'done': ['The spirit lantern burns steady and orange. The Rift knows the way here now.']}


def default_npcs(floor):
    # Fog Hermit Ivo stands at a junction about halfway through
    cand = sorted(c for c in floor if 12 <= c[1] <= 16 and 8 <= c[0] <= 26
                  and sum((c[0] + dx, c[1] + dy) in floor for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 3)
    at = cand[len(cand) // 2] if cand else (17, 15)
    return [{'id': 'mg_ivo', 'sprite': 'kogane_monk', 'x': at[0], 'y': at[1], 'facing': 'down', 'move': 'still',
             'event': 'route_battle', 'encounter': 'mg_ivo', 'level': 28, 'flag': 'mg_ivo_won', 'background': 'deep_forest'}]


def write_glows():
    d = json.load(open(GLOWS, encoding='utf-8'))
    d['mirror_grove_maze'] = {'darkness': 0.92, 'player_light': {'radius': 130, 'strength': 1.0, 'color': 'ffcf8a'}, 'lights': []}
    with open(GLOWS, 'w', encoding='utf-8') as f:
        json.dump(d, f, indent='\t', ensure_ascii=False)
        f.write('\n')


def main():
    opened = carve()
    floor = floor_cells(opened)
    ex = 1 + 3 * ENTRY_I
    sx = 1 + 3 * EXIT_I
    path = solution(floor, (ex, MH - 2), (sx, 1))
    lamps = place_lamps(floor, path)
    on_path = set(path)
    wisps = [c for c in dead_ends(opened) if c not in on_path][:10]
    img, above = paint(floor, lamps, wisps)
    write(floor, lamps, wisps)
    write_glows()
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, 'mirror_grove_maze_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'mirror_grove_maze_above.png'), optimize=True)
    prev = img.copy()
    prev.alpha_composite(above)
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'mirror_grove_maze.png'))
    print('fog maze: %d floor tiles, way through %d steps, %d lanterns, %d wisps' % (len(floor), len(path), len(lamps), len(wisps)))


if __name__ == '__main__':
    main()
