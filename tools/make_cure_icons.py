"""Draws the three status-cure bag icons (24x24, same size as the other bag icons):
assets/ui/icons/item_burn_balm.png, item_jolt_tonic.png, item_clear_charm.png.

Stand-ins until Gemini pack 2 job 06 arrives. Navy outline from docs/ART_STYLE.md, light from the top-left.
Run: python tools/make_cure_icons.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui" / "icons"
PREVIEW = Path(__file__).resolve().parent / "preview" / "cure_icons.png"
NAVY = (28, 31, 58, 255)


def canvas():
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    return im, im.load()


def outline(px):
    """Adds the navy outline around every filled pixel."""
    filled = {(x, y) for x in range(24) for y in range(24) if px[x, y][3] > 0}
    for x, y in filled:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < 24 and 0 <= n[1] < 24 and n not in filled:
                px[n] = NAVY


def burn_balm():
    """A round tin: cool blue lid, cream body, a little orange flame crossed by a blue drop."""
    im, px = canvas()
    lid = [(150, 210, 250, 255), (88, 160, 226, 255), (52, 104, 178, 255)]
    body = [(246, 236, 214, 255), (222, 204, 170, 255), (182, 158, 120, 255)]
    for y in range(6, 19):
        for x in range(4, 20):
            dx = (x - 11.5) / 8.0
            if abs(dx) > 1.0:
                continue
            if y <= 10:
                px[x, y] = lid[0] if y == 6 or x < 7 else (lid[2] if x > 17 or y == 10 else lid[1])
            else:
                px[x, y] = body[0] if x < 7 else (body[2] if x > 17 or y == 18 else body[1])
    for x, y in [(11, 12), (10, 13), (11, 13), (12, 13), (10, 14), (11, 14), (12, 14), (11, 15)]:
        px[x, y] = (240, 120, 50, 255)
    px[11, 14] = (255, 200, 80, 255)
    for x, y in [(13, 12), (13, 13), (14, 14), (14, 15), (13, 15)]:
        px[x, y] = (70, 150, 230, 255)
    outline(px)
    return im


def jolt_tonic():
    """A short vial of fizzing yellow liquid with a lightning-bolt cork."""
    im, px = canvas()
    glass = (214, 236, 246, 255)
    liquid = [(255, 236, 110, 255), (246, 200, 50, 255), (204, 150, 30, 255)]
    for y in range(9, 21):
        for x in range(7, 17):
            if y == 20 and x in (7, 16):
                continue
            if y < 12:
                px[x, y] = glass
            else:
                px[x, y] = liquid[0] if x < 10 else (liquid[2] if x > 14 or y == 20 else liquid[1])
    for x, y in [(9, 14), (12, 16), (14, 13), (10, 18)]:
        px[x, y] = (255, 255, 230, 255)   # bubbles
    bolt = [(12, 2), (13, 2), (11, 3), (12, 3), (10, 4), (11, 4), (12, 4), (13, 4), (12, 5), (13, 5), (11, 6), (12, 6),
            (10, 7), (11, 7), (12, 7), (13, 7)]
    for x, y in bolt:
        px[x, y] = (196, 140, 80, 255) if y >= 6 else (255, 214, 70, 255)
    for x in range(9, 15):
        px[x, 8] = (150, 104, 60, 255)
    outline(px)
    return im


def clear_charm():
    """A small white paper charm on a red cord, with a soft teal glow around it."""
    im, px = canvas()
    glow = (120, 226, 214, 255)
    for x, y in [(6, 7), (17, 7), (5, 12), (18, 12), (6, 17), (17, 17), (11, 21), (12, 21)]:
        px[x, y] = glow
    for y in range(7, 20):
        for x in range(8, 16):
            if y == 19 and x in (8, 15):
                continue
            px[x, y] = (255, 252, 240, 255) if x < 14 else (222, 214, 200, 255)
    for y in (10, 14):   # plain ruled bands (no writing)
        for x in range(9, 15):
            px[x, y] = (230, 90, 80, 255)
    for x, y in [(11, 3), (12, 3), (10, 4), (13, 4), (10, 5), (13, 5), (11, 6), (12, 6)]:
        px[x, y] = (210, 50, 50, 255)   # cord loop
    outline(px)
    for x, y in [(6, 7), (17, 7), (5, 12), (18, 12), (6, 17), (17, 17), (11, 21), (12, 21)]:
        px[x, y] = glow
    return im


def wake_bell():
    im, px = canvas()
    for y, span in enumerate([1, 2, 3, 4, 4, 5, 5, 5, 5, 6, 7, 7, 6], 4):
        for x in range(12 - span, 12 + span):
            px[x, y] = (253, 210, 106, 255) if x < 12 else (210, 137, 45, 255)
            if y == 16:
                px[x, y] = (157, 86, 41, 255)
    for x, y in [(11, 17), (12, 17), (10, 18), (11, 18), (12, 18), (13, 18)]:
        px[x, y] = (251, 192, 86, 255)
    for x, y in [(10, 7), (9, 8), (8, 9), (8, 10)]:
        px[x, y] = (255, 244, 180, 255)
    outline(px)
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    icons = {"item_burn_balm": burn_balm(), "item_jolt_tonic": jolt_tonic(), "item_clear_charm": clear_charm()}
    icons["item_wake_bell"] = wake_bell()
    sheet = Image.new("RGBA", (len(icons) * 208 - 16, 192), (40, 44, 70, 255))
    for i, (name, im) in enumerate(icons.items()):
        im.save(OUT / (name + ".png"))
        sheet.alpha_composite(im.resize((192, 192), Image.NEAREST), (i * (192 + 16), 0))
        print("wrote", OUT / (name + ".png"))
    PREVIEW.parent.mkdir(exist_ok=True)
    sheet.save(PREVIEW)


if __name__ == "__main__":
    main()
