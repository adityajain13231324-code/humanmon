"""Uses the owner's second roll of Gemini pack 3 (Drive: pack3_part1-6.zip, kept in aj folder/gemini_pack_3_v2).

    python tools/use_gemini_pack_3_v2.py "aj folder (storing stuff)/gemini_pack_3_v2"

Only PNGs are read; nothing inside the pack is run. Every picture goes through gemini_open() first (removes
Gemini's sparkle mark, owner rule). Makes:
  assets/portraits/rival_jun*.png              Jun's 9 faces (the new roll matches the new walker: navy coat, teal lining)
  assets/overworld/people/rival_jun.png        Jun walker (96x192)
  assets/overworld/people/kratos.png           Kratos walker (was drawn by tools/make_hero_walkers.py)
  assets/ui/emotes/<name>.png                  12 speech-bubble emotes (24x24) for Actor.show_emote()
  assets/battle/backgrounds/{kogane_shrine,comet_hollow}_background.png   (640x360)
  assets/ui/chapter_card_1.png                 the Chapter 1 title card (640x360)
Not used yet (their part of the game isn't built): the Chapter 2 card, Skystep Haven, cable tower, the Drift and
Gust Blots, round-2 item icons, the other hero walkers, the field-power object sheet and the new Town Map board.
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_packs_2_3 import cut_out, find, shrink, walker  # noqa: E402
from use_gemini_rival_reveal import jun_faces  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PEOPLE = os.path.join(ROOT, 'assets', 'overworld', 'people')
EMOTES = os.path.join(ROOT, 'assets', 'ui', 'emotes')
BG = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
UI = os.path.join(ROOT, 'assets', 'ui')
PREVIEW = os.path.join(ROOT, 'tools', 'preview')

# emotes_and_badges.png is a 4x4 grid; the first three rows are speech bubbles (reading order).
EMOTE_NAMES = ['exclaim', 'question', 'dots', 'heart', 'angry', 'music', 'sweat', 'dizzy', 'idea', 'star', 'check',
               'ink']
EMOTE = 24
BACKDROPS = {'kogane_shrine': 'battle_bg_kogane_shrine', 'comet_hollow': 'battle_bg_comet_hollow'}


def emotes(folders):
    im = cut_out(gemini_open(find(folders, 'emotes_and_badges')).convert('RGBA'))
    cw, ch = im.width / 4, im.height / 4
    os.makedirs(EMOTES, exist_ok=True)
    pieces = []
    for i, name in enumerate(EMOTE_NAMES):
        cell = im.crop((round((i % 4) * cw), round((i // 4) * ch), round((i % 4 + 1) * cw), round((i // 4 + 1) * ch)))
        pieces.append((name, cell.crop(cell.getbbox())))
    side = max(max(p.width, p.height) for _, p in pieces)   # one scale for all, so they're the same size
    for name, p in pieces:
        k = EMOTE / side
        small = shrink(p, (max(1, round(p.width * k)), max(1, round(p.height * k))))
        out = Image.new('RGBA', (EMOTE, EMOTE))
        out.alpha_composite(small, ((EMOTE - small.width) // 2, EMOTE - small.height))   # tail at the bottom
        _clean_edges(out).save(os.path.join(EMOTES, name + '.png'))
    print('emotes', len(pieces))


def backdrops(folders):
    for game, gem in BACKDROPS.items():
        im = gemini_open(find(folders, gem)).convert('RGB').resize((640, 360), Image.LANCZOS)
        im.save(os.path.join(BG, game + '_background.png'), optimize=True)
    print('backdrops', len(BACKDROPS))


def chapter_card(folders):
    im = gemini_open(find(folders, 'chapter_card_1')).convert('RGB').resize((640, 360), Image.LANCZOS)
    im.save(os.path.join(UI, 'chapter_card_1.png'), optimize=True)
    print('chapter card 1')


def preview():
    os.makedirs(PREVIEW, exist_ok=True)
    W = Image.new('RGBA', (12 * 52 + 8, 260), (70, 86, 120, 255))
    for i, n in enumerate(EMOTE_NAMES):
        W.alpha_composite(Image.open(os.path.join(EMOTES, n + '.png')).resize((48, 48), Image.NEAREST), (4 + i * 52, 4))
    for i, n in enumerate(['rival_jun', 'kratos']):
        W.alpha_composite(Image.open(os.path.join(PEOPLE, n + '.png')).resize((96 * 2, 192 * 2 // 2), Image.NEAREST)
                          .crop((0, 0, 192, 192)), (4 + i * 200, 60))
    W.save(os.path.join(PREVIEW, 'gemini_pack_3_v2.png'))


def main(folders):
    jun_faces(folders)
    walker(find(folders, 'walk_rival_jun')).save(os.path.join(PEOPLE, 'rival_jun.png'))
    walker(find(folders, 'walk_hero_kratos')).save(os.path.join(PEOPLE, 'kratos.png'))
    print('walkers 2')
    emotes(folders)
    backdrops(folders)
    chapter_card(folders)
    preview()


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
