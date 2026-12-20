# New normal moves, Transform forms and the Transform lesson

## New normal moves

Every Story hero (the first 18 and the 34 newer ones) has **two new FIGHT moves** on top of its first four:
the first at **Lv 3**, the second at **Lv 8**. They are normal moves with normal PP (15 and 10), power 44 and
54, some with a chance to stun, burn or change a stat. Their Stones come only from the hero's own Stone and the
Stones its first four moves already use, so nobody gains new super effective coverage and every balance test
stays in its band (the generator moves a Stone that doesn't fit; the animation and name stay). The FIGHT
menu now shows up to six moves in three slimmer rows (`BattleScreen._show_fight`, `_item_slot`).

They live in `data/moves/hero_new_moves.json`, written by `tools/make_hero_new_moves.py` (edit the table
there and run it). `ContentDB._merge_new_moves` adds them to each hero's move list: the first four keep their
order, and a new move goes in front of the first old move learned later than it. The Arena look-alikes (Miles,
2099, Arkham Batman) learn the same two as their base hero. Shinobi fighters keep their own moves.

### How they move

Each new move has a `stage` recipe, and `scripts/ui/move_choreo.gd` plays it in the real battle screen,
drawn in code, with the same beats as the other attacks (wind-up, travel, hit, reaction, recovery):

| chor | What happens |
|---|---|
| combo | runs (or blinks) in and lands several quick blows, the last one is the hit |
| uppercut | crouches under the foe and launches it up; the hit lands when it comes down |
| dash_through | streaks through the foe and stops behind it; the cut opens a beat later |
| ground_wave | stamps; a line of rock, spikes or fire runs along the ground to the foe |
| volley | throws or fires one to five shots in a fan (discs, rocks, spears, bullets, orbs, stars) |
| eruption | a glowing mark under the foe, then a column of fire, ice or cuts bursts up |
| bolt | the sky dims and one to three bolts strike the foe |
| vortex | a small orb flies over and opens into a spinning storm round the foe |
| grab_slam | grabs (or hooks with a rope, chain or web) the foe, lifts it overhead and slams it |
| beam_sweep | a beam sweeps down across the foe |
| rain | jumps up and rains bullets, drones or bolts on the foe |
| bind | rings, chains, ropes, ice or shadow hands wrap the foe and squeeze |
| spin_dash | spins through the foe and back, hitting on each pass |
| dive | leaps out of the top of the screen and lands on the foe |
| burst | steps in and a palm strike blooms into light |

Recipe keys: `chor`, `c1` (main colour), `c2` (core colour), `hits`, `shape`, `motion` (`blink` for combos).
Reduced Motion keeps the small lunge, as for every staged attack. Low effects draws fewer particles.

## Transform forms

Every Transform (18 heroes) now has, in `hero_transforms` of the same file:

- **Form stats**: stat changes the moment it transforms (Flash SPD +2, Armoured Batman DEF +2 / SPD -1, ...),
  on top of ATK x1.5. They show in the SPECIAL menu.
- **A power-up scene**: energy spirals in, the hero lifts and glows, then the form bursts out with its own
  colours and title ("WORLDBREAKER!").
- **An aura** for the rest of the battle (lightning, gamma flames, stars, glyph circle, jets, ...), drawn
  behind and over the hero (`BattleScreen._draw_auras`, `MoveChoreo.draw_aura`).

The eight forms whose art is close to the base art (Captain America, Edward Elric, Flash, Batman, Black Widow,
Deadpool, Boba Fett, Hulk) also **power up one move** while transformed (Quick Hit becomes Lightning Toss,
Boulder Hurl becomes Slab Hurl, ...). The FIGHT menu shows the new name; it spends the old move's uses
(`ContentDB.form_move`, `BattleEngine._use_move`).

## The Transform lesson

Jun's first fight on the Route 1 fork teaches Transform (`RivalScenes.approach` passes `tutorial: transform`):

1. His shard flares and your gauntlet answers; a tip says to open SPECIAL and pick TRANSFORM.
2. The cursor starts on SPECIAL, then on TRANSFORM, with a bouncing gold arrow (`_coaching_transform`).
3. This first Transform is free. Afterwards the tips explain the form's stats and the normal cost.
4. If you haven't transformed after two turns, a reminder.
5. Win or lose, `transform_unlocked` is set, so TRANSFORM stays in SPECIAL from then on
   (before, it unlocked after the Ink Warden).

## Checking

- Test: `tests/hero_new_moves_test.gd` (in `tools/check_everything.py`): data rules, form rules, the lesson,
  every choreography on the real screen, a Transform on screen and the lesson's coaching.
- Recording: `xvfb-run -a godot --path . --write-movie /tmp/x.avi --fixed-fps 30 -s tools/new_moves_capture.gd -- hulk dummy transform gamma_uppercut`
