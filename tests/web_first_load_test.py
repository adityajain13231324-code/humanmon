"""Browser build: the first download (the loading screen before the title) stays small.

    python tests/web_first_load_test.py          (also run by tools/check_everything.py)

Owner, Dec 27 2026: "cut the first loading screen time for godot in the vercel". The browser downloads the engine and
the main game file before the title shows; everything else comes in the background after the game starts. This runs
the real split (export_presets.cfg and data/web_deferred.json are put back afterwards) and checks that:
- the title song is in its own small file, index.title.pck, fetched first, and not in the main file;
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

    # 2. Battle backgrounds: the later areas' wait in the world file, the first areas' stay.
    world = preset_files(cfg, "Web World") or set()
    for name in ["hopewell", "meadow", "meadow_night", "route1_day", "route1_dusk", "route1_spar", "training_ground",
                 "lab", "town_night", "ink_void", "neon_arena", "sable_ink_cave"]:
        path = "assets/battle/backgrounds/%s_background.png" % name
        if os.path.exists(os.path.join(ROOT, path)):
            check(path not in world and path not in excluded, "the early battle background %s stays in the main file" % name)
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

    # 4. The build: title file exported, engine Brotli-packed on Vercel, the header matches.
    build = open(os.path.join(ROOT, "web", "vercel_build.sh"), encoding="utf-8").read()
    check('"Web Title" "$DIST/index.title.pck"' in build, "web/vercel_build.sh exports index.title.pck")
    check("brotliCompressSync" in build and '"$DIST/index.wasm"' in build, "web/vercel_build.sh Brotli-packs the engine")
    vercel = json.load(open(os.path.join(ROOT, "vercel.json"), encoding="utf-8"))
    enc = {h["source"]: {x["key"]: x["value"] for x in h["headers"]} for h in vercel["headers"]}
    check(enc.get("/index\\.wasm", {}).get("Content-Encoding") == "br", "vercel.json serves index.wasm as Brotli")
    check(enc.get("/index\\.pck", {}).get("Content-Encoding") == "gzip", "vercel.json serves index.pck as gzip")
    check("/index\\.title\\.pck" in enc, "vercel.json has headers for index.title.pck")

    print("web first load: %d checks, %d failures" % (checks, failures))
    sys.exit(1 if failures else 0)


main()
