class_name SettingsScreen
extends Control
## Full-screen overlay shared by the title and Story Mode pause menus.
## Row IDs remain stable; navigation follows the visible category order.

signal closed

const OPENING := preload("res://scripts/ui/opening_palette.gd")
const PANEL := Rect2(69, 15, 502, 330)
const TAB_TOP := 68.0
const TAB_HEIGHT := 26.0
const ROWS_TOP := 120.0
const ROW_HEIGHT := 25.0
const ROW_GAP := 28.0
const BACK := Rect2(473, 315, 82, 22)
const INFO := Rect2(85, 268, 470, 39)
const MUTED := Color("acbfd4")
const EDGE := Color("345273")
const ROW_BG := Color("17253d")
const VALUE_BG := Color("0e1a2e")
const ON := Color("32634f")
const OFF := Color("34415a")
const GROUPS := [
	["Audio", "MUSIC AND GAME SOUND", [0, 1, 2, 3, 4]],
	["Display & Accessibility", "WINDOW, MOTION AND VISUAL STYLE", [12, 11, 5, 9, 10]],
	["Gameplay", "STORY WORLD AND HUD", [6, 7, 8]],
]
const ORDER := [0, 1, 2, 3, 4, 12, 11, 5, 9, 10, 6, 7, 8, 13]
const BACK_ROW := 13

## Stable keys and values match the save schema. Key, label, kind, choices, two-line help.
const ROWS := [
	["music", "Music", "bool", [], "Play or mute the soundtrack.\nDoes not change battle, menu or world sounds."],
	["music_vol", "Music volume", "vol", [], "Set soundtrack loudness from 0 to 100%.\nMusic must be on for this to be audible."],
	["sound", "Sound effects", "bool", [], "Play or mute battle effects, menus, footsteps and ambience.\nThe soundtrack has its own toggle."],
	["sfx_vol", "Effects volume", "vol", [], "Set the loudness of battles, menus and footsteps.\nWorld ambience is adjusted separately."],
	["ambience_vol", "Ambience volume", "vol", [], "Set the loudness of birds, rain, crickets and the sea.\nApplies in Story Mode when sound effects are on."],
	["text_speed", "Dialogue speed", "choice", [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["instant", "Instant"]], "Choose how quickly conversation text appears.\nInstant displays each whole line at once."],
	["clock", "World clock", "choice", [["game", "Game time"], ["pc", "PC clock"], ["day", "Always day"]], "Game time: one day lasts 24 minutes. PC clock: use your local time.\nAlways day keeps the world in daylight."],
	["weather", "Weather", "bool", [], "Show or hide changing weather in the Story Mode world."],
	["hud", "Overworld HUD", "bool", [], "Show the clock, weather and partner HP while exploring."],
	["title_theme", "Title look", "choice", [["classic", "Classic"], ["coastal", "Coastal Comet"]], "Pick the look of the starting menu.\nPreviews immediately when Settings is open from the title."],
	["battle_theme", "Battle interface", "choice", [["classic", "Gold"], ["neon", "Neon Ring"]], "Gold uses the gauntlet menu. Neon Ring uses a circular menu.\nThe rules and controls stay the same."],
	["reduced_motion", "Reduced motion", "bool", [], "Reduce flashes, screen shakes and moving effects."],
	["fullscreen", "Fullscreen", "bool", [], "Fill the display or play in a window.\nYou can also press F11 at any time."],
	["", "Back", "back", [], "Close Settings and return to the previous screen."],
]

var main: Node
var index := 0
var _group := 0
var _font: Font
var _opened_frame := 0
var _closing := false
var _stick := Vector2i.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = ThemeDB.fallback_font
	_opened_frame = Engine.get_process_frames()
	main.call("sfx", "menu_open")


func _settings() -> Dictionary:
	return main.get("settings")


func _tab_rect(i: int) -> Rect2:
	return Rect2(85.0 + i * 158.0, TAB_TOP, 154.0, TAB_HEIGHT)


func _row_rect(i: int) -> Rect2:
	if i == BACK_ROW:
		return BACK
	var slot: int = GROUPS[_group][2].find(i)
	return Rect2() if slot < 0 else Rect2(85, ROWS_TOP + slot * ROW_GAP, 470, ROW_HEIGHT)


func _value_rect(i: int) -> Rect2:
	var r := _row_rect(i)
	return Rect2(r.position.x + 252, r.position.y + 3, r.size.x - 264, r.size.y - 6)


func _track_rect(v: Rect2) -> Rect2:
	return Rect2(v.position + Vector2(29, 1), Vector2(v.size.x - 102, v.size.y - 2))


# ================================================================== input

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _closing or Engine.get_process_frames() == _opened_frame:
		return
	if event is InputEventMouse:
		_mouse(event)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_F11 or event.physical_keycode == KEY_F11:
			# The main screen already owns F11; reflect its live change without consuming it.
			queue_redraw()
			return
		get_viewport().set_input_as_handled()
		_keyboard(event)
	elif event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		_joy_button(event.button_index)
	elif event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		_joy_motion(event)


func _keyboard(event: InputEventKey) -> void:
	if event.is_action_pressed("ui_up", true):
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
	elif not event.echo:
		var key := event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if key in [KEY_Q, KEY_E]:
			_switch_group(posmod(_group + (1 if key == KEY_E else -1), GROUPS.size()))


func _joy_button(button: JoyButton) -> void:
	match button:
		JOY_BUTTON_DPAD_UP: _move(-1)
		JOY_BUTTON_DPAD_DOWN: _move(1)
		JOY_BUTTON_DPAD_LEFT: _change(-1, false)
		JOY_BUTTON_DPAD_RIGHT: _change(1, false)
		JOY_BUTTON_A: _change(1, true)
		JOY_BUTTON_B: close()
		JOY_BUTTON_LEFT_SHOULDER: _switch_group(posmod(_group - 1, GROUPS.size()))
		JOY_BUTTON_RIGHT_SHOULDER: _switch_group(posmod(_group + 1, GROUPS.size()))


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


func _mouse(event: InputEventMouse) -> void:
	var p := get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventMouseMotion:
		var hovered := _row_at(p)
		if hovered >= 0:
			_select(hovered, false)
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	get_viewport().set_input_as_handled()
	if event.button_index == MOUSE_BUTTON_RIGHT:
		close()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if PANEL.has_point(p):
			_move(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	for i in GROUPS.size():
		if _tab_rect(i).has_point(p):
			_switch_group(i)
			return
	var target := _row_at(p)
	if target < 0:
		return
	_select(target, false)
	if target == BACK_ROW:
		close()
		return
	var box := _value_rect(target)
	if not box.has_point(p):
		return
	var kind: String = ROWS[target][2]
	if kind == "bool":
		_change(-1 if p.x < box.get_center().x else 1, false)
		return
	if p.x < box.position.x + 24:
		_change(-1, false)
	elif p.x >= box.end.x - 24:
		_change(1, false)
	elif kind == "vol":
		var rail := _track_rect(box)
		var portion := clampf((p.x - rail.position.x) / rail.size.x, 0.0, 1.0)
		_set_volume(ROWS[index][0], roundi(portion * 10.0) * 10)
	else:
		_change(1, true)


func _row_at(p: Vector2) -> int:
	if BACK.has_point(p):
		return BACK_ROW
	for i: int in GROUPS[_group][2]:
		if _row_rect(i).has_point(p):
			return i
	return -1


func _move(direction: int) -> void:
	_select(ORDER[posmod(ORDER.find(index) + direction, ORDER.size())], true)


func _switch_group(group: int) -> void:
	if group != _group or index == BACK_ROW:
		_group = group
		_select(GROUPS[group][2][0], true)


func _select(row: int, cue: bool) -> void:
	if row == index:
		return
	index = row
	if index != BACK_ROW:
		for i in GROUPS.size():
			if GROUPS[i][2].has(index):
				_group = i
				break
	if cue:
		main.call("sfx", "menu_move")
	queue_redraw()


func _choice_index(options: Array, key: Variant) -> int:
	for i in options.size():
		if options[i][0] == key:
			return i
	return 0


func _set_volume(key: String, value: int) -> void:
	var s := _settings()
	var next := clampi(value, 0, 100)
	if int(s.get(key, 80)) == next:
		return
	s[key] = next
	main.call("sfx", "slider_tick")
	_applied(key)


## Arrows pick the direction; Confirm toggles or wraps a choice.
func _change(dir: int, confirm: bool) -> void:
	var row: Array = ROWS[index]
	var key: String = row[0]
	var s := _settings()
	match str(row[2]):
		"back":
			if confirm:
				close()
			return
		"bool":
			var old := bool(s.get(key, false))
			var next := (not old) if confirm else dir > 0
			if old == next:
				return
			s[key] = next
			main.call("sfx", "toggle_on" if next else "toggle_off")
		"vol":
			_set_volume(key, int(s.get(key, 80)) + dir * 10)
			return
		"choice":
			var options: Array = row[3]
			var current := _choice_index(options, s.get(key))
			var next := posmod(current + dir, options.size()) if confirm else clampi(current + dir, 0, options.size() - 1)
			if next == current:
				return
			s[key] = options[next][0]
			main.call("sfx", "menu_move")
	_applied(key)


func _applied(key: String) -> void:
	main.call("apply_settings")
	if key == "music":
		var now: String = main.get("music_now")
		if bool(_settings()["music"]):
			main.call("music", now)
		else:
			main.call("music", "")
			# Keep the requested track so enabling music resumes this scene.
			main.set("music_now", now)
	elif key == "title_theme":
		var title := main.get("current") as TitleMenu
		if title != null:
			title.set_look(str(_settings()["title_theme"]))
	elif key == "sound" and not bool(_settings()["sound"]):
		main.call("ambience_stop")
	main.call("save_now")
	queue_redraw()


func close() -> void:
	if _closing:
		return
	_closing = true
	main.call("sfx", "menu_close")
	closed.emit()
	queue_free()


# ================================================================== drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color("030915b5"))
	OPENING.draw_plate(self, PANEL)
	OPENING.pixel_label(self, Vector2(85, 42), "SETTINGS", 20, OPENING.GOLD)
	_line("Changes apply immediately", Rect2(320, 24, 235, 22), 11, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	OPENING.stone_line(self, Vector2(85, 52), 14)
	for i in GROUPS.size():
		var tab := _tab_rect(i)
		var active := i == _group
		draw_rect(tab, OPENING.SELECTION if active else ROW_BG)
		draw_rect(tab, OPENING.GOLD if active else EDGE, false)
		if active:
			draw_rect(Rect2(tab.position + Vector2(2, 2), Vector2(5, tab.size.y - 4)), OPENING.ICE)
		_line(GROUPS[i][0], tab.grow(-6), 12, OPENING.TEXT if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_line(GROUPS[_group][1], Rect2(85, 98, 303, 18), 10, OPENING.ICE)
	_line("%d / %d" % [_group + 1, GROUPS.size()], Rect2(496, 98, 59, 18), 10, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)

	for i: int in GROUPS[_group][2]:
		_draw_row(i)
	_draw_info()
	_line("Up/Down: select   Left/Right: change   Q/E or LB/RB: tabs", Rect2(85, 315, 381, 22), 10, MUTED)
	draw_rect(BACK, OPENING.SELECTION if index == BACK_ROW else ROW_BG)
	draw_rect(BACK, OPENING.GOLD if index == BACK_ROW else EDGE, false)
	_line("Back / Esc / B", BACK.grow(-4), 11, OPENING.TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_info() -> void:
	draw_rect(INFO, VALUE_BG)
	draw_rect(INFO, EDGE, false)
	draw_rect(Rect2(INFO.position + Vector2(0, 1), Vector2(2, INFO.size.y - 2)), OPENING.ICE)
	var lines: PackedStringArray = str(ROWS[index][4]).split("\n", false)
	var top := INFO.position.y + (5 if lines.size() > 1 else 12)
	for i in lines.size():
		_line(lines[i], Rect2(INFO.position.x + 9, top + i * 14, INFO.size.x - 19, 14), 11, OPENING.TEXT)


func _draw_row(i: int) -> void:
	var row: Array = ROWS[i]
	var r := _row_rect(i)
	var selected := i == index
	draw_rect(r, OPENING.SELECTION if selected else ROW_BG)
	draw_rect(r, OPENING.GOLD if selected else EDGE, false)
	if selected:
		draw_rect(Rect2(r.position + Vector2(3, 4), Vector2(3, r.size.y - 8)), OPENING.GOLD)
	_line(row[1], Rect2(r.position + Vector2(13, 1), Vector2(229, r.size.y - 2)), 13, OPENING.TEXT)
	var value := _value_rect(i)
	var s := _settings()
	match str(row[2]):
		"bool": _draw_toggle(value, bool(s.get(row[0], false)))
		"vol": _draw_volume(value, int(s.get(row[0], 80)))
		"choice": _draw_choice(value, row[3], s.get(row[0]))


func _draw_toggle(box: Rect2, on: bool) -> void:
	var left := Rect2(box.position, Vector2(box.size.x * 0.5 - 2, box.size.y))
	var right := Rect2(left.position + Vector2(left.size.x + 4, 0), left.size)
	for side: Rect2 in [left, right]:
		var active := (side == right) == on
		draw_rect(side, (ON if on else OFF) if active else VALUE_BG)
		draw_rect(side, (Color("85d6b8") if on else Color("aab9ce")) if active else EDGE, false)
		_line("ON" if side == right else "OFF", side, 11, OPENING.TEXT if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_adjusters(box: Rect2, dec: bool, inc: bool, decrease: String, increase: String) -> void:
	draw_rect(box, VALUE_BG)
	draw_rect(box, EDGE, false)
	var left := Rect2(box.position, Vector2(24, box.size.y))
	var right := Rect2(box.end.x - 24, box.position.y, 24, box.size.y)
	draw_rect(left, ROW_BG)
	draw_rect(right, ROW_BG)
	_line(decrease, left, 12, OPENING.ICE if dec else EDGE, HORIZONTAL_ALIGNMENT_CENTER)
	_line(increase, right, 12, OPENING.ICE if inc else EDGE, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_volume(box: Rect2, volume: int) -> void:
	_draw_adjusters(box, volume > 0, volume < 100, "-", "+")
	var rail := _track_rect(box)
	var width := (rail.size.x - 9 * 2) / 10.0
	for i in 10:
		var tile := Rect2(rail.position.x + i * (width + 2), rail.position.y + 6, width, 6)
		draw_rect(tile, EDGE)
		var fill := clampf(float(volume - i * 10) / 10.0, 0.0, 1.0)
		if fill > 0.0:
			draw_rect(Rect2(tile.position, Vector2(tile.size.x * fill, tile.size.y)), OPENING.ICE)
	_line("%d%%" % volume, Rect2(rail.end.x + 2, box.position.y, 40, box.size.y), 11, OPENING.TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_choice(box: Rect2, options: Array, current: Variant) -> void:
	var at := _choice_index(options, current)
	_draw_adjusters(box, at > 0, at + 1 < options.size(), "<", ">")
	_line(options[at][1], Rect2(box.position + Vector2(26, 0), Vector2(box.size.x - 52, box.size.y)), 11, OPENING.TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _line(copy: String, box: Rect2, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var baseline := box.position.y + (box.size.y - _font.get_height(px)) * 0.5 + _font.get_ascent(px)
	draw_string(_font, Vector2(box.position.x, baseline), copy, align, box.size.x, px, color)
