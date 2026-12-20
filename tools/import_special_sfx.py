"""Brings the ElevenLabs sound effects for the SPECIAL MOVES into the game, over the code-made ones from
tools/make_special_sfx.py with the same names. Run make_special_sfx.py first, then this one.

Usage: python tools/import_special_sfx.py RAW_DIR
RAW_DIR holds the MP3s downloaded from the owner's ElevenLabs flow "HUMANMON special move sounds"
(kept outside the repo). Every special sound now comes from ElevenLabs (Starter plan takes, Dec 20 2026);
make_special_sfx.py stays as the fallback that fills in any name a raw take is missing for. Each is cut to where the sound starts, shortened, faded and levelled.
"""
import subprocess
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx" / "special"
# game name: (raw file, seconds to keep, fade-out seconds, loudness target LUFS)
# Background beds (charges, rumbles, domain, magic, wind, spin) sit lower so the hits stay on top.
PICKS = {
    "sp_title": ("sp_title_a.mp3", 3.2, 1.2, -12),
    "sp_charge_short": ("sp_charge_short_b.mp3", 1.7, 0.3, -15),
    "sp_charge_long": ("sp_charge_long_a.mp3", 2.8, 0.4, -15),
    "sp_beam": ("sp_beam_a.mp3", 2.8, 0.6, -11),
    "sp_whoosh": ("sp_whoosh_a.mp3", 0.7, 0.2, -12),
    "sp_zip": ("sp_zip_a.mp3", 0.55, 0.15, -13),
    "sp_hit1": ("punch_a.mp3", 0.7, 0.15, -11),
    "sp_hit2": ("punch_b.mp3", 0.7, 0.15, -11),
    "sp_hit3": ("sp_hit3_a.mp3", 0.4, 0.1, -12),
    "sp_boom": ("sp_boom_a.mp3", 4.6, 1.6, -10),
    "sp_rumble": ("sp_rumble_a.mp3", 3.0, 0.8, -15),
    "sp_fall": ("sp_fall_a.mp3", 1.8, 0.2, -13),
    "sp_slice": ("sp_slice_a.mp3", 1.0, 0.3, -12),
    "sp_freeze": ("sp_freeze_a.mp3", 0.9, 0.25, -13),
    "sp_shatter": ("sp_shatter_a.mp3", 2.8, 0.8, -11),
    "sp_domain_open": ("sp_domain_open_a.mp3", 3.8, 0.8, -15),
    "sp_domain_close": ("sp_domain_close_a.mp3", 0.8, 0.25, -11),
    "sp_erupt": ("sp_erupt_a.mp3", 1.4, 0.4, -11),
    "sp_spin": ("sp_spin_a.mp3", 2.0, 0.4, -15),
    "sp_cyclone": ("sp_cyclone_a.mp3", 5.0, 0.8, -12),
    "sp_giant": ("sp_giant_a.mp3", 3.4, 1.0, -11),
    "sp_swing": ("sp_swing_a.mp3", 1.5, 0.4, -12),
    "sp_comet": ("sp_comet_a.mp3", 0.6, 0.15, -13),
    "sp_launch": ("sp_launch_a.mp3", 0.8, 0.2, -12),
    "sp_rattle": ("sp_rattle_a.mp3", 2.0, 0.4, -12),
    "sp_fire": ("sp_fire_a.mp3", 1.6, 0.4, -13),
    "sp_ice": ("sp_ice_a.mp3", 1.1, 0.3, -13),
    "sp_zap": ("sp_zap_a.mp3", 1.3, 0.3, -13),
    "sp_magic": ("sp_magic_a.mp3", 2.2, 0.5, -15),
    "sp_wind": ("sp_wind_a.mp3", 1.6, 0.4, -15),
    "sp_water": ("sp_water_a.mp3", 1.6, 0.4, -13),
}


def main():
    raw = Path(sys.argv[1])
    for name, (src, keep, fade, lufs) in PICKS.items():
        f = raw / src
        if not f.exists():
            print("missing", f)
            continue
        af = (f"silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.01,"
              f"atrim=0:{keep},afade=t=out:st={max(0.0, keep - fade)}:d={fade},"
              f"loudnorm=I={lufs}:TP=-1.0:LRA=11")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(f), "-af", af, "-ac", "1", "-ar", "44100",
                        "-sample_fmt", "s16", str(OUT / f"{name}.wav")], check=True)
        print("wrote", name, "from", src)


if __name__ == "__main__":
    main()
