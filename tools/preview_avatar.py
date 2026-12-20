"""Puts Custom Hero parts together the same way the game does (scripts/game/avatar_painter.gd), for checking
by eye and for the docs. Not used by the game.

    python tools/preview_avatar.py            -> tools/preview/avatar_*.png
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from avatar_kit import recolor_gray, outline_color, hexc   # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADIR = os.path.join(ROOT, 'assets', 'avatar')
MAN = json.load(open(os.path.join(ADIR, 'parts.json')))
CELL = {'walk': (32, 48), 'portrait': (64, 64), 'summon': (80, 80)}
_cache = {}


def _img(rel):
    if rel not in _cache:
        _cache[rel] = Image.open(os.path.join(ADIR, rel)).convert('RGBA')
    return _cache[rel]


def pick(look, view, plain=False, expression=''):
    sel = []
    for part in MAN['parts']:
        if part['view'] != view:
            continue
        if part['build'] and part['build'] != look['build']:
            continue
        slot = part['slot']
        if slot == 'body':
            ok = True
        elif slot == 'gauntlet':
            ok = not plain
        else:
            want = look.get(slot)
            if expression == 'startled' and slot == 'eyes':
                want = 'wide'
            if expression == 'startled' and slot == 'mouth':
                want = 'open'
            ok = part['option'] == want
        if ok:
            sel.append(part)
    return sorted(sel, key=lambda q: q['z'])


def outline(img, color, cell):
    w, h = img.size
    a = img.load()
    out = img.copy()
    o = out.load()
    cw, ch = cell
    for y in range(h):
        for x in range(w):
            if a[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and nx // cw == x // cw and ny // ch == y // ch and a[nx, ny][3]:
                    o[x, y] = color
                    break
    return out


def compose(look, view, plain=False, expression=''):
    W, Hh = MAN['views'][view]
    canvas = Image.new('RGBA', (W, Hh), (0, 0, 0, 0))
    cols = look['colors']
    for part in pick(look, view, plain, expression):
        src = _img(part['file'])
        layer = Image.new('RGBA', (W, Hh), (0, 0, 0, 0))
        lp = layer.load()
        for k, chan in enumerate(part['channels']):
            c = hexc(cols[chan])
            panel = src.crop((k * W, 0, (k + 1) * W, Hh)).load()
            for y in range(Hh):
                for x in range(W):
                    g = panel[x, y]
                    if g[3]:
                        lp[x, y] = recolor_gray(g[0], c)
        if part['fixed']:
            k = len(part['channels'])
            fx = src.crop((k * W, 0, (k + 1) * W, Hh))
            layer.alpha_composite(fx)
        oc = part['outline']
        if oc:
            color = hexc(oc) if oc.startswith('#') else outline_color(hexc(cols[oc]))
            ringed = outline(layer, color, CELL[view])
            if part.get('outline_mode') == 'outside':
                # the ring only where nothing is painted yet
                rp, cp_, lp2 = ringed.load(), canvas.load(), layer.load()
                for y in range(Hh):
                    for x in range(W):
                        if rp[x, y][3] and not lp2[x, y][3] and cp_[x, y][3]:
                            rp[x, y] = (0, 0, 0, 0)
            layer = ringed
        canvas.alpha_composite(layer)
    if view == 'summon':
        canvas = canvas.resize((W * 2, Hh * 2), Image.NEAREST)
    return canvas


def merged(look, **changes):
    out = json.loads(json.dumps(look))
    for k, v in changes.items():
        if k == 'colors':
            out['colors'].update(v)
        else:
            out[k] = v
    return out


SAMPLES = [
    merged(MAN['default']),
    merged(MAN['default'], build='slim', hair='long', eyes='big', brows='thin', mouth='smile', face='freckles',
           top='dress', emblem='heart', bottom='skirt', shoes='boots', hat='none', glasses='round', acc='scarf',
           colors={'skin': 'e0a878', 'hair': 'f06a9a', 'hair2': 'f8c0d8', 'eyes': '2c5ca8', 'top': 'f4f4f0',
                   'trim': '9060c0', 'bottom': '9060c0', 'shoes': '5a3a28', 'extra': 'f0d040', 'emblem': 'd84040'}),
    merged(MAN['default'], build='sturdy', hair='mohawk', eyes='sharp', brows='angry', mouth='fang', face='scar',
           facial='stubble', top='armor', emblem='none', bottom='wide', shoes='boots', acc='cape',
           colors={'skin': '8f5c3a', 'hair': 'c83030', 'hair2': 'f09838', 'eyes': 'e0a020', 'top': 'a0a0a8',
                   'trim': 'c8a040', 'bottom': '404048', 'shoes': '5a3a28', 'extra': '8a2028'}),
    merged(MAN['default'], hair='ponytail', eyes='narrow', brows='normal', mouth='smirk', face='paint', top='gi',
           emblem='none', bottom='wide', shoes='sandals', hat='ninja', acc='katana',
           colors={'skin': 'eab48a', 'hair': '1c1418', 'hair2': '3c78d8', 'top': 'f4f4f0', 'trim': '1c1c24',
                   'bottom': '1c1c24', 'shoes': '8a5a38', 'hat': '2c3868', 'extra': 'd84040'}),
    merged(MAN['default'], build='slim', hair='wild', eyes='happy', brows='raised', mouth='grin', face='whiskers',
           top='robe', emblem='star', bottom='pants', shoes='shoes', hat='wizard', glasses='none', acc='wings',
           colors={'skin': 'c8e0a0', 'hair': 'f4f0e0', 'hair2': '30a8c0', 'top': '9060c0', 'trim': 'f0d040',
                   'hat': '2c3868', 'extra': 'f4f4f0', 'emblem': 'f0d040'}),
    merged(MAN['default'], hair='afro', eyes='sleepy', brows='thick', mouth='neutral', face='none', facial='beard',
           top='varsity', emblem='bolt', bottom='cargo', shoes='hightops', hat='none', glasses='shades', acc='backpack',
           colors={'skin': '5a3a26', 'hair': '1c1418', 'hair2': '3a2818', 'top': 'd84040', 'trim': 'f4f4f0',
                   'bottom': 'c8b088', 'shoes': 'f4f4f0', 'extra': '2a5a30', 'emblem': 'f0d040'}),
]


def board(looks, scale=3):
    """Walk sheet + portrait + startled portrait + summon frame 2, per look, on one picture."""
    rows = []
    for lk in looks:
        walk = compose(lk, 'walk').resize((96 * scale, 192 * scale), Image.NEAREST)
        por = compose(lk, 'portrait').resize((64 * scale, 64 * scale), Image.NEAREST)
        por2 = compose(lk, 'portrait', expression='startled').resize((64 * scale, 64 * scale), Image.NEAREST)
        summ = compose(lk, 'summon')
        rows.append((walk, por, por2, summ))
    w = 96 * scale + 64 * scale + 640 + 40
    h = sum(192 * scale + 10 for _ in rows)
    out = Image.new('RGBA', (w, h), (104, 152, 96, 255))
    y = 0
    for walk, por, por2, summ in rows:
        out.alpha_composite(walk, (0, y))
        out.alpha_composite(por, (96 * scale + 10, y))
        out.alpha_composite(por2, (96 * scale + 10, y + 64 * scale + 6))
        out.alpha_composite(summ, (96 * scale + 64 * scale + 20, y + 192 * scale - 160 - 10))
        y += 192 * scale + 10
    return out


def write_refs():
    """Reference pictures for tests/avatar_test.gd: the game must paint exactly these."""
    out = os.path.join(ROOT, 'tests', 'avatar_ref')
    os.makedirs(out, exist_ok=True)
    looks = SAMPLES[:4]
    for i, lk in enumerate(looks):
        compose(lk, 'walk').save(os.path.join(out, 'look%d_walk.png' % i))
        compose(lk, 'walk', plain=True).save(os.path.join(out, 'look%d_walk_plain.png' % i))
        compose(lk, 'portrait').save(os.path.join(out, 'look%d_portrait.png' % i))
        compose(lk, 'portrait', expression='startled').save(os.path.join(out, 'look%d_portrait_startled.png' % i))
        compose(lk, 'summon').save(os.path.join(out, 'look%d_summon.png' % i))
    with open(os.path.join(out, 'looks.json'), 'w') as fh:
        json.dump(looks, fh, indent=1)
    print('wrote references for %d looks' % len(looks))


def main():
    if '--refs' in sys.argv:
        write_refs()
        return
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    looks = SAMPLES if len(sys.argv) < 2 else [SAMPLES[int(i)] for i in sys.argv[1:]]
    for i in range(0, len(looks), 3):
        board(looks[i:i + 3]).save(os.path.join(ROOT, 'tools', 'preview', 'avatar_samples_%d.png' % (i // 3)))
    print('ok')


if __name__ == '__main__':
    main()
