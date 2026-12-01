# Next session brief (written 2026-12-02)

## Where we stopped
- Committed locally (not pushed). Tests: 1477 rules checks, 171 UI checks, all passing.
- The owner's UI pass (name entry, quieter sounds, shorter help, ring tweaks) is committed as they made it.
- 7 new rooms from the Gemini pictures you can walk into: Sunny Side Cafe, Panel & Page Comics, Library,
  Hopewell School, Town Hall, the Riveras' house, and Your Room (stairs in your house). `tools/make_gemini_rooms.py`
  (walk grids drawn by hand; Gemini's grids were wrong).
- Toby, Maya, Ms. Reed and Mayor Hart moved inside (comics, school, library, Town Hall). New people: Rosa the barista, Vic the comics owner.
- Gemini faces for Hale, Mom, the player, Nurse, Clerk, Ranger, Mayor, Mrs. Bell (+ Route 1 faces for later).
  Astra's mood faces for those people are kept in `assets/portraits/_astra_backup/`. Only Hale uses the Gemini body (owner's choice).
- Esc menu uses the Gemini gauntlet picture; Neon Ring battles use the Gemini neon arena. `tools/use_gemini_art.py`.
- Center and Mart use the Gemini pictures; the cutscene gauntlet is rebuilt from the Gemini gauntlet + gems.
- Walking: FireRed timing (16 frames a tile, 8 running), driven every frame so tiles flow together, whole pixels.

## Next
- Owner sends the next Gemini pack from `docs/GEMINI_PROMPT_MAPS.md` (North Meadow + Route 1 maps, walking sheets, moods).
- Battle effects from the Gemini FX strips (catch vortex, guard shield, transform aura, heal glow, hits).
- Cutscene upgrade with Gemini cutscene pictures; Route 1.
- Optional: free (any-direction) walking as a setting — the owner mentioned it; tile walking was kept for the FireRed feel.

## Rules
- Look at every changed screen (screenshots) before saying it's done.
- Don't commit `models/` or `aj folder (storing stuff)/`. Push only when the owner asks.
- Unzip packs into the scratchpad, never into the project; run nothing from inside them.
