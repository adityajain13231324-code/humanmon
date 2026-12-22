# Chapter 3: the North Rail, Clockspire and the Stopped Tower

Built on the `expansion` branch (2026-12-18). The plan for the whole world is in `docs/WORLD_AND_ROADMAP.md`.

## How it plays

1. **Kogane, after the Rift Warden.** Rail Worker Kenta has stepped off the north road. Talk to him and he pulls the
   posts away (`north_rail_open`); the road at the top of Kogane now runs north.
2. **The North Rail** (`north_rail`, 36 x 40). Foreman Bram's camp (tents, Mags the cook heals your team, Wim the
   nail carrier). Bram asks you to clear the creek span (`rail_quest_started`). Since 2026-12-22 (outside review:
   "let players see the problem first") only the creek span stands between you and Clockspire: STEP over the gorge
   and walk up past the cart, which sits in the siding. Sumi's bridge and Pike's cart are the side quest "The Rest of
   the Line"; Bram gives a Big Potion and two Ethers once all three are done (`rail_crew_thanked`). The Town Map
   opens Clockspire once you have walked in (`cs_arrival_seen`). The three spans:
   - **The creek span:** two Plank-Eater Blots chew the new planks (Lv 20). Beat them and the crew mends the span
     (`rail_span1_fixed`).
   - **Hollow Gorge:** the bridge is gone. With the Space Stone awake, face the edge and use **STEP**: you blink up to
     3 tiles over open air onto the first safe tile. Sumi on the far side hands you the guide line and the crew
     bridges the gorge (`rail_span2_fixed`). Pulsing marks show where you can STEP.
   - **The runaway cart:** jammed in the siding near the top (it used to block the cutting). Talk to it with Pike: a Time hero in your team holds it
     still, otherwise you both push (`rail_span3_fixed`). Never a dead end.
   - Trainers: Jogger Rosa (Lv 20) and Signalman Otto (Lv 19). Wild heroes in the long grass: Black Widow, The Flash,
     Hulk, Deadpool, and Darth Vader at night (rare). An Ether and a Guard Tonic lie on the ground.
3. **Clockspire** (`clockspire`, 44 x 36). Every clock stopped at 4:17 the night the star split. Pigeons hang in the
   air, the fountain is frozen mid-splash, and people live the same minute: talk to Pippa, Verity or Lark twice and
   they almost notice. Gus's stall (shop `clockspire`), Nurse Clementine, Mayor Ferris, the Clock Garden (wild Aerith,
   Black Widow, Loki and a rare Goku; a Star Salve under the sundial).
   Inside: **Tamsin's Clocks** (`clockspire_clockshop`: Tic-Tac Tamsin, Old Pell's friend, and Ticker the clockwork
   bird) and **Matteo's Bakery** (`clockspire_bakery`: Matteo and Old Bess).
4. **Tamsin's key.** Tamsin gives you the key to the Stopped Tower (`tower_key`) and two Guard Tonics, and says what the
   Warden does.
5. **Dio Brando at the tower door.** With the key in hand, Dio stands in front of the door (it's one tile wide, so he
   really is in the way). His trust test (Lv 30) earns his respect and he joins at Lv 23 (`dio_trusted`).
6. **The Stopped Tower** (`stopped_tower`, the Gear Hall): a gear pit to STEP across, the dead pendulum, an inked alcove
   to REVEAL (a Revive Shard), Bellringer Florian (Lv 23, three heroes) and three Tick-Tock Blots. Stairs lead up to
   **the Clock Room** (`stopped_tower_top`).
7. **The Clock Warden** (Lv 29 since 2026-12-21, was 24; boss music): every 4th turn it winds up Midnight (GUARD that turn), and every 5th turn
   its hands spin backwards and undo the damage you did that turn. The turn before, it warns you. Beating it wakes the
   **Time Stone** (`clock_warden_defeated`).
8. **The town wakes.** The tower hands turn (the minute hand goes round once a minute), the fountain flows and shimmers,
   the pigeons land, everyone gets new lines, Matteo gives you two Big Potions from his first new bake, and Bram comes
   up to see the clocks. **Jun** waits in the plaza for a rematch (Lv 23) and gives the Chapter 4 hook: a gap at the
   back of Sable Ink Cave that smells of marsh water.

Secrets and side quests: "The Same Minute" (hear Pippa, Verity and Lark loop, then see Matteo for a Star Salve) and
"Ticker" (wind the clockwork bird three times for a Power Tonic). Both are in the Journal.

## Second pass: cutscenes, the Old Quarter and a livelier town

- **Cutscenes** (`scripts/story/clockspire_scenes.gd`, run from `overworld_screen._on_enter`, each once by its flag):
  the camera pans across the North Rail when you first arrive (`rail_arrival_seen`); the frozen town on arrival
  (`cs_arrival_seen`); Dio steps out of a grey, frozen moment (`cs_dio_intro`); the Gear Hall (`tower_hall_seen`); after
  the Warden, a green Time Stone light and a flash; back in town, bells ring and people react as Clockspire wakes
  (`cs_wake_seen`), and Jun walks up to you. Cinema bars, camera pans and flashes; Reduced Motion keeps them short.
- **Random moments** in Clockspire once it wakes (about one visit in three): a pigeon lands on your head, Pippa chases
  pigeons, the quarter-hour chime, Gus throws you an orange (a Small Potion).
- **The Old Quarter** (`clockspire_old_quarter`, 40 x 30, through the new west gate in Clockspire): a canal with the
  Lamplighter's Bridge, a hedge maze with a sundial (a seeded maze with dead ends; an Ether in one), Tinker's Yard over
  the fallen Tinker's Bridge (STEP across), six houses and a back lane behind crates with an ink wall to REVEAL (a Power
  Tonic). Hide-and-seek: the three kids hide in random maze dead ends each visit (`hide_spots` in the map), find all
  three for two Swift Tonics.
- **Story depth:** Hob the tinker remembers fitting a gear with Tamsin at 4:16 (`hob_secret`); Lark gives you Tamsin's
  letter for Old Pell in Haven, who reads it and gives two Clear Charms (`tamsin_letter`); Jun has seen a hooded
  stranger at the edge of Sable Ink Cave. Talking clocks and the fountain (street clocks show 4:17 before the wake and
  the game's own time after; the fountain gives one 50 G wish).
- **A livelier town:** kids playing tag, a painter, a jogger, a shopper, a student, Florian and Tamsin out in the plaza
  after the wake, and townsfolk who change where they stand once time moves again.

## Polish pass (all chapters)

- **Your house** (`house_1f`) is redrawn by `tools/make_player_house.py`: wallpaper, curtains, photos, a tiled
  kitchen, the fridge with a drawing on it, stairs with a banister, a rug, sofa, side lamp, a laid table and plants.
  The layout is the same; the side table and shoe rack are now solid.
- **People:** Mrs. Hollis now lives in the neighbor's house (she talks about her cat Biscuit, and her lines change with
  the story); the Hopewell librarian stands by her desk instead of in the walkway.
- **Battle animation:** a short wind-up before every lunge, the fighter who is hit is pushed back and springs home
  (further on a big hit), sparks where the hit lands (gold when it's super effective, grey when it barely works), and
  the Clock Warden's rewind shows a green swirl. Fighters with their own authored attack clips keep their own effects.
  All of it is off with Reduced Motion.
- **Field animation:** STEP leaves a ring of blue sparks where you vanish and where you land.

## Third pass: rooms, doors, game feel and double battles

- **Rooms not made with Gemini** (your house, Kogane Mart, Kogane Gatehouse, Pell's Workshop, Skystep Lodge,
  Tamsin's Clocks, Matteo's Bakery) are polished. `tools/room_decor.py` draws about fifty small pieces in the kit
  style (chairs, stools, lamps, sconces, baskets, flour sacks, chests, suitcases, plants, pictures, wall shelves,
  display cases, a drafting table, a chalkboard). The room drawer (`tools/make_haven_rooms.py`, used by
  `make_clockspire_rooms.py` too) adds wallpaper, daylight from each window, shade along the walls and woven runners.
  The Gemini rooms are untouched.
- **Doors:** every house door outside now opens before you walk in (`data/maps/door_frames.json` has the Chapter 2
  and 3 doors and the Fork gatehouse). Inside, you step in over the threshold as the screen fades in, and walking out
  carries you through the doorway as it fades out. Reduced Motion skips both. The Kogane tea stall is an open front
  with no door, so it just fades.
- **Game feel in battle:** a short freeze (hit-stop) on super-effective and critical hits, a bigger freeze, shake,
  flash and thump when an ultimate lands, damage numbers that pop in and settle (grey for a weak hit), and a catch
  that clicks shut with a GOTCHA, a ring of stars and a jingle (`assets/sfx/catch_sting.wav`, made by
  `tools/make_sfx_feel.py`). All of it is off with Reduced Motion.
- **Double battles** (`scripts/battle/double_battle.gd`): an encounter with `"double": true` puts two heroes out on
  each side when both teams have two who can fight. You pick an action for each hero; an attack also asks which foe.
  Everyone acts by move priority, then speed. A hero aiming at a foe who already fell hits the other one. When a hero
  goes down, the next in the team steps into its place; a side with one left fights on alone. In a double battle you
  can FIGHT, GUARD, use an ITEM or an ULTIMATE; switching, catching and team-ups stay single-battle only. Esc on the
  second hero's menu goes back to the first hero.
  Double battles in the game: the Plank-Eater Blots (North Rail), the Tick and Tock Blots (Stopped Tower), the
  Lamplighter Twins Nell and Nate (Old Quarter, Lv 19, new) and, after the Clock Warden, the optional
  **Warden Echoes** boss in the Clock Room (the Ink Warden and the Rift Warden at once, Lv 29). Tests:
  `tests/double_battle_test.gd`; balance in `tests/chapter3_balance.gd`.
- **Spread moves** (`DoubleBattle.SPREAD`): in a double battle, waves, storms, quakes and spins (Aard, Thunderstorm,
  Sith Storm, Witcher Whirl, Missiles, Malevolent Shrine and more) hit both foes for 75% each, for one PP. The enemy
  AI counts both hits when it picks. Against a lone foe they are normal moves.

## New heroes and staged attacks

- **14 new heroes and villains** (none owned by Marvel or Disney): Monkey D. Luffy, Saitama, Wonder Woman, Ryomen
  Sukuna, Levi Ackerman, Geralt of Rivia, Master Chief, Tanjiro Kamado, Sung Jinwoo, Cloud Strife, Ryu, Dante,
  Albert Wesker and Kazuya Mishima. Data in `data/characters/new_heroes.json` and `data/moves/new_heroes_moves.json`;
  battle sheets in `assets/battle/sheets/`, one ultimate clip each in `assets/battle/move_strips/`.
  `tools/add_new_heroes.py` (rerunnable) puts them in the wild pools, the Humandex and the dialogue:
  Windbreak Trail (Luffy, Tanjiro), the Fork (Ryu, Levi), Windline Ridge (Saitama, rare), the bamboo grove
  (Kazuya, Sung Jinwoo), the Skysteps (Wonder Woman, Cloud, Geralt), the North Rail (Master Chief, Dante) and
  Clockspire (Wesker, Sukuna). After the Clock Warden, **Viktor** waits in Clockspire's square with a double battle
  (Kazuya, Wesker, Sukuna, Lv 26). Hopewell stays original-cast only.
- **20 more heroes and villains** (Dec 19): Gon, Killua, Deku, All Might, Asta, Bane, Harley Quinn, Vergil,
  Heihachi, Scorpion, Green Lantern, Black Adam, Lex Luthor, Sub-Zero, Jotaro, Raiden, Chun-Li, Lara Croft, Shao Kahn
  and Akuma, each with a battle sheet, an ultimate clip and a walking map sprite
  (`assets/overworld/people/new_heroes/`, also for the first 14). Wild spots: the Fork (Gon, Killua), the Sable Ink
  Cave (Scorpion, Sub-Zero), Windline Ridge (Deku, Chun-Li, All Might rare), the bamboo grove (Heihachi, Raiden), the
  Skysteps (Asta, Green Lantern, Lara Croft), the North Rail (Bane, Jotaro, Black Adam, Lex Luthor, Shao Kahn rare) and
  Clockspire (Harley Quinn, Vergil, Akuma rare). A wild hero with a walking sprite now walks about the map on it (with
  its Stone glow); the others still stand on their battle sheet. All Might's side views were scaled up 8% to match
  his front and back.
- **Staged attacks** (`scripts/ui/attack_staging.gd`, `_staged_attack` in `battle_screen.gd`): any move without its
  own authored clip is now staged instead of a small lunge. Melee moves dash across to the target (smaller going
  back, bigger coming forward, streaks behind), strike on the sheet's hit frame, then dash home. Ranged moves wind
  up, fire a shot that travels to the target (orb, bullets, beam or wave, in the move's stone colour; grenades and
  boulders arc) and land on arrival. Mind and reality moves (Tsukuyomi, Force Choke, Arise...) gather power and
  close in rings on the target. An ultimate without its own clip does a three-hit flurry or a charged big shot.
  The damage lands exactly when the blow or shot arrives. It works in double battles (it aims at the foe the move
  hits). Authored clips keep playing as before. Reduced Motion keeps the old small lunge.
  `tools/attack_capture.gd` saves frames of one turn to look at.

## Kogane's Pagoda moved to the middle of town

The Pagoda Trial building now stands in the middle of Kogane Crossing, just south of the main street by the red
bridge, half again as big as before, with a red PAGODA plate over its door, a stone forecourt down to the south lane,
and a board on the square ("THE KOGANE PAGODA: five floors, one Trial."). The two market stalls moved to the west
side of the market lane, house 12 (a closed house) made room, and cherry trees fill the old corner by the shrine.
`tools/make_kogane_art.py` draws it; the door, its door-opening frame and `Pagoda.DOOR_POS` follow it.

## The Clockspire Grand Library

Clock Lane House on the square's north-east corner is now the **Grand Library** (a two-storey front with a clock
stopped at 4:17 and a LIBRARY sign; `cs_library` in `tools/chapter3_kit.py`). Inside are four rooms drawn by
`tools/make_grand_library.py` with furniture from `tools/library_decor.py`:

- **Atrium:** Archivist Odile at her desk, the card catalog (with a hint drawer labelled HOURS), a globe, reading
  tables, the founding plaque and carpeted stairs up.
- **The Stacks:** a great clock with a brass crank. Each turn moves the hour on (3, 6, 9, 12) and the free-standing
  shelves roll along brass rails to match: at 6 the west nook opens, at 9 the east nook, at 12 the low shelf in front
  of the red books rolls back. Pull the red book and a narrow bookcase swings in to show a hidden doorway.
- **Hidden reading room:** the Forbidden Chronicle (what Clockspire is holding at 4:17), the last lost page and a
  Revive Shard in a hollow dictionary.
- **Observatory:** a telescope (there's a new green star over the Stopped Tower), a star chart and Odile's
  apprentices Wren and Folio, who want a double battle (Lv 24).

Odile's quest: find the three lost pages of the Chronicle of the Stopped Hour. Bring them back for two Big Potions and
an Ether, and the velvet rope on the Observatory stairs comes down. The puzzles are in
`scripts/game/grand_library.gd`; the hour is one story flag (`library_hour_6/9/12`), and the moving shelves are map
overlays with `"blocks"` cells (solid only while they show). Pages are pickups with `"key": true` (a story flag, not
a bag item). Story data: `tools/add_library_data.py`. Test: `tests/grand_library_test.gd`.

## New rules

- **STEP** (`scripts/overworld/field_powers.gd`, `overworld_screen.gd`): a map lists `"step_gaps"`, each a set of cells
  and an optional `"bridged_if"` flag. While a gap is open its cells are blocked. Facing one with the Space Stone awake
  asks "Use STEP?" and moves you to the first walkable tile past it, up to 3 tiles. Without the Stone you get a hint.
- **Rewind** (`scripts/battle/battle_engine.gd`): a boss with `"rewind_every": N` (2 or more) sets its HP back to what
  it had at the start of every Nth turn. A knock-out still sticks. The engine's autopilot guards the turn it rewinds.
- **Team flags in talk** (`_talk_flags` in `overworld_screen.gd`): a talk entry can check `team_has_<stone>` and
  `team_has_<hero id>` for the heroes in your team.
- **A talk that sets a flag** now refreshes the map at once (people, overlays, STEP gaps), so Kenta's posts, Sumi's
  bridge and the cart change in front of you.

## Remaking the pictures and data

    python tools/chapter3_kit.py          # first: every Chapter 3 tile and prop the makers place
    python tools/make_north_rail.py
    python tools/make_clockspire.py
    python tools/make_clockspire_rooms.py
    python tools/make_stopped_tower.py
    python tools/make_clock_warden.py     # the boss sheet and three battle backgrounds
    python tools/add_chapter3_data.py     # enemies, moves, encounters, wild heroes, shop, Town Map, Journal, Codex
    python tools/make_ch3_flow_music.py <folder>   # the owner's Flow songs (the old code placeholders need --force)

North Rail, the rooms and the tower keep the people already in their map files; `make_clockspire.py` rewrites
Clockspire's people from its own list.

## Music and sounds

Nine songs, made in Google Flow, all built on one hook so the chapter sounds like one place: the **Clockspire
Chime**, five clock-bell notes (G C B G E in C major, moved into each song's key).

| Song | Where it plays | Flow take |
|---|---|---|
| `clockspire` | Clockspire, the clock shop and the bakery while the town is frozen at 4:17: a music-box waltz with one bar that skips like a record | "Clockspire (Frozen)" |
| `clockspire_awake` | the same three places after the Clock Warden falls (`music_after` in their map files): the hook as a festival waltz with brass and bells | "Clockspire (Awake)" take 2 |
| `north_rail` | the North Rail: banjo, harmonica and a train-wheel rhythm | "The North Rail" |
| `clockspire_old_quarter` | the Old Quarter: sneaky harpsichord and bassoon, a short beat where only the ticking is left | "The Old Quarter" take 2 |
| `grand_library` | all four Grand Library rooms: harp, glass harmonica and cello | "The Grand Library" take 2 |
| `stopped_tower` | both floors of the Stopped Tower: tubular bells, gears and a music box winding down | "The Stopped Tower" take 2 |
| `clock_warden_battle` | the Clock Warden and its Echoes: the hook turned into a villain theme, with a rewind bar | "Clock Warden" take 2 |
| `clockspire_battle` | every Chapter 3 trainer fight (Rosa, Otto, the plank Blots, Jun, Dio's trust test, Viktor, the twins, Florian, the Tock Blots, Wren) | "Clockwork Duel" |
| `clockspire_wild_battle` | wild heroes on the North Rail and in Clockspire (`WILD_MUSIC` in main.gd; other maps keep `battle`) | "Wild Gears" |

`tools/make_ch3_flow_music.py` cuts each one at a loop point, levels it to the Chapter 2 songs and writes the `.ogg`;
each plays its opening once and then loops from `MUSIC_LOOP_START` in `scripts/ui/main.gd`. A map's `music_after`
(`{"flag": ..., "music": ...}`) swaps its song once that story flag is set. The old code placeholders
(`tools/make_ch3_music.py`) only run with `--force` now so they can't overwrite the owner's songs. Three optional sounds go in `assets/sfx/chapter3/`: `step_blink.wav`, `cart_roll.wav`
and `clock_restart.wav` (silent until they're in). The Time Stone waking plays the existing `clock_chime`.

## Balance

`tests/chapter3_balance.gd` plays every Chapter 3 fight 40 times per starter (in `tools/check_everything.py`). A usual
team at the Clock Warden (starter Lv 22, Kratos 24, Dio 23, two Lv 20s) wins 88% with Iron Man and 100% with Captain
America and Thor. Time beats Mind and Space, so Tamsin and Clementine point Iron Man players to a Soul or Reality hero
(Aerith in the Clock Garden): with her the Iron Man team wins 100%. See `docs/IMPLEMENTATION_DECISIONS.md`.

## Polish pass (Dec 19)

- 2v2 attack strips: a wide move strip's effect half is stretched about the hero's front edge so it lands on the
  foe it hits (the middle of both foes for a spread move). Single battles draw strips as before. See
  `FighterSprite.reach` and `BattleScreen._strip_reach`.
- Big effects that touched the top or far edge of their frame (Hulk's gamma pillars, Aerith's light column and 59
  more) now fade out instead of stopping in a straight line: `tools/soften_strip_edges.py`, safe to run again.
- The Kogane tea stall is an open counter, so it has no door: as you step up, the stall's lamp warms the space
  behind the counter and you fade into the light (door style `counter` in `data/maps/door_frames.json`).
- `tools/playthrough.gd` captures real-game frames of wild walkers and a wild battle start for checking by eye.

## Feel and slow machines (Dec 19)

- Every button gives the same small answer when pressed: a quick squash-and-back and the confirm sound, unless the
  screen played its own sound for that press (`Main._press_feedback`). Reduced motion keeps the sound only.
- Text is about 30% quicker at each Text speed (conversations 34/70/150 letters a second, battle 45/95/200).
- Cutscenes you've watched (in any save) show a Skip button (or Esc) the next time. Skipping runs the whole scene at
  ten times speed under a dark screen with no sounds, so flags and positions end up exactly as if watched; a question
  in the middle stops the skip. Scenes are named by their map and first line (`progress.seen_scenes`).
  Test: `tests/scene_skip_test.gd`.
- Options > Display > Graphics: Balanced or Performance (was Low effects): no drifting cloud shadows, chimney smoke, fireflies, rain streaks or lightning
  flashes, fewer route birds and leaves, half the battle sparks. Light and weather colour stay.
- `tools/perf_probe.gd` measures each busy place. Game logic is 1 to 2 ms a frame; drawing is the cost. The screen
  fade and the lightning flash were drawn over the whole screen every frame even when clear; they are now hidden
  when clear (about 4 ms a frame on this software renderer).

## Not done yet (good next steps)

- STILL, the Time Stone's field power (freeze pendulums and gears). The Gear Hall's pendulum is ready for it.
- Jotaro Kujo (needs art), and Minato training on the tower roof.
- Riding the rail: a work cart ride like the ropeway once the line is finished.
