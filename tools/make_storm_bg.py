"""Valgrim's battle background: the Windline Ropeway in a storm (640x360, drawn at 320x180 and doubled)."""
import sys, random, math
from PIL import Image, ImageDraw
W, H = 320, 180
R = random.Random(7)
im = Image.new('RGB', (W, H))
d = ImageDraw.Draw(im)
top, mid, bot = (14, 16, 44), (38, 46, 88), (70, 84, 120)
for y in range(H):
    k = y / H
    c = tuple(int(top[i] + (mid[i] - top[i]) * min(1, k * 1.6)) if k < 0.6 else int(mid[i] + (bot[i] - mid[i]) * (k - 0.6) / 0.4) for i in range(3))
    # banded like pixel art
    d.line([(0, y), (W, y)], fill=tuple(v - (v % 6) for v in c))
# far lightning glow behind clouds
for cx, cy, r in [(250, 40, 46), (70, 30, 34)]:
    for i in range(6):
        rr = r * (1 - i / 6)
        col = (60 + i * 14, 80 + i * 18, 130 + i * 18)
        d.ellipse([cx - rr * 1.6, cy - rr * 0.7, cx + rr * 1.6, cy + rr * 0.7], fill=col)
# mountains far below / far away
for layer, (base, col, snow) in enumerate([(120, (52, 60, 96), (120, 132, 170)), (138, (36, 42, 74), (92, 104, 140))]):
    x = -20
    pts = [(-20, H)]
    while x < W + 30:
        h = R.randint(18, 46) - layer * 6
        pts += [(x, base), (x + 18, base - h), (x + 36, base)]
        if layer == 0:
            d.polygon([(x + 12, base - h + 12), (x + 18, base - h), (x + 24, base - h + 12), (x + 18, base - h + 9)], fill=snow)
        x += 36 + R.randint(-6, 10)
    pts += [(W + 30, H)]
    d.polygon(pts, fill=col)
# heavy storm clouds (top) in three tones
def cloud_band(y0, n, cols, rmin, rmax):
    for i in range(n):
        cx = R.randint(-20, W + 20); cy = y0 + R.randint(-10, 12); r = R.randint(rmin, rmax)
        d.ellipse([cx - r * 1.5, cy - r, cx + r * 1.5, cy + r], fill=cols[0])
        d.ellipse([cx - r * 1.2, cy - r - 3, cx + r * 0.9, cy + r - 6], fill=cols[1])
        d.ellipse([cx - r * 0.7, cy - r - 4, cx + r * 0.3, cy - r * 0.3], fill=cols[2])
cloud_band(8, 22, [(22, 24, 52), (34, 38, 72), (52, 60, 100)], 10, 20)
cloud_band(30, 14, [(30, 34, 66), (44, 50, 90), (66, 76, 120)], 8, 16)
# cloud sea below
for i in range(40):
    cx = R.randint(-10, W + 10); cy = 150 + R.randint(-6, 14); r = R.randint(8, 16)
    d.ellipse([cx - r * 1.6, cy - r, cx + r * 1.6, cy + r], fill=(84, 96, 132))
    d.ellipse([cx - r * 1.2, cy - r - 2, cx + r * 0.8, cy + r - 6], fill=(110, 124, 160))
# distant bolt
def bolt(x0, y0, x1, y1, seg=9):
    pts = [(x0, y0)]
    for s in range(1, seg):
        k = s / seg
        pts.append((x0 + (x1 - x0) * k + R.randint(-6, 6), y0 + (y1 - y0) * k))
    pts.append((x1, y1))
    d.line(pts, fill=(140, 200, 255), width=2); d.line(pts, fill=(230, 248, 255), width=1)
bolt(276, 30, 262, 120)
bolt(40, 26, 52, 92, 7)
# the cable: lower left to upper right, two strands, with the tower far right
for off in (0, 3):
    d.line([(-4, 168 + off), (W + 4, 46 + off)], fill=(26, 28, 36), width=2)
    d.line([(-4, 167 + off), (W + 4, 45 + off)], fill=(96, 102, 118), width=1)
# rain streaks
for i in range(260):
    x = R.randint(0, W); y = R.randint(0, H)
    d.line([(x, y), (x - 2, y + 5)], fill=(120, 140, 190))
im = im.resize((W * 2, H * 2), Image.NEAREST)
im.save(sys.argv[1])
print('saved', sys.argv[1])
