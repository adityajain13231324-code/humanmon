# SPECIAL MOVES

Every hero has 2 or 3 deadly signature attacks under **SPECIAL > SPECIAL MOVES** in battle, next to Transform.

- **1 PP each, so once per battle.** PP comes back at the start of every battle. Items that refill uses don't refill
  them.
- **Unlocks:** the first at Lv 12, the second at Lv 24, the third at Lv 36 (`ContentDB.ART_LEVELS`). Locked ones show
  their level in the menu.
- **Power:** 130, 160 and 190. At the same level that is roughly half, two thirds and most of a foe's HP: about twice
  the best normal move, but not a sure knockout at full HP.
- Only your heroes use them; wild heroes and trainers don't.

## The cinematics

`scripts/ui/special_art_fx.gd` draws every special in code, in the style of Valgrim's supers: the screen darkens, a
title card slides in, a long wind-up, the hit, and an aftermath. 5 to 7.5 seconds each; Reduced Motion plays a short
calm version with no flashes or shaking. Ten styles:

| Style | What happens |
|---|---|
| beam | a charge in the hands, then a huge beam across the field and a blast |
| barrage | the hero vanishes and hits from every side, faster and faster, then one big blow |
| meteor | a giant sphere (or rock, `shape: rock`) grows in the sky and falls on the foe |
| slash | the screen goes dark, cuts appear everywhere, then the world shatters |
| domain | a world of its own swallows the field (`shape`: void, shrine, eye, clock, bloom), then closes on the foe |
| pillar | the ground cracks to the foe, smaller pillars rise, then a giant one (`shape: spikes` for ice or stone) |
| vortex | a spinning disc (`shape: shuriken` for blades) flies at the foe and swells into a storm |
| summon | a giant warrior (`shape: sword` for a blade) or a dragon (`shape: dragon`) rises behind the hero and strikes |
| rush | the hero charges up and streaks through the foe three times, then the last blow |
| rain | a ring of projectiles fills the sky over the foe and they all come down |

Each special also picks colours (`c1` main, `c2` hot core, `c3` accent, `sky`) and a particle `motif`.

## Changing them

Edit the table in `tools/make_hero_specials.py` and run `python tools/make_hero_specials.py`; it writes
`data/moves/hero_specials.json`. To see one in the real battle screen:

    xvfb-run -a godot --path . --write-movie /tmp/x.avi --fixed-fps 30 -s tools/special_capture.gd -- goku 1

Test: `tests/hero_specials_test.gd` (in `tools/check_everything.py`).
