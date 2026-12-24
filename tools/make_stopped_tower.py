"""The Stopped Tower: inside the Clockspire's great clock (Chapter 3).

  stopped_tower       The Gear Hall. A tall stone hall full of the clock's machinery, every gear frozen mid-turn by ink.
                      The floor broke into the gear pit across the middle of the hall: STEP over it (the Space Stone).
                      A Tock Blot guards the far side, Guide Florian still gives the tour he started thirty years ago,
                      an ink-fake wall hides an alcove (REVEAL), and stairs climb to the Clock Room.
  stopped_tower_top   The Clock Room, right behind the great clock face. The Clock Warden stands in the brass ring.

    python tools/chapter3_kit.py          # first, if a kit piece changed
    python tools/make_stopped_tower.py

Writes data/maps/stopped_tower.json and stopped_tower_top.json (keeps the people already in them), the pictures in
assets/overworld/route1_destinations/, and previews in tools/preview/.
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import chapter3_kit as kit
from pixelart import hexc, shade, mix, new, rect, hline, vline, ellipse, rng

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 32
OUT = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations')
PREVIEW = os.path.join(ROOT, 'tools', 'preview')
VOID = hexc('120f16')
INK = kit.INK

# ------------------------------------------------------------------ the Gear Hall
HW, HH = 20, 18
HALL_FLOOR = {(x, y) for x in range(1, 19) for y in range(5, 17)}
PIT_Y = (10, 11)
PIT = {(x, y) for x in range(1, 19) for y in PIT_Y}
STEP_CELLS = [(x, y) for x in (9, 10) for y in PIT_Y]
PENDULUM = [(9, 6), (10, 6), (9, 7), (10, 7)]       # the pendulum's bob hangs here (blocked)
STAIRS = [(15, 5), (16, 5)]                          # step onto these to climb
REVEAL = (3, 7)                                      # an ink-fake wall in front of the alcove
ALCOVE = (2, 7)                                      # the hidden pickup
HALL_EXIT = [(9, 17), (10, 17)]
GEARS_BACK = [('gear_big', 150, 104), ('gear_iron', 260, 120), ('gear_mid', 420, 96), ('gear_big', 520, 110),
              ('gear_small', 340, 70), ('gear_small', 610, 70)]


def hall_walk():
    w = set(HALL_FLOOR) - PIT - set(PENDULUM)
    w |= set(STEP_CELLS)            # walkable in the file; the game blocks the gap until... never (it's STEP only)
    w |= set(HALL_EXIT)
    w.add(ALCOVE)
    w.add(REVEAL)
    # the alcove is behind the west wall: only reachable through the fake wall
    for c in [(1, 6), (1, 7), (1, 8), (2, 6), (2, 8)]:
        w.discard(c)
    w |= set(STAIRS)
    return w


def stone_wall(img, x0, y0, w, h, dark=0.0):
    d = ImageDraw.Draw(img)
    base = [mix(c, kit.SOOT[1], dark) for c in kit.GRANITE]
    rect(d, x0, y0, w, h, base[1])
    for y in range(y0, y0 + h, 12):
        off = 0 if (y // 12) % 2 == 0 else 14
        for x in range(x0 - 14 + off, x0 + w, 28):
            a, b = max(x0, x + 1), min(x0 + w - 1, x + 26)
            if b <= a:
                continue
            c = mix(base[2], base[3], rng('tw', x, y).random() * 0.5)
            d.rectangle([a, y + 1, b, y + 10], fill=c)
            d.line([(a, y + 1), (b, y + 1)], fill=shade(c, 1.12))
            d.line([(a, y + 10), (b, y + 10)], fill=base[0])


def floor(img, cells, names=('tower_a', 'tower_b')):
    for (x, y) in cells:
        img.alpha_composite(kit.tile(names[(x * 5 + y * 3) % 2]), (x * T, y * T))


def place(img, above, pic, cx, bottom, above_from=None):
    x, y = int(cx - pic.width / 2), int(bottom - pic.height)
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).ellipse([x + 4, bottom - 8, x + pic.width - 4, bottom + 4], fill=(0, 0, 0, 80))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
    img.alpha_composite(pic, (x, y))
    if above is not None and above_from is not None and above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, int(above_from) - y)), (x, y))


def ink_drips(img, x0, x1, y0, y1, seed):
    d = ImageDraw.Draw(img)
    r = rng('drip', seed)
    for _ in range(18):
        x = r.randint(x0, x1)
        y = r.randint(y0, y1)
        ln = r.randint(6, 26)
        rect(d, x, y, 3, ln, kit.k2.INK)
        ellipse(d, x - 1, y + ln - 2, 5, 5, kit.k2.INK)
        d.point((x + 1, y + 2), fill=hexc('4a3e82'))


def draw_hall():
    img = Image.new('RGBA', (HW * T, HH * T), VOID)
    above = new(HW * T, HH * T)
    d = ImageDraw.Draw(img)
    # back wall (rows 0-4) with the frozen machinery set into it
    stone_wall(img, T // 2, 0, (HW - 1) * T, 5 * T + 4, 0.25)
    for (name, cx, cy) in GEARS_BACK:
        g = kit.prop(name)
        img.alpha_composite(g, (cx - g.width // 2, cy - g.height // 2))
    # long shafts between the gears
    for y in (60, 140):
        rect(d, 40, y, HW * T - 80, 6, kit.IRON[1])
        hline(d, 40, y, HW * T - 80, kit.IRON[3])
    ink_drips(img, 60, HW * T - 60, 40, 140, 'hallwall')
    # frost on the gear teeth (time stopped)
    for (name, cx, cy) in GEARS_BACK:
        ellipse(d, cx - 10, cy - 30, 14, 6, kit.FROST[3])
    # skirting at the foot of the wall
    rect(d, T // 2, 5 * T - 4, (HW - 1) * T, 8, kit.BRASS[1])
    hline(d, T // 2, 5 * T - 4, (HW - 1) * T, kit.BRASS[3])
    # side walls
    for x0 in (0, (HW - 1) * T + T // 2):
        stone_wall(img, x0, 0, T // 2, HH * T, 0.45)
    # floor and the gear pit
    floor(img, HALL_FLOOR - PIT)
    floor(img, set(HALL_EXIT))
    py0, py1 = PIT_Y[0] * T, (PIT_Y[-1] + 1) * T
    rect(d, T, py0, (HW - 2) * T, py1 - py0, hexc('0e0c14'))
    for (name, cx, cy) in (('gear_iron', 160, py0 + 40), ('gear_big', 360, py0 + 30), ('gear_mid', 520, py0 + 44)):
        g = kit.prop(name)
        dim = new(g.width, g.height)
        dim.alpha_composite(g)
        dim = Image.blend(Image.new('RGBA', g.size, (14, 12, 20, 0)), dim, 0.55)
        img.alpha_composite(dim, (cx - g.width // 2, cy - g.height // 2))
    # the broken floor's edges
    for (yy, up) in ((py0, True), (py1, False)):
        for x in range(T, (HW - 1) * T, 6):
            r = rng('pitlip', x, up)
            h = r.randint(3, 8)
            top = yy - (0 if up else h)
            rect(d, x, top, 6, h, kit.GRANITE[1] if r.random() < 0.6 else kit.GRANITE[2])
        rect(d, T, yy - (0 if up else 2), (HW - 2) * T, 2, kit.GRANITE[0])
    # the alcove behind the fake wall: a little dark niche in the west wall
    ax, ay = ALCOVE
    rect(d, ax * T - T // 2, ay * T - 12, T + T // 2, T + 12, hexc('1a1620'))
    floor(img, {ALCOVE, (1, 7)})
    # the pendulum: a long brass rod from the ceiling, its bob in the middle of the hall, frozen mid-swing. It is its
    # own overlay (stopped_tower_pendulum.png), gone once time runs again: then it swings (pendulum_frames, a STILL
    # thing), and STILL holds it so you can reach the hatch and the shard under it.
    bob = (10 * T + 14, 7 * T - 4)
    sh = new(img.width, img.height)
    ImageDraw.Draw(sh).ellipse([bob[0] - 30, 8 * T - 10, bob[0] + 30, 8 * T + 6], fill=(0, 0, 0, 90))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
    # the stairs up to the Clock Room
    st = kit.prop('stair_up')
    img.alpha_composite(st, (STAIRS[0][0] * T, 6 * T - st.height))
    # the doorway out at the bottom
    for x in HALL_EXIT:
        rect(d, x[0] * T, 17 * T, T, T, kit.SOOT[0])
    rect(d, 9 * T, 17 * T, 2 * T, 6, kit.BRASS[1])
    # a band of cold light from a high window
    glow = new(img.width, img.height)
    ImageDraw.Draw(glow).polygon([(5 * T, 0), (8 * T, 0), (12 * T, 16 * T), (7 * T, 16 * T)], fill=(200, 230, 255, 26))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10)))
    return img, above


def pendulum(layer, top, bob, frost=True):
    """The brass pendulum on `layer`: a rod from `top` to its bob at `bob` (map pixels)."""
    for w_, c_ in ((9, INK), (5, kit.BRASS[2]), (1, kit.BRASS[4])):
        ImageDraw.Draw(layer).line([top, bob], fill=c_, width=w_)
    a = ImageDraw.Draw(layer)
    for (r_, c_) in ((26, INK), (25, kit.BRASS[1]), (22, kit.BRASS[2]), (14, kit.BRASS[3])):
        a.ellipse([bob[0] - r_, bob[1] - r_ + 8, bob[0] + r_, bob[1] + r_ + 8], fill=c_)
    a.ellipse([bob[0] - 12, bob[1] - 6, bob[0] - 2, bob[1] + 2], fill=kit.BRASS[4])
    if frost:
        a.arc([bob[0] - 22, bob[1] - 14, bob[0] + 22, bob[1] + 30], 300, 60, fill=kit.FROST[3], width=3)


PEND_BOX = (6 * T, 0, 8 * T, 8 * T + 8)      # the area the swinging pendulum's frames cover (x, y, w, h)
PEND_FRAMES = 8


def pendulum_frozen():
    lay = new(HW * T, HH * T)
    pendulum(lay, (10 * T - 30, 0), (10 * T + 14, 7 * T - 4))
    return lay


def pendulum_frames():
    """The pendulum swinging once time runs again: PEND_FRAMES frames side by side, each PEND_BOX big."""
    x0, y0, w, h = PEND_BOX
    sheet = new(w * PEND_FRAMES, h)
    pivot = (10 * T, -20)
    ln = 7 * T + 16
    for k in range(PEND_FRAMES):
        ang = math.sin(k / PEND_FRAMES * math.tau) * 0.42
        bob = (pivot[0] + math.sin(ang) * ln, pivot[1] + math.cos(ang) * ln)
        lay = new(HW * T, HH * T)
        pendulum(lay, (pivot[0], 0), (int(bob[0]), int(bob[1])), frost=False)
        sheet.alpha_composite(lay.crop((x0, y0, x0 + w, y0 + h)), (k * w, 0))
    return sheet


PEND_CELLS = [(9, 6), (10, 6), (9, 7), (10, 7)]
HATCH = (10, 6)              # a hatch in the floor under the bob: a shortcut down to the plaza
PEND_SHARD = (9, 6)


def write_hall():
    path = os.path.join(ROOT, 'data', 'maps', 'stopped_tower.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    walk = hall_walk() | set(PEND_CELLS)   # the pendulum's cells: blocked by the STILL thing while it swings
    blocked = [['#'] * HW for _ in range(HH)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    terrain = [['i'] * HW for _ in range(HH)]
    data = {
        'id': 'stopped_tower', 'name': 'The Stopped Tower', 'width': HW, 'height': HH, 'tile': T, 'indoor': True,
        'music': old.get('music', 'stopped_tower'), 'music_fallback': old.get('music_fallback', 'sable_ink_cave'),
        'ground': 'res://assets/overworld/route1_destinations/stopped_tower_ground.png',
        'above': 'res://assets/overworld/route1_destinations/stopped_tower_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': [''.join(r) for r in terrain],
        'warps': [{'x': x, 'y': 17, 'kind': 'step', 'to': 'clockspire', 'spawn': 'from_tower'} for (x, _y) in HALL_EXIT] +
                 [{'x': x, 'y': y, 'kind': 'step', 'to': 'stopped_tower_top', 'spawn': 'entrance'} for (x, y) in STAIRS] +
                 [{'x': HATCH[0], 'y': HATCH[1], 'kind': 'step', 'to': 'clockspire', 'spawn': 'from_tower'}],
        'spawns': {'entrance': [9, 16, 'up'], 'from_top': [15, 6, 'down']},
        'signs': [{'id': 'tower_hall_plaque', 'cells': [[5, 5]]}, {'id': 'tower_hall_gears', 'cells': [[12, 5], [13, 5]]}],
        'npcs': old.get('npcs') or [
            {'id': 'tower_florian', 'sprite': 'kogane_monk', 'x': 14, 'y': 14, 'facing': 'left', 'move': 'still',
             'event': 'route_battle', 'encounter': 'tower_florian', 'level': 23, 'flag': 'tower_florian_won',
             'background': 'stopped_tower'},
            {'id': 'tower_tock_blot', 'sprite_path': 'res://assets/battle/sheets/scrawl_blot.png', 'actor_kind': 'hero',
             'x': 13, 'y': 7, 'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'tower_tock_blots',
             'level': 23, 'flag': 'tower_blots_won', 'hide_if': 'tower_blots_won', 'background': 'stopped_tower'},
        ],
        'step_gaps': [{'id': 'gear_pit', 'cells': [list(c) for c in STEP_CELLS]}],
        'reveal_walls': [{'id': 'tower_alcove_ink', 'x': REVEAL[0], 'y': REVEAL[1]}],
        'pickups': [{'id': 'tower_alcove_shard', 'x': ALCOVE[0], 'y': ALCOVE[1], 'item': 'revive_shard',
                     'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
                     'lines': ['A Revive Shard, tucked in a niche behind the ink. A note in neat writing: "For emergencies. T."']},
                    {'id': 'tower_pendulum_shard', 'x': PEND_SHARD[0], 'y': PEND_SHARD[1], 'item': 'revive_shard',
                     'texture': 'res://assets/overworld/route1/pickup_revive_shard_32x32.png',
                     'lines': ['A Revive Shard, wedged under the pendulum\'s path where nobody could reach it.']}],
        'overlays': [{'texture': 'res://assets/overworld/route1_destinations/stopped_tower_pendulum.png', 'x': 0, 'y': 0,
                      'blocks': [list(c) for c in PEND_CELLS],   # stuck in time, it still fills its cells
                      'hide_if': 'clock_warden_defeated', 'front': True}],
        'still_things': [{'id': 'tower_pendulum', 'cells': [list(c) for c in PEND_CELLS],
                          'texture': 'res://assets/overworld/route1_destinations/stopped_tower_pendulum_swing.png',
                          'frames': PEND_FRAMES, 'fps': 5, 'x': PEND_BOX[0], 'y': PEND_BOX[1], 'freeze': 6,
                          'show_if': 'clock_warden_defeated', 'z': 6,
                          'look': 'The great pendulum swings again, low across the floor. Something glints under its path.'}],
    }
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


# ------------------------------------------------------------------ the Clock Room
RW, RH = 16, 12
ROOM_FLOOR = {(x, y) for x in range(1, 15) for y in range(5, 11)}
RING = {(x, y) for x in range(5, 11) for y in range(5, 10)}
WARDEN = (7, 6)
ROOM_EXIT = [(7, 11), (8, 11)]


def draw_room():
    img = Image.new('RGBA', (RW * T, RH * T), VOID)
    above = new(RW * T, RH * T)
    d = ImageDraw.Draw(img)
    stone_wall(img, T // 2, 0, (RW - 1) * T, 5 * T + 4, 0.2)
    back = kit.prop('tower_clock_back')
    img.alpha_composite(back, (RW * T // 2 - back.width // 2, 6))
    # light pouring through the clock face onto the floor
    glow = new(img.width, img.height)
    ImageDraw.Draw(glow).polygon([(RW * T // 2 - 70, 120), (RW * T // 2 + 70, 120), (RW * T // 2 + 130, 11 * T),
                                  (RW * T // 2 - 130, 11 * T)], fill=(255, 236, 180, 36))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(12)))
    for (name, cx, cy) in (('gear_mid', 60, 90), ('gear_small', 430, 60), ('gear_mid', 452, 120), ('gear_small', 50, 30)):
        g = kit.prop(name)
        img.alpha_composite(g, (cx - g.width // 2, cy - g.height // 2))
    ink_drips(img, 20, RW * T - 20, 20, 140, 'roomwall')
    for x0 in (0, (RW - 1) * T + T // 2):
        stone_wall(img, x0, 0, T // 2, RH * T, 0.45)
    floor(img, ROOM_FLOOR)
    # the brass ring inlaid in the floor round the Warden, with twelve hour marks
    cx, cy = 8 * T, int(7.5 * T)
    d = ImageDraw.Draw(img)
    for r_ in (92, 86):
        d.ellipse([cx - r_, cy - int(r_ * 0.62), cx + r_, cy + int(r_ * 0.62)], outline=kit.BRASS[2 if r_ == 92 else 4], width=3)
    for k in range(12):
        a = math.radians(k * 30)
        x, y = cx + math.cos(a) * 89, cy + math.sin(a) * 55
        ellipse(d, x - 4, y - 3, 8, 6, kit.BRASS[3])
    floor(img, set(ROOM_EXIT))
    rect(d, 7 * T, 11 * T, 2 * T, 6, kit.BRASS[1])
    return img, above


def write_room():
    path = os.path.join(ROOT, 'data', 'maps', 'stopped_tower_top.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    walk = set(ROOM_FLOOR) | set(ROOM_EXIT)
    blocked = [['#'] * RW for _ in range(RH)]
    for (x, y) in walk:
        blocked[y][x] = '.'
    data = {
        'id': 'stopped_tower_top', 'name': 'The Clock Room', 'width': RW, 'height': RH, 'tile': T, 'indoor': True,
        'music': old.get('music', 'stopped_tower'), 'music_fallback': old.get('music_fallback', 'sable_ink_cave'),
        'ground': 'res://assets/overworld/route1_destinations/stopped_tower_top_ground.png',
        'above': 'res://assets/overworld/route1_destinations/stopped_tower_top_above.png',
        'blocked': [''.join(r) for r in blocked],
        'terrain': ['i' * RW for _ in range(RH)],
        'warps': [{'x': x, 'y': 11, 'kind': 'step', 'to': 'stopped_tower', 'spawn': 'from_top'} for (x, _y) in ROOM_EXIT],
        'spawns': {'entrance': [7, 10, 'up']},
        'signs': [{'id': 'tower_room_face', 'cells': [[3, 5], [12, 5]]}],
        'npcs': old.get('npcs') or [
            {'id': 'tower_clock_warden', 'sprite_path': 'res://assets/battle/sheets/clock_warden.png', 'actor_kind': 'hero',
             'x': WARDEN[0], 'y': WARDEN[1], 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'clock_warden', 'level': 24, 'flag': 'clock_warden_defeated', 'hide_if': 'clock_warden_defeated',
             'background': 'stopped_tower', 'music': 'clock_warden_battle', 'music_fallback': 'boss',
             'after_scene': 'clock_warden'},
            # after the Warden: an optional double boss, the ink's memory of the first two Wardens
            {'id': 'tower_echoes', 'sprite_path': 'res://assets/battle/sheets/rift_warden.png', 'actor_kind': 'hero',
             'x': WARDEN[0], 'y': WARDEN[1], 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'warden_echoes', 'level': 29, 'flag': 'warden_echoes_won', 'show_if': 'clock_warden_defeated',
             'hide_if': 'warden_echoes_won', 'background': 'stopped_tower', 'music': 'clock_warden_battle',
             'music_fallback': 'boss'},
        ],
    }
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREVIEW, exist_ok=True)
    pendulum_frozen().save(os.path.join(OUT, 'stopped_tower_pendulum.png'), optimize=True)
    pendulum_frames().save(os.path.join(OUT, 'stopped_tower_pendulum_swing.png'), optimize=True)
    for (rid, draw, write) in (('stopped_tower', draw_hall, write_hall), ('stopped_tower_top', draw_room, write_room)):
        img, above = draw()
        img.save(os.path.join(OUT, rid + '_ground.png'), optimize=True)
        above.save(os.path.join(OUT, rid + '_above.png'), optimize=True)
        write()
        prev = img.copy()
        prev.alpha_composite(above)
        prev.save(os.path.join(PREVIEW, rid + '.png'))
        print('drew', rid)


if __name__ == '__main__':
    main()
