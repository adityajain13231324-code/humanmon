"""Puts back the pixel fixes that were made by hand (tools/hand_fixes.json).

Some pictures were fixed pixel by pixel after looking at them zoomed in: a hair outline the automatic edge cleaner
broke, a bun or a shoe touching the edge of its frame with no outline, white paper left between hair spikes. The fixes
are written down as exact pixels, so they're never guessed. The tools that make those pictures call apply_all() at the
end, so remaking a picture doesn't undo a fix, and tests/white_edges_test.py fails if a fix goes missing.

Run it by hand any time:  python tools/apply_hand_fixes.py
"""
import json
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXES = os.path.join(ROOT, 'tools', 'hand_fixes.json')


def load():
    return {k: v for k, v in json.load(open(FIXES, encoding='utf-8')).items() if not k.startswith('_')}


def _rgba(colour):
    return tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def wrong_pixels(rel, fix):
    """[(x, y)] of the fixes that aren't in the picture right now."""
    px = Image.open(os.path.join(ROOT, rel)).convert('RGBA').load()
    bad = [(x, y) for x, y, c in fix['set'] if px[x, y] != _rgba(c)]
    return bad + [(x, y) for x, y in fix['clear'] if px[x, y][3] != 0]


def apply_all(quiet=False):
    """Puts every fix in place. Returns how many pictures changed."""
    changed = 0
    for rel, fix in load().items():
        path = os.path.join(ROOT, rel)
        if not os.path.exists(path):
            continue
        im = Image.open(path).convert('RGBA')
        px = im.load()
        n = 0
        for x, y, c in fix['set']:
            if px[x, y] != _rgba(c):
                px[x, y] = _rgba(c)
                n += 1
        for x, y in fix['clear']:
            if px[x, y][3] != 0:
                px[x, y] = (0, 0, 0, 0)
                n += 1
        if n:
            im.save(path)
            changed += 1
            if not quiet:
                print('hand fixes: %d pixels put back in %s' % (n, rel))
    return changed


if __name__ == '__main__':
    print('hand fixes: %d pictures changed' % apply_all())
