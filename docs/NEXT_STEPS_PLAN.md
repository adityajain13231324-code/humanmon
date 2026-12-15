# HUMANMON: what to do next (written 2026-12-11)

> **2026-12-12:** the order of work now lives in `docs/MASTER_PLAN.md` (UI overhaul, then Chapter 1 polish, art, Chapter 2). This file keeps the details for wild heroes and Chapter 2.

Who does what stays the same: **Claude** builds maps, story, cutscenes and puts art in; **ChatGPT** builds battle rules and menus (one batch at a time, from `CHATGPT_PROMPT_<n>.txt`); **Gemini** draws (from `GEMINI_ASSET_PROMPTS_<n>.txt`). Nothing is merged into `main` until `Check-Everything.bat` says ALL GOOD.

## 0. The safety net (done today)

- `tests/every_scene_test.gd` plays the whole game the way a player does:
  - It opens every map twice: early in the story, and with every map event done.
  - On each map it walks up to and talks to every person, reads every sign and uses every exit.
  - It checks that people, signs and arrival spots can be reached on foot.
  - It plays every Story battle through the real screen: Mara, Kenji, Kaito, Rival Jun, Spider-Man, Kratos and the Ink Warden.
  - It also plays a Blot, a wild hero in every wild area, and every Arena battle.
  - It opens and closes every menu, shop and screen.
- `Check-Everything.bat` (or `python tools/check_everything.py`) runs all 44 tests one after another, about 30 minutes, and writes `check_report.txt`.
  - It also fails a test when the engine printed an error underneath it. The old way of running tests missed those.
  - `--quick` skips the three slowest animation tests.
  - `--only cutscenes_test` runs a single test.
- **Rule from now on:** every new feature adds itself to the sweep (a new map, person or battle is covered automatically if it's in the data), and every merge runs the full check first.

## 1. Next few sessions: finish Chapter 1 properly

1. **New buildings into the towns.** Gemini pack 5's buildings are here (`aj folder/gemini_pack_5`).
   - Rebuild the Hopewell and Kogane town pictures around them: same street layout, same doors, same walk grid.
   - The in-game shadows stay.
   - Pack 6's props and ground tiles finish the job. Until they arrive, the current ground and trees stay.
2. **Battle intros with the trainer on screen.** When pack 6's trainer pictures arrive (Jun, Mara, Kenji, Kaito), the trainer slides in, says "Mara sends out…", then slides out, like FireRed.
3. **Your partner follows you on the map.**
   - Non-Marvel heroes: pack 5's walkers.
   - Marvel heroes: made from your own sprite-studio sheets with a script (Gemini won't draw them).
4. **The cutscenes nobody has watched frame by frame yet:** Professor Hale's starter scene and the opening. Film them like the others and fix what looks off.
5. **ChatGPT batch 5 arrived (2026-12-11):** TEAM-UP, the Kogane tonics, Star Salve and the hero SUMMARY page.
   - Reviewed: clean and careful.
   - It merges once the full check passes on it.
   - Its four item icons are placeholders. Gemini pack 6's drawn icons replace them.
6. **Gemini pack 6 arrived (2026-12-11):** trainer art, the player's throw, town props, ground tiles, icons, ULTIMATE
   backgrounds, the summary page frame and bond bubbles. Items 1–2 above can start now.

## 2. More wild heroes to catch (the owner's request)

### Today

There are 5 wild areas with 1 or 2 heroes out at a time. Only 8 different heroes can be caught in the wild:

- Batman, Flash, Black Widow, Edward Elric and Deadpool are the usual ones.
- Captain America, Iron Man and Thor are rare (1–3%).

The 8 Shinobi fighters (Naruto, Sasuke, Kakashi, Rock Lee, Itachi, Gaara, Minato, Madara) already have full battle art and moves, but they never appear in Story.

### The plan

1. **More of them out at once.**
   - Route 1, the Fork and Windline Ridge go to 2–3 heroes wandering at a time.
   - Small grass patches stay at 1.
   - Wandering heroes keep to the grass and never block a path or a door. The sweep already checks that every person can be reached.
2. **Every area gets a shape:**
   - 2–3 common heroes
   - 1 uncommon hero
   - 1 rare hero (about 3%)
   - in some areas, 1 hero who only comes out at night or in the rain (uses the game's real clock and weather)
3. **Heroes with a personality on the map:**
   - Shy ones run away if you walk straight at them; sneak up from behind or from the side.
   - Proud ones walk up to you and challenge you.
   - Sleepy ones only appear at night, napping in the grass.
   - Each has its own "appears / breaks out / caught" lines, like today.
4. **A new grass area near Kogane: the Bamboo Grove.** Done 2026-12-15 (branch `claude/wild-heroes`). A small map off Kogane Crossing, and the Shinobi heroes' home:
   - common: Naruto, Rock Lee
   - uncommon: Sasuke
   - night only: Kakashi
   - rare: Itachi
5. **Each new chapter brings its own heroes.** Story heroes (trust tests, Warden rewards) never appear wild until the postgame.

| Where | Common | Uncommon | Rare / special |
|---|---|---|---|
| Hopewell meadow (now) | Batman, Flash | Black Widow | Captain America |
| Route 1 (now) | Edward Elric, Deadpool | Black Widow | Iron Man |
| The Fork (now) | Deadpool, Flash | Batman | Captain America |
| **Kogane Bamboo Grove (new, Ch 1)** | Naruto, Rock Lee | Sasuke | Itachi; Kakashi at night |
| Sable Ink Cave (now) | Batman, Edward Elric | Black Widow | Iron Man |
| Windline Ridge (Ch 2) | Flash, Edward Elric, Deadpool | Gaara (windy days) | Thor |
| The Skysteps (Ch 2) | Minato, Flash | Deadpool | Gojo at night |
| Clockspire (Ch 3) | Kakashi, Sasuke | Edward Elric | Dio at night ("time stops") |
| Mirror Harbour (Ch 4) | Black Widow, Batman (after his quest) | Itachi | Madara (very rare) |
| Mirewood (Ch 5) | Gaara, Rock Lee | Naruto | Gojo in the rain |
| Rustbelt Reach (Ch 6) | Deadpool, Edward Elric | Madara | Goku (postgame only) |

### What it needs

- **Data:** new wild areas and pools, plus the hero lines (Claude). Each pool entry gets optional `"when": "night" | "rain"` and `"mood": "shy" | "proud" | "sleepy"`.
- **Code:** the time/weather rule and the three moods in the wild spawner (Claude, map side), and a Codex entry for each hero.
- **Battle side:**
  - Check that each Shinobi hero works in Story: levels, moves unlocking by level, a Stone, an ULTIMATE.
  - If they need ULTIMATE moves, that's a ChatGPT batch 6 task.
- **Art:** the Bamboo Grove picture and its tiles (a Gemini pack 7 job). Wild heroes on the map reuse their battle art (already true), so no walkers are needed for them.
- **Tests:** the sweep gains "every hero in every pool can appear, and can be caught". `six_stones_test` gains the night, rain and mood rules.

## 3. Chapter 2: the Windline (after Chapter 1 is polished)

1. **Windline Ridge to the ropeway.** Tetsu's ropeway is blocked by ink on the cable. Three small cable-tower dungeons, using REVEAL.
2. **Skystep Haven**, the sky town: Center, Mart, 6 people. Pictures are waiting in Gemini pack 4 (portraits and walkers) and pack 3 (town).
3. **Rival battle 2** with Jun: a bigger team, and his crystal growing.
4. **The trust test hero: Deadpool or War Machine.** Owner's choice, still open.
5. **The Rift Warden:** panels like comic frames that swap places. It needs ChatGPT's phases (already built) plus a swap rule (ChatGPT batch 6).
6. **Space Stone and STEP:** blink across short gaps, which also opens old areas.
7. The Chapter 2 card, music and journal steps.

## 4. Decisions only the owner can make

- Chapter 2's trust test: **Deadpool or War Machine**?
- Names for the townspeople who are still "Kid", "Lady", "Shopper" and so on (or let Claude pick).
- Is the Kogane Bamboo Grove a good home for the Shinobi heroes, or should they be spread out?
- Should rare heroes run away (the shy mood), or does that feel unfair?

## 5. Waiting on art

- **Gemini pack 4:** Chapter 2–3 people, Clockspire, the Clock Warden, icons.
- **Gemini pack 5:** hero walkers, story pictures, map animations, map Ink Warden and Blots. The buildings are done.
- **Gemini pack 6:** arrived. Next is a pack 7 prompt: the Kogane Bamboo Grove, Chapter 2 tiles, and the remaining pack 5 jobs.
