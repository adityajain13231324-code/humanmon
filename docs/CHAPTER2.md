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
3. **The ride.** Back at the station Tetsu starts the car: a full animation, drawn in code, with the three towers going
   past (the car bumps over each sheave), the clouds rising, and Skystep Haven floating in before the car docks.
4. **Skystep Haven** (`skystep_haven`): three floating islands held by old anchor chains. Pell's Workshop, the Lodge,
   the Wind Bell and its prayer flags, Healer Oona (heals your team), Ade's market (shop `haven`), Captain Wren's
   telescope, the twins Tic and Toc, and Jun, who climbed up the cable towers. Pell explains the Rift and opens the
   north bridge (Nell guards it). Oru at the station rides you back down any time.
5. **The Skysteps** (`skysteps`): broken islands joined by plank bridges, wild heroes in the long grass (Boba
   Fett, Loki, Edward Elric, and Thor very rarely), two sky trainers (Courier Rook, Ines the Cloud Diver), a Star
   Salve on the side island, and at the top the stone ring with the **Rift Warden** (Lv 20, boss music, gathers
   power every third turn for Fold Space: GUARD that turn). Beating it closes the Rift to a thin scar and wakes the
   **Space Stone**. Jun is waiting afterwards with the Chapter 3 hook (the Clockspire up the north rail).

## Remaking the pictures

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

## Not done yet (good next steps)

- The STEP field power for the Space Stone (the plan has it crossing broken bridges).
- Rooms inside Pell's Workshop and the Lodge (their doors say why they're shut).
- Its own music for the Haven and the Skysteps (they use the town and ridge music for now).
