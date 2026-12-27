#!/usr/bin/env bash
# Builds the HUMANMON browser playtest on Vercel's or Render's build machine.
# Render runs it with HUMANMON_PREGZIP=0 (Render's CDN compresses the files itself)
# and HUMANMON_SITE_URL set to its own address (used for link previews).
# Downloads the official Godot 4.7.2 editor and export templates (checked against
# Godot's published SHA-512 sums), exports the "Web" preset, then adds the
# playtest page extras from web/shell.
set -euo pipefail

GODOT_VER="4.7.2"
BASE="https://github.com/godotengine/godot/releases/download/${GODOT_VER}-stable"
EDITOR_ZIP="Godot_v${GODOT_VER}-stable_linux.x86_64.zip"
EDITOR_SHA="9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65"
TPZ="Godot_v${GODOT_VER}-stable_export_templates.tpz"
TPZ_SHA="ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="${TMPDIR:-/tmp}/humanmon-godot"
DIST="$ROOT/web/dist"
TEMPLATES="$HOME/.local/share/godot/export_templates/${GODOT_VER}.stable"
mkdir -p "$TOOLS" "$TEMPLATES"

fetch() { # url file sha512
  if [ ! -f "$TOOLS/$2" ] || ! echo "$3  $TOOLS/$2" | sha512sum -c --status; then
    curl -fsSL --retry 3 -o "$TOOLS/$2" "$1"
  fi
  echo "$3  $TOOLS/$2" | sha512sum -c -
}
fetch "$BASE/$EDITOR_ZIP" "$EDITOR_ZIP" "$EDITOR_SHA"
fetch "$BASE/$TPZ" "$TPZ" "$TPZ_SHA"

python3 - "$TOOLS/$EDITOR_ZIP" "$TOOLS/$TPZ" "$TOOLS" "$TEMPLATES" <<'PY'
import os, sys, zipfile
editor_zip, tpz, tools, templates = sys.argv[1:]
with zipfile.ZipFile(editor_zip) as z:
    name = z.namelist()[0]
    z.extract(name, tools)
    os.chmod(os.path.join(tools, name), 0o755)
    os.replace(os.path.join(tools, name), os.path.join(tools, "godot"))
with zipfile.ZipFile(tpz) as z:
    for want in ("web_nothreads_release.zip", "web_nothreads_debug.zip", "version.txt"):
        with open(os.path.join(templates, want), "wb") as out:
            out.write(z.read("templates/" + want))
PY

rm -rf "$DIST" && mkdir -p "$DIST"
cd "$ROOT"
# Split the early game's songs and the weather sounds into index.music.pck, later chapters' art into index.world.pck,
# later chapters' songs and place sounds into index.music2.pck, extra art and voices into index.extra.pck and the title
# song into index.title.pck, and the art of the maps and fights into index.early.pck (all
# loaded in the background, in that order, by scripts/web/web_music_loader.gd).
# The preset change is for this build only: the original export_presets.cfg comes back on exit.
cp export_presets.cfg "$TOOLS/export_presets.cfg.orig"
trap 'cp "$TOOLS/export_presets.cfg.orig" "$ROOT/export_presets.cfg"; rm -f "$ROOT/data/web_deferred.json"' EXIT
python3 "$ROOT/web/split_presets.py" "$ROOT"
"$TOOLS/godot" --headless --path "$ROOT" --export-release "Web" "$DIST/index.html"
"$TOOLS/godot" --headless --path "$ROOT" --export-pack "Web Music" "$DIST/index.music.pck"
"$TOOLS/godot" --headless --path "$ROOT" --export-pack "Web Extra" "$DIST/index.extra.pck"
"$TOOLS/godot" --headless --path "$ROOT" --export-pack "Web World" "$DIST/index.world.pck"
"$TOOLS/godot" --headless --path "$ROOT" --export-pack "Web Music 2" "$DIST/index.music2.pck"
"$TOOLS/godot" --headless --path "$ROOT" --export-pack "Web Title" "$DIST/index.title.pck"
"$TOOLS/godot" --headless --path "$ROOT" --export-pack "Web Early" "$DIST/index.early.pck"
test -s "$DIST/index.pck" && test -s "$DIST/index.wasm" && test -s "$DIST/index.music.pck" && test -s "$DIST/index.extra.pck" \
  && test -s "$DIST/index.world.pck" && test -s "$DIST/index.music2.pck" && test -s "$DIST/index.title.pck" \
  && test -s "$DIST/index.early.pck"

python3 "$ROOT/web/patch_index.py" "$DIST/index.html" "${HUMANMON_SITE_URL:-https://humanmon.vercel.app}"
cp "$ROOT"/web/shell/* "$DIST/"
# On Vercel the engine and game files go out compressed (vercel.json sends Content-Encoding for them). The engine is
# Brotli-packed at the strongest setting (about 40 MB -> 6.9 MB; gzip gave 10 MB, Dec 27 2026), with Node's built-in
# Brotli (Vercel's build machine always has Node; this stops the build if it can't, so the header never lies). The
# game file stays gzip: its pictures are already packed, so Brotli gains almost nothing there.
# Render compresses on its own, so it skips this step.
if [ "${HUMANMON_PREGZIP:-1}" = "1" ]; then
  python3 - "$DIST/index.pck" <<'PY'
import gzip, os, shutil, sys
for path in sys.argv[1:]:
    with open(path, "rb") as src, gzip.GzipFile(path + ".gz", "wb", 9, mtime=0) as dst:
        shutil.copyfileobj(src, dst, 1 << 20)
    os.replace(path + ".gz", path)
PY
  node -e '
const z = require("zlib"), fs = require("fs"), f = process.argv[1], d = fs.readFileSync(f);
const P = z.constants;
const b = z.brotliCompressSync(d, {params: {[P.BROTLI_PARAM_QUALITY]: 11, [P.BROTLI_PARAM_LGWIN]: 24, [P.BROTLI_PARAM_SIZE_HINT]: d.length}});
if (z.brotliDecompressSync(b).compare(d) !== 0) throw new Error("brotli round trip failed");
fs.writeFileSync(f, b);
console.log("index.wasm brotli:", d.length, "->", b.length);' "$DIST/index.wasm"
fi
ls -la "$DIST"
