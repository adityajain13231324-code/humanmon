"""Turns the owner's sprite-studio pages in models/ into battle sheets for the game.

    python tools/import_model_sheets.py

1. Opens every models/*.html and models/chatgpt models/*.html in hidden Chrome (tools/export_model_sheets.mjs)
   and saves each sheet the page can export (all colour versions) into tools/preview/model_sheets/.
2. Copies the ones the game uses into assets/battle/sheets/ (see PICK below).
Needs Node.js and Google Chrome (both already on the owner's PC). The pages are the owner's own art.
"""
import glob
import os
import shutil
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP = os.path.join(ROOT, 'tools', 'preview', 'model_sheets')
OUT = os.path.join(ROOT, 'assets', 'battle', 'sheets')

# game file -> exported file. 128x128 frames (768x512 sheets) from the ChatGPT pages where they exist.
PICK = {
    'iron_man.png': 'armored_hero_classic_768x512.png',
    'iron_man_war_machine.png': 'armored_hero_warmachine_768x512.png',
    'captain_america.png': 'captain_america_128_classic_768x512.png',
    'captain_america_surge.png': 'captain_america_128_super_soldier_surge_768x512.png',
    'thor.png': 'thor_128_classic_768x512.png',
    'thor_thunder_god.png': 'thor_128_thunder_god_768x512.png',
    'spider_man.png': 'spider_hero_classic_768x512.png',
    'spider_man_symbiote.png': 'spider_hero_symbiote_768x512.png',
    'edward_elric.png': 'edward_elric_classic_768x512.png',
    'edward_elric_automail.png': 'edward_elric_automail_blade_768x512.png',
    'flash.png': 'the_flash_classic_768x512.png',
    'flash_speed_force.png': 'the_flash_speed_force_768x512.png',
    'batman.png': 'batman_classic_768x512.png',
    'batman_armoured.png': 'batman_armoured_batsuit_768x512.png',
    'black_widow.png': 'black_widow_128_classic_768x512.png',
    'black_widow_overcharge.png': 'black_widow_128_widows_bite_overcharge_768x512.png',
    'deadpool.png': 'deadpool_classic_768x512.png',
    'deadpool_x_force.png': 'deadpool_x_force_suit_768x512.png',
}


def main():
    pages = sorted(glob.glob(os.path.join(ROOT, 'models', '*.html'))) + sorted(glob.glob(os.path.join(ROOT, 'models', 'chatgpt models', '*.html')))
    subprocess.run(['node', os.path.join(ROOT, 'tools', 'export_model_sheets.mjs'), TMP] + pages, check=True, timeout=300)
    for dst, src in PICK.items():
        shutil.copyfile(os.path.join(TMP, src), os.path.join(OUT, dst))
        print('copied', src, '->', dst)


if __name__ == '__main__':
    main()
