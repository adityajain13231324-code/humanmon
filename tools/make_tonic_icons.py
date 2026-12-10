"""Draw the 24x24 Batch 5 item placeholders. Run from the repo with Pillow."""
from PIL import ImageDraw

from make_cure_icons import OUT, canvas, outline


def bottle(color, dark, mark):
    image, pixels = canvas()
    draw = ImageDraw.Draw(image)
    draw.rectangle((9, 4, 14, 8), fill="#eec177")
    draw.polygon([(9, 8), (14, 8), (17, 12), (17, 19), (15, 21),
                  (8, 21), (6, 19), (6, 12)], fill=color)
    draw.line((16, 13, 16, 19), fill=dark, width=2)
    draw.line((8, 13, 8, 17), fill="#fff4d8")
    draw.rectangle((9, 13, 14, 18), fill="#f6edc6")
    for x, y in mark:
        pixels[9 + x, 13 + y] = (48, 51, 73, 255)
    outline(pixels)
    return image


def salve():
    image, pixels = canvas()
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((4, 9, 19, 20), radius=3, fill="#a2d8da")
    draw.rectangle((5, 7, 18, 10), fill="#d5e8dd")
    draw.polygon([(12, 11), (13, 14), (16, 14), (14, 16), (15, 19),
                  (12, 17), (9, 19), (10, 16), (8, 14), (11, 14)], fill="#ffd36a")
    outline(pixels)
    return image


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    icons = {
        "power_tonic": bottle("#df7466", "#9e3f50", [(2, 1), (2, 2), (1, 2), (3, 2), (2, 3), (2, 4)]),
        "guard_tonic": bottle("#658bcb", "#3c5a9c", [(1, 1), (2, 1), (3, 1), (1, 2), (3, 2), (2, 3), (2, 4)]),
        "swift_tonic": bottle("#9fd784", "#5b9653", [(3, 0), (2, 1), (1, 2), (2, 2), (3, 2), (2, 3), (1, 4)]),
        "star_salve": salve(),
    }
    for name, icon in icons.items():
        icon.save(OUT / ("item_" + name + ".png"))
