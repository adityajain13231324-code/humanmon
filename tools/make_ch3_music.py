"""Makes HUMANMON's Chapter 3 placeholder songs (original, written for this project, no outside files).

    python tools/make_ch3_music.py   -> assets/music/north_rail.ogg, clockspire.ogg, stopped_tower.ogg,
                                        clock_warden_battle.ogg (44.1 kHz stereo Vorbis, every one loops seamlessly)

The owner's Google Flow songs have replaced these (tools/make_ch3_flow_music.py), so this script now only
runs with --force, to keep it from overwriting them. They stood in until the owner made the real songs. Drop a file with the
same name into assets/music/ and it replaces the placeholder (the game prefers .ogg, then .mp3, then .wav).

Each song is bars of chords plus a melody written as "note:beats" ("E5:.5" is E in octave 5 for half a beat,
"R:1" is a one-beat rest). Notes that ring past the end of the loop wrap round to the start, so the loop has no seam.
Needs numpy and ffmpeg.
"""
import os
import subprocess

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'music')
NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(name):
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in '#b':
        acc += 1 if rest[0] == '#' else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + NOTE[letter] + acc


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


class Song:
    def __init__(self, bpm, beats):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.n = int(round(beats * self.beat * SR))
        self.buf = np.zeros((self.n, 2), np.float32)

    def at(self, beat):
        return int(round(beat * self.beat * SR))

    def add(self, beat, sig, pan=0.0, gain=1.0):
        """Mixes a mono signal in at `beat`; anything past the end wraps to the start (seamless loop)."""
        s = self.at(beat) % self.n
        sig = sig * gain
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        i = 0
        while i < len(sig):
            take = min(len(sig) - i, self.n - s)
            self.buf[s:s + take, 0] += sig[i:i + take] * l
            self.buf[s:s + take, 1] += sig[i:i + take] * r
            i += take
            s = 0


# ------------------------------------------------------------------ instruments

def t_of(sec):
    return np.arange(int(sec * SR)) / SR


def adsr(n, a=0.005, d=0.1, s=0.6, r=0.08, hold=None):
    t = np.arange(n) / SR
    hold = hold if hold is not None else n / SR - r
    e = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = np.clip((t - hold) / r, 0, 1)
    return (e * (1 - rel)).astype(np.float32)


def pluck(f, sec, bright=0.6):
    t = t_of(sec + 0.4)
    w = sum((bright ** k) * np.sin(2 * np.pi * f * (k + 1) * t) / (k + 1) for k in range(6))
    return (w * np.exp(-t * (3.0 + f / 600))).astype(np.float32)


def bell(f, sec):
    t = t_of(sec + 1.2)
    w = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 3)
         + 0.25 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 6))
    return (w * np.exp(-t * 1.6) * 0.6).astype(np.float32)


def musicbox(f, sec):
    t = t_of(sec + 0.8)
    w = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t * 8)
    return (w * np.exp(-t * 2.4) * 0.5).astype(np.float32)


def square(f, sec, duty=0.5, vib=0.0):
    t = t_of(sec)
    ph = f * t + (vib * np.sin(2 * np.pi * 5.5 * t) * np.clip(t - 0.15, 0, None) if vib else 0)
    w = np.where((ph % 1.0) < duty, 1.0, -1.0)
    return (w * adsr(len(t), d=0.15, s=0.55, r=0.04) * 0.22).astype(np.float32)


def bass(f, sec, kind='tri'):
    t = t_of(sec)
    if kind == 'tri':
        w = 2 * np.abs(2 * ((f * t) % 1) - 1) - 1
    else:
        w = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t)
    return (w * adsr(len(t), a=0.004, d=0.2, s=0.7, r=0.03) * 0.42).astype(np.float32)


def pad(freqs, sec):
    t = t_of(sec + 0.6)
    w = np.zeros_like(t)
    for f in freqs:
        for det in (-0.004, 0.0, 0.004):
            w += np.sin(2 * np.pi * f * (1 + det) * t + det * 300)
    w /= max(1, len(freqs) * 3)
    e = np.minimum(1, t / 0.4) * np.clip((sec + 0.6 - t) / 0.6, 0, 1)
    return (w * e * 0.35).astype(np.float32)


_rng = np.random.default_rng(317)
NOISE = _rng.uniform(-1, 1, SR).astype(np.float32)


def hat(open_=False):
    n = int((0.18 if open_ else 0.04) * SR)
    x = np.diff(NOISE[:n + 1]) * 0.5
    return (x * np.exp(-np.arange(n) / SR * (14 if open_ else 70)) * 0.35).astype(np.float32)


def tick(hi=True):
    t = t_of(0.03)
    f = 3200 if hi else 2100
    return (np.sin(2 * np.pi * f * t) * np.exp(-t * 180) * 0.35).astype(np.float32)


def kick():
    t = t_of(0.25)
    f = 120 * np.exp(-t * 18) + 45
    return (np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 10) * 0.9).astype(np.float32)


def snare():
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    return ((NOISE[:n] * 0.6 + np.sin(2 * np.pi * 190 * t) * 0.5) * np.exp(-t * 22) * 0.45).astype(np.float32)


def chug():
    """A train wheel over a rail joint: a low thump and a burst of brush."""
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    return ((np.sin(2 * np.pi * 70 * t) * 0.6 + NOISE[200:200 + n] * 0.3) * np.exp(-t * 30) * 0.5).astype(np.float32)


CH = {'C': [0, 4, 7], 'Cm': [0, 3, 7], 'D': [2, 6, 9], 'Dm': [2, 5, 9], 'E': [4, 8, 11], 'Em': [4, 7, 11],
      'F': [5, 9, 12], 'G': [7, 11, 14], 'G7': [7, 11, 14, 17], 'Am': [9, 12, 16], 'A': [9, 13, 16],
      'Bb': [10, 14, 17], 'Bm': [11, 14, 18], 'Bdim': [11, 14, 17], 'E7': [4, 8, 11, 14], 'A7': [9, 13, 16, 19],
      'Fm': [5, 8, 12], 'Gm': [7, 10, 14], 'C7': [0, 4, 7, 10], 'D7': [2, 6, 9, 12], 'B7': [11, 15, 18, 21]}


def chord_notes(name, octave):
    base = 12 * (octave + 1)
    return [base + k for k in CH[name]]


def melody(song, start, text, inst, pan=0.0, gain=1.0, octave_shift=0):
    beat = start
    for tok in text.split():
        n, d = tok.split(':')
        d = float(d)
        if n != 'R':
            song.add(beat, inst(hz(midi(n) + 12 * octave_shift), d * song.beat), pan, gain)
        beat += d
    return beat


def finish(song, name, reverb=0.25):
    y = song.buf
    # a little room: a few feedback echoes, wrapped round so the loop stays seamless
    out = y.copy()
    for k, (ms, g) in enumerate(((53, .5), (97, .35), (151, .25), (233, .15))):
        sh = int(ms * SR / 1000)
        out[:, k % 2] += np.roll(y[:, k % 2], sh) * g * reverb
        out[:, 1 - k % 2] += np.roll(y[:, 1 - k % 2], sh + 37) * g * reverb * 0.8
    out /= max(1e-6, np.abs(out).max()) / 0.85
    path = os.path.join(OUT, name + '.ogg')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', '6', path], input=out.astype(np.float32).tobytes(), check=True)
    print('%-22s %5.1f s' % (name, song.n / SR))


# ------------------------------------------------------------------ songs

def north_rail():
    """Brisk and hopeful, 108 BPM in D: a picked banjo-ish lead over a train rhythm."""
    prog = ['D', 'D', 'G', 'D', 'Bm', 'G', 'A', 'A', 'D', 'D', 'G', 'D', 'G', 'A', 'D', 'D']
    s = Song(108, 4 * len(prog) * 2)
    for rep in range(2):
        for i, c in enumerate(prog):
            b = (rep * len(prog) + i) * 4
            notes = chord_notes(c, 3)
            s.add(b, bass(hz(notes[0] - 12), s.beat * 1.8), -0.1)
            s.add(b + 2, bass(hz(notes[2] - 24), s.beat * 1.8), -0.1)
            for k in range(8):   # strummed eighths, alternating up and down
                f = hz(notes[k % len(notes)] + 12)
                s.add(b + k * 0.5, pluck(f, 0.3, 0.4), 0.35, 0.28)
            for k in range(8):
                s.add(b + k * 0.5, chug(), 0.0, 0.9 if k % 2 == 0 else 0.5)
                s.add(b + k * 0.5 + 0.25, hat(), 0.2, 0.5)
            s.add(b, kick(), 0, 0.6)
            s.add(b + 2, kick(), 0, 0.5)
    tune_a = ('F#5:1 A5:.5 F#5:.5 E5:1 D5:1 | E5:.5 F#5:.5 G5:1 F#5:1 E5:1 | D5:1 B4:.5 D5:.5 G5:1 F#5:1 '
              '| E5:2 R:1 A4:1 | F#5:1 A5:.5 B5:.5 A5:1 F#5:1 | G5:1 B5:1 A5:.5 G5:.5 F#5:1 | E5:1 F#5:.5 G5:.5 '
              'A5:1 C#5:1 | E5:3 R:1')
    tune_b = ('D6:1 C#6:.5 B5:.5 A5:2 | B5:.5 A5:.5 G5:1 F#5:2 | G5:1 F#5:.5 E5:.5 D5:1 B4:1 | D5:1 E5:1 F#5:2 '
              '| B5:1 A5:.5 G5:.5 F#5:1 D5:1 | E5:1 G5:1 B5:2 | A5:1 G5:.5 F#5:.5 E5:1 C#5:1 | D5:3 R:1')
    b = 0
    for t in (tune_a, tune_b, tune_a, tune_b):
        b = melody(s, b, t.replace('| ', ''), lambda f, d: pluck(f, d, 0.75) * 0.9, -0.25, 0.55)
    finish(s, 'north_rail')


def clockspire():
    """A music-box waltz, 3/4 at 96 BPM in C: pretty, a little stuck (the town is frozen at 4:17)."""
    prog = ['C', 'Am', 'F', 'G', 'C', 'Em', 'F', 'G7', 'Am', 'Em', 'F', 'C', 'Dm', 'G', 'C', 'G7']
    bars = len(prog) * 2
    s = Song(96, 3 * bars)
    for rep in range(2):
        for i, c in enumerate(prog):
            b = (rep * len(prog) + i) * 3
            notes = chord_notes(c, 3)
            s.add(b, bass(hz(notes[0] - 12), s.beat * 0.9, 'sine'), -0.15, 0.8)
            for k in (1, 2):
                s.add(b + k, pluck(hz(notes[1] + 12), 0.25, 0.3), 0.2, 0.22)
                s.add(b + k, pluck(hz(notes[2] + 12), 0.25, 0.3), 0.3, 0.18)
            s.add(b, pad([hz(x + 12) for x in notes], 3 * s.beat), 0, 0.5)
            for k in range(3):   # the clock: tick, tock, tick
                s.add(b + k, tick(k % 2 == 0), 0.6 if k % 2 == 0 else -0.6, 0.5)
    tune = ('E6:1 G6:1 E6:1 | C6:2 A5:1 | F6:1 A6:1 G6:1 | F6:2 D6:1 | E6:1 G6:1 C7:1 | B6:2 G6:1 | A6:1 G6:1 F6:1 '
            '| D6:3 | C6:1 E6:1 A6:1 | G6:2 E6:1 | F6:1 E6:1 D6:1 | E6:2 C6:1 | D6:1 F6:1 A6:1 | G6:1 F6:1 D6:1 '
            '| C6:3 | R:2 G5:1')
    b = 0
    for rep in range(2):
        b = melody(s, b, tune.replace('| ', ''), musicbox, 0.1, 0.9)
    # the "stuck" figure: the last bar's G repeats like a skipping record
    for k in range(4):
        s.add(3 * bars - 1 + k * 0.25, musicbox(hz(midi('G6')), 0.2), 0.4, 0.25 * (1 - k * 0.2))
    finish(s, 'clockspire', 0.35)


def stopped_tower():
    """Inside the dead clockwork, 76 BPM in D minor: low pad, a slow tick-tock, bells far off."""
    prog = ['Dm', 'Dm', 'Bb', 'Bb', 'Gm', 'Gm', 'A', 'A7', 'Dm', 'Dm', 'Bb', 'C', 'Gm', 'A', 'Dm', 'A7']
    s = Song(76, 4 * len(prog))
    for i, c in enumerate(prog):
        b = i * 4
        notes = chord_notes(c, 3)
        s.add(b, pad([hz(x) for x in notes] + [hz(notes[0] - 12)], 4 * s.beat), 0, 0.9)
        s.add(b, bass(hz(notes[0] - 12), s.beat * 3.5, 'sine'), 0, 0.55)
        for k in range(4):
            s.add(b + k, tick(k % 2 == 0), 0.5 if k % 2 == 0 else -0.5, 0.45)
        if i % 2 == 0:
            s.add(b + 2.5, bell(hz(notes[2] + 24), 1.5), 0.6, 0.35)
    tune = ('R:4 | A5:2 G5:1 F5:1 | D5:4 | R:4 | D6:2 C6:1 Bb5:1 | A5:4 | R:2 E5:1 F5:1 | G5:2 C#5:2 '
            '| R:4 | F5:2 E5:1 D5:1 | Bb5:3 A5:1 | G5:2 E5:2 | R:2 D5:1 E5:1 | F5:2 E5:1 C#5:1 | D5:4 | R:4')
    melody(s, 0, tune.replace('| ', ''), bell, -0.3, 0.55)
    finish(s, 'stopped_tower', 0.45)


def clock_warden_battle():
    """The boss, 150 BPM in E minor: driving bass, a square lead, the tick doubled and urgent."""
    prog = ['Em', 'Em', 'C', 'D', 'Em', 'Em', 'Am', 'B7', 'C', 'D', 'Em', 'Em', 'Am', 'B7', 'Em', 'B7']
    s = Song(150, 4 * len(prog) * 2)
    for rep in range(2):
        for i, c in enumerate(prog):
            b = (rep * len(prog) + i) * 4
            notes = chord_notes(c, 2)
            for k in range(8):
                f = hz(notes[0] + (12 if k in (3, 6) else 0))
                s.add(b + k * 0.5, bass(f, s.beat * 0.45), -0.1, 0.9)
                s.add(b + k * 0.5, tick(k % 2 == 0), 0.5, 0.4)
                s.add(b + k * 0.5 + 0.25, hat(), -0.3, 0.35)
            for k in (0, 1.5, 2.5):
                s.add(b + k, kick(), 0, 0.8)
            for k in (1, 3):
                s.add(b + k, snare(), 0.1, 0.7)
            for k, x in enumerate(chord_notes(c, 4)[:3]):   # stabs
                s.add(b + 0.0, square(hz(x), s.beat * 0.3, 0.25), 0.3, 0.35)
                s.add(b + 2.5, square(hz(x), s.beat * 0.3, 0.25), 0.3, 0.3)
    tune_a = ('E5:.5 F#5:.5 G5:1 B5:1 A5:.5 G5:.5 | F#5:1 D5:1 E5:2 | E5:.5 F#5:.5 G5:1 B5:1 D6:1 | C6:1 B5:.5 A5:.5 '
              'B5:2 | C6:1 B5:1 A5:1 G5:1 | F#5:1 G5:.5 A5:.5 B5:2 | E6:1 D6:.5 C6:.5 B5:1 A5:1 | B5:1 D#5:1 F#5:2')
    tune_b = ('G5:1 A5:1 B5:1 E6:1 | D6:1 C6:1 B5:2 | A5:1 B5:1 C6:1 F#6:1 | E6:1 D#6:1 B5:2 | C6:.5 B5:.5 A5:1 '
              'E6:1 C6:1 | D6:.5 C6:.5 B5:1 F#6:1 D6:1 | E6:2 B5:1 G5:1 | F#5:2 D#5:2')
    b = 0
    for t in (tune_a, tune_b, tune_a, tune_b):
        b = melody(s, b, t.replace('| ', ''), lambda f, d: square(f, d, 0.5, vib=0.004), 0.15, 0.85)
    finish(s, 'clock_warden_battle', 0.2)


if __name__ == '__main__':
    import sys
    if '--force' not in sys.argv:
        sys.exit('The owner\'s Flow songs are in assets/music now; run with --force to overwrite them with placeholders.')
    os.makedirs(OUT, exist_ok=True)
    north_rail()
    clockspire()
    stopped_tower()
    clock_warden_battle()
