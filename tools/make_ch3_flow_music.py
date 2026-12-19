"""Turns the owner's Google Flow Chapter 3 songs into loop-ready game files.

    python tools/make_ch3_flow_music.py <folder with the Flow .m4a files>

The folder must hold the Flow downloads under these names: frozen.m4a ("Clockspire (Frozen)"),
awake2.m4a ("Clockspire (Awake)", take 2), rail.m4a ("The North Rail"), oldquarter2b.m4a ("The Old Quarter", take 2, second version),
library2.m4a ("The Grand Library", take 2), tower2.m4a ("The Stopped Tower", take 2), warden2.m4a ("Clock Warden",
take 2) duel.m4a ("Clockwork Duel") and wild.m4a ("Wild Gears"). Needs ffmpeg and numpy. Writes assets/music/<name>.ogg (44.1 kHz Vorbis).

Every song shares the Clockspire Chime, a five-note clock-bell hook (G C B G E in C major, moved into each
song's key), so the chapter sounds like one place.

The loop points were found by comparing the sound after every candidate end with the sound after the loop
start (4 s windows of 48 log-spaced bands plus onsets), then nudged onto the beat with an onset match and onto
the waveform with a short cross-correlation. A crossfade hides the seam (longer where the waveforms don't line
up). "body" songs keep their opening once and loop back to the start time, which must match MUSIC_LOOP_START
in scripts/ui/main.gd; "whole" songs drop the first moment and loop the rest. Each song is levelled to the
Chapter 2 songs (about -16 dB RMS) with peaks kept under -0.3 dB.
"""
import os, subprocess, sys
import numpy as np

SR = 48000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")
TARGET_RMS_DB = -16.0
PEAK = 0.965

# game name: (Flow file, kind, loop start s, loop end s, crossfade ms)
CUTS = {
    "clockspire": ("frozen", "body", 4.50, 60.0783, 40),             # music-box waltz, 55.6 s loop
    "clockspire_awake": ("awake2", "body", 0.75, 51.2750, 40),       # festival waltz, 50.5 s loop
    "north_rail": ("rail", "body", 2.25, 50.2500, 40),               # banjo and train rhythm, 48.0 s loop
    "clockspire_old_quarter": ("oldquarter2b", "body", 2.20, 62.2000, 40),  # sneaky harpsichord, 60.0 s loop
    "grand_library": ("library2", "body", 1.55, 59.7323, 40),       # harp and glass harmonica, 58.2 s loop
    "stopped_tower": ("tower2", "body", 1.70, 52.9000, 40),          # bells and gears, 51.2 s loop
    "clock_warden_battle": ("warden2", "body", 3.50, 64.9979, 40),   # boss, 61.5 s loop
    "clockspire_battle": ("duel", "body", 1.10, 61.7311, 80),        # trainer battles, 60.6 s loop
    "clockspire_wild_battle": ("wild", "body", 1.55, 58.3927, 60),   # wild heroes on Chapter 3 maps, 56.8 s loop
}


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


def cut(x, kind, a, b, xf_ms):
    ia, ib, xf = int(round(a * SR)), int(round(b * SR)), int(xf_ms * SR / 1000)
    if kind == "whole":
        y = x[ia:ib].copy()
        y[:xf] = x[ia:ia + xf] * ease(xf) + x[ib:ib + xf] * (1 - ease(xf))
    else:
        # the end of the file fades into what comes just before the loop start, so the jump back is seamless
        y = x[:ib].copy()
        y[ib - xf:ib] = x[ib - xf:ib] * (1 - ease(xf)) + x[ia - xf:ia] * ease(xf)
        m = int(0.004 * SR)
        y[:m] *= np.linspace(0, 1, m)[:, None]   # no click on the very first sample
    loop = y[ia:] if kind == "body" else y
    gain = 10 ** ((TARGET_RMS_DB - 20 * np.log10(np.sqrt((loop ** 2).mean()) + 1e-12)) / 20)
    gain = min(gain, PEAK / (np.abs(y).max() + 1e-12))
    return y * gain


def main(src):
    for name, (flow, kind, a, b, xf) in CUTS.items():
        y = cut(load(os.path.join(src, flow + ".m4a")), kind, a, b, xf)
        write_ogg(y, os.path.join(OUT, name + ".ogg"))
        print("%-24s %6.2f s, loops from %.2f s" % (name, len(y) / SR, a if kind == "body" else 0.0))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
