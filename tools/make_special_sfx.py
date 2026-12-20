"""Sounds for the SPECIAL MOVES cinematics (scripts/ui/special_art_fx.gd).

Everything is made here from noise and oscillators, so it is original and needs no outside files.
The game now ships ElevenLabs takes over all of these (tools/import_special_sfx.py); this set is the fallback.
Writes assets/sfx/special/sp_*.wav (44100 Hz mono, 16-bit). Run: python tools/make_special_sfx.py
"""
from pathlib import Path
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt, fftconvolve

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx" / "special"
rng = np.random.default_rng(2012)


# ------------------------------------------------------------------ building blocks

def t_(sec):
    return np.arange(int(sec * RATE)) / RATE


def noise(sec):
    return rng.uniform(-1, 1, int(sec * RATE))


def lp(x, hz, order=2):
    return sosfilt(butter(order, hz, "low", fs=RATE, output="sos"), x)


def hp(x, hz, order=2):
    return sosfilt(butter(order, hz, "high", fs=RATE, output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=RATE, output="sos"), x)


def sweep_lp(x, f0, f1):
    """a low-pass whose cutoff glides from f0 to f1 (block by block)"""
    out = np.zeros_like(x)
    n = len(x)
    blocks = 64
    zi = None
    for b in range(blocks):
        a, e = n * b // blocks, n * (b + 1) // blocks
        f = f0 + (f1 - f0) * (b / (blocks - 1))
        sos = butter(2, max(40.0, min(f, RATE * 0.45)), "low", fs=RATE, output="sos")
        if zi is None:
            zi = np.zeros((sos.shape[0], 2))
        out[a:e], zi = sosfilt(sos, x[a:e], zi=zi)
    return out


def adsr(n, a, r_pow=2.0, hold=0.0):
    u = np.linspace(0, 1, n)
    att = np.minimum(1, u * n / max(1, a * RATE))
    rel = np.where(u < hold, 1.0, ((1 - u) / max(1e-6, 1 - hold)) ** r_pow)
    return att * rel


def rise(n, p=2.0):
    return np.linspace(0, 1, n) ** p


def sine_glide(sec, f0, f1, curve=1.0):
    t = t_(sec)
    f = f0 + (f1 - f0) * (t / sec) ** curve
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def reverb(x, sec=1.2, mix=0.3, bright=4000):
    ir = lp(noise(sec), bright) * np.exp(-np.linspace(0, 7, int(sec * RATE)))
    ir /= np.abs(ir).sum() ** 0.5 * 6
    wet = fftconvolve(x, ir)[: len(x) + int(sec * RATE * 0.6)]
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry * (1 - mix) + wet * mix * 3


def pad(x, sec):
    return np.concatenate([x, np.zeros(int(sec * RATE))])


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def at(x, sec, total):
    out = np.zeros(int(total * RATE))
    i = int(sec * RATE)
    m = min(len(x), len(out) - i)
    out[i:i + m] += x[:m]
    return out


def soft(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def write(name, x, peak=0.9, fade=0.02):
    x = np.asarray(x, dtype=float)
    f = int(fade * RATE)
    if f and len(x) > f:
        x[-f:] *= np.linspace(1, 0, f)
    x = x / (np.abs(x).max() + 1e-9) * peak
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name, round(len(x) / RATE, 2), "s")


# ------------------------------------------------------------------ the sounds

def title():
    """the title card: a reversed swell that slams into a deep hit"""
    sw = sweep_lp(noise(0.55), 300, 6000) * rise(int(0.55 * RATE), 3)
    hit_n = 1.4
    sub = sine_glide(hit_n, 90, 34, 0.5) * adsr(int(hit_n * RATE), 0.004, 3)
    crack = hp(noise(0.25), 1500) * adsr(int(0.25 * RATE), 0.001, 6)
    body = lp(noise(hit_n), 900) * adsr(int(hit_n * RATE), 0.003, 4) * 0.8
    x = mix(sw * 0.5, at(sub * 1.4 + body, 0.52, 2.0), at(crack * 0.6, 0.52, 2.0))
    return reverb(soft(x, 1.8), 1.6, 0.35)


def charge(sec):
    """energy gathering: a rising hum, a growing shimmer, a pulse that speeds up"""
    n = int(sec * RATE)
    t = t_(sec)
    hum = sine_glide(sec, 70, 220, 1.6) + 0.5 * sine_glide(sec, 140, 440, 1.6) + 0.25 * sine_glide(sec, 211, 660, 1.6)
    pulse_rate = 4 + 18 * (t / sec) ** 2
    pulse = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(pulse_rate) / RATE)
    shimmer = bp(noise(sec), 3000, 9000) * rise(n, 2.5)
    air = sweep_lp(noise(sec), 200, 3500) * rise(n, 2)
    x = hum * pulse * rise(n, 1.3) * 0.7 + shimmer * 0.35 + air * 0.5
    x *= np.minimum(1, (1 - t / sec) * 30)        # stops sharp at the end
    return reverb(soft(x, 1.4), 0.8, 0.2)


def beam(sec=2.0):
    """a huge sustained beam: roaring noise, a buzzing core and a flutter"""
    n = int(sec * RATE)
    t = t_(sec)
    roar = lp(noise(sec), 1400, 4) * 1.6
    core = np.sin(2 * np.pi * 110 * t) * 0.25 + np.sin(2 * np.pi * 55 * t) * 0.7
    flutter = 0.75 + 0.25 * np.sin(2 * np.pi * 23 * t)
    hiss = bp(noise(sec), 3000, 7000) * 0.08
    e = adsr(n, 0.02, 1.2, hold=0.7)
    x = (roar + core + hiss) * flutter * e
    return reverb(soft(x, 1.3), 1.0, 0.25, 3000)


def whoosh(sec=0.6, f0=300, f1=4000, back=True):
    n = int(sec * RATE)
    x = sweep_lp(noise(sec), f0, f1)
    shape = np.sin(np.linspace(0, np.pi, n)) ** (1.5 if back else 0.7)
    return x * shape


def zip_():
    """a teleport blink: a fast up-chirp with a pop"""
    sec = 0.28
    n = int(sec * RATE)
    x = sine_glide(sec, 400, 3200, 2) * adsr(n, 0.002, 2) * 0.6 + hp(noise(sec), 3000) * adsr(n, 0.001, 5) * 0.5
    return reverb(x, 0.4, 0.2)


def hit(variant):
    """a punchy close hit (three variants so a barrage doesn't repeat)"""
    sec = 0.35
    n = int(sec * RATE)
    f0 = [160, 130, 190][variant]
    thump = sine_glide(sec, f0, 45, 0.4) * adsr(n, 0.001, 5)
    snap = bp(noise(sec), 800 + variant * 400, 5000) * adsr(n, 0.0005, 12)
    body = lp(noise(sec), 1200) * adsr(n, 0.001, 7) * 0.7
    return soft((thump * 1.2 + snap * 0.8 + body), 2.0)


def boom(sec=2.8):
    """the big impact: a sub drop, a cracking blast, a rolling tail and falling debris"""
    n = int(sec * RATE)
    sub = sine_glide(sec, 70, 24, 0.35) * adsr(n, 0.003, 2.2) * 1.6
    blast = lp(noise(sec), 3500) * adsr(n, 0.001, 6) * 1.2
    crack = hp(noise(0.12), 2000) * adsr(int(0.12 * RATE), 0.0005, 4)
    roll = lp(noise(sec), 300) * adsr(n, 0.05, 1.4) * 2.2
    debris = np.zeros(n)
    for k in range(26):
        i = int(rng.uniform(0.25, sec - 0.2) * RATE)
        m = int(0.05 * RATE)
        d = bp(noise(0.05), 1500, 6000) * adsr(m, 0.0005, 4) * rng.uniform(0.05, 0.25)
        debris[i:i + m] += d[: n - i]
    x = mix(sub, blast, crack, roll, debris)
    return reverb(soft(x, 2.4), 1.8, 0.3, 2500)


def rumble(sec=3.0):
    n = int(sec * RATE)
    t = t_(sec)
    x = lp(noise(sec), 120, 4) * 6 * (0.7 + 0.3 * np.sin(2 * np.pi * 1.3 * t))
    x += lp(noise(sec), 500) * 0.4 * (0.5 + 0.5 * np.sin(2 * np.pi * 3.1 * t) ** 2)
    return soft(x * adsr(n, 0.6, 1.0, hold=0.5), 1.5)


def fall(sec=1.3):
    """something huge coming down: a falling whistle over a growing roar"""
    n = int(sec * RATE)
    whistle = sine_glide(sec, 2400, 500, 1.3) * 0.25 * rise(n, 1)
    roar = sweep_lp(noise(sec), 300, 2500) * rise(n, 1.6) * 1.2
    sub = sine_glide(sec, 40, 70) * rise(n, 2) * 0.6
    return reverb(soft(whistle + roar + sub, 1.6), 0.8, 0.2)


def slice_():
    """a blade: a bright metallic ring after a fast swish"""
    sec = 0.7
    n = int(sec * RATE)
    t = t_(sec)
    sw = whoosh(0.16, 1500, 9000)
    ring = sum(np.sin(2 * np.pi * f * t) * a for f, a in [(2637, 1), (3951, 0.6), (5274, 0.4), (7040, 0.25)])
    ring *= adsr(n, 0.001, 3) * 0.35
    x = mix(sw * 0.8, at(ring, 0.1, 0.8))
    return reverb(x, 0.9, 0.3, 8000)


def freeze():
    """the world stops: a reversed swell that cuts to silence"""
    sec = 0.9
    n = int(sec * RATE)
    x = reverb(hp(noise(0.3), 800) * adsr(int(0.3 * RATE), 0.001, 3), 0.9, 0.7)[:n]
    x = x[::-1] * rise(len(x), 1.5)
    tone = sine_glide(sec, 200, 900, 2)[: len(x)] * rise(len(x), 3) * 0.4
    return x + tone


def shatter():
    """glass breaking everywhere at once"""
    sec = 1.6
    n = int(sec * RATE)
    x = hp(noise(sec), 2500) * adsr(n, 0.001, 4) * 0.8
    for k in range(60):
        i = int(rng.uniform(0, 0.9) ** 2 * RATE)
        m = int(rng.uniform(0.04, 0.18) * RATE)
        f = rng.uniform(2500, 9000)
        tt = np.arange(m) / RATE
        tink = np.sin(2 * np.pi * f * tt) * np.exp(-tt * rng.uniform(25, 60)) * rng.uniform(0.1, 0.4)
        x[i:i + m] += tink[: n - i]
    return reverb(x, 1.0, 0.3, 9000)


def domain_open():
    """a world opening: a deep swelling chord with a choir-like air"""
    sec = 2.6
    n = int(sec * RATE)
    t = t_(sec)
    chord = sum(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * 0.3 * t * k)) * a
                for k, (f, a) in enumerate([(55, 1.0), (82.4, 0.6), (110, 0.5), (164.8, 0.3), (220, 0.2)]))
    choir = bp(noise(sec), 400, 1400) * (0.5 + 0.5 * np.sin(2 * np.pi * 5 * t)) * 0.5
    x = (chord + choir) * adsr(n, 1.4, 1.0, hold=0.6)
    return reverb(soft(x, 1.3), 2.0, 0.45, 2000)


def domain_close():
    """everything sucked into one point"""
    sec = 0.7
    n = int(sec * RATE)
    x = sweep_lp(noise(sec), 6000, 200) * rise(n, 2)
    x += sine_glide(sec, 600, 60, 0.6) * rise(n, 1.5) * 0.6
    return x


def erupt():
    """a pillar bursting out of the ground"""
    sec = 0.9
    n = int(sec * RATE)
    burst = sweep_lp(noise(sec), 400, 5000) * adsr(n, 0.01, 2.5)
    thud = sine_glide(sec, 110, 40, 0.5) * adsr(n, 0.002, 4)
    return reverb(soft(burst + thud * 1.2, 1.8), 0.8, 0.2)


def spin():
    """a disc spinning up faster and faster"""
    sec = 2.0
    n = int(sec * RATE)
    t = t_(sec)
    rate = 6 + 30 * (t / sec) ** 1.5
    am = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(rate) / RATE)
    x = bp(noise(sec), 600, 4000) * am * rise(n, 1.2)
    x += sine_glide(sec, 120, 380, 1.5) * 0.3 * rise(n, 1)
    return x * np.minimum(1, (1 - t / sec) * 20)


def giant():
    """a giant rising: low roar, grinding stone and a horn-like drone"""
    sec = 2.4
    n = int(sec * RATE)
    t = t_(sec)
    drone = (np.sin(2 * np.pi * 49 * t) + 0.6 * np.sin(2 * np.pi * 73.5 * t) + 0.3 * np.sign(np.sin(2 * np.pi * 98 * t)) * 0.4)
    roar = lp(noise(sec), 600) * 1.5
    x = (drone * 0.9 + roar) * adsr(n, 1.0, 1.2, hold=0.6)
    return reverb(soft(x, 1.6), 1.6, 0.35, 1800)


def swing():
    return reverb(whoosh(1.0, 150, 2500) * 1.4 + sine_glide(1.0, 90, 40) * np.sin(np.linspace(0, np.pi, RATE)) * 0.4, 0.8, 0.2)


def comet():
    """a pass at full speed: a doppler whoosh"""
    sec = 0.5
    n = int(sec * RATE)
    x = sweep_lp(noise(sec), 5000, 600) * np.sin(np.linspace(0, np.pi, n)) ** 0.6
    x += sine_glide(sec, 900, 300) * np.sin(np.linspace(0, np.pi, n)) * 0.25
    return x


def launch():
    """a volley leaving: many quick swishes at once"""
    sec = 0.8
    out = np.zeros(int(sec * RATE))
    for k in range(14):
        w = whoosh(rng.uniform(0.12, 0.25), rng.uniform(800, 2000), rng.uniform(5000, 10000))
        i = int(rng.uniform(0, 0.4) * RATE)
        out[i:i + len(w)] += w[: len(out) - i] * rng.uniform(0.3, 0.7)
    return out


def rattle():
    """many small impacts landing"""
    sec = 2.0
    out = np.zeros(int(sec * RATE))
    for k in range(40):
        h = hit(k % 3) * rng.uniform(0.15, 0.5)
        i = int((rng.uniform(0, 1) ** 1.3) * 1.6 * RATE)
        out[i:i + len(h)] += h[: len(out) - i]
    return soft(out, 1.5)


def cyclone():
    """Levi's spin: wind howling around in a circle, blades whistling past faster and faster"""
    sec = 5.0
    n = int(sec * RATE)
    t = t_(sec)
    rate = 1.5 + 9.0 * (t / sec) ** 1.6                     # passes per second
    phase = np.cumsum(rate) / RATE
    pan = 0.5 + 0.5 * np.cos(2 * np.pi * phase)              # near / far as the blades circle
    howl = bp(noise(sec), 300, 1800) * (0.4 + 0.6 * pan) * rise(n, 0.8) * 1.2
    whistle = np.sin(2 * np.pi * (700 + 500 * pan) * t) * (pan ** 6) * 0.25
    out = howl + whistle
    # a blade swish every half turn
    k = 0
    prev = 0
    for i in range(0, n, 64):
        if int(phase[i] * 2) != prev:
            prev = int(phase[i] * 2)
            w = whoosh(0.14, 1200, 9000) * (0.25 + 0.5 * i / n)
            out[i:i + len(w)] += w[: n - i]
            k += 1
    return soft(out * adsr(n, 0.3, 0.5, hold=0.85), 1.4)


# the element layer, picked from each special's motif
def fire():
    sec = 1.6
    n = int(sec * RATE)
    roar = lp(noise(sec), 900) * adsr(n, 0.08, 1.5) * 1.4
    crack = np.zeros(n)
    for k in range(80):
        i = int(rng.uniform(0, sec - 0.02) * RATE)
        m = int(0.006 * RATE)
        crack[i:i + m] += hp(noise(0.006), 2000) * rng.uniform(0.2, 0.8)
    return soft(roar + crack * adsr(n, 0.05, 1.2), 1.5)


def ice():
    sec = 1.1
    n = int(sec * RATE)
    x = np.zeros(n)
    for k in range(40):
        i = int(rng.uniform(0, 0.7) * RATE)
        m = int(0.12 * RATE)
        tt = np.arange(m) / RATE
        f = rng.uniform(3000, 8000)
        x[i:i + m] += np.sin(2 * np.pi * f * tt) * np.exp(-tt * 40) * rng.uniform(0.1, 0.35)
    x += hp(noise(sec), 4000) * adsr(n, 0.01, 3) * 0.4
    return reverb(x, 1.0, 0.35, 9000)


def zap():
    sec = 0.9
    n = int(sec * RATE)
    t = t_(sec)
    buzz = np.sign(np.sin(2 * np.pi * (60 + 40 * rng.uniform(-1, 1, n).cumsum() / RATE) * t)) * 0.3
    crackle = hp(noise(sec), 1500) * (rng.uniform(0, 1, n) > 0.985) * 3
    snap = hp(noise(0.05), 2500) * adsr(int(0.05 * RATE), 0.0005, 3)
    x = mix((buzz + lp(crackle, 8000)) * adsr(n, 0.005, 1.5), snap)
    return reverb(soft(x, 2), 0.6, 0.2)


def magic():
    sec = 1.3
    n = int(sec * RATE)
    t = t_(sec)
    x = np.zeros(n)
    for k, f in enumerate([880, 1108.7, 1318.5, 1760, 2217.5]):
        on = k * 0.08
        x += at(np.sin(2 * np.pi * f * t[: n - int(on * RATE)]) * np.exp(-t[: n - int(on * RATE)] * 3), on, sec)[:n] * 0.3
    x += bp(noise(sec), 5000, 11000) * adsr(n, 0.2, 2) * 0.25
    return reverb(x, 1.5, 0.45, 10000)


def wind():
    sec = 1.6
    n = int(sec * RATE)
    t = t_(sec)
    x = bp(noise(sec), 300, 2500) * (0.5 + 0.5 * np.sin(2 * np.pi * 1.7 * t + 1)) * adsr(n, 0.4, 1.5)
    return x


def water():
    sec = 1.1
    n = int(sec * RATE)
    x = lp(noise(sec), 2500) * adsr(n, 0.005, 3) * 1.2
    for k in range(25):
        i = int(rng.uniform(0.05, 0.8) * RATE)
        m = int(0.06 * RATE)
        x[i:i + m] += sine_glide(0.06, rng.uniform(600, 1400), rng.uniform(1500, 2600)) * adsr(m, 0.002, 3) * rng.uniform(0.1, 0.35)
    return reverb(x, 0.8, 0.25)


def main():
    write("sp_title", title(), 0.5)
    write("sp_charge_short", charge(1.2), 0.55)
    write("sp_charge_long", charge(2.3), 0.55)
    write("sp_beam", beam(), 0.85)
    write("sp_whoosh", whoosh(), 0.7)
    write("sp_zip", zip_(), 0.6)
    for v in range(3):
        write("sp_hit%d" % (v + 1), hit(v), 0.75)
    write("sp_boom", boom(), 0.95)
    write("sp_rumble", rumble(), 0.6)
    write("sp_fall", fall(), 0.8)
    write("sp_slice", slice_(), 0.6)
    write("sp_freeze", freeze(), 0.6)
    write("sp_shatter", shatter(), 0.8)
    write("sp_domain_open", domain_open(), 0.65)
    write("sp_domain_close", domain_close(), 0.8)
    write("sp_erupt", erupt(), 0.8)
    write("sp_spin", spin(), 0.7)
    write("sp_cyclone", cyclone(), 0.8)
    write("sp_giant", giant(), 0.8)
    write("sp_swing", swing(), 0.8)
    write("sp_comet", comet(), 0.7)
    write("sp_launch", launch(), 0.7)
    write("sp_rattle", rattle(), 0.75)
    write("sp_fire", fire(), 0.6)
    write("sp_ice", ice(), 0.6)
    write("sp_zap", zap(), 0.6)
    write("sp_magic", magic(), 0.55)
    write("sp_wind", wind(), 0.6)
    write("sp_water", water(), 0.6)


if __name__ == "__main__":
    main()
