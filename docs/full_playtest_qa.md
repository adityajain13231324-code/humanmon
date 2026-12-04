# HUMANMON regression and polish pass

Scope: the Route 1 build, including Hopewell, Comet Hollow, the clearing spar,
all destinations, original battles and both menus. The original story encounter
pool, available roster, title layouts and save file location remain unchanged.

## Fixes
- Saves now retain the story clock and day, preserving time and weather after
  restart. Accepting a Route 1 trainer uses a pre-battle approach checkpoint;
  no battle reward or spent item is recorded before the result is committed.
- Keyboard and D-pad focus in battle skip unavailable choices without hiding
  them from mouse inspection. Both combat themes and both speeds remain usable.
- A standard gamepad can use the D-pad to navigate and A/B to confirm/back.
  In the field, Start pauses, X toggles running, and the left stick or D-pad moves.
  On the Arena roster, LB/RB page; inside battle, they open matchup/log.
  Typing a custom name uses the keyboard; a pad can accept the default name.
- Fullscreen shortcuts remain available behind the pause menu and Humandex.
- Ambience no longer stacks fades just because the game refreshes the same
  request every half-second. Leaving and returning quickly cannot leave a stale
  fade attached to the new stream. Music and Sound toggles stop their active
  audio and the soundtrack resumes on the correct scene.
- Weather effects clear as rain stops; Reduced Motion also settles cloud, smoke, rain and lightning effects. Route sound beds no longer use town bells or roof rain in the cave, and the Ridge gets a soft wind bed.
- Reduced Motion preserves damage, impact cues and sound without swapping in
  the authored white hit flash that normally covers the defender.

## Reproduce the checks
Use Godot 4.7.2 with an isolated user-data directory. First import with
`godot --headless --editor --path . --import`. For each named script run
`godot --headless --max-fps 60 --path . --script res://tests/NAME.gd`.

- Core and content: `run_tests`, `move_strips`.
- Story: `overworld_movement_test`, `mom_progression_test`, `story_clock_save_test`,
  `story_battle_checkpoint_regressions`, `comet_hollow_test`, `route1_travel_test`,
  `route1_checkpoint_test`, `route1_spar_regressions`,
  `route1_destinations_test` and `route1_destinations_live`.
- Input, menus, sound and scenery: `input_audio_qa`, `title_look_regressions`,
  `field_menus_regressions`, `settings_screen_regressions`, `grass_audio_test`
  `world_atmosphere_qa` and `route_life_regressions`.
- Combat: `arena_roster_regressions`, `training_mode_regressions`,
  `battle_ui_regressions`, `combat_speed_regressions`,
  `battle_impact_accessibility` and `battle_render_layers`.

On a rendered desktop rerun `battle_render_layers` for pixel assertions,
`pose_repair_regressions` for frame comparisons, and
`full_training_render.gd -- --1x` / `-- --2x` through the practice screen.
Synthetic gamepad events do not substitute for a physical controller.
The Windows export should boot from a clean isolated profile before being installed.
