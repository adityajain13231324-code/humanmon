# Hopewell audio

New generators and documentation: `tools/make_ambience.py`, `docs/ASTRA_REPORT.md`. Updated `tools/make_music.py` and `ASSET_SOURCES.md`.

All audio is original synthesized mono 16-bit PCM at 22050 Hz. Enable forward looping in Godot for the rows marked Yes. Play the other three once. Home also serves the Mart.

| File | Seconds | Loop |
|---|---:|---|
| `assets/music/town_night.wav` | 30.00 | Yes |
| `assets/music/home.wav` | 25.26 | Yes |
| `assets/music/center.wav` | 20.00 | Yes |
| `assets/music/lab.wav` | 21.82 | Yes |
| `assets/music/heal_jingle.wav` | 2.40 | No |
| `assets/ambience/rain_light.wav` | 10.00 | Yes |
| `assets/ambience/rain_heavy.wav` | 10.00 | Yes |
| `assets/ambience/thunder_1.wav` | 3.80 | No |
| `assets/ambience/thunder_2.wav` | 4.70 | No |
| `assets/ambience/wind.wav` | 12.00 | Yes |
| `assets/ambience/birds_day.wav` | 10.00 | Yes |
| `assets/ambience/crickets_night.wav` | 10.00 | Yes |
| `assets/ambience/sea_waves.wav` | 12.00 | Yes |

## Round 2

All files are original 22050 Hz mono, 16-bit PCM. Set forward looping in Godot for the four rows marked Yes. Element hits are quieter accents for layering over the normal impact.

| File | Seconds | Loop | Use |
|---|---:|---|---|
| `assets/music/item_jingle.wav` | 1.818 | No | Item jingle |
| `assets/music/partner_jingle.wav` | 3.636 | No | Partner jingle |
| `assets/music/level_jingle.wav` | 2.000 | No | Level jingle |
| `assets/music/save_jingle.wav` | 1.333 | No | Save jingle |
| `assets/music/town_rain.wav` | 26.667 | Yes | Town rain |
| `assets/music/route1.wav` | 32.542 | Yes | Route1 |
| `assets/music/boss.wav` | 33.103 | Yes | Boss |
| `assets/music/cutscene_night.wav` | 30.000 | No | Cutscene night |
| `assets/music/cutscene_morning.wav` | 25.263 | No | Cutscene morning |
| `assets/sfx/text_next.wav` | 0.064 | No | Text next |
| `assets/sfx/error.wav` | 0.180 | No | Error |
| `assets/sfx/save.wav` | 0.680 | No | Save |
| `assets/sfx/toggle_on.wav` | 0.085 | No | Toggle on |
| `assets/sfx/toggle_off.wav` | 0.085 | No | Toggle off |
| `assets/sfx/slider_tick.wav` | 0.032 | No | Slider tick |
| `assets/sfx/door_close.wav` | 0.260 | No | Door close |
| `assets/sfx/item_get.wav` | 0.760 | No | Item get |
| `assets/sfx/talk.wav` | 0.130 | No | Talk |
| `assets/sfx/lights_on.wav` | 0.520 | No | Lights on |
| `assets/sfx/clock_chime.wav` | 2.200 | No | Clock chime |
| `assets/sfx/splash.wav` | 0.260 | No | Splash |
| `assets/sfx/step_grass_1.wav` | 0.078 | No | Step grass 1 |
| `assets/sfx/step_grass_2.wav` | 0.078 | No | Step grass 2 |
| `assets/sfx/step_path_1.wav` | 0.078 | No | Step path 1 |
| `assets/sfx/step_path_2.wav` | 0.078 | No | Step path 2 |
| `assets/sfx/step_wood_1.wav` | 0.078 | No | Step wood 1 |
| `assets/sfx/step_wood_2.wav` | 0.078 | No | Step wood 2 |
| `assets/sfx/step_sand_1.wav` | 0.078 | No | Step sand 1 |
| `assets/sfx/step_sand_2.wav` | 0.078 | No | Step sand 2 |
| `assets/sfx/hit_power.wav` | 0.210 | No | Layer under Power moves for low weight and crunch. |
| `assets/sfx/hit_mind.wav` | 0.206 | No | Layer under Mind moves for a gadget click and upward zing. |
| `assets/sfx/hit_soul.wav` | 0.295 | No | Layer under Soul moves for a warm rising shimmer. |
| `assets/sfx/hit_time.wav` | 0.245 | No | Layer under Time moves for a double tick and spring snap. |
| `assets/sfx/hit_space.wav` | 0.280 | No | Layer under Space moves for a bending, wobbling zap. |
| `assets/sfx/hit_reality.wav` | 0.203 | No | Layer under Reality moves for a broken digital stutter. |
| `assets/sfx/hit_neutral.wav` | 0.150 | No | Layer under plain attacks for a short smack. |
| `assets/sfx/laser.wav` | 0.610 | No | Repulsor or laser attack, with a charge followed by discharge. |
| `assets/sfx/lightning.wav` | 0.480 | No | Thor or another electrical strike, with a crack and rumble. |
| `assets/sfx/web_shot.wav` | 0.350 | No | Spider-Man web launch, with a springy flick. |
| `assets/sfx/shield_throw.wav` | 0.720 | No | Captain America shield throw, with an outgoing and returning spin. |
| `assets/sfx/batarang.wav` | 0.410 | No | Batman projectile, with a fading series of spinning swishes. |
| `assets/sfx/katana_slash.wav` | 0.430 | No | Sword strike, with a quick sweep and ringing metal. |
| `assets/sfx/pistol_volley.wav` | 0.460 | No | Cartoon ranged volley, with three pitched pops. |
| `assets/sfx/speed_blur.wav` | 0.380 | No | Speedster dash, with a rising and falling pass-by. |
| `assets/sfx/low_hp.wav` | 0.500 | Yes | Repeat while low HP needs attention. |
| `assets/sfx/xp_tick.wav` | 0.028 | No | Play as the experience bar advances. |
| `assets/sfx/run_away.wav` | 0.400 | No | Play on a successful escape. |
| `assets/sfx/blot_appear.wav` | 0.600 | No | Play when a Blot enters battle. |

## Round 3

41 assets, including all five Route 1 voices. All sound is mono 16-bit PCM at 22050 Hz. Only the HP drain sound is designed to loop. Runtime wiring and in-game mix are pending.

| File | Size or duration | Method |
|---|---|---|
| `tools/make_sfx3.py` | 3732 bytes | Repeatable Python oscillator and noise generator for all fifteen new WAVs. |
| `assets/battle/backgrounds/meadow_background.png` | 640×360 | Generated an original sunrise meadow, then pixel-sampled and palette-limited it. |
| `assets/battle/backgrounds/meadow_night_background.png` | 640×360 | Remapped the daytime meadow to moonlit blues and plotted moon, stars and fireflies. |
| `assets/battle/backgrounds/town_night_background.png` | 640×360 | Recoloured the approved Hopewell scene and plotted warm windows, streetlamps and stars. |
| `assets/battle/backgrounds/lab_background.png` | 640×360 | Generated a teal research room and pixel-sampled its screens, windows and tiled floor. |
| `assets/battle/backgrounds/ink_void_background.png` | 640×360 | Generated an ink-panel arena with six distant lights and reduced it to a pixel palette. |
| `assets/portraits/player_happy.png` | 64×64 | Redrew the happy expression on the approved player portrait. |
| `assets/portraits/player_determined.png` | 64×64 | Redrew the determined expression on the approved player portrait. |
| `assets/portraits/player_sad.png` | 64×64 | Redrew the sad expression on the approved player portrait. |
| `assets/portraits/hale_happy.png` | 64×64 | Redrew the happy expression on the approved hale portrait. |
| `assets/portraits/hale_thinking.png` | 64×64 | Redrew the thinking expression on the approved hale portrait. |
| `assets/portraits/mom_worried.png` | 64×64 | Redrew the worried expression on the approved mom portrait. |
| `assets/portraits/mom_happy.png` | 64×64 | Redrew the happy expression on the approved mom portrait. |
| `assets/portraits/nurse_happy.png` | 64×64 | Redrew the happy expression on the approved nurse portrait. |
| `assets/portraits/ranger_stern.png` | 64×64 | Redrew the stern expression on the approved ranger portrait. |
| `assets/portraits/kid_excited.png` | 64×64 | Redrew the excited expression on the approved kid portrait. |
| `assets/ui/icons/item_small_potion.png` | 24×24 | Plotted the item directly on a transparent 24-pixel grid. |
| `assets/ui/icons/item_big_potion.png` | 24×24 | Plotted the item directly on a transparent 24-pixel grid. |
| `assets/ui/icons/item_ether.png` | 24×24 | Plotted the item directly on a transparent 24-pixel grid. |
| `assets/ui/icons/item_revive_shard.png` | 24×24 | Plotted the item directly on a transparent 24-pixel grid. |
| `assets/ui/icons/item_gauntlet.png` | 24×24 | Plotted the item directly on a transparent 24-pixel grid. |
| `assets/ui/icons/stone_power.png` | 16×16 | Plotted a faceted gem with a shared silhouette and its Stone palette. |
| `assets/ui/icons/stone_space.png` | 16×16 | Plotted a faceted gem with a shared silhouette and its Stone palette. |
| `assets/ui/icons/stone_reality.png` | 16×16 | Plotted a faceted gem with a shared silhouette and its Stone palette. |
| `assets/ui/icons/stone_soul.png` | 16×16 | Plotted a faceted gem with a shared silhouette and its Stone palette. |
| `assets/ui/icons/stone_time.png` | 16×16 | Plotted a faceted gem with a shared silhouette and its Stone palette. |
| `assets/ui/icons/stone_mind.png` | 16×16 | Plotted a faceted gem with a shared silhouette and its Stone palette. |
| `assets/sfx/stone_socket.wav` | 0.220 s | Combined a metal tap and decaying glass partials. |
| `assets/sfx/stone_swap.wav` | 0.360 s | Pitched a pair of resonant clinks upward. |
| `assets/sfx/gauntlet_open.wav` | 0.430 s | Layered a bright metallic sweep over a low rising hum. |
| `assets/sfx/pocket_switch.wav` | 0.110 s | Filtered deterministic noise for a cloth flap and added a click. |
| `assets/sfx/title_star.wav` | 0.850 s | Swept a quiet sine tone through four staggered sparkles. |
| `assets/sfx/title_start.wav` | 0.690 s | Rolled a bright chord beneath a separate shimmer. |
| `assets/sfx/confirm_box.wav` | 0.190 s | Placed two soft rising notes with short releases. |
| `assets/sfx/xp_full.wav` | 0.490 s | Synthesized a fast upward glide resolving to a bell. |
| `assets/sfx/hp_drain.wav` | 0.250 s | Spaced four soft ticks across a quarter second with silent endpoints. Enable forward looping. |
| `assets/sfx/crit_flash.wav` | 0.200 s | Layered a short noise transient and a descending metallic partial. |
| `assets/sfx/dialogue/hiker.wav` | 0.280 s | Synthesized two cheerful low rising notes. |
| `assets/sfx/dialogue/bug_kid.wav` | 0.280 s | Sequenced three short, high upward chirps. |
| `assets/sfx/dialogue/twins.wav` | 0.280 s | Overlapped two distinct high-register chirp patterns. |
| `assets/sfx/dialogue/old_lady.wav` | 0.280 s | Gave a soft two-note motif a slow pitch wobble. |
| `assets/sfx/dialogue/spider_man.wav` | 0.280 s | Composed a brisk original three-note chirp with a rising finish. |
