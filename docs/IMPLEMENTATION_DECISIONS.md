> **OUTDATED (2026-12-01):** describes the old 2v2 prototype (kept in `old_2v2_prototype/`). Current state: `HANDOFF.md`, plan: `docs/PLAN_V2.md`.

# Implementation decisions (combat foundation)

Plan rules are used where specified. These are the gaps filled in this milestone. The rules are exercised by `tests/run_tests.gd` (26 test groups). All of them are reversible.

## Platform and presentation
- **Godot 4.7.2 stable**, GL Compatibility renderer, GDScript, no addons.
- **320×180** is a provisional layout, integer-scaled (`canvas_items` / `keep` / integer) in a 1280×720 window, with nearest filtering. 480×270 was not used.
  - The engine is UI-independent, so trying 240×160 means re-laying-out one file (`battle_screen.gd`), not duplicating the game.
- **Readability finding:** a full 2v2 battle UI at 320×180 (two enemy panels, two player panels, intents, forecasts, commands, info) uses the whole screen with 6–8 px text. **There is no room left for 64×64 battle sprites.** Text is readable at 4× (1280×720). Adding art will need one of these, which is a design decision for the owner:
  - a bigger canvas,
  - smaller sprites,
  - or a split screen (sprites in a battle view, details in a pop-up panel).
- UI is built in code from `UIKit`. Keyboard-first: arrows/WASD, Enter/Space/Z, Esc/X, Tab chart, L log. The mouse also works. No timed inputs.
- Optional damage flash, skippable playback (0.4 s per event), and a Reduced-motion toggle. Effects never touch rules.

## Damage
- `damage = round_half_up(power × ATK × Π(num) / (DEF × Π(den)))`, minimum 1. It's computed with exact integer fractions and rounded once at the end.
- **Multipliers:**
  - Matchup ×3/2 or ×3/4
  - Attunement ×6/5
  - Empower ×5/4, Weaken ×3/4
  - Expose ×5/4, Fortify ×3/4
  - Guard ×1/2, Spider-Sense ×1/2
- Strike is Neutral (×1 vs all, never attuned). Opposite Stones and same-Stone matchups are ×1.
- The Shield absorbs **after** the damage number is computed. Events record both `damage` and `hp_loss` / `absorbed`.

## Round order and timing
1. +1 Energy to everyone, active and reserve (cap 5; battles start at 1, so you plan round 1 with 2). Then enemy intents are chosen and shown.
2. Resolution order:
   1. Gauntlet Power
   2. Switches
   3. Guard
   4. The action queue
   5. End of round
3. **Queue precedence:** Haste > Quick > Normal. Within a group, faster SPD acts first and Slowed actors go last. Haste ignores Slow. Ties go to the player side, then the left slot.
4. The queue is **re-sorted after every action**. Speed Lend promotes the ally's pending action immediately.
5. **Costs** are validated at planning and **paid when the action resolves**. A canceled or fizzled action costs nothing.
6. **Switching** uses the outgoing Humanmon's action. The newcomer cannot act this round and takes hits aimed at that slot. Ally-targeted moves are slot-locked.
7. **Guard:** ×1/2 damage this round and +1 Energy. Not allowed two rounds in a row.
8. **End of round**, in this order:
   1. Delayed boss actions.
   2. Burn: 8% max HP, active Humanmons only, player side first, bypasses Shield. All Burns resolve before the win/loss check.
   3. Expiry.
   4. Guard reset.
   5. Boss phase checks.
   6. Automatic enemy replacement.
   7. The player's free KO replacements.
   8. The stalemate check at round 60.
- A simultaneous wipe of both sides is **defeat**. Round 60 without a result is **stalemate**, never a win.

## Statuses
- Durations are tracked by absolute round (`from..expires`), so reserves tick down too. The UI shows rounds left, counting the current one.
- **Refresh never stacks;** it keeps the later expiry. A Shield refresh keeps the larger amount and stores its source.
- **Stagger** cancels the target's next action. If the target already acted, it carries over to its next action. The target is then immune through the following round.
  - A boss isn't canceled; its action is **delayed** to end of round.
- **Taunt** redirects every single-target, enemy-targeting move, including status moves. If two Taunts are active, the most recently applied wins.
- **Mend:** heals 30% and removes one debuff in the order Stagger > Burn > Weaken > Expose > Slow. It targets living actives only and resolves first.
- **Haste** on an ally who is switching or guarding is rejected at planning as wasted.

## Passives
- **Captain America / Spartan Rage (HP thresholds):** checked after any HP loss the character survives.
- **Adaptive Armor (Iron Man):** Fortify after the first STRONG hit taken.
- **Storm Surge (Thor):** +2 Energy per KO.
- **Spider-Sense:** ×1/2 on damaging single-target hits only.
- **Equivalent Exchange (Edward):** gains Energy even from reserve, once per round.
- **Speed Force (Flash):** "first action" counts moves and Strike in the queue, including starting a charge. It ignores the Power, switches and Guard. Canceled or fizzled actions don't count.

## Gauntlet Charge
- Charge runs 0–3. It gains +1 for a STRONG hit (once per round, and marked as used even when Charge is already full) and +1 when an ally is knocked out.
- **Full Gauntlet** means six different Stones among six party members. It starts the battle at 1 Charge.
- Mend costs 2, Haste costs 1, and only one Power can be used per round. Charge earned during a round can only be spent the next round.

## Enemies and boss
- Enemy intent = the first affordable entry in its AI list (with optional `min_energy`), otherwise Strike. Target rules come from data (`lowest_hp_pct`, `best_matchup`, …).
- Enemy reserves replace automatically.
- **Boss:** `actions_per_round`, with phase patterns triggered at or below an HP %.
  - Cooldowns start when the intent is chosen.
  - Charged moves show "CHARGING" and release the next round.
  - Bosses don't use Energy.
- All Blot and boss-fixture stats are flagged `prototype_stats: true`. They were raised once so fights last more than one round:
  - Smudge 110/10/10/10
  - Scrawl 95/11/9/14
  - Bulk 140/12/12/6
  - Ember 100/10/10/9
  - Wilt 100/10/10/11
  - Ink Warden 300/12/12/8
- These aren't balance targets. Autopilot win counts are not evidence of fun.

## Audit: formula examples (base formula, no passives)
These are fixtures in `data/fixtures/test_content.json` and all pass:
- WE1 Repulsor Blast vs Boba = **69**
- WE2 Hulkbuster Fist vs Aerith = **63**
- WE3 Weakened Leviathan Axe vs Spider-Man = **26**

Boba, Aerith, Kratos and Vader exist only as test fixtures, not in the playable roster.

## Audit: Vader sample battle (full rules, passives ON)
- **Round 1 — discrepancy.** Spider-Sense halves Saber Strike from 43 to **22**, so Spider-Man ends at **78**, not 57. The prose forgot his passive.
- **Round 2 — consequence.** Spider-Man would take 69 at 78 HP and **survive at 9**; the prose says he is KO'd. The scenario keeps the prose's player choice (switching to Edward), so the remaining rounds stay comparable.
- **Everything else matches the prose exactly:**
  - 33 / 17
  - 23 / 14 / 15 / 44
  - 59 / 50 / 17 / 23, with phase 2 starting at 134 HP
  - 50 / 23 / 44, leaving Vader at 40
  - Edward finishes Vader in round 5
- The test asserts the corrected numbers. Spider-Sense was **not** disabled to match the prose.

## Content validation
`ContentDB` refuses to start with any of these errors and lists them on screen:
- Unknown IDs, missing fields, non-positive DEF, or more than 4 moves.
- More than one off-affinity damaging move per Humanmon.
- Humanmons with cooldown or charge moves.
- A Strike that isn't Neutral/15/0.
- Encounters that reference missing enemies.

## Story Mode (M4, 2026-12-01)
- **Story levels are separate from arena levels.** They're saved under `"story"` in the same save file. `Progression` works on the story dictionary too.
- **HP carries over (M5).** After a story battle (won or run from), each team member's HP is saved under `story["hp"]` and passed to the next battle as the `"hp"` option. Carried HP is always at least 1 and never above the hero's max (a level-up raises the max, not the HP). Missing = full HP. The Center nurse and Mom erase it (full heal). Losing also heals, because you're sent home.
- **Maps (M5).** The save names the map (`story["map"]`); only maps in `Story.MAPS` are accepted, and anything else goes back to town in front of home. Town doors are `"door"` warps (walk up into them); room exits are `"step"` warps (walk onto the doormat). You arrive on the tile next to the door, so you never land on a warp.
- **Talking across counters (M5).** If the tile in front of you is a counter, the game looks one tile further for a person.
- **Shops come later.** The Mart clerk gives 2 Small Potions once instead (flag `got_gift`).
- **Beaten Blots stay away until you leave Story Mode** (back to the title screen). That's enough for a foundation; a real respawn rule comes with Route 1.
- **Losing a story battle sends you home** with a short message. Nothing is lost.
- **Running away (YIELD)** in a story battle just returns you to the map; the Blot is still there.
- **Transform is off in Story Mode** (no `transform_unlocked` flag in the story) until the story gives it.
- **2x resolution:** tiles are 32×32 at 640×360 instead of FireRed's 16×16 at 240×160. Old 320×180 screens are drawn at 2x inside `ui_root`.

## Catching wild Humanmons (2026-12-01)
- **Catching is the only random roll.** Fights stay deterministic. The roll uses a seed from the battle's `seed` option, the turn number and the Stone, so a given battle replays the same way.
- **Formula:** 0.2 × HP factor × Stone factor × level factor, clamped to 0.05–0.95.
  - HP factor = (3·maxHP − 2·HP) / maxHP (1 at full, near 3 at 1 HP), like FireRed.
  - Stone factor: same Stone 2.0; a Stone that is super effective on it 1.4; a Stone it resists 0.6; otherwise 1.0. Uses the same Stone wheel as moves.
  - Level factor: 1 − 0.06 per level the wild one is above the active Humanmon, 1 + 0.04 per level below, clamped 0.5–1.3.
- **Each Stone once per battle.** Six tries at most, so a fight can't be won by spamming one Stone.
- **Shakes:** 3 on a catch; on a miss, how close the roll was decides 0–2 shakes (only for the animation and text).
- **Team limit 6.** With a full team you can still battle, but the Stones say the gauntlet is full.
- **A catch ends the battle** right away (result `caught`) and still gives XP like a win.
- **Wild ones are not free-mode enemies**: their moves come from their level, like the player's.
- **Instant walking:** a tap moves at once in the pressed direction (no turn-in-place tap). Bumping a wall still turns you, so you can face a counter or a person.

## Route 1 game feel (review pass, 2026-12-07)
- **Ledges are one-way hops.** A map lists `"ledges"` (a direction plus a row or cells). Each ledge cell stays blocked for walking and pathfinding; walking into it in its direction hops two tiles over it (32 ticks, the same pace walking or running, like FireRed) if the landing tile is free and isn't a warp. It can't be climbed from the other side, and walking along it never hops.
- **Running style is an option.** `settings.run_style`: "toggle" (default, tap Shift / controller X to switch; the tests and controller players rely on it) or "hold" (run only while held, FireRed).
- **Route 1 tall grass.** The leafy patches (`,` terrain) hide your legs with a strip cut from Route 1's own tufts (`grass_front` in the map) and hold wild Humanmons (area `windbreak_trail`). Its pool is the same owner-approved original cast as North Meadow; levels 4-7 to sit between Mara (6) and Kenji (7). Wilds never stand on a pickup.
- **Route trainers can see you.** A `route_battle` trainer who isn't beaten notices you when you walk into the line they're facing (up to 4 tiles, `"sight"` to change it, nothing in between): "!", they walk up and talk. The owner's friendly-match choice stays: YES starts the battle; NOT YET sends them back to their spot and they let you pass for the rest of that visit. Bosses (`route_boss`) never walk up. You're never forced to fight.
- **Sable Ink Cave is a doorway.** The fork's cave warp is a `"door"` at the painted mouth (4, 5): walk up into it. You come back out standing in front of it, facing down.
- **Kogane residents.** Sora (river), Haru (stall) and Kiku (river garden) use the existing generic sheets (kid, clerk, lady), as FireRed reuses townsfolk sprites. The river sound plays in the "water" slot, louder the closer you are to the river, on top of the normal birds / crickets.
- **Level-ups are staged the FireRed way.** After a win the XP bar on your card fills (with its sound). Each level-up plays the level fanfare and opens a stat box beside the field: first the gains (+9 HP, +2 ATK, +0 DEF, +1 SPD), then the new totals, one press each. That happens for every Humanmon in the team that levels, since they all get the XP. Every new move, SPECIAL attack, DODGE or COUNTER gets the new move fanfare and its own line ("Iron Man learned Missiles!"). Our Humanmons learn moves by level with no four-move limit, so there is no "forget a move" question. As in FireRed, a level-up also raises current HP by the HP gain (a knocked-out Humanmon stays out), and the card shows the new level and HP straight away. The wording of the lines did not change. `Progression.give_xp_events` holds the data, and `give_xp` is built from it so they can't disagree. SPECIAL attacks unlocked by level are now announced too; before, only normal moves were.
- **Route 1 is drawn from code, like Hopewell.** The Gemini Route 1 picture only imitated pixel art (soft "pixels", flat areas), so it looked blurry next to Hopewell. `tools/make_route1_art.py` redraws it with Hopewell's own kit. Everything is placed from Route 1's walk grid, so no wall, ledge, sign or grass cell moved. Woods are packed 2x2 pines with some round trees and small pines in the gaps. The pedestal clearing has mossy flagstones and six Stone pedestals. The cabin's door is shut (no doormat, no warp, as before), and a barrel stands beside it. The ledges are FireRed-style. The hill is a raised plateau with a cliff and the Lower Hollow cave: its stepped west corner (x 35-37) is woods now, still blocked as before. A rope footbridge crosses the stream. The tall grass is Hopewell's, and its front strip covers your legs. A second pass (owner's picks) added: darker patches, flower clusters, pebbles and clover in the open grass; rounded tall-grass patches with clumps and a dark rim; thicker ledges with a lip and shadow; a taller cliff with a stone arch and boulders at the cave, plus a dirt trail from the cave down to the bridge; and an oval clearing with a broken rim and a dirt path in from the trail. The Three-Way Fork followed (`tools/make_fork_art.py`, same kit, from the fork's walk grid): a grey mountain with rocky steps and Sable Ink Cave's arch, a grass terrace cliff with stone stairs up to the ridge road, the Kogane gatehouse (blue roof, its door is the warp), two plank bridges, a waterfall where the river drops over the southern terraces, and the standing-stone garden (stones two squares tall are drawn as one tall stone). The fork's `*` patches are drawn as low wildflower tufts, not tall grass, because no wild Humanmons live there and they do not hide your legs. Its tree tops are in `route1_fork_above.png`. The old fork fix-up tools were retired. Kogane Crossing (`tools/make_kogane_art.py`), Sable Ink Cave (`tools/make_sable_art.py`) and Windline Ridge (`tools/make_windline_art.py`) are drawn the same way. Kogane: blue-roofed inn, mill, two houses, clinic and tea stall placed on their doors, the river (its course traced once from the old picture into the script) under two plank bridges, a crop field, the stepping-stone river garden and a terrace cliff; the water wheel sits where the game lays its turning rim (route_life 'wheel'), with a short mill-race under it. Sable Ink Cave: grey-blue floor, tall rock faces wherever a wall rises above the floor, rock fading into the dark, the ink pool, purple crystals, a ring stained into the Ink Warden's floor, the cairn and wall etching on their sign cells, and daylight at the exit. Windline Ridge: the switchback trail cut into terraced slopes, a railed overlook above a misty mountain view, a summit meadow with a tree and a stone ring under the game's campfire, and the half-built ropeway station (deck, timber frame, drive wheel, pylon, cable car, wind sock, closed barrier). Kogane and Windline have tree-top layers (`*_above.png`). The clinic and tea-stall rooms are still the owner's Gemini pictures, like Hopewell's rooms. The old Gemini clean-up tools (`clean_corner_marks.py`, `cover_corner_patches.py`) were removed: nothing they edited is left.
- **The battle's end screen waits a moment.** "YOU WON!" / "CAUGHT!" ignores presses for 0.25 s after it appears. Without that, mashing Z through the XP lines could press Continue the instant the screen showed, so you never saw the result (the UI smoke test hit this after the Space Stone catch). The smoke test now also waits out auto-advancing lines in that loop.

## Chapter 1: Six Stones (2026-12-09)
- **Kogane Crossing is a big town now (72x56).** Drawn by `tools/make_kogane_art.py`: main street over a red bridge, paved square with the Center (red roof), Mart (blue curtain) and Inn, twelve houses, the mill and water wheel, market lane, rice paddies, a dojo, a bathhouse, and the shrine walk (three torii gates) up to the shrine and pagoda, plus a koi pond. The script checks every walkable tile is reachable and that nothing is drawn on top of water, a house or a tree (it prints PROBLEM lines). Water edges are painted smooth instead of tile steps; a road that crosses a bend in the river gets one straight bridge.
- **Money.** The save keeps `money` (shown as G). New stories and older saves start with G300. Route trainers pay 12 x their level when beaten (bosses twice that); a map NPC can set its own `prize`. Trust tests pay nothing.
- **Marts.** A clerk with `"event": "shop"` and `"shop": <id>` opens the shop screen after their lines. Stock and prices live in `data/story/shops.json` (kept out of the battle item rules on purpose). Selling pays half of the price. Left/Right picks how many (up to what you can afford, or 99 in the bag). Hopewell Mart now sells Small Potions and Ethers; Kogane Mart sells all four items. Infinity Stones are never sold.
- **Heroes who join by trust.** A map NPC with `"event": "trust_battle"` offers "Accept the test?". Winning sets its `victory_flag` and the `hero` joins at `join_level` (`Story.recruit`). Spider-Man (Lv 10) waits on the Kogane shrine court after you have a partner and is no longer in the wild grass. Kratos fights at Lv 30 at the Route 1 pedestals and joins at Lv 20, as the owner asked; he only appears once at least one Stone is awake (`stone_awake_any`). Losing a trust test works like losing a route match: you rest at the area entrance and can try again.
- **PC box.** A seventh hero goes to the box (`story.box`). After healing, the nurse offers the PC box when you have more than one Humanmon or anyone in the box. You can swap, deposit and withdraw; the last partner always stays with you, and a team holds six. A Humanmon moved to the box is fully rested when it comes back.
- **Stones wake when Wardens fall.** The six Stones start dim. `Story.WARDEN_STONES` maps a Warden's victory flag to its Stone; for now the Ink Warden wakes Reality (old saves that already beat it get Reality awake on load). An awake Stone glows on its Route 1 pedestal, the pedestal sign counts them, and the Esc menu shows "N / 6 awakened". The planned catch bonus for awake Stones is not in yet: the battle rules were being reworked in another session at the same time, so it waits for that to land.
- **Where the heroes stand.** Spider-Man stands on the shrine court just east of the inner torii gate (62,16), so the gate roof never hides him. Kratos stands on the north side of the pedestal ring (7,6) and is talked to from the south.
- **Full-screen menus over the field.** The shop and the PC box open on top of the map (`_open_overlay`), and the game saves when they close, so money and box moves are never lost.

## Battle rules v2: Pokémon-style levels (2026-12-09)
- **Why.** The owner could hit a level-20 Goku hard with a level-5 starter. The old rules grew HP, ATK and SPD by 10% a level but never DEF, so a level gap barely changed the damage. The owner asked for leveling "like Pokémon".
- **Stats (Gen 3 formulas, no IVs/EVs/natures).** The numbers in `humanmons.json` are base stats. HP = base × L / 50 + L + 10. ATK, DEF and SPD = 2 × base × 7 × L / 100 + 5 (`STAT_SCALE` 7 stands in for Pokémon's ~2× base stats, since our bases are smaller). DEF now grows with level too. Integer maths, rounded down at every step like the games.
- **Damage.** ((2L/5 + 2) × power × ATK / DEF) / 50 + 2, then: critical hit ×1.5 (1 in 24), random roll 85–100%, same-Stone bonus ×1.5, Stone chart ×2 / ×0.5, Transform ×1.5, guard ×0.5. At least 1.
- **Luck only in real (leveled) battles.** Crits and the roll happen when `levels` is given and it isn't training. Free mode (tests, no `levels`) fights at level 50 with no luck, so the old exact-number tests keep working. The roll is seeded from the battle seed, turn, attacker and hit count, so a battle with the same seed and choices replays the same.
- **XP.** 100 × enemy level / 7 per enemy (our stand-in for base XP), ×1.5 against a trainer (not wild), ×3 for a boss. Humanmons that were sent out get all of it; the bench gets half (like the Exp. Share). Level L → L+1 needs 3L² + 3L + 1 XP (the "medium fast" curve).
- **Items.** Small Potion heals 20 HP, Big Potion 60, matching the smaller HP numbers.
- **Goku's spar.** He holds back his normal hits (at most 45% of your HP, 60% on the opening strike). Only the warned, charged Kamehameha lands at full power, so blocking it still matters.
- **Trust tests (Kratos, Spider-Man).** The hero keeps their full level (Kratos stays Lv 30, as the owner asked) but holds back: one hit takes at most 25% of your max HP (`TRUST_HIT`). They yield when you bring them to half HP, which wins the test (Spider-Man; Kratos no longer does, see below). Without this a Lv 30 Kratos one-shots any Lv 12–15 team under the new formulas. A balance run (30 seeded fights each, greedy moves, 3 potions, starter alone) showed: Iron Man passes the test at Lv 11+; Captain America and Thor alone can't (Kratos resists them), so they need a second team member. Kogane's Kaito (Batman, Lv 12) is a hard wall for a lone Thor for the same reason (Batman's best move is super effective on him). Both are left as Pokémon-style team checks, not tuned away.
- **Levels.** Start Lv 5, wilds 3–7, Mara 6, Kenji 7, Spider-Man 10, Kaito 12 stay: the curve already matched Pokémon's first gym stretch. The Ink Warden goes from Lv 11 to Lv 9: with its story tuning, every starter beats it at Lv 8+ (about where you arrive after Mara and Kenji), while at Lv 11 Iron Man needed Lv 10. Balance run: every starter beats Mara and Kenji at or just above their level with potions.

## Goku walks up to you (2026-12-09)
- **Unskippable.** The first time you step into the Route 1 fork clearing with a partner (row 27 or above), Goku notices you and walks over himself: film bars slide in, the wind stops, the camera pans to him, he looks left and right, "!", then he walks up while the camera rides along between you. A short exchange (with your name), he heals your team, a power-up (golden aura, gusts, screen shake, white flash), then the big close-up and the battle. There is no "Not yet". If you back out of the battle, he doesn't walk up again on that visit; talk to him to restart.
- **Big close-ups.** `OverworldScreen.boss_splash` darkens the field, sweeps a slanted band across and slides in the opponent's full battle model (their idle animation from the battle sheet, facing you) with a name card. Goku's band is gold; Kratos gets one before his trust test at the pedestals with a red band (`SPLASH`). Reduced motion shows it still. No new art: it reuses the battle sheets.
- **Cutscene camera.** `pan_camera` / `release_camera`, `cinema_bars`, `screen_flash`, `cam_shake` and `walk_up_to_player` are on the overworld so later scenes can reuse them.

## Polish batch 1: sound, faces, Kogane life, cave detail (2026-12-10)
- **Even sound effects.** `tools/level_sfx.py` measures the file each effect really plays (the owner's pack wins, as in `main.gd`), ignoring silent tails, and writes `data/audio/sfx_levels.json`. Targets by kind: footsteps -33 dB, fast ticks (text blips, cursor) -31, menus and small field sounds -25, battle actions -21, big moments (victory, level up, item get, save, alerts) -17. Boosts never push a peak past -1 dB, so the encounter sting stops 1 dB short. `main.sfx_db()` uses the table and falls back to the old `SFX_DB`. Re-run the tool after changing a sound.
- **Background sounds.** Birds and crickets were recorded at about -40 dB and could hardly be heard, so `main.AMBIENCE_GAIN` lifts quiet loops (birds +10, crickets +9, wind +6, light rain +4). Windline's wind goes from -8 to -4 dB. The Ink Cave gets its own loop (dripping water, low rumble) instead of silence; it counts as indoors, but the "rain heard through a roof" turn-down doesn't apply there.
- **Faces for everyone who talks.** The 26 characters without a portrait get one from `tools/make_npc_portraits.py`. Kogane folk borrowed Hopewell sprites and looked like clones, so each gets its own recoloured sprite and portrait (clothes and hair turn colour; skin, browns, outlines and whites stay). Characters with their own sprite get a code-drawn bust in the flat house style. Kratos, Spider-Man and the Ink Warden use crops of their battle models. All are placeholders that owner art can replace by file name.
- **Team hints.** Kaito and Kratos now say before their fights that one Humanmon alone won't be enough, because the balance runs showed a lone Thor can't beat Kaito and a lone Captain America or Thor can't pass Kratos's test. Neither line names a Stone or a matchup (FIGHT-menu rule).
- **More people in Kogane.** Six residents on open lawns (by the paddies, the pond, the stalls, the field, east of the river, the west lawn), chosen so every neighbouring cell stays walkable and none is within 3 tiles of a door, sign, warp or another person. Their lines hint at the Blots, money, the shrine's six lantern faces and the washed-out road.
- **Cave detail.** `tools/make_sable_art.py`: purple ink veins down the walls, rock that turns cooler near the ink pool, more stalagmites and crystals, a soft violet glow round the crystals, two shafts of light from ceiling cracks and a few flat puddles. The walk grid is unchanged.

## ChatGPT batch 1: accuracy, burn and stun, trainer AI, wild areas (2026-12-10)

Goku uses the notice in his walk-up and the battle sting at transition.

Burn and stun last within the battle and survive switches. Burn ticks on active fighters, with one HP minimum. Stun skips attacks before spending PP. Salted seed rolls keep previews and replays stable. Lightning, Thunderstorm, Bolt Jab, Widows Bite and Sting Shot can stun. Missiles, Mega Beam, Flame Jet and Chaos Spin can burn.

Trainers and bosses compare damage times hit probability. A status attack within 15 percent of the best score can be preferred on a seeded 30 percent roll. Spar and charge scripts take priority.

Task 5: Authored small side pockets on the three upper maps. Reserved travel, actor and item tiles, the cave boss chamber and the pre-spar fork are excluded. The lower maps retain grass encounters.

## Journal, Town Map and Hero Codex (2026-12-10)

- **Journal (Esc menu, under GAUNTLET).** `data/story/journal.json` holds each chapter's steps and the side quests; `scripts/game/journal.gd` (`Journal`) decides what's next. A step is done when all its `done` conditions are true (a flag, `!flag`, `a|b`, `visited:<map>`, `awake:<n>`). The next step is the **first** visible step that isn't done, so doing things out of order (the Warden before Spider-Man) still shows the earliest open one. Steps after the next one are hidden, so the Journal never spoils the story. A step marked `end` is the edge of the current story (Windline Ridge for Chapter 1). Later chapters only add JSON.
- **Side quests** show once their `show` conditions are true and count finished steps. Finished quests sink to the bottom. Chapter 1 has five: the Mart gift, the Comet Hollow light (device, then Ayame), the Route 1 trainers, the Kogane dojo, and Hale's research.
- **Visited areas.** The save now keeps `visited` (map ids, cleaned on load). Rooms count as the town or route their door opens onto, found by following warps. Saves from before this are filled in from story flags (beating the Warden means you've been to the fork and the cave, and so on), so old saves get a sensible map right away.
- **Town Map.** A key item in the bag once you have a partner (no new scene; Hale's lab is where your journey starts), and Z / M in the Journal opens it on the selected line's place. `data/story/world_map.json` lists the places, their spot on screen, roads, and what's there. Red pin = where you are; gold star = the Journal's next step. Unvisited places show their name but hide wild Humanmon names. The Skysteps appear as `???` with a dotted road until a future `skysteps_open` flag. Arrow keys jump to the nearest place in that direction.
- **Hero Codex = the Humandex, upgraded** (the in-game name stays HUMANDEX). Z on a linked Humanmon now cycles: stats → Prof. Hale's field notes (`data/story/codex.json`) → alternate form, if it has one → stats. The species list moved to `HeroCodex.catalog()` so the Journal and the Humandex count the same 10 Humanmons.
- **Hale's rewards.** The plan said 5 / 10 / 20, but Story Mode has 10 Humanmons, so the marks are **3, 6 and all 10**: 2 Big Potions; 2 Ethers + 1 Revive Shard; 2 Revive Shards + 3 Big Potions. They arrive as a parcel the next time the Humandex opens (no trip to the lab), each only once (`codex_reward_*` flags). Bag counts stay capped at 99.
- **Esc menu rows** are 29 px instead of 33 so nine rows fit. Tests now find menu rows by name (`PauseMenu.ITEMS.find`) instead of counting.

## Batch 2 (built by Claude, ChatGPT was out of messages): battle feel, status, cures, held text, balance (2026-12-10)

- **Knock-out hit-stop.** A KO freezes the fainting fighter's animation for 0.12 s at 2x (`KO_HIT_STOP`, divided by the battle speed like other waits: 0.24 s at 1x, 0.06 s at 4x), then a strong shake (11 instead of 4–7) and a light flash. Reduced Motion keeps the pause, skips shake and flash. `combat_speed_regressions` checks the pause scales and that 4x adds at most 0.2 s.
- **Critical hits** always flash (even over an authored clip's own effects) and show a small orange "CRITICAL!" above the damage number. With Reduced Motion the text still shows but stays still.
- **Status badges** replace the " BRN" / " STN" text after the name: an orange BRN or yellow STN chip just left of the level. While a badge shows, the name gets 34 px less room and shrinks its font (14 down to 10 px) so long names like "Captain America" still fit; past 10 px it clips. Code-drawn for now; Gemini pack 3 job 07 has round badge icons for later.
- **Status sounds.** A miss plays `miss` (the pack's miss whoosh, same file as `dodge`, so the same +15 dB level), a burn tick plays `hit_weak` instead of the full hit, and getting stunned plays `stun` (the alert exclaim, levelled as a quiet UI sound rather than the loud `alert`).
- **Cure items.** New item kind `cure` with a `status` field: Burn Balm (burn), Jolt Tonic (stun), Clear Charm (any). Battle only, because statuses end with the battle. Using one on someone without that status is refused before the turn ("nothing to cure", "not burned", "not stunned") and costs nothing, same as a potion at full HP. A cure works on a benched teammate too (statuses stay on whoever has them).
- **Prices.** Burn Balm and Jolt Tonic cost G150 each at Kogane Mart: dearer than a Small Potion (G100) because one status can decide a fight, cheaper than an Ether (G300). Hopewell doesn't sell them (no statuses before Route 1). The Clear Charm isn't sold: one is hidden (no sprite) in the nook at (29, 1) north of the Three-Way Fork, a free cell that `run_tests` proves is walkable and reachable from the entrance.
- **Shop rows.** The shop list has 6 rows and no scrolling. Kogane now sells exactly 6 things, and at most 6 priced kinds can be sold back, so it fits today; the sell list is now cut at 6 instead of crashing if a 7th priced item is ever added. Shop scrolling is a follow-up when the item list grows.
- **Hold to speed up text.** Holding Z / Enter / Space or the left mouse button for 0.3 s (`HOLD_AFTER`) types letters 4x faster and moves a finished line on after 0.25 s. A tap still just finishes the line. Choices (YES/NO, lists) only react to a fresh press, so a held key can't pick one. The old "3x while held after 8 frames" rule is replaced. With 5 typical lines, holding takes about 35% of the time of a quick reader who taps 0.4 s after each line (`tests/dialogue_hold_test.gd`). No new setting; the Text speed help line says "Hold Z to speed through."
- **Balance check.** `tests/balance_check.gd` plays 18 Chapter 1 fights × 40 seeds with the autopilot (`BattleEngine.auto_action`), 3 Small Potions used at half HP (same rule as ChatGPT's batch-1 run). Bands come from each fight's intent, not from today's numbers: the Sable Warden is an early lesson (lone starter 60–100%), a pair should be near-safe (80–100%), Mara 60–100%, Kenji 20–100% (Flash vs Iron Man is a known hard matchup), Kratos with a team 20–100%, Goku's spar information only. The prompt's example band "5–60% for a lone starter vs the Warden" didn't fit, because the Sable Warden is weakened on purpose (7/8 HP, 7/12 ATK); real numbers are 93–100%.
- **Numbers today (not tuned):** lone starter vs Warden 93/100/100% (Iron Man/Cap/Thor); with Spider-Man 100%; Mara 93/100/100%; Kenji 68/98/100%; Goku's spar 0% for everyone (it's a lesson: his normal hits are capped, but a Lv 7 can't take him to 0); Kratos with Spider-Man 100/23/55%. Captain America's team is closest to its band edge against Kratos.

## Gemini packs 2 and 3 in the game (2026-12-10)

- **What went in now:** 29 Kogane / Route 1 faces, 2 mood faces (Hana happy, Kenji laughing, tagged on one line each), 6 Kogane walkers, the 3 cure icons, 5 battle backdrops and the painted Town Map. `tools/use_gemini_packs_2_3.py` makes them all from the owner's unzipped packs (kept in `aj folder (storing stuff)/gemini_pack_2/` and `gemini_pack_3/`, not in git).
- **What waits:** the Rival (Jun), partner walkers, Rift Warden, Skysteps / cable tower / Skystep Haven, field-power objects, Drift and Gust Blots, emotes and round badges, round-2 item icons, chapter cards, the Kogane house variety sheet, and the Skysteps / cable tower / rift arena backdrops. Each needs a part of the game that isn't built yet (or, for the house sheet, a Kogane map rebuild).
- **Mood faces that drifted are left out.** Gemini's mood sheet gave Kaito brown hair (black on his main face), drew Fumiko with Kiku's bun, and changed Sora's and Mara's clothes; Tetsu's and Ayame's are framed much closer than their main faces. Swapping to any of them mid-conversation would look like a different person, so only Hana's and Kenji's are used.
- **Backdrops:** Kaito fights on Kogane street, Spider-Man's trust test on the shrine court, wild battles on Windline Ridge on the ridge, and wild battles in the Sable cave on the cave's own backdrop (they used the meadow before). `main.STORY_BACKGROUNDS` maps an area to its backdrop. The dojo and Comet Hollow backdrops are in the game folder for when those places get battles.
- **Town Map:** the painted board replaces the drawn one. Gemini didn't place the towns exactly where the pins were, so the pins in `world_map.json` moved onto the painted places (cave, Kogane and Skysteps moved the most). The painted roads replace the drawn road lines; locked places still show "???".
- **Watermark:** Gemini's late-2026 pictures carry a bigger sparkle (radius about 22 px instead of up to 16), so `gemini_watermark.locate` now searches radii up to 28. The mood sheet's star sits on Kenji's vest where the automatic check is unsure, so it's listed in `CONFIRMED`.

## Gemini extras pack (2026-12-10)

- **Training Mode gets the training-ground backdrop** (forest clearing with three wooden posts) instead of borrowing Hopewell's. The rest of the extras pack is kept in `aj folder (storing stuff)/extras_pack/`: the Final Valley backdrop waits for a ninja boss fight; ramen / soldier pill items wait for the owner to decide what they do; the map props wait for a Kogane map rebuild; the level-up ring needs new code. The Stone badges, dialogue frame, chakra/seal/poof/spark effects, 3 sounds and the Godot script duplicate things the game already has.

## Rival Jun and the REVEAL field power (2026-12-10)

- **Jun's first appearance.** After Goku's spar (flag `route1_spar_complete`), Jun stands at the foot of the north stairs at the Three-Way Fork (23, 7). He spots you only when you're in his line of sight: up to 5 tiles straight below him and up to 4 tiles to either side (`RivalScenes.sees`), or within 2 steps in any direction. (The first version fired from anywhere above row 20, which the owner saw as "triggered from very far".) Then he walks over and battles you straight away, like a FireRed rival: no YES/NOT YET. Old saves that are already past Goku get the same scene the next time they walk through the fork. The scene lives in `scripts/story/rival_scenes.gd` (`RivalScenes`) so `main.gd` stays small.
- **Win or lose, the story goes on.** `_finish_route_trial` sets `rival_jun_1_done` either way (`rival_jun_1_won` and G400 only on a win). A loss heals your team where you stand and costs nothing, with no walk back to the entrance. If you YIELD, nothing is marked and Jun asks again, same as Goku. After the battle he says his piece (different for a win and a loss), the shard on his chest hurts him, and he walks toward the stairs and is gone for good.
- **His team counters your starter.** His lead hero's Stone is super effective on your starter's: Flash (Time) vs Iron Man, Edward Elric (Reality) vs Captain America, Batman (Mind) vs Thor. A second hero (Edward Elric, Batman or Flash) makes it a real team. Encounters `rival_jun_1_vs_<starter>` in `encounters.json`.
- **Level 6, not 7.** Balance check, lone Lv 7 starter, 40 seeds: at Lv 7 Jun won too often (player wins 13% / 28% / 23% for Iron Man / Cap / Thor); at Lv 6 the player wins 85% / 100% / 85%. A first rival battle should be beatable, and losing is free, so Lv 6. Band `rival_jun_1` is 15–100% in `tests/balance_check.gd`.
- **"Jun sends out ...!"** Trainer battles still open with "<hero> appears!" (Mara's and Kaito's too). The text comes from `battle_engine.gd`, which is ChatGPT's area; batch 4 (`CHATGPT_PROMPT_4.txt`, task 1) adds an encounter `"trainer"` name and "<Trainer> sends out <Hero>!". Done at the batch 3+4 merge: the three `rival_jun_1_vs_*` encounters have `"trainer": "Jun"`, so his battle opens with "Jun sends out ...!". He carries no potions (no `"bag"`), so his balance rows are unchanged by the trainer-healing rule.
- **REVEAL.** Once the Reality Stone is awake (the Ink Warden), facing a mossy wall with a violet shimmer and pressing Z asks "Use REVEAL?". YES melts it (ink flakes, no flakes with reduced motion) and saves the flag `revealed_<wall id>`; the wall never comes back. Before the Reality Stone, the wall only gets a hint line ("It doesn't look quite real."), so players see the walls early and come back later. When the Ink Warden wakes the Stone, two lines explain REVEAL.
- **Where the walls are.** Maps list them in `"reveal_walls"`. The cell is walkable in the map file; the overworld blocks it (`TownMap.set_blocked`) while the wall stands. Each wall closes the one-tile entrance to a small dead-end pocket that was already walkable (found by a script that looks for "only way in" cells), with an item at the far end: Hopewell (by the pond, Big Potion), Route 1 (hedge strip, Revive Shard), the fork (cliff top, Ether), Kogane (north grove, Big Potion), Sable Ink Cave (side hollow, Ether). The Big Potion pickups reuse the Small Potion pickup picture (there's no Big Potion one yet).
- **Journal:** side quest "Walls That Aren't There" shows once the Reality Stone is awake and finishes when all five are melted.

## Cutscene fixes, the Ink Warden scenes and town depth (2026-12-10)

- **People stay where the battle started.** The owner saw Goku "reset his position after battle": the map is rebuilt after every battle, so everyone went back to their spot in the map file. Now `_encounter_transition` remembers the person you're fighting (`story_session.actor_spot`: map, id, cell, facing) and `_place_npcs_for_flags` puts them back there. The spot is dropped when you change maps or the person is hidden, and right after Goku flies off. Goku now says goodbye standing next to you, then flies away from there; Mara stays where she walked to.
- **One way to start a map person's battle.** The splash/bars/notice/transition code moved into `begin_route_trial(a)` on the overworld, so the Ink Warden's cutscene can end in the same battle start as talking to a trainer. Trainers who already walked up to you don't get a second "!" sting.
- **The Ink Warden cutscenes (`scripts/story/warden_scenes.gd`).** Before you meet it, the Warden is a flat puddle in its pool. Stepping into the chamber (or talking to it) plays the meeting: the dripping stops, the ink rises (1.5x a person, a boss), a "!" bubble, a pale ring tightens around it, your gauntlet glints, and it asks "Enter the ring?". NOT YET lets you walk away (it asks again next time you come in). After you win, the battle's victory lines don't go into the plain message queue: the encounter's `"after_scene": "warden"` sends them to `story_session.after_scene`, and back on the map the Warden shudders, its ring snaps, it melts to a puddle, a red light flies into your gauntlet, the Stone lines play, and it settles as a calm, dim statue. Reduced Motion skips the movement and keeps every line.
- **Partner heroes join where they stand.** After a trust test (Spider-Man, Kratos) the hero stays on the map for a moment, says their `"after_battle"` lines from the dialogue file, turns into a light in their Stone's colour that flies into your gauntlet, and then "X joined your team" shows. Trainers say their after-battle line straight away too (before the prize).
- **Jun's departure** uses the spot he battled from, with cinema bars; Goku's goodbye has bars too.
- **Emote bubbles.** `Actor.show_emote()` now shows the owner's Gemini bubbles (`assets/ui/emotes/`: "!" "?" "..." heart, angry, music, sweat, dizzy, idea, star, check, ink). Unknown names fall back to the old drawn "!" box. Used in the Jun, Warden and partner-joining scenes.
- **Chapter 1 card.** The opening ends on the painted Chapter 1 card with "CHAPTER 1 / The Six Stones" (the journal's chapter title) before you wake up. Z skips it like the rest of the opening.
- **Town depth.** `scripts/overworld/building_depth.gd` draws, from each map's `"buildings"` list, a cast shadow to the right of and below every building (the sun is top-left), a shadow under the roof's overhang, shading on the right end of the wall and a contact shadow at its foot. It's drawn in the game, not baked into the town pictures, because re-running `tools/make_town.py` would also rewrite `hopewell_town.json` (REVEAL walls and pickups live there now). The shadows fade to 30% at night. Painted buildings with real roofs and side walls are Gemini pack 5's first two jobs (`GEMINI_ASSET_PROMPTS_5.txt`).
- **Gemini pack 3, second roll.** The owner re-rolled all of pack 3 (Drive `pack3_part1-6.zip`, kept in `aj folder/gemini_pack_3_v2`). Used: Jun's faces and walker (the new set matches each other: navy coat with teal lining), a real Kratos walker (replacing the code-drawn one), the emote sheet, the Kogane shrine and Comet Hollow battle backdrops (both fighters' spots now on one level, like the game's face-to-face battles), and the Chapter 1 card. The rest waits for the parts of the game it belongs to.

## ChatGPT batch 3

- SCAN is free and available in Story from the first fight. Arena fixtures can opt in, while Training keeps its existing picker. The scan records the active opponent with Story.note_seen, the source used by the Codex.

- Stat stages range from minus six to plus six, affect Attack, Defense and Speed, and clear on switch, KO or battle end. Shield Bash and Ward Beam raise Defense. Clever Trap and Lapse Blue lower Speed. Thunderclap lowers Attack and Mirror Feint lowers Defense. Trainer scoring gives eligible effects a small bonus, with extra weight for early raises while healthy.

- Floral Gust and Void Domain can cause sleep. It lasts one to three attempted fighter actions in leveled play and two in free mode. Switching and using a bag item remain available. Wake Bell costs G150 at Kogane. Clear Charm also cures sleep. Wake Bell has a code-drawn placeholder until Gemini pack 4.

- Mara, Kenji and Kaito carry one Small Potion. Trainers heal once per fighter below 30% HP unless the opposing fighter is at 20% HP or less. A trainer can switch once per battle from a Stone disadvantage to a live teammate at half HP or above who lacks that weakness. Wilds, Wardens, sparring and trust encounters are exempt.

- Both Mart tabs scroll through six visible rows. Keyboard and wheel move the selection, gold arrows indicate additional rows, and each purchase uses the selected row in the full list.

## ChatGPT batch 4

- Mara carries no potion by owner decision. Kenji and Kaito retain theirs. The balance check prints six Kaito matchups for information, with no win-rate band. Mara retains the 60% floor.

- Encounter trainer labels are explicit for Mara, Kenji and Kaito. The same line introduces their lead, a voluntary switch and a replacement. Boss and trust lines come from encounter type. The Rival data stays on the story branch.

- Quick Hit and Flip Kick have priority plus one. Higher priority acts first, then effective Speed, then the player on a tie. A trainer prefers a priority move with enough damage to finish the foe at the lowest roll. A self-heal restores up to its stated percentage, spends PP even at full HP and is capped at two uses per trainer fighter. Every existing move had positive power, so healing is verified with a test fixture and the live attack data keeps its original power, accuracy and PP.

- Ultimate charges by ten points for a landed direct hit or counter, on both the fighter dealing damage and the fighter taking it. Five full exchanges fill it. It stays on the bench and clears at battle end. A signature spends 100 points on execution, ignores accuracy, adds 50% move power and spends no PP. Ordinary Dodge and Stone rules apply. An Ultimate does not charge itself. Iron Man, Captain America, Thor and Spider-Man use their existing strongest moves. Story enables the mechanic, Arena can opt in explicitly, and Training and the AI never use it.

- Ink Warden gains one Defense stage after the first turn that crosses half HP while it survives. The engine emits the phase line before the stat event. The phase works in deterministic battles too and never fires after a knockout. Reduced Motion keeps the text and badge and omits the pulse. The existing charge schedule is shared by Cave and Arena as before.

## ChatGPT batch 5

- Trust encounters identify themselves with a boolean. The existing explicit battle option also activates the trust rules.

- Team-up takes the active fighter's normal priority-zero slot, uses no PP and does not mark the partner as participating for XP. Each compatible named pair boosts both hits by 20%. Either hit obeys the usual accuracy, status, critical and Stone rules. The second hit is skipped if the first resolves the opponent.

- Each G250 Kogane tonic affects the active fighter and is refused at plus six without consuming an item. Star Salve is a full HP and any-status heal in combat. Its field treatment uses the existing heal path because statuses end after combat. Its intended sale price is G1200 when it has a vendor. It is a find-only reward for now.

- The Gauntlet opens Summary, Switch Order and Cancel from a selected socket. Summary reads the same Progression stats, move unlocks and XP as the rest of Story. Switch Order keeps the existing second-socket swap.


## Chapter 1 polish: battle openings, summary page, wild moods (2026-12-11)

- **Story battle opening (FireRed style).** `scripts/ui/battle_intro.gd` draws the trainer standing where their hero will
  appear and the player seen from behind in the corner. A new first line "<Trainer> would like to battle!" waits for a
  press. The trainer slides away before "<Trainer> sends out X!". Only Story battles get it (not Arena or training),
  and reduced motion turns it off.
- **The gauntlet, not a throw (owner).** Before "Go, X!" the player raises the gauntlet (frames 1–2 of
  `player_summon.png`). The hero then steps out of a column of light in its Stone's colour, which is drawn in code for
  now (Gemini pack 7 job 04 can replace it). Later switches in a Story battle use the same light. Wild and Blot battles
  get the gauntlet but no trainer.
- **Draw order.** The trainer and the light are drawn behind the fighters, so a hero comes out of the light instead
  of being covered by it. The player is drawn in front of the fighters and under the HUD.
- **ULTIMATE backdrop.** While an ULTIMATE plays, the scene fades into a burst in the move's Stone colour
  (`assets/battle/ultimate/<stone>.png`): 0.25 s in, 1.5 s held, 0.45 s out, at the battle speed. A light dark veil
  keeps the fighters readable. Reduced motion skips it.
- **Summary page.** The SUMMARY page uses the Gemini frame:
  - the hero on a pedestal under a spotlight
  - HP / XP
  - stats + TRANSFORM / ULTIMATE
  - the four moves two by two (with "Learns at Lv N")
- **Wild moods and times.** Pool entries can add `"when"` (day / night / rain) and `"mood"`. The rules live in
  `scripts/game/wild_rules.gd` and are tested in `tests/wild_moods_test.gd`.
  - Shy heroes step away (with a faster step) when you face them within 3 tiles along a row or column (one tile off
    the line still counts), so you sneak up from the side or behind. A cornered one stays put.
  - Proud heroes that come within 4 tiles show "!", walk up to you and start the battle.
  - Sleepy heroes appear at night only, don't wander, and get a "(… is fast asleep …)" line before the battle.
  - The battle-side effect of a mood (shy may flee, proud +1 ATK, sleepy starts asleep) is ChatGPT batch 6's job. The
    map passes the mood to `main.start_wild_battle` once that function takes a 4th argument.
- **More out at once.** North Meadow and Route 1 allow 3, the Fork 2, and the cave stays at 1. Hopewell's pool stays
  original-cast only (owner note in ideas.txt). Edward Elric naps there at night (Spider-Man is a trust hero and never wild), and Flash runs Route 1 in the rain.
- **Town rebuild.** Done in its own pass after the owner saw a side-by-side mockup (see "Town rebuild" below).

## Town rebuild with the Gemini pack 5 buildings (2026-12-11)

- **What changed.** Every building in Hopewell and Kogane Crossing is now one of the owner's Gemini pack 5 pictures,
  shrunk onto the same plot (`tools/gemini_buildings.py`). Walls, streets, trees, people and signs stay where they were.
  The owner approved it from a side-by-side mockup.
- **Doors follow the picture.** Gemini drew each door in its own place, so the door tile moves to the column under the
  drawn door, and the picture is nudged sideways (at most half a tile) so the two line up exactly. Doors that moved:
  - Hopewell: Mart 40→42, Comics 49→47, Library 42→44, the Greens' house 6→7, the Parks' house 51→50.
  - Kogane: Clinic 13→12, Mart 24→25, Tea stall 21→20, Bathhouse 47→46, houses 2, 3, 5 and 11.
  Leaving a building puts you on the street below its new door.
- **Name signs.** Gemini left the shop boards blank, so a small painted plate (the old sign colours) carries the name:
  HUMANMON CENTER, HALE LAB, MART, COMICS, CAFE, SCHOOL, TOWN HALL, LIBRARY, and CENTER, MART, INN, TEA, DOJO, BATH.
- **Kogane Center keeps its red roof.** There is no red-roofed machiya in the pack, so the brown one's roof tiles are
  turned brick red in code. It stays the one red building in town, like before.
- **Hopewell Center** is now the Gemini design: a red roof with the golden gauntlet over the door (it was teal).
- **Houses in Kogane** pick a picture by roof colour (blue, brown, green, otherwise dark), and every other one is
  mirrored so the same house doesn't repeat side by side. The bathhouse is drawn a little smaller so its chimney stays
  clear of the house behind it.
- **Night lights.** Hopewell finds each building's window glass by colour and lights every pane (a few rooms stay
  dark); the porch lamps are marked by hand. Kogane's paper windows can't be told apart from its plaster by colour, so
  their boxes are listed by hand in `gemini_buildings.LOOK`. Chimney smoke now rises from the Gemini chimneys
  (your house and the cafe).
- **The map files keep later hand edits.** Both town makers now update only the building parts of an existing map
  file (buildings, door warps, the "from_" spots, smoke) and keep everything else (the west trail, the Route 1 exit,
  pickups, people's sprites, battle backgrounds). Before, re-running them would have erased those.
- **Placement and visual fixes (owner: "check placing and all, fix visual errors", "fix every white pixel leak").**
  - Shadows follow each building's own outline (a soft copy of the picture, down and to the right). The old flat bar
    was as wide as the whole plot, so it floated under Kogane houses and streaked along the Hopewell curb.
  - The old shadow overlay drawn in the game (`BuildingDepth`) is off for these two towns: the Gemini pictures are
    already shaded. The map files say `"baked_depth": true`, and other maps keep the overlay.
  - No invisible walls: a plot column that the narrower picture leaves completely empty is walkable now (26 tiles,
    such as beside the School, the Town Hall, the Kogane Inn and the bathhouse).
  - The cafe's hanging side sign is erased because it poked into the umbrella tables.
  - White sheet that the cut-out couldn't reach is cleared: under the cafe chairs, the Kogane bike, the tea stall bench
    and the library bench (`LEAKS` in `tools/use_gemini_pack_5.py`), plus pale halo pixels on every outline
    (`trim_halo`). A scan of both finished towns finds no white background touching grass. The white things left
    are drawn on purpose: flowers, tabletops, letters and the blue house's walls.



## ChatGPT batch 7

- Focused cards use a shared dark fill, gold frame, pale label and small chevron. The selected label targets WCAG-style contrast of at least 4.5:1 against its fill at full opacity. Gold ribbon headings retain their dark lettering. Pause-menu names and hints have independent baselines.

- Full-screen menu overlays fade for 150 ms. Their controls accept input during opening. Closing releases ownership immediately, so input reaches the screen below while the closing overlay fades. Reduced Motion shows and closes the menu immediately.

- Hero icons use the first existing idle pose: alpha-aware area reduction, a hard alpha edge and a one-pixel navy outline. The second frame lifts the same pose by one pixel. All 31 roster entries have icons, including Arena models.
- The PC keeps eight 30-slot pages and a matching flat box list. Missing or inconsistent layouts rebuild in flat-list order. Team members keep HP, level and XP when moved. Team healing clears active members’ carried damage only. Sort cycles through descending level, name and Stone, with name breaking ties. Box names use native text input and can be ten characters. The PC opens the Gauntlet’s existing Summary page for either a boxed or active hero.

- The three existing Gauntlet cutouts had opaque blue-gray specks next to transparency. The shared hand loader darkens those pixels once at load time, preserves the silhouette and gold, and draws on whole-pixel bounds. The windowed test samples the rim at all three sizes and captures each on dark and light backgrounds.

## ChatGPT batch 8

- The Bag keeps a scrolling window around the selected supply. Only occupied party rows receive treatment focus, and the preview continues to use the existing health and item rules.
- The Mart previews the first item when focus is on a tab. A row opens the quantity picker, where horizontal input changes one and vertical input changes ten. Confirmation applies the existing stock, cost, half-price and money cap rules. Money counters show the final amount immediately with Reduced Motion.
- Pause play time is elapsed Story time in the field and battles. It excludes the pause menu and title screen, starts from zero on older saves, and is independent of the selected game clock.
- Options keep the original stored keys. Q/E and controller shoulders jump between tabs. The tab row can also receive navigation focus. F11 still reaches the fullscreen shortcut.
- A shared passive layer queues save, pickup and PC move notices for 1.5 seconds each. Narrative pickup lines stay in the dialogue box. The clock settles at 35 percent while walking and returns after one second without motion. Summary XP counts to the current value, with immediate numbers and reduced HUD motion when Reduced Motion is on.
## ChatGPT batch 6

- The eight Shinobi learn their first two regular moves at Lv 1, the third at Lv 5 and the fourth at Lv 12 in Story. Their strongest existing signature jutsu doubles as their meter-powered Ultimate and keeps its separate PP when used from JUTSU. Training and Arena retain full Shinobi move access. The JUTSU card explains that they have no alternate form.

- An awake Stone multiplies its normal catch odds by 1.25 in leveled wild battles, before the existing 5–95% limits. A 20% throw becomes 25% and a 40% throw becomes 50%. The Stones menu marks awake Stones with a small star and the throw calls out their glow. Dim Stones, free mode and the clearing spar use their previous odds.

- Wild moods apply only in leveled wild battles. A proud hero enters at +1 Attack. A sleepy hero misses one to three attempts using the ordinary seeded sleep rule, giving the player time to throw Stones. From the end of turn 2, a live, awake shy hero has a 20% seeded chance to run. Its result is wild_fled, with no XP or recruit, and its map entry is removed. The mood line follows the ordinary wild arrival.

- SPECIAL uses the four existing 24×24 icons at native size in both looks. A disabled card dims its icon with the card. The button positions, keyboard order and when Ultimate appears stay the same.

- The Arena selector offers Lv 1, 5, 10, 20 and 30, with a fresh default of Lv 10. Left and Right cycle the choices. This is a starting floor; previously earned higher levels stay useful and opponents still match the team's average. Battle XP starts at the effective level. The setting lives in a small Arena-only config next to its profile. Confirming Reset levels clears Arena XP and restores Lv 1. Story and Training retain their own level rules.

## Field polish and batch 9 (Claude, 2026-12-13)

- Walking is 12 ticks a tile (5 tiles a second, was 16), running 7 ticks and ledge hops 26. The owner found the old walk "weird and slow". The rules stay in whole 1/60 s ticks, and the player sprite is now also drawn between ticks (`Actor.show_between`) so walking is smooth on 120/144 Hz screens. Only the drawing changes; tile timing in the tests is unchanged.
- The corner clock is a 96×28 glass chip (time, then "Day N  Weather" smaller). Running shows two small gold chevrons instead of the "RUN / Shift" badge. Indoors it shows a little lantern and "Indoors" (or "Cave"), since there's no sky to show weather.
- Door openings: every outdoor door warp has a measured doorway in `data/maps/door_frames.json` (swing, double, slide or curtain). Walking in, the door opens onto black, you walk into the dark and fade, then the screen fades. Leaving a building, you appear in the dark doorway, walk out, and the door closes behind you. The Kogane tea stall is an open counter, so it has no door. Reduced Motion skips it. Rects were measured by hand against the art; `tests/field_polish_test.gd` checks that each one sits over its warp.
- House lights at night: windows glow only in the glass and paper (not on plaster), brighter near the sill. Lamps and doorways use one smooth round pool of light (`pool()` in make_town.py, reused by make_kogane_art.py) instead of blurred squares. The red doormats under Gemini buildings were removed because they sat out on the road.
- The Sable Ink Cave is dark (`data/maps/map_glows.json`, `scripts/overworld/cave_light.gd`). Darkness covers the map with a dithered falloff in about 7 pixel steps. You carry a warm, flickering light (radius 130). Crystals glow violet, mushrooms teal and the exit spills daylight, with dust drifting in the light shafts. The HUD, dialogue and menus are drawn above it. Darkness 0.84, so the walls stay readable. Any map can be made dark by adding an entry to map_glows.json.
- The Stone ring on Route 1 is a carved stone dais: three rings of slabs, six sockets in a hexagon (a hexagon, not a six-point star, to avoid a religious symbol), channels inlaid with each Stone's colour, and two stone lanterns. Each awake Stone lights its channel at night.
- Kratos always stands in the ring (`event_if` instead of `show_if`). Before any Stone wakes he only says the ring sleeps and the Wardens hold what wakes it. His test opens once a Stone is awake. This answers the owner's "what happened to the Kratos idea": he was there, but hidden until the first Warden.
- Movement grids were checked against the art for Hopewell, Kogane, Route 1 and the cave. Hopewell and Kogane were rebuilt from their makers' plans and diffed with the saved grids. The only differences are the intended Route 1 exit and the west trail. Route 1 is painted from its own grid, and the cave was checked by eye. No mismatches found.
- Batch 9.1, the partner follows you: the lead hero walks 32 px of path behind you, using its 40×40 hero icon at 1× (about your height; 2× would be twice your size in the 640×360 view). It isn't a map occupant, so it never blocks people, doors or warps. It is hidden indoors, in cutscenes (camera not following you), while you go through a door, with the story flag `partner_hidden`, or when OPTIONS → CONTROLS → "Partner follows" is off (default on). If you are moved more than 40 px at once, it starts again behind you. Its lines are in `data/story/partner_lines.json`: a line for this map wins over a night line, which wins over a general one, and heroes without lines use `_any`. Limitation: the icons face the front, so a partner walking up still shows its face, and left is a mirror image. Proper 4-direction follower sprites are in the Gemini prompts.
- Batch 9.2 was already done in batch 6 (`WildRules`: night/rain `when`, up to 3 out on Route 1 and the Meadow, small patches at 1). No change.
- Batch 9.3: the Humandex says "Found:" with each area's rule, e.g. "Three-Way Fork (night)", generated from wild_humanmons.json. The line is cut to fit and ends "+N more" when needed. A hero you've seen but not linked shows "Seen near <first place you saw it>" (saved as `seen_where`, cleaned on load). Every catchable hero already had a field note.

## Scene walks and map feel (Claude, 2026-12-13, branch claude/feel)

- Scripted walks (Jun, Goku, trainers, townspeople) are drawn between ticks like the player, and the time left over when a tile ends carries into the next `step()` started in the same frame. Before this, each tile could pause for a frame and the walk juddered by 2–4 px. The tile rules and timings are unchanged.
- When someone walks up to you in a scene (`walk_up_to_player`), the camera glides once, timed to the walk, to the point between you and where they stop. Jun's and Goku's scenes used to start a 0.9 s pan, walk for longer, then pan again. A new `pan_camera` replaces a running one instead of fighting it.
- Jun's goodbye: he fades out over his last two steps toward the stairs while still walking, instead of stopping and then fading.
- The map-name banner is stopped when the film bars come in. Its own slide-in used to fight the slide-out and leave it half under the bar.
- The partner stays with you during story scenes. Only the Goku spar, doors, the flag and the setting hide it. It steps out of the way (fades) while a person, Blot or wild hero stands where it would be, so a hero who walks up behind you never overlaps it. Moods use the existing emote pictures, drawn beside its head because it stands right behind you: a heart when it reaches a new map with more XP than last time (you won), a star on a new level, and after 9 s standing still a bubble for how it feels (sweat at ≤25% HP, "..." at night or in rain, otherwise a note or a heart). Talking to it shows a heart. Looks only; no rule reads the mood.
- Ground effects (`scripts/overworld/field_fx.gd`), drawn in code in pixel style under the people: dust behind you when you run on sand or street, a puff on landing a ledge hop, a ripple and drops on each step in rain or storm (not in the cave), grass bits stepping into tall grass. At most 24 at once, each under half a second. Off with Reduced Motion. No sound was added: `overworld_movement_test` requires walls to block silently, so there is still no wall bump sound.
- Look-ahead camera: while you walk outdoors the view eases up to 14 px left/right or 10 px up/down toward where you are going, and settles back when you stop. Off indoors, in scenes and with Reduced Motion.
- The cave echoes: a light reverb (`cave_echo`, wet 0.14) on the master bus while a dark map from map_glows.json is shown. Every screen change removes it first, so battles and menus never echo.
- Test: `tests/field_feel_test.gd` (26 checks).

## Chapter 1 small details (Claude, 2026-12-13, branch claude/ch1-feel)

Filmed the opening and Professor Hale's starter scene from start to finish. Both play through with no errors. Changes:

- **The first controls tip** said "Hold X or Shift: run", but the default run setting is toggle. The tip is now `{run}`, filled in from the player's run setting ("Shift: run / walk" or "Hold Shift: run").
- **Hale's stone table:** the three crystals are part of the lab picture. When you pick a starter, a dark copy now covers that crystal, because its light went into your gauntlet. The two crystals still lit breathe a soft glow in their Stone's colour. The dark copies come from `tools/make_lab_crystals.py`, which recolours the crystal's own pixels, and their positions are in `data/maps/lab_crystals.json`. Code: `scripts/overworld/lab_crystals.gd`.
- **Doors sound like their kind:** the door sound plays lower for heavy double doors and higher for paper slides and cloth curtains (`DoorOpening.SOUND_PITCH`). Stepping back out of a building now plays `door_close` as the door shuts behind you. `main.sfx_pitched` logs the plain sound name, so the sound tests still match.
- **A new day:** when midnight passes while you are out, a small "Day N begins" note shows (the same toast as items).
- **Townsfolk moods:** every 7 to 14 seconds, one plain townsperson 2 to 6 tiles away may show a bubble: a music note, an idea, a heart or "...". At night outdoors it is "...", and in the rain a sweat drop. People with a battle, shop, story event or hero never get one, so a trainer's "!" is never hidden. These bubbles use their own random numbers, so encounters and wandering do not change.
- **Kept as is:** the gold-bordered name box. It is the game's style for important yes/no choices, and the starter confirm uses it too. The pale box around the night window is the painted window frame in moonlight, matching the morning frame. Kogane's lanterns already flicker, and hold-Z fast text and wild idle motion already existed.

- **Your own sounds win:** a file in `assets/sfx/gemini/` or `assets/ambience/gemini/` (ogg, mp3 or wav) named like a built-in sound replaces it (`main.owner_audio`). Music already worked this way (`assets/music/<name>.ogg` or `.mp3`). `docs/GEMINI_SOUND_PROMPTS.txt` lists every sound, jingle and loop still made from code, with a Gemini prompt for each.

Tests: `tests/field_feel_test.gd` covers the crystals, door sounds, the run tip, moods, the day change and the sound drop-in folders. `tests/every_scene_test.gd` played every Chapter 1 scene: 746 checks, 0 failures.

## Kogane houses, props and the summon burst (Claude, 2026-12-13, branch claude/ch1-feel)

- **Sharper houses:** Gemini drew the Kogane buildings small (about 250 px wide, five to a picture), and the old box shrink smeared them. Kogane buildings now shrink with a Lanczos filter and a light unsharp mask (`gemini_buildings.shrink(sharp=True)`); Hopewell is unchanged. For truly crisp houses, `docs/GEMINI_ASSET_PROMPTS_9.txt` asks Gemini for ten Kogane buildings, one per picture and drawn big.
- **House 12** sits on a 4x5 plot and now uses the small-house picture (drawn 4:5) instead of a squeezed townhouse.
- **Doors you can use:** every Kogane door cell was checked against the drawn door (they line up). Houses 1, 3 and 10 can now be entered (`tools/make_kogane_home.py`): Fumi and her cat, the Hoshi family's kitchen, and Old Tomo who makes the town's lanterns. The other houses still give their own locked-door line. Their doors open with the town's door animation (measured rects in `data/maps/door_frames.json`: two sliding doors and a cloth curtain), and the homes are on `Story.MAPS`, so the game saves inside them (without that, saving there failed).
- **No white edges:** Gemini's white background left a pale rim on cut-outs (the cherry trees, the mill's left edge). `gemini_buildings.defringe` takes the white back out of edge pixels and drops mostly-white ones; `firm_edge` gives the outer edge a slightly darker shade, like the game's own outlines. A scan of every outdoor map now finds white next to grass only where it is meant to be (flowers, pond foam, signs, stall stripes). The player's throw picture lost a white notch between the legs (`use_gemini_pack_6.no_white_bits`).
- **Pack 6 props in Kogane:** stone lanterns, lantern posts and cherry trees (every other one mirrored); night glows sit on the new lanterns (`lamp_spot`). The pack's bench (a red slab at bench size) and bamboo (thin and speckled) were tried and left out.
- **Partner bubbles:** the partner uses pack 6's bond bubbles: a flex after gaining XP, a trophy on a level up, a moon at night, a worried drop at low HP, and otherwise a note, smile, heart or sparkle.
- **Summon burst (pack 7):** at a battle start a Stone crystal appears, cracks and bursts into a column of light in the hero's Stone colour (white-hot core). The beam fires as the hero pops out. A trainer's hero now comes out of its own burst too; wild ones and Blots keep their entrance. The drawn light remains as the fallback.

Tests: `field_feel_test.gd` (the three homes in and out, the burst frames and timing) and `partner_follower_test.gd` (the bond bubbles).

## Sharper Kogane buildings and the owner's sound pack (Claude, 2026-12-13, branch claude/kogane-sound)

- **Buildings.** Gemini pack 9 drew one building per 1024 picture (pack 5 had five per sheet, about 250 px each, so they
  smeared). `tools/use_gemini_pack_9.py` cuts them out like pack 5, plus three spots of white the cut-out can't reach
  (between the persimmon branch and the roof, the bamboo fence gaps, the glow round the inn's lanterns). Only near-white
  is cleared there, so the grey roofs, the white storehouse wall and the laundry stay.
- **Which house gets which picture** (`GEMINI` in `tools/make_kogane_art.py`): inn and mill get their own (the mill's
  wheel lands on the river); houses by roof colour and plot shape: 1 slate, 2 corner, 3 indigo, 6 garden, 9 potter
  (by the tea stall), 10 lantern (the lantern home), 11 fisher (by the river), 12 small (bike and sleeping cat). Houses
  4, 5, 7 and 8 reuse one mirrored, never next to its twin. Clinic, mart, tea stall, dojo, bathhouse, shrine and pagoda
  keep pack 5 (they already had big, sharp pictures). `kg` pictures (pack 5 and 9) all get the sharpen and edge clean-up.
- **Doors follow the pictures.** Fitting puts each door on the column where Gemini drew it, so home 1's door is now
  (6, 10) and home 10's (64, 32); warps, spawns and the closed-door spots move with them. The door animations were
  measured again: homes 1 and 3 slide the lattice door together with the cloth curtain above it (the curtain parts
  as you step in; the door alone was too short for the opening rule), home 10 is an open doorway behind a curtain.
- **Sounds.** The 49 files are named exactly like the game's sounds, so they drop into the existing slots (music `.ogg`
  wins over the built-in `.wav`; effects and ambience go in `gemini/` folders, see `owner_audio`). They came 10-20 dB
  louder than the sounds they replace, so `tools/use_audio_pack.py` levels each one to its built-in sound (the per-sound
  volumes were tuned on those): loudest 100 ms for effects, loudest 300 ms for jingles and thunder, whole-file loudness
  for loops; never above -1 dB peak. Effects start on the sound (door_close, hit_time and clock_chime waited up to
  0.15 s) and fade out over their last quarter (footsteps, toggles, talk and others stopped mid-sound and clicked).
  Loops get a short blend where the end meets the start (center and lab clicked on repeat). Grass steps are cut to 92 ms
  like the built-in ones: a longer step would still be playing when the next running step starts. Checked after encoding: no
  effect starts late or ends loud, and every loop's jump is smaller than the audio's own step between samples.
- **White-edge test** (`tests/white_edges_test.py`, part of `tools/check_everything.py`; Python with numpy because it
  reads every pixel of about 400 pictures in 2 minutes). Three rules: a pale rim outside a dark outline on any cut-out
  (a pale object without an outline, like Batman's grey suit, doesn't count); pure white trapped inside a full-size
  cut-out; white touching grass on a town picture away from water (flowers, stall stripes and shore foam stay under the
  limits). Drawn effects and hero battle sheets are left out: their lightning, webs and speed lines are meant to be
  white. Each rule first runs on a picture broken on purpose. Its first run found white sheet left in five pack 6
  props not yet on any map (well, bench, red bridge, fence, fence corner); `tools/use_gemini_pack_6_world.py` now clears
  it (pure white only for the fence, whose pickets are cream paint).

## The Bamboo Grove and the Shinobi heroes in the wild (Claude, 2026-12-15, branch claude/wild-heroes)

- **Where:** a new small wild area east of Kogane (`data/maps/kogane_bamboo_grove.json`, 40x30). Kogane's main street now
  runs on out of the east gate (x 69-71, rows 34-35) into it. Inside: a trail over an arched bridge to a training
  clearing with a ring of stones, rope post, dummy, stumps and a target tree; a side path up to a jizo shrine; five
  patches of tall grass. Hana (a Kogane dojo student) trains in the clearing and gives hints. An Ether sits by the
  shrine lantern; a Revive Shard is half hidden at the south grass.
- **Art:** the owner's Gemini pack 7 pieces (props and the battle backdrop) drawn onto Kogane-style ground by
  `tools/make_bamboo_grove.py` (bamboo clumps make the forest walls, darker deeper in). Tall grass uses Route 1's blades
  with rounder patch edges. The pack 7 ground-tile sheet is not used: Kogane's own code-drawn ground keeps the two maps
  matching where you walk from one into the other. Music is Kogane's, ambience the stream and wind of Route 1.
- **Who lives there** (`data/story/wild_humanmons.json`, levels 9-12, up to 3 out): Naruto (common, proud: walks up and
  challenges you), Rock Lee (common), Sasuke (uncommon, shy), Kakashi (night only, napping), Itachi (rare, 3%, shy).
  Each has new appear / break-out / caught lines and Prof. Hale's Humandex notes (`data/story/codex.json`). They were
  already battle-ready (levels, moves by level, a Stone, an ULTIMATE); nothing in battle changed.
- **Humandex:** it now lists 15 heroes. The "every Humanmon" reward from Hale now needs all 15; anyone who already got it
  keeps it (it's a one-time flag).
- **Town Map:** the grove has its own pin east of Kogane, so the map shows where you are and that you've been.
- **Tests:** `tests/wild_moods_test.gd` now also checks, for every hero in every wild area, that a Stone can catch it,
  that it can come out at some time or weather, that it has Humandex notes, and that each area's map has enough open
  tall grass for the heroes it lets out at once.

## The Pagoda Trial and the Kogane rooms (Claude, 2026-12-15, branch claude/pagoda-trial)

The owner's tower idea, worked out in `docs/PAGODA_TRIAL_AND_KOGANE_ROOMS_PLAN.md`, with the owner's choices: it opens
after the Ink Warden, the final hero is Minato (joins at Lv 20), floor 5 is Itachi, items are allowed, and the Inn,
Dojo, Bathhouse and Shrine hall open first. Art and sounds: the owner's Gemini pack 10 (`docs/GEMINI_ASSET_PROMPTS_10.txt`).

- **Rules** (`scripts/game/pagoda.gd`): five guardian floors and the roof, one Stone each. Guardians can't be caught
  (a Stone is refused with the guardian's own line). The climb lives only in flags starting `pagoda_climb_`: losing,
  taking the stairs down, quitting to the title or loading a save clears them, so every climb starts on floor 1.
  No saving inside (the game saves at the door, before the first floor). Team damage carries from floor to floor; the
  keeper's tea heals once, after floor 5. Losing wakes you at the door, healed. Win on the roof: Minato joins (or goes to
  the PC box when the team is full), a 2000 prize and 2 Revive Shards + a Star Salve, all six lanterns stay lit, the
  doors close for good and the keeper walks you down.
- **Balance** (guardian levels 12, 13, 13, 13, 14 and Minato 16; the plan's first guess was 14-20). A whole-climb
  simulation (`tests/balance_check.gd` has the single-floor rows) with HP carried between floors and the tea after
  floor 5: at 14-20 even a Lv 15 team of four cleared it 3% of the time and Darth Vader was a wall from Lv 15 (0 wins).
  At the new levels, playing like a person (switching to a good matchup, using ULTIMATE and TEAM-UP): a Lv 13 team of
  four clears it every time, a Lv 13 team of three about a quarter to half the time, one or two heroes never. A team
  of all one Stone colour can stall on the floor that beats it; the keeper now says so before you start ("Bring a
  mixed team"). Minato still joins at Lv 20 as decided: the reward is bigger than the fight.
- **Maps** (`tools/make_pagoda_and_kogane_rooms.py`): each Gemini room is halved to 32 px a tile and gets a walk grid
  drawn by hand over it; the tool refuses to write a room where any spot, door, stair or person can't be reached.
  The red rope painted across each floor's stairs is cut into its own picture (laid over the room until the guardian
  falls) and painted out of the room underneath by copying the stair treads from above (their spacing is measured
  per floor). Stairs and doors you walk into are blocked tiles with a door warp, so they work from the tile in front.
- **On screen** (`scripts/story/pagoda_scenes.gd`): the six-lantern climb meter at the top, the floor's name on the
  owner's wooden plaque under it (instead of the usual place banner, which would cover the lanterns), the rope dropping
  and a lantern lighting after a win, the tea, and the walk down. Reduced Motion: no slides or fades, everything still
  happens. The guardians stand as glowing heroes in their Stone's colour, with their battle art.
- **Kogane rooms:** houses 1, 3 and 10 now use the owner's painted rooms; the Inn, Dojo, Bathhouse and Shrine hall can
  be entered. The Dojo's two students (Aki: Black Widow Lv 11, Jo: Rock Lee Lv 12) give one sparring match each, a
  little XP before the climb; Kaito outside already sends you there. The bathhouse attendant gives a free soak that
  heals the team. **Not built from the plan:** a paid inn rest (the innkeeper later got a free sleep instead; see
  "Three Kogane extras" below), the shrine monk's bell token (the Pagoda door simply opens once the Warden is
  beaten, and says why before that) and rematch climbs (the plan marked them "for later"). The nine other houses say
  "Nobody's home right now."
- **Town:** the five-storey pagoda picture replaces the old one; five new doors with door-opening frames
  (`data/maps/door_frames.json`). `tools/make_kogane_home.py` (the old code-drawn homes) now refuses to run unless
  given `--old`, so it can't overwrite the painted rooms.
- **Tests:** `tests/pagoda_test.gd` (rules, every floor and room map, the town door, assets) and `tests/pagoda_live.gd`
  (a whole climb on the real screens: the barred door, NO and YES, the rope, SAVE refused, a win, a loss, the tea,
  Minato joining, the walk down, then in and out of all seven rooms).
- **Room checks:** the room builder now counts people as standing in the way (as `tests/run_tests.gd` does) and checks
  every sign can be read; two people who blocked a sign were moved (the inn guest, Taro in house 3). The general room
  test now knows the Pagoda's stairs: up from the tile below, down from the tile above, and the stairs down count as
  the way out. The Dojo is 14 tiles tall, so the one-screen room limit is now 448 px tall (it scrolls a little).
- **Town pagoda picture:** a pocket of the Gemini picture's white sheet was trapped between each porch lantern and the
  wall; it is cleared the same way pack 9 cleared the inn's lanterns (`clear_leaks`, only inside two porch boxes).

## Kratos fights to the end; a stronger Ink Warden (2026-12-15)
- **Owner: Kratos only gives up at 0 HP.** His encounter (`pedestal_kratos`) has `"yields": false`, so the half-HP surrender (`_trust_surrender`) is skipped for him and you win by knocking him out; he still joins at Lv 20. He still holds back (at most `TRUST_HIT` % of your max HP per hit). Spider-Man keeps yielding at half HP. Any trust encounter can opt out the same way; `yields` must be true or false.
- **Owner: the Ink Warden is Lv 12** (was Lv 9) in `data/maps/sable_ink_cave.json`. The cave tuning (7/8 HP, 7/12 ATK) stays.
- **What that does (balance check, 40 seeds):** a lone Captain America or Thor beats the Lv 12 Warden even at Lv 8; Iron Man wins 18% at Lv 8, 50% at Lv 10 and 68% at Lv 11, and any starter with Spider-Man (Lv 10) wins every time. Kratos to 0 HP: a Lv 12 starter + Spider-Man Lv 10 wins 0-53%, a Lv 15 + Lv 13 team 60-100%, Lv 18 + Lv 16 75-100%. He is now a "come back stronger" fight; losing a trust test costs nothing and you can try again. The balance check and the cave playtest now test those fights at Lv 11 (Warden) and Lv 15 (Kratos) instead of Lv 8 and Lv 12.

## Light rims round every shrunk cut-out, fixed (Claude, 2026-12-15, branch claude/pagoda-trial)

- **What was wrong:** `shrink()` in `tools/use_gemini_packs_2_3.py` and in `tools/gemini_buildings.py` premultiplied
  colour by transparency and then let Pillow resize the picture as RGBA, which premultiplies again by itself. Every
  edge pixel that was part see-through came out up to twice too bright: a light rim round buildings, props, the
  bamboo walls (white and cyan sparkles), the Pagoda lanterns and ropes. The white-edges test missed it because the
  rim is lighter, not white. Both functions now shrink each channel on its own.
- **Rebuilt with the fix:** Hopewell (`tools/make_town.py`), Kogane (`tools/make_kogane_art.py`), the Bamboo Grove
  (`tools/make_bamboo_grove.py`) and the pack 10 pictures. Only pictures changed; the maps are the same.
- **Then rebuilt too** (branch `claude/clean-rims`): the pictures made straight from the owner's older packs, from
  the packs in `aj folder (storing stuff)`: 38 faces, 20 emote and bond bubbles, 11 item and SPECIAL icons, the 5 battle
  trainers, the REVEAL wall, and the Kratos and Rival Jun walkers (see the next section). First the five tools were run
  again with the OLD shrink: 117 of 118 pictures came out byte for byte the same, so the tools and packs are exactly
  what made the game's pictures. Then they were run with the fixed one. Every edge pixel got darker or stayed; none got
  lighter. About 2,500 pixels across the 79 pictures flip between see-through and solid at the cut-off, because the
  maths now rounds once instead of twice: single hair tips, no shape changes. The summary screen frame was left as it
  is (it was touched up by hand after the tool made it).
- **Guard:** `tests/white_edges_test.py` now checks that each shrink keeps an edge pixel its own colour, and the
  Pagoda tool refuses to save a rope with pale specks.
- **Also:** Minato has a Humandex page ("Kogane Pagoda (the roof)"), so the Humandex lists 16 heroes and Prof.
  Hale's "every Humanmon" gift needs the Pagoda cleared. Anyone who already got it keeps it.

## Three Kogane extras: the Inn's sleep, the team check at the Pagoda door, daily Dojo spars (Claude, 2026-12-15, branch claude/pagoda-trial)

- **The Inn's sleep:** the innkeeper offers a free sleep (YES / NO). On the game clock, by day it lasts until 8 PM
  (so the night heroes in the Bamboo Grove can be found), and from dusk on it lasts until 7 AM the next day. The screen
  fades to black, the team is healed, and the innkeeper says where you woke. On the PC or always-noon clock the time
  can't move, so it's just a rest that heals. `WorldTime.rest` (scripts/game/world_time.gd). Free, like the clinic.
- **The team check at the Pagoda door:** before "Begin the climb?", a paper charm warns a team that won't make it:
  fewer than three heroes, all heroes of one Stone, or a strongest hero more than one level below the first guardian
  (Lv 12). It only warns; YES still starts the climb. `Pagoda.team_warnings` (scripts/game/pagoda.gd).
- **Daily Dojo spars:** after beating Aki and Jo once, each spars again once a day for an entry fee of G100; winning
  pays G200. So a win nets G100 (one Small Potion) and a loss costs G100; both in a day pay at most G200, less than one
  first-time trainer win (G220-240) and far below the Pagoda roof (G2000), so the dojo helps but isn't a money farm.
  The partner rises with you: Aki at your strongest hero's level, Jo one above (never below 11 / 12, at most 40), so a
  win is worth about half a level around Lv 13 (277 XP of 547) and a third around Lv 20, to the hero who fought.
  "Once a day" uses the game clock's day, or today's real date on the PC and always-noon clocks; sleeping at the Inn
  moves the game day on. The fee is paid before the battle (and given back if the game can't save), and paying uses up
  that day's spar, win or lose. The save keeps the marks (`dojo_spar` in the story, cleaned on load).
  `DojoSpar` (scripts/game/dojo_spar.gd).
- **Tests:** `tests/kogane_extras_test.gd` (the rules, 38 checks) and new steps in `tests/pagoda_live.gd` (the real
  screens: the charm for a two-hero team, sleeping by day and by night, NO, the always-noon rest, a paid spar won,
  "come back tomorrow", and turned away without G100).

## Kratos and Rival Jun walkers cut in the right places (Claude, 2026-12-15, branch claude/clean-rims)

- **What was wrong:** the walking-sheet tool cut every sheet into equal thirds and squeezed each third into a 32x48
  frame. Pack 3's second roll (Kratos, Jun) has square cells, and Gemini drew the three columns in only the left three
  quarters of the sheet. So Kratos stood 4 px off his tile with a sliver of the next pose beside him, Jun jumped 8 px
  sideways as he walked, and both were squeezed to 16 px wide (everyone else is 20-22).
- **Fix:** `walker()` in `tools/use_gemini_packs_2_3.py` finds where the figures really stand (`figure_columns`). A sheet
  with 2:3 cells and centred figures is cut in thirds as before (every Kogane walker came out byte for byte the same).
  Any other sheet goes to `pixel_art_walker()`.
- **Pixel art read back as pixel art (owner: "visible pixel breaking, some missing pixel"):** a first try cut 2:3 windows
  and shrank them with the usual blending shrink, which broke Kratos's and Jun's 1-pixel outlines. These sheets are
  pixel art blown up 4.5 times (a 192x256 drawing), so `tools/pixel_grid.py` now reads the drawing back at its own size
  (one colour per art pixel, from the middle of each block; it tries the coarse grid, its half and its third and keeps
  the finest one that rebuilds the picture clearly better). Then it takes away only the white sheet joined to the edge
  of the picture (pale skin, white hair and the shirt inside the outline are never touched), and shrinks to 3/4 size
  without mixing colours: a new pixel is solid if at least half of it was, takes the colour under its middle, and on the
  outer edge takes the darkest colour it covers, so the outline stays one unbroken dark line. Each frame is then cut 32 px
  wide round its figure with the feet on line 46. The automatic edge cleaner isn't used on these two (there's no blended
  edge to clean, and it could take pale hair). Every frame was then looked at by hand at 10x on grass: no gaps in the
  outline, no missing pixels, nothing to patch. Kratos is 22-24 px wide and 42 tall, Jun 24 wide and 46-47 tall.
- **A bug found on the way:** a block hanging off the top of the picture was read as a slice like 0:-1 ("almost
  everything"), which drew a grey line over Jun's head. `native()` now clamps both ends.
- **Kratos in the middle of the ring:** he stood on tile 7 of a ring whose middle is between tiles 7 and 8. A map person
  can now have `"between": true`: drawn half a tile to the right, and standing on both tiles (`Actor.covers`), so you
  can talk to him from either side and nobody walks through his other half. Only Kratos uses it.
- **The owner's pixel editor:** `tools/pixel_editor.html` (double-click it). Open any PNG, zoom, paint, erase, pick a
  colour, fill, undo/redo, frame lines and a walking preview for 32x48 sheets, a palette of the picture's own colours,
  "hold: show original" and "mark my changes". It reads and writes PNG files itself, so no pixel changes unless you paint
  it (tested on all 762 game pictures: read exactly and saved back pixel for pixel). Chrome and Edge save over the file;
  other browsers download a copy. `Refresh-Pictures.bat` makes the game notice changed pictures (the launcher doesn't
  re-import them).
- **Guard:** `tests/white_edges_test.py` checks all 58 walking sheets: each frame's figure within 4 px of the middle and
  no more than 4 px of another pose at a frame edge (it tests itself on a sheet cut on a 24 px grid first). The left and
  right rows of every sheet were also checked to be mirror images, so nobody walks backwards.

## Every walking sheet checked by hand; 12 touched up pixel by pixel (Claude, 2026-12-16, branch claude/walker-touchup)

- **How:** all 50 walking sheets in `assets/overworld/people` were looked at on grass at 3x, then every suspect frame at
  8-10x with its pixels printed as letters. Only real gaps were changed, one pixel at a time; nothing was cleaned
  automatically.
- **Kogane elder (owner noticed missing pixels):** facing down, the automatic edge cleaner had eaten 2 pixels of white
  hair each side of the face, leaving see-through holes, and the hair had no dark outline down its sides. The hair is
  put back exactly as Gemini drew it and the outline now runs down to the face. 13 pixels per frame.
- **Route 1 tea master:** the same hair shape, the same missing outline down its sides (6 pixels per frame, facing down).
  No tool makes this sheet, so this edit is simply the picture now.
- **Lady, nurse, librarian, Kiku, the mart shopper, the painter:** the top of the hair bun touches the frame's first
  line, so it had no outline above it. That line is now the outline (5 frames each).
- **Kid, Sora, the second Kogane kid:** the white soles stand on the frame's last line with no outline under them. That
  line is now the outline (every frame).
- **Kaito:** white paper was left between his hair spikes in three walking frames (facing left and right) and as a
  white line between his legs in one. Made see-through.
- **Left as drawn:** Prof. Hale, the barista and the comics shop owner are straight crops of the artist's ready-made
  sheets in a softer style with no hard outline; their light edge pixels are the artist's shading (the comics owner's
  grey bands are headphones). Rival Jun's white bits are his cuffs. Kratos is clean.
- **Kept for good:** every fix is written down as exact pixels in `tools/hand_fixes.json` with the reason.
  `tools/apply_hand_fixes.py` puts them back, and the three tools that make these sheets (`use_gemini_packs_2_3.py`,
  `make_people.py`, `make_npc_portraits.py`) call it at the end, so remaking a sheet doesn't undo a fix.
  `tests/white_edges_test.py` fails if any fixed pixel goes missing and says which command puts it back.

## The partner no longer follows you by default (Claude, 2026-12-17, branch claude/partner-off)

- **Owner's call:** your lead hero walking behind you is now off at the start. OPTIONS → CONTROLS → "Partner follows"
  turns it on, and that choice is saved like any other setting.
- **Old saves:** they all stored "partner: on", because that was the default. Loading one switches it off once and
  marks the save (`partner_v2` in the saved settings), so if you turn it back on afterwards it stays on.
- **Unchanged:** the partner still steps aside in scenes and talks when you face it, whenever it is switched on.
- **Check:** `tests/partner_follower_test.gd` checks the new default, an old save switched off once, and a newer save
  keeping your choice.

## Settings, Pagoda and item fixes (Claude, 2026-12-18, branch claude/settings-fix)

- **Full screen (browser bug):** changing any setting used to re-apply the Fullscreen setting. In the browser that
  queues a full-screen request for the next tap, so after leaving full screen, tapping anything in Settings jumped
  back into it. Now only the Fullscreen row and F11 change the window (`main.apply_window_mode()`). The row shows the
  real state of the window, because the web page's own button and Esc can also change it. The web version always
  opens in a window.
- **Music volume:** 30 steps instead of 10 (owner's request), drawn as 30 thin bars. Still saved as 0-100, so old
  saves keep their level. Sound and World sounds keep 10 steps.
- **Pagoda PP:** move uses no longer refill between guardian battles. They carry from floor to floor
  (`story["pagoda_pp"]`, never saved) and refill with the keeper's tea after floor 5, on a loss, or on leaving.
- **Pagoda levels:** one level lower each (owner: "11 instead of 12"): floors 11 / 12 / 12 / 12 / 13, roof 15.
- **Potions and knocked-out heroes:** in the field bag a Potion could heal a hero knocked out in the Pagoda (HP 0),
  which brought them back. Potions now refuse ("Only a Revive can bring them back"); a Revive Shard can now be used
  from the field bag on a knocked-out hero, with the same HP as in battle. Battles already worked this way.
- **Starting money:** G500 instead of G300 (new stories, and old saves that never stored money).

## Story stages: people move and say new things as Chapter 1 goes on (Claude, 2026-12-18, branch claude/story-stages)

- **Owner's request:** Professor Hale "resets" to the same lines, and townspeople never move. New: map `"stages"`
  (see `docs/STORY_STAGES.md`). The last stage whose conditions hold sets the person's tile, facing, movement or hides
  them. One small function (`OverworldScreen.npc_for_story`) applies it; `_place_npcs_for_flags` uses its result.
- **Dialogue:** 147 new lines for 43 people across Hopewell, Kogane and Windline, added in front of the old ones with `if`
  conditions. No existing line was changed. Healing entries keep their `event`; Mom's one-time welcome, the Mart gift
  and Ayame's rubbing still come first (the new entries need the flag those set).
- **Cross-map moves:** Hale stands at the Route 1 pedestals between Kratos and the Pagoda; Toby does laps of the
  Hopewell plaza between Goku and the Pagoda; Traveller Nao goes to Windline Ridge after the Pagoda; Jun (`kogane_jun`,
  a talk-only person, not the battle actor) waits at the Kogane north rail after the Ink Warden.
- **Chapter hooks, words only:** Tetsu sees ink on the ropeway cable (Chapter 2); Kenta says the north rail leads to
  the old Clockspire road (Chapter 3); Vic's comics lose whole pages (the Unwritten). Nothing new opens yet.
- **Town Map:** two locked "???" pins, Skystep Haven and the North Rail (flags `skystep_haven_open`,
  `north_rail_open`, not set by anything yet).
- **Wild heroes** never appear on a tile where a stage puts someone.
- **Check:** `tests/story_stages_test.gd`; `every_scene_test.gd` now sets stage flags for its late-story pass.

## Kogane Gatehouse, the Approach, the Route 1 rockslide and locked doors (Claude, 2026-12-18, branch expansion)
- **Owner's request:** the Fork's door dropped you straight into Kogane, which felt unreal. Now the door opens into the
  Kogane Gatehouse (`kogane_gatehouse`, a room with a gatekeeper, a bench and a road map), its back curtain opens onto
  the Kogane Approach (`kogane_approach`, a short path under a torii and over a red bridge) and the Approach runs into
  Kogane's west gate. Going back works the same way. Kogane's west edge now leads to the Approach, not the Fork.
- **Locked doors:** a map can list `"locked_doors": [{"id", "cells"}]`. Each cell must be blocked. Walking up into one
  shows `doors[id]` from the dialogue (or "It's locked."), the same way a building's door does. Used for the Route 1
  survey hut (its door also keeps the closure sign for Z) and the cave mouth.
- **Route 1 cave:** the painted cave mouth is filled with a rockslide (`paint_rockslide` in `tools/make_route1_art.py`)
  and says so when you walk into it, so nobody thinks it's a missing door.
- **Check:** `run_tests.gd` (rooms and doors), `route1_travel_test.gd` walks Fork, Gatehouse, Approach, Kogane and back;
  `route1_destinations_live.gd` walks into the hut and the rockslide.

## Chapter 2: the Windline Ropeway, Skystep Haven, the Skysteps and the Rift Warden (Claude, 2026-12-18, branch expansion)
- **Owner's request:** build Chapter 2 for real, in the game's own style, with game feel; make fixing the ropeway a
  story quest with lore and a full ride. Plan and lore: `docs/WORLD_AND_ROADMAP.md`; how it plays: `docs/CHAPTER2.md`.
- **Quest flags:** `ropeway_quest_started` (Tetsu, after the Pagoda) -> `tower_gear_fixed` (beat the ink blob at the
  Gearhouse), `tower_windmill_fixed` (REVEAL the windmill hatch, then talk to Pip), `tower_anchor_fixed` (the winch,
  needs `kratos_joined` and the brake) -> `ropeway_fixed` + `skystep_haven_open` (Tetsu) -> `skysteps_open` (Pell) ->
  `rift_warden_defeated` (wakes the Space Stone through `Story.WARDEN_STONES`).
- **New talk event `ropeway_ride`:** asks, plays `scripts/story/ropeway_ride.gd` (drawn in code: the car, the three
  towers passing with a bump, clouds, the Haven floating in) and warps to the other station. Z skips to the docking;
  Reduced Motion shows a short still.
- **Map overlays:** a map can list `"overlays"` (a picture with `show_if` / `hide_if` and an optional gentle pulse). Used
  for the Rift over the Skysteps and the scar left after its Warden.
- **Beaten ink creatures fade out:** a map person with `hide_if` that you just beat (the gear blob) bursts into ink
  flakes after its lines instead of standing there until you leave.
- **Boss music:** a map person's `"music"` is passed to the battle (the Rift Warden asks for `boss`).
- **New data:** moves `rift_tear`, `fold_space`; enemy `rift_warden`; encounters `cable_gear_blot`, `skysteps_rook`,
  `skysteps_ines`, `rift_warden`; shop `haven`; wild area `skysteps` (Boba Fett, Loki, Edward Elric, rare Thor)
  with Hale's notes for Boba Fett and Loki (Gojo stays Arena-only, Spider-Man stays a trust hero).
- **Check:** `tests/chapter2_test.gd` (in `tools/check_everything.py`).

## Chapter 2 visual pass, rooms and balance (Claude, 2026-12-18, branch expansion)
- **Owner's request:** more visual clarity and detail, proper spacing, better buildings, insides and bridges, with
  textures made separately and placed. Then: run the tests, run the numbers so a normal player can win, add fun bits.
- **Chapter 2 kit:** `tools/chapter2_kit.py` draws every tile and prop as its own picture in
  `assets/overworld/kit/chapter2/` (14 tiles, 52 props: four Haven buildings, the ropeway station, the three towers,
  plaza pieces, island stones and crystals, room furniture). The map makers only place them. `tools/preview/chapter2_kit.png`
  is the contact sheet.
- **Layouts:** Skystep Haven is now 48 x 31 with a flagstone plaza, a lane in front of the south houses and a cell of
  grass around every building. Every island hangs rock from its own outline (`sky_islands.undersides` works per island,
  so a high island no longer loses its rock to the one below). Bridges are built from kit deck tiles and posts.
- **Rooms:** `tools/make_haven_rooms.py` adds `haven_workshop` (Fen, Cog the cat, the ropeway model) and `haven_lodge`
  (Big Lou rests your team). The Lodge door opens with `rift_warden_defeated`; until then Lou waits outside.
- **Overlays:** `"spin"` turns an overlay about its middle (degrees per second) and `"front"` draws it over the above
  layer. The Gearhouse window shows the brass gear once `tower_gear_fixed`; the windmill's inked sails swap for clean,
  turning ones once `tower_windmill_fixed`. Neither moves with Reduced Motion.
- **Balance (tests/chapter2_balance.gd, 40 seeds, autopilot + 3 Small Potions):** Kratos always joins at Lv 20 before
  the Anchor Cage, and Kratos is Power, which Space beats. At Rift Warden Lv 20 (HP 300, ATK 14) a usual team led by
  Thor won 0% and a rushed Captain America team 0%. Now the Warden is Lv 19 with HP 260, ATK 12: usual teams win 100%
  for all three starters, rushed teams 90% (Iron Man) and 40% (Captain America). A rushed Thor + Kratos team (two Power
  heroes only) still loses on purpose; Pell now says so in plain words. Rook went from Lv 16 to 15 (Iron Man + Kratos
  won 5%, now 73%). Skysteps wild heroes went from Lv 14-18 to 13-17 so they don't outclass the team. The ink blob,
  Ines and the Chapter 1 fights were already fair and are unchanged.
- **Secrets:** pet Cog three times for a Swift Tonic, Captain Wren gives two Big Potions after the Rift closes and
  points the telescope north at the Clockspire, a Power Tonic hides under the south lookout, and you can sign the
  Lodge guest book.
- **Chapter 2 music (owner's Google Flow songs, 2026-12-18):** every map asks for its own song with a `music_fallback`
  for when the file is missing. `MUSIC_LOOP_START` in `scripts/ui/main.gd` makes the Haven song and the Rift Warden
  theme play their intro once. `MUSIC_ONE_SHOT` plays the ropeway cue once, starting 16 s in, so the 9 s ride hears the
  soaring part and the cue settles as the car docks. Checked by recording the engine's own output across every loop
  join (seamless, no gap or click); `tests/chapter2_test.gd` checks the songs, loop points and which song each map plays.

## Chapter 3: the North Rail, Clockspire and the Stopped Tower (Claude, 2026-12-18, branch expansion)
- **Owner's request:** "make the next chapter just like this one, do another expansion in every aspect". Built to
  the Chapter 3 plan in `docs/WORLD_AND_ROADMAP.md`, at Chapter 2's size. How it plays: `docs/CHAPTER3.md`.
- **STEP (Space Stone field power).** A map's `"step_gaps"` lists gaps (cells, optional `"bridged_if"`). Open gaps are
  blocked; facing one with the Space Stone awake asks to STEP and lands on the first walkable tile within 3 tiles. The
  plan said STEP crosses broken bridges, so Hollow Gorge is a gap until Sumi's crew bridges it, and the tower's gear
  pit never closes. Marks pulse on the edges so players can see where STEP works.
- **Clock Warden rewind.** The plan said "every third turn it rewinds the last turn". Every 3rd turn clashed with its
  wind-up and made the fight a slog in simulation, so it rewinds every 5th turn (`"rewind_every": 5`) and winds up
  every 4th (`"charge_every": 4`). Rewind sets its HP back to the start of that turn; a knock-out still counts. It warns
  you a turn early, and the autopilot guards instead of attacking on rewind turns. Checked in
  `tests/chapter3_balance.gd` (the warning comes on turn 4, turn 5 undoes the damage, the Rift Warden never rewinds).
- **Dio's challenge** happens at the tower door after Tamsin's key, not after the Warden: the door is one tile wide
  and Dio stands in front of it, so he is a real gate. He joins at Lv 23 so he doesn't outlevel the team.
- **The runaway cart** checks `team_has_time` (a new derived talk flag). With a Time hero it's held still; without one
  you push. Both fix the span, so there is no dead end.
- **A talk that sets a flag refreshes the map** (`_place_npcs_for_flags()` after the flags), so story changes show at
  once. Before, they showed only after re-entering the map.
- **Static reachability test:** people with `"hide_if"` (they leave later) no longer count as walls in
  `tests/run_tests.gd`, because the Plank-Eater Blot stands on the only creek crossing until you beat it.
- **The Stopped Tower** is 20 x 18, bigger than the 448 px room rule, so it's in `LARGE_ROUTE_MAPS` like Sable Ink Cave.
- **Journal:** Chapter 1 no longer ends on Windline; it hands over to Chapter 2 once the Pagoda is cleared. Chapter 2
  (ropeway to the Rift Warden) and Chapter 3 (Kenta to Jun's rematch) are in, and a later boss marks its chapter's
  earlier steps done for old saves.
- **Balance (tests/chapter3_balance.gd, 40 seeds, autopilot + 3 Small Potions):** first pass had Clock Warden Lv 26,
  HP 300: a usual Iron Man team won 43%. Signalman Otto (Batman + Captain America, Lv 21) beat a Thor team 100% of the
  time, and Jun at Lv 25 beat Captain America and Thor teams 85%. Now: Warden Lv 24, HP 270 (usual teams 88%, 100%,
  100%; rushed teams 53%, 100%, 85%), Otto has Boba Fett + Deadpool at Lv 19 (100%), Jun is Lv 23 (93% to 100%),
  Dio's test is Lv 30. Time beats Mind, so the town's hints point Iron Man players to Aerith (Soul) in the Clock Garden.
- **Music:** four placeholder songs written in code (`tools/make_ch3_music.py`), loops with notes wrapped round so
  there's no seam, levelled to about -17 dB mean like the Chapter 2 songs. The owner's Gemini/Flow versions replace them
  by file name. Three optional `ch3_` sounds load from `assets/sfx/chapter3/`.
- **Chapter 3 cutscenes** live in `scripts/story/clockspire_scenes.gd` and each runs once by its own flag, so an old save
  that already beat the Warden still gets the town-waking scene the first time it walks into Clockspire.
- **Hide-and-seek spots** are read from the map's own `hide_spots` list (maze dead ends) and shuffled each visit; the
  kids are placed in code, and one found kid sets its flag so it stays found.
- **Hit reactions:** knockback and impact sparks are skipped for fighters whose attack clip already draws its own
  contact effect (`_studio_fx`, and sparks also skip `_authored_fx`), so the clip's colours aren't covered. A faint
  cancels a running knockback so the fighter falls from where it stands.
- **Your house redraw** keeps every warp, spawn and person where they were; only two decorative cells became solid
  (the side lamp table and the shoe rack), checked by `tests/run_tests.gd` and `every_scene`.
- **Double battles reuse the single-battle rules.** `BattleState.slots` says who is out; `active` is pointed at the
  hero acting and its target while each action is worked out, so damage, items, sleep, phases and the rewind behave
  exactly as in a single battle. The other side picks the target its best move hurts most (with a little variety and
  a preference for finishing someone off) and never switches. The player's next hero steps in automatically, in team
  order, so a double battle never stops mid-turn for a menu. `BattleEngine.take_turn` on a double battle hands the
  turn to `DoubleBattle` (the other hero uses the autopilot), so older callers keep working.
- **Two bosses charge on the same turns** in the Warden Echoes fight (both charge every 3rd turn). That keeps the tell
  readable: GUARD with both heroes on the turn after they gather power.
- **Hit-stop and the ultimate thump:** an ordinary hit keeps its single impact sound (tests check this); only an
  ultimate adds the thump.
- **Doors:** the walk-in and walk-out happen only for real door warps (not scripted warps such as the world map),
  and only when the room has a doorway below the arrival spot.
- **Staged attacks are picked from the move id** (`AttackStaging.style`): keywords decide melee, ranged (and the
  shot shape) or cast; a few names that sound ranged but are close-in (Raikiri, Chidori, Rasengan, Energy Sword) are
  listed as melee. Power-0 moves keep the in-place lunge. The hit lands at the staged contact time (dash time plus the
  sheet's hit frame, or the shot's arrival), so `tests/combat_speed_regressions.gd` now reads the contact and finish
  times from the battle instead of assuming the old fixed 0.3 s contact.
- **New heroes' other three moves** use the generic sheet row with staging; only their ultimates have clips.
- **Overlays that block** (`"blocks"` on a map overlay): the cells are walkable in the map file and blocked only while
  the overlay shows, after every overlay's cells are first freed, so two states of one shelf can share a cell. The cell
  you stand on is never blocked under you. Toggling from a puzzle fades one state out and the other in.
- **Key pickups** (`"key": true`): a story pickup sets `pickup_<id>` and says its lines; it puts nothing in the bag.
- **Clock Lane House became the Grand Library**: its closed-door line was removed from the Chapter 3 dialogue.
- **Valgrim's lesson fight is lost on purpose**: his damage to you is a share of max HP (halved by GUARD), your
  damage to him stops at 55% of his HP, and the last hero standing is held at 1 HP until his sixth move, Storm's End,
  which knocks out the whole team. A loss there goes back to the ride (no trip home, no money lost) and he heals you.

## Custom Hero: the character creator (Claude, 2026-12-19, branch expansion)
- The owner asked for "crazy" customization as its own menu option that "only changes the character". So the
  creator starts a new story (the same name entry and opening) and the only thing it changes is which pictures
  the player uses. A story without `story["avatar"]` is byte-for-byte the same as before.
- Parts are drawn in code in color channels and recolored at run time, instead of one picture per color, so any
  color works and the whole set is under 2 MB. Outlines are added per part at paint time, like make_people.py.
- The look is plain strings so a future multiplayer mode can send it as is; `AvatarLook.clean` guards every load.
- Custom Hero is a title button after the story buttons. With 8 buttons the title rows are 24 px apart (was 27/26)
  so the last one still ends above y=322.
- Details: `docs/CUSTOM_HERO.md`. Test: `tests/avatar_test.gd`.
- **Bot playthrough** (`tests/bot_playthrough.gd`): the Journal picks the next step and a short per-step plan says who
  to talk to; walking, doors, exits and the ropeway are found live from the maps. It taps the arrow keys through the
  overworld's own input path (`_press_direction` / `_release_direction`) rather than teleporting. It levels up on wild
  heroes when a boss is due, heals at the nearest Mom / Center / nurse, and saves + loads at every Journal step.
  Each run keeps the story at every step in `user://bot_checkpoints/` so `BOT_FROM=<chapter.step>` can restart there.
- **Pagoda HP after a climb:** HP 0 exists only during a climb. `Pagoda.reset` raises it to 1, as a reload already did.
- **Roster balance** is a guard rail (every hero's 1 on 1 score between 35 and 65), not a target; see
  `docs/BALANCE_ROSTER.md` for the numbers and the stat changes of 2026-12-19.
- **The hidden Creator boss** (`docs/CREATOR_BOSS.md`): a mirror match (`"mirror": true` on the encounter). At the
  start `CreatorMirror.setup` copies the player's team exactly (hero, level, moves, SPECIAL moves, arts; full HP and PP)
  onto his side, then adds the encounter's enemies (the void form) at the best hero's level minus 10, renamed with the
  player's name (`CharacterDef.renamed`; the saved data keeps "Adi"). The mirror replaces `enemy_action` with
  `CreatorMirror.plan_for` (finish a knock-out, save 1 PP arts, ULTIMATE when full, GUARD a charged ULTIMATE, switch
  out of a lethal hit at most twice, heal items when low) and picks his next fighter by matchup; the void form only
  comes out when every copy is down. While copies fight, his Final Draft (20% max HP every 5th turn, halved by GUARD,
  never a knock-out, warned the turn before) keeps a mirror from being an even fight. The team is healed before the
  fight so full-strength copies meet a full-strength team. Encounter phases can name one enemy (`"enemy"`); bosses can
  carry their own `arrival`, `rewind_text` and `rewind_warn` words. His 15 voice lines show as words every time; a
  recording plays with them only when its file is in (`res://assets/voice/creator/` or `user://voice/creator/`). He
  unlocks after every story boss (`CreatorScenes.UNLOCK_FLAGS`); a new chapter's final boss should be added to that
  list. The numbers (20%, minus 10 levels) were picked from `tests/creator_boss_test.gd`'s win rates with a smart
  player (about 34% overall) and the plain autopilot (about 1%).
- **REWIND** (`docs/REWIND.md`): the Clock Warden's power, earned with `clock_warden_defeated`
  (`Progression.battle_options` adds the `rewind` special). Once per battle the whole field goes back to the start of
  the last turn (a full `BattleState` copy saved each turn while REWIND is unused; `BattleState.restore` copies the
  values back into the same Fighter objects so the screen keeps its references). It is a free action: the opponent
  doesn't move. Luck is wound back too (same seed, same hit counter), so the same choice gives the same result; that
  keeps it from being a free reroll. Allowed in wild, trainer, boss and 2v2 battles, and on the "who's next" screen
  after a knock-out. Not in training or Valgrim's storm lesson (a story loss). A finished battle (win or loss) can't
  be rewound. A hero who stepped in during the rewound turn keeps their share of XP. There are no player-vs-player
  battles yet; when they come, REWIND should stay off there (both players would have to agree to undo).

## Place sounds (Dec 20 2026)
- A third background slot, `"place"`, sits next to `"bed"` (weather: birds, wind, rain) and `"sea"`. Each map can
  name one place loop in `data/audio/place_ambience.json` (day / night loop, loudness, and an `after` block that
  swaps loops once a story flag is set, used for Clockspire: one stuck tick while frozen, every clock ticking after
  the Clock Warden). Rain and storms lower a place loop by 6 dB. `PlaceAmbience` (scripts/overworld/place_ambience.gd)
  reads the table; `Atmosphere.update_sound` plays it. The ropeway ride plays its wind in its own `"ride"` slot.
- `main.ambience_path()` now also finds `.ogg` loops in `assets/ambience/` (track `"places/<name>"`); the owner's
  `assets/ambience/gemini/` files still win.
- Heroes have no spoken battle shouts: the owner wants only the characters' real voices or none, and real voices
  can't be used, so none were added.

## PP only refills when you heal; forced trainer battles; Minato Lv 20 (Dec 20 2026)
- Owner: "make it so pp only reset when we heal the humanmon". Move uses now carry from battle to battle like HP:
  `story["pp"]` (`Story.PP_KEY`) = {hero id: {move id: uses left}}, only moves that aren't full, kept in saves.
  `Story.clear_party_hp` (the Center, Mom, the Inn, the bathhouse, the heal after a loss, Goku, the keeper's tea)
  now refills every move too. A hero who joins or is caught starts full. Potions and Revives don't touch PP; an
  Ether-type item still refills one move in battle. SPECIAL MOVES (1 PP) and hero arts also stay used until a heal.
- The Pagoda's own carry-over key is gone (`Pagoda.PP_KEY` is `Story.PP_KEY`); leaving the Pagoda or reloading no
  longer refills moves, only healing does.
- Owner: "dont say 'try a friendly match', force the battle". Every `route_battle` trainer and boss that asked
  "Try a friendly match?" now starts the battle straight after their lines. An NPC can also set `"forced": true`
  (the Pagoda roof's Minato). Still asked: the Ink Warden ("Enter the ring?"), trust tests ("Accept the test?") and
  Pagoda floors 1-5 ("Face the guardian?").
- Owner: Minato on the Pagoda roof "was too ez": Lv 15 -> Lv 20 (map JSON and `Pagoda.FLOORS`). He joins at Lv 20 as before.
- Owner: "make the rift warden lvl 26": the Skysteps Rift Warden is Lv 26 (was 19). The Warden Echoes in Chapter 3 are unchanged.
  Then (2026-12-21) "make rift warden 24 then": Lv 24.

## Walk grids round town buildings (Claude, 2026-12-20, main)
- The owner's report: on Kogane's dirt road above houses 5 and 6, the step down onto the grass was blocked "far from
  the house". Each Hopewell and Kogane building stands on a square plot, and the town makers blocked the whole square
  (only fully empty columns were left open). The Gemini pictures are shorter or narrower than their plots: Kogane's
  low-roofed houses leave two or three rows of plain grass above the roof, so those rows were invisible walls.
- Rule: a plot cell is walkable when the picture covers at most 10% of it and you can reach it from outside the plot
  (`gemini_buildings.empty_cells`, which knows how the makers place a picture: centred across, bottom on the plot's
  bottom row). A cell with a roof edge in it (more than 10%) stays solid, so you stop where the roof starts and never
  stand on top of it. Enclosed gaps inside a building stay as they were.
- `make_town.py` and `make_kogane_art.py` use the rule, so rebuilding a town keeps it. `tools/plot_walk_cells.py`
  lists such cells and `--fix` opens them in the map files (it rewrites only the grid rows). This opened 49 cells:
  43 in Kogane (above houses 3, 5 and 9, beside house 6, the clinic, the inn, the mill, the bathhouse, the shrine
  and the Pagoda) and 6 in Hopewell (beside the school and the library). By hand: the cobbles right of the Old
  Quarter's two clocks (5,21).
- Every other map was checked against its art (a picture of each grid on its map, plus a colour check for blocked
  cells that look like open ground). What looked like a wall but isn't one: the Clockspire fountain and the Comet
  Hollow device (drawn by the game, not in the map picture), the route signboards (drawn by the game), island edges
  in Skystep Haven and the Skysteps (a one-step margin before the drop), and the Stopped Tower's ink alcove (a REVEAL
  pocket).
- Tests: `tests/walk_grid_test.py` (no blocked empty plot cell, the owner's spot) and `tests/walk_grid_live.gd`
  (walks those spots on the real overworld screen; windowed with `HUMANMON_TEST_ARTIFACTS` it saves pictures).
- Second report (same day): in the Grand Library Stacks the player stood on top of the east rolling shelf. The
  moving shelves are map overlays drawn under everyone, so walking behind their tall part drew you over them. Now an
  overlay with "blocks" (or a "foot" row) is sorted with the people at its foot row: behind it you are hidden, in
  front of it you are drawn over it, and it turns half see-through while it covers you (the east nook is still
  reached by squeezing behind the rolled shelf). "foot" was added to the Clockspire fountain (row 18) and the
  bakery's cake (row 6), and the parked rail cart on the North Rail siding now "blocks" (19,2) and (20,2).
  Static tall furniture in the rooms and towns already puts its top in the map's above layer, so it was fine.
  Test: `tests/walk_grid_live.gd` (the shelf, the fountain).
- Third report (same day): behind the Clockspire clock tower the player vanished. Roofs, treetops and towers in a
  map's above layer (and its foreground regions) hang over people walking behind them on purpose, and in 349 spots
  across the towns they hide most of you (77 in Clockspire, 66 in Hopewell, 62 in Kogane, 51 in the Bamboo Grove).
  `scripts/overworld/player_ghost.gd` (PlayerGhost): while those pictures hide at least 45% of your body, a 55%
  see-through copy of you is drawn on top of everything, so you always see where you are. Paths stay as they were.
  How much a spot hides is worked out the first time you stand there (the above layer kept at half size).

## Battle music everywhere (Dec 20 2026)
- Every battle start goes through `main.battle_music(wants)`: the fighter's own song first (a Warden's, a guardian's,
  the map's wild theme), then the shared `battle` song. If none is in yet, it still asks for the last one.
- The browser build streams most songs in `index.music.pck`. `web/split_presets.py` used to drop the chiptune `.wav`
  of every streamed song, so until that file arrived every normal battle was silent (bosses still had `boss.wav`), and
  a battle that started silent stayed silent: the loader only restarted the music when the player's old stream wasn't
  an .ogg/.mp3, and the title song left in the player is an .mp3. Now `battle.wav`, `town.wav` and the jingle `.wav`s
  stay in the main file (about 2.5 MB gzipped), `music()` swaps a playing stand-in `.wav` for the real song as soon as
  it is in (the map asks twice a second), and `main.music_pack_arrived()` picks a running battle's own song again.
  `tests/battle_music_test.gd` covers it.
- The Rift Warden and Valgrim's ropeway lesson shared one song (`valgrim_battle` didn't exist, so the lesson fell
  back to the Rift Warden's). That first Flow song is now `valgrim_battle.ogg`, and the Rift Warden has a new Flow
  theme (`tools/make_rift_warden_theme.py`).
- Owner: "make the specials have 1 pp, resets when they are healed". Every SPECIAL MOVE was already 1 PP (ContentDB
  enforces it). The shinobi signature JUTSU (Rasenshuriken, Kirin, Kamui, Tsukuyomi, Raijin Rasengan, Morning
  Peacock, Desert Burial) went from 2 PP to 1. An Ether can't refill a SPECIAL MOVE or a signature JUTSU
  (`BattleEngine.ether_can_refill`); only healing does. The arena-only Batmobile moves keep their PP and Ether.
  TRANSFORM, ULTIMATE, TEAM-UP, SCAN and REWIND are not PP moves; they stay once per battle.


## RIFT travel (Dec 20 2026)
- Owner: "fast travel is the rift option, unlocks after beating rift warden", using the map: click a place to go there.
- It lives on the TOWN MAP (BAG > KEY ITEMS, or M in the Journal). Once `rift_warden_defeated` is set, the map says
  RIFT OPEN and the info panel gets a RIFT TRAVEL button. Pick a place, then click it again, press the button or Z.
  The Rift warns instead of travelling for places you haven't been to, locked places, and the map you're on.
- Rules are pure functions in `scripts/game/rift_travel.gd` (preloaded as `RIFT`, no class_name). Each place in
  `world_map.json` names its landing spawn in `rift_spawn` (outside the healing building in towns, the entrance
  elsewhere). `OverworldScreen.rift_travel()` does the trip: blue sparks, a deep blue wash, then the next screen's
  `_on_enter` plays the landing (session `rift_arrive`). Reduced motion skips the effects.
- No Rift out of the Pagoda climb (it is done in one go) or from maps that belong to no Town Map place (the Margin).
  From a room the Rift can take you out into its own town. The first trip sets `used_rift_travel`.
- Players who beat the Rift Warden from now on hear one more line with STEP saying where the Rift travel is.
  Older saves past the Warden simply find the button on the map. Test: `tests/rift_travel_test.gd`.
- Owner: "make the enemies use special sometimes too, first special will be used by jun". Enemy heroes in story
  battles (trainers, Pagoda guardians, other story fights; not wild heroes, trust tests or the Creator, who has his
  own rules) know their SPECIAL MOVES at the same levels yours do (8, 14, 26), 1 use each per battle. AI
  (`BattleEngine._enemy_special`): use it when it would knock your hero out, half the time when below 40% HP,
  otherwise 8% a turn from turn 2. They're on once Jun's first fight is done (`rival_jun_1_done`). In that fight
  Jun's lead uses its first one on turn 2 whatever its level, holding back (at most 35% of your hero's HP), then
  two lines explain specials. Tests: tests/enemy_specials_test.gd.


## Smoother browser play (Dec 20 2026)
- Measured with `tools/perf_bench.gd` (9 busy maps by day, night and rain, plus a battle). Two costs stood out for the
  browser build: separate draw calls (Godot sends every `draw_circle`, `draw_polygon` and `draw_arc` on its own, and
  WebGL pays for each) and blending big see-through pictures over the whole screen.
- `ShapeBatch` (scripts/ui/shape_batch.gd) collects circles, polygons, lines and arcs and draws them in one call. It
  makes the same triangles RenderingServer makes (64-sided circles, the same line quads and arc strips with the same
  joints) in the same order, so the picture is unchanged. Used for fireflies, chimney smoke, rain splashes, building
  shadows, wild heroes' glow, and the gauntlet rivets, gems and sockets. Only consecutive shapes are batched, so
  nothing changes what is drawn over what. Battle menu: 126 draw calls to about 50. Bamboo Grove at night: 97 to 18.
- `SparseSprite` (scripts/overworld/sparse_sprite.gd) draws a map's roof/treetop picture and its night-lights picture
  only where they have visible pixels (64-pixel squares, worked out once per picture per game). Kogane's roofs are
  35% of the picture, its lights 21%. Skipped squares are fully transparent, so nothing on screen changes.
- Rain keeps its drops in packed arrays and draws its streaks with one `draw_multiline`. The light/shade layer and
  the corner clock only redraw when something changed; fireflies stop redrawing when none are out.
- The battle background's tint and dark band (a full-screen tint, then 6 strips, 8 in the neon theme, stacked on
  each other) are painted as one layer of side-by-side strips with the stacked colour worked out
  (`BattleScreen.draw_shade`), so each pixel is blended once. A fully opaque gold plate (`GauntletUI.plate`, every
  menu and battle card) paints only the visible part of each layer: the drop shadow outside the plate and the gold
  rings around the body, not full rectangles under it.
  The plain background behind every screen is hidden while the map or a battle is showing, since both paint the
  whole screen themselves.
- Check: `tests/fast_draw_test.gd` (needs a window) renders both ways and compares pixels: shapes may differ by at
  most 1/255 on a few pixels (Godot rounds per-corner colours a hair differently), roof and light pictures must
  match exactly on every map; the battle tint and band may differ by at most 3/255 (it measures 1/255); plates
  match to 1/255.
- Not changed: the look, the rules, effects, and how sharp the game is drawn.
- Options > Display > Graphics (owner's choice, Dec 20 2026: "keep a graphics option and performance mode"), saved
  as `settings["graphics"]`: Quality (default, as before), Balanced (the old Low effects: fewer moving effects) and
  Performance (Low effects too, and the window draws the game at 640x360 with `CONTENT_SCALE_MODE_VIEWPORT`, then
  scales the picture up by whole pixels; text is pixel-size). `low_effects` stays the switch the game reads and
  follows the Graphics choice; an old save with Low effects on opens as Balanced. On the software renderer,
  Performance roughly halves frame time (battle about 21 to 11 ms, Kogane night rain about 19 to 9 ms at 1280x720).
  Checks: `tests/settings_screen_regressions.gd`.

## Four moves per hero, the Move Reminder, full-team catches and the battle bag (Dec 20 2026)
Owner's ask: "have 4 moves only for each character, just like in pokemon, ask them to replace a move", plus "when we
catch someone when we dont have space, make them go to pc" and "when we go to items, have us open the bag".
- **Four slots** (`Progression.MOVE_SLOTS`). A hero's FIGHT moves and its SPECIAL MOVES (the 1 PP signature attacks)
  share them. FIGHT shows the FIGHT moves among the four; SPECIAL > SPECIAL MOVES shows the SPECIAL MOVES among
  them (and is hidden when none is). ULTIMATE (the meter super), Transform, REWIND and a Shinobi's JUTSU are powers,
  not moves, and take no slot; ULTIMATE works even when its move isn't one of the four.
- **The save keeps the four** in `"moves"` on the hero's record (story and Arena). `Progression.resolve_moveset`
  reads them: anything the hero can't know at its level is dropped, and an empty slot fills from the default.
- **Default four** (`Progression.default_moveset`): a new recruit, a catch with no record, an old save. Its newest
  SPECIAL MOVE (if it has one) and the FIGHT moves it learned most recently, like Pokemon's "last four learned".
  Old saves get this when they load (`Story.clean`), so a Lv 30 hero that knew 6 moves and 3 SPECIAL MOVES keeps 4
  and can remember the other 5 at the Move Reminder.
- **Learning a fifth** (`"learn"` event from `give_xp_events`): the battle screen says "X wants to learn Y. But X can
  only know 4 moves.", asks "Forget a move?" (YES first, like Pokemon), shows the four and the new one, and "1, 2
  and... Poof!". NO, Esc or picking the new move asks "Stop trying to teach it?". Answers save through
  `main.teach_move`. The new move takes the forgotten one's slot; the forgotten move's spent PP are dropped
  (`Story.forget_pp`), so it comes back full if it's ever learned again.
- **Enemies**: trainers' heroes and wild heroes know the four FIGHT moves they learned most recently at their level
  (no SPECIAL MOVES, as before); Arena enemies in free mode the newest four. Blots and bosses list at most 4
  (ContentDB refuses more). Goku's Route 1 spar uses exactly its four spar moves. The Creator copies your four.
- **Free mode** (tests and Training) still knows every move: Training is the place to try every animation.
- **Move Reminder** (`scripts/ui/move_reminder_screen.gd`): after healing, a Center nurse offers MOVES when a hero
  in the team has a move it learned and doesn't know. Pick the hero, the move, then the move to forget. Free.
- **Full team catch**: a wild battle passes `box_room`; with six heroes a Stone still works and the catch goes to the
  first empty PC box slot, healed, keeping the four moves it fought with ("Your team is full, so X was sent to the PC
  box."). `Story.add_caught` now returns "party", "box" or "".
- **Battle bag**: ITEMS opens a BAG panel with the Esc menu's pockets (SUPPLIES, STONES, KEY ITEMS). Left / Right on
  the tabs changes pocket. A wild battle opens on STONES; a Stone is thrown straight from the pocket (or says why
  not). Key items say they can't be used in battle. Esc closes the bag.
- Test: `tests/four_moves_test.gd` (rules, every hero at every level, every encounter's enemies, saves, the real
  battle screen's prompts and bag, the Move Reminder, the nurse's offer, the full-team catch message).

## Music volume curve (Dec 20 2026)
- Owner: "music is too loud even when its at 10". The slider was a plain linear gain from -7 dB, so 10 of 100 was only
  20 dB down and 50 only 6 dB down. Now it is even in decibels: 100 = -9 dB, each point 0.42 dB quieter, 0 = silent
  (`main.music_vol_db()`): 80 = -17.4 dB, 50 = -30 dB, 10 = -46.8 dB. Saved values (0-100) are kept as they are, so a
  save at 10 is now properly quiet.
- Owner: "have that scale for all those sounds aswell": the Sound slider (sound effects and voices) and the World
  sounds slider use the same even scale (`main.vol_slider_db()`: 100 = full, 0.42 dB per point, 0 = silent; 80 = -8.4
  dB, 10 = -37.8 dB). Each sound's own level (`SFX_DB`, the place loops) is unchanged on top of it.
- All three sliders now move in the same 30 steps (`SettingsScreen.VOL_STEPS`), as the music already did; saved 0-100 values
  load unchanged.

## Tower key made easier (Dec 20 2026)
- Owner: "how to get the clock key, make it easier". The tower key still comes from Tamsin's talk (flag `tower_key`),
  but walking into the clock shop without it now has her call you over and hand it to you
  (`ClockspireScenes.tamsin_calls`). The shop door sparkles until you have the key (map sparkles take an optional
  "until:<flag>"), the locked tower door names Tamsin and where her shop is, and the Journal step says the same.

## Cute sound effects (Dec 21 2026)
- Owner: "we can use cute sound effects aswell" (ElevenLabs). 17 small-moment sounds were made with ElevenLabs on the
  Starter plan and live in `assets/sfx/cute/` (`tools/make_cute_sfx.py` picks and cuts one take of four for each).
- New option OPTIONS > SOUND > Sound style: Cute (default) or Classic (the owner's GBA pack, unchanged). It switches at
  once, without a restart (`Main._apply_sfx_style`), and is saved (`sfx_style`). Sounds with no cute version, such as
  hits and footsteps, are the same in both styles.
- The takes were picked by measurement (clean start, tonal, right length), not by ear, so Classic stays one press away.
- Each cute file gets its own "cute/<name>" level from `tools/level_sfx.py`, on the same loudness targets as the
  Classic sound it replaces, and the Sound volume slider scales it the same way. Test: `tests/cute_sfx_test.gd`.

## Wild heroes everywhere, PC catches, browser music (Dec 21 2026)
- Owner: "the new characters should roam around everywhere ... as we go up the map the new character spawn chance
  increase, but even in route 1 theres a chance". `tools/spread_wild_heroes.py` keeps each newer hero's home area and adds
  it to every other grass area as a visitor (`"visitor": true`): common heroes from Route 1 (weight 1), uncommon from the
  Fork, rare (Saitama, Sukuna, Akuma...) from the Bamboo Grove at weight 1. Share of new heroes: Route 1 12%, Fork 39%,
  Cave 42%, Grove 46%, Ridge 49%, Skysteps 55%, North Rail 60%, Clockspire 62%. Hopewell stays original cast; trust
  heroes stay out. More out at once (`max_out` 3 to 6), `start_out` heroes already there when you arrive, respawn every
  5 to 11 s. The Humandex lists home areas first, so its order is unchanged.
- A catch with a full team goes to the PC box with no warning; the walk-up note only shows when the PC is full too.
- Browser music: songs and jingles use stream playback (`main.MUSIC_PLAYBACK`), not the web's default sample playback,
  which hands each whole song to the browser up front (owner: "while battling theres no music"). Bigger web audio buffer
  (`audio/driver/output_latency.web=100`). The browser console logs "music: <track>" for each song. Not checked in a real
  browser here (no export templates or browser in the build box): check the console on the next web playtest.

## Dec 21 2026: simpler move menus and open trading (owner playtest)
- Move menus (FIGHT, SPECIAL MOVES, JUTSU, ether pick): each move is a card with its Stone strip and uses as pips
  (a thin bar over 10 uses); the info panel is a chip row (Stone, power or heal, +BONUS for your own Stone) over one
  short description line. Back is a small chip in that row. Effectiveness is still never shown before the pick.
- Menus rise in over 0.16 s, card by card; reduced motion turns it off. The gold highlight still glides.
- Forget which move? shows the focused move as a big card on the right. Team SUMMARY move cells match the battle cards.
- Battle menu buttons are sized again once in the tree: a label's minimum size reads the 1 px ghost font only then,
  so Back used to grow to 84 x 31 and sit over the info panel.
- Trade: any hero can be traded. Getting a hero you already have joins the two copies (the stronger record stays,
  healed, in your copy's spot; see scripts/game/trade.gd). Messages are unchanged, so old builds stay compatible:
  an old build still ignores an offer of a hero it owns, which only means nothing can be confirmed.

## Story pass after the Dec 21 playtest (Dec 21 2026)
- Jun leaves after each scene: a talk entry can carry `"leave": [x, y]` (he walks off and fades, `walk_off`) plus a
  `set` flag that hides him for good (`kogane_jun_left`, `haven_jun_left`, `skysteps_jun_left`); a beaten rival with
  `"leaves": {"to", "flag"}` walks off after the after-battle lines (`cs_jun_left`). Tamsin moves out to the plaza and
  Bram to Clockspire once the Clock Warden falls, so neither stands in two places.
- Clock Room: you step up below the Warden (`FACE_OFF` 7,8) so the scene plays above the talk box; the Warden shakes
  and fades, and the Warden Echoes rise only after.
- Clock Warden Lv 29 (was 24). chapter3_balance bands: rushed 5+, usual 35+, a team trained a few levels 65+.
- The Rift opens (`RiftScenes`, `RiftPortal`): after the Rift Warden, a code-drawn portal over the scar, three short
  lines that teach RIFT TRAVEL, then Jun's Skysteps lines and he goes. Plays once (the after_scene is taken as it starts).
- Nurse heal text: "Health and PP are back to full." Chapter 2 and 3 talk tightened (no entry over six lines).

## TRANSFORM rides with a move (2026-12-22)
- Review fix: a turn-long TRANSFORM never paid back in 2 to 3 turn fights. The action is now
  `{"kind": "transform", "move": id}`: transform first (cost, x1.5, form stat stages), then the move in normal speed
  order, the same turn. The move is checked like a FIGHT pick. A plain `{"kind": "transform"}` still works (tests,
  Training's free form switch). Asleep: neither happens. Friend battles (`VersusBattle.clean_action`) keep the move
  when the hero knows it and has uses left. UI: SPECIAL > TRANSFORM opens the FIGHT list (mode `transform_fight`,
  form moves shown) and Back returns to SPECIAL. Numbers in `docs/BALANCE_ROSTER.md`.

## Smaller first web download: index.world.pck (2026-12-22)
- Outside review goal: a first download near 30 MB. `web/split_presets.py` now also makes `index.world.pck`:
  battle sheets of heroes outside the first cast (the Chapter 1 heroes, Goku and Kratos stay), the Shinobi Studio
  clips, the ULTIMATE bursts, the first cast's special-move strips, and the pictures only the maps from Kogane on use.
  Background sounds (`assets/ambience`) and the "menu" song move into `index.music.pck` (the menus play "title"
  until it arrives). Measured gzipped: `index.pck` 64.9 MB -> 25.2 MB; world 29.1 MB, music 52.7 MB, extra 14.5 MB.
- `scripts/web/web_music_loader.gd` downloads world first, then music, then extra. The build writes
  `data/web_deferred.json` (the world file's list; deleted after the build, never committed). `WebDeferred.listed`
  lets `CharacterDef` accept a listed sheet that isn't in yet. `Main.show_overworld()` shows "Loading the next
  area..." and waits (at most 2 minutes) when the map it opens uses a listed picture that hasn't arrived. A battle
  draws a not-yet-arrived hero as initials and swaps in the sheet when the file lands (`world_pack_arrived` ->
  `BattleScreen.web_pack_arrived`). Wild heroes whose sheet isn't in yet don't spawn. Desktop builds have no list,
  so nothing changes there. Checked by running the exported files on desktop with a slowed-down world file.


## Browser audio fix: early songs first, bigger music buffer (2026-12-23)
- Owner, Dec 23: "with goku i was fighting there was music or smth" on the web playtest, then "check all of the places and musics of all places battles and fix everything".
- Cause 1, gaps in the music: the web build has no threads, so Godot mixes the songs (stream playback, since Dec 21) between frames into a buffer that the browser plays from. `audio/driver/output_latency.web` was 100 ms (a 4096-frame buffer, about 85 ms); a frame slower than that (Goku's power-up, a battle starting, a big picture loading, a downloaded file being added) left a gap or a crackle in the song while the sound effects (browser samples) played on. It is 300 ms now (16384 frames, about 0.35 s). Only the songs and jingles go through that buffer; sound effects start as fast as before.
- Cause 2, the wrong song: since Dec 22 every song waited behind index.world.pck (29 MB), and HTTPRequest read 64 KB a frame (about 4 MB a second at 60 frames a second), so the first fights (Goku's spar on Route 1) played the chiptune stand-in and then swapped songs in the middle. `web/split_presets.py` now puts what the start of the game plays (the menu, the opening, Hopewell and its rooms, Route 1, the Sable Ink cave, the shared battle song, Goku's spar, the jingles, the weather sounds) in index.music.pck, downloaded FIRST, and later chapters' songs and place sounds in index.music2.pck, after the world file. A song no early map names goes in the second file. Downloads read 4 MB a frame. Measured on a 4 MB/s line: the early songs are in at about 7 s (was 25 s), and Goku's spar plays its own song from the start.
- A Chapter 3 save now waits for the world file behind about 24 MB of early songs.
- Friend battles start their song with `battle_music()` too, so a song file arriving mid-fight can't pick from the previous fight's list.
- Checked by measuring, not by ear: every song has a level in music_levels.json, loop seams have no jumps (the long songs fade out and start again; the chiptunes have gaps under 0.1 s), and every map and battle picks a song that exists. The Margin has no song of its own yet (it plays the Grand Library's).
- Test: tests/web_audio_split_test.py.

## World map v2: Region and Area views, live marker, fog of war, minimap (2026-12-24)
- Owner, Dec 24: "Fulll map with character tracking proper man too", as part of the Chapter 4 plan (owner's Claude Doc
  "HUMANMON Chapter 4 plan"). Built first because it helps Chapters 1 to 3 straight away.
- **Region view** (`world_map_screen.gd`): the old painted board (368 x 268) now sits on a 1280 x 800 world canvas at
  `PAINTED_AT` (x 480 to 1280), so later chapters have room to the west, north and south. Zoom steps 0.335 (most of the
  world), 0.46 (the painted board at its own size, the default) and 0.92. At the default the map looks exactly as before:
  the camera opens on the board and only moves to keep the picked place in view, and no cloud reaches onto the board.
  Land off the board is code-drawn and under cloud until a place there is visited. Places can give `"world": [x, y]`
  (spot on the canvas) instead of `"pos"`, an optional `"rect"` (the area your marker moves in) and `"hidden": flag`
  (not shown at all until then: no spoilers). Old places keep `"pos"`, converted on the fly.
- **Live marker:** your face (Custom Hero face or the usual portrait) in a gold ring with a facing arrow, placed in the
  place's area at the same relative spot as your tile on that map. Inside a room it uses the tile you went in from
  (`story["last_outdoor"]`, set by `_warp`). The screen reads the player's real cell from the overworld when opened.
- **Area view** (Tab, Q or E): the current map from its own ground and above pictures, fitted (1x) or twice as close
  (follows you, arrows pan). Fog over unexplored chunks, one gold arrow and name per way out, white dots for doors, pale
  blue STEP gaps, the Journal step's `marker` (`{"map", "cell"}`, optional) and friends online.
- **Fog of war** (`scripts/game/fog.gd`): 4 x 4 tile chunks, uncovered within 5 tiles of where you walk. Saved as
  base64 bits per map in `story["fog"]` (or `"*"` for fully uncovered). Old saves: `Fog.migrate` marks every map already
  visited as fully uncovered, once. Rooms are uncovered on entry. `Story.clean` keeps fog and `last_outdoor`.
- **Minimap** (`scripts/overworld/minimap_hud.gd`): 96 x 72 in the top-right corner under the map and menu buttons,
  4 px per tile, centred on you, fog, exits, doors, friends. Only outdoors, after you have a partner, and never in talk,
  menus or cutscenes. Setting `minimap` (OPTIONS > GAME > Minimap, default on); N toggles it.
- Shared drawing in `scripts/overworld/world_marks.gd`. Friends come from the OnlineClient if one exists (never made
  just for the map).
- Test: `tests/world_map_test.gd` (also saves screenshots with `HUMANMON_MAP_SHOTS`).

## Chapter 4 start: the cave gap, STILL, the Mire Path and its fog (2026-12-24)
- Owner, Dec 24: "Start building" on the Chapter 4 plan (owner's Claude Doc "HUMANMON Chapter 4 plan"). Full design in
  `docs/CHAPTER4.md`.
- **Cave gap** (`tools/add_chapter4_cave.py`): the pocket north of the Ink Warden's ring gets a passage (cells 7 to 8,
  rows 2 to 4). Rubble (overlay with `blocks`, `hide_if: cs_jun_left`) closes it until Jun's Chapter 3 hook, so a
  Chapter 3 player can't walk into Chapter 4 early. Row 4 is a STEP gap (no `bridged_if`: it stays a gap). Row 2 warps
  to the Mire Path. Chapter 3's last Journal step ("next") is no longer an end step: it is done when you reach the
  Mire Path, and Chapter 4 starts. Its id stays "next" so the bot playthrough still ends Chapter 3 there.
- **STILL** (`scripts/overworld/still_things.gd`): a map lists `still_things` (cells walkable in the file, blocked by the
  game while the thing moves). Facing one with the Time Stone awake asks "Use STILL?", and the thing stops for its
  `freeze` seconds (the plan's 4 for the Lantern Gate). Rule added here: it only starts again once nobody (you, your
  partner, anyone) stands on its cells, so it can never trap or push you. Nothing is saved: it moves again next visit.
  The lines that teach it are said when the Clock Warden wakes the Time Stone (new saves) or the first time you face a
  moving thing (saves that beat the Warden before this, flag `still_learned`).
- **Fog** (`scripts/overworld/mire_fog.gd`): a map's `fog` rect is covered by a tiling fog texture through a small
  shader with a clear circle round you (`clear` cells). It rolls in and out every `period` seconds (in about 55% of the
  time). Gold post glows and blue wisps draw on top. It is only looks: no cell changes, and the minimap and the Area
  view still show the boardwalks (the fog is a scare, not a maze you can lose a save in).
- **Mire Path** (`tools/make_mire_path.py`, 50 x 40): drawn from code with the new `tools/chapter4_kit.py`. The chapel
  side path ends at a sign until the Sunken Chapel is built. Trainers use existing heroes; battle backdrop is `deep_forest` until the owner's Gemini marsh backdrop
  is in. Music `mire_path` falls back to `windline_ridge` until the owner's Flow track is in.
- Test: `tests/chapter4_test.gd`.
- **Lanternwick** (`tools/make_lanternwick.py`, rooms in `tools/make_lanternwick_rooms.py`): the plan's layout. The
  houses, boats and the Lantern Tree are drawn in code (Chapter 4 kit) so the town is playable now; the plan's Gemini
  buildings can replace the pictures later without moving a cell. Doors sit on the middle cell of each footprint
  (`w // 2`), and the kit draws each door there. The Lantern Tree's lights are one overlay per Stone with
  `show_if: stone_awake_<stone>`, so they light the moment a Stone wakes and need no new code. Lanternwick's arrival
  scene lives in `scripts/story/lantern_scenes.gd`, called after Chapter 3's from `_on_enter`.
- **The Lantern Lagoon:** the "ferry game" in the plan is the trip itself plus the lagoon's three lights, each behind a
  different power (none, STEP, STILL), so the lagoon is a small test of everything you've learned. Marisol's ferry is a
  new talk event `ferry` ("ask", "to", "spawn", "ride" lines): a fade to night blue, the ride lines, a quiet warp. The
  lagoon is drawn at night in its own colours; it isn't tied to the clock, so you never have to wait for dark.
  "All three lights found" is one flag set by `LanternScenes.after_flags` whenever a talk sets flags, because a talk
  can only test single flags (`event_if`). Jun's fourth battle uses the usual `route_battle` + `leaves`, like Clockspire.
- **The Fog Maze's oil:** the plan says the lamp "runs out" but not what that costs. Smallest rule that keeps it a
  puzzle and never a trap: running dry only sends you back to the last lantern you used (or the way in), with a full
  lamp; nothing is lost. The lamp counts steps, not seconds, so standing still to think is free. Lanterns are placed
  along the way through so a full lamp always reaches the next one with room to spare (checked in
  `tests/chapter4_test.gd`). The oil lives in `scripts/overworld/grove_oil.gd` and the map's `oil` field; the
  darkness is the cave's own `CaveLight` (`map_glows.json`), with your light shrinking as the oil burns.
- **The Mirror Hall's Reflection:** the plan says "your reflection moves mirrored" and "STILL freezes it". Rules picked:
  it mirrors left and right only (up stays up), it moves only when you actually take a step, a wall on its side
  stops it but not you, and it never crosses the glass. STILL is used by facing the glass (there is no other thing to
  face), with the same 6 seconds as other STILL things. MATCH and the gateways put it back across from you so no
  room can become unwinnable. `tests/chapter4_test.gd` searches every room: rooms 1 and 2 can be solved by walking,
  room 3 only with STILL. Its plates use one flag each (`mh_plate_N`), which the gates' overlays hide on.
- **Rooms of a Journal region:** a map that isn't a World Map place counts as the place its first warp leads to (the
  Mirror Hall counts as the Fog Maze), so "visited:" can't tell them apart. Steps inside the Mirror Grove use flags
  (`mh_entered`, set by `LanternScenes.on_enter`) instead.
- **The Lantern Warden's Reflections:** the plan says the Reflection uses the Creator's copying code. It copies the
  same way (hero, moves, specials) but stays out of `CreatorMirror` itself, which also turns on the Creator's own AI,
  his Final Draft and his switching; the Reflection uses the normal enemy AI. "Two levels lower" is the plan's;
  70% HP and 85% attack were picked from `tests/chapter4_balance.gd` (a full-strength copy beside a Lv 34 boss made
  the fight a coin toss for the usual team). An encounter lists the copies as the stand-in enemy
  `lantern_reflection` (a real character entry, so the content checks pass), and the battle swaps in the copy.
- **Lantern Draw** does no damage: it is the Warden's charged move, so the existing charge-and-warn turn order and
  GUARD tip apply unchanged; the move itself only drains the target's ULTIMATE meter and heals the Warden 10%, and a
  GUARD blocks all of it. It is handled in `DoubleBattle.take_turn` (the fight is always a double).
- **Boss phases in a mixed fight:** content checks used to require every enemy in an encounter with phases to be a
  boss. A phase that names its boss ("enemy") now only needs that one to be a boss; a phase with no "enemy" still
  needs all of them to be.
- **GLOW**, in this first part: the plan names GLOW but says only that it lights spirit lanterns later. The smallest
  useful rule now: once the Soul Stone wakes, your own light never runs down in the Fog Maze (`glow_learned`). Spirit
  lanterns and GLOW spots elsewhere come with the side content.
- **Flick and Constantine join after the Warden** in the plan; both wait on the owner's hero art (G30, G32), so the
  relighting scene doesn't recruit anyone yet.

### Chapter 4 side content

- **STILL on things that only turn:** the Kogane water wheel and the windmill's vanes were already moving pieces of
  their maps (a turning rim, a spinning overlay). A STILL thing can now name them in `"pauses"` (an overlay by its
  texture path, or a node by name) and stops them while it holds. Freezing also takes the green STILL tint, so the
  stopped piece shows it.
- **The windmill ledge** stays blocked until STILL holds the vanes. The vanes turn day and night, so there is no
  "show_if": the ledge is a STILL spot from the moment you have STILL.
- **Pickups under a STILL thing:** a pickup in a STILL thing's cells can only be taken while it is held (the
  Gear Hall's pendulum stands on its shard). Otherwise you could reach through the swinging pendulum.
- **GLOW spots:** the plan says "GLOW lights spirit lanterns" and "GLOW spots in old places" without saying how. The
  smallest rule: a GLOW spot is a solid thing you face and press on; without GLOW it says what it is, with GLOW it
  asks, then lights (a flag), maybe gives items, and may open cells. It stays lit.
- **Spirit lanterns and the Rift:** "a spirit lantern lets the Rift reach a dungeon floor". A world map place may
  carry `rift_needs` (a flag); Rift travel refuses it until the flag is set, with a line saying why. The Fog Maze
  already was a place; the Mirror Hall became its own hidden place (spots Mirror Hall and Warden's Pool), shown once
  its lantern is lit.
- **The Soul Charm** works like the Clear Charm (any status). The plan only says "a charm"; making it a copy keeps
  the battle rules the same.
- **The Lantern Festival** runs every 7th in-game day while it is night (night amount over half), once Lanternwick is
  relit. The flag is set or cleared each time a map loads, so overlays, the dancers and the music follow it without
  new code in each place. On the PC clock or the always-noon clock it follows those clocks the same way.


## Chapter 5: Ironmouth, the Dead Foundry and SMASH (2026-12-27)
- Owner, Dec 27: "work on the next chapters, 5 and 6, make them in ur own way using best possible methods and
  resources". Plan in the Claude Doc "HUMANMON Chapters 5 and 6 plan"; what was built is in docs/CHAPTER5.md.
- **Slides (magnet plates and belts):** a map's `"slides"` list gives cells and a direction. Standing on one pulls you
  one tile that way each step (6 ticks), keys ignored, until the next cell is blocked, taken, a door, or not a slide.
  `"off_if"` turns a group off for good (the foundry belts after the Warden). The smallest rule that makes both the
  canyon field and the belts work.
- **Armour plates:** a boss may have `"plates"` (0 to 6). While it has any, every hit does half. The plan says "crack
  the armour with Power"; read as: a Power move, a Power hero, a super-effective hit or an ultimate breaks one plate.
  Storm damage is not halved (it isn't a hit).
- **SMASH:** a map's `"smash_rocks"` (id, x, y, kind rock/junk) block their cell until smashed with the Power Stone
  awake. Without it a cracked rock only says it's cracked. It stays broken (`smashed_<id>`).
- **ECHO (built now, used in Chapter 6):** `"echo_spots"` are cells you face with the Mind Stone awake to hear what
  happened there; the first time sets `heard_<id>` and may set flags or give items. A boss may have `"echo": true`:
  it repeats your last move back, and a move you use twice in a row against it does half.
- **Ferry with a sound:** the ferry talk event takes an optional `"sound"`, so Big Lou's crane can use the same event
  as Marisol's punt.
- **Jun at Lv 33** although the canyon trainers are 35: at 34 Captain America's team won only 35% (his Soul lead
  against Jun's Mind heroes), outside the band every other rival fight keeps.

## Chapter 6: the Echo Archive and ECHO (2026-12-27)
- Same ask as Chapter 5; what was built is in docs/CHAPTER6.md.
- **Pages open the door:** the five lost pages are key pickups (`pickup_ea_page_*`). The plan says "the door the five
  pages open"; the smallest rule is a check after each key pickup on that map (`EchoScenes.after_pickup`), not a new
  kind of door.
- **The library stairs** are a door warp with `require_flag`, which already existed for Route 1's gates, so no new
  code was needed. The old stairs sign keeps working on its other cells.
- **Hopewell's Chapter 6 lines** go in front of the old ones in `hopewell_dialogue.json` (marked `"ch6": true`),
  because the add-on dialogue files never replace an existing person.
- **ECHO spots in old maps** are one line added at the top of those maps' JSON by `tools/add_chapter6_story.py`, like
  the Chapter 4 STILL spots, so the hand-laid-out files are otherwise unchanged. Before ECHO a spot with no "look"
  lines lets the sign on the same cells read as before.
- **Echo rules:** the Warden copies only a normal attacking move (not ARTS or heals); "learned it" halves a move used on
  two turns in a row, ultimates excepted.
- **The Joker is left out for now:** he is an Arena preview with no moves (`preview_only`), and Arena tests rely on
  that. A Story Joker needs his own attacks first.

## Chapters 5 and 6 polish: cards, cutscenes, songs and feel (2026-12-27)

From the owner's "connect everything, lore, use cutscenes, game feel in mind" and "polish the new chapters too".

- **Chapter cards (`scripts/story/chapter_card.gd`).** Chapters 2 to 6 now get a painted title card like Chapter 1's.
  It plays once (`chapter_card_<n>`) on the first map entry after the chapter has begun and before its first step is
  done, after any arrival or after-battle scene on that entry, so the order reads "the Warden falls, then the next
  chapter's card". A save already in the middle of a chapter never sees it. The card shows the Journal's chapter name
  and the six Stone sockets with the awake ones lit, so every chapter shows how far the journey has come. Any key skips
  it; reduced motion shows it for an instant. On the web the pictures come with the world file; until a card's picture
  is in, the card waits for a later map entry.
- **Warden wake-ups.** The first step into the Crucible (`fc_warden_seen`) and the Silent Stacks (`es_warden_seen`)
  plays a short entrance: the camera drifts to the Warden, it rises out of the ink (or folds out of blank pages), the
  boss boom lands, one narration line. The Iron and Echo Wardens also join `OverworldScreen.SPLASH`, so their name
  splash before the battle matches the other Wardens'; that splash now has an ElevenLabs boom under the name.
- **The six Stones ring (`scripts/story/six_stones_scene.gd`).** After the Echo Warden, six sockets open round you and
  light in the order you won them, each with the place's name (Sable Ink Cave to the Echo Archive), then spin and pour
  into the gauntlet. It ties all six chapters together without a line of dialogue.
- **Ms. Reed's storybook (`scripts/story/storybook.gd`).** Her reading of LEGEND OF THE SIX STONES is now an open book
  with four ink pictures (the star, the Blank, the sleeping Stones and their guards, the eye opening) drawn in code.
  A talk entry asks for it with `"event": "storybook"`, `"pages"` and `"after_lines"`.
- **ECHO memories.** Using ECHO shows a golden see-through figure (your own sprite, tinted, with a soft light under it)
  kneeling to the old thing while its lines play, and a gold ring ripples out. It is the First Hand, remembered.
- **Covered places (`"covered": true`, `"tint"`, `"motes"`).** The Dead Foundry, the Crucible, the Echo Archive and the
  Silent Stacks are too big to be rooms (the camera, minimap and fog of war need to work), but showing them under a
  sunny sky with weather was wrong. `covered` turns off the sky, weather, day and night and the HUD's weather (it shows
  the lantern, like a room). `tint` is the place's light; `motes` adds rising embers or drifting pages.
- **Footsteps.** Maps whose plain ground isn't grass say so with `"floor_sound"` (sand, path, wood): Scrap Canyon
  crunches, Ironmouth and the Foundry clank on gravel and iron, the Archive knocks on boards.
- **Sound.** Six ElevenLabs songs (the canyon, Ironmouth, the Foundry, the Archive and both Warden fights) made into
  seamless loops, a softer Ironmouth for after the furnace cools, and place sounds for the new maps. Without Chrome the
  owner's Gemini and Flow Music couldn't be reached, so ElevenLabs on the owner's plan stood in.


## Bosses that change Stone (2027-01-02, Chapter 7)

- A boss can list `shifts` (Stones in order) in `data/characters/enemies.json`. The fighter keeps `stone_shift`, which
  starts at `shifts[0]`; every place that used the fighter's Stone for damage, scans, the pill and trainer switching
  now calls `Fighter.stone()`.
- An encounter phase may carry `"shift": "<stone>"` at its HP threshold. It moves the boss to the next Stone, plays
  `ch7_rewrite` and updates the battle screen's Stone pill and scan panel. With a shift, the phase's stat effect is
  optional.
- `fade_every` (boss only, at least 2): every that many turns the player's active hero loses one attack stage, with a
  tip shown on an early turn.
- The FIGHT menu still shows no move effectiveness before a move is picked (owner rule); the pill only shows the
  boss's current Stone, as it does for every fighter.
