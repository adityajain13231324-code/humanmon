"""Small pixel-art helpers shared by the HUMANMON art scripts (original art, drawn by code).

Everything here works on RGBA PIL images. Colors are (r, g, b, a) tuples.
"""
import random
import zlib
from PIL import Image, ImageChops, ImageDraw

INK = (40, 40, 56, 255)          # default dark outline, a little blue like GBA games
CLEAR = (0, 0, 0, 0)


def hexc(s, a=255):
    s = s.lstrip('#')
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def shade(c, f):
    """f < 1 darkens, f > 1 lightens (towards white)."""
    if f <= 1:
        return (int(c[0] * f), int(c[1] * f), int(c[2] * f), c[3])
    t = f - 1
    return (int(c[0] + (255 - c[0]) * t), int(c[1] + (255 - c[1]) * t), int(c[2] + (255 - c[2]) * t), c[3])


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


def new(w, h, fill=CLEAR):
    return Image.new('RGBA', (w, h), fill)


def outline(img, color=INK, diagonal=False):
    """Adds a 1px outline around every opaque area (drawn on transparent pixels only)."""
    a = img.getchannel('A').point(lambda v: 255 if v > 0 else 0)
    grown = a
    shifts = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    if diagonal:
        shifts += [(1, 1), (-1, -1), (1, -1), (-1, 1)]
    for dx, dy in shifts:
        moved = Image.new('L', a.size, 0)
        moved.paste(a, (dx, dy))          # plain shift, no wrap-around
        grown = ImageChops.lighter(grown, moved)
    ring = ImageChops.subtract(grown, a)
    out = img.copy()
    layer = Image.new('RGBA', img.size, color)
    out.paste(layer, (0, 0), ring)
    return out


def paste(dst, src, x, y):
    dst.alpha_composite(src, (int(x), int(y)))


def rect(d, x, y, w, h, c):
    if w > 0 and h > 0:
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)


def shade_rect(d, x, y, w, h, c):
    """Like rect, but a see-through colour is laid OVER what is there (ImageDraw on an RGBA picture replaces pixels,
    which left see-through holes in the ground pictures where a soft shadow was meant; fixed 2027-01-02)."""
    if w <= 0 or h <= 0:
        return
    img = d._image
    x0, y0 = max(0, int(x)), max(0, int(y))
    x1, y1 = min(img.width, int(x + w)), min(img.height, int(y + h))
    if x1 > x0 and y1 > y0:
        img.alpha_composite(Image.new('RGBA', (x1 - x0, y1 - y0), tuple(c)), (x0, y0))


def hline(d, x, y, w, c):
    rect(d, x, y, w, 1, c)


def vline(d, x, y, h, c):
    rect(d, x, y, 1, h, c)


def ellipse(d, x, y, w, h, c):
    d.ellipse([x, y, x + w - 1, y + h - 1], fill=c)


def dither_rect(d, x, y, w, h, c, phase=0):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if (xx + yy + phase) % 2 == 0:
                d.point((xx, yy), fill=c)


def rng(*seed):
    """Deterministic random generator (same art every run; Python's hash() is not stable)."""
    return random.Random(zlib.crc32(repr(seed).encode()))


# ------------------------------------------------------------------ 5x7 pixel font (capitals)

FONT = {
    'A': ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    'B': ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    'C': ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    'D': ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    'E': ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    'F': ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    'G': ["01110", "10001", "10000", "10111", "10001", "10001", "01111"],
    'H': ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    'I': ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    'J': ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
    'K': ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    'L': ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    'M': ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    'N': ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    'O': ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    'P': ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    'Q': ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    'R': ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    'S': ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    'T': ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    'U': ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    'V': ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    'W': ["10001", "10001", "10001", "10101", "10101", "10101", "01010"],
    'X': ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    'Y': ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    'Z': ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    '0': ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    '1': ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    '2': ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    '3': ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    '4': ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    '5': ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    '6': ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
    '7': ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    '8': ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    '9': ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    '&': ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    '!': ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    '-': ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    '.': ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ' ': ["00000"] * 7,
}


def text_width(s, gap=1):
    return len(s) * (5 + gap) - gap if s else 0


def draw_text(img, x, y, s, color, gap=1):
    px = img.load()
    for i, ch in enumerate(s.upper()):
        g = FONT.get(ch, FONT[' '])
        for gy, row in enumerate(g):
            for gx, bit in enumerate(row):
                if bit == '1':
                    xx, yy = x + i * (5 + gap) + gx, y + gy
                    if 0 <= xx < img.width and 0 <= yy < img.height:
                        px[xx, yy] = color
