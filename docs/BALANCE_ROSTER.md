# Roster balance (December 2026)

How every hero compares 1 on 1, and the small stat changes made from it. Run it again with
`"$G" --headless --path . -s res://tests/balance_roster.gd` (about 15 seconds; `SEEDS=6 LEVELS=15,30,45` for the
thorough version used below, about 30 seconds).

## How it was measured

All 63 heroes you can use (the 18 originals, the 34 new heroes, the 8 Shinobi, Batman (Arkham) and the two Spider
looks; preview-only fighters left out) fought every other hero, both ways round: once as your fighter (best-damage
autopilot, ULTIMATE when the meter is full, a SPECIAL MOVE when it hits hardest) and once as the wild hero with the real enemy AI. 6 seeds a pairing at
levels 15, 30 and 45: 70,308 battles, plus 14,136 more for the TRANSFORM study. A hero's score is the average of its
two win rates, so 50 is the middle of the pack.

## What it found

- **Score spread before:** 34.9 (Saitama, Lv15) to 66.4 (Scorpion, Lv30). Scorpion, Lara Croft and Sukuna were on top
  at every level; Loki, Goku, Saitama, Deadpool and Hulk at the bottom.
- **Why the top three won:** two or three move Stones (coverage), and Scorpion's and Lara's priority moves. Fights at
  these levels last 2 to 3 turns, so going first and hitting a weakness decide most of them.
- **Reality heroes sit low as a group** (Loki, Akuma, Saitama, Deadpool, Bane, Edward): the roster has many Power and
  Space heroes, which resist Reality. That is the roster's mix, not one hero's numbers.
- **TRANSFORM on the first turn always loses** in a 1 on 1: every one of the 19 heroes that can transform won 7 to 26
  points less often (Gojo -26, Kratos -17). It costs a turn and 20% HP, and a fight is over before the x1.5 pays back.
- **The ULTIMATE meter almost never filled:** at 10 per hit (100 to fire) no 1 on 1 fight reached it, and the bot
  that played from the title screen to the end of Chapter 3 had a full meter once in about 50 battles. The owner chose
  25 per hit (2026-12-20): the same bot run now fires 17 ULTIMATEs in 50 battles, 2 of them in the Clock Warden fight.
- **22 moves are never the better pick** because another move of the same hero, with the same Stone and learned no
  later, hits at least as hard (listed by the test, for example Sukuna's Cleave under Dismantle). They still matter
  for the levels before the better move, so none were changed.

## What changed (data/characters, base stats)

| Hero | Change | Why |
| --- | --- | --- |
| Scorpion | ATK 13 -> 12 | top at every level |
| Sukuna | ATK 14 -> 13 | top 3 |
| Lara Croft | SPD 14 -> 12 | top 3; her priority shot already lets her go first |
| Goku | ATK 13 -> 14 | bottom 3 |
| Loki | ATK 12 -> 13 | bottom at Lv30 and 45 |
| Deadpool | ATK 13 -> 14 | bottom 5 |
| Aerith Gainsborough | ATK 11 -> 12 | bottom 5 |
| Hulk | SPD 8 -> 9 | last at Lv15 |
| Gon | ATK 13 -> 14 | bottom 10 |
| Tanjiro | ATK 12 -> 13 | bottom 10 |
| Saitama | DEF 11 -> 12 | last at Lv15 |
| Akuma | DEF 10 -> 11 | worst as the wild hero (his finisher misses 15%) |

**After:** 37.8 to 61.4 without SPECIAL MOVES. With the SPECIAL MOVES that arrived the same night (the sim uses one
when it hits harder than any other move) the spread is 41.8 to 60.2, Scorpion still on top and Akuma at the bottom. The three Spider looks (Spider-Man, Miles, 2099) are now the lowest at about 38. Raising
Spider-Man's ATK pushed Rook's Skysteps fight under its Chapter 2 band (he uses Spider-Man), so that was left out, as
was a Boba Fett change that did the same to the Lamplighter Twins.

The Chapter 1 to 3 fight tests still pass. The Lamplighter Twins fight (iron_man team) went from 48% to 45% wins, the
bottom of its 45-100% band, because the twins use Loki.

## TRANSFORM no longer costs a turn (2026-12-22)

From the outside review: TRANSFORM is now picked together with a move (SPECIAL > TRANSFORM, then the move), so the
new form attacks in the same turn. The HP cost (20%), the x1.5 attack and once per battle are unchanged. Friend
battles work the same way. Training keeps its free form switch.

TRANSFORM on turn 1 vs never (level 30, 6 seeds, the study at the end of `tests/balance_roster.gd`):

| | average | lowest | highest |
| --- | --- | --- | --- |
| Before (transforming takes the turn) | +0.7 | -5.1 (Spider-Man) | +11.8 (Edward) |
| Now (transform + move) | +10.5 | -1.3 (Batman Arkham) | +35.5 (Edward) |

`TRANSFORM_ALONE=1` runs the old way for comparison. Costs of 25 / 30 / 35% were tried: average +8.1 / +6.0 / +3.3,
but the biggest gains barely move (Edward +32 / +31 / +26, Thor +29 / +27 / +19) while the weakest forms go
negative, so the cost stayed at 20%.

## Open (owner's call)

- Edward (+35), Thor (+30) and Captain America (+24) gain the most from TRANSFORM now: their forms add stat stages
  (Thor's +1 SPD lets him go first the same turn). Softening those form perks is the lever if they feel too strong.
