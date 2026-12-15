"""Gives every speaking character a dialogue portrait (assets/portraits/<npc id>.png, 64x64).

Three kinds, all original and made here:
1. KOGANE RECOLOURS: Kogane townsfolk borrowed Hopewell sprites, so they looked like clones.
   Each one gets its own sprite (assets/overworld/people/<npc id>.png) and portrait, made by
   turning the clothes and hair of the Hopewell sprite/portrait to new colours. Skin, outlines
   and whites are left alone.
2. BUSTS: characters with their own sprite but no portrait get a flat pixel bust in the same
   style as the existing faces, coloured to match their sprite.
3. HEROES: Kratos, Spider-Man and the Ink Warden use a crop of their own battle model.

These are placeholders in the house style; owner art (Gemini/Astra) can replace any of them by
saving a file with the same name. Run from the project folder:  python tools/make_npc_portraits.py
Then update data/maps/kogane_*.json "sprite" fields to the new ids (already done in the repo).
"""
import colorsys
import os

from PIL import Image, ImageDraw

import apply_hand_fixes   # pixel fixes made by hand (tools/hand_fixes.json) go back in after a remake

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORTRAITS = os.path.join(ROOT, "assets", "portraits")
PEOPLE = os.path.join(ROOT, "assets", "overworld", "people")
SHEETS = os.path.join(ROOT, "assets", "battle", "sheets")
PREVIEW = os.path.join(ROOT, "tools", "preview", "npc_portraits.png")
OUTLINE = (36, 29, 43, 255)

# ----------------------------------------------------------------------------- 1. recolours
# npc id: (Hopewell sprite/portrait it is based on, hue turn in degrees, saturation factor)
KOGANE = {
    "kogane_haru": ("clerk", 150, 1.0),
    "kogane_mart_clerk": ("clerk", 205, 1.0),
    "kogane_sora": ("kid", 120, 1.0),
    "kogane_kiku": ("lady", 280, 1.0),
    "kogane_mart_shopper": ("lady", 150, 1.0),
    "kogane_gate": ("ranger", 200, 0.9),
    "kogane_monk": ("grandpa", 350, 1.6),
    "kogane_fisher": ("fisher", 170, 1.0),
    "kogane_elder": ("mayor", 255, 0.9),
    "kogane_student": ("student", 210, 1.0),
    "kogane_kaito": ("student", 335, 1.1),
    "kogane_jogger": ("jogger", 100, 1.0),
    "kogane_shopper": ("shopper", 230, 1.0),
    "kogane_girl": ("girl", 300, 1.0),
    # extra residents (2026-12-10)
    "kogane_farmer": ("ranger", 90, 1.0),
    "kogane_painter": ("librarian", 140, 1.0),
    "kogane_vendor": ("aide", 30, 1.1),
    "kogane_lantern": ("librarian", 320, 1.0),
    "kogane_kid2": ("kid", 300, 1.0),
    "kogane_traveller": ("jogger", 200, 1.0),
}


def is_skin(h, s, v):
    """Skin of every tone, and natural browns (hair, wood): left as they are."""
    return (h <= 0.14 or h >= 0.97) and 0.12 <= s <= 0.80 and v >= 0.24


def recolour(img, turn, sat):
    img = img.convert("RGBA")
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if v < 0.20 or s < 0.14 or is_skin(h, s, v):
                continue
            h = (h + turn / 360.0) % 1.0
            s = min(1.0, s * sat)
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return img


# ----------------------------------------------------------------------------- 2. busts
SKIN = (238, 192, 154)
BUSTS = {
    "kogane_mio": dict(skin=(243, 207, 168), hair=(32, 34, 46), style="bob", shirt=(236, 238, 240),
                       accent=(79, 179, 165), dress="clinic"),
    "kogane_ren": dict(hair=(70, 46, 32), style="cap", cap=(138, 90, 58), shirt=(200, 184, 160),
                       accent=(122, 82, 54), dress="apron"),
    "kogane_worker": dict(hair=(78, 54, 38), style="hardhat", cap=(232, 176, 48), shirt=(70, 58, 50),
                          accent=(224, 168, 58), dress="apron"),
    "windline_tetsu": dict(skin=(214, 160, 120), hair=(40, 36, 40), style="hardhat", cap=(234, 234, 226),
                           shirt=(52, 64, 90), accent=(224, 122, 42), dress="vest", beard=(60, 52, 56)),
    "kogane_aya": dict(skin=(236, 196, 166), hair=(200, 200, 210), style="bun", shirt=(106, 58, 110),
                       accent=(224, 208, 160), dress="kimono"),
    "route1_mara": dict(hair=(106, 74, 48), style="cap", cap=(74, 138, 74), shirt=(106, 160, 96),
                        accent=(122, 90, 58), dress="strap"),
    "route1_kenji": dict(skin=(232, 184, 144), hair=(28, 28, 36), style="spiky", shirt=(58, 90, 154),
                         accent=(208, 58, 48), dress="scarf"),
    "barista": dict(skin=(246, 206, 172), hair=(208, 112, 58), style="updo", shirt=(244, 244, 240),
                    accent=(154, 200, 224), dress="apron"),
    "comics_owner": dict(hair=(30, 28, 34), style="beanie", cap=(138, 42, 58), shirt=(42, 42, 48),
                         accent=(106, 58, 154), dress="jacket", glasses=True),
}


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)


def rows_only(canvas, layer, max_y):
    """Paste `layer` onto `canvas`, keeping only rows above max_y."""
    cut = layer.copy()
    ImageDraw.Draw(cut).rectangle((0, max_y + 1, 63, 63), fill=(0, 0, 0, 0))
    canvas.alpha_composite(cut)


def bust(spec):
    skin = spec.get("skin", SKIN) + (255,)
    skin_d = shade(skin, 0.86)
    hair = spec["hair"] + (255,)
    hair_d = shade(hair, 0.75)
    shirt = spec["shirt"] + (255,)
    shirt_d = shade(shirt, 0.82)
    acc = spec["accent"] + (255,)
    acc_d = shade(acc, 0.8)
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # torso and neck
    d.polygon([(7, 64), (9, 55), (18, 49), (46, 49), (55, 55), (57, 64)], fill=shirt)
    d.polygon([(40, 49), (46, 49), (55, 55), (57, 64), (45, 64)], fill=shirt_d)
    dress = spec["dress"]
    if dress == "apron":
        d.rectangle((21, 53, 43, 64), fill=acc)
        d.rectangle((38, 53, 43, 64), fill=acc_d)
        d.line((22, 49, 23, 53), fill=acc_d, width=2)
        d.line((42, 49, 41, 53), fill=acc_d, width=2)
    elif dress == "vest":
        d.polygon([(12, 64), (14, 54), (22, 49), (27, 64)], fill=acc)
        d.polygon([(52, 64), (50, 54), (42, 49), (37, 64)], fill=acc_d)
        d.line((13, 59, 26, 59), fill=(238, 238, 210, 255))
        d.line((38, 59, 51, 59), fill=(238, 238, 210, 255))
    elif dress == "strap":
        d.line((15, 51, 45, 64), fill=acc, width=4)
        d.line((15, 54, 43, 66), fill=acc_d, width=1)
    elif dress == "scarf":
        d.polygon([(20, 47), (44, 47), (45, 53), (19, 53)], fill=acc)
        d.polygon([(38, 52), (45, 52), (47, 63), (41, 63)], fill=acc_d)
    elif dress == "kimono":
        d.polygon([(23, 49), (32, 61), (41, 49)], fill=(240, 236, 226, 255))
        d.polygon([(27, 49), (32, 57), (37, 49)], fill=shade(shirt, 0.65))
        d.rectangle((9, 60, 55, 64), fill=acc)
        d.line((9, 60, 55, 60), fill=acc_d)
    elif dress == "clinic":
        d.polygon([(25, 49), (32, 58), (39, 49)], fill=acc)
        d.rectangle((44, 55, 48, 56), fill=(214, 72, 72, 255))
        d.rectangle((45, 54, 47, 57), fill=(214, 72, 72, 255))
    elif dress == "jacket":
        d.rectangle((25, 50, 39, 64), fill=acc)
        d.rectangle((35, 50, 39, 64), fill=acc_d)
        d.line((25, 50, 25, 64), fill=(20, 20, 24, 255))
        d.line((39, 50, 39, 64), fill=(20, 20, 24, 255))
    d.rectangle((27, 42, 37, 50), fill=skin_d)

    # ears, head
    d.ellipse((14, 27, 20, 37), fill=skin_d)
    d.ellipse((44, 27, 50, 37), fill=skin_d)
    d.ellipse((17, 12, 47, 46), fill=skin_d)
    d.ellipse((17, 12, 44, 45), fill=skin)

    # face
    eye = (40, 36, 52, 255)
    for ex in (24, 36):
        d.rectangle((ex, 29, ex + 3, 33), fill=eye)
        d.point((ex + 1, 30), fill=(250, 250, 250, 255))
    d.rectangle((23, 26, 28, 27), fill=hair_d)
    d.rectangle((35, 26, 40, 27), fill=hair_d)
    d.rectangle((31, 34, 32, 37), fill=skin_d)
    d.line((29, 40, 35, 40), fill=(160, 84, 84, 255))
    if spec.get("beard"):
        b = spec["beard"] + (255,)
        d.polygon([(21, 37), (25, 44), (32, 47), (39, 44), (43, 37), (40, 42), (32, 44), (24, 42)], fill=b)
        d.line((28, 40, 36, 40), fill=b)
    if spec.get("glasses"):
        g = (24, 24, 28, 255)
        d.rectangle((22, 27, 29, 35), outline=g)
        d.rectangle((34, 27, 41, 35), outline=g)
        d.line((29, 30, 34, 30), fill=g)

    # hair / headwear (drawn on a layer so it can be cut to the top of the head)
    style = spec["style"]
    lay = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    cap = spec.get("cap", (0, 0, 0)) + (255,)
    if style in ("short", "spiky", "bun", "updo"):
        ld.ellipse((15, 8, 49, 34), fill=hair)
        ld.ellipse((30, 8, 49, 34), fill=hair_d)
        rows_only(im, lay, 23)
        d.rectangle((16, 20, 19, 31), fill=hair)
        d.rectangle((45, 20, 48, 31), fill=hair_d)
        if style == "spiky":
            for x in (17, 23, 29, 35, 41):
                d.polygon([(x, 13), (x + 4, 2 + (x % 3)), (x + 8, 13)], fill=hair)
        if style == "bun":
            d.ellipse((25, 1, 39, 13), fill=hair)
            d.ellipse((31, 3, 39, 13), fill=hair_d)
        if style == "updo":
            d.ellipse((22, 0, 42, 14), fill=hair)
            d.ellipse((33, 2, 42, 14), fill=hair_d)
            d.polygon([(16, 20), (24, 14), (30, 22)], fill=hair)
    elif style == "bob":
        ld.ellipse((14, 7, 50, 36), fill=hair)
        ld.ellipse((32, 7, 50, 36), fill=hair_d)
        rows_only(im, lay, 24)
        d.rectangle((14, 20, 21, 45), fill=hair)
        d.rectangle((43, 20, 50, 45), fill=hair_d)
    elif style == "cap":
        d.rectangle((16, 22, 19, 32), fill=hair)
        d.rectangle((45, 22, 48, 32), fill=hair_d)
        ld.ellipse((15, 6, 49, 30), fill=cap)
        ld.ellipse((32, 6, 49, 30), fill=shade(cap, 0.82))
        rows_only(im, lay, 21)
        d.rectangle((13, 20, 51, 24), fill=shade(cap, 0.7))
    elif style == "hardhat":
        d.rectangle((16, 22, 19, 31), fill=hair)
        d.rectangle((45, 22, 48, 31), fill=hair_d)
        ld.ellipse((15, 4, 49, 32), fill=cap)
        ld.ellipse((33, 4, 49, 32), fill=shade(cap, 0.85))
        rows_only(im, lay, 20)
        d.rectangle((31, 5, 33, 20), fill=shade(cap, 0.9))
        d.rectangle((10, 19, 54, 23), fill=shade(cap, 0.75))
    elif style == "beanie":
        d.rectangle((16, 22, 19, 33), fill=hair)
        d.rectangle((45, 22, 48, 33), fill=hair_d)
        ld.ellipse((14, 4, 50, 34), fill=cap)
        ld.ellipse((33, 4, 50, 34), fill=shade(cap, 0.82))
        rows_only(im, lay, 22)
        d.rectangle((14, 18, 50, 23), fill=shade(cap, 0.72))
        for x in range(16, 50, 4):
            d.line((x, 18, x, 23), fill=shade(cap, 0.6))
    return outline(im)


def outline(im):
    src = im.copy()
    a = src.load()
    out = im.load()
    for y in range(64):
        for x in range(64):
            if a[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 64 and 0 <= ny < 64 and a[nx, ny][3] and ny < 63:
                    out[x, y] = OUTLINE
                    break
    return im


# ----------------------------------------------------------------------------- 3. heroes
# npc id: (battle sheet, frame size, frame column, frame row, crop size, mirror)
HEROES = {
    "route1_kratos": ("kratos.png", 128, 0, 0, 64, True),
    "kogane_spider_man": ("spider_man.png", 128, 0, 0, 64, True),
    "sable_ink_warden": ("ink_warden.png", 64, 0, 0, 64, False),
}


def hero(sheet, fs, col, row, crop, mirror):
    im = Image.open(os.path.join(SHEETS, sheet)).convert("RGBA")
    fr = im.crop((col * fs, row * fs, col * fs + fs, row * fs + fs))
    if fs == crop:
        out = fr
    else:
        box = fr.getbbox()
        top = box[1]
        # centre on the head: the opaque pixels in the top 20 rows of the figure
        xs = [x for y in range(top, min(fs, top + 20)) for x in range(fs) if fr.getpixel((x, y))[3] > 40]
        cx = sum(xs) // max(1, len(xs))
        left = max(0, min(fs - crop, cx - crop // 2))
        out = fr.crop((left, max(0, top - 4), left + crop, max(0, top - 4) + crop))
    if mirror:
        out = out.transpose(Image.FLIP_LEFT_RIGHT)   # face into the text box, like the other portraits
    return out


def main():
    made = []
    for npc, (base, turn, sat) in KOGANE.items():
        recolour(Image.open(os.path.join(PEOPLE, base + ".png")), turn, sat).save(os.path.join(PEOPLE, npc + ".png"))
        recolour(Image.open(os.path.join(PORTRAITS, base + ".png")), turn, sat).save(os.path.join(PORTRAITS, npc + ".png"))
        made.append(npc)
    for npc, spec in BUSTS.items():
        bust(spec).save(os.path.join(PORTRAITS, npc + ".png"))
        made.append(npc)
    for npc, args in HEROES.items():
        hero(*args).save(os.path.join(PORTRAITS, npc + ".png"))
        made.append(npc)
    # preview sheet: portrait above, field sprite (when recoloured) below
    cols = len(made)
    sheet = Image.new("RGBA", (cols * 72, 72 + 52), (58, 66, 88, 255))
    for i, npc in enumerate(made):
        p = Image.open(os.path.join(PORTRAITS, npc + ".png")).convert("RGBA")
        sheet.alpha_composite(p, (i * 72 + 4, 4))
        sp = os.path.join(PEOPLE, npc + ".png")
        if os.path.exists(sp):
            s = Image.open(sp).convert("RGBA").crop((0, 0, 32, 48))
            sheet.alpha_composite(s, (i * 72 + 20, 74))
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(PREVIEW)
    apply_hand_fixes.apply_all()
    print("made", len(made), "portraits; preview:", os.path.relpath(PREVIEW, ROOT))


if __name__ == "__main__":
    main()
