"""Brings the ElevenLabs sound effects for the SPECIAL MOVES into the game, over the code-made ones from
tools/make_special_sfx.py with the same names. Run make_special_sfx.py first, then this one.

Usage: python tools/import_special_sfx.py RAW_DIR
RAW_DIR holds the MP3s downloaded from the owner's ElevenLabs flow "HUMANMON special move sounds"
(kept outside the repo). Each is cut to where the sound starts, shortened, faded and levelled.
"""
import subprocess
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx" / "special"
# game name: (raw file, seconds to keep, fade-out seconds, gain dB)
PICKS = {
    "sp_boom": ("boom2.mp3", 4.6, 1.6, 0),
    "sp_hit1": ("punch3.mp3", 0.7, 0.15, 0),
    "sp_hit2": ("punch4.mp3", 0.7, 0.15, 0),
    "sp_slice": ("slice1.mp3", 1.0, 0.3, -2),
    "sp_shatter": ("glass1.mp3", 2.8, 0.8, 0),
    "sp_ice": ("ice1.mp3", 1.2, 0.3, 4),
}


def main():
    raw = Path(sys.argv[1])
    for name, (src, keep, fade, gain) in PICKS.items():
        f = raw / src
        if not f.exists():
            print("missing", f)
            continue
        af = (f"silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.01,"
              f"atrim=0:{keep},afade=t=out:st={max(0.0, keep - fade)}:d={fade},volume={gain}dB,"
              f"loudnorm=I=-11:TP=-1.0:LRA=11")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(f), "-af", af, "-ac", "1", "-ar", "44100",
                        "-sample_fmt", "s16", str(OUT / f"{name}.wav")], check=True)
        print("wrote", name, "from", src)


if __name__ == "__main__":
    main()
