# Opening visual direction

- The painted coastal night and rainbow comet come from the owner’s Gemini Pixel Art RPG pack: `05_title_menu/01_title_backdrop_640x360.png`. It is used unchanged as the title and name-entry backdrop.
- The regular and bold display fonts are the supplied HUMANMON Pixel faces from Gemini’s Visuals/UI pack. Godot 4.7.2 imported the BMFont atlas; the game stores equivalent native FontFile resources with embedded glyph textures. This avoids relying on parallel Windows imports of the source FNT and its PNG atlas.
- The bitmap faces are kept to curated opening text. The name field, dialogue, long notices, and most Settings body copy keep the existing readable text fonts.