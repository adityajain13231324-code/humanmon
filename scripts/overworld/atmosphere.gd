class_name Atmosphere
extends Node
## Everything that makes the overworld feel alive and changes with the clock (see WorldTime):
## the colour of the light, street lamps and windows glowing at night, chimney smoke, drifting cloud
## shadows, fireflies, rain and storms with lightning, plus the matching background sounds and music.
## The overworld screen makes one of these and calls setup(); nothing here touches the rules of the game.

const CLOUD_COUNT := 8
const RAIN_DROPS := 260
const WATER_HEAR := 9          # cells: how far away you can hear the sea

var main: Node
var map: TownMap
var story: Dictionary
var outdoors := true
var _motes: Node2D   # embers or drifting pages under a roof (map "motes")

var minute := 480.0
var night := 0.0               # 0 day ... 1 night (smoothed)
var weather := "clear"
var rain := 0.0                # 0 dry ... 0.6 rain ... 1 storm (smoothed)
var _tint := Color.WHITE

var _shade: ShadeLayer
var _lights: Node2D
var _smoke: SmokeLayer
var _flies: FireflyLayer
var _screen: RainLayer
var _bolt: ColorRect
var _bolt_tween: Tween
var _bolt_timer := 8.0
var _sound_timer := 0.0
var _last_hour := -1
var _last_day := -1
var _lights_were_on := false
var _water: Array[Vector2i] = []
var _rng := RandomNumberGenerator.new()


## world: the Node2D that scrolls with the camera; above: the roof/treetop sprite (effects go on top of it).
## screen_parent: the screen Control (rain and lightning are added there, under `before` = the dialogue box).
func setup(p_main: Node, p_map: TownMap, p_story: Dictionary, world: Node2D, screen_parent: Control, before: Control) -> void:
	main = p_main
	map = p_map
	story = p_story
	outdoors = not map.indoor and not map.covered
	_rng.seed = 99
	var size := Vector2(map.width * map.tile, map.height * map.tile)
	_smoke = SmokeLayer.new()
	_smoke.chimneys = map.smoke
	world.add_child(_smoke)
	_shade = ShadeLayer.new()
	_shade.map_size = size
	_shade.outdoors = outdoors
	world.add_child(_shade)
	if map.lights_path != "" and ResourceLoader.exists(map.lights_path):
		_lights = SparseSprite.make(load(map.lights_path))   # only the lit parts of the picture are drawn
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_lights.material = add
		_lights.modulate.a = 0.0
		world.add_child(_lights)
	_flies = FireflyLayer.new()
	if outdoors:
		_flies.place(map, _rng)
	world.add_child(_flies)
	if map.motes != "":
		_motes = MotesLayer.new()
		_motes.kind = map.motes
		_motes.place(map, _rng)
		world.add_child(_motes)
	_screen = RainLayer.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_parent.add_child(_screen)
	screen_parent.move_child(_screen, before.get_index())
	_bolt = ColorRect.new()
	_bolt.color = Color(0.92, 0.95, 1.0, 0.0)
	_bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bolt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_parent.add_child(_bolt)
	screen_parent.move_child(_bolt, before.get_index())
	if outdoors:
		for y in map.height:
			for x in map.width:
				if map.is_water(Vector2i(x, y)) and (x + y) % 2 == 0:
					_water.append(Vector2i(x, y))
	# start already settled (no fade-in when you walk through a door)
	minute = WorldTime.now(story, _settings())
	weather = WorldTime.weather(story, _settings())
	night = WorldTime.night_amount(minute)
	rain = _rain_target()
	_tint = _target_tint()
	_last_hour = int(minute / 60.0)
	_lights_were_on = night > 0.35 or rain > 0.8
	_apply()
	update_sound(_entry_cell())
	_sound_timer = 0.5


func _entry_cell() -> Vector2i:
	# Match the world spawn fallback so positional audio starts at the actual entry.
	var saved: Array = story.get("pos", Story.HOME)
	var cell := Vector2i(int(saved[0]), int(saved[1]))
	if map.is_blocked(cell) or str(map.warp_at(cell).get("kind", "")) == "step":
		var sp := map.spawn("home" if map.spawns.has("home") else "entrance")
		cell = Vector2i(int(sp[0]), int(sp[1]))
	return cell


func _settings() -> Dictionary:
	return main.get("settings")


func _rain_target() -> float:
	if not outdoors:
		return 0.0
	return {"rain": 0.6, "storm": 1.0}.get(weather, 0.0)


func _target_tint() -> Color:
	var n := WorldTime.night_amount(minute)
	if not outdoors:
		# rooms have their lamps on: only a little cooler and dimmer at night (a covered place keeps its own light)
		if map.tint != "":
			return Color(map.tint)
		return Color.WHITE.lerp(Color(0.86, 0.84, 0.94), n)
	return WorldTime.sky_tint(minute) * WorldTime.weather_tint(weather)


## Called every frame by the overworld. `player_cell` is used for the sea sound.
func tick(delta: float, player_cell: Vector2i) -> void:
	WorldTime.advance(story, _settings(), delta)
	minute = WorldTime.now(story, _settings())
	# a quiet note when midnight passes while you are out and about
	var day := WorldTime.day(story)
	if _last_day >= 0 and day > _last_day:
		main.call("toast", "Day %d begins" % day)
	_last_day = day
	var w := WorldTime.weather(story, _settings())
	if w != weather:
		weather = w
		_sound_timer = 0.0
	night = move_toward(night, WorldTime.night_amount(minute), delta * 0.5)
	rain = move_toward(rain, _rain_target(), delta * 0.25)
	var tt := _target_tint()
	_tint = _tint.lerp(tt, clampf(delta * 1.5, 0.0, 1.0))
	_apply()
	# lamps switching on at dusk, the town clock at 6, 12, 18 and midnight
	var on := night > 0.35 or rain > 0.8
	if on and not _lights_were_on and outdoors and map.id == Story.TOWN and _lights != null:
		main.call("sfx", "lights_on")
	_lights_were_on = on
	var hour := int(minute / 60.0)
	if hour != _last_hour:
		_last_hour = hour
		if outdoors and map.id == Story.TOWN and hour % 6 == 0:
			main.call("sfx", "clock_chime")
	# storms: lightning now and then, thunder a moment later
	if outdoors and weather == "storm" and rain > 0.7:
		_bolt_timer -= delta
		if _bolt_timer <= 0.0:
			_bolt_timer = _rng.randf_range(7.0, 15.0)
			_lightning()
	_sound_timer -= delta
	if _sound_timer <= 0.0:
		_sound_timer = 0.5
		update_sound(player_cell)


func _apply() -> void:
	# Low effects (for slow laptops and phones) keeps the light and the weather's colour but drops what moves:
	# drifting cloud shadows, smoke, fireflies, rain streaks and lightning flashes.
	var low := bool(_settings().get("low_effects", false))
	var reduced := bool(_settings().get("reduced_motion", false)) or low
	_shade.reduced = reduced
	_shade.tint = _tint
	_shade.cloud_amount = 0.0 if not outdoors or low else (1.0 - night) * (1.0 - rain) * (1.6 if weather == "cloudy" else 1.0)
	_shade.wind = 1.0 + rain * 2.0
	if _lights != null:
		var lit := maxf(night, rain * 0.45)
		_lights.modulate.a = lit if reduced else clampf(lit * (0.96 + 0.04 * sin(Time.get_ticks_msec() * 0.011)), 0.0, 1.0)
	_smoke.reduced = reduced
	_smoke.wind = 6.0 + rain * 26.0
	_smoke.rate = 1.0 if night > 0.3 or minute < 600.0 else 0.55
	_smoke.tint = Color.WHITE.lerp(Color(0.55, 0.58, 0.72), night)
	if _motes != null:
		_motes.set("on", not reduced)
	_flies.amount = 0.0 if not outdoors or reduced else clampf((night - 0.5) * 2.0, 0.0, 1.0) * (1.0 - clampf(rain * 2.0, 0.0, 1.0))
	_screen.amount = rain
	_screen.wind = 0.25 + rain * 0.35
	_screen.reduced = reduced
	if reduced or not outdoors or weather != "storm":
		_clear_lightning()
	_bolt.visible = _bolt.color.a > 0.002   # an unseen full-screen rect still costs a full-screen draw


func _clear_lightning() -> void:
	if _bolt_tween != null and _bolt_tween.is_valid():
		_bolt_tween.kill()
	if _bolt.color.a > 0.0:
		_bolt.color.a = 0.0


func _lightning() -> void:
	_clear_lightning()
	if not bool(_settings().get("reduced_motion", false)) and not bool(_settings().get("low_effects", false)):
		_bolt.visible = true
		_bolt_tween = _bolt.create_tween()
		_bolt_tween.tween_property(_bolt, "color:a", 0.75, 0.04)
		_bolt_tween.tween_property(_bolt, "color:a", 0.1, 0.08)
		_bolt_tween.tween_property(_bolt, "color:a", 0.55, 0.04)
		_bolt_tween.tween_property(_bolt, "color:a", 0.0, 0.35)
	var wait := _rng.randf_range(0.35, 1.4)
	var which := "thunder_1" if _rng.randf() < 0.5 else "thunder_2"
	get_tree().create_timer(wait).timeout.connect(func():
		if is_instance_valid(self) and outdoors and weather == "storm":
			main.call("ambience_once", which))


## Picks the background sounds and music for this place, time and weather.
func update_sound(player_cell: Vector2i, instant := false) -> void:
	var bed := ""
	var bed_db := 0.0
	if weather == "storm":
		bed = "rain_heavy"
	elif weather == "rain":
		bed = "rain_light"
	elif outdoors:
		bed = "crickets_night" if night > 0.5 else ("wind" if weather == "cloudy" else "birds_day")
	if map.id == Story.COMET_HOLLOW:
		if weather not in ["rain", "storm"]:
			bed = "comet_hollow_wind" if ResourceLoader.exists("res://assets/ambience/comet_hollow_wind.wav") else "wind"
			bed_db = -8.0
		else:
			bed_db = -3.0
	if map.id == "windline_ridge" and weather not in ["rain", "storm"]:
		bed = "wind"
		bed_db = -4.0
	if map.id == "sable_ink_cave":
		# Underground: no rain leak, just dripping water and a low rumble (tools/make_cave_ambience.py).
		bed = "cave_drips" if ResourceLoader.exists("res://assets/ambience/cave_drips.wav") else ""
		bed_db = 0.0
	if map.ambience != "" and weather not in ["rain", "storm"] and ResourceLoader.exists("res://assets/ambience/%s.wav" % map.ambience):
		bed = map.ambience
		bed_db = -9.0 if map.id == "route1_fork" else -5.0
	if not outdoors and bed != "" and map.id != "sable_ink_cave":
		bed_db = -14.0          # rain on the roof, heard from inside
	main.call("ambience", "bed", bed, bed_db, instant)
	var sea_db := -80.0
	if outdoors and not _water.is_empty() and player_cell.x > -50:
		var best := 999.0
		for c in _water:
			best = minf(best, Vector2(c - player_cell).length())
		if best < WATER_HEAR:
			sea_db = lerpf(-2.0, -26.0, best / WATER_HEAR)
	var shore := ""
	if sea_db > -79.0:
		if map.id in [Story.TOWN, Story.COMET_HOLLOW]:
			shore = "sea_waves"
		elif map.id == "kogane_crossing" and ResourceLoader.exists("res://assets/ambience/kogane_river.wav"):
			shore = "kogane_river"   # the river and the waterwheel's knock, louder as you walk to the water
	main.call("ambience", "sea", shore, sea_db, instant)
	# the place's own sound (town crowd, clocks, ropeway wind...) from data/audio/place_ambience.json
	var place := PlaceAmbience.pick(map.id, story, night, weather)
	main.call("ambience", "place", str(place["track"]), float(place["db"]), instant)
	main.call("music", music_track(), 0.0 if instant else 1.2)


func music_track() -> String:
	if map.music_festival != "" and Story.has(story, LanternScenes.FESTIVAL_FLAG) and bool(main.call("has_music", map.music_festival)):
		return map.music_festival
	var after := str(map.music_after.get("music", ""))
	if after != "" and Story.has(story, str(map.music_after.get("flag", ""))) and bool(main.call("has_music", after)):
		return after
	if map.music != "" and bool(main.call("has_music", map.music)):
		return map.music
	if map.music_fallback != "" and bool(main.call("has_music", map.music_fallback)):
		return map.music_fallback
	if map.id == Story.COMET_HOLLOW and bool(main.call("has_music", "comet_hollow")):
		return "comet_hollow"
	var want := "town"
	if map.indoor:
		# one shared song for every building in town (the owner's `indoors` file); otherwise each room's own tune
		if bool(main.call("has_music", "indoors")):
			return "indoors"
		want = {"center": "center", "lab": "lab"}.get(map.id, "home")
	else:
			if weather in ["rain", "storm"] and bool(main.call("has_music", "town_rain")):
				want = "town_rain"
			elif WorldTime.night_amount(minute) > 0.5:
				want = "town_night"
	if not bool(main.call("has_music", want)):
		want = "town"
	return want


# ================================================================== layers

## Multiplies the colour of everything under it: the time-of-day tint, then soft cloud shadows.
class ShadeLayer extends Node2D:
	var tint := Color.WHITE
	var map_size := Vector2.ZERO
	var outdoors := true
	var cloud_amount := 0.0
	var wind := 1.0
	var reduced := false
	var _clouds: Array = []
	var _tex: GradientTexture2D
	var _k := 1.0

	func _ready() -> void:
		var mul := CanvasItemMaterial.new()
		mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		material = mul
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0.80, 0.82, 0.90), Color(0.86, 0.88, 0.94), Color.WHITE])
		_tex = GradientTexture2D.new()
		_tex.gradient = g
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		_tex.width = 128
		_tex.height = 64
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in Atmosphere.CLOUD_COUNT:
			_clouds.append({"pos": Vector2(r.randf() * map_size.x, r.randf() * map_size.y),
				"size": Vector2(r.randf_range(320, 520), r.randf_range(150, 240)), "speed": r.randf_range(7, 13)})

	var _drawn_tint := Color(-1, -1, -1)
	var _drawn_clouds := -1.0

	func _process(delta: float) -> void:
		var moving := not reduced and cloud_amount > 0.05
		if moving:
			for c in _clouds:
				c["pos"].x += c["speed"] * wind * delta
				c["pos"].y += c["speed"] * 0.35 * wind * delta
				if c["pos"].x > map_size.x + 40:
					c["pos"].x = -c["size"].x - 40
				if c["pos"].y > map_size.y + 40:
					c["pos"].y = -c["size"].y - 40
		# redraw only when something changed (drifting clouds, the light's colour), not every frame
		if moving or tint != _drawn_tint or cloud_amount != _drawn_clouds:
			queue_redraw()

	func _draw() -> void:
		_drawn_tint = tint
		_drawn_clouds = cloud_amount
		if tint != Color.WHITE:
			draw_rect(Rect2(Vector2(-200, -200), map_size + Vector2(400, 400)), tint)
		if cloud_amount > 0.05:
			_set_strength(clampf(cloud_amount, 0.0, 1.0))
			for c in _clouds:
				draw_texture_rect(_tex, Rect2(c["pos"], c["size"]), false)

	## Multiplying can only darken, so a fainter shadow needs lighter colours in the gradient itself.
	func _set_strength(k: float) -> void:
		if absf(k - _k) < 0.04:
			return
		_k = k
		_tex.gradient.set_color(0, Color.WHITE.lerp(Color(0.80, 0.82, 0.90), k))
		_tex.gradient.set_color(1, Color.WHITE.lerp(Color(0.86, 0.88, 0.94), k))


## Grey puffs that rise from the chimney tops and drift with the wind.
class SmokeLayer extends Node2D:
	var chimneys: Array = []
	var wind := 6.0
	var rate := 1.0
	var tint := Color.WHITE
	var reduced := false
	var _puffs: Array = []
	var _timers: Array = []
	var _r := RandomNumberGenerator.new()

	func _ready() -> void:
		_r.seed = 3
		for i in chimneys.size():
			_timers.append(_r.randf() * 1.0)

	func _process(delta: float) -> void:
		if reduced:
			if not _puffs.is_empty():
				_puffs.clear()
				queue_redraw()
			return
		for i in chimneys.size():
			_timers[i] -= delta * rate
			if _timers[i] <= 0.0:
				_timers[i] = _r.randf_range(0.45, 0.8)
				var c: Array = chimneys[i]
				_puffs.append({"p": Vector2(float(c[0]) + _r.randf_range(-1.5, 1.5), float(c[1])),
					"v": Vector2(_r.randf_range(-2, 2), _r.randf_range(-16, -11)), "age": 0.0, "life": _r.randf_range(2.4, 3.4)})
		var keep: Array = []
		for p in _puffs:
			p["age"] += delta
			if p["age"] < p["life"]:
				p["p"] += (p["v"] + Vector2(wind * minf(p["age"], 1.5), 0)) * delta
				keep.append(p)
		_puffs = keep
		queue_redraw()

	func _draw() -> void:
		var b := ShapeBatch.new()   # every puff in one draw call (the browser build pays per call)
		for p in _puffs:
			var k: float = p["age"] / p["life"]
			var r := lerpf(2.5, 8.0, k)
			var a := (1.0 - k) * 0.55 * minf(p["age"] * 4.0, 1.0)
			b.circle(p["p"], r, Color(0.78, 0.78, 0.80, a) * tint)
			b.circle(p["p"] + Vector2(-r * 0.3, -r * 0.3), r * 0.55, Color(0.95, 0.95, 0.96, a * 0.8) * tint)
		b.flush(self)


## Little green-gold lights over the flowers and grass on warm, dry nights.
class FireflyLayer extends Node2D:
	var amount := 0.0
	var _flies: Array = []
	var _t := 0.0

	func _ready() -> void:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func place(m: TownMap, r: RandomNumberGenerator) -> void:
		var spots: Array = []
		for y in m.height:
			for x in m.width:
				var t := m.terrain_at(Vector2i(x, y))
				if t == "*" or t == ",":
					spots.append(Vector2i(x, y))
		spots.shuffle()
		for i in mini(40, spots.size()):
			var c: Vector2i = spots[(i * 7919) % spots.size()]
			_flies.append({"base": Vector2(c * m.tile) + Vector2(r.randf_range(0, 32), r.randf_range(-8, 24)),
				"ph": r.randf() * TAU, "sp": r.randf_range(0.5, 1.1)})

	var _drawn_lit := false

	func _process(delta: float) -> void:
		_t += delta
		# redraw while they glow, and once more when they go out (not every frame of every day)
		if amount > 0.01 or _drawn_lit:
			queue_redraw()

	func _draw() -> void:
		_drawn_lit = amount > 0.01
		if amount <= 0.01:
			return
		var b := ShapeBatch.new()   # all 40 flies in one draw call instead of 80
		for f in _flies:
			var t: float = _t * f["sp"] + f["ph"]
			var p: Vector2 = f["base"] + Vector2(sin(t * 0.8) * 12.0, cos(t * 1.3) * 7.0 + sin(t * 0.4) * 4.0)
			var glow := (0.5 + 0.5 * sin(t * 3.0)) * amount
			b.circle(p, 5.0, Color(0.55, 0.85, 0.25, 0.18 * glow))
			b.circle(p, 1.6, Color(0.95, 1.0, 0.55, 0.9 * glow))
		b.flush(self)


## Specks drifting over the floor of a covered place (map "motes"): "embers" rise from the floor and flicker out,
## orange; "pages" are scraps of paper that drift down, turning. Off with reduced motion.
class MotesLayer extends Node2D:
	var kind := "embers"
	var on := true
	var _specks: Array = []
	var _t := 0.0
	var _h := 0.0

	func place(m: TownMap, r: RandomNumberGenerator) -> void:
		_h = m.height * m.tile
		var open: Array = []
		for y in m.height:
			for x in m.width:
				if not m.is_blocked(Vector2i(x, y)):
					open.append(Vector2i(x, y))
		if open.is_empty():
			return
		for i in mini(70, open.size()):
			var c: Vector2i = open[r.randi() % open.size()]
			_specks.append({"x": float(c.x * m.tile) + r.randf_range(0, 32), "y": float(c.y * m.tile) + r.randf_range(0, 32),
				"ph": r.randf(), "sp": r.randf_range(0.6, 1.3), "sw": r.randf_range(4.0, 12.0)})
		if kind == "embers":
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			material = add

	func _process(delta: float) -> void:
		_t += delta
		if on:
			queue_redraw()

	func _draw() -> void:
		if not on:
			return
		var b := ShapeBatch.new()
		for s: Dictionary in _specks:
			var life: float = fmod(_t * 0.12 * float(s["sp"]) + float(s["ph"]), 1.0)   # 0..1 over its rise or fall
			if kind == "embers":
				var p := Vector2(float(s["x"]) + sin(_t * 1.7 + float(s["ph"]) * 9.0) * float(s["sw"]) * 0.4, float(s["y"]) - life * 70.0)
				var a := sin(life * PI) * (0.6 + 0.4 * sin(_t * 9.0 + float(s["ph"]) * 20.0))
				b.circle(p, 3.0, Color(1.0, 0.45, 0.1, 0.2 * a))
				b.circle(p, 1.0, Color(1.0, 0.8, 0.4, 0.9 * a))
			else:
				var p := Vector2(float(s["x"]) + sin(_t * 0.9 + float(s["ph"]) * 7.0) * float(s["sw"]), float(s["y"]) - 40.0 + life * 90.0)
				var a := sin(life * PI) * 0.85
				var w := 2.0 + 1.5 * absf(sin(_t * 2.0 + float(s["ph"]) * 5.0))   # turning: wide, then edge-on
				b.polygon(PackedVector2Array([p + Vector2(-w * 0.5, -1.5), p + Vector2(w * 0.5, -1.5), p + Vector2(w * 0.5, 1.5),
					p + Vector2(-w * 0.5, 1.5)]), Color(0.98, 0.96, 0.9, a))
		b.flush(self)


## Rain on the screen: slanted streaks and small splashes. 0.6 = rain, 1 = storm.
## The drops live in packed arrays (not one Dictionary each): the same rain, a lot less work per frame
## for the browser build.
class RainLayer extends Control:
	var amount := 0.0
	var wind := 0.3
	var reduced := false
	var _pos := PackedVector2Array()      # each drop's position
	var _speed := PackedFloat32Array()    # pixels per second
	var _len := PackedFloat32Array()      # streak length
	var _splash_pos := PackedVector2Array()
	var _splash_age := PackedFloat32Array()
	var _lines := PackedVector2Array()    # this frame's streaks, two points each
	var _had_rain := false
	var _r := RandomNumberGenerator.new()

	func _ready() -> void:
		_r.seed = 11
		for i in Atmosphere.RAIN_DROPS:
			_pos.append(Vector2(_r.randf() * 700 - 30, _r.randf() * 400 - 20))
			_speed.append(_r.randf_range(380, 560))
			_len.append(_r.randf_range(6, 11))

	func _process(delta: float) -> void:
		if amount <= 0.01:
			if _had_rain:
				_had_rain = false
				_splash_pos.clear()
				_splash_age.clear()
				queue_redraw()
			return
		_had_rain = true
		if reduced:
			_splash_pos.clear()
			_splash_age.clear()
			queue_redraw()
			return
		var count := int(_pos.size() * amount)
		var fall := Vector2(wind, 1.0)
		var dir := fall.normalized()
		_lines.resize(count * 2)
		for i in count:
			var p := _pos[i] + fall * _speed[i] * delta
			if p.y > 370:
				if _r.randf() < 0.35:
					_splash_pos.append(Vector2(p.x - 20, _r.randf_range(40, 356)))
					_splash_age.append(0.0)
				p = Vector2(_r.randf() * 700 - 60, _r.randf_range(-30, -5))
			_pos[i] = p
			_lines[i * 2] = p
			_lines[i * 2 + 1] = p + dir * _len[i]
		var keep_pos := PackedVector2Array()
		var keep_age := PackedFloat32Array()
		for j in _splash_age.size():
			var age := _splash_age[j] + delta
			if age < 0.28:
				keep_pos.append(_splash_pos[j])
				keep_age.append(age)
		_splash_pos = keep_pos
		_splash_age = keep_age
		queue_redraw()

	func _draw() -> void:
		if amount <= 0.01:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.40, 0.55, 0.10 * amount))
		if reduced:
			return
		var count := int(_pos.size() * amount)
		if _lines.size() != count * 2:   # drawn before the first _process of this rain amount
			var dir := Vector2(wind, 1.0).normalized()
			_lines.resize(count * 2)
			for i in count:
				_lines[i * 2] = _pos[i]
				_lines[i * 2 + 1] = _pos[i] + dir * _len[i]
		if count > 0:
			draw_multiline(_lines, Color(0.78, 0.85, 1.0, 0.42), 1.0)   # the same 1-pixel streaks, one call
		var b := ShapeBatch.new()   # all the splashes in one draw call (each was its own)
		for j in _splash_age.size():
			var k := _splash_age[j] / 0.28
			var w := lerpf(2.0, 7.0, k)
			b.arc(_splash_pos[j], w, PI, TAU, 8, Color(0.85, 0.9, 1.0, 0.5 * (1.0 - k)), 1.0)
		b.flush(self)
