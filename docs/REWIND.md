# REWIND

The Clock Warden's power. Beat the Warden in Clockspire (Chapter 3) and the Time Stone wakes; from then on every
story battle has **SPECIAL > REWIND**.

- **Once per battle.** It winds the whole field back to the start of the last turn: HP, PP, SPECIAL MOVES, the
  ULTIMATE meter, status, stat changes, items used, Stones used, TEAM-UP and SCAN, the enemy's boss phases. Then you
  choose again on the same turn.
- **Free action:** the opponent doesn't move when you rewind.
- **Same luck:** the dice go back too, so the same move lands the same way. Use it to try a different plan.
- **After a knock-out:** the "who will you send out next?" screen has a **REWIND the last turn** button, which brings
  the fallen hero back.
- **Where:** wild, trainer, boss and 2v2 battles, the hidden Creator boss included (his UNDO is his own; yours is
  separate). Not in training, not in Valgrim's storm lesson, and not after a battle has ended.
- **Look and sound:** `scripts/ui/rewind_fx.gd` (a cold wash, tape bands sliding up, a big clock whose hands run
  backwards, gears and sparks pulled anticlockwise, a soft flash when time settles; Reduced Motion plays a short calm
  version) and `assets/sfx/time_rewind.wav` (ElevenLabs, see `ASSET_SOURCES.md`). No voice lines.

Code: `BattleEngine.rewind_offered / rewind_problem / use_rewind`, `BattleState.restore`, `Fighter.copy_from`,
`battle_screen._do_rewind / _rewind_time / _rewind_display`, `Progression.battle_options`.
Test: `tests/rewind_test.gd`.
