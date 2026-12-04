"""Render the Shinobi Studio's declarative oscillator/envelope variants as PCM.
This does not run the source preview JavaScript or load external media.
"""
import math
from pathlib import Path
import struct
import wave

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / "assets/sfx/shinobi"
VOICES = {
    # waveform, Hz at onset/end, sweep seconds, gain, release seconds
    "shinobi_wind": ("triangle", 380, 660, .14, .18, .15),
    "shinobi_wind_hit": ("triangle", 520, 110, .14, .19, .15),
    "shinobi_impact": ("saw", 170, 42, .15, .23, .16),
    "shinobi_cast": ("sine", 320, 190, .10, .13, .11),
}


def render(name, design):
    shape, start, end, sweep, peak, release = design
    phase, out = 0.0, []
    for i in range(round(.17 * RATE)):
        t = i / RATE
        hz = start * (end / start) ** min(1, t / sweep)
        phase += math.tau * hz / RATE
        if shape == "triangle":
            sample = 2 * math.asin(math.sin(phase)) / math.pi
        elif shape == "saw":
            # Band-limit the attack so the short tone stays clean at every speed.
            sample = sum(math.sin(phase * h) / h for h in range(1, 11)) * 2 / math.pi
        else:
            sample = math.sin(phase)
        envelope = peak * (.001 / peak) ** min(1, t / release)
        envelope *= min(1, t / .002, max(0, .17 - t) / .004)
        out.append(round(sample * envelope * 32767))
    with wave.open(str(OUT / (name + ".wav")), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(struct.pack("<%dh" % len(out), *out))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, design in VOICES.items():
        render(name, design)
