"""Makes assets/ambience/cave_drips.wav: the background loop for Sable Ink Cave.

A low, slow rumble (filtered noise) with water drops falling into still pools,
each with a short cave echo. Drop tails wrap around the end, so the loop has no
seam. Original, drawn entirely by this script (seeded, so it rebuilds the same).

Run from the project folder:  python tools/make_cave_ambience.py
"""
import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ambience", "cave_drips.wav")
SR = 22050
SECONDS = 24.0
TARGET_DB = -30.0   # loudness over the audible part, like the other beds


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = a * acc + (1 - a) * x[i]
        y[i] = acc
    return y


def drop(freq):
    """One water drop: a quick falling 'plink' with a tiny bubble after it."""
    n = int(SR * 0.22)
    t = np.arange(n) / SR
    f = freq * (1.0 + 0.9 * np.exp(-t * 60))          # pitch falls fast
    phase = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(phase) * np.exp(-t * 26)
    bub = np.sin(2 * np.pi * freq * 1.9 * t) * np.exp(-((t - 0.05) ** 2) / 0.0004) * 0.25
    return body + bub


def main():
    rng = np.random.default_rng(1707)
    n = int(SR * SECONDS)
    out = np.zeros(n)

    # Rumble: brown-ish noise, low-passed twice, breathing slowly.
    m = int(SR * 1.0)                                                 # cross-fade length at the loop point
    noise = np.cumsum(rng.normal(0, 1, n + m))
    noise -= np.convolve(noise, np.ones(4001) / 4001, mode="same")   # remove drift
    long = lowpass(lowpass(noise, 140), 90)
    ramp = np.linspace(0.0, 1.0, m)
    rumble = long[:n].copy()
    rumble[:m] = long[:m] * ramp + long[n:n + m] * (1 - ramp)         # the end flows straight into the start
    rumble /= np.abs(rumble).max() + 1e-9
    breathe = 0.75 + 0.25 * np.sin(2 * np.pi * np.arange(n) / n * 3)  # whole cycles: loops cleanly
    out += rumble * breathe * 0.10

    # Drops: irregular, some close together, a few deep "plonks" from the big pool.
    t = 0.4
    while t < SECONDS:
        freq = rng.choice([rng.uniform(900, 1500), rng.uniform(500, 800)], p=[0.75, 0.25])
        amp = rng.uniform(0.35, 0.8)
        d = drop(freq) * amp
        # cave echo: three softer, later copies
        for delay, gain in [(0.0, 1.0), (0.11, 0.32), (0.23, 0.16), (0.37, 0.07)]:
            start = int((t + delay) * SR)
            idx = (start + np.arange(len(d))) % n                       # wrap the tail into the start
            out[idx] += d * gain
        t += rng.choice([rng.uniform(0.25, 0.6), rng.uniform(1.0, 2.6)], p=[0.3, 0.7])

    frames = out.reshape(-1, int(SR * 0.05)) if n % int(SR * 0.05) == 0 else out[: n - n % int(SR * 0.05)].reshape(-1, int(SR * 0.05))
    rms = np.sqrt((frames ** 2).mean(axis=1))
    audible = rms[rms > 10 ** (-45 / 20) * np.abs(out).max()]
    loud = np.sqrt((audible ** 2).mean())
    out *= 10 ** (TARGET_DB / 20) / loud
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
