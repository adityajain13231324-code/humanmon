"""Draws the insides of Hopewell's enterable buildings and writes their map files (original art, made by code).

    python tools/make_interiors.py

Rooms: house_1f (your house). The lab, Center and Mart are Gemini pictures now (tools/make_gemini_rooms.py).
Writes assets/overworld/interiors/<room>_ground.png + <room>_above.png, data/maps/<room>.json,
and tools/preview/interiors.png. Same map format as the town (see data/maps/hopewell_town.json), plus:
  "warps":    doormat tiles that lead back outside ("step" = walking onto it)
  "counters": tiles you can talk across (the nurse and the clerk stand behind them)
  "indoor":   true (the game shows black around small rooms)
"""
import json
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from pixelart import hexc, shade, mix, new, outline, rect, hline, vline, ellipse, rng, draw_text, text_width  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG_DIR = os.path.join(ROOT, 'assets', 'overworld', 'interiors')
MAP_DIR = os.path.join(ROOT, 'data', 'maps')
T = 32
WALL_ROWS = 2
INK2 = hexc('2a2430')


# ================================================================== objects (each returns an image w*32 x (h*32 + over))

def canvas(w, h, over):
    img = new(w * T, h * T + over)
    return img, ImageDraw.Draw(img)


def obj_counter(w, top_c, front_c, trim):
    img, d = canvas(w, 1, 14)
    rect(d, 0, 2, w * T, 16, top_c)
    hline(d, 0, 2, w * T, shade(top_c, 1.15))
    rect(d, 0, 18, w * T, 26, front_c)
    hline(d, 0, 18, w * T, shade(front_c, 0.7))
    rect(d, 0, 30, w * T, 3, trim)
    for x in range(10, w * T, 20):
        vline(d, x, 21, 20, shade(front_c, 0.85))
    return outline(img, INK2)


def obj_tv():
    img, d = canvas(2, 1, 20)
    rect(d, 4, 30, 56, 18, hexc('8a5a34'))
    hline(d, 4, 30, 56, hexc('a8703f'))
    rect(d, 10, 36, 18, 8, hexc('6e4628'))
    rect(d, 36, 36, 18, 8, hexc('6e4628'))
    rect(d, 12, 4, 40, 26, hexc('3a3a48'))
    rect(d, 15, 7, 34, 20, hexc('5aa0e8'))
    rect(d, 15, 7, 34, 6, hexc('8cc4f8'))
    rect(d, 18, 18, 10, 6, hexc('f0d040'))
    rect(d, 32, 16, 12, 8, hexc('48b060'))
    d.line([(26, 4), (20, -1 + 1)], fill=hexc('5a5a68'), width=1)
    d.line([(38, 4), (44, 1)], fill=hexc('5a5a68'), width=1)
    return outline(img, INK2)


def obj_sofa(c):
    img, d = canvas(3, 1, 12)
    rect(d, 2, 4, 92, 18, shade(c, 0.8))
    rect(d, 2, 16, 92, 22, c)
    for i in range(3):
        rect(d, 6 + i * 30, 20, 26, 12, shade(c, 1.15))
        hline(d, 6 + i * 30, 20, 26, shade(c, 1.3))
    rect(d, 0, 10, 8, 30, shade(c, 0.7))
    rect(d, 88, 10, 8, 30, shade(c, 0.7))
    return outline(img, INK2)


def obj_table(w, h, top=hexc('c08850')):
    img, d = canvas(w, h, 8)
    W_, H_ = w * T, h * T
    rect(d, 4, 4, W_ - 8, H_ - 14, top)
    rect(d, 4, H_ - 10, W_ - 8, 6, shade(top, 0.7))
    hline(d, 6, 6, W_ - 12, shade(top, 1.15))
    for x in (6, W_ - 12):
        rect(d, x, H_ - 4, 5, 10, shade(top, 0.6))
    return outline(img, INK2)


def obj_chair(c=hexc('a8703f')):
    img, d = canvas(1, 1, 12)
    rect(d, 7, 2, 18, 16, shade(c, 0.85))
    rect(d, 7, 18, 18, 10, c)
    rect(d, 8, 28, 3, 14, shade(c, 0.6))
    rect(d, 21, 28, 3, 14, shade(c, 0.6))
    return outline(img, INK2)


def obj_kitchen():
    img, d = canvas(3, 1, 30)
    # wall cabinets
    rect(d, 2, 0, 92, 14, hexc('f0e6d0'))
    for x in (2, 33, 64):
        rect(d, x + 2, 2, 26, 10, hexc('e0d0b0'))
        rect(d, x + 13, 6, 4, 2, hexc('8a6a40'))
    # counter
    rect(d, 0, 30, 96, 10, hexc('d8d8e0'))
    hline(d, 0, 30, 96, hexc('f4f4f8'))
    rect(d, 0, 40, 96, 22, hexc('e8dcc0'))
    for x in (2, 33, 64):
        rect(d, x + 2, 43, 26, 16, hexc('d8c8a4'))
        rect(d, x + 12, 49, 6, 2, hexc('8a6a40'))
    # sink and stove
    rect(d, 8, 31, 22, 7, hexc('a8b8c8'))
    vline(d, 18, 24, 7, hexc('9098a8'))
    for cx in (64, 82):
        ellipse(d, cx - 6, 32, 12, 6, hexc('404048'))
    return outline(img, INK2)


def obj_fridge():
    img, d = canvas(1, 1, 30)
    rect(d, 3, 0, 26, 60, hexc('e8f0f4'))
    hline(d, 3, 22, 26, hexc('a8b8c0'))
    rect(d, 24, 8, 2, 10, hexc('8898a0'))
    rect(d, 24, 28, 2, 14, hexc('8898a0'))
    rect(d, 7, 4, 6, 6, hexc('e85050'))
    rect(d, 15, 6, 5, 5, hexc('50a0e8'))
    return outline(img, INK2)


def obj_stairs():
    img, d = canvas(1, 1, 32)
    for i in range(6):
        y = 4 + i * 10
        rect(d, 2, y, 28, 10, shade(hexc('b98252'), 0.75 + i * 0.05))
        hline(d, 2, y, 28, shade(hexc('b98252'), 1.1))
    vline(d, 2, 4, 58, hexc('6e4628'))
    vline(d, 29, 4, 58, hexc('6e4628'))
    return outline(img, INK2)


def obj_plant(seed=0, pot=hexc('c86a3a')):
    img, d = canvas(1, 1, 20)
    r = rng('plant', seed)
    for i in range(7):
        x = 6 + r.randrange(14)
        y = 2 + r.randrange(16)
        ellipse(d, x, y, 12, 10, hexc('3e8a3a') if i % 2 else hexc('5cb050'))
    rect(d, 9, 30, 14, 18, pot)
    rect(d, 7, 28, 18, 4, shade(pot, 1.15))
    return outline(img, INK2)


def obj_bookshelf(seed=0):
    img, d = canvas(2, 1, 34)
    rect(d, 2, 0, 60, 64, hexc('8a5a34'))
    r = rng('books', seed)
    for row in range(4):
        y = 4 + row * 14
        rect(d, 5, y, 54, 12, hexc('5e3c24'))
        x = 6
        while x < 56:
            bw = 3 + r.randrange(4)
            c = r.choice(['c84040', '3c64b4', 'e6c229', '3fae5a', '8e4fc9', 'e8862a', 'f0f0e8'])
            rect(d, x, y + 1 + r.randrange(3), bw, 11, hexc(c))
            x += bw + 1
    rect(d, 2, 60, 60, 4, hexc('6e4628'))
    return outline(img, INK2)


def obj_computer():
    img, d = canvas(2, 1, 24)
    rect(d, 2, 30, 60, 10, hexc('c8ccd4'))
    rect(d, 2, 40, 60, 20, hexc('9aa0ac'))
    rect(d, 8, 2, 48, 28, hexc('3a3e4a'))
    rect(d, 11, 5, 42, 21, hexc('183828'))
    pts = [(12, 20), (18, 14), (24, 18), (30, 9), (36, 13), (42, 7), (50, 11)]
    d.line(pts, fill=hexc('58e080'), width=1)
    rect(d, 14, 33, 30, 4, hexc('5a5e6a'))
    for i in range(3):
        rect(d, 48 + i * 4, 44, 2, 2, hexc('f05050') if i == 0 else hexc('50f080'))
    return outline(img, INK2)


def obj_lab_table():
    img, d = canvas(4, 1, 12)
    rect(d, 2, 6, 124, 22, hexc('f0f0f4'))
    hline(d, 2, 6, 124, hexc('ffffff'))
    rect(d, 2, 28, 124, 8, hexc('b8bcc8'))
    for x in (6, 118):
        rect(d, x, 36, 5, 8, hexc('8a8e9a'))
    for i, c in enumerate(['e6c229', 'e8862a', '8e4fc9']):     # Mind, Soul, Power
        cx = 34 + i * 30
        ellipse(d, cx - 8, 8, 16, 16, shade(hexc(c), 0.7))
        ellipse(d, cx - 6, 9, 12, 12, hexc(c))
        rect(d, cx - 3, 11, 3, 3, hexc('ffffff'))
    rect(d, 6, 10, 14, 10, hexc('fff8d8'))
    hline(d, 8, 13, 9, hexc('8890a0'))
    hline(d, 8, 16, 7, hexc('8890a0'))
    return outline(img, INK2)


def obj_scanner():
    img, d = canvas(2, 2, 24)
    rect(d, 4, 4, 56, 80, hexc('c8ccd8'))
    rect(d, 4, 4, 56, 6, hexc('e8ecf4'))
    rect(d, 12, 16, 40, 34, hexc('283048'))
    ellipse(d, 20, 20, 24, 24, hexc('48c8f0'))
    ellipse(d, 26, 26, 12, 12, hexc('d8f8ff'))
    for i in range(5):
        rect(d, 12 + i * 8, 58, 5, 5, hexc(['f05050', 'f0d040', '50f080', '50a0f0', 'f05050'][i]))
    rect(d, 10, 70, 44, 8, hexc('9aa0ac'))
    return outline(img, INK2)


def obj_heal_machine():
    img, d = canvas(2, 1, 22)
    rect(d, 4, 4, 56, 40, hexc('e8e8f0'))
    rect(d, 4, 4, 56, 6, hexc('f05878'))
    for i, c in enumerate(['e8862a', '3fae5a', 'e6c229', '3c78d8', '8e4fc9', 'd23c3c']):
        cx = 13 + (i % 3) * 19
        cy = 16 + (i // 3) * 12
        ellipse(d, cx - 5, cy - 4, 10, 9, hexc('b8b8c8'))
        ellipse(d, cx - 3, cy - 3, 6, 6, hexc(c))
    rect(d, 10, 42, 44, 6, hexc('a8a8b8'))
    return outline(img, INK2)


def obj_pc():
    img, d = canvas(2, 1, 22)
    rect(d, 6, 0, 52, 52, hexc('d0d4e0'))
    rect(d, 11, 5, 42, 24, hexc('204060'))
    rect(d, 14, 8, 36, 4, hexc('58a8f0'))
    rect(d, 14, 15, 24, 3, hexc('a8d8ff'))
    rect(d, 14, 21, 30, 3, hexc('a8d8ff'))
    rect(d, 14, 34, 36, 8, hexc('9aa0ac'))
    return outline(img, INK2)


def obj_bench(c=hexc('5a9ad8')):
    img, d = canvas(2, 1, 10)
    rect(d, 2, 2, 60, 12, shade(c, 0.8))
    rect(d, 2, 14, 60, 14, c)
    hline(d, 2, 14, 60, shade(c, 1.25))
    rect(d, 6, 28, 4, 10, hexc('606878'))
    rect(d, 54, 28, 4, 10, hexc('606878'))
    return outline(img, INK2)


def obj_store_shelf(w, seed, over=26):
    img, d = canvas(w, 1, over)
    W_ = w * T
    rect(d, 2, 0, W_ - 4, 30 + over, hexc('e0e4ec'))
    r = rng('goods', seed)
    for row in range(3):
        y = 4 + row * ((over + 22) // 3)
        hline(d, 3, y + 12, W_ - 6, hexc('a8b0c0'))
        x = 5
        while x < W_ - 10:
            kind = r.randrange(3)
            c = hexc(r.choice(['e85050', '50a0e8', 'f0d040', '58c070', 'f09838', 'b070e0']))
            if kind == 0:
                rect(d, x, y + 2, 6, 10, c)
                rect(d, x + 1, y, 4, 2, shade(c, 0.7))
            elif kind == 1:
                rect(d, x, y + 4, 8, 8, c)
                hline(d, x, y + 6, 8, hexc('ffffff'))
            else:
                ellipse(d, x, y + 4, 7, 8, c)
            x += 9
    rect(d, 2, 26 + over, W_ - 4, 6, hexc('a8b0c0'))
    return outline(img, INK2)


def obj_floor_lamp():
    img, d = canvas(1, 1, 30)
    rect(d, 10, 56, 12, 4, hexc('5a4a3a'))
    rect(d, 15, 18, 2, 40, hexc('6a5a4a'))
    d.polygon([(7, 18), (10, 4), (22, 4), (25, 18)], fill=hexc('f4e2b0'))
    hline(d, 7, 18, 19, hexc('d8c088'))
    rect(d, 11, 6, 4, 10, hexc('fff4d4'))
    return outline(img, INK2)


def obj_coat_rack():
    img, d = canvas(1, 1, 30)
    rect(d, 9, 56, 14, 4, hexc('6e4628'))
    rect(d, 15, 6, 3, 52, hexc('8a5a34'))
    rect(d, 9, 8, 15, 2, hexc('6e4628'))
    rect(d, 6, 10, 9, 18, hexc('d06050'))      # a red jacket
    rect(d, 7, 10, 7, 3, shade(hexc('d06050'), 1.15))
    ellipse(d, 17, 4, 12, 9, hexc('3a5a8a'))   # a cap
    rect(d, 17, 10, 12, 2, hexc('2a4a7a'))
    return outline(img, INK2)


def obj_lab_bench(w=2, seed=0):
    img, d = canvas(w, 1, 14)
    W_ = w * T
    rect(d, 2, 10, W_ - 4, 8, hexc('f4f6f8'))
    hline(d, 2, 10, W_ - 4, hexc('ffffff'))
    rect(d, 2, 18, W_ - 4, 22, hexc('c4ccd6'))
    for x in range(6, W_ - 8, 16):
        rect(d, x, 22, 12, 14, hexc('d6dde6'))
        rect(d, x + 5, 27, 3, 2, hexc('8a96a4'))
    r = rng('bench', seed)
    # a microscope, beakers and a notebook
    rect(d, 8, 4, 4, 8, hexc('5a6a7a'))
    rect(d, 6, 10, 10, 2, hexc('3a4a5a'))
    d.line([(10, 4), (14, 0)], fill=hexc('5a6a7a'), width=2)
    for k in range(2):
        bx = W_ - 28 + k * 10
        c = hexc(['58c0e8', 'f07090', '9ad860'][r.randrange(3)])
        rect(d, bx, 2, 7, 10, hexc('e8f4fa'))
        rect(d, bx + 1, 6, 5, 6, c)
    rect(d, 20, 6, 12, 5, hexc('f8f0d0'))
    hline(d, 22, 8, 8, hexc('a0a0b0'))
    return outline(img, INK2)


def obj_water_cooler():
    img, d = canvas(1, 1, 26)
    rect(d, 8, 22, 16, 34, hexc('e8eef4'))
    rect(d, 8, 22, 16, 2, hexc('ffffff'))
    rect(d, 12, 34, 3, 3, hexc('5080d0'))
    rect(d, 17, 34, 3, 3, hexc('d05050'))
    ellipse(d, 9, 2, 14, 22, hexc('8cc8f0'))
    rect(d, 12, 6, 3, 10, hexc('c8e8fc'))
    return outline(img, INK2)


def obj_crates():
    img, d = canvas(1, 1, 18)
    for (x, y, ww, hh) in [(2, 22, 28, 26), (6, 2, 20, 20)]:
        rect(d, x, y, ww, hh, hexc('c8a070'))
        rect(d, x, y, ww, 3, hexc('dcb888'))
        hline(d, x, y + hh // 2, ww, hexc('a07a50'))
        rect(d, x + ww // 2 - 3, y, 6, hh, hexc('e8d4b0'))
    return outline(img, INK2)


def obj_drinks_fridge():
    img, d = canvas(1, 1, 30)
    rect(d, 2, 0, 28, 60, hexc('3a7ac8'))
    rect(d, 2, 0, 28, 8, hexc('2a5aa0'))
    draw_text(img, 6, 2, 'COLD', hexc('ffffff'))
    rect(d, 5, 10, 22, 46, hexc('bfe4f8'))
    r = rng('drinks', 1)
    for row in range(4):
        y = 12 + row * 11
        hline(d, 5, y + 9, 22, hexc('8ab0c8'))
        for x in range(7, 25, 5):
            c = hexc(r.choice(['e85050', 'f0d040', '58c070', 'f09838']))
            rect(d, x, y + 2, 3, 7, c)
    vline(d, 16, 10, 46, hexc('8ab0c8'))
    return outline(img, INK2)


def obj_baskets():
    img, d = canvas(1, 1, 8)
    for k in range(3):
        y = 30 - k * 9
        rect(d, 5, y, 22, 10, hexc('e05050'))
        rect(d, 5, y, 22, 2, hexc('f07070'))
        for x in range(8, 26, 4):
            vline(d, x, y + 3, 6, hexc('b03838'))
    d.arc([8, 4, 24, 20], 180, 360, fill=hexc('a03030'), width=2)
    return outline(img, INK2)


def obj_magazine_table():
    img, d = canvas(1, 1, 10)
    ellipse(d, 3, 14, 26, 12, hexc('f4f4f8'))
    rect(d, 14, 24, 4, 18, hexc('b0b4c0'))
    rect(d, 9, 40, 14, 3, hexc('9094a0'))
    rect(d, 8, 15, 9, 6, hexc('f05878'))
    rect(d, 15, 17, 8, 6, hexc('58a0f0'))
    ellipse(d, 12, 2, 8, 12, hexc('e8e8f0'))          # a vase with flowers
    ellipse(d, 10, 0, 5, 5, hexc('f06080'))
    ellipse(d, 16, 1, 5, 5, hexc('f8d040'))
    return outline(img, INK2)


# ================================================================== rooms

class Room:
    def __init__(self, rid, name, w, h, wall, wall2, floor, floor_style, building):
        self.id, self.name, self.w, self.h = rid, name, w, h
        self.wall, self.wall2, self.floor, self.floor_style = wall, wall2, floor, floor_style
        self.building = building
        self.objs = []
        self.blocked = [[y < WALL_ROWS for _ in range(w)] for y in range(h)]
        self.signs, self.npcs, self.warps, self.counters, self.decals, self.wall_decor = [], [], [], [], [], []
        self.spawns = {}

    def obj(self, img, x, y, w, h, over, block=True):
        self.objs.append((img, x, y, w, h, over))
        if block:
            for yy in range(y, y + h):
                for xx in range(x, x + w):
                    assert not self.blocked[yy][xx] or yy < WALL_ROWS, (self.id, x, y)
                    self.blocked[yy][xx] = True

    def sign(self, sid, cells):
        self.signs.append(dict(id=sid, cells=[list(c) for c in cells]))

    def npc(self, nid, sprite, x, y, facing='down', move='still', **kw):
        self.npcs.append(dict(id=nid, sprite=sprite, x=x, y=y, facing=facing, move=move, **kw))

    def exit(self, xs):
        y = self.h - 1
        for x in xs:
            self.warps.append(dict(x=x, y=y, kind='step', to='hopewell_town', spawn='from_' + self.building))
            self.decals.append(('mat', x, y))
        self.spawns['entrance'] = [xs[0], y - 1, 'up']

    # ---------------------------------------------------------- drawing
    def draw(self):
        W_, H_ = self.w * T, self.h * T
        ground = new(W_, H_, self.floor)
        above = new(W_, H_)
        d = ImageDraw.Draw(ground)
        # floor
        f = self.floor
        for ty in range(WALL_ROWS, self.h):
            for tx in range(self.w):
                x, y = tx * T, ty * T
                if self.floor_style == 'wood':
                    c = shade(f, 1.0 if (ty % 2 == 0) else 0.95)
                    rect(d, x, y, T, T, c)
                    hline(d, x, y + 15, T, shade(f, 0.82))
                    hline(d, x, y + 31, T, shade(f, 0.82))
                    vline(d, x + (8 if ty % 2 else 24), y, 15, shade(f, 0.82))
                    vline(d, x + (24 if ty % 2 else 8), y + 16, 15, shade(f, 0.82))
                elif self.floor_style == 'tile':
                    rect(d, x, y, T, T, f)
                    hline(d, x, y, T, shade(f, 0.88))
                    vline(d, x, y, T, shade(f, 0.88))
                    rect(d, x + 2, y + 2, 6, 2, shade(f, 1.08))
                elif self.floor_style == 'check':
                    c = f if (tx + ty) % 2 == 0 else shade(f, 0.93)
                    rect(d, x, y, T, T, c)
                    rect(d, x + 3, y + 3, 4, 2, shade(c, 1.06))
        # walls
        rect(d, 0, 0, W_, WALL_ROWS * T, self.wall)
        for x in range(0, W_, 16):
            rect(d, x, 6, 8, WALL_ROWS * T - 14, self.wall2)
        rect(d, 0, 0, W_, 6, shade(self.wall, 0.6))
        rect(d, 0, WALL_ROWS * T - 8, W_, 8, shade(self.wall, 0.7))
        hline(d, 0, WALL_ROWS * T - 8, W_, shade(self.wall, 1.1))
        # shadow under the wall
        shadow = new(W_, H_)
        ImageDraw.Draw(shadow).rectangle([0, WALL_ROWS * T, W_, WALL_ROWS * T + 5], fill=(0, 0, 0, 50))
        ground.alpha_composite(shadow)
        for fn in self.wall_decor:
            fn(ground, ImageDraw.Draw(ground))
        # decals (rugs, doormats)
        for dec in self.decals:
            if dec[0] == 'mat':
                _, x, y = dec
                rect(d, x * T + 2, y * T + 10, T - 4, 18, hexc('a83c3c'))
                rect(d, x * T + 4, y * T + 12, T - 8, 14, hexc('c85050'))
                hline(d, x * T + 4, y * T + 19, T - 8, hexc('a83c3c'))
            elif dec[0] == 'rug':
                _, x, y, w, h, c = dec
                rect(d, x * T + 4, y * T + 4, w * T - 8, h * T - 8, c)
                rect(d, x * T + 8, y * T + 8, w * T - 16, h * T - 16, shade(c, 1.15))
                rect(d, x * T + 12, y * T + 12, w * T - 24, h * T - 24, c)
        # objects, top to bottom
        for img, x, y, w, h, over in sorted(self.objs, key=lambda o: o[2] + o[4]):
            px, py = x * T, y * T - over
            ground.alpha_composite(img, (px, max(0, py)) if py >= 0 else (px, 0), (0, 0 if py >= 0 else -py))
            # the part that rises above the footprint covers people standing behind it (only on open floor)
            if over > 0 and y - 1 >= WALL_ROWS:
                top = img.crop((0, 0, img.width, over))
                above.alpha_composite(top, (px, py))
        # edge shading so the room reads as a box
        edge = new(W_, H_)
        ed = ImageDraw.Draw(edge)
        ed.rectangle([0, 0, 3, H_], fill=(0, 0, 0, 60))
        ed.rectangle([W_ - 4, 0, W_, H_], fill=(0, 0, 0, 60))
        ground.alpha_composite(edge)
        return ground, above

    def data(self):
        return {
            'id': self.id, 'name': self.name, 'width': self.w, 'height': self.h, 'tile': T, 'indoor': True,
            'ground': 'res://assets/overworld/interiors/%s_ground.png' % self.id,
            'above': 'res://assets/overworld/interiors/%s_above.png' % self.id,
            'blocked': [''.join('#' if b else '.' for b in row) for row in self.blocked],
            'terrain': ['i' * self.w for _ in range(self.h)],
            'buildings': [], 'signs': self.signs, 'npcs': self.npcs, 'blots': [],
            'spawns': self.spawns, 'flowers': [], 'sparkles': [],
            'warps': self.warps, 'counters': self.counters,
        }


def window(x, w=2):
    def fn(img, d):
        px = x * T + 6
        rect(d, px - 3, 9, w * T - 6, 40, hexc('f4f0e6'))
        rect(d, px, 12, w * T - 12, 34, hexc('9cd0f4'))
        rect(d, px, 12, w * T - 12, 10, hexc('c4e4fa'))
        vline(d, px + (w * T - 12) // 2, 12, 34, hexc('f4f0e6'))
        hline(d, px, 28, w * T - 12, hexc('f4f0e6'))
    return fn


def picture(x, c):
    def fn(img, d):
        rect(d, x * T + 6, 14, 20, 16, hexc('8a5a34'))
        rect(d, x * T + 8, 16, 16, 12, hexc(c))
        rect(d, x * T + 10, 22, 12, 4, hexc('5cb050'))
    return fn


def clock(x):
    def fn(img, d):
        ellipse(d, x * T + 8, 12, 16, 16, hexc('5a3c24'))
        ellipse(d, x * T + 10, 14, 12, 12, hexc('f8f4e8'))
        vline(d, x * T + 16, 16, 5, hexc('202020'))
        hline(d, x * T + 16, 20, 4, hexc('202020'))
    return fn


def whiteboard(x, w=2):
    def fn(img, d):
        rect(d, x * T + 4, 10, w * T - 8, 34, hexc('a8b0bc'))
        rect(d, x * T + 6, 12, w * T - 12, 30, hexc('fafcff'))
        pts = [(x * T + 10, 36), (x * T + 20, 24), (x * T + 30, 30), (x * T + 44, 18)]
        d.line(pts, fill=hexc('d84838'), width=1)
        for i in range(3):
            hline(d, x * T + 10, 16 + i * 5, 14, hexc('5070c0'))
    return fn


def poster(x, c1, c2):
    def fn(img, d):
        px = x * T + 7
        rect(d, px, 12, 18, 26, hexc('f8f8f4'))
        rect(d, px + 2, 14, 14, 14, hexc(c1))
        ellipse(d, px + 5, 16, 8, 8, hexc(c2))
        hline(d, px + 3, 31, 12, hexc('8a8a9a'))
        hline(d, px + 3, 34, 9, hexc('8a8a9a'))
    return fn


def banner_text(x, w, text, bg, fg):
    def fn(img, d):
        rect(d, x * T + 4, 14, w * T - 8, 16, bg)
        tw = text_width(text)
        draw_text(img, x * T + (w * T - tw) // 2, 19, text, fg)
    return fn


def house():
    r = Room('house_1f', 'Your House', 12, 9, hexc('e8d8b0'), hexc('dcc89c'), hexc('c08a56'), 'wood', 'player_house')
    r.wall_decor += [window(3), picture(0, '7ab8e8'), clock(8)]
    r.decals.append(('rug', 3, 4, 4, 3, hexc('6a8ad0')))
    r.obj(obj_tv(), 1, 2, 2, 1, 20)
    r.sign('house_tv', [(1, 2), (2, 2)])
    r.obj(obj_kitchen(), 7, 2, 3, 1, 30)
    r.obj(obj_fridge(), 10, 2, 1, 1, 30)
    r.sign('house_kitchen', [(7, 2), (8, 2), (9, 2), (10, 2)])
    r.obj(obj_stairs(), 11, 2, 1, 1, 32)
    # the stairs go up to your room (Gemini picture, tools/make_gemini_rooms.py)
    r.warps.append(dict(x=11, y=2, kind='door', to='bedroom', spawn='entrance'))
    r.spawns['from_bedroom'] = [11, 3, 'down']
    r.obj(obj_sofa(hexc('d06050')), 3, 6, 3, 1, 12)
    r.obj(obj_bookshelf(7), 5, 2, 2, 1, 34)
    r.obj(obj_floor_lamp(), 2, 6, 1, 1, 30)
    r.obj(obj_coat_rack(), 7, 8, 1, 1, 30)
    r.obj(obj_table(2, 2), 8, 4, 2, 2, 8)
    r.sign('house_table', [(8, 4), (9, 4), (8, 5), (9, 5)])
    r.npc('mom', 'mom', 7, 3, 'down', show_if='has_starter', spawn_fallback=[8, 3])
    r.obj(obj_chair(), 7, 5, 1, 1, 12)
    r.obj(obj_chair(), 10, 5, 1, 1, 12)
    r.obj(obj_plant(1), 0, 7, 1, 1, 20)
    r.obj(obj_plant(2), 11, 7, 1, 1, 20)
    r.exit([5, 6])
    return r


def lab():
    r = Room('lab', "Prof. Hale's Lab", 14, 11, hexc('dfe8ee'), hexc('d2dee6'), hexc('e8ecf0'), 'tile', 'lab')
    r.wall_decor += [whiteboard(8), window(4, 1), clock(7)]
    for i, x in enumerate((0, 2, 10, 12)):
        r.obj(obj_bookshelf(i), x, 2, 2, 1, 34)
    r.sign('lab_books', [(0, 2), (1, 2), (2, 2), (3, 2), (10, 2), (11, 2), (12, 2), (13, 2)])
    r.obj(obj_computer(), 5, 2, 2, 1, 24)
    r.sign('lab_computer', [(5, 2), (6, 2)])
    r.sign('lab_whiteboard', [(8, 1), (9, 1)])
    r.obj(obj_lab_table(), 4, 5, 4, 1, 12)
    r.sign('lab_table', [(4, 5), (5, 5), (6, 5), (7, 5)])
    r.obj(obj_scanner(), 11, 6, 2, 2, 24)
    r.sign('lab_scanner', [(11, 6), (12, 6), (11, 7), (12, 7)])
    r.obj(obj_plant(3), 0, 9, 1, 1, 20)
    r.obj(obj_plant(4), 13, 9, 1, 1, 20)
    r.obj(obj_lab_bench(2, 1), 1, 4, 2, 1, 14)
    r.obj(obj_lab_bench(2, 2), 11, 4, 2, 1, 14)
    r.obj(obj_water_cooler(), 7, 2, 1, 1, 26)
    r.obj(obj_crates(), 13, 6, 1, 1, 18)
    r.decals.append(('rug', 5, 7, 4, 3, hexc('b8d4ec')))
    r.npc('hale', 'hale', 9, 4, 'down')
    r.npc('aide', 'aide', 2, 7, 'right', move='look')
    r.exit([6, 7])
    return r


def center():
    r = Room('center', 'Humanmon Center', 14, 10, hexc('f8e4e8'), hexc('f4d8de'), hexc('f8f0e8'), 'check', 'center')
    r.wall_decor += [banner_text(4, 6, 'HUMANMON CENTER', hexc('f05878'), hexc('ffffff')), window(1), window(11), clock(10),
                     poster(3, '58a0f0', 'f8d040')]
    r.obj(obj_counter(6, hexc('fafafa'), hexc('f0a0b8'), hexc('f05878')), 4, 3, 6, 1, 14)
    r.counters += [[x, 3] for x in range(4, 10)]
    r.obj(obj_heal_machine(), 8, 2, 2, 1, 22, block=True)
    r.sign('center_machine', [(8, 2), (9, 2)])
    r.obj(obj_pc(), 12, 2, 2, 1, 22)
    r.sign('center_pc', [(12, 2), (13, 2)])
    r.decals.append(('rug', 5, 5, 4, 3, hexc('f0a0b8')))
    r.obj(obj_bench(), 1, 6, 2, 1, 10)
    r.obj(obj_bench(), 11, 6, 2, 1, 10)
    r.obj(obj_magazine_table(), 3, 6, 1, 1, 10)
    r.obj(obj_magazine_table(), 10, 6, 1, 1, 10)
    r.obj(obj_plant(5, hexc('e8e8f0')), 0, 2, 1, 1, 20)
    r.obj(obj_plant(6, hexc('e8e8f0')), 0, 8, 1, 1, 20)
    r.obj(obj_plant(7, hexc('e8e8f0')), 13, 8, 1, 1, 20)
    r.npc('nurse', 'nurse', 6, 2, 'down')
    r.npc('center_guest', 'grandpa', 2, 7, 'up', move='look')
    r.exit([6, 7])
    return r


def mart():
    r = Room('mart', 'Hopewell Mart', 10, 8, hexc('e4ecf4'), hexc('d8e2ee'), hexc('d8dce4'), 'tile', 'mart')
    r.wall_decor += [banner_text(1, 3, 'MART', hexc('48a060'), hexc('ffffff')), poster(4, 'f05050', 'f8f8f0')]
    r.obj(obj_counter(3, hexc('f0f0f0'), hexc('48a060'), hexc('2e7a44')), 1, 3, 3, 1, 14)
    r.counters += [[x, 3] for x in range(1, 4)]
    r.obj(obj_store_shelf(5, 1, 30), 5, 2, 5, 1, 30)
    r.obj(obj_store_shelf(2, 2), 5, 4, 2, 1, 26)
    r.obj(obj_store_shelf(2, 3), 8, 4, 2, 1, 26)
    r.sign('mart_shelf', [(x, 2) for x in range(5, 10)] + [(5, 4), (6, 4), (8, 4), (9, 4)])
    r.obj(obj_plant(8), 0, 6, 1, 1, 20)
    r.obj(obj_drinks_fridge(), 0, 2, 1, 1, 30)
    r.obj(obj_baskets(), 0, 4, 1, 1, 8)
    r.obj(obj_store_shelf(2, 4), 8, 6, 2, 1, 26)
    r.decals.append(('rug', 1, 5, 3, 2, hexc('a8d8b0')))
    r.npc('clerk', 'clerk', 2, 2, 'down')
    r.npc('shopper', 'shopper', 7, 5, 'up', move='look')
    r.exit([4, 5])
    return r


# The Center and Mart now use the owner's Gemini pictures (tools/make_gemini_rooms.py); center()/mart() stay as the old versions.
ROOMS = [house]   # the lab, Center and Mart now come from Gemini pictures (make_gemini_rooms.py)


def main():
    os.makedirs(IMG_DIR, exist_ok=True)
    os.makedirs(MAP_DIR, exist_ok=True)
    previews = []
    for fn in ROOMS:
        r = fn()
        ground, above = r.draw()
        ground.save(os.path.join(IMG_DIR, r.id + '_ground.png'), optimize=True)
        above.save(os.path.join(IMG_DIR, r.id + '_above.png'), optimize=True)
        with open(os.path.join(MAP_DIR, r.id + '.json'), 'w', encoding='utf-8') as f:
            json.dump(r.data(), f, indent=1)
        p = ground.copy()
        p.alpha_composite(above)
        previews.append(p)
    pw = sum(p.width for p in previews) + 16 * (len(previews) - 1)
    ph = max(p.height for p in previews)
    sheet = new(pw, ph, hexc('101010'))
    x = 0
    for p in previews:
        sheet.alpha_composite(p, (x, 0))
        x += p.width + 16
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    sheet.save(os.path.join(ROOT, 'tools', 'preview', 'interiors.png'))
    print('rooms written:', ', '.join(fn().id for fn in ROOMS))


if __name__ == '__main__':
    main()
