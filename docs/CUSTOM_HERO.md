# Custom Hero (character creator)

Title menu -> **Custom Hero**. Build your own player, press START STORY, type a name, and the normal story
starts with you as that hero. Only the player's pictures change: the map sprite (all four directions and the
walk), the dialogue face (also the startled face) and the battle intro where you raise the gauntlet. The
story, battles, team and everything else are the same as a normal New Story.

## What you can change (14 rows, 102 choices, any color)
| Row | Choices | Colors |
|---|---|---|
| Build | Average, Slim, Sturdy | Skin |
| Hair | Spiky, Short, Messy, Swept, Buzz cut, Long, Ponytail, Twin tails, Top bun, Braid, Mohawk, Big curls, Wild mane, Bald | Hair, Hair streak |
| Eyes | Round, Big, Sharp, Sleepy, Happy, Narrow | Eyes |
| Brows | Normal, Thick, Thin, Fierce, Worried, Raised, None | (hair) |
| Mouth | Smile, Big grin, Calm, Smirk, Fang, Open, Frown | |
| Face | Rosy cheeks, Plain, Freckles, Scar, Bandage, Face paint, Whisker marks | Extra |
| Facial hair | None, Stubble, Mustache, Goatee, Full beard | (hair) |
| Top | Hoodie, T-shirt, Open jacket, Varsity jacket, Fighter gi, Tank top, Suit, Long coat, Armor, Mage robe, Dress | Top, Trim |
| Chest mark | None, Star, Bolt, Heart, Ring, Flame, Stripe | Chest mark |
| Bottoms | Pants, Cargo pants, Shorts, Skirt, Wide trousers | Bottoms |
| Shoes | Sneakers, Plain shoes, High-tops, Boots, Sandals, Barefoot | Shoes |
| Headwear | None, Cap, Cap backwards, Beanie, Bucket hat, Headband, Ninja band, Bandana, Hood up, Crown, Wizard hat | Headwear, Trim |
| Eyewear | None, Round glasses, Square glasses, Shades, Goggles, Hero mask, Eyepatch | Extra |
| Extra | None, Scarf, Cape, Backpack, Sword on back, Wings | Extra |

Every color has ready-made swatches plus HUE / SHADE / LIGHT buttons (left click or Enter steps forward,
right click steps back), so any color at all is possible. RANDOM makes a whole hero, RESET goes back to the
usual one.

Controls: Up/Down pick a row, Left/Right (or the arrows, or the mouse wheel) change it, Enter opens the row's
colors, Esc goes back.

## How it works
- `tools/make_avatar_parts.py` draws every part in code (same style and frame layout as `tools/make_people.py`)
  in three views and writes `assets/avatar/<view>/<slot>/*.png` and `assets/avatar/parts.json`. Each picture is
  grey panels (one per color channel) plus a panel of fixed colors, so one drawing works in every color.
- `scripts/game/avatar_look.gd` (`AvatarLook`): the look is a small dictionary of strings
  (`{"hair": "spiky", ..., "colors": {"hair": "6a4028", ...}}`). `clean()` makes any look safe.
- `scripts/game/avatar_painter.gd` (`AvatarPainter`): recolors, outlines and stacks the parts. `active` is the
  look of the story being played; when it is empty every helper returns the original player pictures.
- `scripts/ui/character_creator.gd` (`CharacterCreator`): the screen.
- Saved in the story as `story["avatar"]` (cleaned by `Story.clean`), so it is in every save slot.
- Hooked in at: the overworld player (`overworld_screen.gd`), the opening bedroom (`story_intro.gd`), the
  dialogue face (`dialogue_box.gd`), the battle intro (`battle_intro.gd`), and `main.gd` (title button,
  `show_character_creator`, `start_custom_story`, `begin_story`, `show_overworld`).
- `tools/preview_avatar.py` paints looks the same way in Python (`tools/preview/avatar_samples_*.png`).
  `--refs` remakes `tests/avatar_ref/`, which `tests/avatar_test.gd` compares pixel for pixel.

## Ready for multiplayer
The look is plain JSON with no pictures in it. `AvatarLook.to_wire(look)` makes one short line (about
600 characters) to send to the other player, `AvatarLook.from_wire(text)` reads it back (anything broken or
too long becomes the usual hero), and `AvatarPainter.texture(look, "walk")` paints the other player's
sprite on your screen. No networking is built yet.

## Known rough edges
- The parts are drawn by code, so they are simpler than the Gemini-painted people and portraits. Any part
  can be redrawn later as long as it keeps the grey-panel format.
- The battle intro pose is drawn at half size and doubled, so it is blockier than the original.
- Hats sit over the hair, so tall spiky hair can poke out above a cap.

## Second pass (2026-12-20, after the owner saw it in the game)
- Every part gets light and shade from the top left (`Pen.shade` in `tools/avatar_kit.py`), baked into the grey
  panels, so the colors stay pickable.
- Hair is outlined only against the background (`"outline_mode": "outside"` in parts.json), so no dark line runs
  across the face; scarves, capes, backpacks and extras sit under the hair.
- New dialogue faces: a narrower chin, ears closer in, bigger eyes with a shaded iris and two lights.
- On the map, scarf, cape, wings and backpack straps are smaller, long hair stops at the shoulders, and glasses are
  just rims, so the body and face still show at play size.

## Gemini hair (2026-12-20, owner picked "Repaint with Gemini")
- The 13 dialogue hair styles are Gemini-painted. A sheet of the code-drawn portraits (grey hair, green shine,
  red ties, magenta background) went to Gemini, which repainted only the hair and kept faces in place.
- `tools/fit_gemini_avatar.py <sheet.png>` cuts each cell, shrinks it 4x, lines it up with the head, keeps the hair
  pixels, turns them into recolorable grey (128 = picked color, green = Streak) and drops Gemini's own outline.
  It writes `tools/avatar_art/portrait_hair/<style>.png`, which `make_avatar_parts.py` uses instead of drawing.
  Delete a file there to go back to the code drawing for that style.
- Map and battle hair are still code-drawn (too small for painted detail). Messy and mohawk have no Streak now.
- The script loads through `gemini_open()` when scipy is installed; without it, it skips the bottom-right cell,
  where Gemini's sparkle mark sits (that cell is an unused bald face).
