"""Overworld walking sheets (96x192, 3 frames x 4 directions) for heroes who appear in Story Mode before they join:
Spider-Man on the Kogane shrine court and Kratos at the Route 1 pedestals.

Uses the people kit in make_people.py; writes only these two files.
Run: python tools/make_hero_walkers.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import ImageDraw

import make_people as mp
from pixelart import hexc, shade, new, paste

HEROES = {
    'spider_man': dict(skin=hexc('d8282e'), hair=hexc('d8282e'), hair_style='bald', mask=True, top=hexc('d8282e'),
                       style='shirt', sleeve=hexc('2a4ab8'), emblem=hexc('18141c'), bottom=hexc('2a4ab8'),
                       shoes=hexc('d8282e'), belt=hexc('b81e24')),
    'kratos': dict(skin=hexc('e6e0d6'), hair=hexc('e6e0d6'), hair_style='bald', beard=hexc('3a2a22'),
                   tattoo=hexc('c8242a'), top=hexc('e6e0d6'), style='shirt', belt=hexc('6a4a2a'),
                   bottom=hexc('6a2a22'), shoes=hexc('5a4030')),
}


def stripe(sheet, color):
    """Kratos's red tattoo runs from the shoulder across the chest: paint it over bare-skin pixels."""
    px = sheet.load()
    skin = HEROES['kratos']['skin']
    for r in range(4):
        for c in range(3):
            ox, oy = c * mp.FW, r * mp.FH
            for t in range(14):
                for w in range(3):
                    x, y = ox + 10 + t // 2 + w, oy + 22 + t
                    if r == 1:        # facing up: the stripe is on the back of the shoulder
                        x = ox + 19 - t // 2 + w
                    p = px[x, y]
                    if p[3] and abs(p[0] - skin[0]) < 30 and abs(p[1] - skin[1]) < 30 and abs(p[2] - skin[2]) < 30:
                        px[x, y] = color


def main():
    prev = new(96 * len(HEROES), 192, hexc('88c070'))
    for i, (hid, p) in enumerate(HEROES.items()):
        s = mp.sheet(p)
        if hid == 'kratos':
            stripe(s, (200, 36, 42, 255))
        s.save(os.path.join(mp.OUT, hid + '.png'))
        paste(prev, s, i * 96, 0)
    prev.resize((prev.width * 3, prev.height * 3), 0).save(os.path.join(mp.ROOT, 'tools', 'preview', 'hero_walkers.png'))
    print('wrote', ', '.join(HEROES))


if __name__ == '__main__':
    main()
