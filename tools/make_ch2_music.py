"""Turns the owner's Google Flow Chapter 2 songs into loop-ready game files.

    python tools/make_ch2_music.py <folder with the Flow .m4a files>

The folder must hold kogane_approach.m4a, cable_trail.m4a, skysteps.m4a, skystep_haven.m4a,
rift_warden_battle.m4a, ropeway_ride.m4a and stone_awaken_jingle_full.m4a (Flow's downloads,
renamed). Needs ffmpeg and numpy. Writes assets/music/<name>.ogg (44.1 kHz Vorbis).

The loop points were picked on the beat grid (a whole number of bars) where the music
after the cut sounds most like the music at the loop start, then a 30 ms crossfade hides
the seam. Songs with an intro loop back to MUSIC_LOOP_START in scripts/ui/main.gd.
"""
import os, subprocess, sys
import numpy as np

SR = 48000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")

# name: (kind, start s, end s). "whole" loops the whole file, "body" keeps the intro and
# loops from start s (must match MUSIC_LOOP_START), "once" plays once with a fade out.
CUTS = {
    "kogane_approach": ("whole", 0.93, 60.941),      # 84 BPM, 84 beats
    "cable_trail": ("whole", 0.124, 61.786),         # 108 BPM, 112 beats; Flow's take fades out after this
    "skysteps": ("whole", 0.055, 62.674),            # 116 BPM, 120 beats
    "skystep_haven": ("body", 10.44, 67.831),        # 92 BPM, quiet intro once, 88-beat loop
    "rift_warden_battle": ("body", 4.51, 70.11),     # 150 BPM, intro hit once, 164-beat loop
    "ropeway_ride": ("once", 0.0, 28.48),            # one-shot cue
}
JINGLE = ("stone_awaken_jingle_full", "stone_awaken_jingle", 1.11, 5.85)


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()


def write_ogg(y, out):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", out],
                   input=np.clip(y, -1, 1).astype(np.float32).tobytes(), check=True)


def ease(n):
    return (np.sin(np.linspace(0, np.pi / 2, n)) ** 2)[:, None]


def main(src):
    xf = int(0.03 * SR)
    for name, (kind, a, b) in CUTS.items():
        x = load(os.path.join(src, name + ".m4a"))
        ia, ib = int(a * SR), int(b * SR)
        if kind == "whole":
            y = x[ia:ib].copy()
            y[:xf] = x[ia:ia + xf] * ease(xf) + x[ib:ib + xf] * (1 - ease(xf))
        elif kind == "body":
            y = x[:ib].copy()
            y[ib - xf:ib] = x[ib - xf:ib] * (1 - ease(xf)) + x[ia - xf:ia] * ease(xf)
        else:
            y = x[ia:ib].copy()
            n = int(0.3 * SR)
            y[-n:] *= ((1 - np.linspace(0, 1, n)) ** 2)[:, None]
        write_ogg(y, os.path.join(OUT, name + ".ogg"))
        print(name, round(len(y) / SR, 2), "s")
    srcname, name, a, b = JINGLE
    x = load(os.path.join(src, srcname + ".m4a"))
    y = x[int(a * SR):int(b * SR)].copy()
    n = int(0.6 * SR)
    y[-n:] *= ((1 - np.linspace(0, 1, n)) ** 2)[:, None]
    m = int(0.004 * SR)
    y[:m] *= np.linspace(0, 1, m)[:, None]
    write_ogg(y, os.path.join(OUT, name + ".ogg"))
    print(name, round(len(y) / SR, 2), "s")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
