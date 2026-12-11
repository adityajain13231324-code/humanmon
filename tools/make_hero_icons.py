"""Render 40 px neutral portraits from the owner-authored battle atlases."""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SIZE = 40
OUTLINE = (23, 25, 43, 255)


def hero_frame(path):
    with Image.open(path) as image:
        if image.size not in ((384, 256), (768, 512)):
            raise ValueError(f"Unsupported atlas: {path} ({image.size})")
        side = image.width // 6
        frame = image.crop((0, 0, side, side)).convert("RGBA")
    frame.putalpha(frame.getchannel("A").point(lambda a: 255 if a >= 96 else 0))
    bounds = frame.getbbox()
    if bounds is None:
        raise ValueError(f"Empty idle frame: {path}")
    body = frame.crop(bounds)
    scale = 34 / max(body.size)
    dims = tuple(max(1, round(n * scale)) for n in body.size)
    body = body.resize(dims, Image.Resampling.BOX)
    body.putalpha(body.getchannel("A").point(lambda a: 255 if a >= 96 else 0))
    centered = Image.new("RGBA", (SIZE, SIZE))
    centered.alpha_composite(body, ((SIZE - dims[0]) // 2, 37 - dims[1]))
    ink = Image.new("RGBA", centered.size, OUTLINE)
    ink.putalpha(centered.getchannel("A").filter(ImageFilter.MaxFilter(3)))
    ink.alpha_composite(centered)
    return ink


def main():
    output = ROOT / "assets/ui/hero_icons"
    output.mkdir(parents=True, exist_ok=True)
    roster = [
        hero
        for source in sorted((ROOT / "data/characters").glob("*.json"))
        if source.name != "enemies.json"
        for hero in json.loads(source.read_text(encoding="utf-8-sig"))["characters"]
        if hero["kind"] == "humanmon" and not hero.get("battle_effect_only", False)
        and hero["id"] != "batman_batmobile"
    ]
    cols, span, row_height = 8, 108, 108
    preview = Image.new("RGB", (cols * span, ((len(roster) + cols - 1) // cols) * row_height), "#101426")
    draw = ImageDraw.Draw(preview)
    font = ImageFont.load_default()
    for i, hero in enumerate(roster):
        first = hero_frame(ROOT / hero["sheet"].removeprefix("res://"))
        pair = Image.new("RGBA", (SIZE * 2, SIZE))
        pair.alpha_composite(first)
        pair.alpha_composite(first, (SIZE, -1))
        pair.save(output / f"{hero['id']}.png", optimize=True)
        x, y = i % cols * span, i // cols * row_height
        draw.rectangle((x + 4, y + 4, x + span - 5, y + row_height - 5), fill="#262b42")
        enlarged = first.resize((80, 80), Image.Resampling.NEAREST)
        preview.paste(enlarged, (x + 14, y + 8), enlarged)
        label = hero["name"] if len(hero["name"]) < 20 else hero["name"][:17] + "…"
        draw.text((x + span // 2, y + 90), label, font=font, fill="#fff0bf", anchor="mt")
    preview_path = ROOT / "tools/preview/hero_icons.png"
    preview_path.parent.mkdir(parents=True, exist_ok=True)
    preview.save(preview_path)
    print(f"Wrote {len(roster)} hero icons and {preview_path}")


if __name__ == "__main__":
    main()
