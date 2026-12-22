"""Measures every song in assets/music and writes data/audio/music_levels.json.

For each file: a gain in dB that brings it to TARGET_LUFS (integrated loudness, EBU R128) while keeping its true
peak at or under PEAK_CEILING, and, for songs that end in a silent tail, the second where the music stops, so the
game loops back before the silence (playtest review, Dec 21 2026: some songs were 7 dB apart and town, battle and
title had a 2-second gap at every loop). Main.music_level() reads it. Needs ffmpeg on the PATH.
Usage: python tools/measure_music_levels.py
"""
import json
import os
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC = os.path.join(ROOT, "assets", "music")
OUT = os.path.join(ROOT, "data", "audio", "music_levels.json")
TARGET_LUFS = -15.0
PEAK_CEILING = -1.0       # dBTP after the gain
MAX_CUT, MAX_BOOST = -5.0, 6.0
TAIL_MIN = 1.0            # a silent tail shorter than this is left alone


def measure(name):
    path = os.path.join(MUSIC, name)
    r = subprocess.run(["ffmpeg", "-nostats", "-hide_banner", "-i", path, "-af", "ebur128=peak=true,silencedetect=noise=-50dB:d=1.0", "-f", "null", "-"],
                       capture_output=True, text=True)
    log = r.stderr
    summary = log[log.rfind("Summary:"):]
    lufs = float(re.search(r"I:\s+(-?[\d.]+) LUFS", summary).group(1))
    peak = float(re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", summary).group(1).replace("-inf", "-70"))
    dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                               capture_output=True, text=True).stdout.strip())
    gain = max(MAX_CUT, min(MAX_BOOST, TARGET_LUFS - lufs, PEAK_CEILING - peak))
    entry = {"gain_db": round(gain, 1), "lufs": lufs, "peak": peak}
    starts = [float(x) for x in re.findall(r"silence_start: (-?[\d.]+)", log)]
    if starts and dur - starts[-1] >= TAIL_MIN and starts[-1] > dur * 0.5:
        ends = [float(x) for x in re.findall(r"silence_end: ([\d.]+)", log)]
        if len(ends) < len(starts) or ends[-1] >= dur - 0.3:   # the last silence runs to the end of the file
            entry["loop_end"] = round(starts[-1] + 0.15, 2)
    return name, entry


def main():
    names = sorted(n for n in os.listdir(MUSIC) if n.rsplit(".", 1)[-1] in ("ogg", "mp3", "wav"))
    with ThreadPoolExecutor(8) as pool:
        levels = dict(pool.map(measure, names))
    doc = {"_about": "Made by tools/measure_music_levels.py: per-file gain to %.0f LUFS (peak under %.0f dBTP) and the "
                     "second a silent tail starts. Re-run it after adding or changing a song." % (TARGET_LUFS, PEAK_CEILING),
           "files": levels}
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=1, sort_keys=True)
        f.write("\n")
    print("wrote", OUT, len(levels), "files")


if __name__ == "__main__":
    main()
