# COMET HOLLOW | art and story handoff

**Optional location, now wired into Story Mode.** A left/west trail out of Hopewell leads to a contained impact site. A mysterious, deliberately crafted contraption sits in the middle. The player can leave at any time, there is no mandatory battle, and nothing here changes the Six Stones or grants a power.

**Continuity:** the intro shows the star splitting into six lights and the gauntlet appearing on the player's hand. Hale detected six signals. This visit adds an unexplained connection: the contraption's six markings match the gauntlet, but there is a small unlit notch outside its ring. The notch is not a socket. Do not establish a seventh Stone, a builder, an origin, or that the machine itself fell with the meteor.

## First visit, roughly one minute

1. **Find it.** Mom mentions a glow over the west trail. A weathered sign confirms the turn. The optional path opens after the starter; North Meadow remains the intended story route.
2. **Read it before being told.** Warm Hopewell grass gives way to scraped dirt, displaced earth and outward cracks. The camera follows the walk past the rim, where the tidy shape can finally be seen. No forced pan.
3. **Inspect it.** Quiet click, six little lights echoing the gauntlet, then a dull-silver notch becomes readable. The light fades and the notch remains. No tutorial popup, quest marker, inventory or mandatory fight.
4. **Come back.** The machine is inert except for a faint seam. At night the hollow feels different. An optional one-line Hale reaction never sets a new objective.

## Art lock

- Match HUMANMON's bright GBA-inspired top-down art at **native 32 px per tile**. Walker frames are 32×48. Light upper-left, shadows lower-right; 3–4 hue-shifted tones per material, colored outlines, crisp clusters, no blur or painted horizon.
- Map **30 columns × 22 rows, 960×704 px**, zero-based (x,y) from top left. All full-map layers share size, origin and registration. One east-edge exit **(29,16)**; arrival **(27,16)** facing west. Keep **x24–29/y16** clean, then arc southwest-to-center through **(22,15), (20,14), (18,13)** to the walkable south approach **(14,12)–(15,12)**. There should be at least two clear tiles between tall obstacles. No other edge should look like an exit.
- **Town connection:** Hopewell is 60 x 46. Add a step portal at the visible west border gap **(0,29) and (0,30)**, reachable from home (8,19). Return to **(2,29)** facing east. The sign is at **(2,28)** and can be read from any cardinal neighbor using Z, Enter, or a left click on the board.
- Crater rim: irregular ellipse **x5–24/y3–18**, not a perfect circle. The low north shoulder **x7–22/y4–6** can hold a short optional lookout. Don't paint a sheer cliff across a walkable route. The author supplies collision separately.
- Device fits **x13–16/y9–11**: separate **128×96 px** sprite at pixel origin **(416,288)**. No sprite overhang on the south interaction path; action from **(14,12)** facing north. Ground under it is scuffed and flat. No device drawn onto ground.
- Clue spots: fused grit near **(20,14)** (flat and walkable; interact from a neighbor if needed), trail marker at **(27,17)**, clear of the exit. Palette: Hopewell green and honey path at entry; wine-purple soil shadows, cool slate and sparse ember-gold cracks in the bowl; ink navy, worn brass and subdued teal on the device. Bright cyan reserved for the reveal.
- If a generation misses scale or registration, use it as a paint-over reference and realign individual tiles; do not stretch the artwork to fit. No watermarks, labels, screenshots of UI, characters, NPCs or third-party logos. Use the **new Hopewell ground and an in-game screenshot with a walker** as style references.

## Copy/paste prompts

### 01 · Ground map

> Draw just the opaque ground layer of Comet Hollow, a top-down pixel RPG location matching the attached HUMANMON Hopewell reference. Native 960×704 px exactly, 30×22 tiles at 32 px, origin top left. Do not draw the tile grid. One EAST edge exit at (29,16), arrival (27,16) facing west. Keep x24–29/y16 straight and walkable; lead gently to the south approach at (14,12) and (15,12), via (22,15), (20,14) and (18,13). Create an irregular impact bowl inside x5–24/y3–18: interrupted turf rim, scuffed earth, debris and faint cracks pointing outward. Make x7–22/y4–6 a low north shoulder. Warm green grass and honey path near the entrance, wine-purple soil and slate rocks in the crater. Leave x13–16/y9–11 flat and empty for a separate 4×3-tile device. No painted device, door, labels, characters, scenery beyond the map, logos or blur. Top-left light, 3–4 tones per material, hue-shifted shadows. Return one opaque PNG: comet_hollow_ground.png.

### 02 · Canopy / occlusion

> Use the attached Comet Hollow ground for registration. Draw only its transparent foreground/above layer: 960×704 PX RGBA, exactly same top-left origin. Add just a few overhanging leaf tips or near-rim pixels a walker could reasonably pass behind. Do not reproduce the ground, rocks, shadows, cracks, device or whole trees. Leave the east route, device footprint and x13–16/y12–13 approach completely transparent. Return one truly transparent PNG: comet_hollow_above.png.

### 03 · Night lights

> Use the attached ground only for registration. Return a 960×704 px RGBA overlay at the exact same origin, with three or four faint blue-green fragment glints around the crater and one modest amber light beside (27,17). A few stepped pixels for falloff, mostly transparent. Do not draw the scene, tint the whole canvas, show a starry sky, bake any device light, or use white flashes. Return comet_hollow_lights.png.

### 04 · The mysterious contraption

> Draw one original squat, asymmetrical instrument half-set into the ground. A worn brass ring surrounds an ink-navy slate face with six engraved points, a few dull bolts, and a small shallow notch outside the ring. It should look like an instrument of unknown purpose, not a portal, treasure chest, weapon or spaceship cockpit. Match the supplied HUMANMON palette, upper-left light, thick pixel clusters and colored outlines. Export three separate, registered 128×96 px transparent PNGs with identical outer silhouette, alpha, foot placement and origin: device_dormant.png (almost dark); device_answer.png (six restrained teal points and a dull-silver notch, not a socket); device_afterglow.png (six points dark, faint seam and notch still readable). Only the face markings change between states. No ground, background, text, characters or contact sheet.

### 05 · Optional detail props and effect

> Draw three separate 32×32 px RGBA sprites: fused_grit.png (a flat clump of cooled dark glass and dust), trail_marker.png (a blank wooden board with one warm rivet), and rim_pebbles.png (three irregular slate chips). Same light, native scale, visual weight and palette as the ground; no text or square background. Optional device_pulse.png: six registered 128×96 frames in one horizontal strip, same origin as device_answer.png. Animate only a subtle, short pulse from the six marks; no whiteout, flashing, altering the machine silhouette or painting the floor. The static answer sprite is enough for Reduced Motion.

## Complete dialogue and state sheet

Keep existing Mom, Hale, starter and progression beats. Speaker/condition labels below are not displayed text.

| Trigger | Condition and behavior | Lines |
|---|---|---|
| Mom, introductory hint | Add near her existing guidance to visit Hale, once. | **Mom:** “I saw a glow low over the west trail before dawn.” / “See Professor Hale first. The trail can wait.” |
| Mom, optional repeat | After the starter and before first visit. Do not replace healing. | **Mom:** “If you check the west trail, take {hero} with you.” |
| Hopewell west sign, before partner | No warp yet. | **Sign:** “WEST TRAIL” / **Player:** “I'll see Professor Hale before I go out there.” |
| Hopewell west sign, with partner | West warp opens; safe arrival at (27,16). | **Sign:** “WEST TRAIL” / “Fresh cracks ahead. Watch your step.” |
| First reach inside the rim | One-time thought; set proposed flag comet_hollow_seen. | **Player:** “The grass stops in a ring.” / “What made that?” |
| Fused grit | Optional inspect, repeatable. | **Narration:** “The dirt has fused into little black beads.” / **Player:** “The cracks all lead back to the middle.” |
| First contraption interaction | South approach; has starter and not yet linked; starts dormant. | **Narration:** “The metal is cold. Then your gauntlet hums.” / “A soft click. Six tiny marks light up.” / **Player:** “That's the same pattern as my gauntlet.” / “Except for that little notch outside the ring.” / **Narration:** “The marks dim. The notch stays.” |
| Contraption revisit | Proposed flag comet_hollow_linked; static afterglow. | **Player:** “The lights are gone. The notch is still there.” |
| Optional Hale reaction | Once after the reveal; do not remove his North Meadow guidance. Omit if it crowds the story flow. | **Prof. Hale:** “Six marks, just like your gauntlet?” / “I don't know what that machine is. Not yet.” |
| East return | Always available. Return to Hopewell at (2,29), facing east; never spawn on the west-border warp. | No dialogue. |

**Reveal timing:** interact → soft click → show answer art during the matching-pattern line → notice the notch → change to afterglow. Save comet_hollow_linked only after completing the reveal; aborting it should not lose access. Use static answer art with no flash or camera shake in Reduced Motion. No reward, hidden combat or resource consumption.

## Greenlight before implementation

Approve precise west/east connection and ground art first. Inspect the route at the normal gameplay viewport, then acquire registered sprite states. Night glow, props and Hale are polish. Later playtest gate behavior, uninterrupted return, repeat/save/reload behavior, readable lighting and Reduced Motion. The map and reveal are implemented. Optional Hale dialogue is not implemented. The supplied runtime score, device cue and wind are implemented. COMET HOLLOW - MUSIC AND ASSET PROMPTS.txt is the original production prompt sheet.
