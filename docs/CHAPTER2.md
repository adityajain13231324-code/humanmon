# Chapter 2: the Windline Ropeway and the Skysteps

Built on the `expansion` branch (2026-12-18). The plan for the whole world is in `docs/WORLD_AND_ROADMAP.md`.

## How it plays

1. **Windline Ridge, after the Pagoda.** Tetsu has a kite letter from Old Pell, who built the ropeway and has been stuck
   up in Skystep Haven since the night the Pagoda lit. The sky over the Skysteps tore open (the Rift), and ink rode
   the wind down the cable and fouled its three towers. "Gear first, brake second, cable last." Tetsu unties the rope
   to the Cable Trail (the path east under the station).
2. **Windline Cable Trail** (`windline_cable_trail`).
   - **The Gearhouse:** an ink blob swallowed the drive gear and sits on the doorstep. Beat it (a Bulk Blot, Lv 15) and
     it bursts; Mina fits the gear back.
   - **The Windmill:** hard ink seals the brake hatch with Pip inside. Use REVEAL (from the Reality Stone), then talk
     to Pip, who sets the brake. The sails start turning.
   - **The Anchor Cage:** the cable jumped off its sheave. With the brake set, Kratos lifts it back on at the winch.
     It's a cutscene (`scripts/story/anchor_lift.gd`, pictures by `tools/make_anchor_lift.py`): a light leaves your
     gauntlet, Kratos steps out, grips the hanging cable, strains and heaves it over the wheel (BOOM), then goes back
     in. He doesn't need to be in your party. The slack and seated cable are map overlays on `tower_anchor_fixed`.
3. **The ride.** Back at the station Tetsu starts the car: a full animation, drawn in code, with the three towers going
   past (the car bumps over each sheave), the clouds rising, and Skystep Haven floating in before the car docks.
4. **Skystep Haven** (`skystep_haven`): three floating islands held by old anchor chains. Pell's Workshop, the Lodge,
   the Wind Bell and its prayer flags, Healer Oona (heals your team), Ade's market (shop `haven`), Captain Wren's
   telescope, the twins Tic and Toc, and Jun, who climbed up the cable towers. Pell explains the Rift and opens the
   north bridge (Nell guards it). Oru at the station rides you back down any time.
   Inside: **Pell's Workshop** (`haven_workshop`: Fen the apprentice, Cog the cat, the ropeway model) and the
   **Skystep Lodge** (`haven_lodge`: Big Lou rests your team; it opens after the Rift Warden). Secrets: pet Cog three
   times, see Captain Wren after the Rift closes, look under the south lookout, sign the Lodge guest book.
5. **The Skysteps** (`skysteps`): broken islands joined by plank bridges, wild heroes in the long grass (Boba
   Fett, Loki, Edward Elric, and Thor very rarely), two sky trainers (Courier Rook, Ines the Cloud Diver), a Star
   Salve on the side island, and at the top the stone ring with the **Rift Warden** (Lv 24: 19 until 2026-12-20, then 26, then 24 on 2026-12-21, boss music, gathers
   power every third turn for Fold Space: GUARD that turn). Beating it closes the Rift to a thin scar and wakes the
   **Space Stone**. Jun is waiting afterwards with the Chapter 3 hook (the Clockspire up the north rail).

## Valgrim's lesson on the ropeway

The first ride up after the ropeway is fixed is ambushed (`scripts/story/storm_lesson.gd`). Halfway up a storm stops
the car, a flying figure crosses the clouds, your partner blasts him from the window, and **Valgrim, the Storm
Unbound** (Lv 50, an original Norse storm god with a rune axe: no cape, no helmet, no hammer) calls lightning down on
the cable. Then a scripted fight you cannot win (encounter `ropeway_storm_lesson`, background `ropeway_storm`):

- He uses one long cinematic move a turn, always in this order: Storm Cleave, Sky Splitter, Thunder Rain, Godfall,
  Wolfwind Axe, Storm's End (2 to 8 seconds each, drawn in code by `scripts/ui/storm_god_fx.gd`, short calm versions
  with Reduced Motion).
- He never drops below 55% HP. His supers can knock heroes out, but the last one standing holds at 1 HP until Storm's
  End, which knocks out the whole team. GUARD halves his hits; dodge, catching and YIELD don't work.
- Losing costs nothing: back on the ride he explains the lesson (GUARD, wait, run), heals the team, flies off, and the
  ride finishes at Skystep Haven. Flag `valgrim_lesson_done`; later rides are normal.

Music: `valgrim_battle` (the first Flow "Rift Warden" song, Dec 18; the Rift Warden got its own theme on Dec 20). Sounds: `tools/make_storm_sfx.py`. Background:
`tools/make_storm_bg.py assets/battle/backgrounds/ropeway_storm_background.png`. Clips of every move:
`tools/storm_capture.gd` and `tools/storm_ride_capture.gd` (see their headers). Test: `tests/storm_lesson_test.gd`.

Voice: Valgrim has 10 short lines in `data/story/valgrim_voice.json` (`scripts/story/valgrim_voice.gd`), spoken by a
voice designed in ElevenLabs ("HUMANMON Valgrim v3", picked by the owner, Dec 21 2026) and cut into
`assets/voice/valgrim/<id>.ogg` by `tools/import_villain_voices.py`. Three in the ambush, one each as Sky Splitter,
Thunder Rain, Godfall and Storm's End start, one when your team falls, and two in the mercy scene. The words always
show on screen too. To change a line, replace its file with the same name; for a quick test without re-importing, put
it in `user://voice/valgrim/`.

## Remaking the pictures

    python tools/chapter2_kit.py        # first: every tile, building and prop the makers below place
    python tools/make_haven_rooms.py
    python tools/make_cable_trail.py
    python tools/make_windline_art.py
    python tools/make_skystep_haven.py
    python tools/make_skysteps.py
    python tools/make_rift_warden.py
    python tools/make_kogane_gatehouse.py
    python tools/make_kogane_approach.py

Each keeps the people already in its map file, so you can move people by hand and re-run the art.
Screenshots of any map from the real game: `tools/screenshot_tour.gd` (see its header). Stills of the ride:
`tools/ride_frames.gd`.

## Balance

`tests/chapter2_balance.gd` plays every Chapter 2 fight 40 times per starter (in `tools/check_everything.py`). Kratos
always joins at Lv 20 before the Anchor Cage. A usual team at the Rift Warden (starter Lv 17, Kratos 21, two Lv 14s)
wins 100% with every starter. See `docs/IMPLEMENTATION_DECISIONS.md` for the numbers before and after the changes.

## Not done yet (good next steps)

- The STEP field power for the Space Stone (the plan has it crossing broken bridges).
