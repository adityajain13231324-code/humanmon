"""Makes assets/ambience/the_margin.wav: the background loop for the Margin, the Creator's room.

A low room hum with a faint buzz from the desk lamp, a slow clock tick, now and then a page turning or sliding
off the desk, and a pencil scratching somewhere far off. Every sound wraps round the end, so the loop has no
seam. Original, made entirely by this script (seeded, so it rebuilds the same).

Run from the project folder:  python tools/make_margin_ambience.py
"""
import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ambience", "the_margin.wav")
SR = 22050
SECONDS = 24.0
TARGET_DB = -31.0


def onepole(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = a * acc + (1 - a) * x[i]
        y[i] = acc
    return y


def add(out, sound, t):
    start = int(t * SR)
    idx = (start + np.arange(len(sound))) % len(out)
    out[idx] += sound


def main():
    rng = np.random.default_rng(4242)
    n = int(SR * SECONDS)
    tt = np.arange(n) / SR
    out = np.zeros(n)
    # room hum: 50 Hz and its harmonics (whole cycles in 24 s, so it loops), breathing slowly
    for f, g in ((50, 0.05), (100, 0.03), (150, 0.012), (240, 0.006)):
        out += np.sin(2 * np.pi * f * tt) * g
    out *= 0.8 + 0.2 * np.sin(2 * np.pi * tt / SECONDS * 2)
    # air: soft brown noise
    m = int(SR * 1.0)
    noise = np.cumsum(rng.normal(0, 1, n + m))
    noise -= np.convolve(noise, np.ones(3001) / 3001, mode="same")
    air = onepole(noise, 600)
    ramp = np.linspace(0.0, 1.0, m)
    bed = air[:n].copy()
    bed[:m] = air[:m] * ramp + air[n:n + m] * (1 - ramp)
    bed /= np.abs(bed).max() + 1e-9
    out += bed * 0.05
    # the clock: a tick every second, tock a little lower
    tick_n = int(SR * 0.03)
    tk = np.arange(tick_n) / SR
    for s in range(int(SECONDS)):
        f = 2400 if s % 2 == 0 else 1900
        add(out, np.sin(2 * np.pi * f * tk) * np.exp(-tk * 260) * 0.09, s + 0.5)
    # pages: filtered noise swishes, a turn or a slide
    t = 1.3
    while t < SECONDS:
        ln = rng.uniform(0.25, 0.6)
        k = int(SR * ln)
        env = np.sin(np.linspace(0, np.pi, k)) ** 1.5
        sw = rng.normal(0, 1, k)
        sw = sw - onepole(sw, 1200)          # keep the papery highs
        add(out, sw * env * rng.uniform(0.05, 0.11), t)
        t += rng.uniform(2.5, 6.0)
    # a far pencil: short scratch strokes in a little burst
    for start in (6.0, 15.5, 21.0):
        for j in range(rng.integers(3, 6)):
            k = int(SR * rng.uniform(0.06, 0.12))
            sc = rng.normal(0, 1, k) * np.hanning(k)
            sc = sc - onepole(sc, 2500)
            add(out, sc * 0.035, start + j * rng.uniform(0.12, 0.2))
    frames = out[: n - n % 1102].reshape(-1, 1102)
    rms = np.sqrt((frames ** 2).mean(axis=1))
    out *= 10 ** (TARGET_DB / 20) / np.sqrt((rms ** 2).mean())
    peak = np.abs(out).max()
    if peak > 0.89:
        out *= 0.89 / peak
    pcm = (np.clip(out, -1, 1) * 32767).astype(np.int16)
    with wave.open(OUT, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote", os.path.relpath(OUT, ROOT), "%.1f s" % SECONDS)


if __name__ == "__main__":
    main()
