"""Hale's lab: a "gone dark" copy of each starter crystal on the stone table.

The three crystals (Mind yellow, Soul orange, Power purple) are part of the lab picture
(assets/overworld/interiors/lab_ground.png). After you pick a starter, its crystal's light has gone into your
gauntlet, so the game lays a dark copy over it (scripts/overworld/lab_crystals.gd).

Writes assets/overworld/interiors/lab_crystal_dark_<stone>.png (only the crystal's pixels, the rest
transparent) and data/maps/lab_crystals.json (where each one sits, and the centre for its soft glow).
Run: python tools/make_lab_crystals.py
"""
import colorsys
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
GROUND = ROOT / "assets/overworld/interiors/lab_ground.png"
OUT_DIR = ROOT / "assets/overworld/interiors"
OUT_JSON = ROOT / "data/maps/lab_crystals.json"

# box to search (x0, y0, x1, y1) and hue range of each crystal, measured on lab_ground.png
CRYSTALS = {
    "mind": ((222, 146, 246, 178), (0.09, 0.21)),
    "soul": ((244, 168, 268, 196), (0.0, 0.11)),
    "power": ((268, 146, 292, 178), (0.68, 0.86)),
}
DARK = (58, 66, 88)   # a cold, sleeping slate colour


def crystal_mask(img: Image.Image, box, hues):
    x0, y0, x1, y1 = box
    px = img.load()
    keep = set()
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if a > 0 and s > 0.35 and v > 0.18 and hues[0] <= h < hues[1]:
                keep.add((x, y))
    # a crystal is convex: fill each row between its outermost coloured pixels (takes in the pale highlights)
    rows = {}
    for (x, y) in keep:
        lo, hi = rows.get(y, (x, x))
        rows[y] = (min(lo, x), max(hi, x))
    for y, (lo, hi) in rows.items():
        for x in range(lo, hi + 1):
            keep.add((x, y))
    # and the thin tinted fringe just outside it (the glow the art painted around the gem)
    fringe = set()
    for (x, y) in keep:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            p = (x + dx, y + dy)
            if p in keep or p in fringe:
                continue
            r, g, b, a = px[p]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if a > 0 and s > 0.14 and hues[0] <= h < hues[1]:
                fringe.add(p)
    return keep, fringe


def main():
    img = Image.open(GROUND).convert("RGBA")
    info = {}
    for stone, (box, hues) in CRYSTALS.items():
        keep, fringe = crystal_mask(img, box, hues)
        if not keep:
            raise SystemExit(f"no pixels found for the {stone} crystal")
        xs = [p[0] for p in keep | fringe]
        ys = [p[1] for p in keep | fringe]
        x0, y0, x1, y1 = min(xs), min(ys), max(xs) + 1, max(ys) + 1
        patch = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        src = img.load()
        dst = patch.load()
        lums = [(0.3 * src[p][0] + 0.59 * src[p][1] + 0.11 * src[p][2]) / 255 for p in keep]
        lo, hi = min(lums), max(lums)
        for (x, y) in keep:
            r, g, b, _ = src[x, y]
            lum = ((0.3 * r + 0.59 * g + 0.11 * b) / 255 - lo) / max(0.01, hi - lo)
            # keep the facets: the darkest facet is deep slate, the brightest a cold grey-blue glint
            k = 0.62 + 1.55 * lum
            dst[x - x0, y - y0] = tuple(int(min(255, c * k)) for c in DARK) + (255,)
        for (x, y) in fringe:   # the painted glow around it fades to the table colour
            r, g, b, _ = src[x, y]
            grey = int(0.3 * r + 0.59 * g + 0.11 * b)
            if x0 <= x < x1 and y0 <= y < y1:
                dst[x - x0, y - y0] = (grey, min(255, grey + 6), min(255, grey + 12), 255)
        name = f"lab_crystal_dark_{stone}.png"
        patch.save(OUT_DIR / name)
        info[stone] = {
            "dark": f"res://assets/overworld/interiors/{name}",
            "x": x0,
            "y": y0,
            "glow": [round((x0 + x1) / 2), round((y0 + y1) / 2)],
            "pixels": len(keep),
        }
        print(stone, (x0, y0, x1, y1), len(keep), "pixels")
    OUT_JSON.write_text(json.dumps({"map": "lab", "crystals": info}, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
