"""Runs every HUMANMON test, one after another, and writes a plain report.

Double-click Check-Everything.bat in the project folder, or run:
    python tools/check_everything.py            (everything, about 30 minutes)
    python tools/check_everything.py --quick    (skips the three slowest picture tests)
    python tools/check_everything.py --only cutscenes_test every_scene_test
    python tools/check_everything.py --windowed (keeps the screen test's new screenshots in
                                                 docs/screenshots instead of putting the old ones back)

A test FAILS when it reports failures, exits with an error, or runs out of time.
Separately, every test's output is searched for errors the engine printed (a script crash, a
missing file, a broken scene). Those make the test fail too, even when its own checks passed,
because a hidden error is usually a real bug.

The report goes to check_report.txt in the project folder (not shared on GitHub).
Nothing here touches your own save: every test uses its own throw-away save file.
"""
import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
GODOT_DEFAULT = Path(r"C:\Users\Yashwant Kumar Jain\Documents\Codex\2026-10-20\here-is-a-drafted-idea-im-2"
                     r"\work\tools\godot\Godot_v4.7.2-stable_win64.exe")

# (test file, what it checks, minutes allowed). Order: fast rules first, the long sweeps last.
TESTS = [
    ("run_tests.gd", "battle rules, data, maps, doors, saves", 10),
    ("white_edges_test.py", "no white edges or trapped white on any cut-out or town picture", 6),
    ("walk_grid_test.py", "no invisible walls on the grass round Hopewell and Kogane buildings", 3),
    ("ground_holes_test.py", "no see-through pixels in any map's ground picture", 2),
    ("web_audio_split_test.py", "browser build: the early game's songs download first, big music buffer", 2),
    ("web_first_load_test.py", "browser build: a small first download (title song and later backdrops come after)", 2),
    ("walk_grid_live.gd", "walking past the town buildings on the real screen (Kogane, Hopewell, Old Quarter)", 4),
    ("rival_reveal_test.gd", "Rival Jun and the REVEAL power", 8),
    ("cutscenes_test.gd", "Goku, Jun, Mara, the Ink Warden and partner cutscenes", 10),
    ("six_stones_test.gd", "money, trust heroes, PC box, Stones", 5),
    ("six_stones_live.gd", "Kogane shrine and Spider-Man on the real screens", 8),
    ("partner_follower_test.gd", "partner follows you, its lines, Found / Seen near in the Humandex", 3),
    ("field_feel_test.gd", "map feel: dust, splashes, look-ahead camera, cave echo, smooth scene walks", 4),
    ("field_polish_test.gd", "door openings, the dark cave, the corner clock and Kratos", 3),
    ("pc_box_test.gd", "storage UI, old saves, moves, names, sorting and hero icons", 5),
    ("journal_codex_test.gd", "Journal, Town Map, Hero Codex", 6),
    ("rift_travel_test.gd", "RIFT travel: after the Rift Warden, the Town Map takes you to places you have been", 5),
    ("world_map_test.gd", "the world map: Region and Area views, your live marker, fog of war, the minimap", 5),
    ("mom_progression_test.gd", "Mom's lines and healing as the story moves", 6),
    ("route1_destinations_test.gd", "Route 1 places and their rules", 6),
    ("route1_destinations_live.gd", "Route 1 places on the real map", 8),
    ("pagoda_test.gd", "the Pagoda Trial rules, floors and the Kogane rooms", 4),
    ("pagoda_live.gd", "a whole Pagoda climb and the Kogane rooms, Inn sleep and Dojo spar on the real screens", 10),
    ("kogane_extras_test.gd", "the Inn sleep, the Pagoda door team check, daily Dojo spars", 3),
    ("story_stages_test.gd", "people move and say new things as the story goes on", 3),
    ("chapter2_test.gd", "Chapter 2: the ropeway repair, the ride, Skystep Haven and the Rift Warden", 8),
    ("chapter3_test.gd", "Chapter 3: the North Rail, STEP, Clockspire at 4:17, Dio and the Clock Warden", 8),
    ("chapter4_test.gd", "Chapter 4: the Mire Path, Lanternwick, the Lantern Lagoon and the Mirror Grove (Fog Maze, Mirror Hall, Warden's Pool), GLOW and the relighting", 8),
    ("chapter5_test.gd", "Chapter 5: Scrap Canyon's magnet field, Ironmouth, the crane, Hulk, Dagny's key, the Dead Foundry's belts and press, the Iron Warden's plates, SMASH", 8),
    ("chapter6_test.gd", "Chapter 6: Ms. Reed's book, the library stairs, the Echo Archive's five wings and pages, the white door, Jun, the Echo Warden, ECHO", 8),
    ("battle_music_test.gd", "battle music in every grass area and for every trainer, the Rift Warden's own theme, browser stand-ins", 5),
    ("cute_sfx_test.gd", "the cute sound effects: Sound style Cute or Classic, their levels, the Sound volume slider", 3),
    ("storm_lesson_test.gd", "Valgrim's lesson on the ropeway: the storm, his supers, the fight you lose, his mercy", 8),
    ("creator_boss_test.gd", "the hidden Creator boss: unlock, the Margin, the mirror match, the void form, UNDO, his voice lines, balance", 10),
    ("hero_specials_test.gd", "SPECIAL MOVES: every hero's 1 PP signature attacks, their rules and their cinematics", 8),
    ("pp_carry_test.gd", "move uses carry between Story battles: Wild Swing when all are spent, SPECIAL MOVES text, heals, old saves", 3),
    ("rewind_test.gd", "REWIND: earned from the Clock Warden, once per battle, rules, 2v2, replace screen and the screen effect", 4),
    ("hero_new_moves_test.gd", "new normal moves, Transform forms and the Transform lesson in Jun's first fight", 10),
    ("four_moves_test.gd", "four moves per hero: forget-a-move prompt, Move Reminder, enemies, old saves, full-team catches to the PC, the battle bag", 8),
    ("double_battle_test.gd", "double battles: two heroes a side, targets, who steps in next", 6),
    ("attack_staging_test.gd", "staged attacks: dash in and hit, shots that fly to the target", 6),
    ("grand_library_test.gd", "the Grand Library: the clock crank, moving shelves, the red book, the pages", 8),
    ("scene_skip_test.gd", "skipping a cutscene you have seen: Skip button, same result, speed and sound back", 6),
    ("route1_travel_test.gd", "walking between Route 1 maps", 6),
    ("route1_ledges_test.gd", "Route 1 ledges", 5),
    ("route1_spar_regressions.gd", "Goku's spar", 6),
    ("route1_checkpoint_test.gd", "a trainer fight interrupted mid-way", 5),
    ("route_trainer_sight_test.gd", "trainers spotting you", 5),
    ("wild_moods_test.gd", "wild heroes: night/rain, shy, proud, sleepy", 5),
    ("route_life_regressions.gd", "people and life on the routes", 5),
    ("comet_hollow_test.gd", "Comet Hollow", 6),
    ("story_battle_checkpoint_regressions.gd", "saving around Story battles", 5),
    ("story_clock_save_test.gd", "the clock in saves", 3),
    ("story_slot_storage.gd", "save slots on disk", 5),
    ("story_slots_integration.gd", "SAVE / LOAD screens", 6),
    ("field_menus_regressions.gd", "the Esc menu pages", 5),
    ("menu_look_test.gd", "rendered menu contrast and transitions (opens a window)", 5),
    ("dialogue_hold_test.gd", "holding Z through dialogue", 3),
    ("overworld_movement_test.gd", "walking and running", 5),
    ("grass_audio_test.gd", "grass and footstep sounds", 5),
    ("place_ambience_test.gd", "place sounds: town crowds, Clockspire clocks, ropeway wind, temple and library", 5),
    ("input_audio_qa.gd", "keyboard and controller everywhere", 6),
    ("world_atmosphere_qa.gd", "day, night and weather", 5),
    ("settings_screen_regressions.gd", "OPTIONS", 5),
    ("save_backup_test.gd", "OPTIONS > GAME: Back up save writes the whole save, Restore save checks a backup", 3),
    ("key_bindings_test.gd", "OPTIONS > CONTROLS > Change keys: Space talks, rebinding keys and buttons, reset, saved, hints follow", 4),
    ("title_look_regressions.gd", "the title screen", 5),
    ("avatar_test.gd", "Custom Hero: the creator, every part, saves, the story as your own hero", 5),
    ("battle_ui_regressions.gd", "the battle screen", 8),
    ("battle_render_layers.gd", "how fighters are drawn in battle", 5),
    ("fast_draw_test.gd", "faster drawing (shapes in one draw call, roofs and lights drawn only where they show) looks exactly the same (opens a window)", 3),
    ("battle_impact_accessibility.gd", "hit flashes and Reduced Motion", 5),
    ("combat_speed_regressions.gd", "battle speed settings", 8),
    ("combat_fidelity_render.gd", "Arena menus and timing", 8),
    ("arena_roster_regressions.gd", "the Arena roster", 6),
    ("enemy_specials_test.gd", "enemy SPECIAL MOVES and Jun's lesson", 2),
    ("training_mode_regressions.gd", "Training Mode", 6),
    ("pose_repair_regressions.gd", "fighter pose fixes (opens a window)", 5),
    ("shinobi_roster_qa.gd", "the Shinobi fighters", 8),
    ("move_strips.gd", "every move's animation strip", 10),
    ("shinobi_studio_live.gd", "Shinobi moves on the real screen", 10),
    ("shinobi_studio_regressions.gd", "every Shinobi frame", 15),
    ("every_scene_test.gd", "THE WHOLE GAME: every map, person, sign, exit, battle and menu", 40),
    ("save_checkpoints_test.gd", "save and load at every Journal step of Chapters 1-3 and on every map", 8),
    ("bot_playthrough.gd", "a bot plays from the title screen to the end of Chapter 3 on foot", 45),
    ("balance_check.gd", "how hard each Chapter 1 fight is", 15),
    ("chapter2_balance.gd", "how hard each Chapter 2 fight is", 10),
    ("chapter3_balance.gd", "how hard each Chapter 3 fight is, and the Clock Warden's rewind", 10),
    ("chapter4_balance.gd", "how hard each Chapter 4 fight is, and the Lantern Warden's rules", 10),
    ("chapter5_balance.gd", "how hard each Chapter 5 fight is, and the Iron Warden's plates", 10),
    ("chapter6_balance.gd", "how hard each Chapter 6 fight is, and the Echo Warden's echo", 10),
    ("balance_roster.gd", "every hero against every other hero: nobody far too strong or too weak", 10),
]
SCENES = [
    ("overworld_regressions.tscn", "Story Mode input and visual settings", 8),
    ("ui_smoke.tscn", "every main screen driven with key presses (opens a window)", 12),
]
SLOW = {"shinobi_studio_regressions.gd", "move_strips.gd", "shinobi_studio_live.gd"}
# These look at real drawn pixels, so they always open a small game window for a moment.
NEEDS_WINDOW = {"pose_repair_regressions.gd", "ui_smoke.tscn", "menu_look_test.gd", "fast_draw_test.gd"}

# Lines the engine prints that are not bugs (shutdown bookkeeping in test runs).
HARMLESS = [
    re.compile(r"resources still in use at exit"),
    re.compile(r"ObjectDB instances leaked at exit"),
    re.compile(r"Leaked instance"),
    re.compile(r"RID allocations of type .* were leaked at exit"),
    re.compile(r"Pages in use exist at exit"),
]
ENGINE_ERROR = re.compile(r"^(SCRIPT ERROR|ERROR|Parse Error|USER ERROR)\b|^\s*(ERROR|SCRIPT ERROR):", re.M)
FAIL_LINE = re.compile(r"^FAIL\b.*$", re.M)


def godot_path() -> Path:
    p = Path(os.environ.get("HUMANMON_GODOT", str(GODOT_DEFAULT)))
    if not p.exists():
        sys.exit("Godot was not found at %s. Set HUMANMON_GODOT to its path." % p)
    return p


def failures_in(text: str):
    """The test's own pass/fail, read from its last summary line."""
    if "ALL TESTS PASSED" in text:
        return 0, "ALL TESTS PASSED"
    if "BALANCE: all" in text:
        return 0, [l for l in text.splitlines() if "BALANCE:" in l][-1].strip()
    m = re.search(r"^FAILED: (\d+) of \d+ checks", text, re.M)          # run_tests
    if m:
        return int(m.group(1)), m.group(0)
    best = None
    for line in text.splitlines():
        m = re.search(r"\bissues\s*=\s*(\d+)", line)                    # pose_repair_regressions
        if m:
            best = (int(m.group(1)), line.strip())
            continue
        m = re.search(r"failures\s*=\s*(\d+)", line) or re.search(r"(\d+)\s+failures?\b", line)
        if m and ("check" in line.lower() or "result" in line.lower() or ":" in line):
            best = (int(m.group(1)), line.strip())
    if "BALANCE:" in text:
        return 1, [l for l in text.splitlines() if "BALANCE:" in l][-1].strip()
    return best if best else (None, "")


def engine_errors(text: str):
    out = []
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if ENGINE_ERROR.search(line) and not any(h.search(line) for h in HARMLESS):
            nxt = lines[i + 1].strip() if i + 1 < len(lines) else ""
            out.append(line.strip() + ("   " + nxt if nxt.startswith("at:") else ""))
    return out


def run_one(godot: Path, target: str, minutes: int, windowed: bool):
    is_scene = target.endswith(".tscn")
    args = [str(godot)]
    if target.endswith(".py"):                     # picture checks written in Python (numpy), much faster there
        args = [sys.executable, str(PROJECT / "tests" / target)]
    if target.endswith(".py"):
        pass
    elif not ((windowed and is_scene) or target in NEEDS_WINDOW):
        args.append("--headless")
    if not target.endswith(".py"):
        args += ["--max-fps", "60", "--path", str(PROJECT)]
        args += ["res://tests/" + target] if is_scene else ["-s", "res://tests/" + target]
    started = time.time()
    try:
        p = subprocess.run(args, cwd=PROJECT, capture_output=True, text=True, encoding="utf-8",
                           errors="replace", timeout=minutes * 60)
        text, code, timed_out = (p.stdout or "") + "\n" + (p.stderr or ""), p.returncode, False
    except subprocess.TimeoutExpired as e:
        text = ((e.stdout or b"").decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or ""))
        code, timed_out = -1, True
    return text, code, timed_out, time.time() - started


def main():
    ap = argparse.ArgumentParser(description="Run every HUMANMON test and write check_report.txt")
    ap.add_argument("--quick", action="store_true", help="skip the three slowest animation tests")
    ap.add_argument("--only", nargs="*", help="run just these tests (names with or without .gd)")
    ap.add_argument("--windowed", action="store_true", help="run the screen tests in a window (screenshots)")
    a = ap.parse_args()
    godot = godot_path()
    todo = TESTS + SCENES
    if a.quick:
        todo = [t for t in todo if t[0] not in SLOW]
    if a.only:
        want = {w if w.endswith((".gd", ".tscn", ".py")) else w + ".gd" for w in a.only}
        want |= {w + ext for w in a.only if not w.endswith((".gd", ".tscn", ".py")) for ext in (".tscn", ".py")}
        todo = [t for t in todo if t[0] in want]

    print("HUMANMON check: %d tests. This takes a while; you can leave it running.\n" % len(todo))
    rows, details = [], []
    # 1. Does everything load? (scripts that don't compile, missing pictures)
    print("[ 0/%d] loading every file ..." % len(todo), flush=True)
    imp = subprocess.run([str(godot), "--headless", "--path", str(PROJECT), "--import"], cwd=PROJECT,
                         capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
    imp_errors = engine_errors((imp.stdout or "") + "\n" + (imp.stderr or ""))
    rows.append(("load every file", "PASS" if not imp_errors else "FAIL", "%d engine errors" % len(imp_errors), 0))
    if imp_errors:
        details.append(("load every file", imp_errors[:40]))
    for i, (name, what, minutes) in enumerate(todo, 1):
        print("[%2d/%d] %-40s %s ..." % (i, len(todo), name, what), end="", flush=True)
        text, code, timed_out, secs = run_one(godot, name, minutes, a.windowed)
        fails, summary = failures_in(text)
        errs = engine_errors(text)
        own = FAIL_LINE.findall(text)
        if timed_out:
            status, why = "FAIL", "ran out of time (%d min)" % minutes
        elif fails is None:
            status, why = ("FAIL", "no result line (crashed?)") if code != 0 or not text.strip() else ("FAIL", "no result line")
        elif fails > 0 or code not in (0, None):
            status, why = "FAIL", summary or ("exit code %d" % code)
        elif errs:
            status, why = "FAIL", "%s, but %d engine error(s) in the log" % (summary, len(errs))
        else:
            status, why = "PASS", summary
        print(" %s (%.0fs)" % (status, secs), flush=True)
        rows.append((name, status, why, secs))
        if status == "FAIL":
            details.append((name, own[:30] + errs[:30] + ([] if own or errs else text.strip().splitlines()[-15:])))
    if any(t[0] == "ui_smoke.tscn" for t in todo) and not a.windowed:
        # the screen test saves new screenshots when it has a window; put the shared ones back
        subprocess.run(["git", "checkout", "--", "docs/screenshots"], cwd=PROJECT)

    failed = [r for r in rows if r[1] == "FAIL"]
    lines = ["HUMANMON check report  %s" % time.strftime("%Y-%m-%d %H:%M"), ""]
    lines.append("RESULT: %s  (%d of %d passed)" % ("ALL GOOD" if not failed else "%d PROBLEM(S)" % len(failed),
                                                     len(rows) - len(failed), len(rows)))
    lines.append("")
    for name, status, why, secs in rows:
        lines.append("%-4s  %-40s %s" % (status, name, why))
    for name, items in details:
        lines += ["", "---- %s ----" % name] + ["  " + x for x in items]
    report = "\n".join(lines) + "\n"
    (PROJECT / "check_report.txt").write_text(report, encoding="utf-8")
    print("\n" + report)
    print("Saved to check_report.txt")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
