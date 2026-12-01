"""Makes HUMANMON's original chiptune music loops (no outside files, written for this project).

    python tools/make_music.py      -> assets/music/title.wav, town.wav, battle.wav  (22050 Hz mono, loop seamlessly)

Each song is written below as bars of notes: "E5:.5" = the note E in octave 5 for half a beat, "R:1" = a 1-beat rest.
Voices: lead (square), arpeggio (thin square), bass (triangle), drums (noise). Change the notes and run it again.
"""
import math
import os
import struct
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "music")
NOTE_INDEX = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
CHORDS = {  # chord name -> semitones above the root, root note name
    "C": ("C", [0, 4, 7]), "Am": ("A", [0, 3, 7]), "F": ("F", [0, 4, 7]), "G": ("G", [0, 4, 7]),
    "Em": ("E", [0, 3, 7]), "D": ("D", [0, 4, 7]), "Bm": ("B", [0, 3, 7]), "A": ("A", [0, 4, 7]),
    "E": ("E", [0, 4, 7]), "Dm": ("D", [0, 3, 7]),
}


def midi(name):
    """'C#5' -> MIDI number."""
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in "#b":
        acc += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + NOTE_INDEX[letter] + acc


def freq(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, attack=0.004, release=0.03, sustain=0.75, decay=0.08):
    t = np.arange(n) / RATE
    e = np.minimum(1.0, t / attack)
    e = e * (sustain + (1 - sustain) * np.exp(-t / decay))
    rel = int(release * RATE)
    if n > rel:
        e[-rel:] *= np.linspace(1, 0, rel)
    return e


def square(f, n, duty=0.5):
    ph = (np.arange(n) * f / RATE) % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def triangle(f, n):
    ph = (np.arange(n) * f / RATE) % 1.0
    return 4 * np.abs(ph - 0.5) - 1


def place(buf, start, sig):
    end = min(len(buf), start + len(sig))
    if start < end:
        buf[start:end] += sig[: end - start]


class Song:
    def __init__(self, bpm, bars):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.bars = bars
        self.n = int(round(bars * 4 * self.beat * RATE))
        self.buf = np.zeros(self.n)

    def at(self, beats):
        return int(round(beats * self.beat * RATE))

    def melody(self, bars, vol=0.16, duty=0.25, legato=0.9, vibrato=True):
        pos = 0.0
        for bar in bars:
            for tok in bar.split():
                name, dur = tok.split(":")
                dur = float(dur)
                if name != "R":
                    n = self.at(dur * legato)
                    f = freq(midi(name))
                    if vibrato and dur >= 1:
                        t = np.arange(n) / RATE
                        ph = np.cumsum(f * (1 + 0.006 * np.sin(2 * math.pi * 5.5 * t) * np.minimum(1, t / 0.25))) / RATE
                        sig = np.where(ph % 1.0 < duty, 1.0, -1.0)
                    else:
                        sig = square(f, n, duty)
                    place(self.buf, self.at(pos), sig * env(n) * vol)
                pos += dur

    def chords(self, names, arp_vol=0.05, bass_vol=0.22, bass_style="pulse", arp_div=4, arp_oct=4):
        for i, cname in enumerate(names):
            root, steps = CHORDS[cname]
            r = midi(root + str(arp_oct))
            tones = [r + s for s in steps] + [r + 12]
            # arpeggio (thin square)
            step = 1.0 / arp_div
            for k in range(int(4 * arp_div)):
                n = self.at(step * 0.9)
                place(self.buf, self.at(i * 4 + k * step), square(freq(tones[k % len(tones)]), n, 0.125) * env(n, release=0.01) * arp_vol)
            # bass (triangle)
            b = midi(root + "2")
            if bass_style == "pulse":       # root / octave eighth notes
                for k in range(8):
                    n = self.at(0.45)
                    note = b + (12 if k % 2 else 0)
                    place(self.buf, self.at(i * 4 + k * 0.5), triangle(freq(note), n) * env(n, release=0.02) * bass_vol)
            elif bass_style == "walk":      # root, fifth, octave, fifth on each beat
                for k, s in enumerate([0, 7, 12, 7]):
                    n = self.at(0.9)
                    place(self.buf, self.at(i * 4 + k), triangle(freq(b + s), n) * env(n) * bass_vol)
            else:                           # long half notes
                for k in range(2):
                    n = self.at(1.9)
                    place(self.buf, self.at(i * 4 + k * 2), triangle(freq(b + (7 if k else 0)), n) * env(n, sustain=0.9) * bass_vol)

    def drums(self, pattern, vol=0.5, bars=None, fill_last=True):
        """pattern: 16 characters per bar (16th notes): k = kick, s = snare, h = hat, . = nothing."""
        rng = np.random.default_rng(7)
        bars = bars or self.bars
        for bar in range(bars):
            pat = pattern
            if fill_last and bar % 8 == 7:
                pat = pattern[:8] + "s.s.ssss"
            for k, ch in enumerate(pat):
                start = self.at(bar * 4 + k * 0.25)
                if ch == "k":
                    n = int(0.14 * RATE)
                    t = np.arange(n) / RATE
                    f = 45 + 110 * np.exp(-t * 30)
                    sig = np.sin(2 * math.pi * np.cumsum(f) / RATE) * np.exp(-t * 18)
                    place(self.buf, start, sig * vol * 0.9)
                elif ch == "s":
                    n = int(0.12 * RATE)
                    t = np.arange(n) / RATE
                    sig = rng.uniform(-1, 1, n) * np.exp(-t * 22) * 0.6 + np.sin(2 * math.pi * 190 * t) * np.exp(-t * 30) * 0.4
                    place(self.buf, start, sig * vol * 0.55)
                elif ch == "h":
                    n = int(0.03 * RATE)
                    noise = rng.uniform(-1, 1, n)
                    noise = noise - np.concatenate([[0], noise[:-1]])      # brighter (simple high-pass)
                    place(self.buf, start, noise * np.exp(-np.arange(n) / RATE * 120) * vol * 0.12)

    def save(self, name):
        os.makedirs(OUT, exist_ok=True)
        x = self.buf / max(1e-9, np.max(np.abs(self.buf))) * 0.8
        path = os.path.join(OUT, name + ".wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((x * 32000).astype("<i2").tobytes())
        print("wrote", os.path.normpath(path), "%.1fs" % (self.n / RATE))


def town():
    """Hopewell Town: bright and easygoing (C major, 116 BPM, 16 bars)."""
    s = Song(116, 16)
    s.melody([
        "E5:.5 G5:.5 C6:1 B5:.5 G5:.5 E5:1", "A5:1 G5:.5 E5:.5 C5:1 D5:1",
        "F5:.5 A5:.5 C6:1 A5:.5 F5:.5 A5:1", "G5:1.5 F5:.5 E5:.5 D5:.5 B4:1",
        "E5:.5 G5:.5 C6:1 D6:.5 C6:.5 G5:1", "B5:1 G5:.5 E5:.5 G5:1 B5:1",
        "A5:.5 C6:.5 A5:.5 F5:.5 G5:1 A5:1", "G5:3 R:1",
        "C6:1 B5:.5 A5:.5 E5:1 A5:1", "A5:.5 G5:.5 F5:1 C5:1 F5:1",
        "G5:.5 E5:.5 C5:1 E5:.5 G5:.5 C6:1", "B5:1.5 A5:.5 G5:1 D5:1",
        "F5:.5 A5:.5 C6:1 F6:1 E6:1", "D6:.5 C6:.5 B5:1 G5:1 B5:1",
        "C6:1 G5:1 E5:.5 G5:.5 C6:1", "D6:1 B5:1 G5:2",
    ])
    s.chords(["C", "Am", "F", "G", "C", "Em", "F", "G", "Am", "F", "C", "G", "F", "G", "C", "G"], bass_style="walk")
    s.drums("k...h.h.s...h.h.", vol=0.35)
    return s


def title():
    """Title screen: a heroic fanfare (D major, 96 BPM, 8 bars)."""
    s = Song(96, 8)
    s.melody([
        "A4:.5 D5:.5 F#5:1 A5:2", "B5:1 A5:.5 G5:.5 F#5:1 G5:1",
        "E5:1.5 F#5:.5 G5:1 E5:1", "F#5:1 D5:1 A4:2",
        "B4:.5 D5:.5 F#5:1 B5:2", "D6:1 C#6:.5 B5:.5 A5:1 G5:1",
        "A5:1 B5:.5 C#6:.5 D6:1 E6:1", "C#6:2 A5:1 R:1",
    ], vol=0.17, duty=0.5)
    s.melody([  # a soft harmony a third below
        "F#4:.5 A4:.5 D5:1 F#5:2", "G5:1 F#5:.5 E5:.5 D5:1 D5:1",
        "C#5:1.5 D5:.5 E5:1 C#5:1", "D5:1 A4:1 F#4:2",
        "F#4:.5 B4:.5 D5:1 F#5:2", "B5:1 A5:.5 G5:.5 F#5:1 D5:1",
        "E5:1 G5:.5 A5:.5 B5:1 C#6:1", "A5:2 E5:1 R:1",
    ], vol=0.06, duty=0.125, vibrato=False)
    s.chords(["D", "G", "A", "D", "Bm", "G", "A", "A"], bass_style="long", arp_div=2, arp_vol=0.04)
    s.drums("k.......s.......", vol=0.4)
    return s


def battle():
    """Battle: fast and tense (A minor, 152 BPM, 16 bars)."""
    s = Song(152, 16)
    s.melody([
        "A5:.5 A5:.5 E5:.5 A5:.5 C6:.5 B5:.5 A5:.5 E5:.5", "G5:.5 A5:.5 B5:.5 C6:.5 B5:1 A5:1",
        "F5:.5 A5:.5 C6:.5 A5:.5 F6:1 E6:1", "D6:.5 B5:.5 G5:.5 B5:.5 D6:2",
        "A5:.5 A5:.5 E5:.5 A5:.5 C6:.5 B5:.5 A5:.5 E5:.5", "G5:.5 A5:.5 B5:.5 C6:.5 D6:1 E6:1",
        "F6:.5 E6:.5 D6:.5 C6:.5 A5:1 C6:1", "B5:1 G#5:1 E5:1 B4:1",
        "D6:1 A5:.5 F5:.5 D5:1 F5:1", "E5:.5 A5:.5 C6:.5 E6:.5 C6:1 A5:1",
        "F5:.5 A5:.5 C6:1 B5:.5 A5:.5 G5:1", "G5:.5 B5:.5 D6:1 G6:2",
        "F6:1 E6:.5 D6:.5 A5:1 F5:1", "E6:1 C6:.5 A5:.5 E5:1 A5:1",
        "G#5:.5 B5:.5 E6:.5 B5:.5 G#5:.5 B5:.5 E6:.5 G#6:.5", "B6:2 E6:1 B5:1",
    ], vol=0.15, duty=0.25, legato=0.85)
    s.chords(["Am", "Am", "F", "G", "Am", "Am", "F", "E", "Dm", "Am", "F", "G", "Dm", "Am", "E", "E"],
             bass_style="pulse", arp_vol=0.045)
    s.drums("k.h.s.h.k.k.s.hh", vol=0.42)
    return s


if __name__ == "__main__":
    for name, fn in (("title", title), ("town", town), ("battle", battle)):
        fn().save(name)
