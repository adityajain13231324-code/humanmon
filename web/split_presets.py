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


new_head = add_excludes(head, shadowed + streamed)
cfg = cfg.replace(head, new_head)

files = ", ".join(f'"res://{p}"' for p in streamed)
music_head = head.replace(f"[preset.{web_idx}]", f"[preset.{new_idx}]", 1)
music_head = re.sub(r'(?m)^name="Web"$', 'name="Web Music"', music_head)
music_head = re.sub(r'(?m)^export_filter=".*"$', 'export_filter="resources"', music_head)
music_head = re.sub(r'(?m)^include_filter=".*"$', 'include_filter=""', music_head)
music_head = re.sub(r'(?m)^exclude_filter=".*"$', 'exclude_filter=""', music_head)
music_head = re.sub(r'(?m)^export_path=".*"$', 'export_path="web/dist/index.music.pck"', music_head)
if "export_files=" in music_head:
    music_head = re.sub(r"(?m)^export_files=.*$", f"export_files=PackedStringArray({files})", music_head)
else:
    music_head = music_head.replace('export_filter="resources"', f'export_filter="resources"\nexport_files=PackedStringArray({files})', 1)
music_opts = opts.replace(f"[preset.{web_idx}.options]", f"[preset.{new_idx}.options]", 1)
cfg = cfg.rstrip("\n") + "\n\n" + music_head.rstrip("\n") + "\n\n" + music_opts.rstrip("\n") + "\n"

open(path, "w", encoding="utf-8").write(cfg)
print(f"split_presets.py: {len(streamed)} songs to index.music.pck, {len(shadowed)} hidden files left out")
