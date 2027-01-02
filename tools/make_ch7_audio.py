"""Chapter 7's songs, place sounds and sound effects, synthesised from scratch (original, no outside files or samples).

    python tools/make_ch7_audio.py

Writes:
  assets/music/fading_road.ogg           90 BPM, D minor: piano over a soft pad, the way a road sounds when it's fading
  assets/music/hollowmere.ogg            72 BPM, A minor: a music box left running in an empty town
  assets/music/hollowmere_restored.ogg   the same tune in A major with strings, piano, bass and soft drums
  assets/music/the_blank.ogg             almost nothing: a low drone, glass tones, swells that breathe in
  assets/music/unwritten_battle.ogg      150 BPM: the final battle, driving bass and drums, a choir, and a key change
                                         halfway as it rewrites itself
  assets/ambience/places/fading_road_wind.ogg, blank_hum.ogg, hollowmere_restored.ogg   24 s seamless loops
  assets/sfx/chapter7/tear.wav, rewrite.wav, fade.wav

Every song and loop is rendered with its reverb tail wrapped round to the start, so it loops with no seam.
The ElevenLabs credits were spent for the month (Jan 2027), so these are made in code; drop a file with the same name
into assets/music/ to replace one. Needs numpy and ffmpeg (Vorbis).
"""
import math
import os
import subprocess
import tempfile

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
RNG = np.random.default_rng(20270102)


def midi(name):
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in '#b':
        acc += 1 if rest[0] == '#' else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + NOTE[letter] + acc


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def env(n, a=0.01, d=0.1, s=0.7, r=0.2, length=None):
    """ADSR over n samples; `length` (s) is how long the key is held before the release."""
    t = np.arange(n) / SR
    hold = length if length is not None else n / SR - r
    e = np.where(t < a, t / max(a, 1e-4), np.where(t < a + d, 1 - (1 - s) * (t - a) / max(d, 1e-4), s))
    rel = np.clip((t - hold) / max(r, 1e-4), 0, 1)
    return e * (1 - rel)


# ------------------------------------------------------------------ instruments (mono, return arrays)

def keys(f, dur, vel=0.8):
    n = int((dur + 1.6) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, amp in ((1, 1.0), (2, 0.42), (3, 0.2), (4, 0.11), (5, 0.06), (6, 0.03)):
        fk = f * k * (1 + 0.0004 * k * k)
        if fk > SR / 2.2:
            break
        out += amp * np.sin(2 * math.pi * fk * t) * np.exp(-t * (1.2 + 1.1 * k))
    hammer = RNG.normal(0, 1, n) * np.exp(-t * 90) * 0.05
    e = env(n, 0.004, 0.2, 0.6, 0.35, dur)
    return (out + hammer) * e * vel * 0.32


def bell(f, dur, vel=0.8, ratio=3.5, index=2.2):
    n = int((dur + 2.5) * SR)
    t = np.arange(n) / SR
    mod = np.sin(2 * math.pi * f * ratio * t) * index * np.exp(-t * 2.5)
    out = np.sin(2 * math.pi * f * t + mod) * np.exp(-t * 1.6)
    out += 0.3 * np.sin(2 * math.pi * f * 2.0 * t) * np.exp(-t * 3.2)
    return out * np.minimum(1, t / 0.002) * vel * 0.28


def saw_add(f, t, cutoff, detune=0.0):
    out = np.zeros_like(t)
    nh = max(1, int(cutoff / f))
    for k in range(1, min(nh, 40) + 1):
        out += ((-1) ** (k + 1)) * np.sin(2 * math.pi * f * k * (1 + detune) * t) / k
    return out * 0.6


def pad(f, dur, vel=0.6, cutoff=1600, attack=0.6, release=1.2, vib=0.0):
    n = int((dur + release + 0.1) * SR)
    t = np.arange(n) / SR
    wob = 1 + vib * np.sin(2 * math.pi * 5.1 * t) * np.minimum(1, t / 0.8)
    out = np.zeros(n)
    for d in (-0.006, 0.0, 0.0065):
        out += saw_add(f, t * wob, cutoff, d)
    e = env(n, attack, 0.3, 0.85, release, dur)
    return out * e * vel * 0.12


def pluck(f, dur, vel=0.8, bright=0.5):
    n = int((dur + 0.6) * SR)
    period = max(2, int(SR / f))
    buf = RNG.uniform(-1, 1, period)
    out = np.zeros(n)
    i = 0
    blend = 0.5 + 0.49 * bright
    while i < n:
        m = min(period, n - i)
        out[i:i + m] = buf[:m]
        nxt = blend * buf + (1 - blend) * np.roll(buf, 1)
        buf = nxt * 0.996
        i += m
    return out * env(n, 0.001, 0.05, 0.9, 0.15, dur) * vel * 0.35


def bass(f, dur, vel=0.8, cutoff=700):
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    out = saw_add(f, t, cutoff) * 0.55 + np.sin(2 * math.pi * f * t) * 0.8
    return out * env(n, 0.005, 0.12, 0.75, 0.08, dur) * vel * 0.33


def kick(vel=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f = 48 + 110 * np.exp(-t * 28)
    ph = 2 * math.pi * np.cumsum(f) / SR
    return (np.sin(ph) * np.exp(-t * 7) + RNG.normal(0, 1, n) * np.exp(-t * 200) * 0.12) * vel * 0.9


def snare(vel=1.0):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    noise = RNG.normal(0, 1, n)
    noise = noise - np.concatenate([[0], noise[:-1]]) * 0.6
    return (noise * np.exp(-t * 16) * 0.5 + np.sin(2 * math.pi * 190 * t) * np.exp(-t * 22) * 0.6) * vel * 0.55


def hat(vel=1.0, open_=False):
    n = int((0.25 if open_ else 0.06) * SR)
    t = np.arange(n) / SR
    noise = RNG.normal(0, 1, n)
    noise = noise - np.concatenate([[0], noise[:-1]])
    return noise * np.exp(-t * (14 if open_ else 70)) * vel * 0.16


def shaker(vel=1.0):
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    noise = RNG.normal(0, 1, n)
    noise = noise - np.concatenate([[0], noise[:-1]])
    return noise * np.sin(math.pi * t / t[-1]) ** 2 * vel * 0.09


# ------------------------------------------------------------------ mixing

class Track:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.L = np.zeros(self.n + 10 * SR)
        self.R = np.zeros(self.n + 10 * SR)

    def add(self, sig, at, pan=0.0, gain=1.0):
        i = int(at * SR)
        m = min(len(sig), len(self.L) - i)
        if m <= 0:
            return
        gl = math.cos((pan + 1) * math.pi / 4) * gain
        gr = math.sin((pan + 1) * math.pi / 4) * gain
        self.L[i:i + m] += sig[:m] * gl
        self.R[i:i + m] += sig[:m] * gr

    def finish(self, reverb=0.25, room=2.2, width=1.0):
        L, R = self.L, self.R
        if reverb > 0:
            ir_n = int(room * SR)
            t = np.arange(ir_n) / SR
            decay = np.exp(-t * 6.9 / room)
            irl = RNG.normal(0, 1, ir_n) * decay
            irr = RNG.normal(0, 1, ir_n) * decay
            irl[: int(0.012 * SR)] = 0
            irr[: int(0.017 * SR)] = 0
            size = 1 << int(math.ceil(math.log2(len(L) + ir_n)))
            wl = np.fft.irfft(np.fft.rfft(L, size) * np.fft.rfft(irl, size), size)[:len(L)]
            wr = np.fft.irfft(np.fft.rfft(R, size) * np.fft.rfft(irr, size), size)[:len(R)]
            norm = 1.0 / math.sqrt(np.sum(decay ** 2) * 2)
            L = L + wl * reverb * norm * 6
            R = R + wr * reverb * norm * 6
        # wrap the tail onto the start so the loop is seamless
        outL, outR = L[:self.n].copy(), R[:self.n].copy()
        tail = len(L) - self.n
        k = 0
        while k < tail:
            m = min(self.n, tail - k)
            outL[:m] += L[self.n + k:self.n + k + m]
            outR[:m] += R[self.n + k:self.n + k + m]
            k += m
        mid, side = (outL + outR) / 2, (outL - outR) / 2 * width
        outL, outR = mid + side, mid - side
        peak = max(np.max(np.abs(outL)), np.max(np.abs(outR)), 1e-6)
        st = np.stack([outL, outR], 1) / peak * 0.89
        return np.tanh(st * 1.15) / math.tanh(1.15) * 0.92


def loudness(path):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-i', path, '-af', 'ebur128', '-f', 'null', '-'],
                       capture_output=True, text=True)
    vals = [ln for ln in r.stderr.splitlines() if ln.strip().startswith('I:')]
    return float(vals[-1].split()[1]) if vals else -14.0


def write_ogg(st, path, quality=5, target=-15.5):
    """Writes a Vorbis file at a steady loudness (one fixed gain, so the loop seam is untouched), like the other songs."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as tmp:
        write_wav(st, tmp.name)
    gain = 10 ** ((target - loudness(tmp.name)) / 20.0)
    write_wav(np.clip(st * min(gain, 1.0), -1, 1), tmp.name)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp.name, '-c:a', 'libvorbis', '-q:a', str(quality), path], check=True)
    os.unlink(tmp.name)
    print('wrote', os.path.relpath(path, ROOT), '%.1f s' % (len(st) / SR))


def write_wav(st, path):
    import wave
    data = (np.clip(st, -1, 1) * 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1 if st.ndim == 1 else 2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def plus(*sigs):
    n = max(len(x) for x in sigs)
    out = np.zeros(n)
    for x in sigs:
        out[:len(x)] += x
    return out


def chord(names):
    return [hz(midi(n)) for n in names.split()]


# ------------------------------------------------------------------ songs

def fading_road():
    bpm = 90
    b = 60.0 / bpm
    prog = ['D3 F3 A3 D4', 'Bb2 D3 F3 Bb3', 'F2 A2 C3 F3', 'C3 E3 G3 C4',
            'D3 F3 A3 C4', 'G2 Bb2 D3 G3', 'Bb2 D3 F3 A3', 'A2 C#3 E3 A3']
    bars = 32
    tr = Track(bars * 4 * b)
    mel_a = ['A4:1.5', 'G4:.5', 'F4:1', 'E4:1', 'D4:2', 'F4:1', 'A4:1', 'Bb4:1.5', 'A4:.5', 'G4:1', 'F4:1', 'E4:3', 'R:1',
             'F4:1.5', 'E4:.5', 'D4:1', 'C4:1', 'D4:2', 'E4:1', 'F4:1', 'G4:1.5', 'F4:.5', 'E4:1', 'D4:1', 'C#4:3', 'R:1']
    mel_b = ['D5:1', 'C5:.5', 'A4:.5', 'C5:1', 'A4:1', 'Bb4:2', 'G4:1', 'A4:1', 'F4:1', 'E4:.5', 'F4:.5', 'G4:1', 'A4:1',
             'A4:3', 'R:1', 'D5:1.5', 'C5:.5', 'Bb4:1', 'A4:1', 'G4:2', 'A4:.5', 'Bb4:.5', 'C5:1', 'A4:2', 'G4:1', 'F4:1',
             'E4:4']
    for bar in range(bars):
        t0 = bar * 4 * b
        ch = chord(prog[bar % 8])
        for k, f in enumerate(ch):
            tr.add(pad(f, 4 * b, 0.55, cutoff=1200, attack=0.9, release=1.5), t0, pan=-0.4 + 0.27 * k)
        tr.add(bass(ch[0] / 2, 1.5 * b, 0.7), t0)
        tr.add(bass(ch[0] / 2, 1.0 * b, 0.55), t0 + 2.5 * b)
        # piano broken chords
        for i, step in enumerate((0, 1, 2, 3, 2, 1, 2, 3)):
            tr.add(keys(ch[step] * 2, 0.5 * b, 0.35 + 0.1 * (i % 4 == 0)), t0 + i * 0.5 * b, pan=0.25)
        if bar >= 16:
            for i in range(8):
                tr.add(shaker(0.7 if i % 2 else 0.45), t0 + i * 0.5 * b, pan=0.5)
            tr.add(kick(0.4), t0)
            tr.add(kick(0.3), t0 + 2 * b)
    # melody: A over bars 4-11 and 20-27, B over bars 12-19 and 28-31
    def lay(notes, start, inst, vel, pan):
        t = start
        for nb in notes:
            n, beats = nb.split(':')
            beats = float(beats)
            if n != 'R':
                tr.add(inst(hz(midi(n)), beats * b * 0.95, vel), t, pan=pan)
            t += beats * b
    lay(mel_a, 4 * 4 * b, keys, 0.75, -0.1)
    lay(mel_b, 12 * 4 * b, keys, 0.78, -0.1)
    lay(mel_a, 20 * 4 * b, lambda f, d, v: plus(keys(f, d, v), bell(f, d, v * 0.35)), 0.75, -0.1)
    lay(mel_b[:14], 28 * 4 * b, keys, 0.7, -0.1)
    return tr.finish(reverb=0.3, room=2.6)


MB_MEL = ['E5:1', 'A4:.5', 'B4:.5', 'C5:1', 'B4:.5', 'A4:.5', 'G4:1', 'E4:1', 'F4:1', 'A4:1', 'C5:1.5', 'B4:.5',
          'A4:1', 'G4:1', 'E4:2', 'R:1', 'E5:1', 'D5:.5', 'C5:.5', 'D5:1', 'C5:.5', 'B4:.5', 'C5:1', 'A4:1',
          'F4:1', 'G4:1', 'A4:1', 'B4:1', 'A4:3', 'R:1']


def hollowmere(restored=False):
    bpm = 72 if not restored else 84
    b = 60.0 / bpm
    if not restored:
        prog = ['A2 C3 E3', 'F2 A2 C3', 'C3 E3 G3', 'G2 B2 D3', 'A2 C3 E3', 'D3 F3 A3', 'E3 G#3 B3', 'A2 C3 E3']
        mel = MB_MEL
    else:
        prog = ['A2 C#3 E3', 'F#2 A2 C#3', 'D3 F#3 A3', 'E3 G#3 B3', 'A2 C#3 E3', 'D3 F#3 A3', 'E3 G#3 B3', 'A2 C#3 E3']
        mel = [n.replace('C5', 'C#5').replace('C4', 'C#4').replace('G4', 'G#4').replace('F4', 'F#4').replace('G5', 'G#5')
               .replace('D5', 'D5') for n in MB_MEL]
    bars = 16 if not restored else 24
    tr = Track(bars * 4 * b)
    for bar in range(bars):
        t0 = bar * 4 * b
        ch = chord(prog[bar % 8])
        if not restored:
            for k, f in enumerate(ch):
                tr.add(pad(f, 4 * b, 0.3, cutoff=700, attack=1.5, release=2.0), t0, pan=-0.3 + 0.3 * k)
            for i, step in enumerate((0, 2, 1, 2)):
                tr.add(bell(ch[step] * 4, b * 0.9, 0.2, ratio=5.0, index=0.8), t0 + i * b, pan=0.35)
        else:
            for k, f in enumerate(ch):
                tr.add(pad(f, 4 * b, 0.55, cutoff=2400, attack=0.4, release=1.2, vib=0.004), t0, pan=-0.5 + 0.5 * k)
                tr.add(pad(f * 2, 4 * b, 0.3, cutoff=3200, attack=0.6, release=1.2, vib=0.005), t0, pan=0.5 - 0.5 * k)
            tr.add(bass(ch[0] / 2, 1.8 * b, 0.75), t0)
            tr.add(bass(ch[2] / 2, 0.9 * b, 0.6), t0 + 2 * b)
            tr.add(bass(ch[0] / 2, 0.9 * b, 0.6), t0 + 3 * b)
            for i, step in enumerate((0, 1, 2, 1, 0, 1, 2, 1)):
                tr.add(keys(ch[step] * 2, 0.5 * b, 0.35), t0 + i * 0.5 * b, pan=-0.2)
            if bar >= 4:
                tr.add(kick(0.55), t0)
                tr.add(kick(0.35), t0 + 2.5 * b)
                tr.add(snare(0.35), t0 + b)
                tr.add(snare(0.38), t0 + 3 * b)
                for i in range(8):
                    tr.add(hat(0.5 if i % 2 else 0.8), t0 + i * 0.5 * b, pan=0.4)
    def lay(notes, start, inst, vel, pan):
        t = start
        for nb in notes:
            n, beats = nb.split(':')
            beats = float(beats)
            if n != 'R':
                tr.add(inst(hz(midi(n)), beats * b * 0.9, vel), t, pan=pan)
            t += beats * b
    if not restored:
        box = lambda f, d, v: bell(f * 2, d, v, ratio=7.0, index=0.6)
        lay(mel, 0, box, 0.55, 0.0)
        lay(mel, 8 * 4 * b, box, 0.5, 0.1)
        return tr.finish(reverb=0.45, room=3.4)
    lay(mel, 4 * 4 * b, keys, 0.8, 0.0)
    lay(mel, 12 * 4 * b, lambda f, d, v: plus(keys(f, d, v), pad(f, d, v * 0.5, cutoff=3000, attack=0.08, release=0.5)), 0.8, 0.0)
    lay(mel, 20 * 4 * b, lambda f, d, v: plus(bell(f * 2, d, v * 0.6, ratio=7.0, index=0.6), keys(f, d, v * 0.5)), 0.75, 0.15)
    return tr.finish(reverb=0.3, room=2.4)


def the_blank():
    secs = 64
    tr = Track(secs)
    t = np.arange(int(secs * SR)) / SR
    drone = (np.sin(2 * math.pi * 41.2 * t) * 0.5 + np.sin(2 * math.pi * 82.4 * t + np.sin(2 * math.pi * 0.05 * t) * 2) * 0.3 +
             np.sin(2 * math.pi * 123.6 * t) * 0.12) * (0.75 + 0.25 * np.sin(2 * math.pi * t / secs))
    tr.add(drone * 0.35, 0, gain=0.9)
    glass = [midi(x) for x in ('E6', 'B5', 'G#6', 'F#6', 'E7', 'B6', 'D#6', 'C#7')]
    for k in range(22):
        at = (k * 2.9 + RNG.uniform(0, 1.2)) % (secs - 1)
        f = hz(glass[k % len(glass)])
        tr.add(bell(f, 3.0, 0.25, ratio=1.41, index=1.1), at, pan=RNG.uniform(-0.8, 0.8))
    for k in range(8):   # swells that breathe in
        at = k * 8.0
        n = int(6 * SR)
        tt = np.arange(n) / SR
        sw = saw_add(hz(midi(('E4', 'B3', 'G#4', 'F#4')[k % 4])), tt, 1500) * (tt / 6.0) ** 3
        tr.add(sw * 0.2, at, pan=0.3 if k % 2 else -0.3)
    return tr.finish(reverb=0.6, room=5.0, width=1.3)


def unwritten_battle():
    bpm = 150
    b = 60.0 / bpm
    bars = 32
    tr = Track(bars * 4 * b)
    prog_a = ['E2', 'C2', 'D2', 'B1']
    prog_b = ['F#2', 'D2', 'E2', 'C#2']
    chords_a = ['E3 G3 B3', 'C3 E3 G3', 'D3 F#3 A3', 'B2 D#3 F#3']
    chords_b = ['F#3 A3 C#4', 'D3 F#3 A3', 'E3 G#3 B3', 'C#3 E#3 G#3']
    lead_a = ['B4:1', 'E5:1', 'G5:1', 'F#5:.5', 'E5:.5', 'D5:1.5', 'E5:.5', 'C5:2', 'B4:.5', 'C5:.5', 'D5:1', 'A4:2',
              'D#5:1', 'F#5:1', 'B5:2']
    lead_b = ['C#5:1', 'F#5:1', 'A5:1', 'G#5:.5', 'F#5:.5', 'E5:1.5', 'F#5:.5', 'D5:2', 'C#5:.5', 'D5:.5', 'E5:1', 'B4:2',
              'E#5:1', 'G#5:1', 'C#6:2']
    for bar in range(bars):
        t0 = bar * 4 * b
        sec_b = bar >= 16
        root = hz(midi((prog_b if sec_b else prog_a)[(bar // 2) % 4]))
        ch = chord((chords_b if sec_b else chords_a)[(bar // 2) % 4])
        for i in range(8):
            tr.add(bass(root, 0.45 * b, 0.9 if i % 2 == 0 else 0.7, cutoff=900), t0 + i * 0.5 * b)
        for k, f in enumerate(ch):
            tr.add(pad(f, 4 * b, 0.5, cutoff=2000, attack=0.25, release=0.6, vib=0.006), t0, pan=-0.5 + 0.5 * k)
        arp = [ch[0] * 2, ch[1] * 2, ch[2] * 2, ch[1] * 2]
        for i in range(16):
            tr.add(pluck(arp[i % 4], 0.22 * b, 0.55 if i % 4 else 0.75, bright=0.7), t0 + i * 0.25 * b, pan=0.45)
        if bar % 16 != 0:
            for beat in range(4):
                tr.add(kick(0.95), t0 + beat * b)
            tr.add(snare(0.9), t0 + b)
            tr.add(snare(0.95), t0 + 3 * b)
            for i in range(16):
                tr.add(hat(0.55 if i % 2 else 0.85), t0 + i * 0.25 * b, pan=-0.35)
            if bar % 4 == 3:
                for i in range(4):
                    tr.add(snare(0.5 + 0.12 * i), t0 + 3 * b + i * 0.25 * b)
        else:
            tr.add(hat(0.9, open_=True), t0)
            tr.add(kick(1.0), t0)
    def lay(notes, start, vel, pan):
        t = start
        for nb in notes:
            n, beats = nb.split(':')
            beats = float(beats)
            if n != 'R':
                f = hz(midi(n))
                tr.add(plus(keys(f, beats * b * 0.95, vel), pad(f, beats * b * 0.9, vel * 0.9, cutoff=3500, attack=0.02, release=0.2, vib=0.01)),
                       t, pan=pan)
            t += beats * b
    for start in (4, 8):
        lay(lead_a, start * 4 * b, 0.85, 0.0)
    for start in (20, 24):
        lay(lead_b, start * 4 * b, 0.88, 0.0)
    return tr.finish(reverb=0.2, room=1.8)


# ------------------------------------------------------------------ place loops

def noise_band(n, lo, hi, seed):
    r = np.random.default_rng(seed)
    spec = np.fft.rfft(r.normal(0, 1, n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(spec, n)


def loop_wind():
    secs = 24
    n = secs * SR
    t = np.arange(n) / SR
    gust = 0.55 + 0.45 * np.sin(2 * math.pi * t / 8.0) * np.sin(2 * math.pi * t / 12.0)
    L = noise_band(n, 180, 1400, 1) * gust
    R = noise_band(n, 200, 1600, 2) * (0.55 + 0.45 * np.sin(2 * math.pi * t / 6.0 + 1))
    whistle = np.sin(2 * math.pi * (620 + 40 * np.sin(2 * math.pi * t / 6)) * t) * 0.03 * gust
    st = np.stack([L + whistle, R + whistle], 1)
    return st / np.max(np.abs(st)) * 0.7


def loop_hum():
    secs = 24
    n = secs * SR
    t = np.arange(n) / SR
    hum = np.sin(2 * math.pi * 55 * t) * 0.5 + np.sin(2 * math.pi * 110 * t) * 0.25 + np.sin(2 * math.pi * 165.5 * t) * 0.08
    shimmer = sum(np.sin(2 * math.pi * f * t) * 0.03 * (0.5 + 0.5 * np.sin(2 * math.pi * t / p)) for f, p in
                  ((1320, 6), (1760, 8), (2217, 12), (2640, 4)))
    air = noise_band(n, 2000, 6000, 3) * 0.04
    st = np.stack([hum + shimmer + air, hum + shimmer * 0.8 - air], 1)
    return st / np.max(np.abs(st)) * 0.6


def loop_birds():
    secs = 24
    tr = Track(secs)
    n = secs * SR
    t = np.arange(n) / SR
    breeze = noise_band(n, 150, 900, 4) * (0.6 + 0.4 * np.sin(2 * math.pi * t / 8))
    tr.add(breeze / np.max(np.abs(breeze)) * 0.2, 0)
    for k in range(34):
        at = RNG.uniform(0, secs - 1)
        f0 = RNG.uniform(2600, 4200)
        m = int(RNG.uniform(0.05, 0.14) * SR)
        tt = np.arange(m) / SR
        sweep = f0 * (1 + 0.35 * np.sin(2 * math.pi * tt / tt[-1] * RNG.choice([1, 2, 3])))
        chirp = np.sin(2 * math.pi * np.cumsum(sweep) / SR) * np.sin(math.pi * tt / tt[-1])
        for rep in range(RNG.integers(1, 4)):
            tr.add(chirp * 0.25, at + rep * 0.16, pan=RNG.uniform(-0.8, 0.8))
    return tr.finish(reverb=0.2, room=1.5)


# ------------------------------------------------------------------ sound effects

def sfx_tear():
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    pos = 0.0
    while pos < 0.75:
        g = int(RNG.uniform(0.008, 0.03) * SR)
        i = int(pos * SR)
        grain = noise_band(g, 900 + pos * 3000, 5000 + pos * 4000, int(pos * 1000)) * np.hanning(g)
        out[i:i + g] += grain * (0.6 + pos)
        pos += RNG.uniform(0.01, 0.035)
    boom = np.sin(2 * math.pi * (80 - 30 * t) * t) * np.exp(-t * 5) * 0.5
    out = out / np.max(np.abs(out)) * 0.8 + boom
    return out / np.max(np.abs(out)) * 0.9


def sfx_rewrite():
    n = int(1.3 * SR)
    out = np.zeros(n)
    for k in range(9):   # a pen scratching a line through
        g = int(0.05 * SR)
        i = int(k * 0.045 * SR)
        out[i:i + g] += noise_band(g, 2500, 7000, 20 + k) * np.hanning(g) * 0.5
    for k, m in enumerate(('E5', 'G#5', 'B5', 'E6')):
        s = bell(hz(midi(m)), 0.5, 0.6, ratio=2.0, index=1.0)
        i = int((0.35 + k * 0.08) * SR)
        mm = min(len(s), n - i)
        out[i:i + mm] += s[:mm]
    return out / np.max(np.abs(out)) * 0.85


def sfx_fade():
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    spec = np.fft.rfft(RNG.normal(0, 1, n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= np.exp(-f / 2500)
    whoosh = np.fft.irfft(spec, n) * np.sin(math.pi * t / t[-1])
    drop = np.sin(2 * math.pi * np.cumsum(420 * np.exp(-t * 2.2)) / SR) * np.exp(-t * 2) * 0.35
    out = whoosh / np.max(np.abs(whoosh)) * 0.6 + drop
    return out / np.max(np.abs(out)) * 0.85


def main():
    music = os.path.join(ROOT, 'assets', 'music')
    write_ogg(fading_road(), os.path.join(music, 'fading_road.ogg'))
    write_ogg(hollowmere(False), os.path.join(music, 'hollowmere.ogg'))
    write_ogg(hollowmere(True), os.path.join(music, 'hollowmere_restored.ogg'))
    write_ogg(the_blank(), os.path.join(music, 'the_blank.ogg'))
    write_ogg(unwritten_battle(), os.path.join(music, 'unwritten_battle.ogg'))
    places = os.path.join(ROOT, 'assets', 'ambience', 'places')
    write_ogg(loop_wind(), os.path.join(places, 'fading_road_wind.ogg'), 4, target=-29)
    write_ogg(loop_hum(), os.path.join(places, 'blank_hum.ogg'), 4, target=-30)
    write_ogg(loop_birds(), os.path.join(places, 'hollowmere_restored.ogg'), 4, target=-30)
    sfx = os.path.join(ROOT, 'assets', 'sfx', 'chapter7')
    os.makedirs(sfx, exist_ok=True)
    for name, fn in (('tear', sfx_tear), ('rewrite', sfx_rewrite), ('fade', sfx_fade)):
        write_wav(fn(), os.path.join(sfx, name + '.wav'))
        print('wrote assets/sfx/chapter7/%s.wav' % name)


if __name__ == '__main__':
    main()
