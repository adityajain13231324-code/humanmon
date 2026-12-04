# Hopewell Town map art

The runtime Hopewell PNGs come from the owner-supplied Gemini vibrant-town assets in the organized AJ library: `asset_packs/art_and_ui/gemini_visual_ui_and_town_updates/2_starting_town_vibrant/overworld/`. The PNGs were copied intact; no proposal patch, generator, or bundled script was executed.

| Runtime asset | Supplied file | Purpose |
| --- | --- | --- |
| `hopewell_ground.png` | `hopewell_ground.png` | Leafier green terrain, small wildflower details, and warmer dirt paths with textured edges. |
| `hopewell_above.png` | `hopewell_above.png` | Transparent treetop and rooftop occlusion above characters. |
| `hopewell_lights.png` | `hopewell_lights.png` | Aligned night window and lamplight overlay. |
| `hopewell_anim_flowers.png` | `anim_flowers.png` | Matching backgrounds for Hopewell's swaying flower tiles. |

The three map layers are 1920×1472 pixels and align to the existing 60×46 map at 32 pixels per tile. The flower atlas is 64×64. The map data, collision, terrain types, flowers/sparkles positions, actors, door warps, and time/weather logic are unchanged. Other maps keep the existing shared animated-flower and tall-grass sprites.

The reviewed ground-painting changes from the pack are reflected in `tools/make_town.py`, so a future regeneration keeps the vibrant Hopewell palette. The generator writes a dedicated Hopewell flower atlas alongside the original shared atlas.
