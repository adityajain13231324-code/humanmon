"""Copies parts of the owner's Gemini pack 6 into the game.

    python tools/use_gemini_pack_6.py <folder with the unzipped pack 6 pictures>

item_icons_round4.png (a 4 x 2 sheet on white) -> 24x24 icons.
  Top row:    Power Tonic, Guard Tonic, Swift Tonic, Star Salve  -> assets/ui/icons/item_<id>.png
              (replaces the stand-ins drawn by tools/make_tonic_icons.py; running that script overwrites these)
  Bottom row: TRANSFORM, SCAN, ULTIMATE, TEAM-UP                 -> assets/ui/icons/special_<id>.png
trainer_<jun|mara|kenji|kaito>.png -> assets/battle/trainers/<name>.png, 160 px tall, flipped to face the
  player (the battle slide-in before a trainer sends out their hero).
player_throw.png (4 back-view frames: the player raising the gauntlet) -> assets/battle/trainers/player_summon.png,
  4 frames of 160x160 in a row (the gauntlet summon at the start of a Story battle).
summary_page_frame.png -> assets/ui/summary_frame.png (640x360): the hero SUMMARY page (Esc menu > TEAM).
  A faint leftover sparkle in the bottom-right panel is painted over with the flat panel next to it.
ultimate_backdrops.png (6 bursts stacked on white: red, blue, green, gold, orange, purple)
  -> assets/battle/ultimate/<reality|space|time|mind|soul|power>.png (640x360), the scene behind an ULTIMATE.
Every picture goes through gemini_open() (Gemini watermark removal), like all Gemini art.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_watermark import gemini_open  # noqa: E402
from use_gemini_art import _clean_edges  # noqa: E402
from use_gemini_packs_2_3 import ICONS, ROOT, cut_out, find, shrink  # noqa: E402

TRAINERS = os.path.join(ROOT, "assets", "battle", "trainers")
ULTIMATE = os.path.join(ROOT, "assets", "battle", "ultimate")
ULTIMATE_ORDER = ["reality", "space", "time", "mind", "soul", "power"]   # the Stone colours, top to bottom
TRAINER_HEIGHT = 160
SUMMON_FRAME = 160

ROWS = [
    ["item_power_tonic", "item_guard_tonic", "item_swift_tonic", "item_star_salve"],
    ["special_transform", "special_scan", "special_ultimate", "special_teamup"],
]


def _runs(mask, gap):
    """Start/end of each stretch of True values, joining stretches closer than `gap`."""
    idx = np.where(mask)[0]
    out, start = [], idx[0]
    for p, q in zip(idx, idx[1:]):
        if q - p > gap:
            out.append((start, p + 1))
            start = q
    out.append((start, idx[-1] + 1))
    return out


def icon_grid(src, rows, size=24):
    im = cut_out(gemini_open(src).convert("RGBA"))
    alpha = np.array(im)[..., 3] > 0
    row_spans = _runs(alpha.any(axis=1), 20)
    assert len(row_spans) == len(rows), (src, len(row_spans))
    pieces = []
    for (y0, y1), names in zip(row_spans, rows):
        col_spans = _runs(alpha[y0:y1].any(axis=0), 20)
        assert len(col_spans) == len(names), (src, y0, len(col_spans))
        for (x0, x1), name in zip(col_spans, names):
            box = im.crop((x0, y0, x1, y1)).getbbox()
            pieces.append((name, im.crop((x0 + box[0], y0 + box[1], x0 + box[2], y0 + box[3]))))
    side = max(max(p.width, p.height) for _, p in pieces)   # the biggest icon fills the square
    for name, piece in pieces:
        k = (size - 2) / side
        small = shrink(piece, (max(1, round(piece.width * k)), max(1, round(piece.height * k))))
        out = Image.new("RGBA", (size, size))
        out.alpha_composite(small, ((size - small.width) // 2, (size - small.height) // 2))
        _clean_edges(out).save(os.path.join(ICONS, name + ".png"))
    print("icons", len(pieces))


def trainers(folders):
    os.makedirs(TRAINERS, exist_ok=True)
    for name in ["jun", "mara", "kenji", "kaito"]:
        im = cut_out(gemini_open(find(folders, "trainer_" + name)).convert("RGBA"))
        im = im.crop(im.getbbox())
        k = TRAINER_HEIGHT / im.height
        small = shrink(im, (max(1, round(im.width * k)), TRAINER_HEIGHT))
        _clean_edges(small).transpose(Image.FLIP_LEFT_RIGHT).save(os.path.join(TRAINERS, name + ".png"))
    print("trainers 4")


def no_white_bits(strip, frames=4, calm=(0, 1)):
    """Leftover white background in the player's strip: the notch between the legs at the bottom of every frame,
    and pale specks on the edge of the gauntlet in the calm frames (not the flash or sparkle frames)."""
    a = np.array(strip).astype(int)
    lum, sat = a[..., :3].mean(2), a[..., :3].max(2) - a[..., :3].min(2)
    white = (a[..., 3] > 0) & (lum > 205) & (sat < 70)
    bottom = np.zeros(white.shape, bool)
    bottom[-24:] = True
    a[..., 3] = np.where(white & bottom, 0, a[..., 3])
    fw = strip.width // frames
    for i in calm:
        part = a[:, i * fw:(i + 1) * fw]
        solid = part[..., 3] > 0
        inner = np.zeros_like(solid)
        inner[1:-1, 1:-1] = solid[1:-1, 1:-1] & solid[:-2, 1:-1] & solid[2:, 1:-1] & solid[1:-1, :-2] & solid[1:-1, 2:]
        pl, ps = part[..., :3].mean(2), part[..., :3].max(2) - part[..., :3].min(2)
        part[..., 3] = np.where(solid & ~inner & (pl > 205) & (ps < 70), 0, part[..., 3])
    return Image.fromarray(a.astype('uint8'), 'RGBA')


def player_summon(folders, frames=4):
    """The back-view strip: every frame cut on the same grid and scaled by the same amount, so the kid
    doesn't jump between frames. The frame's bottom edge is the waist (it sits behind the bottom plate)."""
    os.makedirs(TRAINERS, exist_ok=True)
    im = cut_out(gemini_open(find(folders, "player_throw")).convert("RGBA"), open_bottom=True)
    fw = im.width // frames
    cells = [im.crop((i * fw, 0, (i + 1) * fw, im.height)) for i in range(frames)]
    boxes = [c.getbbox() for c in cells]
    box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    side = max(box[2] - box[0], box[3] - box[1])
    k = SUMMON_FRAME / side
    out = Image.new("RGBA", (SUMMON_FRAME * frames, SUMMON_FRAME))
    for i, c in enumerate(cells):
        piece = c.crop(box)
        small = _clean_edges(shrink(piece, (max(1, round(piece.width * k)), max(1, round(piece.height * k)))))
        out.alpha_composite(small, (i * SUMMON_FRAME, SUMMON_FRAME - small.height))
    out = no_white_bits(out, frames)
    out.save(os.path.join(TRAINERS, "player_summon.png"))
    print("player summon", frames)


def summary_frame(folders):
    im = np.array(gemini_open(find(folders, "summary_page_frame")).convert("RGB")).astype(int)
    h, w = im.shape[:2]
    # the sparkle ghost sits inside the bottom-right panel (measured on the 1344x756 original)
    sy, sx = h / 756, w / 1344
    y0, y1, x0, x1 = round(600 * sy), round(672 * sy), round(1190 * sx), round(1258 * sx)
    shift = round(70 * sx)
    im[y0:y1, x0:x1] = im[y0:y1, x0 - shift:x1 - shift]
    Image.fromarray(im.astype("uint8")).resize((640, 360), Image.BOX).save(os.path.join(ICONS, "..", "summary_frame.png"))
    print("summary frame")


def ultimate_backdrops(folders):
    os.makedirs(ULTIMATE, exist_ok=True)
    im = gemini_open(find(folders, "ultimate_backdrops")).convert("RGB")
    a = np.array(im).astype(int)
    white_rows = (a.min(axis=2) > 235).mean(axis=1) > 0.9
    spans = [r for r in _runs(~white_rows, 1) if r[1] - r[0] > 100]
    assert len(spans) == len(ULTIMATE_ORDER), len(spans)
    for (y0, y1), name in zip(spans, ULTIMATE_ORDER):
        part = np.array(im.crop((0, y0, im.width, y1))).astype(int)
        cols = np.where((part.min(axis=2) < 235).mean(axis=0) > 0.5)[0]
        im.crop((cols[0], y0, cols[-1] + 1, y1)).resize((640, 360), Image.NEAREST).save(os.path.join(ULTIMATE, name + ".png"))
    print("ultimate backdrops", len(spans))


def main(folders):
    icon_grid(find(folders, "item_icons_round4"), ROWS)
    trainers(folders)
    player_summon(folders)
    summary_frame(folders)
    ultimate_backdrops(folders)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
