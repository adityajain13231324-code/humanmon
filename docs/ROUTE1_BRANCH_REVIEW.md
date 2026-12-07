# Review of ChatGPT's Route 1 branch (dot/humanmon-route1-repair-20261204)

Reviewed 2026-12-07 on a copy of the branch (`claude/route1-review`). `main` was not touched.
Scope: everything from the end of Route 1 onward (the three-way fork, Goku's spar, Kogane Crossing and its
two rooms, Sable Ink Cave, Windline Ridge), checked against the owner's 2026-12-04 notes in `ideas.txt`.

## Verdict in one paragraph

A strong foundation. Every owner beat after Route 1 exists and works: Goku heals, spars, is uncatchable
(the Stone is flicked back and not used up), heals again and flies off; the fork opens three real places;
Kogane has a clinic, a tea stall and the "mark from Comet Hollow" clue; the cave has a fair, winnable Ink
Warden with a readable charge; the ridge has a worker, a barricaded ropeway and an overlook view. All warps,
items and people can be reached, and both Route 1 trainers can be walked around. The real problems were
visual polish (Gemini watermarks left in ten pictures), spoilers, one missing reward, and a few
not-FireRed touches.

## Fixed on this branch

| Problem | What I did |
|---|---|
| Gemini sparkle watermarks left in 10 pictures (Kogane Crossing, clinic, tea stall, Sable Ink Cave, Windline Ridge grounds; 4 battle backgrounds; the opening comet picture). The tool missed the big maps because their stars were larger than it searched for. | Removed every star. Big maps: reversed the blend with a wider search. Clinic and tea-stall corners: rebuilt from the matching wood/tatami edges, since the blend could not be reversed cleanly there. Checked each one zoomed in. |
| Goku was spoiled before you meet him: the map banners said "Follow the bends north to the Goku clearing" / "Goku is just past the stairs", and both trail signs named him. | Banners now show only the place name (like FireRed). Signs say "Three paths meet beyond the north stairs." The fork's blocked exits now say "Someone is waiting by the southern stairs, watching you." |
| Windline Ridge overlook was a dead end with no reward (owner: "not a dead end with no reward"). | Added an Ether at the end of the overlook (6,3), plus a test that keeps it reachable. |
| Owner beat missing: "let the ambient sound fall away before he says *Funny. The wind just stopped.*" The wind kept blowing until the battle began. | The background sounds now fade out, there is a short silence, and then Goku speaks. Saying "Not yet", leaving or quitting brings the wind back. Two test checks added. |
| Thin, smooth "↑ ← →" arrows painted on Route 1's path looked like text, not pixel art, and pointed sideways on a straight trail. | Removed them. The trail is already easy to follow. |

## Tests

* Five tests looked broken (combat fidelity, field menus, grass audio, full training render, pose repair).
  None were real bugs: they need a real window (headless frames run too fast, or they need the GPU). In a
  window all five pass.
* One real test problem: the UI smoke test failed 4 checks on ChatGPT's branch as it was handed over (I
  confirmed this on an untouched copy). The "slower default battle speed" commit halved the animation pace,
  but this test still gave the attack 2 seconds. It now plays at 2x (the old normal pace); pacing has its
  own test.
* After my changes: rules 1756/1756; UI smoke 177/177; Goku spar 32/32 (window and headless); destinations
  78/78; destination playtest 24/24; travel 29/29; route life 30/30; Comet Hollow 33/33; movement 19/19;
  trainer checkpoint 8/8; grass audio 39/39 (twice); field menus 29/29; input/audio 26/26; atmosphere
  27/27; save slots 34/34.

## Not changed on purpose (and why)

* **Frame catch-up (up to 6 movement steps per slow frame).** The test needs 24 FPS PCs to keep full speed;
  a lower cap would make the game walk slower on weak machines. It is the right trade.
* **Running is a toggle (press Shift / B once), not hold-to-run.** Works well with a controller and the
  tests rely on it. FireRed is hold-to-run; offer both as a setting if you want (see below).
* **Sable cave entrance.** It is a real dark crack in the rock above the sand path. It is subtle, not broken.

## Suggestions — game feel (most valuable first)

1. **Ledges.** Route 1 already has FireRed ledges drawn (the brown edges at rows ~11 and ~25), but they are
   just walls. Make them one-way hops with the existing `ledge` hop sound: the "ledge shortcut home" from
   your notes. Biggest FireRed feel win for the least work.
2. **The six Stone pedestals are walled in by trees**, so the "pedestal detour" from your notes can't be
   visited. Open a gap in the art (one tree removed) and later make it the Stone puzzle from your idea list.
3. **Tall grass on Route 1.** The bushes there are scenery, so legs aren't hidden and nothing appears. Add
   real tall-grass patches (rustle + hide legs + wild Humanmons) so Route 1 feels like a route.
4. **Trainer "!" walk-up.** Route trainers should show "!" and walk to you before the fight (your idea list).
5. **Kogane feels empty outdoors**: only Ren is outside. Add 2–3 residents (a kid by the koi, a shopkeeper,
   someone at the waterwheel) and an ambient loop of water and wooden knocks.
6. **Art consistency.** The fork and the three destinations are soft and slightly blurry next to the crisp
   Route 1 pixels (they were painted larger and shrunk). Regenerate them at the real 32 px grid with the
   prompts in `docs/ART_STYLE.md`, then paint over the faint rectangular seams near some map corners.
7. **A clearer cave mouth.** A darker, wider opening (or a lantern or a chalk mark) would read better from a
   distance.
8. **Hold-to-run option** in Options next to the current toggle.
9. **Goku's exit is very quick** (half a second of lift with a gust sound). Hold the camera, send a sweep of
   leaves across the screen and make the lift about 1.5 seconds. It's the moment players will remember.
