"""Chapter 7's battle backgrounds and its chapter card, made in code (Jan 2027).

    python tools/make_ch7_backgrounds.py

  assets/battle/backgrounds/fading_road_background.png   the owner's Route 1 battle picture with the Blank's erase laid
                                                          over it: full colour on the right, a pencil sketch on the left
  assets/battle/backgrounds/hollowmere_background.png    the owner's Hopewell picture, erased to a sketch (Hollowmere is
                                                          the First Hand's town, the home before home)
  assets/battle/backgrounds/the_blank_background.png     white silence: a pale void, a Tear, floating scraps and flecks of
                                                          the six Stones' colours
  assets/ui/chapter_card_7.png                           the chapter card: a torn white page over a green field,
                                                          the six Stones round it
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import chapter7_kit as kit7

ROOT = kit7.ROOT
BG = os.path.join(ROOT, 'assets', 'battle', 'backgrounds')
STONES = [(232, 58, 58), (58, 106, 232), (63, 174, 90), (240, 138, 40), (160, 80, 224), (240, 196, 58)]


def fading_road():
    src = Image.open(os.path.join(BG, 'route1_day_background.png')).convert('RGBA')
    w, h = src.size
    s = kit7.strength_east_west(w, h, int(w * 0.12), int(w * 0.78), seed=11, blotch=0.3)
    return kit7.drain(src, s)


def hollowmere():
    src = Image.open(os.path.join(BG, 'hopewell_background.png')).convert('RGBA')
    w, h = src.size
    return kit7.drain(src, np.full((h, w), 0.94))


def the_blank():
    w, h = 640, 360
    img = Image.new('RGBA', (w, h), (226, 231, 244, 255))
    a = np.array(img).astype(float)
    ys = np.arange(h)[:, None]
    a[..., :3] += (ys / h * -18)[..., None]           # a little darker towards the floor
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
    d = ImageDraw.Draw(img)
    # the floor: a white page seen edge-on, with faint ruled lines
    d.polygon([(0, 232), (640, 232), (640, 360), (0, 360)], fill=(246, 247, 252, 255))
    for k in range(6):
        y = 246 + k * k * 4
        d.line([(0, y), (640, y)], fill=(222, 226, 240, 255))
    d.line([(0, 232), (640, 232)], fill=(196, 200, 220, 255))
    # the Tear, far off in the middle
    tear = kit7.tear(120, 200, 5)
    img.alpha_composite(tear, (260, 20))
    # floating scraps
    r = np.random.default_rng(4)
    for k in range(40):
        x, y = r.uniform(0, 640), r.uniform(10, 225)
        s = r.uniform(3, 9)
        ang = r.uniform(0, math.pi)
        pts = [(x + math.cos(ang + q * math.pi / 2) * s, y + math.sin(ang + q * math.pi / 2) * s * 0.7) for q in range(4)]
        d.polygon(pts, fill=(250, 251, 255, 255), outline=(182, 188, 210, 255))
    for k in range(24):
        x, y = r.uniform(0, 640), r.uniform(10, 225)
        c = STONES[k % 6]
        d.rectangle([x, y, x + 1, y + 1], fill=c + (255,))
    return img


def card():
    """640x360: a green field on the right gives way to a torn white page on the left; the Tear; the six Stones."""
    src = Image.open(os.path.join(BG, 'route1_day_background.png')).convert('RGBA').resize((640, 360))
    s = kit7.strength_east_west(640, 360, 120, 470, seed=21, blotch=0.35)
    img = kit7.drain(src, s)
    tear = kit7.tear(150, 260, 9)
    img.alpha_composite(tear, (245, 40))
    glow = Image.new('RGBA', img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([220, 30, 420, 320], fill=(255, 255, 255, 90))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(24)))
    shade = Image.new('RGBA', img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    for y in range(120):
        sd.line([(0, 360 - y), (640, 360 - y)], fill=(10, 12, 24, int(150 * (1 - y / 120))))
    img.alpha_composite(shade)
    return img


def main():
    os.makedirs(BG, exist_ok=True)
    fading_road().save(os.path.join(BG, 'fading_road_background.png'))
    hollowmere().save(os.path.join(BG, 'hollowmere_background.png'))
    the_blank().save(os.path.join(BG, 'the_blank_background.png'))
    card().save(os.path.join(ROOT, 'assets', 'ui', 'chapter_card_7.png'))
    print('chapter 7 backgrounds and card written')


if __name__ == '__main__':
    main()
