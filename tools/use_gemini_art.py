"""Copies the owner's Gemini art into the game (faces, townspeople, gauntlet, battle backgrounds).

    python tools/use_gemini_art.py <unzipped Gemini pack folder> [more folders...]

Pass the folders of the unzipped packs ("pixel_art_rpg_game_ready gemini assets", "humanmon_assets_bundle_part2",
"humanmon_cutscene_fx_ui_pack"). Only PNGs are read; nothing inside the packs is run.
Faces that Gemini made replace Astra's, and Astra's mood faces for those people are moved to
assets/portraits/_astra_backup/ (not loaded by Godot) so one person never mixes two art styles.
"""
import glob
import os
import shutil
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORTRAITS = os.path.join(ROOT, 'assets', 'portraits')
BACKUP = os.path.join(PORTRAITS, '_astra_backup')
PEOPLE = os.path.join(ROOT, 'assets', 'overworld', 'people')
BG = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
UI = os.path.join(ROOT, 'assets', 'ui')

# game face file <- Gemini file
FACES = {
    'hale': 'hale_normal', 'hale_worried': 'hale_worried',
    'mom': 'mom_normal', 'mom_amused': 'mom_amused',
    'player': 'player_normal', 'player_startled': 'player_startled',
    'nurse': 'nurse_hana_normal', 'clerk': 'clerk_sam_normal', 'ranger': 'ranger_kim_normal', 'mayor': 'mayor_normal',
    'lady': '04_old_lady_normal_64x64', 'lady_surprised': '04_old_lady_surprised_64x64',
    # Route 1 people (for later; their voices are already in assets/sfx/dialogue/)
    'hiker': '01_hiker_normal_64x64', 'hiker_laughing': '01_hiker_laughing_64x64',
    'bug_kid': '02_bug_catcher_normal_64x64', 'bug_kid_excited': '02_bug_catcher_excited_64x64',
    'twins': '03_twins_normal_64x64', 'twins_giggling': '03_twins_giggling_64x64',
    'old_lady': '04_old_lady_normal_64x64', 'old_lady_surprised': '04_old_lady_surprised_64x64',
}
# people whose Astra mood faces are put away (Gemini made their main face)
RETIRE = ['hale_happy', 'hale_thinking', 'mom_happy', 'mom_worried', 'player_determined', 'player_happy',
          'player_sad', 'nurse_happy', 'ranger_stern']
# townspeople who stand still: Gemini body to match the Gemini face (4 directions, 1 frame each)
# (owner 2026-12-02: keep the earlier bodies for everyone else, only Hale uses the Gemini one)
BODIES = {'hale': '03_professor_hale_192x48'}
BACKGROUNDS = {'neon_arena': '01_neon_arena_640x360', 'route1_day': '02_route1_day_640x360',
               'route1_dusk': '03_route1_dusk_640x360', 'deep_forest': '04_deep_forest_640x360',
               'beach': '05_beach_640x360', 'ink_cave': '06_ink_cave_640x360'}
# the Esc-menu gauntlet, pre-shrunk to the sizes the menu draws it at (height of the 240x320 picture)
GAUNTLET_HEIGHTS = [294, 263, 85]


def find(folders, name):
    for f in folders:
        hits = sorted(glob.glob(os.path.join(f, '**', name + '.png'), recursive=True))
        if hits:
            return hits[0]
    raise SystemExit('missing ' + name)


def person_sheet(src):
    im = Image.open(src).convert('RGBA')
    out = Image.new('RGBA', (96, 192))
    for row in range(4):           # Gemini order: down, up, left, right (same as ours)
        fr = im.crop((row * 48, 0, row * 48 + 48, 48))
        bb = fr.getbbox()
        cx = (bb[0] + bb[2]) // 2
        x0 = max(0, min(16, cx - 16))
        cut = fr.crop((x0, 0, x0 + 32, 48))
        for col in range(3):
            out.alpha_composite(cut, (col * 32, row * 48))
    return out


def main(folders):
    os.makedirs(BACKUP, exist_ok=True)
    open(os.path.join(BACKUP, '.gdignore'), 'w').close()
    for name in RETIRE + list(FACES):
        p = os.path.join(PORTRAITS, name + '.png')
        if os.path.exists(p) and not os.path.exists(os.path.join(BACKUP, name + '.png')):
            shutil.copy2(p, os.path.join(BACKUP, name + '.png'))
    for name in RETIRE:
        for ext in ('.png', '.png.import'):
            p = os.path.join(PORTRAITS, name + ext)
            if os.path.exists(p):
                os.remove(p)
    for game, gem in FACES.items():
        im = Image.open(find(folders, gem)).convert('RGBA')
        assert im.size == (64, 64), (gem, im.size)
        im.save(os.path.join(PORTRAITS, game + '.png'))
    print('faces', len(FACES), 'retired', len(RETIRE))
    for game, gem in BODIES.items():
        person_sheet(find(folders, gem)).save(os.path.join(PEOPLE, game + '.png'))
    print('bodies', len(BODIES))
    for game, gem in BACKGROUNDS.items():
        im = Image.open(find(folders, gem)).convert('RGB')
        assert im.size == (640, 360)
        im.save(os.path.join(BG, game + '_background.png'), optimize=True)
    print('backgrounds', len(BACKGROUNDS))
    g = Image.open(find(folders, 'pause_gauntlet_240x320')).convert('RGBA')
    assert g.size == (240, 320)
    os.makedirs(os.path.join(UI, 'gauntlet'), exist_ok=True)
    for h in GAUNTLET_HEIGHTS:
        w = round(240 * h / 320)
        g.resize((w, h), Image.LANCZOS).save(os.path.join(UI, 'gauntlet', 'hand_%d.png' % h))
    print('gauntlet sizes', GAUNTLET_HEIGHTS)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    main(sys.argv[1:])
