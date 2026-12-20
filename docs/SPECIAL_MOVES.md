# SPECIAL MOVES

Every hero has 2 or 3 deadly signature attacks under **SPECIAL > SPECIAL MOVES** in battle, next to Transform.

- **1 PP each, so once per battle.** PP comes back at the start of every battle. Items that refill uses don't refill
  them.
- **Unlocks:** the first at Lv 8, the second at Lv 14, the third at Lv 26 (`ContentDB.ART_LEVELS`). Locked ones show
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
| cyclone | the hero fires wires and spins around the foe faster and faster in a storm of blades, rises, everything freezes, then one diving cross-cut (9.4 s; Levi's Ackerman Cyclone) |

Each special also picks colours (`c1` main, `c2` hot core, `c3` accent, `sky`) and a particle `motif`.

## Sounds

Every special has sound in sync with its animation: a title sting, a charge, the style's own sounds (beam roar, blade
slices, a meteor falling, pillars bursting, a spinning disc, a giant rising, comet passes, a volley), an element layer
picked from the motif (fire, ice, lightning, water, wind or magic) and a big impact. They are in `assets/sfx/special/`.
All 31 are realistic ElevenLabs sound effects (Starter plan, so commercial use is fine), cut to start on the sound and
levelled by `tools/import_special_sfx.py RAW_DIR`. Hits sit louder than the charge and ambience beds. If a raw take is
ever missing, `tools/make_special_sfx.py` makes a code-made fallback with the same name (run it first, then the import).

Levi's third special, Ackerman Cyclone, has power 200 (the highest a move can have). At the same level it takes about
80 to 85% of a foe's HP, and a critical hit knocks it out.

## Changing them

Edit the table in `tools/make_hero_specials.py` and run `python tools/make_hero_specials.py`; it writes
`data/moves/hero_specials.json`. To see one in the real battle screen:

    xvfb-run -a godot --path . --write-movie /tmp/x.avi --fixed-fps 30 -s tools/special_capture.gd -- goku 1

Test: `tests/hero_specials_test.gd` (in `tools/check_everything.py`).
