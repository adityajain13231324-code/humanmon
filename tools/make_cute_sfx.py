"""Cuts the cute sound effects (ElevenLabs Sound Effects v3, owner's Starter plan, Dec 21 2026) into the game.

Reads the chosen takes (MP3, decoded with ffmpeg) from a folder given on the command line, trims the silence
before each sound, keeps only its useful length, fades the end and writes assets/sfx/cute/<name>.wav
(44.1 kHz mono 16-bit, peak -1 dB). tools/level_sfx.py then sets each one's loudness to match the
Classic sound it replaces.

Run from the project folder:  python tools/make_cute_sfx.py <folder with the takes>
"""
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sfx", "cute")
SR = 44100
# name: (take file, longest length kept in seconds)
PICKS = {
    "menu_move": ("menu_move_4", 0.09), "menu_select": ("menu_select_3", 0.3), "menu_back": ("menu_back_1", 0.25),
    "menu_open": ("menu_open_4", 0.25), "menu_close": ("menu_close_1", 0.2), "error": ("error_1", 0.35),
    "text_blip": ("text_blip_2", 0.06), "item_get": ("item_get_1", 0.7), "coin": ("coin_4", 0.45),
    "save": ("save_2", 1.0), "heal": ("heal_2", 1.15), "level_up": ("level_up_1", 0.85),
    "catch_sting": ("catch_sting_3", 0.75), "alert": ("alert_1", 0.3), "toggle_on": ("toggle_on_1", 0.12),
    "toggle_off": ("toggle_off_4", 0.12), "bag_open": ("bag_open_2", 0.45),
}

# Fine-tuning after shaping. A negative number lowers a sound that would otherwise hit level_sfx.py's largest cut
# (the text blip plays on every letter); "soft" gently rounds off the loudest peaks of a sound whose sharp start
# would stop level_sfx.py from bringing it up to its target.
GAIN_DB = {"text_blip": -7.0, "error": -2.0}
SOFT = {"save": 2.5, "item_get": 1.8, "catch_sting": 1.8}


def decode(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(float) / 32768


def shape(a, longest):
    win = int(SR * 0.005)
    env = np.array([np.abs(a[i:i + win]).max() for i in range(0, len(a) - win, win)])
    db = 20 * np.log10(env + 1e-9)
    loud = np.where(db > db.max() - 35)[0]
    start = max(0, loud[0] * win - win)
    end = min(len(a), (loud[-1] + 2) * win, start + int(SR * longest))
    a = a[start:end].copy()
    fin = min(len(a), int(SR * 0.003))
    a[:fin] *= np.linspace(0, 1, fin)
    fout = max(int(SR * 0.008), int(len(a) * 0.2))
    a[-fout:] *= np.linspace(1, 0, fout) ** 2
    return a / (np.abs(a).max() + 1e-9) * 10 ** (-1 / 20)


def main():
    src = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for name, (take, longest) in PICKS.items():
        a = shape(decode(os.path.join(src, take + ".mp3")), longest)
        if name in SOFT:
            a = np.tanh(SOFT[name] * a) / np.tanh(SOFT[name]) * 10 ** (-1 / 20)
        a = a * 10 ** (GAIN_DB.get(name, 0.0) / 20)
        with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((a * 32767).astype(np.int16).tobytes())
        print("%-12s %-14s %.3f s" % (name, take, len(a) / SR))


if __name__ == "__main__":
    main()
