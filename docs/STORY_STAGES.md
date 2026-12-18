# Story stages: people who move and say new things as the story goes on

Added 2026-12-18 (Claude, branch `claude/story-stages`). Owner's request: Professor Hale and the other important
people should not say the same thing all game, and people should not stand in one spot forever.

## What a player sees

- **Professor Hale** has a new talk for every big moment of Chapter 1: your first win, Goku, Jun, Spider-Man, the
  Ink Warden, Kratos and the Pagoda. He also moves: by the table, then at his whiteboard, then at the telescope. After
  Kratos joins, he goes out to the six pedestals on Route 1 to take readings, and Remy minds the lab. After the
  Pagoda he is back in the lab, with news about the ropeway.
- **Mom** has a line for each milestone (she still lets you rest every time). She watches the TV after the cave, and
  waits at the table after the Pagoda.
- **Hopewell:** Grandpa Joe moves to the fountain, then strolls by the Mart. Lily comes up to watch the meadow, then
  goes back to the beach and walks about. Mrs. Bell starts her morning walks. Toby leaves the comic shop to do "hero
  training" laps of the plaza, then goes back to draw a comic about you. Ranger Kim patrols, the mayor paces, and
  Grandpa Ike moves to the window seat.
- **Kogane:** Kenta (rail worker) and the north rail hint at Chapter 3 (the Clockspire road). Traveller Nao moves
  about, then leaves for Windline Ridge to wait for the ropeway. Jun turns up at the broken north rail after the Ink
  Warden, then heads for the sky. The monk waits by the Pagoda door, the painter paints the lit Pagoda, and the kids
  and the runner move about.
- **Windline Ridge:** after the Pagoda, Tetsu says the anchors passed but there is ink coiled on the cable. That is
  the hook into Chapter 2.
- 147 new lines for 43 people in all. No old line was changed or removed: new lines come first and only show once their story
  point has happened, so the old lines are still what you hear before that.

## How it works (for whoever edits the maps)

A person in a map file (`data/maps/<map>.json`, `"npcs"`) can have `"stages"`:

```json
"stages": [
  {"if": ["first_win"], "x": 24, "y": 20, "facing": "right", "move": "look"},
  {"if": ["sable_ink_warden_defeated"], "x": 36, "y": 30, "facing": "down", "move": "wander", "radius": 1},
  {"if": ["kratos_joined", "!pagoda_cleared"], "move": "hidden"}
]
```

- Stages are in story order. **The last stage whose conditions all hold wins.** Conditions work like dialogue:
  `"flag"` or `"!flag"`.
- A stage can change `x`, `y`, `facing`, `move` (`still`, `look`, `wander`, `hidden`) and `radius`. Anything it
  doesn't mention stays as it was. `"move": "hidden"` takes the person off this map.
- A stage replaces the older `after_flag` step aside.
- The same person can be on two maps (Hale is in `lab.json` and `route1.json`, Toby in `comics.json` and
  `hopewell_town.json`). Give the second copy `"move": "hidden"` and a stage that shows it, and hide the first copy at
  the same moment.
- Code: `OverworldScreen.npc_for_story()` in `scripts/overworld/overworld_screen.gd`.

Dialogue stays in `data/story/*_dialogue.json`. The first `talk` entry whose `if` matches is said, so new lines for
later in the story go at the top, newest story point first. Keep `event` (heal, nurse_heal) on new entries for people
who heal you, and keep one-time entries (Mom's welcome, the Mart gift, Ayame's rubbing) ahead of them.

## The check

`tests/story_stages_test.gd` (also in `Check-Everything.bat`) goes through every map at every point of Chapter 1 and
checks that people stand on walkable tiles you can reach, never on each other, a door, an exit or an arrival spot,
that wanderers can't walk onto one, that everyone has something to say, and that the healers, Mom's welcome, the Mart
gift and Ayame's rubbing still work. `tests/every_scene_test.gd` now also visits the late-story positions.
