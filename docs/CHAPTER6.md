# Chapter 6: The Echo Archive

Built on `main` from 2026-12-27, with Chapter 5, from the owner's ask "work on the next chapters, 5 and 6, make them in
ur own way" (plan: Claude Doc "HUMANMON Chapters 5 and 6 plan"). The homecoming: the Mind Stone, the Echo Archive above
the Hopewell Library, the Echo Warden and ECHO. Levels 38 to 48. After it all six Stones are awake.

## The story in one breath

Ms. Reed's missing book, LEGEND OF THE SIX STONES, fell out of your bag in Ironmouth. Back home, Hopewell is forgetting:
Vic's comics lose whole issues, Toby forgets his favourite hero, Prof. Hale reads old records all night. Ms. Reed takes
her book (`reed_book_returned`): half its pages are blank, so she lifts the rope on the library stairs. Upstairs is the
**Echo Archive**, far bigger than the building. Five wings each hide one lost page behind a power you already have.
The fifth page flies to the white door and opens it (`ea_door_open`); Jun waits there, and after your battle his crystal
speaks out loud for the first time ("Let it go blank") and he tells it no. Behind the door, the **Silent Stacks** and
the **Echo Warden**. Beat it: the Mind Stone wakes, all six are awake, and you learn **ECHO**. Ms. Reed reads you the
finished book: the First Hand, the Blank, and the Stones set to wait for the next hand (`reed_book_read`). The Journal
ends on the edge of the finale.

## Maps

1. **The library stairs** (`library`): a door warp at (12, 3), locked (`require_flag` `reed_book_returned`) with the
   line "A rope hangs across the stairs. Only Ms. Reed can lift it." Spawn `from_archive` for the way back.
2. **The Echo Archive** (`echo_archive`, 44 x 36). Six rooms. Bottom row: the West Wing (REVEAL: an ink-fake shelf
   hides a nook), the Atrium (the stairs, Archivist Penn, the white door with five page slots) and the East Wing (GLOW:
   a reading lamp lights the dark reading room). Top row: the Floating Stacks (STEP over a starry gap; the Twin
   Readers, double), the Fallen Stacks (SMASH a fallen bookcase) and the Page Storm (STILL holds a whirlwind of pages).
   Loose pages on the floor are the "tall grass" (wild heroes Lv 40 to 43: Lex Luthor, Lara Croft, Geralt, Sung Jinwoo,
   Harley Quinn, Sukuna at night). Each lost page is a key pickup (`pickup_ea_page_*`); `EchoScenes.after_pickup` counts
   them and the fifth opens the door. An Old Reader explains the wings.
3. **The Silent Stacks** (`echo_stacks`, 22 x 18): every book blank and white. The Echo Warden (Lv 48). After it falls
   the hooded writer's last sketch shows on the lectern: a blank page with one line across it.

## The Echo Warden

- Mind Stone boss. On its turn it throws back the move your hero used last turn (`echo: true`, not ARTS or heals).
- A move used two turns in a row against it does half ("saw that coming"). Mix your moves.
- **Silence** (charged): every 5th turn. GUARD it. At half HP it turns to its last page (+1 speed).

## ECHO

Face an old thing and press talk. Five places remember the First Hand: the Route 1 pedestals, the Fork's stone faces,
the Kogane shrine altar, the Pagoda's training stones and the fused grit in Comet Hollow. Each plays a few lines once
(`heard_<id>`) and gives a small item.

## Balance (`tests/chapter6_balance.gd`, 40 seeds each)

Arriving team (starter 42, Hulk 41, three at 38 to 40) beats Archivist Penn (Lv 41) 95 to 100% and the Twin Readers
(double, Lv 38) about 90 to 100%. Jun (Lv 39, 4 heroes) 70 to 100% with the starter at 44. The usual Warden team
(starter 46, Hulk 45, three at 42 to 44) wins 90 to 100%; a rushed team (starter 43) 0 to 40%.

## Not built yet

- The Joker in Panel & Page's back room: the Joker is an Arena preview with no moves yet, so a Story version waits on
  his attacks.
- Sherlock Holmes and Doctor Fate wait on their art (Gemini prompts G60 to G63 in the plan doc).

## Polish (Dec 27 2026)

Ms. Reed's reading is a picture book now (`scripts/story/storybook.gd`), the Echo Warden folds out of blank pages the
first time you step into the Silent Stacks, its fall ends with the six Stones lighting in a ring in the order you won
them (`scripts/story/six_stones_scene.gd`), ECHO shows a golden memory of the First Hand, and the Archive has its own
song, place sound, warm light and drifting pages. See "Chapters 5 and 6 polish" in docs/IMPLEMENTATION_DECISIONS.md.

## Tests

- `tests/chapter6_test.gd`: maps, people, signs, warps, every page behind its power, the door, the library stairs,
  Ms. Reed, REVEAL / SMASH / GLOW in the Archive, the fifth page opening the door, Jun, the Warden's echo rules and its
  fall, ECHO at the Route 1 pedestals, the Journal and the Town Map.
- `tests/chapter6_balance.gd`: the Warden's rules and every Chapter 6 fight inside a wide win band.
