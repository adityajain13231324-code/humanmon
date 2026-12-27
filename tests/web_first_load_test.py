"""Browser build: the first download (the loading screen before the title) stays small.

    python tests/web_first_load_test.py          (also run by tools/check_everything.py)

Owner, Dec 27 2026: "cut the first loading screen time for godot in the vercel". The browser downloads the engine and
the main game file before the title shows; everything else comes in the background after the game starts. This runs
the real split (export_presets.cfg and data/web_deferred.json are put back afterwards) and checks that:
- the title song is in its own small file, index.title.pck, fetched first, and not in the main file;
- the art of the maps and fights waits in index.early.pck (fetched second), the game waits for it before it shows a
  map or a fight, and nothing the title, options, Custom Hero maker or opening use, and nothing a script preloads,
  is left out of the main file;
- battle backgrounds of the later areas wait in index.world.pck, and the ones the first areas use stay;
- the later chapters' maps (Chapter 4 on) are treated as late;
- the Vercel build Brotli-packs the engine and vercel.json says so.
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
    main_sec = next(s for s in re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", cfg) if re.search(r'(?m)^name="Web"\s*$', s))
    excluded = set(p.strip() for p in re.search(r'(?m)^exclude_filter="(.*)"$', main_sec).group(1).split(","))

    # 1. The title song: its own small file, listed for the loader, out of the main file.
    title = preset_files(cfg, "Web Title")
    check(title is not None, "the split makes a Web Title preset")
    title = title or set()
    for ext in ("ogg", "mp3"):
        path = "assets/music/title." + ext
        if os.path.exists(os.path.join(ROOT, path)):
            check(path in title, "%s is in index.title.pck" % path)
            check(path in excluded, "the main file leaves out %s" % path)
            break
    check(set(doc.get("index.title.pck", [])) == {"res://" + p for p in title},
          "data/web_deferred.json lists index.title.pck's files (the loader's probe)")
    size = sum(os.path.getsize(os.path.join(ROOT, p)) for p in title)
    check(0 < size < 6 << 20, "index.title.pck is small (%.1f MB)" % (size / 1e6))

    # 2. Battle backgrounds: the later areas' wait in the world file, the first areas' come in the start file.
    world = preset_files(cfg, "Web World") or set()
    early = preset_files(cfg, "Web Early")
    check(early is not None, "the split makes a Web Early preset")
    early = early or set()
    for name in ["hopewell", "meadow", "meadow_night", "route1_day", "route1_dusk", "route1_spar", "training_ground",
                 "lab", "town_night", "ink_void", "neon_arena", "sable_ink_cave"]:
        path = "assets/battle/backgrounds/%s_background.png" % name
        if os.path.exists(os.path.join(ROOT, path)):
            check(path not in world and path in early, "the early battle background %s comes in index.early.pck" % name)
    for name in ["kogane_street", "bamboo_grove", "windline_ridge", "pagoda_hall", "pagoda_roof", "clockspire",
                 "stopped_tower", "north_rail", "the_margin", "ropeway_storm", "deep_forest", "warden_pool"]:
        path = "assets/battle/backgrounds/%s_background.png" % name
        if os.path.exists(os.path.join(ROOT, path)):
            check(path in world and path in excluded, "the later battle background %s waits in index.world.pck" % name)
            check("res://" + path in doc.get("index.world.pck", []), "data/web_deferred.json lists %s" % name)
    # BattleScreen falls back to the Hopewell backdrop and picks again when the world file arrives.
    battle = open(os.path.join(ROOT, "scripts", "ui", "battle_screen.gd"), encoding="utf-8").read()
    check("func web_pack_arrived" in battle and "BG_PATH" in battle, "BattleScreen has its backdrop fallback and re-pick")

    # 3. Chapter 4 on is late: its songs wait in index.music2.pck.
    music2 = set(doc.get("index.music2.pck", []))
    for map_id in ["lanternwick", "mire_path", "mirror_grove_hall"]:
        f = os.path.join(ROOT, "data", "maps", map_id + ".json")
        if not os.path.exists(f):
            continue
        song = str(json.load(open(f, encoding="utf-8")).get("music", ""))
        for ext in ("ogg", "mp3"):
            path = "assets/music/%s.%s" % (song, ext)
            if song and os.path.exists(os.path.join(ROOT, path)):
                check("res://" + path in music2 or song in ("town", "town_night", "battle", "indoors"),
                      "%s's song %s waits in index.music2.pck" % (map_id, song))
                break

    # 4. The start file: map and fight art, listed for the loader, out of the main file, in no other file.
    check(set(doc.get("index.early.pck", [])) == {"res://" + p for p in early}, "data/web_deferred.json lists index.early.pck")
    deferred = set()
    for name, files in doc.items():
        if isinstance(files, list):
            deferred |= {str(f).replace("res://", "") for f in files}
    for p in early:
        check(p in excluded, "the main file leaves out %s" % p)
        check(p.startswith(("assets/battle/", "assets/overworld/", "assets/route1/", "assets/music/")), "%s belongs in the start file" % p)
    others = [set(doc.get(k, [])) for k in ("index.world.pck", "index.music2.pck", "index.title.pck")]
    for other in others:
        check(not ({"res://" + p for p in early} & other), "no file is in index.early.pck and another file")
    for folder in ("assets/battle/sheets", "assets/battle/backgrounds", "assets/overworld/route1", "assets/overworld/interiors"):
        if os.path.isdir(os.path.join(ROOT, folder)):
            check(any(p.startswith(folder + "/") for p in early), "index.early.pck has art from %s" % folder)
    # Nothing a script preloads waits in a later file: it loads with the script, at the very start.
    preloaded = set()
    for dirpath, _, files in os.walk(os.path.join(ROOT, "scripts")):
        for f in files:
            if f.endswith(".gd"):
                preloaded |= set(re.findall(r'preload\("res://([^"]+)"\)', open(os.path.join(dirpath, f), encoding="utf-8").read()))
    check(len(preloaded) > 5, "found the scripts' preloads (%d)" % len(preloaded))
    for p in sorted(preloaded):
        check(p not in deferred and p not in excluded, "the preloaded %s stays in the main file" % p)
    # The screens before the gate (title, options, keys, help, Custom Hero, opening, save slots) name no later file.
    split = open(os.path.join(ROOT, "web", "split_presets.py"), encoding="utf-8").read()
    m = re.search(r"START_SCRIPTS = \[(.*?)\]", split, re.S)
    start = re.findall(r'"([^"]+)"', m.group(1)) if m else []
    for must in ["scripts/ui/title_menu.gd", "scripts/ui/settings_screen.gd", "scripts/ui/character_creator.gd",
                 "scripts/story/story_intro.gd", "scripts/ui/save_slots_screen.gd", "scripts/game/avatar_painter.gd"]:
        check(must in start, "web/split_presets.py keeps what %s names in the main file" % must)
    for script in start:
        f = os.path.join(ROOT, script)
        if not os.path.exists(f):
            continue
        for ref in set(re.findall(r'"res://([^"%]+)"', open(f, encoding="utf-8").read())):
            check(ref not in deferred and ref not in excluded, "%s uses %s, which waits in a later file" % (script, ref))
    # The gates: the map waits for the start file, and Test Arena and Multiplayer on the title wait for it too.
    main_gd = open(os.path.join(ROOT, "scripts", "ui", "main.gd"), encoding="utf-8").read()
    check('WEB_START_PACK := "index.early.pck"' in main_gd, "Main names the start file")
    over = main_gd[main_gd.find("func show_overworld()"):]
    over = over[:over.find("\nfunc ", 10)]
    check("wait_pack(WEB_START_PACK)" in over, "show_overworld() waits for the start file")
    check("when_web_ready(show_arena)" in main_gd, "Test Arena waits for the start file")
    check("when_web_ready(func(): show_multiplayer(" in main_gd, "Multiplayer waits for the start file")
    loader = open(os.path.join(ROOT, "scripts", "web", "web_music_loader.gd"), encoding="utf-8").read()
    check("func pack_pending" in loader and "func wait_pack" in loader, "the loader can tell when a file is in")
    check("TRIES" in loader, "a failed download is tried again")
    check("func prefer" in loader and 'loader.call("prefer", _web_map_pending())' in main_gd,
          "a saved story on a later map gets its pictures before the songs")

    # 5. The build: title and start files exported, engine Brotli-packed on Vercel, the header matches.
    build = open(os.path.join(ROOT, "web", "vercel_build.sh"), encoding="utf-8").read()
    check('"Web Title" "$DIST/index.title.pck"' in build, "web/vercel_build.sh exports index.title.pck")
    check('"Web Early" "$DIST/index.early.pck"' in build, "web/vercel_build.sh exports index.early.pck")
    check("brotliCompressSync" in build and '"$DIST/index.wasm"' in build, "web/vercel_build.sh Brotli-packs the engine")
    vercel = json.load(open(os.path.join(ROOT, "vercel.json"), encoding="utf-8"))
    enc = {h["source"]: {x["key"]: x["value"] for x in h["headers"]} for h in vercel["headers"]}
    check(enc.get("/index\\.wasm", {}).get("Content-Encoding") == "br", "vercel.json serves index.wasm as Brotli")
    check(enc.get("/index\\.pck", {}).get("Content-Encoding") == "gzip", "vercel.json serves index.pck as gzip")
    check("/index\\.title\\.pck" in enc, "vercel.json has headers for index.title.pck")
    check("/index\\.early\\.pck" in enc, "vercel.json has headers for index.early.pck")

    print("web first load: %d checks, %d failures" % (checks, failures))
    sys.exit(1 if failures else 0)


main()
