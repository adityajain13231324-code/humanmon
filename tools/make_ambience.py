"""Synthesize Hopewell's quiet outdoor beds, two distant thunder cues and Kogane's river with its waterwheel.

    python tools/make_ambience.py              -> every sound
    python tools/make_ambience.py kogane_river -> just that one
"""
from pathlib import Path
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "ambience"
TAU = 2 * np.pi


def timebase(seconds):
    return np.arange(round(RATE * seconds)) / RATE


def noise(t, rng, low, high):
    """Circular band-limited noise. Every Fourier bin repeats at the loop boundary."""
    bins = np.fft.rfftfreq(t.size, 1 / RATE)
    spectrum = np.fft.rfft(rng.normal(size=t.size))
    spectrum *= np.exp(-(bins / high)**2) * (1 - np.exp(-(bins / low)**2))
    signal = np.fft.irfft(spectrum, n=t.size)
    return signal / signal.std()


def rain(heavy):
    t = timebase(10)
    rng = np.random.default_rng(41 if heavy else 40)
    hiss = noise(t, rng, 600, 6500)
    wash = noise(t, rng, 65, 1500)
    bed = .54 * hiss + (.95 if heavy else .24) * wash
    # Each little splash is added circularly, including those across the seam.
    for onset in rng.integers(0, len(t), 460 if heavy else 145):
        u = timebase(rng.uniform(.018, .045))
        pitch = rng.uniform(950, 3100)
        drop = np.sin(TAU*pitch*(u + 2*u*u)) * np.hanning(len(u))**2
        bed[(onset + np.arange(len(u))) % len(t)] += rng.uniform(.3, 1.4)*drop
    return bed * (1 + .12*np.cos(TAU*t/10))


def thunder(seconds, seed):
    t = timebase(seconds)
    rng = np.random.default_rng(seed)
    roll = noise(t, rng, 30, 170)
    grain = noise(t, rng, 120, 580)
    signal = np.zeros_like(t)
    for start, strength in [(0, 1), (.52, .65), (1.32, .4)]:
        age = np.maximum(0, t-start)
        signal += strength*(1-np.exp(-age*8))*np.exp(-age*1.4)*(roll+.32*grain*np.exp(-age*3))
    return signal * np.minimum(1, (seconds-t)/.65)**2


def breeze():
    t = timebase(12)
    rng = np.random.default_rng(51)
    gust = (.5 + .5*np.sin(TAU*t/12))**2
    return (.3+.7*gust)*noise(t,rng,45,620) + .14*gust*noise(t,rng,650,1400)


def birds():
    t = timebase(10)
    song = np.zeros_like(t)
    for start, length, pitch, sweep, gain in [
        (.6,.16,2100,750,1), (.85,.24,2850,-900,.8), (3.4,.22,1800,540,.48),
        (3.76,.12,2040,330,.43), (7.2,.18,2320,800,.85), (7.46,.27,3030,-860,.75)]:
        u = timebase(length)
        phase = TAU*(pitch*u + .5*sweep*u*u/length)
        chirp = (np.sin(phase)+.14*np.sin(phase*2))*np.hanning(len(u))**2
        i = round(start*RATE)
        song[i:i+len(u)] += gain*chirp
    return song


def crickets():
    t = timebase(10)
    bed = np.zeros_like(t)
    for freq, packets, pulses, offset, gain in [(3650,13,43,0,1),(4110,17,52,.37,.47)]:
        packet = np.maximum(0, np.cos(TAU*(packets*t/10+offset)))**3
        pulse = (.5-.5*np.cos(TAU*pulses*t))**3
        bed += gain*packet*pulse*np.sin(TAU*freq*t)
    return bed


def sea():
    t = timebase(12)
    rng = np.random.default_rng(71)
    phase = TAU*t/6 + .42*np.sin(TAU*t/12)
    swell = (.5+.5*np.sin(phase))**2
    foam = (.5+.5*np.sin(phase-.8))**3
    return (.19+swell)*noise(t,rng,55,770) + .65*foam*noise(t,rng,800,4300)


def kogane_river():
    """Kogane Crossing: running water, a slow wooden creak, and Ren's "three turns of the wheel, then a little knock"."""
    t = timebase(12)
    rng = np.random.default_rng(83)
    swirl = .5 + .5*np.sin(TAU*t/4 + .6*np.sin(TAU*t/12))
    water = (.55 + .25*swirl)*noise(t, rng, 140, 1900) + .35*swirl*noise(t, rng, 1800, 5200)
    # little bubbles over the stones, added circularly so the loop has no seam
    for onset in rng.integers(0, len(t), 70):
        u = timebase(rng.uniform(.03, .07))
        pitch = rng.uniform(420, 900)
        bub = np.sin(TAU*pitch*(u + 6*u*u)) * np.hanning(len(u))**2
        water[(onset + np.arange(len(u))) % len(t)] += rng.uniform(.4, 1.0)*bub
    # one turn of the wheel = 1 s: a soft wooden creak each turn, and on every fourth beat a hollow knock
    wheel = np.zeros_like(t)
    for beat in range(12):
        start = round(beat*RATE)
        u = timebase(.32)
        creak = np.sin(TAU*(210*u + 90*u*u))*np.exp(-u*9)*(1 + .4*np.sin(TAU*31*u))
        wheel[(start + np.arange(len(u))) % len(t)] += .5*creak
        if beat % 4 == 3:
            k = timebase(.22)
            knock = (np.sin(TAU*240*k) + .55*np.sin(TAU*480*k + 1) + .25*np.sin(TAU*710*k))*np.exp(-k*28)
            knock += .5*noise(k, rng, 300, 2600)*np.exp(-k*60)
            wheel[(start + round(.45*RATE) + np.arange(len(k))) % len(t)] += 3.2*knock
    return water + .9*wheel


def save(name, sound, rms, peak):
    level = min(rms / np.sqrt(np.mean(sound**2)), peak / np.max(np.abs(sound)))
    pcm = np.rint(sound * level * 32767).astype("<i2")
    with wave.open(str(OUT / (name + ".wav")), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(pcm.tobytes())


if __name__ == "__main__":
    import sys
    OUT.mkdir(parents=True, exist_ok=True)
    if sys.argv[1:] == ["kogane_river"]:
        save("kogane_river", kogane_river(), .03, .2)
        raise SystemExit
    save("rain_light", rain(False), .022, .12)
    save("rain_heavy", rain(True), .047, .22)
    save("thunder_1", thunder(3.8, 61), .053, .26)
    save("thunder_2", thunder(4.7, 62), .048, .25)
    save("wind", breeze(), .021, .13)
    save("birds_day", birds(), .016, .105)
    save("crickets_night", crickets(), .016, .09)
    save("sea_waves", sea(), .033, .19)
    save("kogane_river", kogane_river(), .03, .2)
