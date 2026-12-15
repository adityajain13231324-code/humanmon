"""Copies the owner's Gemini packs 2 and 3 into the game (faces, Kogane walkers, battle backdrops, icons, Town Map).

    python tools/use_gemini_packs_2_3.py <unzipped pack folder> [more folders...]

Pass the unzipped folders (each holds gemini_pack_2/ or gemini_pack_3/). Only PNGs are read; nothing inside the
packs is run. Every picture goes through gemini_open() first (removes Gemini's sparkle mark, owner rule).
Pictures for parts of the game that aren't built yet (the Rival, partner walkers, Chapter 2, field powers, emotes,
chapter cards, new Blots, round-2 icons) are not copied here; they wait in the owner's gemini_pack folders.
"""
import glob
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
import apply_hand_fixes   # pixel fixes made by hand (tools/hand_fixes.json) go back in after a remake

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORTRAITS = os.path.join(ROOT, 'assets', 'portraits')
PEOPLE = os.path.join(ROOT, 'assets', 'overworld', 'people')
BG = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
ICONS = os.path.join(ROOT, 'assets', 'ui', 'icons')
UI = os.path.join(ROOT, 'assets', 'ui')
PREVIEW = os.path.join(ROOT, 'tools', 'preview')

# 3x3 portrait sheets, reading order -> game face file ('' = not used)
SHEETS = {
    'portraits_sheet_A': ['kogane_haru', 'kogane_mart_clerk', 'kogane_sora', 'kogane_kiku', 'kogane_mart_shopper',
                          'kogane_gate', 'kogane_monk', 'kogane_fisher', 'kogane_elder'],
    'portraits_sheet_B': ['kogane_student', 'kogane_kaito', 'kogane_jogger', 'kogane_shopper', 'kogane_girl',
                          'kogane_farmer', 'kogane_painter', 'kogane_vendor', 'kogane_lantern'],
    'portraits_sheet_C': ['kogane_kid2', 'kogane_traveller', 'kogane_mio', 'kogane_ren', 'kogane_worker',
                          'windline_tetsu', 'kogane_aya', 'route1_mara', 'route1_kenji'],
    # Mood faces: only the ones that still look like the same person as their main face. Gemini changed Kaito's
    # hair colour, gave Fumiko Kiku's bun, and changed Sora's and Mara's clothes, so those four are left out.
    # Tetsu's worried and Ayame's surprised faces are framed much closer than their main ones, so the face would
    # jump mid-conversation: left out too.
    'portraits_sheet_D_moods': ['', '', '', '', '', 'kogane_girl_happy',
                                '', '', 'route1_kenji_laughing'],
}
WALKERS = ['kogane_kaito', 'kogane_elder', 'kogane_monk', 'kogane_gate', 'kogane_lantern', 'kogane_mart_clerk']
BACKDROPS = {'kogane_street': 'battle_bg_kogane_street', 'kogane_dojo': 'battle_bg_kogane_dojo',
             'windline_ridge': 'battle_bg_windline_ridge', 'kogane_shrine': 'battle_bg_kogane_shrine',
             'comet_hollow': 'battle_bg_comet_hollow'}
CURE_ICONS = ['item_burn_balm', 'item_jolt_tonic', 'item_clear_charm']
FACE = 64
BOARD = (368, 268)   # the Town Map's land area: world_map_screen.gd BOARD (384x284) shrunk by its 8 px frame


def find(folders, name):
    for f in folders:
        hits = sorted(glob.glob(os.path.join(f, '**', name + '.png'), recursive=True))
        hits = [h for h in hits if 'ready_' not in h]
        if hits:
            return hits[0]
    raise SystemExit('missing ' + name)


def _is_white(rgb, tol):
    return (rgb.min(axis=2) >= 255 - tol) & ((rgb.max(axis=2) - rgb.min(axis=2)) < 18)


def cut_out(im, tol=26, open_bottom=False):
    """Turns the flat white sheet background transparent: flood fill from the edges over near-white pixels.
    White clothes inside the navy outline are kept because the fill can't cross the outline.
    open_bottom: the picture is a bust whose clothes are cut off flat at the bottom with no outline there, so the
    white strip under it is trimmed first and the fill never starts from the bottom edge (it would run up into a
    white shirt)."""
    if open_bottom:
        rgb = np.array(im.convert('RGB')).astype(int)
        rows = np.where((~_is_white(rgb, tol)).any(axis=1))[0]
        im = im.crop((0, 0, im.width, int(rows[-1]) + 1))
    a = np.array(im.convert('RGBA'))
    rgb = a[..., :3].astype(int)
    white = _is_white(rgb, tol)
    H, W = white.shape
    bg = np.zeros_like(white)
    stack = [(y, x) for y in range(H) for x in (0, W - 1) if white[y, x]] + \
            [(y, x) for x in range(W) for y in ((0,) if open_bottom else (0, H - 1)) if white[y, x]]
    for y, x in stack:
        bg[y, x] = True
    while stack:
        y, x = stack.pop()
        for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= yy < H and 0 <= xx < W and white[yy, xx] and not bg[yy, xx]:
                bg[yy, xx] = True
                stack.append((yy, xx))
    a[bg, 3] = 0
    return Image.fromarray(a, 'RGBA')


def shrink(im, size):
    """Downscales cut-out pixel art: colour from a premultiplied box filter, then hard alpha.
    Each channel is shrunk on its own (as a float image): Pillow premultiplies RGBA by itself when resizing, so
    premultiplying here as well and resizing as RGBA counted the see-through part twice and made every edge pixel
    up to twice too bright (a light rim round every cut-out)."""
    a = np.array(im.convert('RGBA')).astype(np.float32)
    al = a[..., 3] / 255.0
    planes = [a[..., k] * al for k in range(3)] + [a[..., 3]]
    small = np.stack([np.array(Image.fromarray(p, 'F').resize(size, Image.BOX)) for p in planes], axis=-1)
    alpha = small[..., 3]
    cover = np.maximum(alpha / 255.0, 1e-6)
    small[..., :3] = np.where(alpha[..., None] > 0, small[..., :3] / cover[..., None], 0)
    small[..., 3] = np.where(alpha >= 110, 255, 0)
    return Image.fromarray(np.clip(np.round(small), 0, 255).astype('uint8'), 'RGBA')


def portrait(cell):
    """One sheet cell -> a 64x64 face: shoulders on the bottom edge, head 2 px from the top, centred on the head."""
    c = cut_out(cell, open_bottom=True)
    x0, y0, x1, y1 = c.getbbox()
    c = c.crop((x0, y0, x1, y1))
    h = y1 - y0
    scale = (FACE - 2) / h
    w = round(c.width * scale)
    small = shrink(c, (w, FACE - 2))
    out = Image.new('RGBA', (FACE, FACE))
    # centre on the head (top third of the picture) so wide shoulders are trimmed evenly
    head = np.array(small)[: (FACE - 2) // 3, :, 3] > 0
    cols = np.where(head.any(axis=0))[0]
    cx = (cols[0] + cols[-1]) // 2 if len(cols) else w // 2
    out.alpha_composite(small, (FACE // 2 - cx, 2))
    return _clean_edges(out)


def faces(folders):
    n = 0
    for sheet, names in SHEETS.items():
        im = gemini_open(find(folders, sheet)).convert('RGBA')
        cw, ch = im.width / 3, im.height / 3
        for i, name in enumerate(names):
            if not name:
                continue
            cell = im.crop((round((i % 3) * cw), round((i // 3) * ch), round((i % 3 + 1) * cw), round((i // 3 + 1) * ch)))
            portrait(cell).save(os.path.join(PORTRAITS, name + '.png'))
            n += 1
    print('faces', n)


def figure_columns(im, cols=3):
    """Where the figures really stand on a cut-out walking sheet: the x of each column's middle, as an even grid
    (start + i * step) fitted to the gaps between the figures in every row. None if a row doesn't show `cols`
    figures with clear gaps between them."""
    a = np.array(im)[..., 3] > 0
    rh = im.height / 4
    starts, steps = [], []
    for r in range(4):
        used = a[round(r * rh):round((r + 1) * rh)].any(0)
        runs, x = [], 0
        while x < len(used):   # runs of used columns, ignoring specks narrower than 3% of the sheet
            if used[x]:
                e = x
                while e < len(used) and used[e]:
                    e += 1
                if e - x >= im.width * 0.03:
                    runs.append((x, e - 1))
                x = e
            else:
                x += 1
        if len(runs) != cols:
            return None
        mids = [(s + e) / 2 for s, e in runs]
        step = (mids[-1] - mids[0]) / (cols - 1)
        steps.append(step)
        starts.extend(m - i * step for i, m in enumerate(mids))
    return float(np.median(starts)), float(np.median(steps))


def walker(src):
    """A 3x4 walking sheet -> 96x192 (32x48 frames), feet on the bottom of each frame.
    A sheet with 2:3 cells and the figures in the middle of them (pack 2) is cut in thirds and shrunk. Any other
    (pack 3's second roll: square cells, figures in the left three quarters, pixel art drawn at 4.5 x its size) is
    read back as pixel art: pixel_art_walker()."""
    raw = gemini_open(src).convert('RGBA')
    im = cut_out(raw)
    cw, ch = im.width / 3, im.height / 4
    grid = figure_columns(im)
    if grid is not None:
        start, step = grid
        off_centre = max(abs(start + c * step - (c + 0.5) * cw) for c in range(3))
        if abs(cw / ch - 2 / 3) > 0.02 or off_centre > cw * 0.04:
            return pixel_art_walker(raw)
    out = Image.new('RGBA', (96, 192))
    for r in range(4):
        for c in range(3):
            cell = im.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)))
            out.alpha_composite(shrink(cell, (32, 48)), (c * 32, r * 48))
    return _clean_edges(out)


def pixel_art_walker(raw):
    """A walking sheet that is pixel art blown up by Gemini, made without blending a single pixel (tools/pixel_grid.py):
    the drawing is read back at its own size, the white sheet outside its dark outline taken away (nothing inside the
    outline is touched), and the whole sheet shrunk so a row is 48 px tall, keeping the outline unbroken. Each frame is
    then cut 32 px wide round where the figures stand, with every row's feet on the frame's second-last line. The
    automatic edge cleaner is not used: there are no blended edges to clean, and it could take pale hair or skin."""
    from fractions import Fraction
    import pixel_grid
    rgb = np.array(raw.convert('RGB'))
    nat, _ = pixel_grid.native(rgb, pixel_grid.fit_grid(rgb))
    art = pixel_grid.clear_background(nat)
    k = Fraction(48 * 4, art.shape[0]).limit_denominator(8)
    small = pixel_grid.shrink_art(art, k.numerator, k.denominator)
    sheet = Image.fromarray(small, 'RGBA')
    grid = figure_columns(sheet)
    if grid is None:
        raise SystemExit('pixel_art_walker: could not find three figures in every row')
    start, step = grid
    solid = small[..., 3] > 0
    rh = small.shape[0] / 4
    rows = []
    for r in range(4):
        top = round(r * rh)
        band = solid[top:round((r + 1) * rh)]
        lab, n = ndimage.label(band)
        sizes = ndimage.sum(band, lab, range(1, n + 1)) if n else []
        keep = np.isin(lab, [i + 1 for i, sz in enumerate(sizes) if sz >= 40])   # the figures, not specks off the sheet
        used = np.nonzero(keep.any(1))[0]
        rows.append((top, keep, int(used.min()), int(used.max())))
    # feet on the second-last line like everyone else, or the last one if a figure needs all 48 lines (Jun's hair)
    foot_line = 46 if max(feet - head + 1 for _, _, head, feet in rows) <= 47 else 47
    out = Image.new('RGBA', (96, 192))
    for r, (top, keep, head, feet) in enumerate(rows):
        piece = small[top:round((r + 1) * rh)].copy()
        piece[~keep] = 0
        for c in range(3):
            left = round(start + c * step - 16)
            frame = Image.fromarray(piece, 'RGBA').crop((left, feet - foot_line, left + 32, feet - foot_line + 48))
            out.alpha_composite(frame, (c * 32, r * 48))
    return out


def walkers(folders):
    for name in WALKERS:
        walker(find(folders, 'walk_' + name)).save(os.path.join(PEOPLE, name + '.png'))
    print('walkers', len(WALKERS))


def backdrops(folders):
    for game, gem in BACKDROPS.items():
        im = gemini_open(find(folders, gem)).convert('RGB').resize((640, 360), Image.LANCZOS)
        im.save(os.path.join(BG, game + '_background.png'), optimize=True)
    print('backdrops', len(BACKDROPS))


def icons_in_a_row(src, names, size=24):
    """Icons side by side on white -> one size x size icon each (biggest one fills the square)."""
    im = cut_out(gemini_open(src).convert('RGBA'))
    a = np.array(im)[..., 3] > 0
    cols = np.where(a.any(axis=0))[0]
    groups, start = [], cols[0]
    for p, q in zip(cols, cols[1:]):
        if q - p > 20:
            groups.append((start, p + 1))
            start = q
    groups.append((start, cols[-1] + 1))
    assert len(groups) == len(names), (src, len(groups))
    boxes = [im.crop((g0, 0, g1, im.height)).getbbox() for g0, g1 in groups]
    side = max(max(b[2] - b[0], b[3] - b[1]) for b in boxes)
    for (g0, _), b, name in zip(groups, boxes, names):
        piece = im.crop((g0 + b[0], b[1], g0 + b[2], b[3]))
        k = (size - 2) / side
        small = shrink(piece, (max(1, round(piece.width * k)), max(1, round(piece.height * k))))
        out = Image.new('RGBA', (size, size))
        out.alpha_composite(small, ((size - small.width) // 2, (size - small.height) // 2))
        _clean_edges(out).save(os.path.join(ICONS, name + '.png'))
    print('icons', len(names))


def town_map(folders):
    im = gemini_open(find(folders, 'town_map_board')).convert('RGB').resize(BOARD, Image.LANCZOS)
    im.save(os.path.join(UI, 'town_map_board.png'), optimize=True)
    print('town map board', BOARD)


def preview():
    os.makedirs(PREVIEW, exist_ok=True)
    names = [n for ns in SHEETS.values() for n in ns if n]
    W = Image.new('RGBA', (9 * 136, ((len(names) + 8) // 9) * 136 + 200), (70, 86, 120, 255))
    for i, n in enumerate(names):
        W.alpha_composite(Image.open(os.path.join(PORTRAITS, n + '.png')).resize((128, 128), Image.NEAREST),
                          (4 + (i % 9) * 136, 4 + (i // 9) * 136))
    y = 4 + ((len(names) + 8) // 9) * 136
    for i, n in enumerate(WALKERS):
        W.alpha_composite(Image.open(os.path.join(PEOPLE, n + '.png')).crop((0, 0, 96, 48)).resize((192, 96), Image.NEAREST),
                          (4 + i * 200, y))
    for i, n in enumerate(CURE_ICONS):
        W.alpha_composite(Image.open(os.path.join(ICONS, n + '.png')).resize((72, 72), Image.NEAREST), (4 + i * 80, y + 110))
    W.save(os.path.join(PREVIEW, 'gemini_packs_2_3.png'))


def main(folders):
    faces(folders)
    walkers(folders)
    backdrops(folders)
    icons_in_a_row(find(folders, 'item_icons_cures'), CURE_ICONS)
    town_map(folders)
    apply_hand_fixes.apply_all()
    preview()


if __name__ == '__main__':
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    main(sys.argv[1:])
