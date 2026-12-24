# Chapter 4: the Lantern Marsh

Built on `main` from 2026-12-24, from the owner's plan (Claude Doc "HUMANMON Chapter 4 plan"). The Soul Stone, the
town of Lanternwick, the Lantern Warden and GLOW. Levels 26 to 34. STILL, the Time Stone's power that Chapter 3 left
for later, works from here on.

## Built so far

1. **The gap** (`sable_ink_cave`). Behind the Ink Warden's ring, a fall of rubble closes the north pocket until Jun
   gives his hook in Clockspire (`cs_jun_left`). Then: a STEP gap, fresh ink on the wall (a lantern inside six circles,
   the hooded writer's first sketch, sign `sable_ink_sketch`), and a tunnel mouth down the **Drowned Stair**.
   Chapter 3's last Journal step points here (gold star on the gap) and is done when you reach the Mire Path.
2. **The Mire Path** (`mire_path`, 50 x 40), north to south:
   - **Reed Camp:** Moss the reed-cutter heals your team by her fire (`mire_moss_met`). Her rule, also on the camp
     sign: follow gold, never blue.
   - **The Lantern Gate:** a heavy iron lantern swings across both lanes of the boardwalk. Face it and use **STILL**
     (Time Stone): it hangs still for 4 seconds and you walk under it. It never starts again while anyone stands
     under it. First use sets `used_still`.
   - **The reed meadow:** tall grass with wild heroes (Lv 24 to 27): Tanjiro, Raiden, Deku, Aerith, Sub-Zero, Vergil
     (rare); Green Lantern and Scorpion at night; Wonder Woman visits. Reed-cutter Tam (Lv 26: Deku, Sub-Zero).
     A Big Potion on a stump. A muddy kid counting frogs for Juniper.
   - **The Fog Bank:** fog rolls in and out every 40 seconds; when it's in you only see about 4 tiles round you. Gold
     lanterns on posts mark the real way (west, south, back east). Blue wisps drift over a second boardwalk east to a
     dead-end islet: two ink Blots wait there (Lv 26, double) and an Ether.
   - **The Sunken Log:** a STEP gap east to the chapel bank (the Sunken Chapel's path is under water for now: sign).
   - **Birdwatcher Ottilie** (Lv 27: Killua, Green Lantern, Wonder Woman) on the west lookout. Past a STEP gap from the
     lookout, a Revive Shard on an islet.
   - **The ferry dock:** Marisol's punt, tied up (sign).
   - **Lanternwick's west gate:** the boardwalk runs through it into town.
3. **Lanternwick** (`lanternwick`, 46 x 38). First visit (`lw_arrival_seen`): the camera runs over the stilt town at
   dusk, the Lantern Tree and the grey lanterns, and Granny Oona explains: every lantern is somebody, and when one goes
   grey its person forgets something. Talk to her by the Lantern Hall and she asks you to bring back three lights that
   drifted onto the lagoon (`lw_lights_quest`). Marisol on the pier rows out to them after dark: that's the edge of the
   story so far.
   - **The Lantern Tree** in the Festival Square: six big lanterns, one per Stone, each lit (an overlay) once its Stone
     is awake (`stone_awake_<stone>`). Reality, Space and Time are lit when you arrive.
   - Street lamps are grey until the town is relit (`lw_relit`, an overlay per lamp).
   - The south boardwalk to the Mirror Grove is under a wall of fog (overlay with `blocks`) until `lw_jun_memory`.
   - **People:** Granny Oona, Mayor Corwin, Marisol, Old Sedge, Juniper, Baker Tilde, Wren, Painter Odo, the twins Tib
     and Tab, Watchman Brack; each has lost a little something.
   - **Rooms** (`tools/make_lanternwick_rooms.py`): the Lantern Hall (Lamplighter Ivy, the shelves of lanterns), the Wick
     Inn (Innkeeper Rue, rest; a quiet stranger in a trenchcoat), Sedge's home (and his cat), the Clinic Boat (Nurse
     Fenna heals), the Mart Boat (Clerk Hesper, shop `lanternwick`), Juniper's home (the frog tank) and the Ferry House
     (Marisol's chart of the lagoon). Two houses stay shut.

## Still to build (order from the plan)

The Lantern Lagoon (night ferry, lost lights, Flick, Jun's memory and rival
battle 4); the Sunken Chapel and Swamp Thing's trust test; the nine new heroes (Flick, Swamp Thing, Constantine,
Ichigo, Link, Raven, Zatanna, Rengoku, Aizen); the Mirror Grove (Fog Maze, Mirror Hall, Warden's Pool); the Lantern
Warden (double battle with a Reflection of your lead, Lantern Draw) and GLOW; the relighting and the Chapter 5 hook;
side quests, STILL and GLOW spots in old places, the Lantern Festival; music and sounds; `tests/chapter4_balance.gd`.

## How the pieces work

- Scenes: `scripts/story/lantern_scenes.gd` (the Mire Path's first look, Lanternwick at dusk).
- STILL: `scripts/overworld/still_things.gd`, map field `still_things`. Fog: `scripts/overworld/mire_fog.gd`, map field
  `fog`. Art: `tools/chapter4_kit.py`, `tools/make_mire_path.py`, `tools/add_chapter4_cave.py`, `tools/make_lanternwick.py`,
  `tools/make_lanternwick_rooms.py`. Words:
  `data/story/chapter4_dialogue.json`. Rules and reasons: IMPLEMENTATION_DECISIONS "Chapter 4 start".
- Stand-ins until the owner's assets are in: battle backdrop `deep_forest` for the Mire Path; music `mire_path`
  falls back to `windline_ridge`; Lanternwick's backdrop is `town_night` and its music `lanternwick` falls back to
  `town`. The houses, boats and the Lantern Tree are drawn in code by the Chapter 4 kit until the owner's Gemini
  buildings are in. Everyone uses an existing walk sprite.

## Test

`tests/chapter4_test.gd`: the maps load and join up (with STEP and STILL), the gate blocks without STILL, STILL frees
it and waits for you to step off, the fog's cycle and reach, the cave gap and its sketch, the walk down the Drowned
Stair, Moss, the Journal from Chapter 3 into Chapter 4, the world map places; Lanternwick joins up, every door opens
its room and leads back, the Lantern Tree's six lights, the fog wall, the arrival scene, Oona's quest and the clinic.
