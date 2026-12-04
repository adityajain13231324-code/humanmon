"""Extract trusted PNG and JSON data only; no HTML scripts are run.

python tools/import_shinobi_studio.py <studio.html> [--root .]
"""
import argparse
import base64
import hashlib
import io
import json
import re
from collections import Counter
from pathlib import Path

from PIL import Image

LAYERS = {
    "actor": ((128, 128), (64, 120), "caster"),
    "fx_behind": ((192, 160), (96, 144), "target"),
    "fx_front": ((192, 160), (96, 144), "target"),
    "fx_fg": ((320, 180), (0, 0), "stage_2x"),
}
FIGHTERS = "naruto sasuke kakashi itachi madara minato rock_lee gaara".split()
KEYS = ("fighter_id", "move_id", "frame_count", "base_fps", "frame_durations_ms_1x",
        "frame_durations_ms_2x", "beats", "hit_frames", "hit_stop_ms", "camera_shake",
        "reduced_motion", "actor_lerp_to_target", "actor_offsets", "target_offsets", "audio_cues")


def embedded_object(source, name):
    match = re.search(rf"\bconst\s+{re.escape(name)}\s*=\s*", source)
    if not match:
        raise ValueError(f"missing embedded {name}")
    value, _ = json.JSONDecoder().raw_decode(source[match.end():])
    if not isinstance(value, dict):
        raise ValueError(f"not an embedded JSON object: {name}")
    return value


def extract(studio, root):
    article = studio.read_bytes()
    source = article.decode("utf-8")
    manifest = embedded_object(source, "MANIFEST")
    strips = embedded_object(source, "ASSETS")["strips"]
    moves = manifest["moves"]
    ids = [v["move_id"] for v in moves]
    assert len(ids) == len(set(ids)) == 40 and set(ids) == set(strips)
    assert Counter(v["fighter_id"] for v in moves) == dict.fromkeys(FIGHTERS, 5)
    result = {"studio_sha256": hashlib.sha256(article).hexdigest(),
              "reference": manifest["humanmon_reference_lock"], "moves": {}}
    total_frames, input_bytes, output_bytes = 0, 0, 0
    for m in moves:
        move_id = m["move_id"]
        assert re.fullmatch(r"[a-z0-9_]+", move_id) and move_id.startswith(m["fighter_id"] + "_")
        count = m["frame_count"]
        assert count in (12, 16) and m["base_fps"] == 12
        assert m["hit_frames"] and all(0 <= f < count for f in m["hit_frames"])
        assert m["hit_frames"] == sorted(set(m["hit_frames"]))
        for speed in ("1x", "2x"):
            ms = m["frame_durations_ms_" + speed]
            assert len(ms) == count and all(isinstance(v, int) and 0 < v < 250 for v in ms)
        for field in ("actor_offsets", "target_offsets"):
            assert len(m[field]) == count and all(len(row) == 2 for row in m[field])
        m.setdefault("actor_lerp_to_target", [0] * count)
        assert len(m["actor_lerp_to_target"]) == count and all(0 <= v <= 1 for v in m["actor_lerp_to_target"])
        assert set(m["layers"]) == set(strips[move_id]) == set(LAYERS)
        clip = {k: m[k] for k in KEYS}
        clip["layers"] = {}
        total_frames += count
        for name, (cell, pivot, anchor) in LAYERS.items():
            desc = m["layers"][name]
            assert (tuple(desc["frame_size"]), tuple(desc["pivot"]), desc["anchor"]) == (cell, pivot, anchor)
            header, encoded = strips[move_id][name].split(",", 1)
            assert header == "data:image/png;base64"
            raw = base64.b64decode(encoded, validate=True)
            assert raw.startswith(b"\x89PNG\r\n\x1a\n")
            with Image.open(io.BytesIO(raw)) as image:
                w, h = cell
                assert image.format == "PNG" and image.size == (count * w, h)
                src = image.convert("RGBA")
                cols = 8
                out = Image.new("RGBA", (w * cols, h * ((count + cols - 1) // cols)))
                for i in range(count):
                    frame = src.crop((i * w, 0, (i + 1) * w, h))
                    x, y = (i % cols) * w, (i // cols) * h
                    out.paste(frame, (x, y))
                    assert out.crop((x, y, x + w, y + h)).tobytes() == frame.tobytes()
            rel = f"assets/battle/shinobi/{move_id}/{name}.png"
            target = root / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            out.save(target, "PNG", optimize=True)
            clip["layers"][name] = {"path": "res://" + rel, "cell": cell, "pivot": pivot,
                                     "columns": cols, "source_sha256": hashlib.sha256(raw).hexdigest()}
            input_bytes += len(raw)
            output_bytes += target.stat().st_size
        result["moves"][move_id] = clip
    target = root / "data/animation/shinobi_studio.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"{len(moves)} moves, {total_frames} timeline frames, {len(moves)*len(LAYERS)} PNG layers, "
          f"{input_bytes:,} source bytes -> {output_bytes:,} runtime bytes; every RGBA cell is exact.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("html", type=Path)
    parser.add_argument("--root", type=Path, default=Path("."))
    args = parser.parse_args()
    extract(args.html, args.root)
