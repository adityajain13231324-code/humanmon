# Chapter 7: The Blank

Built on `main` on 2027-01-02 from the owner's asks "continue the work, build sm crz stuff" and "improve everything
and make better models for whatever needs upgradation". The laptop was off, so everything here was made on the cloud
machine with code (no Gemini, Flow or new ElevenLabs takes). Levels 43 to 50. It follows Chapter 6: all six Stones are
awake, Ms. Reed has read you the finished book, and the Blank it warned about is real.

## The story in one breath

Prof. Hale calls you to Comet Hollow: the crystal-shaped notch on the brass device has lit up white, and a **Tear**
has opened in the air (`ch7_tear_open`, scene `tear_opens`). West through it runs the **Fading Road**, where the grass
goes grey, then pencil, then bare paper. At the end is **Hollowmere**, the First Hand's town, erased long ago: sketched
houses, doors that are only drawn on, and faint echoes of the people going through their old days. In the square is
**the Lock**, the big brass instrument the First Hand built to hold the Blank shut. Jun is there. His crystal wants him
to open the Tear into the Blank ("a story where I win"); you battle, and after it he smashes the crystal himself
(`jun_crystal_broken`, scene `jun_choice`) and holds the door. Through the Tear is **the Blank**, a white island in
nothing, and **the Unwritten**. Beat it and the six Stones light the Lock: Hollowmere comes back in colour with its
people, music and names (`hollowmere_restored`). Head home: Mom and Ms. Reed have a word each (`ch7_home`).

## Maps

1. **Comet Hollow** (changed): Prof. Hale stands at the device after `reed_book_read`; the Tear overlay and two warps at
   the top of the crater (14, 1) and (15, 1) open with `ch7_tear_open`; spawn `from_tear`.
2. **The Fading Road** (`fading_road`, 50 x 30, drained from east to west). Every power once:
   - STEP over a ravine of bare paper (26, 11), (27, 11)
   - STILL holds a whiteout of torn scraps in the pass (18..19, 11..12)
   - REVEAL a fake hedge by the camp (40, 6) for a pickup
   - SMASH a white crystal (29, 22), the new `blank` smash kind
   - GLOW an old lantern (12, 10) to clear the fog round Satoru Gojo's grove (trust battle, joins at Lv 48)
   - ECHO an old milestone (6, 13)
   Field camp: Remy (Hale Lab) heals. Trainers: Cartographer Vell (Lv 48), the Sketch Twins (double, Lv 43), a Lost
   Walker (Lv 46). Tall grass: All Might, Vergil, Black Adam, Saitama (sleepy), Shao Kahn (proud), Sukuna (night),
   Lv 46 to 49.
3. **Hollowmere** (`hollowmere`, 40 x 32): sketched houses, the Lock (17..21, 15..16), the well, the First Hand's
   house. Prof. Hale heals. Five echo people (pale sprites) are replaced by their real selves after the boss. Three
   ECHO spots (the Lock, the First Hand's door, the well). Jun (Lv 47, six heroes) stands below the Tear at (19, 3);
   its warp needs `jun_crystal_broken`. A colour overlay and the song `hollowmere_restored` replace the sketch after
   `hollowmere_restored`.
4. **The Blank** (`the_blank`, 24 x 20): a smooth white island. The Unwritten at (12, 6).

## The Unwritten (new boss rules)

- Reality Stone at first. **It rewrites itself**: at 84, 67, 50, 34 and 17 % HP its Stone shifts (reality, space,
  time, soul, power, mind), with the sound `ch7_rewrite` and the Stone pill changing on screen. Plan a team that
  covers more than one Stone. (`shifts` and the phase key `shift`, in `character_def.gd`, `encounter_def.gd` and
  `battle_engine.gd`.)
- **Erase** (charged): every 5th turn. GUARD it.
- **The Blank fades you**: every 3rd turn your hero out loses one attack stage (`fade_every`). Early turns show a tip.
- Lv 50, 330 HP. Music `unwritten_battle`, splash `unwritten`.

## Balance (`tests/chapter7_balance.gd`, 40 seeds, autopilot plus 3 potions)

All fights inside their bands on 2027-01-02. Jun was first Lv 50 (5 to 8 % wins), now 47 (93 to 95 %). The Sketch
Twins went 47, 45, 43; the Walker 48 to 46. Gojo is a trust battle (he gives in after 2 turns). The Unwritten: usual
and ready teams 100 %, a rushed team 58 to 98 % depending on the starter.

## Tools

`tools/chapter7_kit.py` (tiles, props, sketch houses and the `drain` filter), `tools/make_chapter7_maps.py`,
`tools/add_chapter7_data.py` (enemies, moves, encounters, wild area, Journal, world map, Hopewell lines; safe to rerun),
`tools/make_unwritten.py`, `tools/make_ch7_audio.py`, `tools/make_ch7_backgrounds.py`. Story scenes are in
`scripts/story/blank_scenes.gd`; lines in `data/story/chapter7_dialogue.json`. Tests: `tests/chapter7_test.gd` and
`tests/chapter7_balance.gd`.

## Also on 2027-01-02

- The Iron Warden and Echo Warden battle sprites were redrawn with a new pixel renderer (`tools/spritelab.py`,
  `tools/make_wardens_v2.py`): lit armour plates and a real silhouette for the Iron Warden, a long coat, open book and
  page wings for the Echo Warden.
- Chapter 2's balance test now measures the Rift Warden (Lv 24 since 2026-12-21) against the team most players bring
  (with Minato); the two-hero rushed team is info only.
