# HUMANMON master plan (written 2026-12-12)

This is the whole plan, in the order to do it. It replaces the order in `docs/NEXT_STEPS_PLAN.md` (that file still
has the details for wild heroes and Chapter 2).

**Who does what:**
- **ChatGPT** builds while Claude is away. It follows `NEXT_SESSION_CHATGPT.txt`, one batch at a time, each on its own
  branch.
- **Claude** reviews and fixes every ChatGPT batch before it goes into `main`. Claude also does the art-heavy work:
  putting Gemini pictures into maps and checking cutscenes frame by frame.
- **Gemini** draws, from `GEMINI_ASSET_PROMPTS_7.txt`.
- **You** decide the open questions (section 6) and generate the Gemini art.

**The one rule:** nothing goes into `main` until `Check-Everything.bat` says ALL GOOD and Claude has looked at the new
screens.

---

## Where we are (2026-12-12)

- **Chapter 1 is fully playable:**
  - Hopewell, Route 1, Goku's clearing and the fork
  - Kogane Crossing, Sable Ink Cave (Ink Warden) and Windline Ridge
- **Finished and pushed:**
  - Gemini buildings in both towns
  - trainer battle intros and the gauntlet summon
  - the hero summary page and ULTIMATE backdrops
  - wild hero moods
  - ChatGPT batch 5 (TEAM-UP, tonics, Star Salve)
- **Waiting for Claude's review:** ChatGPT batch 6 on branch `chatgpt/batch-6`. It has:
  - the Shinobi heroes as Story heroes
  - a catch bonus for awake Stones
  - wild moods in battle
  - icons in the SPECIAL menu
  - the Arena starting level
- **Gemini art not used yet:**
  - pack 6 town props and Kogane ground tiles
  - pack 7 prompts are written (`GEMINI_ASSET_PROMPTS_7.txt`: Bamboo Grove, cave props, route props, ropeway
    station). Pictures not made yet.

---

## Phase 1: The UI overhaul (ChatGPT batches 7 and 8)

The owner's words: "the PC box looks so simplistic and raw". Pictures of every menu as it looks today are in
`docs/ui_before/`. What's wrong with them, screen by screen:

| Screen | What's wrong today |
|---|---|
| **PC box** (`pc_box_screen.gd`) | Two plain text lists. No pictures of the heroes, no details about the one you're on, only 6 box slots, no box pages or names, no way to sort. |
| **Shop** (`shop_screen.gd`) | The chosen tab's text (BUY) is dark on dark purple, so you can't read it. Two items, then a big empty space. No picture or description of the item you're on, and no "you have 3". The right panel only says "Welcome!" and stays that way. |
| **Bag** (pause menu) | One item, then a huge empty list. The list and the big right panel repeat the same information. |
| **Team popup** | The chosen option (SUMMARY) is dark text on dark purple, so you can't read it. Same bug as the shop. |
| **Pause menu** | The chosen row's name ("BAG") overlaps its grey hint ("Items you carry"). The rows are cramped. |
| **Options** | The text is tiny and squeezed into one long list. The pause menu peeks out around it. |
| **Journal** | Fine. Light polish only. |

### Batch 7: fixes first, then the PC box

1. **One look for every menu ("the UI kit"):**
   - one rule for the chosen item: a gold frame, bright text and a small moving arrow, always readable
   - a minimum text size
   - the same panel corners and the same sounds everywhere
   - a short slide or fade when a menu opens or closes
   - fixes the unreadable chosen buttons (shop, team popup) and the overlapping pause menu row everywhere at once
2. **Small hero pictures.** A script makes a 40×40 picture of every hero from its battle sprite, the way the GBA games
   show small creature pictures in the box. The PC box, the pause menu and the partner on the map all use them.
3. **A brand-new PC box, laid out like the FireRed box:**
   - Left: your team of 6 as small pictures, each with its level and an HP bar.
   - Middle: the box, a grid of 6×5 = 30 slots, with BOX 1 to BOX 8 changed with Left/Right or Q/E. Each box has a
     name you can change and a background picture (Hopewell meadow, Kogane river, starry night, and others drawn in
     code).
   - Right: the hero you're on, shown big, with name, level, Stone, HP, ATK/DEF/SPD and its moves.
   - A hand-shaped cursor that picks a hero up and carries it, with a little lift-and-drop bounce.
   - Z on a hero opens a small menu: MOVE, SUMMARY (the summary page that already exists), CANCEL.
   - SORT the box by level, name or Stone.
   - You can never leave your team empty. The rule already exists; keep it.
   - Old saves keep working. The heroes already in the box go into BOX 1, in their current order.

### Batch 8: every other menu

4. **Bag:**
   - the pocket tabs get icons
   - the list shows icon, name and how many you have, with a scroll bar when it's long
   - one tidy panel describes the item you're on
   - using an item on a hero shows the team as small pictures with HP bars
5. **Shop:**
   - the shopkeeper says something at the top
   - the list shows each item's icon, price and "In bag: 3"
   - a details panel shows the item you're on
   - a quantity picker shows the total price
   - a happy "ka-ching" and the money counting down
   - SELL shows the sell price
   - no empty half-screen
6. **Pause menu:**
   - every row gets an icon, with the name and hint on separate lines, nothing overlapping
   - a side card shows your name, money, play time, Stones awakened and your team as 6 small pictures
7. **Options:**
   - tabs for SOUND, TEXT, DISPLAY, BATTLE and CONTROLS
   - bigger text, and a line at the bottom explaining the setting you're on
   - a dark backdrop so the pause menu doesn't show through
8. **Small polish everywhere:**
   - "toast" messages (Saved, Got 3 Small Potions) slide in at the top
   - money and XP numbers count instead of jumping
   - the clock box fades while you walk, and comes back when you stop

### Later (needs your decision first)
- The **Neon Ring** battle look: HANDOFF says you want changes to it. Tell Claude or ChatGPT what to change.
- A **title screen** refresh and **save slot** cards with your team's small pictures and play time.

---

## Phase 2: Chapter 1 gameplay polish (ChatGPT batch 9)

9. **Your partner follows you on the map.** Your lead hero walks one tile behind you in towns and on routes, using
   its small picture with a little bounce (walking sheets can replace it later).
   - Walk into the partner or face it and press Z to hear a short line, which depends on the hero and the place.
   - It hides indoors in small rooms and during cutscenes, and never blocks a door or a path.
10. **More wild heroes, the agreed way** (`docs/NEXT_STEPS_PLAN.md` section 2):
    - Route 1, the Fork and Windline Ridge have 2–3 heroes out at a time.
    - Each area gets common, uncommon and rare heroes, and some areas get a night-only or rain-only hero.
    - Trust and Story heroes never appear wild.
    - The Bamboo Grove itself waits for the Gemini art (phase 3).
11. **Hero Codex entries:** a short field note for every hero who can be caught in Chapter 1, plus where they live.
12. **Journal: a "where to find" hint** for heroes you've seen but not caught.

---

## Phase 3: Art into the world (Claude, when back)

13. **Review and merge** ChatGPT batches 6, 7, 8 and 9, one at a time, with full checks. Fix what's off.
14. **Pack 6 town props and Kogane ground tiles** into Hopewell and Kogane. They replace the code-drawn benches, lamps,
    stalls and paths. Same check as the buildings: placement, walk grid and white edges.
15. **Cutscene frame check:** the opening and Professor Hale's starter scene, filmed and fixed.
16. **Gemini pack 7** (once you've made the pictures):
    - the Kogane Bamboo Grove, a new map and the Shinobi heroes' home
    - cave props for Sable Ink Cave
    - Route 1 props
    - the ropeway station at Windline Ridge
17. **Chapter 1 final sweep:** play it start to finish, write a short "Chapter 1 is done" list and tag it.

---

## Phase 4: Chapter 2, the Windline (after Chapter 1 is signed off)

18. **Windline Ridge to the ropeway:** ink on the cable, and three small cable-tower dungeons that use REVEAL.
19. **Skystep Haven**, the sky town: Center, Mart and 6 people. Pictures are in Gemini packs 3 and 4.
20. **Rival battle 2** with Jun.
21. **The trust test hero** (your choice, section 6).
22. **The Rift Warden:** comic-panel frames that swap places. ChatGPT builds the swap rule.
23. **Space Stone and STEP:** blink across short gaps. Old areas get new paths.
24. The Chapter 2 card, music and journal steps.

---

## Phase 5: Ongoing

- Every batch adds itself to the whole-game sweep (`tests/every_scene_test.gd`).
- `docs/IMPLEMENTATION_DECISIONS.md` gets a section for every batch.
- `ASSET_SOURCES.md` gets a row for every new picture.

---

## 6. Your decisions (any time; none block ChatGPT)

1. Chapter 2 trust test: **Deadpool or War Machine**?
2. Townspeople still called "Kid", "Lady", "Shopper": name them yourself, or let Claude pick?
3. The Bamboo Grove as the Shinobi heroes' home: yes, or spread them out?
4. Should rare heroes run away when you walk at them (the shy mood)?
5. The Neon Ring battle look: what should change?
6. PC box backgrounds: any themes you want besides meadow, river and stars?

## 7. What you do meanwhile

- Paste `NEXT_SESSION_CHATGPT.txt` into ChatGPT (Codex) and let it do **batch 7**. When it reports, say "continue
  with batch 8", then "continue with batch 9". Keep each report.
- Make the Gemini pack 7 pictures from `GEMINI_ASSET_PROMPTS_7.txt`. Put them in
  `aj folder (storing stuff)/gemini_pack_7/`.
- When Claude is back, say "review the ChatGPT batches" and hand over the reports.
