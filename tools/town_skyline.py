"""The old town's rooftops seen over a city wall (Clockspire and its Old Quarter), drawn 2027-01-02.

The first rooftops were a row of flat two-tone triangles, much rougher than the houses inside the walls. These are two
rows of small houses, the back row paler in the haze: walls with windows (some lit), pitched, hipped and stepped roofs
with tile rows, chimneys with a wisp of smoke, and now and then a turret or a little clock spire.

    from town_skyline import draw_skyline
    draw_skyline(img, x0, x1, base_y, seed, kit)      # base_y: where the city wall's top will cover the bottom
"""
import math
import random

from PIL import ImageDraw

from pixelart import hexc, mix

SKY_TOP, SKY_LOW = hexc('8ec0ea'), hexc('d4eaf8')


def _house(d, r, x, base, w, h, wall, roof, kind, haze, glow):
    """One house: wall block, windows, a roof of the given kind, a chimney. `haze` pulls every colour to the sky."""
    def c(col, k=0.0):
        return tuple(int(v) for v in mix(col, SKY_LOW, min(1.0, haze + k)))
    top = base - h
    d.rectangle([x, top, x + w - 1, base], fill=c(wall[2]))
    d.rectangle([x + w - 3, top, x + w - 1, base], fill=c(wall[1]))         # shade on the right
    d.line([x, top, x + w - 1, top], fill=c(wall[3]))
    # windows in a row or two
    rows = 1 if h < 26 else 2
    for row in range(rows):
        wy = top + 6 + row * 10
        for wx in range(x + 4, x + w - 6, 8):
            lit = r.random() < glow
            d.rectangle([wx, wy, wx + 2, wy + 3], fill=c(hexc('ffd27a') if lit else hexc('2e3850'), 0.0 if lit else 0.05))
            d.line([wx, wy + 4, wx + 2, wy + 4], fill=c(wall[3]))
    # the roof
    rh = max(8, int(w * r.uniform(0.32, 0.5)))
    over = 3
    if kind == 'pitch':
        pts = [(x - over, top), (x + w // 2, top - rh), (x + w - 1 + over, top)]
        d.polygon(pts, fill=c(roof[2]))
        d.polygon([(x + w // 2, top - rh), (x + w - 1 + over, top), (x + w // 2, top)], fill=c(roof[1]))
        for k in range(3, rh, 3):                                           # tile rows
            half = (w // 2 + over) * k / rh
            d.line([x + w // 2 - half, top - rh + k, x + w // 2 + half, top - rh + k], fill=c(roof[1], 0.05))
        d.line([(x - over, top), (x + w // 2, top - rh)], fill=c(roof[3]))
    elif kind == 'hip':
        inset = max(4, w // 4)
        rh = max(7, rh - 4)
        d.polygon([(x - over, top), (x + inset, top - rh), (x + w - 1 - inset, top - rh), (x + w - 1 + over, top)],
                  fill=c(roof[2]))
        d.polygon([(x + w - 1 - inset, top - rh), (x + w - 1 + over, top), (x + w - 1 - inset, top)], fill=c(roof[1]))
        for k in range(3, rh, 3):
            d.line([x - over + k * (inset + over) / rh, top - rh + k, x + w - 1 + over - k * (inset + over) / rh,
                    top - rh + k], fill=c(roof[1], 0.05))
        d.line([x + inset, top - rh, x + w - 1 - inset, top - rh], fill=c(roof[3]))
    else:   # 'step': a stepped gable front, like the old merchant houses
        steps = 3
        sw = w / (2 * steps + 1)
        for s in range(steps + 1):
            yy = top - int(rh * s / steps)
            x0 = x + int(sw * s)
            x1 = x + w - 1 - int(sw * s)
            d.rectangle([x0, yy - int(rh / steps), x1, yy], fill=c(wall[2]))
            d.line([x0, yy - int(rh / steps), x1, yy - int(rh / steps)], fill=c(wall[3]))
        d.rectangle([x + w // 2 - 1, top - rh + 2, x + w // 2 + 1, top - rh + 5], fill=c(hexc('2e3850')))
        rh = int(rh * 0.9)
    # chimney, sometimes with a wisp of smoke
    if kind != 'step' and r.random() < 0.7:
        cx = x + int(w * r.uniform(0.6, 0.8))
        cy = top - int(rh * 0.55)
        d.rectangle([cx, cy - 7, cx + 3, cy + 2], fill=c(wall[1]))
        d.line([cx - 1, cy - 7, cx + 4, cy - 7], fill=c(wall[3]))
        if r.random() < 0.45:
            for k in range(4):
                sx = cx + 1 + int(math.sin(k * 1.3) * 2) + k
                sy = cy - 10 - k * 3
                d.ellipse([sx - 1, sy - 1, sx + 2, sy + 1], fill=c(hexc('eef2f8'), 0.2))
    return top - rh


def draw_skyline(img, x0, x1, base_y, seed, kit):
    """Sky from y=0 to base_y, then two rows of rooftops between x0 and x1. `kit` is chapter3_kit (its ramps)."""
    d = ImageDraw.Draw(img)
    for y in range(0, base_y + 1):
        d.line([x0, y, x1 - 1, y], fill=tuple(int(v) for v in mix(SKY_TOP, SKY_LOW, y / max(1, base_y))))
    walls = [kit.SAND, kit.BRICK, kit.PLASTER, kit.SAND]
    roofs = [kit.SLATE, kit.COPPER, kit.RUST, kit.SLATE]
    r = random.Random(seed)
    # a few far spires and a turret first, palest
    for _ in range(3):
        sx = r.randint(x0 + 40, x1 - 40)
        sh = r.randint(34, 46)
        col = tuple(int(v) for v in mix(kit.SAND[2], SKY_LOW, 0.62))
        d.rectangle([sx, base_y - sh, sx + 7, base_y], fill=col)
        d.polygon([(sx - 2, base_y - sh), (sx + 3.5, base_y - sh - 14), (sx + 9, base_y - sh)],
                  fill=tuple(int(v) for v in mix(kit.COPPER[2], SKY_LOW, 0.55)))
        d.point((sx + 3, base_y - sh - 15), fill=tuple(int(v) for v in mix(kit.BRASS[3], SKY_LOW, 0.4)))
    for row, (haze, hmin, hmax, glow) in enumerate(((0.5, 22, 34, 0.08), (0.18, 14, 28, 0.15))):
        x = x0 - r.randint(10, 30)
        base = base_y + 2 - row * 0
        while x < x1:
            w = r.randint(26, 52)
            h = r.randint(hmin, hmax)
            kind = r.choices(['pitch', 'hip', 'step'], [5, 3, 1])[0]
            _house(d, r, x, base, w, h, walls[r.randrange(4)], roofs[r.randrange(4)], kind, haze, glow)
            x += w + r.randint(-6, 4)
