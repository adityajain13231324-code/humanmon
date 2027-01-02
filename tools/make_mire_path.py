"""The Mire Path: the boardwalk route through the Lantern Marsh, from Sable Ink Cave down to Lanternwick (Chapter 4).

You come down the Drowned Stair from the gap at the back of Sable Ink Cave. Going south:
  1. Reed Camp       - Moss the reed-cutter's hut on a little island. She heals your team. "Follow gold. Never blue."
  2. the Lantern Gate - an iron lantern swinging hard across the boardwalk. STILL (the Time Stone) holds it still
  3. the reed meadow - marsh grass with wild heroes, and Reed-cutter Tam (Lv 26)
  4. the Fog Bank    - fog rolls in and out. Gold lanterns on posts mark the real way west; blue wisps drift along a
                       fake boardwalk east to a dead-end islet (a Blot ambush and an Ether)
  5. the Sunken Log  - a STEP gap east to the side path toward the Sunken Chapel
  6. Birdwatcher Ottilie (Lv 27), and a Revive Shard on an islet past a STEP gap to the west
  7. the ferry dock  - Marisol's punt, tied up
  8. Lanternwick's west gate, at the south end (the boardwalk through it leads into town)

    python tools/chapter4_kit.py         # first, if a kit piece changed
    python tools/make_mire_path.py

Writes data/maps/mire_path.json (keeps hand edits to people, music and ambience), the ground and above pictures in
assets/overworld/chapter4/, and tools/preview/mire_path.png.
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import make_town as mt
import make_route1_art as r1
import make_fork_art as fk
import chapter3_kit as k3
import chapter4_kit as kit
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = r1.ROOT
T = 32
W, H = 50, 40
MAP = os.path.join(ROOT, 'data', 'maps', 'mire_path.json')
OUT = os.path.join(ROOT, 'assets', 'overworld', 'chapter4')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'mire_path.png')
KIT = 'res://assets/overworld/kit/chapter4/props/'
ART = 'res://assets/overworld/chapter4/'

WALK = (24, 25)                    # the main boardwalk's two lanes
STAIR = [(x, y) for x in WALK for y in range(0, 4)]   # the Drowned Stair down from the cave
GATE_ROW = 13                      # the swinging Lantern Gate (STILL)
GATE = [(x, GATE_ROW) for x in WALK]
LOG_GAP = [(32, 32), (33, 32)]     # the Sunken Log (STEP) on the side path east
ISLE_GAP = [(18, 34), (19, 34)]    # the STEP gap out to the Revive Shard islet
GAPS = LOG_GAP + ISLE_GAP
WEST_GATE_ROW = 38                 # Lanternwick's west gate (shut for now)
CAMPFIRE = (21, 7)
HUT = (27, 4, 3, 2)                # x, y, w, h of the hut's blocked cells
BASKET = (22, 6)
GRASS = [[10, 17, 7, 4], [31, 16, 7, 4], [17, 19, 5, 3]]
SIGNS = {'mire_camp_sign': (22, 9), 'mire_fog_sign': (23, 21), 'mire_chapel_sign': (31, 31),
         'mire_ferry_sign': (27, 36), 'mire_gate_sign': (22, 37)}
PICKUPS = [('mire_ether', (38, 29), 'ether', 'An Ether, stuck in the reeds at the end of the blue boardwalk.'),
           ('mire_revive_shard', (15, 34), 'revive_shard', 'A Revive Shard, wrapped in a fisherman\'s oilcloth.'),
           ('mire_potion', (9, 20), 'big_potion', 'A Big Potion, left on a stump by a reed-cutter.')]
GOLD_POSTS = [(23, 22), (20, 23), (15, 23), (11, 24), (14, 27), (11, 29), (16, 32), (21, 32), (26, 29)]
WISPS = [(27, 23), (31, 26), (35, 23), (38, 26), (34, 30)]
FOG = [3, 22, 44, 10]              # x, y, w, h (cells) the fog rolls over


def land_cells():
    """Solid ground: the cliff top, the Reed Camp island, the reed meadow and the little islets."""
    land = set()
    # Reed Camp island (a rounded patch)
    for y in range(4, 11):
        for x in range(16, 35):
            if ((x - 25) / 9.5) ** 2 + ((y - 7) / 3.8) ** 2 <= 1.0:
                land.add((x, y))
    # the reed meadow
    for y in range(16, 22):
        for x in range(7, 43):
            if ((x - 24.5) / 17.5) ** 2 + ((y - 18.6) / 3.6) ** 2 <= 1.0:
                land.add((x, y))
    # the dead-end islet at the end of the blue boardwalk
    for y in range(28, 31):
        for x in range(34, 40):
            land.add((x, y))
    # the chapel side path's far bank
    for y in range(30, 35):
        for x in range(40, 46):
            if ((x - 42.5) / 3.2) ** 2 + ((y - 32) / 2.6) ** 2 <= 1.0:
                land.add((x, y))
    # the Revive Shard islet
    for y in range(33, 36):
        for x in range(14, 18):
            land.add((x, y))
    # the bank in front of Lanternwick's gate
    for y in range(35, 38):
        for x in range(19, 31):
            if ((x - 24.5) / 6) ** 2 + ((y - 36.6) / 2.0) ** 2 <= 1.0:
                land.add((x, y))
    return land


def board_cells():
    """The boardwalks (planks over the water)."""
    b = set()
    for y in range(11, 16):                     # camp -> gate -> meadow
        for x in WALK:
            b.add((x, y))
    for y in range(22, 24):                     # meadow -> the fog junction
        for x in WALK:
            b.add((x, y))
    for x in range(12, 38):                     # the junction row: west is real, east is the blue lure
        for y in (24, 25):
            b.add((x, y))
    for y in range(26, 30):                     # real way: south down the west side
        for x in (12, 13):
            b.add((x, y))
    for x in range(12, 26):                     # and back east under the fog
        for y in (30, 31):
            b.add((x, y))
    for y in range(26, 28):                     # the lure turns south to the dead-end islet
        for x in (36, 37):
            b.add((x, y))
    for y in range(32, 36):                     # main walk on south to the gate
        for x in WALK:
            b.add((x, y))
    for x in range(26, 32):                     # side path east to the Sunken Log
        b.add((x, 32))
    for x in range(34, 41):                     # past the log to the chapel bank
        b.add((x, 32))
    for x in range(20, 24):                     # Ottilie's lookout to the west
        b.add((x, 34))
    for x in range(26, 32):                     # the ferry dock
        b.add((x, 37))
    for y in range(WEST_GATE_ROW, H):           # through Lanternwick's gate
        for x in WALK:
            b.add((x, y))
    for c in GAPS:
        b.discard(c)
    return b


def walk_cells():
    land, board = land_cells(), board_cells()
    w = set(land) | set(board) | set(STAIR) | set(GAPS) | set(GATE)
    hx, hy, hw, hh = HUT
    for x in range(hx, hx + hw):
        for y in range(hy, hy + hh):
            w.discard((x, y))
    w.discard(CAMPFIRE)
    w.discard(BASKET)
    for c in SIGNS.values():
        w.discard(c)
    return w


def cliff_cells():
    return {(x, y) for y in range(0, 4) for x in range(W) if (x, y) not in STAIR}


def build():
    land, board = land_cells(), board_cells()
    mt.W, mt.H, mt.PW, mt.PH = W, H, W * T, H * T
    # the marsh's own colours: black-green water, olive grass, muddy banks, old grey planks
    mt.P.update(
        grass=hexc('6a8a4a'), grass_d=hexc('46623a'), grass_l=hexc('86a25e'), grass_hi=hexc('a8bc7c'), meadow=hexc('5e7e44'),
        tall=hexc('5c7a3c'), tall_d=hexc('3a5228'), tall_l=hexc('86a052'),
        water=hexc('22352e'), water_d=hexc('172520'), water_l=hexc('3e5a4c'), foam=hexc('5e7a68'), bank=hexc('6a5a3e'),
        plank=hexc('7a6a52'), plank_d=hexc('4a3e30'), plank_l=hexc('9a8a6c'),
    )
    t = mt.Town()
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if c in board or c in GAPS or c in GATE or (x in WALK and y >= WEST_GATE_ROW):
                t.t[y][x] = '+' if c not in GAPS else '~'
            elif c in land or c in STAIR or c in cliff_cells():
                t.t[y][x] = '.'
            else:
                t.t[y][x] = '~'
    for (gx, gy, gw, gh) in GRASS:
        for x in range(gx, gx + gw):
            for y in range(gy, gy + gh):
                if (x, y) in land:
                    r1.TALL.add((x, y))
    r = rng('mireflowers')
    for c in sorted(land):
        if t.t[c[1]][c[0]] == '.' and c not in r1.TALL and r.random() < 0.03:
            t.t[c[1]][c[0]] = '*'
    return t, land, board


def stand(img, above, pic, cx, bottom, above_from=None, shadow=True):
    x, y = int(cx - pic.width / 2), int(bottom - pic.height)
    if shadow:
        sh = new(img.width, img.height)
        ImageDraw.Draw(sh).ellipse([x + 4, bottom - 7, x + pic.width - 4, bottom + 5], fill=(8, 16, 12, 90))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
    img.alpha_composite(pic, (x, y))
    if above is not None and above_from is not None and above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, int(above_from) - y)), (x, y))
    return x, y


def tint_marsh(img):
    """Pulls the bright Route 1 grass and grey mountain rock toward the marsh's dim olive and wet dark stone."""
    arr = np.array(img).astype(np.float32)
    for (x, y) in r1.TALL:                        # tall grass: olive, a little darker
        a = arr[y * T:(y + 1) * T, x * T:(x + 1) * T, :3]
        g = a.mean(axis=2, keepdims=True)
        arr[y * T:(y + 1) * T, x * T:(x + 1) * T, :3] = (a * 0.45 + g * 0.35) * np.array([0.95, 1.0, 0.7])
    top = arr[:4 * T, :, :3]                      # the cliff: darker, cooler, a touch of green
    arr[:4 * T, :, :3] = top * np.array([0.55, 0.6, 0.58])
    img.paste(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA'))
    d = ImageDraw.Draw(img)
    for x in range(0, W * T, 3):                  # moss hanging over the cliff's lip into the water
        r = rng('cliffmoss', x)
        ln = r.randint(2, 10)
        vline(d, x, 4 * T - 2, ln, kit.MOSS[2] if r.random() < 0.6 else kit.MOSS[1])


def paint_water_life(img, land, board):
    """Lily pads and slow ripples on the open water, darker water under the fog bank."""
    d = ImageDraw.Draw(img)
    walk = land | board | set(GAPS)
    for y in range(4, H):
        for x in range(W):
            c = (x, y)
            if c in walk or c in STAIR:
                continue
            r = rng('mwater', x, y)
            roll = r.random()
            if roll < 0.08:
                img.alpha_composite(kit.prop('lily_' + 'abc'[r.randint(0, 2)]), (x * T, y * T))
            elif roll < 0.2:
                px, py = x * T + r.randint(2, 18), y * T + r.randint(6, 26)
                hline(d, px, py, 10, kit.BOG[3])
                hline(d, px + 3, py + 1, 6, kit.BOG[1])
    # black water under the fog bank: the marsh is deepest there
    fx, fy, fw, fh = FOG
    lay = new(img.width, img.height)
    ld = ImageDraw.Draw(lay)
    for y in range(fy, fy + fh):
        for x in range(fx, fx + fw):
            if (x, y) not in walk:
                ld.rectangle([x * T, y * T, x * T + T - 1, y * T + T - 1], fill=(6, 12, 10, 80))
    # a wide blur so the deep water fades in, instead of a dark box with straight edges (2027-01-02)
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(26)))


def paint_board_rails(img, board):
    """Rope rails on stubby posts along the boardwalk edges that face open water (only every other cell, so the
    walk reads as planks, not a fence)."""
    d = ImageDraw.Draw(img)
    for (x, y) in sorted(board):
        for (dx, dy) in ((-1, 0), (1, 0)):
            n = (x + dx, y)
            if n in board or n in GAPS or n in GATE:
                continue
            if (y % 2) == 0:
                px = x * T + (1 if dx < 0 else T - 5)
                rect(d, px, y * T + 6, 4, 12, kit.INK)
                rect(d, px + 1, y * T + 6, 2, 11, kit.OLDWOOD[2])


def paint_stair(img, above):
    """The Drowned Stair: worn stone steps cut down the cliff from the cave gap, slick with moss near the water."""
    d = ImageDraw.Draw(img)
    x0, x1 = WALK[0] * T, (WALK[-1] + 1) * T
    rect(d, x0 - 6, 0, x1 - x0 + 12, 4 * T, k3.GRANITE[1])
    for k in range(10):
        y = k * 12 + 4
        col = mix(k3.GRANITE[3], kit.MOSS[3], min(1.0, k / 12))
        rect(d, x0 - 2, y, x1 - x0 + 4, 10, kit.INK)
        rect(d, x0 - 1, y, x1 - x0 + 2, 8, col)
        hline(d, x0, y, x1 - x0, shade(col, 1.15))
    for side in (x0 - 10, x1 + 2):               # rough rock walls either side of the stair
        for y in range(0, 4 * T, 8):
            rr = rng('stairwall', side, y)
            ellipse(d, side + rr.randint(-2, 2), y, 10, 10, k3.GRANITE[0])
            ellipse(d, side + rr.randint(-2, 2), y, 8, 7, k3.GRANITE[2])
    # the dark mouth of the cave passage at the very top
    rect(d, x0 + 4, 0, x1 - x0 - 8, 6, hexc('0c0a12'))


def paint_camp(img, above):
    hx, hy, hw, hh = HUT
    stand(img, above, kit.prop('reed_hut'), (hx + hw / 2) * T, (hy + hh) * T + 6, (hy + 1) * T)
    stand(img, None, k3.prop('campfire'), CAMPFIRE[0] * T + 16, (CAMPFIRE[1] + 1) * T, None)
    stand(img, None, kit.prop('heal_basket'), BASKET[0] * T + 16, (BASKET[1] + 1) * T - 2, None, shadow=False)
    for (k, (x, y)) in enumerate(((17, 6), (33, 7), (18, 9), (31, 9))):
        stand(img, above, kit.prop('reeds_' + 'abc'[k % 3]), x * T + 16, (y + 1) * T, y * T + 10, shadow=False)


def paint_decor(img, above, land, board):
    """Dead trees and reed clumps standing in the water, kept off every walkable cell."""
    walk = land | board | set(GAPS) | set(STAIR) | set(GATE)
    taken = set()
    trees = [(5, 6), (40, 5), (44, 12), (3, 13), (8, 27), (44, 22), (30, 34), (4, 36), (40, 37), (17, 12), (34, 12)]
    for (x, y) in trees:
        cells = {(x + dx, y + dy) for dx in (0, 1) for dy in (0, 1)}
        if cells & walk:
            continue
        taken |= cells
        stand(img, above, kit.prop('dead_tree_' + 'ab'[(x + y) % 2]), (x + 1) * T, (y + 2) * T - 4, y * T + 30)
    for y in range(4, H):
        for x in range(W):
            c = (x, y)
            if c in walk or c in taken:
                continue
            near = any((x + dx, y + dy) in walk for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            r = rng('mreeds', x, y).random()
            if (near and r < 0.22) or (not near and r < 0.05):
                stand(img, above, kit.prop('reeds_' + 'abc'[(x * 7 + y) % 3]), x * T + 16, (y + 1) * T - 2,
                      y * T + 12, shadow=False)


def paint_posts(img, above):
    for (x, y) in GOLD_POSTS:
        stand(img, above, kit.prop('gold_post'), x * T + 16, (y + 1) * T - 2, y * T + 8)


def paint_gaps(img):
    """The two STEP gaps: the Sunken Log (rotted through in the middle) and the open water to the shard islet."""
    d = ImageDraw.Draw(img)
    lx, ly = LOG_GAP[0]
    img.alpha_composite(kit.prop('sunken_log'), (lx * T - 6, ly * T + 4))
    for (x, y) in GAPS:                           # broken plank ends hanging into the water on each side
        for side in (-1, 1):
            n = (x + side, y)
            if n in GAPS:
                continue
            ex = x * T if side < 0 else x * T + T
            for k in range(3):
                d.line([(ex, y * T + 8 + k * 8), (ex + side * -6, y * T + 12 + k * 8)], fill=kit.OLDWOOD[1], width=3)


def paint_ferry(img, above):
    stand(img, above, kit.prop('ferry_boat'), 33 * T + 20, 38 * T + 2, 37 * T, shadow=False)


def paint_gate(img, above):
    stand(img, above, kit.prop('west_gate_open'), (WALK[0] + 1) * T, (WEST_GATE_ROW + 1) * T + 4,
          WEST_GATE_ROW * T + 20, shadow=False)


def paint_chapel_bank(img, above):
    """The far bank where the chapel path leaves the map: a crooked stone arch, half sunk, and drowned flowers."""
    d = ImageDraw.Draw(img)
    ax, ay = 44 * T + 4, 29 * T
    for (px, ph) in ((ax, 46), (ax + 38, 40)):
        rect(d, px, ay + 30 - ph + 40, 10, ph, kit.INK)
        rect(d, px + 1, ay + 31 - ph + 40, 8, ph - 2, k3.GRANITE[2])
        vline(d, px + 2, ay + 31 - ph + 40, ph - 2, k3.GRANITE[3])
    d.arc([ax, ay + 18, ax + 48, ay + 62], 180, 350, fill=k3.GRANITE[2], width=6)
    for k in range(6):
        fx, fy = 41 * T + k * 13, 34 * T + (k % 2) * 6
        ellipse(d, fx, fy, 6, 5, hexc('d8b0e0'))
        d.point((fx + 3, fy + 2), fill=kit.GOLD[4])


def still_things():
    """The Lantern Gate's moving lantern (StillThings): blocks both lanes of row GATE_ROW while it swings."""
    return [{'id': 'mire_lantern_gate', 'cells': [list(c) for c in GATE],
             'texture': KIT + 'lantern_gate.png', 'frames': 8, 'fps': 7,
             'x': (WALK[0] - 1) * T, 'y': (GATE_ROW + 1) * T - 112, 'freeze': 4,
             'look': 'A heavy iron lantern swings across the boardwalk on a chain, fast enough to knock you into the water.'}]


def write_map():
    walk = walk_cells()
    land, board = land_cells(), board_cells()
    blocked = [['#'] * W for _ in range(H)]
    terrain = [['~'] * W for _ in range(H)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    for y in range(H):
        for x in range(W):
            c = (x, y)
            if c in board or c in GATE or c in GAPS:
                terrain[y][x] = '+'
            elif c in land or c in STAIR:
                terrain[y][x] = '.'
            elif y < 4:
                terrain[y][x] = '.'
    for (gx, gy, gw, gh) in GRASS:
        for x in range(gx, gx + gw):
            for y in range(gy, gy + gh):
                if (x, y) in land and (x, y) in walk:
                    terrain[y][x] = ','
    old = json.load(open(MAP, encoding='utf-8')) if os.path.exists(MAP) else {}
    data = {
        'id': 'mire_path',
        'name': 'Mire Path',
        'width': W, 'height': H, 'tile': T, 'indoor': False,
        'music': 'mire_path', 'music_fallback': 'windline_ridge', 'ambience': 'river',
        'ground': ART + 'mire_path_ground.png',
        'above': ART + 'mire_path_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [{'x': x, 'y': 0, 'kind': 'step', 'to': 'sable_ink_cave', 'spawn': 'from_mire', 'quiet': True}
                  for x in WALK] +
                 [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'lanternwick', 'spawn': 'from_mire', 'quiet': True}
                  for x in WALK],
        'spawns': {'entrance': [24, 1, 'down'], 'from_cave': [24, 1, 'down'], 'from_lanternwick': [24, 38, 'up']},
        'signs': [{'id': k, 'cells': [list(v)]} for k, v in SIGNS.items()],
        'npcs': old.get('npcs') or default_npcs(),
        'step_gaps': [{'id': 'mire_sunken_log', 'cells': [list(c) for c in LOG_GAP]},
                      {'id': 'mire_shard_isle', 'cells': [list(c) for c in ISLE_GAP]}],
        'still_things': still_things(),
        'fog': {'rect': FOG, 'period': 40, 'clear': 4, 'posts': [list(c) for c in GOLD_POSTS],
                'wisps': [list(c) for c in WISPS], 'texture': 'res://assets/overworld/field/mire_fog.png',
                'wisp_texture': KIT + 'wisp.png'},
        'overlays': [],
        'pickups': [{'id': pid, 'x': c[0], 'y': c[1], 'item': item,
                     'texture': 'res://assets/overworld/route1/pickup_small_potion_32x32.png', 'lines': [line]}
                    for (pid, c, item, line) in PICKUPS],
    }
    for k in ('music', 'music_fallback', 'ambience', 'music_after'):
        if k in old:
            data[k] = old[k]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    return data


def default_npcs():
    return [
        {'id': 'mire_moss', 'sprite': 'lady', 'x': 25, 'y': 7, 'facing': 'down', 'move': 'still'},
        {'id': 'mire_tam', 'sprite': 'route1_worker', 'x': 28, 'y': 18, 'facing': 'left', 'move': 'still',
         'event': 'route_battle', 'encounter': 'mire_tam', 'level': 26, 'flag': 'mire_tam_won', 'background': 'deep_forest'},
        {'id': 'mire_wisp_blot', 'sprite_path': 'res://assets/battle/sheets/scrawl_blot.png', 'actor_kind': 'hero',
         'x': 36, 'y': 28, 'facing': 'up', 'move': 'still', 'event': 'route_battle', 'encounter': 'mire_wisp_blot',
         'level': 26, 'flag': 'mire_wisp_blot_won', 'hide_if': 'mire_wisp_blot_won', 'background': 'deep_forest'},
        {'id': 'mire_ottilie', 'sprite': 'kogane_traveller', 'x': 22, 'y': 34, 'facing': 'right', 'move': 'still',
         'event': 'route_battle', 'encounter': 'mire_ottilie', 'level': 25, 'flag': 'mire_ottilie_won',
         'background': 'deep_forest'},
        {'id': 'mire_frog_kid', 'sprite': 'kid', 'x': 20, 'y': 18, 'facing': 'down', 'move': 'wander', 'radius': 2},
    ]


def main():
    t, land, board = build()
    ground = mt.draw_ground(t)
    r1.paint_meadow(ground, t)
    r1.paint_tall_grass(ground)
    fk.paint_cliffs(ground, cliff_cells(), 'rock')
    tint_marsh(ground)
    above = new(W * T, H * T)
    paint_water_life(ground, land, board)
    paint_board_rails(ground, board)
    paint_stair(ground, above)
    paint_gaps(ground)
    paint_camp(ground, above)
    paint_decor(ground, above, land, board)
    paint_posts(ground, above)
    paint_ferry(ground, above)
    paint_gate(ground, above)
    paint_chapel_bank(ground, above)
    write_map()
    os.makedirs(OUT, exist_ok=True)
    ground.save(os.path.join(OUT, 'mire_path_ground.png'), optimize=True)
    above.save(os.path.join(OUT, 'mire_path_above.png'), optimize=True)
    prev = ground.copy()
    prev.alpha_composite(above)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    prev.save(PREVIEW)
    r1.TALL.clear()
    print('mire path drawn:', len(walk_cells()), 'walkable cells')


if __name__ == '__main__':
    main()
