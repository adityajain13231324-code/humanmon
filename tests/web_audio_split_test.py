"""Browser build audio: the songs the start of the game plays come in the first download, and the music buffer is big.

    python tests/web_audio_split_test.py          (also run by tools/check_everything.py)

Owner, Dec 23 2026: "with goku i was fighting there was music or smth" on the web playtest. Two causes:
- Since Dec 22 every song waited behind the 29 MB world file, so Goku's spar, Route 1 and Hopewell played the chiptune
  stand-ins and then swapped songs in the middle of a fight. web/split_presets.py now puts the early game's songs in
  index.music.pck, which scripts/web/web_music_loader.gd downloads FIRST, and later chapters' songs in index.music2.pck.
- The browser build mixes songs between frames into a buffer of audio/driver/output_latency.web milliseconds. At 100
  ms a busy frame (a battle starting, a big picture loading) left gaps in the music. It is 300 ms now.
This runs the real split (export_presets.cfg and data/web_deferred.json are put back afterwards) and checks the result.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
checks = 0
failures = 0


def check(ok, what):
    global checks, failures
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + what)


def preset_files(cfg, name):
    for sec in re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", cfg):
        if re.search(r'(?m)^name="%s"\s*$' % re.escape(name), sec):
            m = re.search(r"(?m)^export_files=PackedStringArray\((.*)\)$", sec)
            return set(re.findall(r'"res://([^"]+)"', m.group(1))) if m else set()
    return None


def winners():
    """The song file the game plays for each name (Main.music_stream(): .ogg, then .mp3, then .wav)."""
    by = {}
    for f in os.listdir(os.path.join(ROOT, "assets", "music")):
        if "." in f and not f.endswith(".import"):
            stem, ext = f.rsplit(".", 1)
            by.setdefault(stem, []).append(ext)
    return {s: "assets/music/%s.%s" % (s, sorted(e, key=["ogg", "mp3", "wav"].index)[0]) for s, e in by.items()}


def main():
    tmp = tempfile.mkdtemp()
    cfg_path = os.path.join(ROOT, "export_presets.cfg")
    deferred = os.path.join(ROOT, "data", "web_deferred.json")
    shutil.copy(cfg_path, os.path.join(tmp, "export_presets.cfg"))
    try:
        out = subprocess.run([sys.executable, os.path.join(ROOT, "web", "split_presets.py"), ROOT], capture_output=True, text=True)
        check(out.returncode == 0, "split_presets.py runs: " + out.stderr[-400:])
        cfg = open(cfg_path, encoding="utf-8").read()
        doc = json.load(open(deferred, encoding="utf-8"))
    finally:
        shutil.copy(os.path.join(tmp, "export_presets.cfg"), cfg_path)
        if os.path.exists(deferred):
            os.remove(deferred)
        shutil.rmtree(tmp)
    early, late = preset_files(cfg, "Web Music"), preset_files(cfg, "Web Music 2")
    check(early is not None and late is not None, "the split makes the Web Music and Web Music 2 presets")
    early, late = early or set(), late or set()
    check(not (early & late), "no file is in both song files: %s" % sorted(early & late)[:5])
    check(set(doc.get("index.music2.pck", [])) == {"res://" + p for p in late},
          "data/web_deferred.json lists index.music2.pck's files (the loader's probe and is_pending)")

    win = winners()
    # 1. What the start of the game plays is in the first song file: the menu, the opening, Hopewell (its rooms share
    #    "indoors"), Route 1, the Sable Ink cave, the shared battle song, Goku's spar, and the weather.
    for song in ["menu", "cutscene_night", "cutscene_morning", "town", "indoors", "battle", "spar_goku_battle"]:
        check(win.get(song) in early, "the first song file has %s (%s)" % (song, win.get(song)))
    for map_id in ["hopewell_town", "route1", "route1_fork", "sable_ink_cave"]:
        m = json.load(open(os.path.join(ROOT, "data", "maps", map_id + ".json"), encoding="utf-8"))
        song = str(m.get("music", ""))
        if song and song in win:
            check(win[song] in early, "%s's song %s is in the first song file" % (map_id, song))
        amb = str(m.get("ambience", ""))
        if amb and os.path.exists(os.path.join(ROOT, "assets", "ambience", amb + ".wav")):
            check("assets/ambience/%s.wav" % amb in early, "%s's background sound %s is in the first song file" % (map_id, amb))
    for bed in ["birds_day", "crickets_night", "wind", "rain_light", "rain_heavy"]:
        g = "assets/ambience/gemini/%s.ogg" % bed
        if os.path.exists(os.path.join(ROOT, g)):
            check(g in early, "the weather sound %s is in the first song file" % bed)
    places = json.load(open(os.path.join(ROOT, "data", "audio", "place_ambience.json"), encoding="utf-8"))["maps"]
    check("assets/ambience/places/%s.ogg" % places["hopewell_town"]["day"] in early, "Hopewell's town sound is in the first song file")
    for f in os.listdir(os.path.join(ROOT, "assets", "music")):
        if f.endswith(".ogg") and "jingle" in f:
            check("assets/music/" + f in early, "the jingle %s is in the first song file" % f)

    # 2. Later chapters' songs wait in the second file (they'd slow the first one down).
    for song in ["kogane_crossing", "clockspire", "grand_library", "valgrim_battle", "rift_warden_battle", "pagoda_climb"]:
        if song in win:
            check(win[song] in late, "the later song %s is in the second song file" % song)

    # 3. Every song the main file leaves out is in one of the two (nothing is lost).
    main_sec = next(s for s in re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", cfg) if re.search(r'(?m)^name="Web"\s*$', s))
    excluded = set(p.strip() for p in re.search(r'(?m)^exclude_filter="(.*)"$', main_sec).group(1).split(","))
    for song, path in win.items():
        if path.endswith((".ogg", ".mp3")) and song != "title":
            check(path in early | late, "the song %s is in a song file" % path)
            check(path in excluded, "the main file leaves out %s" % path)
    for dirpath, _, files in os.walk(os.path.join(ROOT, "assets", "ambience")):
        for f in files:
            if f.rsplit(".", 1)[-1] in ("ogg", "mp3", "wav"):
                rel = os.path.relpath(os.path.join(dirpath, f), ROOT).replace(os.sep, "/")
                check(rel in early | late, "the background sound %s is in a song file" % rel)

    # 4. The loader fetches the early songs first, then the art, the later songs and the extras.
    loader = open(os.path.join(ROOT, "scripts", "web", "web_music_loader.gd"), encoding="utf-8").read()
    packs = loader[loader.find("const PACKS"):]
    order = re.findall(r'\["(index\.[a-z0-9]+\.pck)"', packs[:packs.find("\n]")])
    check(order == ["index.title.pck", "index.early.pck", "index.music.pck", "index.world.pck", "index.music2.pck", "index.extra.pck"],
          "download order %s" % order)
    check(re.search(r"download_chunk_size\s*=\s*CHUNK", loader) is not None, "downloads read big pieces a frame")
    build = open(os.path.join(ROOT, "web", "vercel_build.sh"), encoding="utf-8").read()
    check('"Web Music 2" "$DIST/index.music2.pck"' in build, "web/vercel_build.sh exports index.music2.pck")

    # 5. The browser's music buffer rides over a busy frame.
    proj = open(os.path.join(ROOT, "project.godot"), encoding="utf-8").read()
    m = re.search(r"(?m)^driver/output_latency\.web=(\d+)", proj)
    check(m is not None and int(m.group(1)) >= 250, "audio/driver/output_latency.web is at least 250 ms")

    print("web audio split: %d checks, %d failures" % (checks, failures))
    sys.exit(1 if failures else 0)


main()
