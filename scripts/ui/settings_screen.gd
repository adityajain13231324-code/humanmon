class_name SettingsScreen
extends Control
## The OPTIONS screen (from the title screen and from the Story Mode menu). Drawn at the full 640x360.
## Keys: Up/Down pick a row, Left/Right change it, Z/Enter toggles, Esc/X closes.
## Mouse: point at a row; click the left or right half of its value to change it (or click to toggle).
## Every change is saved and applied straight away (main.apply_settings()).

signal closed

const OPENING := preload("res://scripts/ui/opening_palette.gd")
const PANEL := Rect2(70, 14, 500, 332)
const ROW_H := 30.0
const ROWS_TOP := 98.0
const INFO := Rect2(87, 313, 466, 24)
const FONT_SIZE := 14
const HELP_SIZE := 12
const TABS := ["SOUND", "GAME", "DISPLAY", "BATTLE", "CONTROLS"]
const TAB_ROWS := [[0, 1, 2, 3, 19, 4], [5, 8, 22, 20, 21], [6, 7, 9, 12, 13, 16], [10, 11], [14, 15, 17, 18]]
const INK := Color("f5ebd5")
const GOLD := Color("d5a744")

## key, label, kind ("bool", "vol", "choice", "back"), choices, what it means
const ROWS := [
	["music", "Music", "bool", [], "Background music on or off."],
	["music_vol", "Music volume", "vol", [], "How loud the music is."],
	["sound", "Sound", "bool", [], "Sound effects and background sounds on or off."],
	["sfx_vol", "Sound volume", "vol", [], "How loud menu, battle and footstep sounds are."],
	["ambience_vol", "World sounds", "vol", [], "Birds, rain, crickets and the sea in Story Mode."],
	["text_speed", "Text speed", "choice", [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["instant", "Instant"]], "How fast letters appear in conversations. Hold {talk} to speed through."],
	["clock", "Clock", "choice", [["game", "Game time"], ["pc", "PC clock"], ["day", "Always day"]], "Game time: 24 min/day. PC clock: your local time."],
	["weather", "Weather", "bool", [], "Rain, clouds and storms in Story Mode."],
	["hud", "Clock on screen", "bool", [], "The small clock, weather and partner HP while walking."],
	["title_theme", "Title look", "choice", [["classic", "Classic"], ["coastal", "Coastal Comet"]], "Choose the look of the starting menu only."],
	["battle_theme", "Battle look", "choice", [["classic", "Gold"], ["neon", "Neon Ring"]], "Gold: gauntlet menu. Neon Ring: circular commands."],
	["battle_speed", "Combat speed", "choice", [["1x", "1x"], ["2x", "2x"], ["3x", "3x"], ["4x", "4x"]], "1x is slowest. Faster speeds do not change damage."],
	["reduced_motion", "Reduced motion", "bool", [], "Fewer flashes, shakes and moving effects."],
	["fullscreen", "Fullscreen", "bool", [], "Fill the whole screen (F11 also works)."],
	["run_style", "Running", "choice", [["toggle", "Toggle"], ["hold", "Hold"]], "Toggle: tap {run} to switch. Hold: run while {run} is held."],
	["partner", "Partner follows", "bool", [], "Your lead hero walks behind you outdoors. Face them and press {talk} to talk."],
	["graphics", "Graphics", "choice", [["quality", "Quality"], ["balanced", "Balanced"], ["performance", "Performance"]], "Balanced: fewer effects. Performance: fastest, pixel-size text."],
	["keys", "Change keys", "open", [], "See every action's key and controller button, and pick your own."],
	["keys_reset", "Reset keys", "reset", [], "Put every key and button back to how the game came."],
	["sfx_style", "Sound style", "choice", [["cute", "Cute"], ["classic", "Classic"]], "Cute: soft new menu, item and level-up sounds. Classic: the retro set."],
	["save_export", "Back up save", "export", [], "Save a copy of your game as a file, to keep safe or move to another browser or PC."],
	["save_import", "Restore save", "import", [], "Load a backup file. Your current game is kept as the previous save first."],
	["minimap", "Minimap", "bool", [], "A small map of the area in the corner while walking. N also turns it on or off."],
	["", "Back", "back", [], "Close the options."],
]

var main: Node
var index := 0
var tab := 0
var _tabs_focused := false
var _font: Font = OPENING.REGULAR
var _t := 0.0
var _opened_frame := 0
var _closing := false
var _stick := Vector2i.ZERO
var _keys: KeysScreen = null   # Change keys, open over this screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_opened_frame = Engine.get_process_frames()
	main.call("sfx", "menu_open")
	GauntletUI.menu_enter(self, main)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _settings() -> Dictionary:
	return main.get("settings")


func _tab_rect(i: int) -> Rect2:
	return Rect2(87 + i * 94, 59, 90, 28)


func _row_rect(i: int) -> Rect2:
	if i == ROWS.size() - 1:
		return Rect2(87, 282, 466, 25)
	var row: int = TAB_ROWS[tab].find(i)
	if row < 0:
		return Rect2()
	return Rect2(87, ROWS_TOP + row * ROW_H, 466, ROW_H - 3)


func _value_rect(i: int) -> Rect2:
	var r := _row_rect(i)
	return Rect2(r.position.x + 231, r.position.y, r.size.x - 231, r.size.y)


# ================================================================== input

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _closing or Engine.get_process_frames() == _opened_frame or is_instance_valid(_keys):
		return
	if event is InputEventMouseMotion:
		var i := _row_at(event.position)
		if i >= 0 and (i != index or _tabs_focused):
			index = i
			_tabs_focused = false
			main.call("sfx", "menu_move")
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			main.call("sfx", "menu_back")
			close()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			for t in TABS.size():
				if _tab_rect(t).has_point(local):
					_select_tab(t, false)
					return
			var i := _row_at(event.position)
			if i < 0:
				return
			index = i
			_tabs_focused = false
			_change(-1 if local.x < _value_rect(i).get_center().x else 1, true)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_change(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, false)
		return
	if event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		_joy_motion(event)
		return
	if event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		match event.button_index:
			JOY_BUTTON_DPAD_UP: _move(-1)
			JOY_BUTTON_DPAD_DOWN: _move(1)
			JOY_BUTTON_DPAD_LEFT: _change(-1, false)
			JOY_BUTTON_DPAD_RIGHT: _change(1, false)
			JOY_BUTTON_A: _change(1, true)
			JOY_BUTTON_B: close()
			JOY_BUTTON_LEFT_SHOULDER: _select_tab(tab - 1, false)
			JOY_BUTTON_RIGHT_SHOULDER: _select_tab(tab + 1, false)
		return
	if not event is InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_F11 or event.physical_keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if not event.is_echo() and (event.physical_keycode == KEY_Q or event.keycode == KEY_Q):
		_select_tab(tab - 1, false)
	elif not event.is_echo() and (event.physical_keycode == KEY_E or event.keycode == KEY_E):
		_select_tab(tab + 1, false)
	elif event.is_action_pressed("ui_up", true):
		_move(-1)
	elif event.is_action_pressed("ui_down", true):
		_move(1)
	elif event.is_action_pressed("ui_left", true):
		_change(-1, false)
	elif event.is_action_pressed("ui_right", true):
		_change(1, false)
	elif event.is_action_pressed("ui_accept"):
		_change(1, true)
	elif event.is_action_pressed("ui_cancel"):
		close()


func _select_tab(next: int, keep_tab_focus: bool) -> void:
	tab = posmod(next, TABS.size())
	index = TAB_ROWS[tab][0]
	_tabs_focused = keep_tab_focus
	main.call("sfx", "menu_move")


func _move(direction: int) -> void:
	var choices: Array = [-1] + TAB_ROWS[tab] + [ROWS.size() - 1]
	var next: int = choices[posmod(choices.find(-1 if _tabs_focused else index) + direction, choices.size())]
	_tabs_focused = next == -1
	if not _tabs_focused:
		index = next
	main.call("sfx", "menu_move")


func _joy_motion(event: InputEventJoypadMotion) -> void:
	if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	var horizontal := event.axis == JOY_AXIS_LEFT_X
	var previous := _stick.x if horizontal else _stick.y
	if absf(event.axis_value) < 0.35:
		if horizontal:
			_stick.x = 0
		else:
			_stick.y = 0
		return
	if absf(event.axis_value) < 0.65:
		return
	var direction := 1 if event.axis_value > 0 else -1
	if direction != previous:
		if horizontal:
			_stick.x = direction
			_change(direction, false)
		else:
			_stick.y = direction
			_move(direction)


func _row_at(p: Vector2) -> int:
	var local := get_global_transform_with_canvas().affine_inverse() * p
	for i: int in TAB_ROWS[tab] + [ROWS.size() - 1]:
		if _row_rect(i).has_point(local):
			return i
	return -1


## Changes the picked row by one step (dir -1 or +1). `press` = Z or a click (toggles and wraps).
func _change(dir: int, press: bool) -> void:
	if _tabs_focused:
		if press:
			_tabs_focused = false
		else:
			_select_tab(tab + dir, true)
		return
	var row: Array = ROWS[index]
	var key: String = row[0]
	var s := _settings()
	match str(row[2]):
		"back":
			if press:
				main.call("sfx", "menu_back")
				close()
			return
		"open":
			if press or dir > 0:
				open_keys()
			return
		"export":
			if press:
				main.call("sfx", "menu_select")
				main.call("toast", str(main.call("export_save")))
			return
		"import":
			if press:
				main.call("sfx", "menu_select")
				close()
				main.call("import_save")
			return
		"reset":
			if not press:
				return
			KeyBindings.reset(s)
			main.call("sfx", "toggle_off")
		"bool":
			s[key] = not (bool(main.call("is_fullscreen")) if key == "fullscreen" else bool(s.get(key, false)))
			main.call("sfx", "toggle_on" if bool(s[key]) else "toggle_off")
		"vol":
			var v := step_volume(key, int(s.get(key, 80)), dir)
			if v == int(s.get(key, 80)):
				return
			s[key] = v
			main.call("sfx", "slider_tick")
		"choice":
			var opts: Array = row[3]
			var cur := 0
			for i in opts.size():
				if str(opts[i][0]) == str(s.get(key, "")):
					cur = i
			var nxt := cur + dir
			if press:
				nxt = (cur + dir + opts.size()) % opts.size()
			nxt = clampi(nxt, 0, opts.size() - 1)
			if nxt == cur:
				return
			s[key] = str(opts[nxt][0])
			main.call("sfx", "menu_move")
	_applied(key)


## Every volume slider moves in 30 steps: the owner asked for finer music control (2026-12-18), and since Dec 20 the
## Sound and World sounds sliders share the music's even decibel scale and its 30 steps too (each step 1.4 dB).
## Values stay saved as 0-100, so old saves load unchanged; an old value snaps to the nearest step on the next press.
const VOL_STEPS := 30


static func vol_steps(_key: String) -> int:
	return VOL_STEPS


## The volume one step up (dir 1) or down (dir -1) from `vol`, on the key's own scale.
static func step_volume(key: String, vol: int, dir: int) -> int:
	var n := vol_steps(key)
	var k := clampi(roundi(float(vol) * n / 100.0) + dir, 0, n)
	return roundi(float(k) * 100.0 / n)


func _applied(key: String) -> void:
	if key == "graphics":
		# Balanced and Performance both use fewer moving effects (the setting the game has always read)
		_settings()["low_effects"] = str(_settings()["graphics"]) != "quality"
	main.call("apply_settings")
	if key == "fullscreen":
		main.call("apply_window_mode")
	if key == "title_theme":
		var title := main.get("current") as TitleMenu
		if title != null:
			title.set_look(str(_settings()["title_theme"]))
	main.call("save_now")


## OPTIONS > CONTROLS > Change keys (scripts/ui/keys_screen.gd), over this screen until it closes.
func open_keys() -> KeysScreen:
	main.call("sfx", "menu_open")
	_keys = KeysScreen.new()
	_keys.main = main
	add_child(_keys)
	_keys.closed.connect(func(): _opened_frame = Engine.get_process_frames())
	return _keys


func close() -> void:
	if _closing:
		return
	_closing = true
	main.call("sfx", "menu_close")
	GauntletUI.menu_exit(self, main)
	closed.emit()


# ================================================================== drawing

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("111521"))
	OPENING.draw_plate(self, PANEL)
	var head := Rect2(PANEL.position + Vector2(6, 6), Vector2(PANEL.size.x - 12, 30))
	draw_rect(head, Color("20364f"))
	draw_rect(Rect2(head.position + Vector2(0, head.size.y - 3), Vector2(head.size.x, 3)), Color("181c2a"))
	OPENING.pixel_label(self, head.position + Vector2(12, 23), "OPTIONS", 24, OPENING.GOLD)
	draw_string(_font, head.position + Vector2(0, 18), "Q/E: tabs    Esc: back", HORIZONTAL_ALIGNMENT_RIGHT, head.size.x - 12, HELP_SIZE, Color("f1dbaa"))
	var s := _settings()
	var t := 0.0 if bool(s.get("reduced_motion", false)) else _t
	for i in TABS.size():
		var r := _tab_rect(i)
		GauntletUI.card(self, r, i == tab and _tabs_focused, 1.0, t)
		if i == tab:
			draw_rect(Rect2(r.position + Vector2(8, 23), Vector2(74, 2)), GauntletUI.GOLD)
		draw_string(_font, r.position + Vector2(0, 17), TABS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, HELP_SIZE, GauntletUI.choice_text(i == tab))
	for i: int in TAB_ROWS[tab] + [ROWS.size() - 1]:
		var row: Array = ROWS[i]
		var r := _row_rect(i)
		var sel := i == index and not _tabs_focused
		GauntletUI.card(self, r, sel, 1.0, t)
		draw_string(_font, Vector2(r.position.x + 23, _baseline(r)), str(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, GauntletUI.choice_text(sel))
		var v := _value_rect(i)
		match str(row[2]):
			"bool":
				_pill(v, bool(main.call("is_fullscreen")) if row[0] == "fullscreen" else bool(s.get(row[0], false)))
			"vol":
				_volume(v, int(s.get(row[0], 80)), sel, vol_steps(str(row[0])))
			"choice":
				var name := ""
				for o in row[3]:
					if str(o[0]) == str(s.get(row[0], "")):
						name = str(o[1])
				var baseline := _baseline(v)
				var arrow := Color("f8cf67") if sel else Color("c3b69d")
				draw_string(_font, Vector2(v.position.x + 5, baseline), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, arrow)
				draw_string(_font, Vector2(v.position.x, baseline), ">", HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 6, FONT_SIZE, arrow)
				draw_string(_font, Vector2(v.position.x, baseline), name, HORIZONTAL_ALIGNMENT_CENTER, v.size.x, FONT_SIZE, INK)
			"open":
				var shown := "%s: talk   >" % KeyBindings.hint("ui_accept", s)
				draw_string(_font, Vector2(v.position.x, _baseline(v)), shown, HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 6, FONT_SIZE, INK)
			"export", "import":
				var shown := "%s: %s   >" % [KeyBindings.hint("ui_accept", s), "save a file" if str(row[2]) == "export" else "pick a file"]
				draw_string(_font, Vector2(v.position.x, _baseline(v)), shown, HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 6, FONT_SIZE, INK if sel else Color("d4c5ac"))
			"reset":
				draw_string(_font, Vector2(v.position.x, _baseline(v)), "All default" if KeyBindings.is_default(s) else "Your own keys", HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 6, FONT_SIZE, INK if sel else Color("d4c5ac"))
	draw_rect(INFO, Color("20364f"))
	var help := "Left/Right: choose a tab. Down: open its settings." if _tabs_focused else str(ROWS[index][4])
	help = help.replace("{talk}", KeyBindings.hint("ui_accept", s)).replace("{run}", KeyBindings.hint("field_run", s))
	draw_string(_font, Vector2(INFO.position.x + 9, INFO.position.y + 16), help, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 18, HELP_SIZE, Color("f1dbaa"))


func _baseline(rect: Rect2) -> float:
	return floorf(rect.get_center().y + (_font.get_ascent(FONT_SIZE) - _font.get_descent(FONT_SIZE)) * 0.5)


func _pill(v: Rect2, on: bool) -> void:
	var r := Rect2(v.end.x - 83, v.position.y + 4, 76, v.size.y - 8)
	draw_rect(r, Color("48a860") if on else Color("4f5264"))
	draw_rect(r, Color("181c2a"), false, 1.0)
	var knob := Rect2(r.position + Vector2(r.size.x - 18 if on else 3, 3), Vector2(15, r.size.y - 6))
	draw_rect(knob, Color("fff0c8"))
	draw_string(_font, Vector2(r.position.x + (7 if on else 25), _baseline(r)), "ON" if on else "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE if on else Color("fff0c8"))


## A row of `steps` rising bars (10 wide ones, or 30 thin ones for music) in the same 140 px.
func _volume(v: Rect2, vol: int, sel: bool, steps := 10) -> void:
	var x0 := v.position.x + 11
	var pitch := 140.0 / steps
	var lit := roundi(float(vol) * steps / 100.0)
	for k in steps:
		var filled := k < lit
		var h := 5.0 + floorf(float(k) * 7.65 / (steps - 1))
		var r := Rect2(x0 + floorf(k * pitch), v.end.y - 7 - h, maxf(floorf(pitch) - (4.0 if steps <= 10 else 1.0), 2.0), h)
		draw_rect(r, Color("4a90d8").lerp(Color("48c0a0"), float(k) / (steps - 1)) if filled else Color("545a70"))
		if steps <= 10:
			draw_rect(r, Color("181c2a"), false, 1.0)
	draw_string(_font, Vector2(v.position.x, _baseline(v)), "%d" % vol, HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 6, FONT_SIZE, INK if sel else Color("d4c5ac"))
