"""The Anchor Winch lift (Chapter 2): Kratos lifts the ropeway cable back onto its sheave on the Windline Cable Trail.

    python tools/make_anchor_lift.py

Writes:
  assets/overworld/people/kratos_lift.png                     Kratos from behind, three 32 x 56 frames:
                                                              grip (hands on the cable over his head),
                                                              strain (crouched, pulling), heave (arms straight up)
  assets/overworld/kit/chapter2/props/anchor_cable_slack.png  the cable hanging off the sheave (until it's lifted)
  assets/overworld/kit/chapter2/props/anchor_cable_seated.png the cable back in the sheave, down to the counterweight
  assets/overworld/route1_destinations/windline_cable_trail_ground.png
                                                              takes out the slack cable that used to be painted in
  data/maps/windline_cable_trail.json                         adds the two cable overlays (keeps everything else)
  tools/preview/anchor_lift.png                               before / after / Kratos frames

The cutscene itself is scripts/story/anchor_lift.gd. Its cable shapes (SLACK, SEATED) are the same points as here.
Original pixel art drawn by code; Kratos's frames are made from his map sheet (assets/overworld/people/kratos.png).
"""
import json
import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PEOPLE = os.path.join(ROOT, 'assets', 'overworld', 'people')
PROPS = os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter2', 'props')
GROUND = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations', 'windline_cable_trail_ground.png')
ABOVE = os.path.join(ROOT, 'assets', 'overworld', 'route1_destinations', 'windline_cable_trail_above.png')
MAP = os.path.join(ROOT, 'data', 'maps', 'windline_cable_trail.json')
PREVIEW = os.path.join(ROOT, 'tools', 'preview', 'anchor_lift.png')

# Same colours as the painted cable it replaces (chapter2_kit.INK, chapter2_kit.IRON[2]) plus a highlight.
INK = (42, 34, 48, 255)
IRON = (80, 88, 100, 255)
IRON_L = (118, 128, 142, 255)

# The anchor cage (tools/make_cable_trail.py ANCHOR, kit picture anchor_cage 160 x 204): its top-left on the map
# and the sheave's middle.
CAGE_AT = (33 * 32, 12 * 32 - 204)          # (1056, 180)
SHEAVE = (1136, 222)
# The cable as make_cable_trail.paint_anchor painted it into the ground (to take it out again).
OLD_SLACK = [(SHEAVE[0] + 24, SHEAVE[1] - 4)] + [
    (SHEAVE[0] + 30 + k / 11 * 14, SHEAVE[1] + k / 11 * 96 + math.sin(k / 11 * math.pi) * 10) for k in range(1, 12)]

# Cable shapes in map pixels, from the top of the sheave (where the ropeway cable comes in) to the loose end.
# Keep these in step with scripts/story/anchor_lift.gd.
SLACK = [(1136, 198), (1150, 201), (1160, 212), (1169, 229), (1177, 251), (1185, 276), (1191, 302), (1195, 324),
         (1198, 344), (1199, 360)]
SEATED = [(1136, 198), (1145, 200), (1153, 205), (1158, 213), (1160, 222), (1160, 237), (1160, 252), (1160, 267),
          (1160, 282), (1160, 296)]


def smooth(pts, n=4):
    """A Catmull-Rom curve through the points (n samples a span), so the cable bends instead of kinking.
    Same as AnchorLift.smooth() in scripts/story/anchor_lift.gd."""
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2 = pts[max(i - 1, 0)], pts[i], pts[i + 1]
        p3 = pts[min(i + 2, len(pts) - 1)]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t * t * t) for j in (0, 1)))
    out.append(tuple(pts[-1]))
    return out


def draw_cable(d, pts, ox=0, oy=0):
    p = [(x - ox, y - oy) for x, y in smooth(pts)]
    d.line(p, fill=INK, width=5, joint='curve')
    d.line(p, fill=IRON, width=3, joint='curve')
    d.line([(x - 1, y) for x, y in p], fill=IRON_L, width=1)


def cable_overlay(pts, name):
    xs = [x for x, _ in pts]
    ys = [y for _, y in pts]
    x0, y0 = int(min(xs)) - 4, int(min(ys)) - 4
    w, h = int(max(xs)) - x0 + 5, int(max(ys)) - y0 + 5
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    draw_cable(ImageDraw.Draw(img), pts, x0, y0)
    img.save(os.path.join(PROPS, name + '.png'), optimize=True)
    return {'texture': 'res://assets/overworld/kit/chapter2/props/%s.png' % name, 'x': x0, 'y': y0}


def clean_ground():
    """Takes the painted slack cable out of the ground picture: each of its pixels goes back to the cage picture
    under it, or to the nearest grass beside it in the same row."""
    ground = Image.open(GROUND).convert('RGBA')
    cage = Image.open(os.path.join(PROPS, 'anchor_cage.png')).convert('RGBA')
    mask = Image.new('L', ground.size, 0)
    md = ImageDraw.Draw(mask)
    md.line(OLD_SLACK, fill=255, width=5)
    md.line(OLD_SLACK, fill=255, width=7)       # a pixel of margin for its soft edge
    gp, mp, cp = ground.load(), mask.load(), cage.load()
    cx0, cy0 = CAGE_AT

    def cage_px(x, y):
        u, v = x - cx0, y - cy0
        if 0 <= u < cage.width and 0 <= v < cage.height and cp[u, v][3] > 0:
            return cp[u, v]
        return None

    x0, y0, x1, y1 = mask.getbbox()
    fixed = ground.copy()
    fp = fixed.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            if not mp[x, y]:
                continue
            c = cage_px(x, y)
            if c is not None:
                fp[x, y] = c
                continue
            for dx in range(1, 24):
                got = None
                for sx in (x + dx, x - dx):
                    if 0 <= sx < ground.width and not mp[sx, y] and cage_px(sx, y) is None:
                        got = gp[sx, y]
                        break
                if got is not None:
                    fp[x, y] = got
                    break
    fixed.save(GROUND, optimize=True)
    return ground, fixed


def kratos_frames():
    """Kratos from behind (his map sheet's 'up' row), arms raised to the cable: grip, strain, heave."""
    sheet = Image.open(os.path.join(PEOPLE, 'kratos.png')).convert('RGBA')
    back = sheet.crop((32, 48, 64, 96))
    # take the arms off: everything outside his body's middle, from the shoulders down to the belt
    bare = back.copy()
    bp = bare.load()
    for y in range(24, 38):
        for x in range(32):
            if x <= 8 or x >= 25:
                bp[x, y] = (0, 0, 0, 0)
    skin, skin_d = (214, 196, 184, 255), (184, 160, 148, 255)
    red, gold, brown, ink = (202, 65, 72, 255), (216, 170, 80, 255), (110, 66, 40, 255), (26, 26, 54, 255)

    def arm(d, pts, left):
        d.line(pts, fill=ink, width=5, joint='curve')
        d.line(pts, fill=skin, width=3, joint='curve')
        if left:   # his tattoo runs down his left arm
            d.line(pts[:-1], fill=red, width=1)
        hx, hy = pts[-1]
        bx, by = pts[-2]
        # leather bracer near the wrist, then the fist
        mx, my = hx + (bx - hx) * 0.35, hy + (by - hy) * 0.35
        d.line([(hx, hy), (mx, my)], fill=ink, width=5)
        d.line([(hx + (mx - hx) * 0.4, hy + (my - hy) * 0.4), (mx, my)], fill=brown, width=3)
        d.point((round(mx), round(my)), fill=gold)
        d.ellipse([hx - 2.5, hy - 2.5, hx + 2.5, hy + 2.5], fill=skin_d, outline=ink)

    def frame(body_dy, hand_y, elbow_out):
        f = Image.new('RGBA', (32, 56), (0, 0, 0, 0))
        if body_dy:
            f.alpha_composite(bare.crop((0, 0, 32, 38)), (0, 8 + body_dy))
            f.alpha_composite(bare.crop((0, 38, 32, 48)), (0, 46))
        else:
            f.alpha_composite(bare, (0, 8))
        d = ImageDraw.Draw(f)
        sy = 8 + 22 + body_dy
        ey = sy - 12
        arm(d, [(9, sy), (9 - elbow_out, ey), (14, hand_y)], True)
        arm(d, [(23, sy), (23 + elbow_out, ey), (18, hand_y)], False)
        return f

    grip = frame(0, 9, 7)
    strain = frame(2, 11, 8)
    heave = frame(0, 3, 6)
    out = Image.new('RGBA', (96, 56), (0, 0, 0, 0))
    for i, f in enumerate((grip, strain, heave)):
        out.alpha_composite(f, (i * 32, 0))
    out.save(os.path.join(PEOPLE, 'kratos_lift.png'), optimize=True)
    return out


def write_overlays(slack, seated):
    with open(MAP, encoding='utf-8') as f:
        data = json.load(f)
    keep = [o for o in data.get('overlays', []) if 'anchor_cable_' not in str(o.get('texture', ''))]
    slack = dict(slack, hide_if='tower_anchor_fixed', front=True)
    seated = dict(seated, show_if='tower_anchor_fixed', front=True)
    data['overlays'] = keep + [slack, seated]
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1)
        f.write('\n')


def preview(before, after, frames):
    above = Image.open(ABOVE).convert('RGBA')
    box = (1040, 140, 1240, 420)

    def shot(ground, pts):
        g = ground.copy()
        g.alpha_composite(above)
        if pts:
            draw_cable(ImageDraw.Draw(g), pts)
        return g.crop(box)

    a, b, c = shot(before, None), shot(after, SLACK), shot(after, SEATED)
    w, h = a.width, a.height
    out = Image.new('RGBA', (w * 3 + 120, h), (24, 24, 32, 255))
    for i, im in enumerate((a, b, c)):
        out.alpha_composite(im, (i * w, 0))
    out.alpha_composite(frames.resize((96, 56)), (w * 3 + 12, 20))
    out = out.resize((out.width * 2, out.height * 2), Image.NEAREST)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    out.save(PREVIEW)


def main():
    frames = kratos_frames()
    before, after = clean_ground()
    slack = cable_overlay(SLACK, 'anchor_cable_slack')
    seated = cable_overlay(SEATED, 'anchor_cable_seated')
    write_overlays(slack, seated)
    preview(before, after, frames)
    print('anchor lift drawn:', slack, seated)


if __name__ == '__main__':
    main()
