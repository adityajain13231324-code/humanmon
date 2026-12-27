# Chapter 5: Iron and Sparks

Built on `main` from 2026-12-27, from the owner's ask "work on the next chapters, 5 and 6, make them in ur own way"
(plan: Claude Doc "HUMANMON Chapters 5 and 6 plan"). The Power Stone, the scrap town of Ironmouth, Hulk, the Iron
Warden and SMASH. Levels 33 to 44.

## The story in one breath

After Lanternwick is relit, Marisol rows you up the river to **Scrap Canyon**. North of it is **Ironmouth**, a town of
builders whose foundry lit itself the night the star fell. People there forget heroes' names halfway through a
sentence. Foreman Dagny won't open the **Dead Foundry** "for a hero" until someone calms the green giant smashing the
scrapyard. Big Lou's crane swings you over the wall; you win **Hulk's** trust; Dagny gives you the key; Jun waits at
the gate. Inside, belts carry you north, STILL holds a stamping press and STEP takes you over molten ink to the
**Iron Warden**. Beat it: the Power Stone wakes (SMASH), the furnace goes quiet, Ironmouth remembers, and a book
falls out of the cooling slag: Ms. Reed's missing library book, which starts Chapter 6.

## Maps

1. **Scrap Canyon** (`scrap_canyon`, 48 x 40). Marisol's ferry lands at the south beach (`from_ferry`). The
   **magnet field** (rows 20 to 24) pulls you west and then south, back off the field, except on two lanes: the north
   lane (x 29) carries you across, the south lane (x 33) carries you back. Scrap weeds with wild heroes (Lv 33 to 36).
   Trainers: Welder Nia, Scrapper Duke, the Rivet Twins (double), all Lv 35. Three cracked rocks for SMASH later
   (a nook, the robot graveyard, the landing). A kid who swears a robot statue blinked.
2. **Ironmouth** (`ironmouth`, 48 x 40). Pokemon Center (Nurse Brigid), Mart (Otto), Sprocket's garage, the Yard
   Office (Dagny, talk across her desk), two shut homes, a warehouse. The **scrapyard** is a ring of crate walls you
   only reach by **Big Lou's crane** (talk event `ferry`, sound `ch5_crane`). Hulk (trust test, Lv 44, joins at 36)
   stands inside, with a Yard Salve. The **foundry gate** (north) is shut (overlay with `blocks`) until Dagny opens it
   (`im_gate_open`); then Jun (Lv 33, 4 heroes) waits in front of it and leaves after the fight.
3. **The Dead Foundry** (`dead_foundry`, 40 x 32). The casting hall, a walkway, then eight rows of **conveyor belts**
   that push you south. Three lanes run north: the west and middle lanes carry you to the gap in the north wall, the
   east lane is a dead end with an Ether. The **stamping press** blocks the corridor until STILL holds it; then a
   **molten channel** you cross with STEP, and stairs up. A SMASH junk pile hides a Revive. Smelter Blots (double,
   Lv 37) and Scrap Knight Valdis (Lv 36). The belts stop for good once the Warden falls.
4. **The Crucible** (`foundry_crucible`, 22 x 18). The Iron Warden (Lv 44). After it falls, the hooded writer's ink
   sketch shows on the platform.

## The Iron Warden

- Power Stone boss, 3 **armour plates**. While it has plates every hit does half damage. A hit by a Power move, a
  Power hero, a super-effective hit or an ultimate cracks one plate off (sound `ch5_plate`). One tip the first time a
  plain hit bounces.
- **Molten Pour** (charged): every 4th turn, every 3rd once it glows red-hot at half HP (+1 speed). GUARD it.
- Beating it wakes the Power Stone and teaches **SMASH**: face a cracked rock or a junk pile and press; it breaks for
  good (`smashed_<id>`).

## After the Warden

Back in Ironmouth (`foundry_cooled`): the furnace is quiet, a worker remembers Hulk's name, Dagny says a line, and
"THE WAITING STONES", Ms. Reed's book, falls out of the slag (`reed_book_found`). The Journal's last step sends you
home to the Hopewell Library (Chapter 6).

## Balance (`tests/chapter5_balance.gd`, 40 seeds each)

Arriving team (starter 33, Kratos 33, three at 30 to 31) beats the canyon trainers 50 to 100%. Hulk's trust test is
gentle on purpose. Jun at the gate (Lv 33) 60 to 98% with the starter at 36 and Hulk. The usual Warden team (starter
38, Hulk 37, three at 34 to 36) wins nearly always; a rushed team (starter 35) wins 0 to 58%.

## Tests

- `tests/chapter5_test.gd`: maps, people and signs, warps, pickups, slides, the crane, Dagny's key and the gate,
  the belts, STILL and STEP in the foundry, the Warden's plates, the after scene, the Journal and Town Map.
- `tests/chapter5_balance.gd`: the Warden's rules and every Chapter 5 fight inside a wide win band.

## Art and sound

All maps, tiles, props, the Iron Warden's sheet and the battle backgrounds are drawn in code (`tools/chapter5_kit.py`,
`tools/make_*.py`, `tools/make_wardens_ch5_6.py`). The plan doc lists Gemini prompts (G50 onwards) for nicer
replacements and music. Sounds (`assets/sfx/chapter5/`, `chapter6/`) are ElevenLabs takes on the owner's account.

## Polish (Dec 27 2026)

A painted chapter card opens the chapter, the Iron Warden rises out of the crucible the first time you step in, its
name splash matches the other Wardens', and every map has its own ElevenLabs song and place sound (Ironmouth gets a
softer song after the furnace cools). The Foundry and Crucible are covered places now (no sky or weather, a hot dim
light and rising embers), Ironmouth has smokestacks with smoke, pipe runs, ore carts and oil puddles, and footsteps
match the ground. See "Chapters 5 and 6 polish" in docs/IMPLEMENTATION_DECISIONS.md.
