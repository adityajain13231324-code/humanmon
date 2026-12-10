"""Rival Jun and the REVEAL wall from the owner's Gemini pack 3.

  python tools/use_gemini_rival_reveal.py "aj folder (storing stuff)/gemini_pack_3"

Makes:
  assets/portraits/rival_jun.png + rival_jun_<mood>.png   (64x64, from rival_jun_portraits.png)
  assets/overworld/people/rival_jun.png                   (96x192, from walk_rival_jun.png)
  assets/overworld/field/reveal_wall.png                  (32x48, the "before" wall from field_power_objects.png)
Every picture goes through gemini_open() (watermark removal) first. Shares the cutting helpers
with tools/use_gemini_packs_2_3.py.
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from gemini_watermark import gemini_open                       # noqa: E402
from use_gemini_packs_2_3 import cut_out, portrait, shrink, walker, find   # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORTRAITS = os.path.join(ROOT, 'assets', 'portraits')
PEOPLE = os.path.join(ROOT, 'assets', 'overworld', 'people')
FIELD = os.path.join(ROOT, 'assets', 'overworld', 'field')

# Reading order of the 3x3 mood sheet (pack 3 job 01B). The first one is the plain face.
JUN_MOODS = ['', 'smug', 'angry', 'laughing', 'surprised', 'worried', 'determined', 'sad', 'pain']

# The REVEAL "before" wall on field_power_objects.png, as a fraction of the sheet (it is 1344x756).
REVEAL_WALL_BOX = (140 / 1344, 50 / 756, 236 / 1344, 176 / 756)


def jun_faces(folders):
    im = gemini_open(find(folders, 'rival_jun_portraits')).convert('RGBA')
    cw, ch = im.width / 3, im.height / 3
    for i, mood in enumerate(JUN_MOODS):
        cell = im.crop((round((i % 3) * cw), round((i // 3) * ch), round((i % 3 + 1) * cw), round((i // 3 + 1) * ch)))
        name = 'rival_jun' + ('_' + mood if mood else '')
        portrait(cell).save(os.path.join(PORTRAITS, name + '.png'))
    print('jun faces', len(JUN_MOODS))


def jun_walker(folders):
    walker(find(folders, 'walk_rival_jun')).save(os.path.join(PEOPLE, 'rival_jun.png'))
    print('jun walker')


def reveal_wall(folders):
    im = gemini_open(find(folders, 'field_power_objects')).convert('RGBA')
    x0, y0, x1, y1 = REVEAL_WALL_BOX
    crop = im.crop((round(x0 * im.width), round(y0 * im.height), round(x1 * im.width), round(y1 * im.height)))
    wall = cut_out(crop)
    wall = wall.crop(wall.getbbox())
    h = round(wall.height * 32 / wall.width)
    small = shrink(wall, (32, min(h, 48)))
    out = Image.new('RGBA', (32, 48))
    out.alpha_composite(small, (0, 48 - small.height))   # stands on the bottom edge (its tile)
    os.makedirs(FIELD, exist_ok=True)
    out.save(os.path.join(FIELD, 'reveal_wall.png'))
    print('reveal wall', small.size)


def main(folders):
    jun_faces(folders)
    jun_walker(folders)
    reveal_wall(folders)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
