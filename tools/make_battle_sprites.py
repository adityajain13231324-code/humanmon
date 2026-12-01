"""Draws battle sprite sheets for the ink Blot enemies (original art, made by code).

    python tools/make_battle_sprites.py

Same format as the owner's Arcade Sprite Studio sheets (see docs/ART_HANDOFF.md):
384x256 = 6 columns x 4 rows of 64x64 frames, facing right, feet on y ~= 60.
    row 0 idle    row 1 attack (the hit lands on frame 3)    row 2 hurt (frame 0 = white flash)    row 3 defeat
Writes assets/battle/sheets/<enemy id>.png and tools/preview/battle_blots.png.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from pixelart import hexc, shade, mix, new, outline, ellipse, rect  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'battle', 'sheets')
F = 64
FEET = 60

# id -> look. ink = body colour, tint = the Stone colour showing through, size = body width/height
BLOTS = {
    "smudge_blot": {"ink": "2c2c54", "tint": "3c78d8", "w": 34, "h": 28, "eyes": "round", "spikes": 0},
    "scrawl_blot": {"ink": "24343a", "tint": "3fae5a", "w": 30, "h": 30, "eyes": "sharp", "spikes": 3},
    "bulk_blot": {"ink": "2e2440", "tint": "8e4fc9", "w": 48, "h": 38, "eyes": "sleepy", "spikes": 0},
    "ink_warden": {"ink": "2a1c28", "tint": "e8862a", "w": 50, "h": 44, "eyes": "boss", "spikes": 5},
}


def blob_frame(look, sx=1.0, sy=1.0, dx=0, dy=0, eyes_open=True, flash=False, melt=0.0, splash=0.0, alpha=1.0):
    """One 64x64 frame. sx/sy squash and stretch, dx/dy move, melt 0..1 turns it into a puddle."""
    img = new(F, F)
    d = ImageDraw.Draw(img)
    ink = hexc(look["ink"])
    tint = hexc(look["tint"])
    light = mix(ink, tint, 0.45)
    w = look["w"] * sx * (1 + melt * 0.6)
    h = look["h"] * sy * (1 - melt * 0.8)
    cx = 30 + dx
    cx = max(2 + w / 2, min(cx, (F - 3 - (12 if splash > 0 else 0)) - w / 2))   # stay inside the 64x64 frame
    bottom = FEET + dy
    top = bottom - h
    # shadow
    ellipse(d, int(cx - w / 2 - 2), FEET - 3, int(w + 4), 6, (20, 20, 30, 90))
    # body: a rounded dome with a wobbly bottom edge
    ellipse(d, int(cx - w / 2), int(top), int(w), int(h * 1.25), ink)
    rect(d, int(cx - w / 2), int(top + h * 0.55), int(w), int(h * 0.45), ink)
    for i in range(5):
        bx = cx - w / 2 + (i + 0.5) * w / 5
        ellipse(d, int(bx - w / 10), int(bottom - 5), int(w / 5) + 1, 6, ink)
    # spikes (quick / boss Blots)
    for i in range(look["spikes"]):
        a = math.pi * (0.25 + 0.5 * (i + 0.5) / look["spikes"])
        px = cx - math.cos(a) * w * 0.42
        py = top + h * 0.35 - math.sin(a) * h * 0.38
        tip = (px - math.cos(a) * 8, py - math.sin(a) * 9)
        d.polygon([(px - 4, py + 2), (px + 4, py + 2), tip], fill=ink)
    # Stone-coloured sheen inside the ink
    if melt < 0.9:
        ellipse(d, int(cx - w * 0.30), int(top + h * 0.15), int(w * 0.36), int(h * 0.30), light)
        ellipse(d, int(cx - w * 0.24), int(top + h * 0.18), int(w * 0.14), int(h * 0.12), shade(tint, 1.4))
        # drips
        for i, fx in enumerate((-0.28, 0.05, 0.30)):
            dl = 4 + (i * 3) % 5
            rect(d, int(cx + fx * w), int(bottom - 2), 3, dl, ink)
            ellipse(d, int(cx + fx * w) - 1, int(bottom - 2 + dl - 2), 5, 4, ink)
    # eyes
    if melt < 0.6:
        ey = int(top + h * 0.42)
        for side in (-1, 1):
            ex = int(cx + 4 + side * w * 0.17)
            kind = look["eyes"]
            if not eyes_open:
                rect(d, ex - 3, ey + 2, 7, 2, hexc('f4f4f8'))
                continue
            if kind == "sleepy":
                ellipse(d, ex - 4, ey, 9, 7, hexc('f4f4f8'))
                rect(d, ex - 4, ey, 9, 3, ink)
                rect(d, ex, ey + 3, 3, 3, hexc('202028'))
            elif kind == "sharp":
                d.polygon([(ex - 4, ey + 1), (ex + 5, ey - 1), (ex + 4, ey + 6), (ex - 3, ey + 6)], fill=hexc('f4f4f8'))
                rect(d, ex + 1, ey + 2, 3, 3, hexc('202028'))
            elif kind == "boss":
                ellipse(d, ex - 5, ey - 1, 11, 9, hexc('ffe27a'))
                rect(d, ex + 1, ey + 1, 3, 5, hexc('802010'))
                d.line([(ex - 6, ey - 4 - side), (ex + 5, ey - 2 + side)], fill=hexc('101018'), width=2)
            else:
                ellipse(d, ex - 4, ey - 1, 9, 9, hexc('f4f4f8'))
                rect(d, ex + 1, ey + 2, 3, 4, hexc('202028'))
                img.putpixel((ex + 1, ey + 2), hexc('ffffff'))
        if look["eyes"] == "boss":
            # a crown of ink points with a glowing gem
            for i in range(3):
                bx = int(cx - 10 + i * 10)
                d.polygon([(bx - 4, int(top + 4)), (bx + 4, int(top + 4)), (bx, int(top - 8))], fill=ink)
            ellipse(d, int(cx - 3), int(top - 2), 7, 7, tint)
    # an ink splash flying forward (attack)
    if splash > 0:
        for i in range(4):
            px = cx + w / 2 + splash * (10 + i * 7)
            py = top + h * 0.5 + (i - 1.5) * 5 - splash * 4 * (i % 2)
            r = 4 - i * 0.6
            ellipse(d, int(px - r), int(py - r), int(r * 2) + 1, int(r * 2) + 1, mix(ink, tint, 0.3))
    img = outline(img, hexc('101018'))
    if flash:
        a = img.getchannel('A')
        img = Image.new('RGBA', img.size, (255, 255, 255, 255))
        img.putalpha(a)
    if alpha < 1.0:
        a = img.getchannel('A').point(lambda v: int(v * alpha))
        img.putalpha(a)
    return img


def sheet(look):
    s = new(F * 6, F * 4)
    rows = [
        # idle: a gentle squish loop
        [dict(sx=1 + 0.06 * math.sin(i / 6 * math.tau), sy=1 - 0.06 * math.sin(i / 6 * math.tau), eyes_open=(i != 4)) for i in range(6)],
        # attack: wind up, lunge, splash (frame 3), recover
        [dict(sx=0.9, sy=1.1, dx=-3), dict(sx=0.82, sy=1.18, dx=-6), dict(sx=1.18, sy=0.86, dx=6),
         dict(sx=1.25, sy=0.82, dx=10, splash=0.5), dict(sx=1.1, sy=0.92, dx=6, splash=1.0), dict(sx=1.0, sy=1.0, dx=2)],
        # hurt: white flash, then recoil and wobble back
        [dict(flash=True), dict(sx=1.2, sy=0.8, dx=-5, eyes_open=False), dict(sx=0.88, sy=1.12, dx=-4, eyes_open=False),
         dict(sx=1.08, sy=0.94, dx=-2), dict(sx=0.96, sy=1.04, dx=-1), dict()],
        # defeat: eyes close, it melts into a puddle and fades
        [dict(eyes_open=False, sx=1.05, sy=0.95), dict(eyes_open=False, melt=0.25), dict(melt=0.5), dict(melt=0.7),
         dict(melt=0.9, alpha=0.8), dict(melt=1.0, alpha=0.55)],
    ]
    for r, frames in enumerate(rows):
        for c, kw in enumerate(frames):
            s.alpha_composite(blob_frame(look, **kw), (c * F, r * F))
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
    prev = new(F * 6 * 2, F * 4 * 2 * len(BLOTS), hexc('bcd8b4'))
    for i, (bid, look) in enumerate(BLOTS.items()):
        s = sheet(look)
        s.save(os.path.join(OUT, bid + '.png'))
        prev.alpha_composite(s.resize((F * 12, F * 8), Image.NEAREST), (0, i * F * 8))
    prev.save(os.path.join(ROOT, 'tools', 'preview', 'battle_blots.png'))
    print('blot sheets written:', ', '.join(BLOTS))


if __name__ == '__main__':
    main()
