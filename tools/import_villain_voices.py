"""Brings the ElevenLabs voice lines for the two villains into the game: the Creator (hidden boss) and Valgrim
(the storm god on the ropeway).

Usage: python tools/import_villain_voices.py RAW_DIR
RAW_DIR holds one MP3 per line, named by its id (creator_intro_1.mp3, valgrim_ambush.mp3 ...), downloaded from
the owner's ElevenLabs flow "HUMANMON villain voices" (kept outside the repo). Voices were designed in ElevenLabs
on the owner's Starter plan, Dec 21 2026: "HUMANMON The Creator" (cold, low, quiet menace) and "HUMANMON Valgrim
v3" (booming storm god), both picked by the owner. One take per line.

Each line is cut to where the voice starts and ends (with a little air), given a touch more low end and a gentle
compressor so it sits heavy over the battle music, levelled to the same loudness, faded, and saved as
assets/voice/<character>/<id>.ogg, the name CreatorVoice and ValgrimVoice look for.
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LINES = {
    "creator": ROOT / "data" / "story" / "creator_voice.json",
    "valgrim": ROOT / "data" / "story" / "valgrim_voice.json",
}
# the Creator speaks close and dry; Valgrim gets a short, low echo, like a voice from inside a storm cloud
CHAIN = {
    "creator": "bass=g=3:f=110,acompressor=threshold=-20dB:ratio=3:attack=5:release=120",
    "valgrim": "bass=g=4:f=90,acompressor=threshold=-20dB:ratio=3:attack=5:release=150,aecho=0.8:0.5:60|120:0.25|0.12",
}
TRIM = ("silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.06,"
        "areverse,silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.12,areverse")


def main() -> None:
    raw = Path(sys.argv[1])
    for who, path in LINES.items():
        out_dir = ROOT / "assets" / "voice" / who
        out_dir.mkdir(parents=True, exist_ok=True)
        for line in json.loads(path.read_text())["lines"]:
            src = raw / f"{line['id']}.mp3"
            if not src.exists():
                print("missing", src.name)
                continue
            dst = out_dir / f"{line['id']}.ogg"
            chain = f"{TRIM},{CHAIN[who]},loudnorm=I=-16:TP=-1.5:LRA=7,afade=t=in:d=0.02,areverse,afade=t=in:d=0.08,areverse"
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-af", chain, "-ar", "44100", "-ac", "1",
                            "-c:a", "libvorbis", "-q:a", "5", str(dst)], check=True)
            print("wrote", dst.relative_to(ROOT))


if __name__ == "__main__":
    main()
