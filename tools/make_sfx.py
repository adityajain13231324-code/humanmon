"""Makes HUMANMON's simple original 8-bit sound effects (no outside files).
Run:  python tools/make_sfx.py   -> writes assets/sfx/*.wav  (22050 Hz, mono, 16-bit)
Change the numbers below and run it again to tweak a sound."""
import math, os, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")


def square(freq, t):
    return 1.0 if (t * freq) % 1.0 < 0.5 else -1.0


class Noise:
    """Game Boy style noise (15-bit LFSR), always the same sequence."""
    def __init__(self):
        self.reg = 0x7FFF
        self.val = 1.0
        self.acc = 0.0

    def step(self, rate_hz):
        self.acc += rate_hz / RATE
        while self.acc >= 1.0:
            self.acc -= 1.0
            bit = (self.reg ^ (self.reg >> 1)) & 1
            self.reg = (self.reg >> 1) | (bit << 14)
            self.val = 1.0 if self.reg & 1 else -1.0
        return self.val


def tone(notes, vol=0.35):
    """notes: list of (start_hz, end_hz, seconds). Square wave with a short fade out per note."""
    out = []
    for f0, f1, dur in notes:
        n = int(dur * RATE)
        phase = 0.0
        for i in range(n):
            k = i / max(1, n - 1)
            f = f0 + (f1 - f0) * k
            phase += f / RATE
            env = min(1.0, (n - i) / (0.012 * RATE))  # tiny fade so it doesn't click
            out.append((1.0 if phase % 1.0 < 0.5 else -1.0) * vol * env)
    return out


def noise(dur, rate0, rate1, vol, decay=4.0):
    nz = Noise()
    n = int(dur * RATE)
    out = []
    for i in range(n):
        k = i / max(1, n - 1)
        out.append(nz.step(rate0 + (rate1 - rate0) * k) * vol * math.exp(-decay * k))
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [max(-1.0, min(1.0, sum(t[i] for t in tracks if i < len(t)))) for i in range(n)]


def save(name, samples):
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s * 32000)) for s in samples))
    print("wrote", os.path.normpath(path), "%.2fs" % (len(samples) / RATE))


SOUNDS = {
    "menu_move": tone([(1320, 1320, 0.035)], 0.18),
    "menu_select": tone([(880, 880, 0.045), (1320, 1320, 0.07)], 0.22),
    "menu_back": tone([(990, 990, 0.045), (660, 660, 0.07)], 0.22),
    "attack": mix(tone([(520, 180, 0.16)], 0.22), noise(0.16, 9000, 3000, 0.18, 3.0)),
    "hit": noise(0.14, 6000, 1500, 0.55, 5.0),
    "hit_super": mix(noise(0.26, 9000, 1200, 0.6, 4.0), tone([(160, 70, 0.2)], 0.35)),
    "hit_weak": noise(0.09, 3000, 1500, 0.3, 6.0),
    "faint": tone([(620, 90, 0.55)], 0.28),
    "guard": tone([(1500, 1500, 0.04), (1800, 1800, 0.04), (1500, 1500, 0.04), (1800, 1800, 0.08)], 0.16),
    "send_out": tone([(523, 523, 0.06), (659, 659, 0.06), (784, 784, 0.1)], 0.22),
    "charge": tone([(200, 600, 0.35), (600, 200, 0.2)], 0.2),
    "victory": tone([(523, 523, 0.1), (659, 659, 0.1), (784, 784, 0.1), (1046, 1046, 0.3)], 0.25),
    "defeat": tone([(392, 392, 0.18), (330, 330, 0.18), (262, 262, 0.4)], 0.25),
    "transform": mix(tone([(300, 1400, 0.45), (1400, 1400, 0.12)], 0.2), noise(0.55, 2000, 9000, 0.12, 1.5)),
    "level_up": tone([(523, 523, 0.08), (659, 659, 0.08), (784, 784, 0.08), (1046, 1046, 0.08), (784, 784, 0.08), (1046, 1046, 0.22)], 0.22),
    "dodge": mix(tone([(900, 1600, 0.08)], 0.14), noise(0.12, 12000, 6000, 0.12, 3.0)),
    "heal": tone([(784, 784, 0.07), (988, 988, 0.07), (1175, 1175, 0.07), (1568, 1568, 0.14)], 0.18),
    # Story Mode (overworld + cutscene)
    "bump": tone([(110, 90, 0.07)], 0.25),
    "encounter": tone([(1046, 1046, 0.05), (1318, 1318, 0.05), (1046, 1046, 0.05), (1318, 1318, 0.05), (1568, 1568, 0.05), (1760, 1760, 0.12)], 0.2),
    "star": mix(tone([(2400, 900, 0.9)], 0.12), noise(0.9, 12000, 2500, 0.08, 1.2)),
    "flash": mix(noise(0.6, 4000, 12000, 0.25, 2.0), tone([(200, 1600, 0.5)], 0.15)),
    "door": mix(noise(0.18, 1800, 600, 0.22, 3.0), tone([(330, 330, 0.06), (440, 440, 0.1)], 0.12)),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, s in SOUNDS.items():
        save(name, s)
