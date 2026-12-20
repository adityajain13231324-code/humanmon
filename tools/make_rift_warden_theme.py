"""Turns the owner's Google Flow "Rift Warden" (Dec 20 2026 take) into the Rift Warden's loop-ready boss theme.

    python tools/make_rift_warden_theme.py <folder with take1.m4a>

take1.m4a is Flow's download of "Rift Warden" (side chat "Rift Warden Boss Theme", the "Cosmic orchestral
chiptune" take): 160 BPM, D minor, a warped whoosh into an impact, then the battle loop. Its second half repeats
the first 32 bars, so the loop is exactly 48 s (32 bars) from 5.53 s, where the waveform after the seam matches
best (found by a 4 s self-similarity search, then a 1 ms waveform match). The opening plays once; the song loops
back to 5.53 s (MUSIC_LOOP_START in scripts/ui/main.gd). Levelled like the other Flow songs (tools/make_ch3_flow_music.py).

The Rift Warden's first Flow song (Dec 18) is now assets/music/valgrim_battle.ogg: it is what Valgrim's ropeway
lesson already played, so the two fights no longer share a song.
"""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ch3_flow_music import OUT, cut, load, write_ogg, SR   # noqa: E402

LOOP_START, LOOP_END, XF_MS = 5.53, 53.53, 40


def main(src):
    y = cut(load(os.path.join(src, "take1.m4a")), "body", LOOP_START, LOOP_END, XF_MS)
    out = os.path.join(OUT, "rift_warden_battle.ogg")
    write_ogg(y, out)
    print("rift_warden_battle %.2f s, loops from %.2f s" % (len(y) / SR, LOOP_START))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
