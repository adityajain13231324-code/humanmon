# The hidden boss: the Creator

Built on the `expansion` branch (2026-12-20). A secret post-game fight against the one who drew the world, voiced by
the game's owner.

## Who he is

The lore says the star was a chip off the wall that keeps stories apart from the real world. The Creator is on the
other side of that wall: the one holding the pen. He sits at a desk in **the Margin**, the edge of the page outside
the drawn world, and he has watched every step you took.

- **On the map, the Creator:** a tall figure in a hooded coat stitched from sketch pages, a gold pen as tall as he is,
  two gold points of light under the hood. He is the trainer in his fight.
- **The mirror match:** when the fight starts, he draws an ink copy of your team exactly as it is right then: the same
  heroes, levels, stats, moves, SPECIAL moves, 1 PP specials and ULTIMATE, and the same healing items as your bag. He
  plays them better than any trainer (`scripts/battle/creator_mirror.gd`): he finishes a hero he can knock out, saves
  his 1 PP specials for the moment they count, uses ULTIMATE when it's charged, GUARDs yours, switches out of a hit he
  can't survive (twice at most) and always sends in his best answer to your hero.
- **His own pen:** while his copies fight, every 5th turn he inks a **Final Draft** over your hero: 20% of its max HP,
  halved by GUARD, and it always leaves 1 HP. The battle warns you the turn before.
- **The void form:** when his last copy falls, he steps in himself. A gaunt silhouette of pure ink with a white
  sketch line round him, wild ink hair, red eyes leaking red ink, a crooked red grin, red cracks across his chest, a
  black quill-blade with a red nib and burning pages circling him. He takes **your in-game name** (Adi when there is
  none). Mind Stone, 10 levels below your best hero but with a boss's body. Every 4th turn he writes **The End**
  (GUARD), every 5th turn he presses **UNDO** (the damage you did that turn is undone; warned the turn before). His
  pages spin faster at half HP (Speed up) and at a quarter his red eyes lock onto you (Attack up).
- Before the fight he heals your team, so his full-strength copies meet a full-strength team.

## How to find him

1. Beat every boss in the story so far: the Clock Warden, the Warden Echoes, the Pagoda Trial and Collector Viktor
   (`CreatorScenes.UNLOCK_FLAGS`).
2. The Journal shows a new side quest, **The Last Page**: "Your game console at home is on by itself."
3. Go home to your bedroom and use the console. PRESS START.
4. You step into the Margin: a desk with two monitors, a cork board, an overflowing bin, half-drawn places on the
   floor, paper scraps drifting through the lamp light and a low room hum with a clock and turning pages.
5. Talk to him. He speaks, then asks if you're ready (YES / NOT YET).
6. Win: he gives you 3 Revive Shards, 2 Star Salves, 2 Power Tonics and G1000, and stays at his desk. The HOME screen
   at the bottom takes you back to your room. Lose and you wake up at home, like any other loss.

## Balance

From `tests/creator_boss_test.gd` (40 seeds a row, 3 Small Potions, 2026-12-20). It's a mirror match, so the level
of your team matters little: how you play does. "Smart" GUARDs the warned Final Draft and UNDO turns, uses ULTIMATE
and picks good matchups; "autopilot" is the game's plain auto-battle.

| Team | Smart | Autopilot |
|---|---|---|
| Six heroes, Lv 29 to 30 | 55% | 0% |
| Five heroes, Lv 25 to 28 | 23% | 0% |
| Three heroes, Lv 24 to 25 | 25% | 3% |

So he is the hardest fight in the game and can't be beaten by mashing, but good play wins. Tune him in
`CreatorMirror` (`HAND_PCT`, `HAND_EVERY`, `VOID_LEVELS_ABOVE`).

## His voice

15 lines, cold and short, spoken by a voice designed in ElevenLabs ("HUMANMON The Creator", picked by the owner on
Dec 21 2026; one take per line on the owner's Starter plan, flow "HUMANMON villain voices"), cut into
`assets/voice/creator/<id>.ogg` by `tools/import_villain_voices.py` (trim, a little more low end, gentle compression,
the same loudness). The words always show on screen too.

| File name | Line | When it plays |
|---|---|---|
| `creator_intro_1` | You shouldn't be here. | he stops drawing and turns round. |
| `creator_intro_2` | Everything you are, I wrote. | he lifts the gold pen. |
| `creator_not_yet` | Run. I'll be waiting. | You answer NOT YET. |
| `creator_battle_start` | Your team. My ink. | his first ink copy of your team steps out. |
| `creator_charge` | Kneel. | he lifts his pen (a Final Draft next turn). |
| `creator_final_draft` | Final draft. | his pen comes down on your hero. |
| `creator_erased` | Erased. | one of your heroes is knocked out (first three times). |
| `creator_phase_1` | You're only delaying it. | half his copies are down. |
| `creator_unmask` | Enough. I'll end this myself. | his last copy falls and the void form steps in. |
| `creator_undo_warn` | Nothing you do is permanent. | he reaches for UNDO (next turn's damage is undone). |
| `creator_undo` | Undone. | UNDO wipes your damage. |
| `creator_end_charge` | This is where your story ends. | he charges The End. |
| `creator_win` | Back to nothing. | your whole team is down. |
| `creator_defeat` | Impossible. | you knock out the void form. |
| `creator_after` | Then write your own ending. | After you beat him, and when you talk to him again. |

The words are in `data/story/creator_voice.json`; change a line there and make a new take to match.

### Changing a recording

- In the game: replace the file in `assets/voice/creator/` with the same name (`.ogg`, `.wav` or `.mp3`), for example
  `assets/voice/creator/creator_intro_1.ogg`. Godot imports it the next time the project opens.
- To try one quickly without re-importing: drop it into the game's user folder under `voice/creator/`
  (on Windows `%APPDATA%\Godot\app_userdata\HUMANMON\voice\creator\`).
- A line with no recording still shows its words, so a half-recorded set works fine.

## Music

The Margin plays `the_margin` (falls back to the Grand Library song) over its own room loop
(`assets/ambience/the_margin.wav`, from `tools/make_margin_ambience.py`), and his fight plays `creator_battle` (falls
back to the Clock Warden's battle). Prompts to paste into Gemini or Flow:

- **the_margin:** "A dark, quiet 16-bit RPG theme for a secret room outside the game world: a sketchbook page lit by
  one desk lamp, where the villain who drew everything is waiting. Low felt piano, a detuned music box, a slow ticking
  clock, faint pencil scratching, deep sub drone, long reverb, lots of silence between notes. Menacing and lonely,
  60 BPM, D minor, seamless loop, about 60 seconds, no vocals."
- **creator_battle:** "A menacing 16-bit JRPG secret final boss theme against the villain who created the game world.
  Opens with a slow, low music box motif, then hits with heavy chiptune drums, distorted square-wave bass, a dark
  organ and a choir pad. Halfway through, a glitch where the music rewinds for a moment, then returns heavier and
  faster. Cold, dark and intimidating, 150 BPM, E minor, seamless loop, about 90 seconds, no vocals."

Put the files in `assets/music/` as `the_margin.ogg` and `creator_battle.ogg`.

## Files

- Data: `tools/add_creator_boss_data.py` (moves, the void form, the encounter, the Journal quest; rerunnable),
  `data/maps/the_margin.json`, `data/story/creator_dialogue.json`, `data/story/creator_voice.json`.
- Code: `scripts/battle/creator_mirror.gd` (the copies, his play, the Final Draft, the void form), the mirror hooks in
  `BattleEngine`, `scripts/story/creator_scenes.gd` (the console, the Margin, his talk, the heal, the scene after),
  `scripts/story/creator_voice.gd` (his lines and recordings, and which battle moment plays which line), the voice hook
  in `battle_screen._play`, the Margin's drifting scraps in `overworld_screen._build_comet_details`.
- Art and sound: `tools/make_creator_boss.py` (both battle sheets at 128 px frames, the trainer picture, two
  portraits, the Margin floor, light and drifting scraps, the battle background), `tools/make_margin_ambience.py`.
- Test: `tests/creator_boss_test.gd` (in `tools/check_everything.py`).
