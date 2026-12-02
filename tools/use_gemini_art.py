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

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402  (every Gemini picture loses its sparkle mark)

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
    im = gemini_open(src).convert('RGBA')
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
    astra = ['hale', 'hale_worried', 'mom', 'mom_amused', 'player', 'player_startled', 'nurse', 'clerk', 'ranger', 'mayor', 'lady']
    for name in RETIRE + astra:   # only Astra's faces are backed up
        p = os.path.join(PORTRAITS, name + '.png')
        if os.path.exists(p) and not os.path.exists(os.path.join(BACKUP, name + '.png')):
            shutil.copy2(p, os.path.join(BACKUP, name + '.png'))
    for name in RETIRE:
        for ext in ('.png', '.png.import'):
            p = os.path.join(PORTRAITS, name + ext)
            if os.path.exists(p):
                os.remove(p)
    for game, gem in FACES.items():
        im = gemini_open(find(folders, gem)).convert('RGBA')
        if game.startswith('hale'):
            im = _fill_coat(im)
        im = _clean_edges(im)
        assert im.size == (64, 64), (gem, im.size)
        im.save(os.path.join(PORTRAITS, game + '.png'))
    print('faces', len(FACES), 'retired', len(RETIRE))
    for game, gem in BODIES.items():
        person_sheet(find(folders, gem)).save(os.path.join(PEOPLE, game + '.png'))
    print('bodies', len(BODIES))
    for game, gem in BACKGROUNDS.items():
        im = gemini_open(find(folders, gem)).convert('RGB')
        assert im.size == (640, 360)
        im.save(os.path.join(BG, game + '_background.png'), optimize=True)
    print('backgrounds', len(BACKGROUNDS))
    g = _clean_edges(gemini_open(find(folders, 'pause_gauntlet_240x320')).convert('RGBA'))
    assert g.size == (240, 320)
    os.makedirs(os.path.join(UI, 'gauntlet'), exist_ok=True)
    for h in GAUNTLET_HEIGHTS:
        w = round(240 * h / 320)
        g.resize((w, h), Image.NEAREST).save(os.path.join(UI, 'gauntlet', 'hand_%d.png' % h))
    print('gauntlet sizes', GAUNTLET_HEIGHTS)
    cutscene_gauntlet(folders)


# ---------------------------------------------------------------- the cutscene gauntlet close-up
# Gemini's 240x320 gauntlet is drawn 1:1 (crisp pixels) at HAND_AT on a new backdrop. Hole centres in the picture
# (found from its dark pixels) and the size each Stone gem is drawn at (w, h) to sit inside its hole.
HAND_AT = (200, 8)
CUT_SOCKETS = {'reality': ((52, 177), (9, 13)), 'soul': ((95, 129), (13, 17)), 'time': ((127, 123), (13, 17)),
               'mind': ((160, 127), (13, 17)), 'space': ((190, 136), (13, 17)), 'power': ((138, 175), (23, 30))}
GEMS = {'soul': 'stone_soul_orange_32x32', 'time': 'stone_time_green_32x32', 'mind': 'stone_mind_yellow_32x32',
        'space': 'stone_space_blue_32x32', 'power': 'stone_power_purple_32x32', 'reality': 'stone_reality_red_32x32'}
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def _clean_edges(im):
    """Hard alpha, and no white fringe on the outline. Gemini draws on a white/grey sheet and cuts it out, which
    leaves light grey pixels stuck to the outside of the dark outline, plus tiny loose specks. Removed here:
    - pale, greyish pixels on the outer edge (3 layers deep) that sit next to a clearly darker pixel (they are outside the outline);
      white hair or a white shirt is kept, because its neighbours are just as light;
    - pale greyish edge pixels with no colour at all hanging off the shape by one side (spurs);
    - 1-pixel-wide pale lines between two dark outlines (eaten from the open end);
    - loose islands of 4 pixels or fewer."""
    import numpy as np
    a = np.array(im.convert('RGBA')).astype(int)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    rgb = a[..., :3]
    lum = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    pale = ((lum > 120) & (sat < 44)) | ((lum > 85) & (sat < 24))
    H, W = lum.shape
    offs = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]

    def shifted(arr, dy, dx, fill):
        out = np.full_like(arr, fill)
        ys, yd = (slice(0, H - dy), slice(dy, H)) if dy >= 0 else (slice(-dy, H), slice(0, H + dy))
        xs, xd = (slice(0, W - dx), slice(dx, W)) if dx >= 0 else (slice(-dx, W), slice(0, W + dx))
        out[yd, xd] = arr[ys, xs]
        return out

    for rnd in range(40):
        solid = a[..., 3] > 0
        n4 = sum(shifted(solid, dy, dx, True).astype(int) for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)])
        edge = solid & (n4 < 4)
        darker = np.zeros_like(solid)
        for dy, dx in offs:
            ns = shifted(solid, dy, dx, False)
            nl = shifted(lum, dy, dx, 0.0)
            darker |= ns & (nl < lum - 55)
        # thin pale slivers squeezed between two dark outlines (between the fingers) are eaten from the open end
        dk = lambda dy, dx: shifted(solid, dy, dx, False) & (shifted(lum, dy, dx, 0.0) < lum - 55)
        sliver = (dk(0, -1) & dk(0, 1)) | (dk(-1, 0) & dk(1, 0))
        kill = edge & pale & ((darker | (n4 <= 1)) if rnd < 3 else sliver)
        if not kill.any():
            break
        a[kill, 3] = 0
    # loose specks
    solid = a[..., 3] > 0
    seen = np.zeros_like(solid)
    for y0 in range(H):
        for x0 in range(W):
            if solid[y0, x0] and not seen[y0, x0]:
                stack, comp = [(y0, x0)], []
                seen[y0, x0] = True
                while stack:
                    y, x = stack.pop()
                    comp.append((y, x))
                    for dy, dx in offs:
                        yy, xx = y + dy, x + dx
                        if 0 <= yy < H and 0 <= xx < W and solid[yy, xx] and not seen[yy, xx]:
                            seen[yy, xx] = True
                            stack.append((yy, xx))
                if len(comp) <= 4:
                    for y, x in comp:
                        a[y, x, 3] = 0
    a[a[..., 3] == 0, :3] = 0
    return Image.fromarray(a.astype('uint8'), 'RGBA')


def _fill_coat(im, top=38):
    """Gemini cut Hale's white lab coat out together with the white sheet behind him, so only the coat's fold lines
    were left (you could see through his coat). Below the neck, every gap between the outermost coat lines of a
    row is filled with lab-coat white, a little shaded on the side away from the light (top-left)."""
    import numpy as np
    a = np.array(im.convert('RGBA'))
    H, W = a.shape[:2]
    for y in range(top, H):
        xs = np.nonzero(a[y, :, 3] > 0)[0]
        if len(xs) < 2:
            continue
        for x in range(xs[0], xs[-1] + 1):
            if a[y, x, 3] == 0:
                a[y, x] = (236, 238, 246, 255) if x < xs[0] + (xs[-1] - xs[0]) * 0.72 else (204, 208, 224, 255)
    return Image.fromarray(a, 'RGBA')


def cutscene_backdrop(glow_c):
    import math
    import random
    import numpy as np
    W, H = 640, 360
    y, x = np.mgrid[0:H, 0:W].astype(float)
    top, bot = np.array([10, 9, 34.0]), np.array([46, 18, 66.0])
    img = top[None, None, :] * (1 - y / H)[..., None] + bot[None, None, :] * (y / H)[..., None]
    cx, cy = glow_c
    d = np.hypot(x - cx, (y - cy) * 1.15)
    ang = np.arctan2(y - cy, x - cx)
    rays = (np.cos(ang * 9 + 0.4) > 0.55).astype(float) * np.clip(1 - d / 420, 0, 1) * 0.16
    glow = np.clip(1 - d / 260, 0, 1) ** 1.6 * 0.62 + np.clip(1 - d / 120, 0, 1) ** 2 * 0.3 + rays
    thr = np.array(BAYER)[(y.astype(int) % 4), (x.astype(int) % 4)] / 16.0
    q = np.floor(glow * 6 + thr) / 6          # banded + dithered, like hand-made pixel light
    gold = np.array([255, 196, 92.0])
    img = img + (gold[None, None, :] - img) * np.clip(q, 0, 1)[..., None] * 0.85
    out = Image.fromarray(np.clip(img, 0, 255).astype('uint8'), 'RGB').convert('RGBA')
    px = out.load()
    rnd = random.Random(7)
    for _ in range(150):
        sx, sy = rnd.randrange(W), rnd.randrange(H)
        if math.hypot(sx - cx, sy - cy) < 150:
            continue
        b = rnd.choice([120, 160, 210, 255])
        px[sx, sy] = (b, b, min(255, b + 20), 255)
    for _ in range(14):                       # a few four-point twinkles
        sx, sy = rnd.randrange(8, W - 8), rnd.randrange(8, 250)
        if math.hypot(sx - cx, sy - cy) < 170:
            continue
        for k in range(-2, 3):
            c = (255, 240, 200, 255) if k == 0 else (200, 190, 230, 255)
            px[sx + k, sy] = c
            px[sx, sy + k] = c
    return out


def cutscene_gauntlet(folders):
    import json
    hand = _clean_edges(gemini_open(find(folders, 'pause_gauntlet_240x320')).convert('RGBA'))
    big = CUT_SOCKETS['power'][0]
    bg = cutscene_backdrop((HAND_AT[0] + big[0], HAND_AT[1] + big[1] - 10))
    bg.alpha_composite(hand, HAND_AT)
    story = os.path.join(ROOT, 'assets', 'story')
    bg.convert('RGB').save(os.path.join(story, 'gauntlet.png'), optimize=True)
    os.makedirs(os.path.join(story, 'stones'), exist_ok=True)
    sockets = {}
    for sid, ((hx, hy), (w, h)) in CUT_SOCKETS.items():
        gem = gemini_open(find(folders, GEMS[sid])).convert('RGBA')
        gem = gem.crop(gem.getbbox())
        if gem.size != (w, h):
            gem = gem.resize((w, h), Image.LANCZOS)
            import numpy as np
            a = np.array(gem)
            a[..., 3] = np.where(a[..., 3] >= 110, 255, 0)
            gem = Image.fromarray(a, 'RGBA')
        gem.save(os.path.join(story, 'stones', sid + '.png'))
        sockets[sid] = [HAND_AT[0] + hx, HAND_AT[1] + hy, max(w, h) // 2 + 1]
    lp = os.path.join(ROOT, 'data', 'story', 'cutscene.json')
    layout = json.load(open(lp, encoding='utf-8'))
    layout['sockets'] = sockets
    layout['_help'] = ('window = the see-through glass in the bedroom pictures (tools/make_cutscene.py); sockets = where each '
                       'Stone sits on gauntlet.png (x, y, radius) and stones/<id>.png is its gem (tools/use_gemini_art.py).')
    with open(lp, 'w', encoding='utf-8') as f:
        json.dump(layout, f, indent=1)
    preview = bg.copy()
    for sid, (sx, sy, r) in sockets.items():
        g = Image.open(os.path.join(story, 'stones', sid + '.png'))
        preview.alpha_composite(g, (sx - g.width // 2, sy - g.height // 2))
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    preview.save(os.path.join(ROOT, 'tools', 'preview', 'cutscene_gauntlet_lit.png'))
    print('cutscene gauntlet + 6 gems')


if __name__ == '__main__':
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    main(sys.argv[1:])
