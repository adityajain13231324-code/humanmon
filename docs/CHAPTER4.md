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
   - **Birdwatcher Ottilie** (Lv 25: Killua, Green Lantern, Wonder Woman) on the west lookout. Past a STEP gap from the
     lookout, a Revive Shard on an islet.
   - **The ferry dock:** Marisol's punt, tied up (sign).
   - **Lanternwick's west gate:** the boardwalk runs through it into town.
3. **Lanternwick** (`lanternwick`, 46 x 38). First visit (`lw_arrival_seen`): the camera runs over the stilt town at
   dusk, the Lantern Tree and the grey lanterns, and Granny Oona explains: every lantern is somebody, and when one goes
   grey its person forgets something. Talk to her by the Lantern Hall and she asks you to bring back three lights that
   drifted onto the lagoon (`lw_lights_quest`).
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
4. **The Lantern Lagoon** (`lantern_lagoon`, 36 x 28, at night). Marisol rows you out from the pier (talk event
   `ferry`, `rode_ferry`) and back. Three lost lights bob on the water (`lw_lost_light_1..3`): one you walk to, one past
   a sunk boardwalk (STEP), one past a raft of lily pads spinning on a whirlpool (STILL). With all three,
   `lw_lights_found` is set (`LanternScenes.after_flags`). **Flick**, the fading lantern-spirit, sits on the boardwalk
   (`flick_met`). **Jun** waits on the far north islet; once you have the lights he battles you (Lv 27: Edward Elric,
   Spider-Man, Flash, Batman; `rival_jun_3_won`), then his own light shows his family leaving the house on the hill,
   he tells you the Warden is in the Mirror Grove and walks off (`lw_jun_memory`: the fog wall in town lifts).
   Back in town, Oona lights three lanterns with them and gives two Big Potions and a Clear Charm
   (`lw_lights_returned`).
5. **The Mirror Grove: Fog Maze** (`mirror_grove_maze`, 36 x 30, dark). South from Lanternwick's boardwalk. Silver
   trees make a real maze (`tools/make_mirror_grove.py`, drawn from a fixed seed: 88 steps through, dead ends with
   blue wisps in them). Your lamp holds 60 steps of oil and shrinks as it burns; a warning at 12. Five old lanterns
   stand along the way through: face one to light it (`mg_lamp_N_lit`, stays lit) and fill your lamp. If the lamp runs
   dry you feel your way back to the last lantern you used, nothing else lost. Fog Hermit Ivo (Lv 28: Aerith, Raiden,
   Vergil) sits in the middle. Stairs at the north end go down to:
6. **The Mirror Hall** (`mirror_grove_hall`, 30 x 22, `tools/make_mirror_hall.py`). A wall of glass down the middle.
   Your **Reflection** walks the far side as a mirror would: up is up, left is right (`x' = 29 - x`). A wall on its
   side holds it back while you walk on. Three rooms, one above the other, each with a plate on your side and one on
   its side; stand on both at once (`mh_plate_N`) and the glass gates north slide open, yours and its.
   - Room 1: the plates face each other. Just stand on yours.
   - Room 2: its plate is one step off; a pillar on its side holds it back so you can get out of step. The Glass
     Duo Sil and Vera (Lv 32, double: Sub-Zero, Scorpion, Dante, Vergil) wait here.
   - Room 3: pillars in pairs, so walking never helps. Face the glass and use **STILL**: your Reflection holds for 6
     seconds while you walk to your plate.
   Facing the glass also offers **MATCH** (your Reflection steps back across from you), and stepping into a gateway
   matches it too, so you can't get stuck. The north gate opens on:
7. **The Warden's Pool** (`mirror_grove_pool`, 22 x 18, `tools/make_mirror_pool.py`). A round black pool under the
   silver trees, an old lantern altar at the north edge, and the **Lantern Warden** beside it (Lv 34, a double battle,
   `lantern_warden`; background `warden_pool`, music `lantern_warden_battle`, sheet drawn by
   `tools/make_lantern_warden.py` until the owner's art is in):
   - Its **Reflection** fights beside it: a glass copy of your lead hero (same hero and moves, two levels lower, 70%
     HP, 85% attack, drawn pale blue). When it falls, a second Reflection steps in, drawn from whoever leads your team
     at that moment. After that, no more (`scripts/battle/lantern_reflection.gd`).
   - **Lantern Draw**, every 4th turn, warned the turn before: it pulls the light out of one of your heroes. Their
     ULTIMATE charge is gone and the Warden heals 10%, unless that hero GUARDs.
   - **Cracked glass** at half HP: its Speed goes up, and Lantern Draw comes every 3rd turn (`charge_every_hurt`).
   - Beating it (`lantern_warden_defeated`) wakes the **Soul Stone** and teaches **GLOW**: in the Fog Maze your lamp
     never runs down again. The after-battle scene (`LanternScenes.warden_after`): its mirror face cracks, the stolen
     lights fly home, the Stone's light comes to you, and the hooded writer's last sketch shows on the altar (an iron
     gate).
8. **Lanternwick relit** (`lw_relit`). Walk back into town and every lantern lights at once; Granny Oona remembers
   her mother's song, and Marisol points north up the river to the sparks at **Ironmouth**: the Chapter 5 hook and
   the end of Chapter 4's story. Lanternwick's music becomes `lanternwick_relit` (once the owner's track is in).

## Side content

- **STILL spots in old places.** The Gear Hall's pendulum (Stopped Tower) swings once time runs again
  (`clock_warden_defeated`); STILL holds it, and you can step onto the hatch it was covering: a Revive Shard, and a
  drop back down to the Clockspire plaza. Kogane's water wheel: STILL stops it, you walk across its paddles to a cave
  mouth, and the **Wheel Cave** has a Star Salve and a rare wild spot (Kakashi, Itachi, Rock Lee, now and then
  Minato, Lv 24 to 27). On the Windline Cable Trail, STILL holds the windmill's vanes and frees a ledge with a Power
  Tonic. All three are made by `tools/add_chapter4_still_spots.py` and `tools/make_stopped_tower.py`.
- **GLOW spots.** Spirit lanterns stand by the way into the Fog Maze and the Mirror Hall. Shine GLOW on one and it
  lights orange, and the Rift can take you straight there from then on (the world map place's `rift_needs` flag;
  the Mirror Hall is its own Rift stop). In the Kogane shrine, GLOW lights the six carved circles on the offering
  box in the Stones' colours and a drawer slides out with a **Soul Charm** (clears burn, stun or sleep).
- **The Lantern Festival.** Once Lanternwick is relit, every 7th day after dark (`LanternScenes.festival_check`, flag
  `lw_festival_night`): bunting over the square and lanterns floating on the water in Lanternwick and down Kogane's
  river, the festival song (`lantern_festival`, plays once the owner's track is in), and the **Festival Dancers Lumi
  and Lea** in the square, a Lv 28 double battle. Granny Oona tells you about it.

## Still to build (order from the plan)

The Sunken Chapel and Swamp Thing's trust test; the nine new heroes (Flick, Swamp Thing, Constantine,
Ichigo, Link, Raven, Zatanna, Rengoku, Aizen), with Flick and Constantine joining after the Warden and Aizen
waiting in the Mirror Hall; the festival's boat race and Rengoku (wait on his art); music and sounds.

## Balance

`tests/chapter4_balance.gd` (in the full check). The plan's usual team at the Warden (starter Lv 30, a tank Lv 30,
three heroes Lv 27 to 28; Kratos stands in for Swamp Thing until his art is in) wins 70% (Iron Man) to 100%
(Captain America, Thor); a team two levels higher wins 90% or more. Trainers were set against the team you'd have at
each point: Ottilie Lv 25 (optional), Jun Lv 27, Ivo Lv 28, the Glass Duo Lv 28 (double). The Warden itself is
Soul with 235 base HP: Soul hits Iron Man's Mind side hard, which is why his team finds it hardest.

## How the pieces work

- Scenes: `scripts/story/lantern_scenes.gd` (the Mire Path's first look, Lanternwick at dusk).
- STILL: `scripts/overworld/still_things.gd`, map field `still_things`. Fog: `scripts/overworld/mire_fog.gd`, map field
  `fog`. Art: `tools/chapter4_kit.py`, `tools/make_mire_path.py`, `tools/add_chapter4_cave.py`, `tools/make_lanternwick.py`,
  `tools/make_lanternwick_rooms.py`, `tools/make_lantern_lagoon.py`. Flick's and the lost lights' walk sheets
  (`assets/overworld/people/flick.png`, `lost_light.png`) are drawn by the kit too. Words:
  `data/story/chapter4_dialogue.json`. Rules and reasons: IMPLEMENTATION_DECISIONS "Chapter 4 start".
- Stand-ins until the owner's assets are in: battle backdrop `deep_forest` for the Mire Path; music `mire_path`
  falls back to `windline_ridge`; Lanternwick's backdrop is `town_night` and its music `lanternwick` falls back to
  `town`. The houses, boats and the Lantern Tree are drawn in code by the Chapter 4 kit until the owner's Gemini
  buildings are in. Everyone uses an existing walk sprite.

## Test

`tests/chapter4_test.gd`: the maps load and join up (with STEP and STILL), the gate blocks without STILL, STILL frees
it and waits for you to step off, the fog's cycle and reach, the cave gap and its sketch, the walk down the Drowned
Stair, Moss, the Journal from Chapter 3 into Chapter 4, the world map places; Lanternwick joins up, every door opens
its room and leads back, the Lantern Tree's six lights, the fog wall, the arrival scene, Oona's quest and the clinic;
the lagoon joins up and each light needs its own trick (walk, STEP, STILL), the ferry both ways, Flick, a light picked
up, STILL on the lily raft, Jun waiting for your lights, and the Journal through to the Mirror Grove.
