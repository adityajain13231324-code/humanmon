"""Valgrim's storm sounds (Chapter 2 ropeway lesson): thunder, rumble, charge, crack, zap, whoosh, impact, howl.
Made from noise and oscillators. Writes assets/sfx/storm/storm_*.wav (22050 Hz mono, 16-bit)."""
from pathlib import Path
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx" / "storm"
rng = np.random.default_rng(1207)


def lowpass(x, k):
    """simple one-pole low-pass, k in 0..1 (smaller = darker)"""
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def env(n, attack, release_pow=2.0):
    u = np.linspace(0, 1, n)
    a = np.minimum(1, u * n / max(1, attack * RATE))
    return a * (1 - u) ** release_pow


def noise(sec):
    return rng.uniform(-1, 1, int(sec * RATE))


def write(name, x, peak=0.85):
    x = x / (np.abs(x).max() + 1e-9) * peak
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name, round(len(x) / RATE, 2), "s")


def thunder(sec=2.6):
    n = int(sec * RATE)
    crack = noise(sec) * env(n, 0.002, 9.0)
    body = lowpass(noise(sec), 0.05) * env(n, 0.03, 1.6) * 3.0
    roll = lowpass(noise(sec), 0.012) * env(n, 0.25, 1.2) * 6.0
    # a few rumbling bursts in the tail
    for at in (0.35, 0.8, 1.3):
        i = int(at * RATE)
        m = n - i
        roll[i:] += lowpass(rng.uniform(-1, 1, m), 0.02) * env(m, 0.05, 3.0) * 3.0
    return crack * 0.9 + body + roll


def rumble(sec=3.0):
    n = int(sec * RATE)
    u = np.linspace(0, 1, n)
    x = lowpass(noise(sec), 0.008) * 10.0
    return x * np.minimum(1, u * 4) * (1 - u) ** 0.8


def charge(sec=1.8):
    n = int(sec * RATE)
    t = np.arange(n) / RATE
    hz = 70 * (1 + 5 * (t / sec) ** 2)
    ph = 2 * np.pi * np.cumsum(hz) / RATE
    buzz = np.sign(np.sin(ph)) * 0.35 + np.sin(ph * 2.01) * 0.3
    crackle = (rng.uniform(0, 1, n) > 0.985) * rng.uniform(-1, 1, n) * (t / sec)
    return (buzz + crackle * 2) * np.minimum(1, t / 0.2) * np.minimum(1, (sec - t) / 0.05)


def crack(sec=1.2):
    n = int(sec * RATE)
    x = noise(sec) * env(n, 0.001, 6.0)
    for i in range(6):
        at = int(rng.uniform(0, 0.25) * RATE)
        m = int(0.03 * RATE)
        x[at:at + m] += rng.uniform(-1, 1, m) * 1.5
    return x + lowpass(noise(sec), 0.06) * env(n, 0.01, 2.5) * 2


def zap(sec=0.35):
    n = int(sec * RATE)
    t = np.arange(n) / RATE
    hz = 1800 * (0.3 + 0.7 * (1 - t / sec))
    ph = 2 * np.pi * np.cumsum(hz) / RATE
    return (np.sign(np.sin(ph)) * 0.4 + noise(sec) * 0.6) * env(n, 0.001, 3.0)


def whoosh(sec=1.0):
    n = int(sec * RATE)
    u = np.linspace(0, 1, n)
    x = noise(sec)
    k = 0.02 + 0.25 * np.sin(np.pi * u)
    y = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += k[i] * (x[i] - acc)
        y[i] = acc
    return y * np.sin(np.pi * u) ** 1.5 * 3


def impact(sec=2.2):
    n = int(sec * RATE)
    t = np.arange(n) / RATE
    boom = np.sin(2 * np.pi * np.cumsum(55 * np.exp(-t * 2.0) + 28) / RATE) * np.exp(-t * 2.2) * 1.4
    return boom + thunder(sec) * 0.7


def howl(sec=2.0):
    n = int(sec * RATE)
    t = np.arange(n) / RATE
    u = t / sec
    hz = 320 + 260 * np.sin(np.pi * np.minimum(1, u * 1.3)) + 6 * np.sin(2 * np.pi * 5 * t)
    ph = 2 * np.pi * np.cumsum(hz) / RATE
    v = np.sin(ph) + 0.35 * np.sin(ph * 2) + 0.15 * np.sin(ph * 3)
    return v * np.minimum(1, u * 6) * (1 - u) ** 1.2 + lowpass(noise(sec), 0.1) * 0.2


if __name__ == "__main__":
    write("storm_thunder", thunder())
    write("storm_rumble", rumble(), 0.6)
    write("storm_charge", charge(), 0.55)
    write("storm_crack", crack())
    write("storm_zap", zap(), 0.45)
    write("storm_whoosh", whoosh(), 0.6)
    write("storm_impact", impact(), 0.9)
    write("storm_howl", howl(), 0.5)
