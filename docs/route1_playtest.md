# Route 1: Windbreak Trail
From Hopewell's North Meadow, head through the north opening after choosing a starter. Comet Hollow is still west of town: the brass device leaves a clue, not an item.

- The lower trail follows the stream and gives Mara and Kenji visible bypasses. The trainers, props and pickups are authored; no new wild-spawn pool was added.
- In the upper clearing, talk to Goku to start the level-20 spar. A Stone is flicked back without being spent. Win or lose, the team recovers here and the three paths open; declining or yielding lets you try again later.
- East: Kogane Crossing has two bridge routes, a clinic, a turning waterwheel, and a tea-stall clue that follows the Comet Hollow discovery.
- West: Sable Ink Cave has a fixed optional Ink Warden, a readable charge cue, and a path to retreat. The early-story variant is balanced independently from Arena.
- North: Windline Ridge adds a vista. The half-built ropeway is intentionally closed.

Art selection matched the actual 32px grids, actor registration and silhouettes. Audio and environmental loops are local to their settings. Reduced Motion skips or simplifies nonessential effects. The optional scenic art is used at the overlook, not as a replacement for the title theme. The supplied Comet Hollow art/audio were already the exact active versions. Six V3 Kratos strips supplied useful transparent-edge repairs; Goku and Batman V3 alternatives changed approved poses/effects and were not substituted.

Verification (Godot 4.7.2, separate QA profiles): `tests/run_tests.gd`, `tests/route1_travel_test.gd`, `tests/route1_spar_regressions.gd`, `tests/route1_destinations_test.gd`, `tests/route1_destinations_live.gd`, `tests/route_life_regressions.gd`, `tests/comet_hollow_test.gd`.
