"""Makes assets/ui/icons/special_arts.png, the SPECIAL MOVES card icon, from the owner's ULTIMATE icon
(Gemini pack 6): the same flaming fist with its fire turned crimson-violet so the two cards read apart.
Run: python tools/make_arts_icon.py
"""
import colorsys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
src = Image.open(ROOT / "assets/ui/icons/special_ultimate.png").convert("RGBA")
out = src.copy()
px = out.load()
for y in range(out.height):
    for x in range(out.width):
        r, g, b, a = px[x, y]
        if a == 0:
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        ring = ((x - 11.5) ** 2 + (y - 12.5) ** 2) ** 0.5
        if ring > 7.5 and s > 0.35 and (h < 0.17 or h > 0.95):   # the fire round the edge, not the gold fist
            h = (h - 0.12) % 1.0
            s = min(1.0, s * 1.05)
        rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
        px[x, y] = (round(rr * 255), round(gg * 255), round(bb * 255), a)
out.save(ROOT / "assets/ui/icons/special_arts.png")
print("wrote assets/ui/icons/special_arts.png")
