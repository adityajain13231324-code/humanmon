# HUMANMON art style and game feel (written 2026-12-02)

The goal: pixel art that looks *crafted*, not just "pixel-ish". FireRed is the base we build on; we have twice its
detail (32 px tiles), so we use the extra pixels for depth, texture and life instead of just drawing things bigger.

## 1. Where we are now (honest look)

| Area | Looks good | Looks weak |
|---|---|---|
| Rooms (Gemini) | Rich furniture, warm light, clear floors | Different styles room to room (some soft, some crisp) |
| Town (made by `make_town.py`) | Clean houses, readable layout | **Flat grass** (one green, no texture), **flat path** (just speckles), the same round bush copied everywhere, big empty lawns, no shadows at the house bases |
| New Gemini maps (North Meadow, Route 1) | Real tall grass, trimmed edges, flowers, trees with a shadow side | Slightly soft edges; their style is richer than the town, so the town now looks plain next to them |
| People | Gemini faces are very good | Walking bodies come from 3 different sources (mine, Gemini, ChatGPT battle sheets) |
| UI text | Gold frames are good | The **smooth computer font** ("HOPEWELL TOWN", the clock) clashes with pixel art |

The biggest problem is **mixed styles**. Fixing that matters more than adding detail.

## 2. The look we're going for: "Bright GBA, twice the detail"

Five rules every picture follows (Gemini, ChatGPT or our own tools):

1. **Light from the top-left.** Shadows fall to the bottom-right. Every tree, house, rock and person throws the same soft shadow.
2. **3–4 tones per material, not gradients.** Example grass: dark, base, light, plus a highlight. No blurry blends, no 50-shade gradients.
3. **Coloured outlines, not black.** Dark green around leaves, dark brown around wood, dark navy around people. Black only for the darkest gaps (doorways, cave mouths).
4. **Hue-shifted shading.** Shadows lean blue/purple, highlights lean yellow. That gives the warm "GBA sunshine" feel instead of a grey, dull look.
5. **Texture comes in clusters, not noise.** Grass gets tufts of 3–5 blades and small flower groups, never random single pixels. Paths get pebbles and cracks, not salt-and-pepper speckle.

### Master palette (the base ramps; everything snaps to these)

| Material | Dark | Base | Light | Highlight |
|---|---|---|---|---|
| Grass | `#2f6b3a` | `#4f9a45` | `#7cc457` | `#b6e27a` |
| Tall grass | `#1e4d2e` | `#2f7a3d` | `#4fa14a` | `#8fd06a` |
| Path / dirt | `#9a6e45` | `#c99b63` | `#e2bf86` | `#f3dcaa` |
| Wood | `#5b3420` | `#8a552f` | `#b97a45` | `#e0a868` |
| Stone | `#4b4f63` | `#7b8197` | `#a9afc2` | `#d8dcea` |
| Water | `#1f4f9e` | `#2f7fd6` | `#5fb0f0` | `#c8ecff` |
| Roof red | `#7a2a2a` | `#b8463c` | `#e0705a` | `#f4a184` |
| Roof blue | `#26407a` | `#3b62b0` | `#5b8ad8` | `#9cc0f0` |
| Skin | `#9a5a3c` | `#d68a62` | `#f0b48a` | `#ffd9b8` |
| UI gold | `#6b4a12` | `#b8862a` | `#e8c25a` | `#fff0b0` |
| Outline navy | `#1c1f3a` | | | |

Planned: a `snap_to_palette()` step in `tools/pixelart.py`, so every picture can be pulled onto these colours.

## 3. Ground: grass, paths and water (what you asked about)

**Grass with depth**
- 4 short-grass tiles that look slightly different (plain, a few tufts, a small dark patch, a tiny flower group), mixed randomly with a fixed seed so the lawn never looks stamped.
- **Edges:** where grass meets a path, a darker rim and little tufts hanging over the path edge. This one detail makes maps look hand-made.
- **Tall grass** is a separate tile: taller, darker, bushier on top. When you walk in, your legs hide behind the grass (the top of the tile is drawn over the player), the blades sway for 3 frames and a few leaves pop out with a rustle sound. FireRed does this, and it sells the "wild things live here" feeling.
- Gentle wind: every few seconds a wave of 2-frame sway rolls across tall grass and flowers.

**Paths**
- 3 tones (worn centre lighter, edges darker), small pebble clusters, a few cracks, and a crumbly edge where they meet grass.
- "Autotiles": the edges and corners pick the right piece automatically, so curves look round, not boxy.

**Water**
- 4-frame shimmer, white foam along the shore, reeds and lily pads.

## 4. Depth and life

- **Drop shadows** under everything that stands up: trees, houses, signs, mailboxes, people (a soft dark oval at 25–30%).
- **Wall bases:** a 1–2 px dark band where walls meet the ground (makes buildings sit on the ground instead of floating).
- **Above layer:** tree tops, roofs and arches drawn over the player when you walk behind them (Gemini's new maps include this layer).
- **Small life:** butterflies near flowers, a bird that hops away when you get close, falling leaves near big trees, chimney smoke (already in), a cloud shadow drifting slowly across the map, fireflies at night.
- **Lights at night:** windows and lamps glow (already started), with a soft light circle on the ground.

## 5. Game feel ("juice") — what makes it feel good to play

| Feel | What we add | Status |
|---|---|---|
| Walking | FireRed timing, smooth tile-to-tile | Done |
| Bumping a wall | Soft "thud" sound + a 1-frame lean into the wall (FireRed does this) | Next |
| Tall grass | Rustle sound + sway + leaves | Next |
| Ledges | Hop with a little shadow under you | With Route 1 |
| Entering battle | FireRed-style flash and swirl, then the battle slides in | Next |
| Doors | Door-open frame, then a quick fade | Next |
| Talking | Text box slides up; a small arrow bobs when it waits for a key | Partly done |
| Trainers | "!" above their head, music sting, they walk up to you | With Route 1 |
| Hits | Short freeze (2–3 frames) + small shake on big hits; HP bar drains smoothly | Partly done |
| Menus | Cursor sound, slight bounce on the cursor, consistent gold look | Mostly done |

## 6. UI and text

- Replace the smooth font with **our own pixel font** (drawn by a tool, so no third-party asset): a bold one for names and titles, a thin one for dialogue. This is the single biggest "now it looks like a real GBA game" change.
- Area name sign and clock: same gold frame as the menus, pixel font.

## 7. One style, whoever draws it (the pipeline)

Every picture goes through the same steps before it goes in the game:

1. `gemini_open()` — **removes the Gemini sparkle mark** (always, automatically; `tools/gemini_watermark.py`).
2. Grid check — the picture is an exact multiple of 32 px, and walls and doors line up with tiles.
3. Palette snap — colours pulled onto the master palette (optional per picture, judged by eye).
4. Outline check — the outline colour and weight match the rules above.
5. Preview screenshot, looked at before it's called done.

And we give Gemini a **style sheet picture** (palette, a grass tile, a path edge, a tree, a house, a person) with every prompt, so each pack matches the last.

## 8. Recommendation (my picks, in order)

1. **Make the town match the new Gemini maps.** Either ask Gemini for a Hopewell Town map in the same style as North Meadow (fastest, best match), or rebuild `make_town.py` with textured grass tiles, path edges and shadows. I recommend asking Gemini for the picture and keeping our walk grid and doors.
2. **Pixel font.** Big visual win, small job.
3. **Tall grass that hides your legs + rustle**, and the **battle intro swirl**. These two make it *feel* like the real thing.
4. **Shadows and wall bases everywhere** (cheap, adds a lot of depth).
5. **Small life** (butterflies, birds, cloud shadows) once the above are in.

## 9. Plan

| Step | What | Who |
|---|---|---|
| A | North Meadow + Route 1 from the new pack: walk grids checked tile by tile, day/dusk/night swapping, above layer, warps from town | Claude |
| B | Pixel font + UI text pass | Claude |
| C | Tall grass (hide legs, sway, rustle), bump sound, battle intro swirl, door animation | Claude |
| D | Gemini prompt for the Hopewell Town map + style sheet picture (watermark removed on arrival) | Claude writes the prompt, owner runs Gemini |
| E | Town swapped to the Gemini picture; shadows, wall bases, small life | Claude |
| F | One body style for all people (Gemini walking sheets with the gauntlet on one hand, checked frame by frame) | Owner runs Gemini, Claude checks + wires in |
