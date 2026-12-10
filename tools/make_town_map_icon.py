"""Draws the Town Map key-item icon: assets/ui/icons/item_town_map.png (24x24, same size as the other bag icons).

A folded parchment map in three panels, a road, a red pin and a gold star, with the navy outline from
docs/ART_STYLE.md. Run: python tools/make_town_map_icon.py
"""
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "ui" / "icons" / "item_town_map.png"
NAVY = (28, 31, 58, 255)
PAPER = [(243, 220, 170, 255), (226, 191, 134, 255), (201, 155, 99, 255)]  # light, base, fold shadow
GRASS = (124, 196, 87, 255)
WATER = (95, 176, 240, 255)
ROAD = (154, 110, 69, 255)
PIN = (240, 90, 74, 255)
PIN_DARK = (122, 28, 28, 255)
STAR = (226, 150, 40, 255)


def main() -> None:
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    px = im.load()
    left, top, right, bottom = 2, 4, 21, 19
    # three panels; the middle one sits a pixel lower so the folds read
    for x in range(left, right + 1):
        panel = (x - left) * 3 // (right - left + 1)
        y0 = top + (1 if panel == 1 else 0)
        y1 = bottom + (1 if panel == 1 else 0)
        for y in range(y0, y1 + 1):
            edge = x in (left, right) or y in (y0, y1)
            fold = x in (left + 6, left + 13)
            px[x, y] = NAVY if edge else (PAPER[2] if fold else (PAPER[0] if panel != 1 else PAPER[1]))
    # land and water patches
    for x, y in [(4, 7), (5, 7), (4, 8), (5, 8), (6, 8), (16, 13), (17, 13), (17, 14), (18, 14), (16, 14)]:
        px[x, y] = GRASS
    for x, y in [(15, 6), (16, 6), (16, 7), (17, 7), (17, 8), (18, 8)]:
        px[x, y] = WATER
    # a winding road
    for x, y in [(4, 16), (5, 15), (6, 15), (7, 14), (8, 14), (9, 13), (10, 13), (11, 12), (12, 12), (13, 11), (14, 11)]:
        px[x, y] = ROAD
    # red pin at the road's start, gold star at its end
    for x, y in [(4, 11), (5, 11), (4, 12), (5, 12)]:
        px[x, y] = PIN
    px[4, 13] = PIN_DARK
    px[5, 13] = PIN_DARK
    for x, y in [(15, 9), (14, 10), (15, 10), (16, 10), (15, 11)]:
        px[x, y] = STAR
    OUT.parent.mkdir(parents=True, exist_ok=True)
    im.save(OUT)
    big = im.resize((192, 192), Image.NEAREST)
    preview = Path(__file__).resolve().parent / "preview" / "item_town_map.png"
    preview.parent.mkdir(exist_ok=True)
    big.save(preview)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
