"""REWIND's sound (assets/sfx/time_rewind.wav) from the owner's ElevenLabs sound-effects take.

Usage: python tools/import_rewind_sfx.py RAW.mp3
Trims leading silence, fades the tail, levels to about -16 LUFS and writes 44.1 kHz 16-bit mono-compatible stereo WAV.
Needs ffmpeg on PATH.
"""
import subprocess
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx" / "time_rewind.wav"


def main() -> None:
    raw = sys.argv[1]
    af = ("silenceremove=start_periods=1:start_threshold=-50dB,"
          "afade=t=out:st=2.55:d=0.45,loudnorm=I=-16:TP=-1.5:LRA=11")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", raw, "-af", af, "-ar", "44100", "-ac", "2",
                    "-c:a", "pcm_s16le", str(OUT)], check=True)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
