# Prompt 3 for Astra: battle backgrounds, more faces, menu sounds and icons

Copy everything below the line into Astra.

---

Thank you for round 2 and the extras. All of it is now in the game:
- The 22 portraits show in a gold frame next to the dialogue text.
- The voice clips play when each person starts talking.
- `hopewell_background.png` is the battle backdrop.
- `hale_worried`, `mom_amused` and `player_startled` are used for certain lines.

This is round 3, for the same project:

`C:\Users\Yashwant Kumar Jain\OneDrive\Desktop\Humanmon`

It's a Godot 4.7.2 pixel RPG called **HUMANMON**, at 640×360 with a gold "gauntlet" menu theme. Claude is still editing the code, maps and menus at the same time. You own only the **new files listed below**.

## Rules (same as before)
- Make only the files named in this prompt. Don't edit, rename or overwrite anything that already exists. That includes `assets/portraits/*`, `assets/sfx/*`, every `.gd` script and every `.json` file.
- Everything must be original, made by you or by your own code. No downloads, no stock packs, no samples, no tracing. Don't copy Nintendo, Game Freak, Marvel or DC art, logos or sounds.
- **Sounds:** Python 3 + `numpy` + `wave`. Use 22050 Hz, mono, 16-bit WAV. Put your generator in a new file, `tools/make_sfx3.py`.
- **Pictures:** PNG with a transparent background where noted. Style is crisp pixel art with no blur or anti-aliased smears. It should match the existing portraits and `hopewell_background.png`: bright GBA-era colours, dark coloured outlines, soft chunky shading.
- When you're done, add a **Round 3** section to `docs/ASTRA_REPORT.md`. List each file with its size or length and one line on how you made it. Note anything you couldn't do.

## Part A: battle backgrounds (`assets/battle/backgrounds/`, 640×360, no transparency)

The battle screen puts the enemy on the upper right (about x 400–560, y 20–170) and your fighter on the lower left (about x 60–250, y 80–260). A dark command panel covers the **bottom 96 pixels** (y 264–360), so keep that strip simple. The middle of each side should be readable behind a sprite; don't put busy detail where the fighters stand. Each background needs a natural flat "ground" area under both fighter spots.

| File | Scene |
|---|---|
| `meadow_background.png` | The North Meadow, where the first Blot battles happen. Tall grass, wildflowers, a wooden fence, the town's rooftops far behind, a bright morning sky. |
| `meadow_night_background.png` | The same meadow at night. Deep blue sky, stars, a big moon, fireflies, cool shadows. |
| `town_night_background.png` | A night version of `hopewell_background.png`: streetlights glowing, warm windows, the sea dark blue. |
| `lab_background.png` | Inside Professor Hale's lab: clean white and teal walls, screens, a big window, a tiled floor. |
| `ink_void_background.png` | The boss arena, a strange dream space made of spilled comic-book ink. Swirls of black ink, halftone dots, torn comic panels floating, six faint coloured lights in the distance (red, blue, purple, green, orange, yellow). Spooky but not gory. |

## Part B: more faces (`assets/portraits/`, 64×64, transparent background, same framing as the existing ones)

Each one is a new expression of a person who already has a portrait. Keep the same face, hair and clothes; only the expression changes.

| File | Expression |
|---|---|
| `player_happy.png` | Big grin, eyes bright |
| `player_determined.png` | Focused, eyebrows down, small confident smile |
| `player_sad.png` | Downcast eyes, small frown (after losing a battle) |
| `hale_happy.png` | Delighted, laughing |
| `hale_thinking.png` | Hand on chin, one eyebrow raised |
| `mom_worried.png` | Concerned, hand near her cheek |
| `mom_happy.png` | Warm proud smile |
| `nurse_happy.png` | Kind, eyes closed smile |
| `ranger_stern.png` | Arms crossed, serious |
| `kid_excited.png` | Starry-eyed, mouth open |

## Part C: menu sounds for the new gauntlet UI (`assets/sfx/`, in `tools/make_sfx3.py`)

| File | What it is | Length |
|---|---|---|
| `stone_socket.wav` | A stone clicking into a gauntlet socket (metal "clink" with a short glassy ring) | 0.15–0.25 s |
| `stone_swap.wav` | Two Humanmons swap places in the gauntlet (two quick clinks, rising) | 0.3–0.4 s |
| `gauntlet_open.wav` | The pause menu opens: a soft metallic "shing" with a warm hum | 0.3–0.5 s |
| `pocket_switch.wav` | Changing bag pocket (soft cloth flap + click) | ≤ 0.12 s |
| `title_star.wav` | A shooting star crossing the title screen (gentle sparkly sweep, quiet) | 0.6–1.0 s |
| `title_start.wav` | Pressing a choice on the title screen (bright chord + shimmer) | 0.5–0.8 s |
| `confirm_box.wav` | A YES/NO question pops up (two soft notes) | ≤ 0.2 s |
| `xp_full.wav` | The XP bar fills up just before "grew to level" (fast rising sweep) | 0.4–0.6 s |
| `hp_drain.wav` | Loop-friendly soft ticking while an HP bar drains (must loop cleanly) | 0.25 s |
| `crit_flash.wav` | Super-effective hit flash (sharp bright crack, short) | 0.15–0.25 s |

## Part D: item and stone icons (`assets/ui/icons/`, transparent background)

| File | Size | What |
|---|---|---|
| `item_small_potion.png` | 24×24 | Small round potion bottle, red liquid |
| `item_big_potion.png` | 24×24 | Bigger bottle, purple liquid, gold cap |
| `item_ether.png` | 24×24 | Blue vial with a star on the label |
| `item_revive_shard.png` | 24×24 | Gold crystal shard with a glow |
| `item_gauntlet.png` | 24×24 | The golden gauntlet with six coloured stones (key item) |
| `stone_power.png`, `stone_space.png`, `stone_reality.png`, `stone_soul.png`, `stone_time.png`, `stone_mind.png` | 16×16 each | One faceted gem each. Colours: Power purple, Space blue, Reality red, Soul orange, Time green, Mind yellow. All six share the same shape. |

## Part E (optional, only if you have time): voice clips for new people

The same style as your `assets/sfx/dialogue/*.wav` (about 0.28 s, 22050 Hz). These are for people who will appear on Route 1:

| File | Voice |
|---|---|
| `hiker.wav` | Deep, cheerful |
| `bug_kid.wav` | High, excited |
| `twins.wav` | Two quick high voices together |
| `old_lady.wav` | Soft, wavering, kind |
| `spider_man.wav` | Quick, upbeat young hero (original sound, no imitation of any actor) |
