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
   - **Lanternwick's west gate:** shut for now (sign). This is the edge of the story so far.

## Still to build (order from the plan)

Lanternwick and its 7 rooms and 8 people; the Lantern Lagoon (night ferry, lost lights, Flick, Jun's memory and rival
battle 4); the Sunken Chapel and Swamp Thing's trust test; the nine new heroes (Flick, Swamp Thing, Constantine,
Ichigo, Link, Raven, Zatanna, Rengoku, Aizen); the Mirror Grove (Fog Maze, Mirror Hall, Warden's Pool); the Lantern
Warden (double battle with a Reflection of your lead, Lantern Draw) and GLOW; the relighting and the Chapter 5 hook;
side quests, STILL and GLOW spots in old places, the Lantern Festival; music and sounds; `tests/chapter4_balance.gd`.

## How the pieces work

- STILL: `scripts/overworld/still_things.gd`, map field `still_things`. Fog: `scripts/overworld/mire_fog.gd`, map field
  `fog`. Art: `tools/chapter4_kit.py`, `tools/make_mire_path.py`, `tools/add_chapter4_cave.py`. Words:
  `data/story/chapter4_dialogue.json`. Rules and reasons: IMPLEMENTATION_DECISIONS "Chapter 4 start".
- Stand-ins until the owner's assets are in: battle backdrop `deep_forest` for the Mire Path; music `mire_path`
  falls back to `windline_ridge`; Moss, Tam, Ottilie and the kid use existing walk sprites.

## Test

`tests/chapter4_test.gd`: the maps load and join up (with STEP and STILL), the gate blocks without STILL, STILL frees
it and waits for you to step off, the fog's cycle and reach, the cave gap and its sketch, the walk down the Drowned
Stair, Moss, the Journal from Chapter 3 into Chapter 4, the world map place.
