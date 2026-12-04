# Route scenery and Windline Vista

- Only rendered decorations are mounted, with deliberately sparse authored
  locations. This adds no wild rolls, colliders, map exits, rewards or save
  flags. The campfire depends on a static blocked tile in the ridge map; koi
  rely on water terrain validation.
- Adopted loops with native transparent frame dimensions from
  `humanmon_12_animated_details_pack.zip`: orange and blue butterflies, night
  fireflies, a hopping robin, koi, sleeping cat, campfire, koi banners,
  drifting garden petals, and cave fungi. These render behind moving actors or
  in foot-height depth order. The frog is held back: these maps do not depict
  an authored lily-pad habitat, and the tested fish suit Kogane better.
- The pack's 48-pixel front-view wheel is not an overlay for the 100-pixel
  angled wheel in the actual Kogane background. The adopted tread is a
  palette-matched derivation from that exact map image, restricted to the
  original paddle rails. The original hub, rim, support, and reflections
  remain. Rebuild with `python tools/make_route_life_waterwheel.py path/to/kogane_crossing_day_ground.png`
  if the source art is deliberately replaced and its geometry has not changed.
- Reduced Motion hides the drifting sprites and holds other props at a
  static frame, preserving scenic silhouettes. Both daytime wildlife and
  nocturnal fireflies hide in rain or storms. Fireflies fade in after dusk.
- The optional scenic image is displayed when reading the Windline overlook
  sign, not as the default title and not as an overworld navigation image.
  The lookout has no transition animation and can be dismissed by keyboard
  or its focused Back to the trail button.
- Other optional sheets are concept/prop supply, not pre-positioned in runtime:
  drop-in crops would introduce new terrain silhouettes without matching
  collision or may duplicate props painted directly into the source maps.
