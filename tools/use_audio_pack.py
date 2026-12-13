"""Puts the owner's Gemini sound pack into the game, cleaned up so it sits in the existing mix.

    python tools/use_audio_pack.py "<pack folder that holds assets/>"

What it does to every file (the pack's own files are never changed):
  * sound effects start on the sound (quiet lead-in trimmed: a door that waits 0.15 s feels laggy),
    then fade in over 2 ms and out over the last quarter (up to 80 ms), so nothing clicks;
  * every file is levelled to the built-in sound it replaces (the pack is 10-20 dB louder, and the
    game's per-sound volumes were tuned on the built-in ones), never above -1 dB peak;
  * loops (music, ambience) get a short blend where the end meets the start, so the repeat has no click.
Output: assets/music/<name>.ogg (wins over the built-in .wav) and assets/sfx|ambience/gemini/<name>.ogg
(main.gd owner_audio picks those first). Needs imageio-ffmpeg (bundled ffmpeg) and numpy.
"""
import os
import subprocess
import sys

import imageio_ffmpeg
import numpy as np

SR = 44100
FF = imageio_ffmpeg.get_ffmpeg_exe()
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC_LOOPS = {"home", "lab", "center"}
ONE_SHOT_AMBIENCE = {"thunder_1", "thunder_2"}
# Longest a sound may be (seconds). Grass steps must end before the next running step (about every 100 ms) or
# they stack up; the built-in ones are 92 ms (tests/grass_audio_test.gd).
MAX_LEN = {"step_grass_1": 0.092, "step_grass_2": 0.092}


def read(path):
    r = subprocess.run([FF, "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def write(a, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a = np.clip(a, -1.0, 1.0).astype(np.float32)
    subprocess.run([FF, "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", path], input=a.tobytes(), check=True)


def rms(a):
    return float(np.sqrt((a.mean(1) ** 2).mean())) + 1e-12


def loudest(a, seconds):
    """RMS of the loudest window: short hits are judged by their punch, not by their tail."""
    m = a.mean(1) ** 2
    w = max(1, min(len(m), int(seconds * SR)))
    c = np.convolve(m, np.ones(w) / w, mode="valid")
    return float(np.sqrt(c.max())) + 1e-12


def fade(a, n, out):
    n = min(n, len(a))
    if n <= 1:
        return a
    ramp = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n))
    a = a.copy()
    if out:
        a[-n:] *= ramp[::-1, None]
    else:
        a[:n] *= ramp[:, None]
    return a


def trim(a):
    """Starts a sound effect on its first real sound and drops silence after it ends."""
    env = np.abs(a).max(1)
    peak = env.max()
    on = np.nonzero(env > peak * 10 ** (-30 / 20))[0]
    end = np.nonzero(env > peak * 10 ** (-55 / 20))[0]
    start = max(0, on[0] - int(0.004 * SR)) if len(on) else 0
    stop = min(len(a), end[-1] + int(0.01 * SR)) if len(end) else len(a)
    return a[start:stop]


def seamless(a, seconds):
    """Blends the last `seconds` into the first, so a loop's repeat point has no click."""
    x = int(seconds * SR)
    if len(a) <= 2 * x:
        return a
    ramp = np.linspace(0, 1, x)[:, None]
    out = a[x:].copy()
    out[-x:] = a[-x:] * (1 - ramp) + a[:x] * ramp
    return out


def level(a, target, now):
    gain = target / now
    peak = np.abs(a).max() * gain
    if peak > 10 ** (-1 / 20):
        gain *= 10 ** (-1 / 20) / peak
    return a * gain, 20 * np.log10(gain)


def process(src, folder, name):
    a = read(src)
    old = None
    for ext in ("wav", "mp3"):
        p = os.path.join(ROOT, "assets", folder, f"{name}.{ext}")
        if os.path.exists(p):
            old = read(p)
            break
    if folder == "music" and name in MUSIC_LOOPS:
        kind = "music loop"
        if old is not None:
            a, g = level(a, rms(old), rms(a))
        a = seamless(a, 0.03)
        dst = os.path.join(ROOT, "assets", "music", f"{name}.ogg")
    elif folder == "music":
        kind = "jingle"
        if old is not None:
            a, g = level(a, loudest(old, 0.3), loudest(a, 0.3))
        a = fade(fade(a, int(0.002 * SR), False), int(0.04 * SR), True)
        dst = os.path.join(ROOT, "assets", "music", f"{name}.ogg")
    elif folder == "ambience" and name in ONE_SHOT_AMBIENCE:
        kind = "ambience once"
        if old is not None:
            a, g = level(a, loudest(old, 0.3), loudest(a, 0.3))
        a = fade(a, int(0.05 * SR), True)
        dst = os.path.join(ROOT, "assets", "ambience", "gemini", f"{name}.ogg")
    elif folder == "ambience":
        kind = "ambience loop"
        if old is not None:
            a, g = level(a, rms(old), rms(a))
        a = seamless(a, 0.05)
        dst = os.path.join(ROOT, "assets", "ambience", "gemini", f"{name}.ogg")
    else:
        kind = "sound effect"
        a = trim(a)
        if name in MAX_LEN:
            a = a[:int(MAX_LEN[name] * SR)]
        if old is not None:
            a, g = level(a, loudest(old, 0.1), loudest(a, 0.1))
        out_n = int(min(0.08, max(0.008, 0.25 * len(a) / SR)) * SR)
        a = fade(fade(a, int(0.002 * SR), False), out_n, True)
        dst = os.path.join(ROOT, "assets", "sfx", "gemini", f"{name}.ogg")
    if old is None:
        g = 0.0
        print(f"  note: {folder}/{name} has no built-in sound to level against; kept as made")
    write(a, dst)
    print(f"{kind:14s} {folder}/{name:16s} {len(a) / SR:6.2f}s  level {g:+6.1f} dB  -> {os.path.relpath(dst, ROOT)}")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    pack = os.path.join(sys.argv[1], "assets")
    for folder in ("music", "sfx", "ambience"):
        base = os.path.join(pack, folder)
        for dirpath, _, files in os.walk(base):
            for f in sorted(files):
                if f.endswith(".ogg"):
                    process(os.path.join(dirpath, f), folder, f[:-4])


if __name__ == "__main__":
    main()
