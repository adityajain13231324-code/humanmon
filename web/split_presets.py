"""Splits the web export so the browser game starts sooner.

Rewrites export_presets.cfg (web/vercel_build.sh restores the original afterwards):
- the "Web" preset leaves out the big .ogg/.mp3 songs, except the ones the title screen needs;
- a new "Web Music" preset packs the songs the start of the game plays into index.music.pck, which
  scripts/web/web_music_loader.gd downloads first, in the background; "Web Music 2" packs the later
  chapters' songs and place sounds into index.music2.pck, downloaded after index.world.pck;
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
# The title song (the menu screens play "title" until "menu" is in). Since Dec 27 2026 it comes in its own small file,
# index.title.pck, the FIRST one the loader fetches after the game starts, instead of in the main file: the browser only
# lets sound play after the first click or key press anyway, and its 3 MB made the first loading screen longer.
KEEP_IN_MAIN = {"title"}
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

shadowed, streamed, title_songs = [], [], []
for stem, exts in sorted(by_stem.items()):
    ranked = sorted(exts, key=ORDER.index)
    winner = ranked[0]
    is_streamed = winner in ("ogg", "mp3") and stem not in KEEP_IN_MAIN
    keep = {"wav"} if is_streamed and stem in KEEP_STAND_IN else set()
    shadowed += [f"assets/music/{stem}.{e}" for e in ranked[1:] if e not in keep]
    if is_streamed:
        streamed.append(f"assets/music/{stem}.{winner}")
    elif stem in KEEP_IN_MAIN and winner in ("ogg", "mp3"):
        title_songs.append(f"assets/music/{stem}.{winner}")

CFG_PATH = os.path.join(ROOT, "export_presets.cfg")
cfg = open(CFG_PATH, encoding="utf-8").read()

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

# The "world" file (outside review, Dec 22 2026: aim for a first download near 30 MB): art the first minutes of the
# game don't show. scripts/web/web_music_loader.gd loads it FIRST, before the music, and Main waits for it before
# it opens a map whose pictures are in it (data/web_deferred.json lists them). Until it arrives a battle shows a
# hero's initials instead of its sheet (and redraws once it's in), wild heroes outside the first cast don't spawn,
# and special moves and ULTIMATE bursts use the plain look.
# - battle sheets of heroes outside the first cast (the first chapter's heroes, Goku and Kratos stay);
# - the Shinobi Battle Studio clips, the ULTIMATE bursts and the first cast's special-move strips;
# - pictures only the maps from Kogane on use (Kogane and its Pagoda, Windline, the Skysteps, the Haven, the North
#   Rail, Clockspire, the Stopped Tower, Comet Hollow, the Margin). Hopewell and Route 1 stay in the first file.
# Background sounds (assets/ambience) go in the music file: the game is quiet without them.
import glob
import json
CORE_HEROES = set(CORE_STRIP_HEROES) | {"goku", "kratos"}
# (Dec 27 2026: also Chapter 4's Lanternwick, the Mire Path and the Mirror Grove, and the names the Chapter 5 and 6 maps
# are planned under, so their pictures and songs stay out of the first download too.)
LATE_MAPS = ("kogane", "pagoda", "windline", "skystep", "haven", "north_rail", "clockspire", "stopped_tower", "comet_hollow",
             "lantern", "mire_path", "mirror_grove", "scrap_canyon", "ironmouth", "dead_foundry", "foundry", "echo_",
             "the_margin", "fading_road", "hollowmere", "the_blank")


def map_refs(late):
    out = set()
    for f in glob.glob(os.path.join(ROOT, "data", "maps", "*.json")):
        mid = os.path.basename(f)[:-5]
        if mid.startswith(LATE_MAPS) == late:
            out |= set(re.findall(r'res://([^"]+\.png)', open(f, encoding="utf-8").read()))
    return out


early_refs = map_refs(False)
late_refs = map_refs(True)
world = []
for f in sorted(glob.glob(os.path.join(ROOT, "data", "characters", "*.json"))):
    doc = json.load(open(f, encoding="utf-8"))
    chars = doc.get("characters", []) if isinstance(doc, dict) else doc
    for c in chars:
        if not isinstance(c, dict) or c.get("kind", "humanmon") != "humanmon" or c.get("id") in CORE_HEROES:
            continue
        for key in ("sheet", "sheet_transform", "field_sheet"):
            p = str(c.get(key, "")).replace("res://", "")
            if p and p not in early_refs and os.path.isfile(os.path.join(ROOT, p)):
                world.append(p)
for pattern in ("assets/battle/shinobi/**/*.png", "assets/battle/ultimate/*.png"):
    world += [os.path.relpath(p, ROOT) for p in glob.glob(os.path.join(ROOT, pattern), recursive=True)]
for name in sorted(os.listdir(strips_dir)):
    if name.endswith(".png") and name.startswith(tuple(h + "_" for h in CORE_STRIP_HEROES)):
        world.append(f"assets/battle/move_strips/{name}")
world += [p for p in sorted(late_refs - early_refs) if os.path.isfile(os.path.join(ROOT, p))]
# Battle backgrounds of the later areas (Dec 27 2026, about 4 MB): a fight shows the Hopewell backdrop until the file
# is in, then BattleScreen.web_pack_arrived() picks its own again. These stay in the first file: the ones the arena,
# Hopewell, Route 1, the training ground, the Sable Ink cave and the Neon Ring look use, and any an early map names.
EARLY_BACKGROUNDS = {"hopewell", "meadow", "meadow_night", "route1_day", "route1_dusk", "route1_spar", "route1_shaded",
                     "route1_stream_bridge", "training_ground", "lab", "town_night", "ink_void", "neon_arena", "beach",
                     "sable_ink_cave"}
for f in glob.glob(os.path.join(ROOT, "data", "maps", "*.json")):
    if not os.path.basename(f)[:-5].startswith(LATE_MAPS + ("library_",)):   # (the Grand Library rooms are Clockspire's)
        EARLY_BACKGROUNDS |= set(re.findall(r'"background"\s*:\s*"([a-z0-9_]+)"', open(f, encoding="utf-8").read()))
for name in sorted(os.listdir(os.path.join(ROOT, "assets", "battle", "backgrounds"))):
    if name.endswith("_background.png") and name[:-len("_background.png")] not in EARLY_BACKGROUNDS:
        world.append(f"assets/battle/backgrounds/{name}")
# The painted cards of Chapters 2 on (Dec 27 2026, about 2 MB): ChapterCard waits for its picture, so a card whose
# file isn't in yet just plays on a later map entry.
world += [f"assets/ui/chapter_card_{n}.png" for n in range(2, 10)
          if os.path.isfile(os.path.join(ROOT, "assets", "ui", f"chapter_card_{n}.png"))]
world = sorted(set(world) - set(extra))
ambience = sorted(os.path.relpath(p, ROOT) for p in glob.glob(os.path.join(ROOT, "assets", "ambience", "**", "*"), recursive=True)
                  if p.rsplit(".", 1)[-1] in ("ogg", "mp3", "wav"))
streamed += ambience

# The songs come in two files (audio fix, Dec 23 2026: "with goku i was fighting there was music or smth"). Since the
# world file went first (Dec 22), every song waited behind 29 MB of art, so the first maps and fights (Goku's spar,
# Route 1, Hopewell) played the chiptune stand-ins and then swapped songs in the middle of a fight.
# index.music.pck now holds only what the start of the game plays (the menu, the opening, Hopewell and Route 1, the
# shared battle song, Goku's spar, the jingles and the weather sounds) and is downloaded FIRST; everything else (later
# chapters' songs and place sounds) goes in index.music2.pck after the world file. A song that no early map or
# EARLY_SONGS names goes in the second file.
EARLY_SONGS = {"menu", "battle", "boss", "town", "town_night", "town_rain", "indoors", "home", "lab", "center",
               "cutscene_night", "cutscene_morning", "spar_goku_battle"}
EARLY_SOUNDS = {"birds_day", "crickets_night", "wind", "rain_light", "rain_heavy", "thunder_1", "thunder_2",
                "sea_waves", "cave_drips"}


def music_names(node, out):
    """Every song a map names: its own, its fallback, its after-flag song and each trainer's battle song."""
    if isinstance(node, dict):
        for k, v in node.items():
            if k in ("music", "music_fallback") and isinstance(v, str):
                out.add(v)
            elif k == "ambience" and isinstance(v, str):
                out.add("ambience:" + v)
            else:
                music_names(v, out)
    elif isinstance(node, list):
        for v in node:
            music_names(v, out)


LATE_SONG_MAPS = LATE_MAPS + ("library_",)   # the Grand Library rooms are Clockspire's (Hopewell's is "library")
early_names = set(EARLY_SONGS)
for f in glob.glob(os.path.join(ROOT, "data", "maps", "*.json")):
    if not os.path.basename(f)[:-5].startswith(LATE_SONG_MAPS):
        music_names(json.load(open(f, encoding="utf-8")), early_names)
places = json.load(open(os.path.join(ROOT, "data", "audio", "place_ambience.json"), encoding="utf-8")).get("maps", {})
for mid, entry in places.items():
    if not mid.startswith(LATE_SONG_MAPS):
        for key in ("day", "night"):
            if entry.get(key):
                early_names.add("ambience:places/" + entry[key])
early_names |= {"ambience:" + n for n in EARLY_SOUNDS}


def is_early(path):
    stem = os.path.splitext(path)[0]
    if stem.startswith("assets/music/"):
        name = stem[len("assets/music/"):]
        return name in early_names or name.endswith("_jingle")
    name = stem[len("assets/ambience/"):]
    return ("ambience:" + name.replace("gemini/", "")) in early_names


music_late = [p for p in streamed if not is_early(p)]
streamed = [p for p in streamed if is_early(p)]

# Files a script preloads load with that script, and Main loads nearly every script at the start: they can never wait
# in a later file (the game would not start). Nothing above should list one; this keeps it so if a map ever names one.
preloaded = set()
for f in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True):
    preloaded |= set(re.findall(r'preload\("res://([^"]+)"\)', open(f, encoding="utf-8").read()))
world = [p for p in world if p not in preloaded]
extra = [p for p in extra if p not in preloaded]

# The "start" file (owner, Dec 27 2026: "load the first part when they join so its faster"). The first download keeps
# what the title screen, the options, the Custom Hero maker and the opening scene use (the code, data, menus, fonts,
# sounds, the player's look and the opening pictures). The art of the maps and battles (assets/battle, assets/overworld,
# assets/route1) and the chiptune stand-in songs come right after the title song in index.early.pck, which
# scripts/web/web_music_loader.gd fetches second. Main waits for it (a short "Loading..." note) before anything that
# shows a map or a fight: Continue Story, the end of the opening, Test Arena and Multiplayer.
# Pictures the screens before that gate name by path stay in the first download too, e.g. the player's map sheet that the
# opening scene shows (AvatarPainter.player_walk). tests/web_first_load_test.py reads this list.
START_SCRIPTS = ["scripts/ui/title_menu.gd", "scripts/ui/settings_screen.gd", "scripts/ui/keys_screen.gd",
                 "scripts/ui/character_creator.gd", "scripts/story/story_intro.gd", "scripts/ui/opening_palette.gd",
                 "scripts/ui/save_slots_screen.gd", "scripts/ui/gauntlet_ui.gd", "scripts/ui/gold_dialog.gd",
                 "scripts/ui/dialogue_box.gd", "scripts/game/avatar_painter.gd", "scripts/game/avatar_look.gd",
                 "scripts/ui/hero_icon.gd", "scripts/ui/ui_kit.gd", "scripts/net/online_screen.gd"]
start_refs = set()
for script in START_SCRIPTS:
    if os.path.isfile(os.path.join(ROOT, script)):
        start_refs |= set(re.findall(r'"res://([^"%]+)"', open(os.path.join(ROOT, script), encoding="utf-8").read()))
taken = set(shadowed + streamed + music_late + extra + world + title_songs) | preloaded | start_refs
early = []
for folder in ("assets/battle", "assets/overworld", "assets/route1"):
    for found in glob.glob(os.path.join(ROOT, folder, "**", "*"), recursive=True):
        rel = os.path.relpath(found, ROOT).replace(os.sep, "/")
        if os.path.isfile(found + ".import") and rel not in taken:
            early.append(rel)
for name in sorted(os.listdir(music_dir)):
    rel = "assets/music/" + name
    if name.endswith(".wav") and os.path.isfile(os.path.join(music_dir, name + ".import")) and rel not in taken:
        early.append(rel)
early = sorted(early)

with open(os.path.join(ROOT, "data", "web_deferred.json"), "w", encoding="utf-8") as out:
    json.dump({"_about": "Made by web/split_presets.py for the web build only (deleted after it).",
               "index.early.pck": ["res://" + p for p in early],
               "index.world.pck": ["res://" + p for p in world],
               "index.music2.pck": ["res://" + p for p in music_late],
               "index.title.pck": ["res://" + p for p in title_songs]}, out)

new_head = add_excludes(head, shadowed + streamed + music_late + extra + world + title_songs + early)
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
cfg = cfg.rstrip("\n") + "\n\n" + pack_preset(new_idx + 2, "Web World", world, "index.world.pck")
cfg = cfg.rstrip("\n") + "\n\n" + pack_preset(new_idx + 3, "Web Music 2", music_late, "index.music2.pck")
cfg = cfg.rstrip("\n") + "\n\n" + pack_preset(new_idx + 4, "Web Title", title_songs, "index.title.pck")
cfg = cfg.rstrip("\n") + "\n\n" + pack_preset(new_idx + 5, "Web Early", early, "index.early.pck")

open(CFG_PATH, "w", encoding="utf-8").write(cfg)
print(f"split_presets.py: {len(streamed)} songs and sounds to index.music.pck, {len(music_late)} to index.music2.pck, "
      f"{len(extra)} files to index.extra.pck, "
      f"{len(world)} files to index.world.pck, {len(early)} to index.early.pck, {len(shadowed)} hidden files left out")
