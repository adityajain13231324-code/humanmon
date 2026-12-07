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

    def save(self, name, peak=0.8):
        os.makedirs(OUT, exist_ok=True)
        x = self.buf / max(1e-9, np.max(np.abs(self.buf))) * peak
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


def room_theme(bpm, bars, harmony, *, color, decay, bass_style="long", arp_div=1):
    """A mellow keyed voice over the same triangle bass as the town theme."""
    song = Song(bpm, len(bars))
    beat = 0.0
    for bar in bars:
        for token in bar.split():
            name, length = token.split(":")
            length = float(length)
            if name != "R":
                n = song.at(length * 0.98)
                t = np.arange(n) / RATE
                phase = 2 * np.pi * freq(midi(name)) * t
                voice = np.sin(phase) + color * np.sin(2 * phase) + color / 2 * np.sin(3 * phase)
                voice *= np.exp(-t * decay) * env(n, attack=.012, release=.045)
                place(song.buf, song.at(beat), .21 * voice)
            beat += length
    song.chords(harmony, bass_style=bass_style, bass_vol=.065, arp_vol=.012, arp_div=arp_div)
    return song


def town_night():
    return room_theme(64, [
        "R:.5 E5:1.5 G5:1 E5:1", "D5:2 B4:1 R:1",
        "C5:1 E5:1 A4:2", "C5:1.5 A4:.5 G4:2",
        "R:.5 E5:1.5 G5:.5 A5:.5 G5:1", "F5:2 C5:2",
        "A4:1 C5:.5 D5:.5 F5:2", "D5:1 B4:1 G4:2",
    ], ["C","Em","Am","F","C","F","Dm","G"], color=.12, decay=.7)


def home():
    return room_theme(76, [
        "G4:1 C5:.5 E5:.5 D5:1 C5:1", "A4:1.5 C5:.5 E5:2",
        "F4:1 A4:1 C5:1 A4:1", "B4:.5 D5:.5 G4:2 R:1",
        "G4:1 C5:.5 E5:.5 G5:1 E5:1", "D5:1 A4:1 F4:2",
        "G4:.5 B4:.5 D5:1 G5:1 D5:1", "E5:1 C5:2 R:1",
    ], ["C","Am","F","G","C","Dm","G","C"], color=.32, decay=1.9)


def center():
    return room_theme(96, [
        "A4:1 D5:2 E5:1", "F#5:1.5 E5:.5 D5:2",
        "B4:1 D5:1 G5:2", "E5:1 C#5:2 R:1",
        "D5:1 F#5:2 A5:1", "G5:1.5 D5:.5 B4:2",
        "C#5:1 E5:1 A4:2", "F#4:1 A4:.5 D5:2.5",
    ], ["D","Bm","G","A","D","G","A","D"], color=.21, decay=.65)


def lab():
    return room_theme(88, [
        "E5:.5 R:.5 B4:.5 F#5:1 G5:.5 B4:1", "D5:1 A4:.5 D5:.5 F#5:2",
        "G5:.5 D5:.5 R:.5 B4:1 D5:.5 G4:1", "A4:.5 C#5:.5 E5:1 R:1 E5:1",
        "B4:.5 R:.5 F#5:.5 A5:1 F#5:.5 D5:1", "G5:1 D5:.5 B4:.5 A4:2",
        "E5:.5 G5:.5 B5:1 G5:.5 R:.5 E5:1", "F#5:1 D5:1 A4:1 R:1",
    ], ["Em","D","G","A","Bm","G","Em","D"], color=.52, decay=3.4, bass_style="walk", arp_div=2)


def heal_jingle():
    song = Song(100, 1)
    for beat, name, length in [(0,"D5",.5),(.5,"A4",.5),(1,"E5",.5),(1.5,"F#5",.5),
                               (2,"D5",2),(2,"A5",2),(2,"F#5",2)]:
        n = song.at(length)
        t = np.arange(n) / RATE
        phase = 2 * np.pi * freq(midi(name)) * t
        bell = np.sin(phase) + .25 * np.sin(2 * phase) * np.exp(-5*t)
        place(song.buf, song.at(beat), bell * np.exp(-2*t) * env(n))
    return song


def small_band(bpm, score, *, energy=0, lead=.034, decay=1.65):
    harmony, melody = zip(*score)
    song = room_theme(bpm, melody, harmony, color=.23, decay=decay,
                      bass_style="walk" if energy else "long")
    song.melody(melody, vol=lead, duty=.5, vibrato=False, legato=.9)
    if energy:
        song.drums("k.....h.s...h...", vol=energy, fill_last=False)
        song.buf[:64] *= np.linspace(0, 1, 64)
    return song


def town_rain():
    return small_band(72, [
        ("C","G4:1 E5:1.5 D5:.5 C5:1"), ("Am","E5:1 C5:1 A4:2"),
        ("F","R:.5 A4:.5 C5:1 G5:1.5 F5:.5"), ("G","D5:2 B4:1 R:1"),
        ("C","G4:1 E5:1.5 G5:.5 A5:1"), ("F","G5:1 F5:1 C5:2"),
        ("Dm","D5:1 A4:.5 C5:.5 F5:2"), ("G","D5:1 B4:1 G4:2"),
    ], lead=.019, decay=1.25)


def route1():
    trail = [
        ("D","A4:.5 D5:1 F#5:.5 E5:1 A4:1"), ("G","B4:1 D5:1 G5:1 R:1"),
        ("Bm","F#5:1.5 D5:.5 B4:1 D5:1"), ("A","C#5:1 E5:.5 F#5:.5 E5:2"),
    ]
    ridge = [
        ("G","G5:1 B5:1 A5:1 G5:1"), ("D","F#5:2 A4:.5 D5:.5 F#5:1"),
        ("Em","G5:.5 E5:1 B4:.5 D5:1 G5:1"), ("A","E5:1 C#5:1 A4:1 R:1"),
    ]
    return small_band(118, trail+ridge+trail+[
        ("Bm","D5:.5 F#5:.5 B5:2 A5:1"), ("G","G5:1 D5:2 B4:1"),
        ("A","C#5:.5 E5:.5 A5:1 G5:1 E5:1"), ("D","F#5:1 D5:2 R:1"),
    ], energy=.11)


def boss():
    claw = [
        ("Am","A4:.5 R:.5 Eb5:.5 E5:.5 C5:1 A4:1"), ("E","B4:.5 E5:.5 G#4:1 B4:2"),
        ("Dm","D5:.5 A4:.5 F5:1 E5:.5 D5:.5 A4:1"), ("E","G#4:1 B4:1 E5:1 R:1"),
    ]
    surge = [
        ("F","A5:1 C6:.5 A5:.5 F5:1 E5:1"), ("Dm","F5:.5 D5:.5 A4:1 D5:2"),
        ("Am","E5:.5 A5:.5 G5:1 E5:1 C5:1"), ("E","B4:.5 G#4:.5 E5:1 F5:.5 E5:1.5"),
    ]
    return small_band(174,claw+claw+surge+claw+surge+[
        ("Dm","D5:.5 F5:.5 A5:1 D6:2"), ("Am","C6:1 A5:1 E5:2"),
        ("F","F5:.5 C5:.5 A4:1 F5:1 C5:1"), ("E","B4:1 G#4:1 E4:1 R:1"),
    ], energy=.23, lead=.065, decay=2.8)


def chime_notes(song, events):
    for beat, duration, name, gain in events:
        n = min(song.at(duration),song.n-song.at(beat))
        t = np.arange(n)/RATE
        phase = 2*np.pi*freq(midi(name))*t
        voice = np.sin(phase) + .3*np.sin(2*phase)*np.exp(-4*t)
        place(song.buf,song.at(beat),gain*voice*np.exp(-2*t)*env(n))
    return song


def item_jingle():
    return chime_notes(Song(132,1),[(0,.5,"G4",1),(.5,.5,"D5",1),(1,.75,"B4",1),
                                       (1.75,.5,"E5",1),(2.25,1.75,"G5",1),(2.25,1.75,"C5",.53)])


def partner_jingle():
    return small_band(132,[("G","D5:.5 G5:1 B5:.5 A5:1 D5:1"),
                           ("D","F#5:.5 A5:.5 D6:3")],lead=.05)


def level_jingle():
    return chime_notes(Song(120,1),[(0,.5,"B4",1),(.5,.5,"D5",1),(1,.5,"F#5",1),
                                       (1.5,.5,"A5",1),(2,2,"B5",1),(2,2,"D5",.5)])


def move_jingle():
    """A Humanmon learned a move: a quick climb in C, then a bright held chord (shorter than level_jingle)."""
    return chime_notes(Song(150,1),[(0,.25,"G4",.9),(.25,.25,"C5",.9),(.5,.25,"E5",.9),(.75,.5,"G5",1),
                                       (1.25,.25,"E5",.8),(1.5,2.5,"C6",1),(1.5,2.5,"G5",.55),(1.5,2.5,"E5",.4)])


def save_jingle():
    return chime_notes(Song(180,1),[(0,1,"E5",.85),(1,1,"D5",.65),(2,2,"C5",1),(2,2,"G4",.45)])


def cutscene_night():
    song = small_band(64,[
        ("Am","R:2 E5:.5 B4:.5 C5:1"), ("F","A4:2 C5:1 R:1"),
        ("C","G4:1 R:1 E5:1 G5:1"), ("Em","B5:1.5 G5:.5 E5:2"),
        ("F","C5:1 F5:.5 G5:.5 A5:2"), ("Dm","F5:1 D5:2 A4:1"),
        ("G","B4:1 D5:1 G5:2"), ("C","E5:1 G5:1 C6:2"),
    ], lead=.01, decay=2.2)
    song.buf *= np.linspace(.26,.95,song.n)
    return chime_notes(song,[(29+i*.24,3-i*.24,n,.10+i*.008)
                            for i,n in enumerate(["G5","B5","D6","E6","G6","C7"])])


def cutscene_morning():
    song = small_band(76,[
        ("G","R:1 B5:.25 D6:.25 R:1 G5:.5 R:1"), ("D","R:.5 A5:.25 F#5:.25 D5:1 R:2"),
        ("G","B4:1 G4:1 D5:2"), ("Em","E5:1 B4:1 G4:2"),
        ("C","G4:.5 C5:.5 E5:1 G5:2"), ("D","A4:.5 D5:.5 F#5:1 A5:2"),
        ("G","B5:1 A5:.5 G5:.5 D5:2"), ("G","D5:1 B5:1 G5:2"),
    ], lead=.046)
    song.buf *= np.linspace(.17,1,song.n)
    return chime_notes(song,[(26,2,"D4",.14),(28,4,"G4",.2),(30,2,"D6",.18),(30,2,"G6",.08)])


if __name__ == "__main__":
    import argparse
    songs = {"title": title, "town": town, "battle": battle, "town_night": town_night,
             "home": home, "center": center, "lab": lab, "heal_jingle": heal_jingle,
             "item_jingle": item_jingle,
             "partner_jingle": partner_jingle,
             "level_jingle": level_jingle,
             "move_jingle": move_jingle,
             "save_jingle": save_jingle,
             "town_rain": town_rain,
             "route1": route1,
             "boss": boss,
             "cutscene_night": cutscene_night,
             "cutscene_morning": cutscene_morning}
    parser = argparse.ArgumentParser(description="Render all songs or the named selection.")
    parser.add_argument("names", nargs="*")
    selection = parser.parse_args().names or list(songs)
    for name in selection:
        if name not in songs:
            parser.error("Unknown song: " + name)
    for name in selection:
        songs[name]().save(name, peak={"town_night": .34, "home": .43, "center": .44,
                                      "lab": .45, "heal_jingle": .52}.get(name, .8))
