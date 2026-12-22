"""Splits the web export so the browser game starts sooner.

Rewrites export_presets.cfg (web/vercel_build.sh restores the original afterwards):
- the "Web" preset leaves out the big .ogg/.mp3 songs, except the ones the title screen needs;
- a new "Web Music" preset packs those songs into index.music.pck, which
  scripts/web/web_music_loader.gd downloads in the background;
- songs that a higher-priority file of the same name hides (Main.music_stream() plays .ogg, then .mp3,
  then .wav) are left out of both, since the game never plays them. The exceptions are the chiptune
  .wav stand-ins in KEEP_STAND_IN: they stay in the main file, so battles, the map and the jingles
  have music while index.music.pck is still downloading (Main.music() swaps them for the real song).
Usage: python3 web/split_presets.py <project root>
"""
import os
import re
import sys

ROOT = sys.argv[1]
KEEP_IN_MAIN = {"title", "menu"}   # heard before the music file can arrive
# Small chiptune stand-ins kept while their real song streams in: every normal battle falls back to "battle",
# every map to "town" (Atmosphere.music_track()), and the jingles play over both. About 2.5 MB gzipped.
KEEP_STAND_IN = {"battle", "town", "heal_jingle", "item_jingle", "level_jingle", "move_jingle",
                 "partner_jingle", "save_jingle"}
ORDER = ["ogg", "mp3", "wav"]

music_dir = os.path.join(ROOT, "assets", "music")
by_stem = {}
for name in os.listdir(music_dir):
    if name.endswith(".import") or "." not in name:
        continue
    stem, ext = name.rsplit(".", 1)
    if ext in ORDER:
        by_stem.setdefault(stem, []).append(ext)

shadowed, streamed = [], []
for stem, exts in sorted(by_stem.items()):
    ranked = sorted(exts, key=ORDER.index)
    winner = ranked[0]
    is_streamed = winner in ("ogg", "mp3") and stem not in KEEP_IN_MAIN
    keep = {"wav"} if is_streamed and stem in KEEP_STAND_IN else set()
    shadowed += [f"assets/music/{stem}.{e}" for e in ranked[1:] if e not in keep]
    if is_streamed:
        streamed.append(f"assets/music/{stem}.{winner}")

path = os.path.join(ROOT, "export_presets.cfg")
cfg = open(path, encoding="utf-8").read()

sections = re.split(r"(?m)^(?=\[preset\.\d+(?:\.options)?\]\s*$)", cfg)
web_idx = None
for sec in sections:
    m = re.match(r"\[preset\.(\d+)\]", sec)
    if m and re.search(r'(?m)^name="Web"\s*$', sec):
        web_idx = m.group(1)
if web_idx is None:
    sys.exit("split_presets.py: no preset named Web")
head = next(s for s in sections if s.startswith(f"[preset.{web_idx}]"))
opts = next(s for s in sections if s.startswith(f"[preset.{web_idx}.options]"))
new_idx = 1 + max(int(n) for n in re.findall(r"(?m)^\[preset\.(\d+)\]", cfg))


def add_excludes(text, paths):
    m = re.search(r'(?m)^exclude_filter="(.*)"$', text)
    old = [p.strip() for p in m.group(1).split(",") if p.strip()]
    return text[:m.start()] + 'exclude_filter="' + ", ".join(old + paths) + '"' + text[m.end():]


# The "extra" file (playtest review, Dec 21 2026: the first download was too big): things the game already does
# without while they are missing, so it can arrive after the start. Special-move animation strips of every hero
# outside the first chapter's cast (FighterSprite.play_move falls back to the normal attack pose) and the
# Creator's and Valgrim's voice recordings (their words always show). scripts/web/web_music_loader.gd loads it
# after the music file.
CORE_STRIP_HEROES = ("iron_man", "batman", "black_widow", "captain_america", "deadpool", "edward_elric",
                     "flash", "spider_man", "thor")
extra = []
strips_dir = os.path.join(ROOT, "assets", "battle", "move_strips")
for name in sorted(os.listdir(strips_dir)):
    if name.endswith(".png") and not name.startswith(tuple(h + "_" for h in CORE_STRIP_HEROES)):
        extra.append(f"assets/battle/move_strips/{name}")
for who in ("creator", "valgrim"):
    folder = os.path.join(ROOT, "assets", "voice", who)
    if os.path.isdir(folder):
        for name in sorted(os.listdir(folder)):
            if name.rsplit(".", 1)[-1] in ("ogg", "mp3", "wav"):
                extra.append(f"assets/voice/{who}/{name}")

new_head = add_excludes(head, shadowed + streamed + extra)
cfg = cfg.replace(head, new_head)


def pack_preset(idx, name, files, out):
    listed = ", ".join(f'"res://{p}"' for p in files)
    h = head.replace(f"[preset.{web_idx}]", f"[preset.{idx}]", 1)
    h = re.sub(r'(?m)^name="Web"$', f'name="{name}"', h)
    h = re.sub(r'(?m)^export_filter=".*"$', 'export_filter="resources"', h)
    h = re.sub(r'(?m)^include_filter=".*"$', 'include_filter=""', h)
    h = re.sub(r'(?m)^exclude_filter=".*"$', 'exclude_filter=""', h)
    h = re.sub(r'(?m)^export_path=".*"$', f'export_path="web/dist/{out}"', h)
    if "export_files=" in h:
        h = re.sub(r"(?m)^export_files=.*$", f"export_files=PackedStringArray({listed})", h)
    else:
        h = h.replace('export_filter="resources"', f'export_filter="resources"\nexport_files=PackedStringArray({listed})', 1)
    o = opts.replace(f"[preset.{web_idx}.options]", f"[preset.{idx}.options]", 1)
    return h.rstrip("\n") + "\n\n" + o.rstrip("\n") + "\n"


cfg = cfg.rstrip("\n") + "\n\n" + pack_preset(new_idx, "Web Music", streamed, "index.music.pck")
cfg = cfg.rstrip("\n") + "\n\n" + pack_preset(new_idx + 1, "Web Extra", extra, "index.extra.pck")

open(path, "w", encoding="utf-8").write(cfg)
print(f"split_presets.py: {len(streamed)} songs to index.music.pck, {len(extra)} files to index.extra.pck, "
      f"{len(shadowed)} hidden files left out")
