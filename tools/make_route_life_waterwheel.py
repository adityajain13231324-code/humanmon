"""Build only the moving paddle tread from the actual isometric Kogane map.

The wheel face, stone support, input shaft and the rest of the map remain
untouched. Run with the source Kogane Crossing ground PNG as argument.
"""
import math
import sys
from bisect import bisect_right
from pathlib import Path

from PIL import Image

FRAME_WIDTH, FRAME_HEIGHT = 32, 100
LEFT, TOP = 680, 117
FRAMES = 12
PADDLES = (119, 126, 136, 149, 166, 183, 198, 208, 215, 219)
# The inside of the rim narrows toward both tips. These rails include only
# the wooden paddles, not the outer rim or the static hub in front of it.
RAILS = (
    (119, 699, 721),
    (129, 693, 714),
    (146, 687, 707),
    (169, 685, 704),
    (191, 686, 705),
    (204, 689, 708),
    (217, 698, 715),
)


def smoothstep(v):
    v = max(0.0, min(v, 1.0))
    return v * v * (3.0 - 2.0 * v)


def bounds(y):
    lo = min(len(RAILS) - 2, max(0, bisect_right([r[0] for r in RAILS], y) - 1))
    ya, la, ra = RAILS[lo]
    yb, lb, rb = RAILS[lo + 1]
    a = max(0.0, min(1.0, (y - ya) / (yb - ya)))
    return (la + (lb - la) * a, ra + (rb - ra) * a)


def y_at(paddle_index):
    i = min(len(PADDLES) - 2, max(0, math.floor(paddle_index)))
    a = min(1.0, max(0.0, paddle_index - i))
    return PADDLES[i] + (PADDLES[i + 1] - PADDLES[i]) * a


def build(source):
    src = Image.open(source).convert("RGB")
    if src.size != (1280, 960):
        raise ValueError("Expected the original 1280x960 Kogane ground; the paddle geometry is map-specific.")
    sheet = Image.new("RGBA", (FRAME_WIDTH * FRAMES, FRAME_HEIGHT))
    for f in range(FRAMES):
        t = f / FRAMES
        for j in range(FRAME_HEIGHT):
            y = TOP + j
            il = min(len(PADDLES) - 2, max(0, bisect_right(PADDLES, y) - 1))
            ratio = (y - PADDLES[il]) / (PADDLES[il + 1] - PADDLES[il])
            p = il + ratio
            # Smoothly take over from the adjacent equivalent slat. This
            # lets the motion wrap without snapping the baked wood colours.
            ya, yb = y_at(p - t), y_at(p + 1 - t)
            mix = smoothstep(t)
            left, right = bounds(y)
            lefta, righta = bounds(ya)
            leftb, rightb = bounds(yb)
            for i in range(FRAME_WIDTH):
                x = LEFT + i
                mr = smoothstep((x - left) / 3.0) * smoothstep((right - x) / 3.0)
                mr *= smoothstep((y - 120) / 11.0) * smoothstep((215 - y) / 10.0)
                if mr < 0.01:
                    continue
                u = (x - left) / (right - left)
                a = src.getpixel((round(lefta + u * (righta - lefta)), round(ya)))
                b = src.getpixel((round(leftb + u * (rightb - leftb)), round(yb)))
                rgb = tuple(round(va + (vb - va) * mix) for va, vb in zip(a, b))
                sheet.putpixel((f * FRAME_WIDTH + i, j), (*rgb, round(mr * 255.0)))
    return sheet


if __name__ == "__main__":
    dest = Path(__file__).resolve().parents[1] / "assets/overworld/route_life/kogane_wheel_tread.png"
    build(sys.argv[1]).save(dest, optimize=True)
