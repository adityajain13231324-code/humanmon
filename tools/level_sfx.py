"""Evens out how loud the sound effects are.

Measures the sound file the game really plays for each effect name (the owner's
pack in assets/sfx/gba/ wins over assets/sfx/, same rule as main.gd), ignoring
silent tails, and writes data/audio/sfx_levels.json: a volume change in dB per
effect so each one lands on the target for its kind. Boosts never push a peak
past -1 dB, so nothing clips.

Run from the project folder:  python tools/level_sfx.py
Re-run after adding or replacing a sound.
"""
import json
import os
import re
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAIN = os.path.join(ROOT, "scripts", "ui", "main.gd")
OUT = os.path.join(ROOT, "data", "audio", "sfx_levels.json")

# Target loudness (dB, measured over the audible part) for each kind of sound.
STEPS = -33.0      # footsteps: there all the time, felt more than heard
TICKS = -31.0      # very fast repeats: text blips, cursor, XP and slider ticks
UI = -25.0         # menus, doors, coins, small field sounds
ACTION = -21.0     # attacks, hits, battle effects (the default)
BIG = -17.0        # moments: victory, level up, item get, save, alerts
KINDS = {
    TICKS: ["text_blip", "menu_move", "xp_tick", "slider_tick", "talk", "text_next"],
    UI: ["menu_select", "menu_back", "menu_open", "menu_close", "bag_open", "toggle_on", "toggle_off",
         "confirm_box", "error", "pocket_switch", "stone_swap", "stone_socket", "gauntlet_open", "door",
         "door_close", "coin", "bump", "ledge", "lights_on", "clock_chime", "hp_drain", "exp_fill", "low_hp",
         "splash", "stun", "stairs_wood", "tea_pour"],
    BIG: ["victory", "defeat", "level_up", "item_get", "save", "heal", "alert", "encounter", "faint",
          "transform", "title_start", "route_trainer_notice", "sable_charge_warning", "route_pickup", "xp_full",
          "pagoda_gong"],
}
MAX_PEAK = -1.0
MAX_CUT = -16.0
EXTRA = ["route_pickup", "route_trainer_notice", "sable_charge_warning",
         "shinobi_cast", "shinobi_wind", "shinobi_wind_hit", "shinobi_impact"]


def target_for(name):
    if name.startswith("step_"):
        return STEPS
    for t, names in KINDS.items():
        if name in names:
            return t
    return ACTION


def read_main():
    src = open(MAIN, encoding="utf-8").read()

    def arr(const):
        m = re.search(r"const %s\s*:?=\s*\[(.*?)\]" % const, src, re.S)
        return re.findall(r'"([^"]+)"', m.group(1)) if m else []

    pack_src = re.search(r"const SFX_PACK := \{(.*?)\n\}", src, re.S).group(1)
    pack = dict(re.findall(r'"(\w+)":\s*"([\w/]+)"', pack_src))
    names = arr("SFX_NAMES") + arr("SFX_OPTIONAL") + EXTRA
    names += [k for k in pack if k not in names]
    return names, pack


def path_for(name, pack):
    p = os.path.join(ROOT, "assets", "sfx", name + ".wav")
    if name.startswith("shinobi_"):
        p = os.path.join(ROOT, "assets", "sfx", "shinobi", name + ".wav")
    if name == "sable_charge_warning":
        p = os.path.join(ROOT, "assets", "sfx", "route1", name + ".wav")
    if name in pack:
        g = os.path.join(ROOT, "assets", "sfx", "gba", pack[name] + ".wav")
        if os.path.exists(g):
            p = g
    return p


def measure(path):
    with wave.open(path) as w:
        n, sw, ch, sr = w.getnframes(), w.getsampwidth(), w.getnchannels(), w.getframerate()
        raw = w.readframes(n)
    a = np.frombuffer(raw, dtype={1: np.uint8, 2: np.int16, 4: np.int32}[sw]).astype(float)
    a = (a - 128) / 128 if sw == 1 else a / (2 ** (8 * sw - 1))
    if ch > 1:
        a = a.reshape(-1, ch).mean(axis=1)
    win = max(1, int(sr * 0.05))
    frames = np.array([np.sqrt((a[i:i + win] ** 2).mean()) for i in range(0, max(1, len(a) - win + 1), win)])
    audible = frames[frames > 10 ** (-45 / 20)]
    if len(audible) == 0:
        return None, None
    loud = 20 * np.log10(np.sqrt((audible ** 2).mean()))
    peak = 20 * np.log10(np.abs(a).max() + 1e-9)
    return loud, peak


def main():
    names, pack = read_main()
    levels = {}
    report = []
    for n in names:
        p = path_for(n, pack)
        if not os.path.exists(p):
            continue
        loud, peak = measure(p)
        if loud is None:
            continue
        gain = target_for(n) - loud
        gain = min(gain, MAX_PEAK - peak)
        gain = max(gain, MAX_CUT)
        levels[n] = round(gain, 1)
        report.append((round(loud + gain, 1), n, round(loud, 1), levels[n]))
    # The cute set (assets/sfx/cute/, Sound style "Cute") gets its own "cute/<name>" entries, same targets.
    cute_dir = os.path.join(ROOT, "assets", "sfx", "cute")
    for f in sorted(os.listdir(cute_dir)) if os.path.isdir(cute_dir) else []:
        if not f.endswith(".wav"):
            continue
        n = f[:-4]
        loud, peak = measure(os.path.join(cute_dir, f))
        if loud is None:
            continue
        gain = max(min(target_for(n) - loud, MAX_PEAK - peak), MAX_CUT)
        levels["cute/" + n] = round(gain, 1)
        report.append((round(loud + gain, 1), "cute/" + n, round(loud, 1), levels["cute/" + n]))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    data = {"_about": "Volume change in dB per sound effect, made by tools/level_sfx.py. "
                      "main.gd adds the SFX volume setting on top. Re-run the tool after changing a sound.",
            "levels": dict(sorted(levels.items()))}
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=1)
        f.write("\n")
    for r in sorted(report):
        print("%6.1f dB  %-24s (file %6.1f, change %+5.1f)" % r)
    print("wrote", os.path.relpath(OUT, ROOT), len(levels), "sounds")


if __name__ == "__main__":
    main()
