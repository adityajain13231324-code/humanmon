class_name StoryIntro
extends Control
## Story Mode opening: name entry, then the cutscene (all text in data/story/hopewell_dialogue.json -> "intro").
##   1. Title cards        2. Hopewell at night     3. The boy's wish at his window
##   4. A shooting star splits into six lights that fly into his hand     5. White flash
##   6. "The next morning..."   7. The gauntlet close-up, stones lighting up   8. Mom calls -> the town map
## Esc skips the cutscene. Pictures: assets/story/ (made by tools/make_cutscene.py).

const LAYOUT_PATH := "res://data/story/cutscene.json"
const PLAYER_PLAIN := preload("res://assets/overworld/people/player_plain.png")
const PLAYER := preload("res://assets/overworld/people/player.png")
const TOWN_TEX := preload("res://assets/story/night_town.png")
const NIGHT_TEX := preload("res://assets/story/bedroom_night.png")
const MORNING_TEX := preload("res://assets/story/bedroom_morning.png")
const OPENING := preload("res://scripts/ui/opening_palette.gd")
const GAUNTLET_TEX := preload("res://assets/story/gauntlet.png")
const LIGHT_ORDER := ["reality", "soul", "time", "mind", "space", "power"]

var main: Node
var text: StoryText
var layout: Dictionary = {}
var player_name := Story.DEFAULT_NAME
var dialog: DialogueBox

var _stage: Control        # holds the current scene's pictures
var _flash: ColorRect
var _skip_hint: Label
var _over := false         # skipped (or finished)
var _in_cutscene := false
var _name_edit: LineEdit
var _name_panel: Panel


# ================================================================== little drawing helpers

## Twinkling stars over a rectangle (night sky).
class Twinkle extends Control:
	var stars: Array = []
	var t := 0.0
	var window_glow := Rect2()   # the boy's window in the town picture (pulses softly)

	func setup(area: Rect2, count: int, seed_: int) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = seed_
		for i in count:
			stars.append([Vector2(r.randf_range(area.position.x, area.end.x), r.randf_range(area.position.y, area.end.y)), r.randf() * TAU, r.randf_range(1.5, 3.5), r.randi() % 3 == 0])

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		for s in stars:
			var a := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * float(s[2]) + float(s[1])))
			var p: Vector2 = (s[0] as Vector2).floor()
			var c := Color(1, 1, 0.9, a)
			draw_rect(Rect2(p, Vector2(2, 2)), c)
			if bool(s[3]) and a > 0.8:
				draw_rect(Rect2(p + Vector2(-2, 0), Vector2(6, 2)), Color(c, a * 0.5))
				draw_rect(Rect2(p + Vector2(0, -2), Vector2(2, 6)), Color(c, a * 0.5))
		if window_glow.size.x > 0:
			draw_rect(window_glow, Color(1, 0.85, 0.5, 0.12 + 0.1 * sin(t * 2.0)))


## The sky behind the bedroom window, with the shooting star.
class WindowSky extends Control:
	var night := true
	var star := Vector2(-100, -100)
	var star_dir := Vector2(1, 0.55).normalized()
	var star_glow := 0.0
	var tw: Twinkle

	func _ready() -> void:
		clip_contents = true
		tw = Twinkle.new()
		tw.setup(Rect2(Vector2.ZERO, size), 14, 3)
		tw.size = size
		tw.visible = night
		add_child(tw)

	func _process(_delta: float) -> void:
		tw.visible = night
		queue_redraw()

	func _draw() -> void:
		var top := Color("0c1034") if night else Color("8cc4f0")
		var bot := Color("2c2460") if night else Color("d4ecfa")
		for i in 6:
			draw_rect(Rect2(0, size.y * i / 6.0, size.x, size.y / 6.0 + 1), top.lerp(bot, i / 5.0))
		if not night:
			for c in [Vector2(20, 22), Vector2(86, 60)]:
				draw_circle(c, 10, Color(1, 1, 1, 0.9))
				draw_circle(c + Vector2(10, 3), 8, Color(1, 1, 1, 0.9))
				draw_circle(c + Vector2(-10, 4), 7, Color(1, 1, 1, 0.9))
			return
		if star.x > -50:
			for i in 14:
				var p := star - star_dir * i * 3.0
				draw_circle(p, maxf(0.5, 2.5 - i * 0.15), Color(1, 0.95, 0.75, 0.9 - i * 0.06))
			draw_circle(star, 3, Color.WHITE)
		if star_glow > 0.0:
			draw_circle(star, 6 + star_glow * 18, Color(1, 1, 0.9, 0.25 * star_glow))
			draw_circle(star, 3 + star_glow * 8, Color(1, 1, 1, 0.8))


## The six colored lights (they fly out of the window and into the boy's hand).
class Lights extends Control:
	var items: Array = []   # [position, color, radius]

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for it in items:
			var p: Vector2 = it[0]
			var c: Color = it[1]
			var r: float = it[2]
			draw_circle(p, r * 3.0, Color(c, 0.18))
			draw_circle(p, r * 1.8, Color(c, 0.4))
			draw_circle(p, r, c.lightened(0.3))
			draw_circle(p - Vector2(r, r) * 0.3, r * 0.4, Color(1, 1, 1, 0.9))


## Stones on the gauntlet close-up: each one ignites (flash ring + glow) when it lights up.
## Gems are the owner's Gemini pictures in assets/story/stones/<id>.png (fall back to drawn circles).
class GauntletStones extends Control:
	var sockets: Dictionary = {}
	var colors: Dictionary = {}
	var lit: Dictionary = {}     # id -> 0..1 (fade in)
	var _since: Dictionary = {}  # id -> seconds since it started lighting
	var _gems: Dictionary = {}
	var t := 0.0
	var finale := 0.0            # 0..1 all six blaze together at the end

	func _ready() -> void:
		for id in sockets:
			var path := "res://assets/story/stones/%s.png" % id
			if ResourceLoader.exists(path):
				_gems[id] = load(path)

	func _process(delta: float) -> void:
		t += delta
		for id in lit:
			if float(lit[id]) > 0.0:
				_since[id] = float(_since.get(id, 0.0)) + delta
		queue_redraw()

	func _draw() -> void:
		for id in lit:
			var a := float(lit[id])
			if a <= 0.0 or not sockets.has(id):
				continue
			var s: Array = sockets[id]
			var p := Vector2(float(s[0]), float(s[1]))
			var r := float(s[2])
			var c := Color(str(colors.get(id, "ffffff")))
			var since := float(_since.get(id, 0.0))
			var pulse := 0.5 + 0.5 * sin(t * 3.2 + p.x * 0.05)
			# soft glow (stronger in the finale)
			var g := a * (0.55 + 0.25 * pulse + finale * 0.6)
			for k in 4:
				draw_circle(p, r * (1.4 + k * 0.55), Color(c.lightened(0.15), 0.07 * g))
			# the gem
			if _gems.has(id):
				var tex: Texture2D = _gems[id]
				var sz := tex.get_size()
				draw_texture(tex, (p - sz * 0.5).round(), Color(1, 1, 1, a))
				# a little light on the gem that breathes
				draw_circle(p + Vector2(-sz.x * 0.18, -sz.y * 0.22), maxf(1.0, sz.x * 0.12), Color(1, 1, 1, 0.35 * pulse * a))
			else:
				draw_circle(p, r, Color(c.darkened(0.25), a))
				draw_circle(p + Vector2(0, -1), r - 2, Color(c, a))
			# ignition: a ring bursting out and a quick white core
			if since < 0.6:
				var k2 := since / 0.6
				draw_arc(p, r + 4.0 + k2 * r * 3.0, 0, TAU, 32, Color(c.lightened(0.5), (1.0 - k2) * 0.9), 2.0)
				draw_circle(p, r * (1.0 - k2 * 0.6), Color(1, 1, 1, (1.0 - k2) * 0.7))
			# four sparkles turning around the lit gem
			for i in 4:
				var ang := t * 1.6 + i * TAU / 4.0 + p.x
				var q := p + Vector2(cos(ang), sin(ang)) * (r + 7.0 + 2.0 * sin(t * 4.0 + i))
				var tw := (0.5 + 0.5 * sin(t * 6.0 + i * 1.7 + p.y)) * a
				var arm := 2.0 + finale * 2.0
				draw_line(q - Vector2(arm, 0), q + Vector2(arm, 0), Color(1, 0.97, 0.85, tw), 1.0)
				draw_line(q - Vector2(0, arm), q + Vector2(0, arm), Color(1, 0.97, 0.85, tw), 1.0)


# ================================================================== setup

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	text = StoryText.load_file()
	if FileAccess.file_exists(LAYOUT_PATH):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
		if typeof(j) == TYPE_DICTIONARY:
			layout = j
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0, 0, 0, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	dialog = DialogueBox.new()
	dialog.main = main
	add_child(dialog)
	_skip_hint = Label.new()
	_skip_hint.text = "Esc: skip"
	_skip_hint.add_theme_font_size_override("font_size", 12)
	_skip_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_skip_hint.position = Vector2(566, 6)
	_skip_hint.visible = false
	add_child(_skip_hint)
	_show_name_entry()


func intro(key: String) -> Array:
	var v: Variant = text.section("intro").get(key, [])
	var arr: Array = v if typeof(v) == TYPE_ARRAY else [str(v)]
	return StoryText.fill_all(arr, {"name": player_name})


# ================================================================== name entry

func _show_name_entry() -> void:
	var town := TextureRect.new()
	town.texture = OPENING.BACKDROP
	town.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	town.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	town.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	town.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(town)
	var rim := ColorRect.new()
	rim.color = Color("9adbed")
	rim.position = Vector2(29, 77)
	rim.size = Vector2(96, 2)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(rim)
	_name_panel = Panel.new()
	var plate := OPENING.panel_style(OPENING.PLATE, OPENING.EDGE)
	plate.shadow_color = Color("030710c0")
	plate.shadow_size = 5
	plate.shadow_offset = Vector2(2, 4)
	_name_panel.add_theme_stylebox_override("panel", plate)
	_name_panel.position = Vector2(28, 85)
	_name_panel.size = Vector2(310, 236)
	_stage.add_child(_name_panel)
	_name_panel.add_child(OPENING.centered_label("NEW STORY / HOPEWELL TOWN", Rect2(12, 14, 286, 18), 12, OPENING.ICE))
	_name_panel.add_child(OPENING.centered_label("What's your name?", Rect2(12, 40, 286, 32), 24, OPENING.GOLD))
	_name_panel.add_child(GoldDialog.label("Tonight, a wish will wake the town.", Rect2(12, 77, 286, 20), 13, OPENING.TEXT))
	_name_edit = LineEdit.new()
	_name_edit.max_length = Story.MAX_NAME
	_name_edit.text = Story.DEFAULT_NAME
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The bitmap face does not cover every name; keep the regular Unicode font in the editor.
	_name_edit.add_theme_font_size_override("font_size", 20)
	_name_edit.add_theme_color_override("font_color", OPENING.TEXT)
	_name_edit.add_theme_color_override("font_selected_color", OPENING.INK)
	_name_edit.add_theme_color_override("selection_color", OPENING.ICE)
	_name_edit.add_theme_stylebox_override("normal", OPENING.panel_style(Color("0b172b"), Color("48748a")))
	_name_edit.add_theme_stylebox_override("focus", OPENING.panel_style(Color.TRANSPARENT, OPENING.ICE))
	_name_edit.position = Vector2(30, 108)
	_name_edit.size = Vector2(250, 36)
	_name_edit.select_all_on_focus = true
	_name_panel.add_child(_name_edit)
	var begin := GoldDialog.gold_button("BEGIN STORY", Rect2(72, 160, 166, 32))
	begin.add_theme_font_override("font", OPENING.BOLD)
	begin.add_theme_font_size_override("font_size", 12)
	begin.pressed.connect(func(): _on_name(_name_edit.text))
	_name_panel.add_child(begin)
	_name_panel.add_child(OPENING.centered_label("ENTER / A: BEGIN     ESC / B: BACK", Rect2(12, 201, 286, 20), 12, OPENING.ICE, false))
	_name_edit.text_submitted.connect(_on_name)
	_name_edit.grab_focus()
	_name_edit.select_all()


func _on_name(raw: String) -> void:
	if dialog.active:
		return
	player_name = Story.clean_name(raw)
	dialog.player_name = player_name
	_name_edit.release_focus()
	_name_edit.editable = false
	_name_panel.hide()
	var pick: int = await dialog.choose(["YES", "NO"], 1, "So your name is %s?" % player_name, "", Vector2(-1, -1), true)
	if pick != 0:
		_name_panel.show()
		_name_edit.editable = true
		_name_edit.text = player_name
		_name_edit.grab_focus()
		_name_edit.select_all()
		return
	_name_panel.queue_free()
	_name_edit = null
	_in_cutscene = true
	_skip_hint.visible = true
	if await _fade_to(1.0, 0.4):
		_finish()
		return
	_clear_stage()
	# the night scenes: the owner's cutscene_night music if it exists, otherwise quiet
	main.call("music", "cutscene_night" if bool(main.call("has_music", "cutscene_night")) else "", 1.0)
	await _run()
	_finish()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.is_action_pressed("ui_accept") and is_instance_valid(_name_edit) and _name_panel.visible and not dialog.active:
		get_viewport().set_input_as_handled()
		_on_name(_name_edit.text)
		return
	var controller_back := event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")
	if not controller_back and not event.is_action_pressed("field_menu"):
		return
	if _in_cutscene:
		get_viewport().set_input_as_handled()
		_skip()
	elif not dialog.active:
		get_viewport().set_input_as_handled()
		main.call("show_launch")
	# While the name YES/NO is active, DialogueBox handles Esc like X.


# ================================================================== the cutscene

func _run() -> void:
	# 1. title cards
	for line in intro("cards"):
		if await _card(line):
			return
	# 2. the town at night
	var town := TextureRect.new()
	town.texture = TOWN_TEX
	_stage.add_child(town)
	var tw := Twinkle.new()
	tw.setup(Rect2(0, 0, 640, 215), 46, 5)
	tw.window_glow = Rect2(190, 238, 22, 20)
	tw.size = Vector2(640, 360)
	_stage.add_child(tw)
	if await _fade_to(0.0, 1.0):
		return
	if await _say(intro("night")):
		return
	if await _fade_to(1.0, 0.6):
		return
	_clear_stage()
	# 3. the bedroom at night: the wish
	var room := _bedroom(true)
	var sky: WindowSky = room["sky"]
	var boy: Sprite2D = room["boy"]
	if await _fade_to(0.0, 0.8):
		return
	if await _wait(0.6):
		return
	if await _say(intro("wish")):
		return
	# 4. the shooting star
	main.call("sfx", "star")
	var win := _window()
	var from := Vector2(-10, 8)
	var stop := Vector2(win.size.x * 0.62, win.size.y * 0.42)
	var t := 0.0
	while t < 1.0:
		t = minf(1.0, t + get_process_delta_time() / 0.9)
		sky.star = from.lerp(stop, 1.0 - pow(1.0 - t, 2.0))
		await get_tree().process_frame
		if _over:
			return
	if await _say(intro("star")):
		return
	main.call("sfx", "charge")
	t = 0.0
	while t < 1.0:
		t = minf(1.0, t + get_process_delta_time() / 0.8)
		sky.star_glow = t
		await get_tree().process_frame
		if _over:
			return
	# it splits into six lights
	var lights := Lights.new()
	lights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(lights)
	var origin := win.position + stop
	var colors: Dictionary = layout.get("colors", {})
	var order: Array = layout.get("stone_order", LIGHT_ORDER)
	for i in order.size():
		lights.items.append([origin, Color(str(colors.get(order[i], "ffffff"))), 4.0])
	sky.star = Vector2(-100, -100)
	sky.star_glow = 0.0
	main.call("sfx", "transform")
	t = 0.0
	while t < 1.0:
		t = minf(1.0, t + get_process_delta_time() / 0.7)
		for i in lights.items.size():
			var ang := TAU * i / lights.items.size() - PI / 2
			lights.items[i][0] = origin + Vector2(cos(ang), sin(ang)) * 34.0 * t
		await get_tree().process_frame
		if _over:
			return
	if await _say(intro("split")):
		return
	# they fly into the boy's hand; use a dark transition when reduced motion is on
	var hand := boy.position + Vector2(30, 20)
	var starts: Array = lights.items.map(func(it): return it[0])
	t = 0.0
	while t < 1.0:
		t = minf(1.0, t + get_process_delta_time() / 1.1)
		var e := t * t
		for i in lights.items.size():
			var ang := TAU * i / lights.items.size() + t * 5.0
			var swirl := Vector2(cos(ang), sin(ang)) * 40.0 * (1.0 - t)
			lights.items[i][0] = (starts[i] as Vector2).lerp(hand, e) + swirl
			lights.items[i][2] = 4.0 + 6.0 * e
		await get_tree().process_frame
		if _over:
			return
	main.call("sfx", "flash")
	_flash.color = Color(0, 0, 0, 0) if _reduced_motion() else Color(1, 1, 1, 0)
	if await _fade_to(1.0, 0.25):
		return
	lights.queue_free()
	if await _wait(0.9):
		return
	_flash.color = Color(0, 0, 0, 1)
	_clear_stage()
	if await _wait(0.6):
		return
	# 6. the next morning
	var card := str(text.section("intro").get("morning_card", "The next morning..."))
	if await _card(card):
		return
	main.call("music", "cutscene_morning" if bool(main.call("has_music", "cutscene_morning")) else "town", 0.8)
	room = _bedroom(false)
	boy = room["boy"]
	if await _fade_to(0.0, 0.8):
		return
	if await _say(intro("morning")):
		return
	# 7. the gauntlet close-up
	if await _fade_to(1.0, 0.3):
		return
	_clear_stage()
	var gl := TextureRect.new()
	gl.texture = GAUNTLET_TEX
	_stage.add_child(gl)
	var stones := GauntletStones.new()
	stones.sockets = layout.get("sockets", {})
	stones.colors = colors
	stones.size = Vector2(640, 360)
	gl.add_child(stones)
	# the hand rises into view as the picture fades in (whole pixels, so it stays crisp)
	if not _reduced_motion():
		gl.position = Vector2(0, 36)
		var rise := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		rise.tween_method(func(v: float): gl.position = Vector2(0, roundf(v)), 36.0, 0.0, 0.7)
	if await _fade_to(0.0, 0.35):
		return
	if await _wait(0.4):
		return
	main.call("sfx", "hit_super")
	_shake(gl)
	var g_lines := intro("gauntlet")
	if await _say(g_lines.slice(0, 1)):
		return
	for i in LIGHT_ORDER.size():
		var id: String = LIGHT_ORDER[i]
		main.call("sfx", "stone_socket" if i < LIGHT_ORDER.size() - 1 else "heal")
		var tt := create_tween()
		tt.tween_method(func(v: float): stones.lit[id] = v, 0.0, 1.0, 0.18)
		if await _wait(0.42):
			return
	main.call("sfx", "transform")
	if not _reduced_motion():
		# all six blaze together: a white flash and a shake
		var flash := ColorRect.new()
		flash.color = Color(1, 0.97, 0.88, 0.0)
		flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(flash)
		_shake(gl)
		var ft := create_tween()
		ft.tween_property(flash, "color:a", 0.75, 0.08)
		ft.parallel().tween_property(stones, "finale", 1.0, 0.08)
		ft.tween_property(flash, "color:a", 0.0, 0.6)
		ft.parallel().tween_property(stones, "finale", 0.35, 1.2)
	if await _wait(0.8):
		return
	if await _say(g_lines.slice(1)):
		return
	# 8. Mom calls
	if await _fade_to(1.0, 0.3):
		return
	_clear_stage()
	room = _bedroom(false)
	if await _fade_to(0.0, 0.4):
		return
	if await _say(intro("mom_call")):
		return
	if await _say(intro("end")):
		return
	if await _fade_to(1.0, 0.6):
		return
	await _chapter_card("CHAPTER 1", "The Six Stones")


## Builds a bedroom: the sky behind the window, the room picture, and the boy.
func _bedroom(night: bool) -> Dictionary:
	var win := _window()
	var sky := WindowSky.new()
	sky.night = night
	sky.position = win.position
	sky.size = win.size
	_stage.add_child(sky)
	var room := TextureRect.new()
	room.texture = NIGHT_TEX if night else MORNING_TEX
	_stage.add_child(room)
	var boy := Sprite2D.new()
	boy.texture = PLAYER_PLAIN if night else PLAYER
	boy.hframes = 3
	boy.vframes = 4
	boy.frame = 3 if night else 0      # night: looking out of the window. Morning: facing you.
	boy.scale = Vector2(3, 3)
	var feet: Array = layout.get("boy_feet", [320, 262])
	boy.position = Vector2(float(feet[0]), float(feet[1]) - 72.0)
	_stage.add_child(boy)
	return {"sky": sky, "room": room, "boy": boy}


func _window() -> Rect2:
	var w: Array = layout.get("window", [256, 52, 128, 108])
	return Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))


func _clear_stage() -> void:
	for ch in _stage.get_children():
		ch.queue_free()


# ================================================================== timing (every wait returns true if skipped)

func _wait(seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not _over:
		await get_tree().process_frame
	return _over


func _fade_to(alpha: float, seconds: float) -> bool:
	var start := _flash.color.a
	var t := 0.0
	while t < 1.0 and not _over:
		t = minf(1.0, t + get_process_delta_time() / maxf(0.01, seconds))
		_flash.color.a = lerpf(start, alpha, t)
		await get_tree().process_frame
	return _over


func _say(lines: Array) -> bool:
	if _over:
		return true
	await dialog.say(lines)
	return _over


## A line of white text on black, fading in and out.
func _card(line: String) -> bool:
	_flash.color = Color(0, 0, 0, 1)
	var l := Label.new()
	l.text = line
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(640, 360)
	l.modulate.a = 0.0
	add_child(l)
	move_child(l, _flash.get_index() + 1)
	var t := 0.0
	while t < 1.0 and not _over:
		t = minf(1.0, t + get_process_delta_time() / 0.6)
		l.modulate.a = t
		await get_tree().process_frame
	var skipped := await _wait(1.6)
	t = 1.0
	while t > 0.0 and not skipped and not _over:
		t = maxf(0.0, t - get_process_delta_time() / 0.5)
		l.modulate.a = t
		await get_tree().process_frame
	l.queue_free()
	return _over


## The chapter's painted title card (owner's Gemini art) with its name, faded in over black and out again.
func _chapter_card(number: String, title: String) -> bool:
	const CARD := "res://assets/ui/chapter_card_1.png"
	if not ResourceLoader.exists(CARD):
		return _over
	var card := Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.texture = load(CARD)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(pic)
	var band := ColorRect.new()   # a dark strip so the words read over the sky
	band.color = Color(0.03, 0.04, 0.1, 0.62)
	band.position = Vector2(0, 26)
	band.size = Vector2(640, 74)
	card.add_child(band)
	for i in 2:
		var l := Label.new()
		l.text = number if i == 0 else title
		l.add_theme_font_size_override("font_size", 14 if i == 0 else 30)
		l.add_theme_color_override("font_color", Color("f2c94c") if i == 0 else Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, 32 if i == 0 else 52)
		l.size = Vector2(640, 40)
		card.add_child(l)
	card.modulate.a = 0.0
	add_child(card)
	move_child(card, _flash.get_index() + 1)
	main.call("sfx", "stone_socket")
	var t := 0.0
	while t < 1.0 and not _over:
		t = minf(1.0, t + get_process_delta_time() / 0.8)
		card.modulate.a = t
		await get_tree().process_frame
	var skipped := await _wait(2.4)
	t = 1.0
	while t > 0.0 and not skipped and not _over:
		t = maxf(0.0, t - get_process_delta_time() / 0.7)
		card.modulate.a = t
		await get_tree().process_frame
	card.queue_free()
	return _over


func _reduced_motion() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _shake(c: Control) -> void:
	if _reduced_motion():
		return
	var tw := create_tween()
	for i in 6:
		tw.tween_property(c, "position", Vector2(6 if i % 2 == 0 else -6, 0), 0.04)
	tw.tween_property(c, "position", Vector2.ZERO, 0.04)


func _skip() -> void:
	if _over:
		return
	_over = true
	_flash.color = Color(0, 0, 0, 1)
	dialog.abort()


func _finish() -> void:
	_over = true
	_in_cutscene = false
	main.call("begin_story", player_name)
