# The hidden boss: the Creator

Built on the `expansion` branch (2026-12-20). A secret post-game fight against the one who drew the world, voiced by
the game's owner.

## Who he is

The lore says the star was a chip off the wall that keeps stories apart from the real world. The Creator is on the
other side of that wall: the one holding the pen. He sits at a desk in **the Margin**, the white edge of the page
outside the drawn world, and he has watched every step you took.

- **Form 1, the Creator:** a tall figure in a hooded coat stitched from crumpled sketch pages, a gold pen as tall as he
  is, two gold points of light under the hood. Reality Stone. Moves: Erase (can lower Attack), Scribble (can stun),
  Plot Hole. Every 3rd turn he gathers power for **Final Draft**: GUARD that turn.
- **Form 2, Adi (unmasked):** when the hood is knocked out, it burns away. Underneath is a silhouette of pure ink with a
  white sketch line round him, gold eyes and messy hair, with pages circling him. Mind Stone. Moves: Red Pen (can
  lower Defense), Delete, Plot Twist (can raise his Speed). Every 4th turn he writes **The End** (GUARD), and every 5th
  turn he presses **UNDO**: the damage you did that turn is undone. The turn before, the battle warns you.
- Each form has its own phases: the hood smokes at half HP (Attack up); unmasked, the pages spin faster at half HP
  (Speed up) and at a quarter HP he stops drawing and just looks at you (Attack up).

Why it's a good last fight: it asks for everything the story taught. GUARD the big attack like the Wardens, don't
waste big hits before UNDO like the Clock Warden, and bring a full, trained team because he has two HP bars.

## How to find him

1. Beat every boss in the story so far: the Clock Warden, the Warden Echoes, the Pagoda Trial and Collector Viktor
   (`CreatorScenes.UNLOCK_FLAGS`).
2. The Journal shows a new side quest, **The Last Page**: "Your game console at home is on by itself."
3. Go home to your bedroom and use the console. PRESS START.
4. You step into the Margin. The first time, the camera shows you round: the page, the edges that just stop, and the
   desk at the top where someone in a hooded coat is drawing.
5. Talk to him. He turns round and speaks, then asks if you're ready (YES / NOT YET).
6. Win: the pages drift down like snow, he gives you 3 Revive Shards, 2 Star Salves, 2 Power Tonics and G1000, and he
   stays at his desk. Talk to him again and he tells you to go play. The HOME screen at the bottom takes you back to
   your room.

Lose and you wake up at home, like any other loss. Things to read in the Margin: the computer (it shows a tiny you),
the lamp, sticky notes and four crumpled pages of cut ideas.

## Balance

Lv 34, from `tests/creator_boss_test.gd` (autopilot plus 3 Small Potions, 40 seeds a row, 2026-12-20):

| Team | Wins |
|---|---|
| Starter Lv 33 + Kratos 33 + Dio 32 + Goku 32 + Gojo 31 + Wonder Woman 31 | 73 to 93% |
| The same six at Lv 29 to 30 | 20 to 40% |
| Starter Lv 27 + Kratos 28 + Dio 27 + two Lv 25s (just past the Echoes) | 0% |
| Starter Lv 24 + Kratos 25 + Dio 24 | 0% |

So he is the hardest fight in the game: a team fresh from the story needs to train first, and a full team in the
low 30s usually wins. Change his level in `data/maps/the_margin.json` (and `LEVEL` in the test).

## The voice lines to record

Record each line in your deep voice, one file per line, named exactly as below (`.wav`, `.mp3` or `.ogg` all work).
Each one is 1 to 3 seconds. Leave a tiny bit of silence at the start and end, and keep the same distance from the mic
for all of them so they sound like one person.

| File name | Line | When it plays |
|---|---|---|
| `creator_intro_1` | So. You found the last page. | He turns round from the desk |
| `creator_intro_2` | I drew every step you took. | Before the fight |
| `creator_intro_3` | Every hero. Every Warden. Every Blot. | Before the fight |
| `creator_intro_4` | Now show me what you learned. | Just before YES / NOT YET |
| `creator_not_yet` | The page will wait. | You said NOT YET |
| `creator_battle_start` | Let's begin. | He comes out (hooded) |
| `creator_charge` | Brace yourself. | He gathers power for Final Draft |
| `creator_final_draft` | Final draft. | Final Draft hits |
| `creator_erase` | Erased. | His first Erase |
| `creator_plot_hole` | Watch your step. | His first Plot Hole |
| `creator_phase_1` | Not bad. Not good enough. | The hooded form drops below half HP |
| `creator_unmask` | Fine. No more hood. | The second form comes out |
| `creator_undo_warn` | I can undo that. | The turn before UNDO |
| `creator_undo` | Undo. | He presses UNDO |
| `creator_end_charge` | Let me write the ending. | He winds up The End |
| `creator_the_end` | The End. | The End hits |
| `creator_delete` | Delete. | His first Delete |
| `creator_phase_2` | Okay. You're good. | The second form drops below a quarter HP |
| `creator_taunt_1` | Too slow. | Your first hero is knocked out |
| `creator_taunt_2` | I wrote that. | Your second hero is knocked out |
| `creator_taunt_3` | Next. | Your third hero is knocked out |
| `creator_win` | Back to page one. | You lose |
| `creator_defeat_1` | Heh. Beaten in my own game. | You knock out the second form |
| `creator_defeat_2` | Go on. The next chapter's waiting. | After the battle, in the Margin |
| `creator_after` | Still here? Go play. | Talking to him after you've won |

The words are in `data/story/creator_voice.json`; change a line there and record it to match.

### Putting the recordings in

- In the game: convert each file to `.ogg` (or keep `.wav`) and put it in `assets/voice/creator/` with its name from the
  table, for example `assets/voice/creator/creator_intro_1.ogg`. Godot imports it the next time the project opens.
- To try one quickly without re-importing: drop it into the game's user folder under `voice/creator/`
  (on Windows `%APPDATA%\Godot\app_userdata\HUMANMON\voice\creator\`).
- A line with no recording still shows its words, so a half-recorded set works fine.

## Music

The Margin plays `the_margin` (falls back to the Grand Library song) and his fight plays `creator_battle` (falls back
to the Clock Warden's battle). Prompts to paste into Gemini or Flow:

- **the_margin:** "A quiet, slightly eerie 16-bit RPG room theme for a secret area that is a blank sketchbook page
  outside the game world. Soft music box and felt piano, a ticking metronome, faint pencil-scratch texture, long
  reverb, sparse notes with space between them. Mysterious but warm, like someone working late at a desk under one
  lamp. 70 BPM, D minor, seamless loop, about 60 seconds, no vocals."
- **creator_battle:** "An epic 16-bit JRPG final secret boss battle theme against the game's own creator. Starts with a
  lone music box playing a simple 5-note motif, then crashes into driving chiptune drums, distorted square-wave bass,
  fast arpeggios and a choir pad. Halfway through, a glitchy bar where the music rewinds for a moment, then comes back
  even bigger. Heroic and slightly unsettling, 160 BPM, E minor, seamless loop, about 90 seconds, no vocals."

Put the files in `assets/music/` as `the_margin.ogg` and `creator_battle.ogg`.

## Files

- Data: `tools/add_creator_boss_data.py` (moves, the two enemies, the encounter, the Journal quest; rerunnable),
  `data/maps/the_margin.json`, `data/story/creator_dialogue.json`, `data/story/creator_voice.json`.
- Code: `scripts/story/creator_scenes.gd` (the console, the Margin's first look, his talk, the scene after),
  `scripts/story/creator_voice.gd` (his lines and recordings, and which battle moment plays which line), the voice hook
  in `battle_screen._play`, per-enemy phases and boss words in `EncounterDef`, `CharacterDef` and `BattleEngine`.
- Art: `tools/make_creator_boss.py` (both battle sheets, two portraits, the Margin floor and light, the battle background).
- Test: `tests/creator_boss_test.gd` (in `tools/check_everything.py`).
