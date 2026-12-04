# Shinobi Battle Move Studio

The user-supplied 40-move HTML is treated as data. Run `python tools/import_shinobi_studio.py path/to/studio.html` (Pillow) to decode its two embedded JSON objects and 160 PNG layers without executing the page. Each horizontal strip becomes a two-row (8-column) atlas with exact RGBA cells; a native 16-frame foreground strip would otherwise exceed 4096 px. The runtime catalog records the source SHA-256, layer pivots and sizes, per-frame timings, movement offsets, impact windows and audio cues. The separate fighter ZIP supplies base/idle art via the normal roster import, not this extractor.

- The game keeps its own arena, HUD and defender art. It draws the original back FX behind both fighters, the actor cell above the defender, front FX over both fighters, then mirrored stage foreground behind the HUD. Target effects use the real gameplay position of the defender when viewed from either side.
- At game 1× the authored first speed takes twice its original time; 2× is exactly the original Studio 1× table. The 3× setting scales the first table by 1.5 and the 4× setting uses the rounded Studio 2× table. The first authored hit marks the existing damage event; subsequent visible impact frames and frame-cued sounds do not add damage. The duration table already contains the contact holds in the supplied preview; we do not add another hit-stop timer.
- Reduced Motion keeps the readable move tell, actor frames, local target FX, and primary contact timing. It skips movement offsets, full-stage FX and camera shake and does not reintroduce the baked defender white-out.
- The Studio’s four synth cue profiles are routed through the normal game SFX channel. Its explicit silence cue stays silent. Existing normal hit sounds still communicate effectiveness. Other fighters keep their original move strips and fallbacks.

The 40 source clips are all base form. The catalog never invents a transformed version or substitutes a background from the HTML.
