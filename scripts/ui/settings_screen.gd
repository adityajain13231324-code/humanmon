class_name SettingsScreen
extends Control
## The OPTIONS screen (from the title screen and from the Story Mode menu). Drawn at the full 640x360.
## Keys: Up/Down pick a row, Left/Right change it, Z/Enter toggles, Esc/X closes.
## Mouse: point at a row; click the left or right half of its value to change it (or click to toggle).
## Every change is saved and applied straight away (main.apply_settings()).

signal closed

const OPENING := preload("res://scripts/ui/opening_palette.gd")
const PANEL := Rect2(110, 14, 420, 332)
const ROW_H := 18.0
const ROWS_TOP := 48.0
const INK := Color("f5ebd5")
const GOLD := Color("d5a744")

## key, label, kind ("bool", "vol", "choice", "back"), choices, what it means
const ROWS := [
	["music", "Music", "bool", [], "Background music on or off."],
	["music_vol", "Music volume", "vol", [], "How loud the music is."],
	["sound", "Sound", "bool", [], "Sound effects and background sounds on or off."],
	["sfx_vol", "Sound volume", "vol", [], "How loud menu, battle and footstep sounds are."],
	["ambience_vol", "World sounds", "vol", [], "Birds, rain, crickets and the sea in Story Mode."],
	["text_speed", "Text speed", "choice", [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["instant", "Instant"]], "How fast letters appear in conversations."],
	["clock", "Clock", "choice", [["game", "Game time"], ["pc", "PC clock"], ["day", "Always day"]], "Game time: a full day takes 24 minutes. PC clock: matches your computer."],
	["weather", "Weather", "bool", [], "Rain, clouds and storms in Story Mode."],
	["hud", "Clock on screen", "bool", [], "The small clock, weather and partner HP while walking."],
	["title_theme", "Title look", "choice", [["classic", "Classic"], ["coastal", "Coastal Comet"]], "Choose the look of the starting menu only."],
	["battle_theme", "Battle look", "choice", [["classic", "Gold"], ["neon", "Neon Ring"]], "Gold: the gauntlet menu. Neon Ring: dark glass and a ring of commands."],
	["reduced_motion", "Reduced motion", "bool", [], "Fewer flashes, shakes and moving effects."],
	["fullscreen", "Fullscreen", "bool", [], "Fill the whole screen (F11 also works)."],
	["", "Back", "back", [], "Close the options."],
]

var main: Node
var index := 0
var _font: Font
var _t := 0.0
var _opened_frame := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = ThemeDB.fallback_font
	_opened_frame = Engine.get_process_frames()
	main.call("sfx", "menu_open")


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _settings() -> Dictionary:
	return main.get("settings")


func _row_rect(i: int) -> Rect2:
	return Rect2(PANEL.position.x + 14, PANEL.position.y + ROWS_TOP + i * ROW_H, PANEL.size.x - 28, ROW_H - 2)


func _value_rect(i: int) -> Rect2:
	var r := _row_rect(i)
	return Rect2(r.position.x + 190, r.position.y, r.size.x - 190, r.size.y)


# ================================================================== input

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Engine.get_process_frames() == _opened_frame:
		return
	if event is InputEventMouseMotion:
		var i := _row_at(event.position)
		if i >= 0 and i != index:
			index = i
			main.call("sfx", "menu_move")
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			main.call("sfx", "menu_back")
			close()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var i := _row_at(event.position)
			if i < 0:
				return
			index = i
			var v := _value_rect(i)
			_change(-1 if event.position.x < v.position.x + v.size.x * 0.5 else 1, true)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_change(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, false)
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_up", true):
		index = (index + ROWS.size() - 1) % ROWS.size()
		main.call("sfx", "menu_move")
	elif event.is_action_pressed("ui_down", true):
		index = (index + 1) % ROWS.size()
		main.call("sfx", "menu_move")
	elif event.is_action_pressed("ui_left", true):
		_change(-1, false)
	elif event.is_action_pressed("ui_right", true):
		_change(1, false)
	elif event.is_action_pressed("ui_accept"):
		_change(1, true)
	elif event.is_action_pressed("ui_cancel"):
		close()


func _row_at(p: Vector2) -> int:
	var local := get_global_transform_with_canvas().affine_inverse() * p
	for i in ROWS.size():
		if _row_rect(i).has_point(local):
			return i
	return -1


## Changes the picked row by one step (dir -1 or +1). `press` = Z or a click (toggles and wraps).
func _change(dir: int, press: bool) -> void:
	var row: Array = ROWS[index]
	var key: String = row[0]
	var s := _settings()
	match str(row[2]):
		"back":
			if press:
				main.call("sfx", "menu_back")
				close()
			return
		"bool":
			s[key] = not bool(s.get(key, false))
			main.call("sfx", "toggle_on" if bool(s[key]) else "toggle_off")
		"vol":
			var v := clampi(int(s.get(key, 80)) + dir * 10, 0, 100)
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


func close() -> void:
	main.call("sfx", "menu_close")
	closed.emit()
	queue_free()


# ================================================================== drawing

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.06, 0.12, 0.55))
	OPENING.draw_plate(self, PANEL)
	# header strip
	var head := Rect2(PANEL.position + Vector2(6, 6), Vector2(PANEL.size.x - 12, 30))
	draw_rect(head, Color("20364f"))
	draw_rect(Rect2(head.position + Vector2(0, head.size.y - 3), Vector2(head.size.x, 3)), Color("181c2a"))
	OPENING.pixel_label(self, head.position + Vector2(10, 24), "OPTIONS", 24, OPENING.GOLD)
	draw_string(_font, head.position + Vector2(0, 20), "Arrows / mouse to change   Esc: back", HORIZONTAL_ALIGNMENT_RIGHT, head.size.x - 12, 11, Color("f1dbaa"))
	var s := _settings()
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var r := _row_rect(i)
		var sel := i == index
		if sel:
			var pulse := 0.5 + 0.5 * sin(_t * 5.0)
			draw_rect(r, OPENING.SELECTION)
			draw_rect(r, GOLD.lerp(Color("f0c040"), pulse), false, 2.0)
			draw_string(_font, r.position + Vector2(4, 15), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("f8cf67"))
		var kind := str(row[2])
		draw_string(_font, r.position + Vector2(18, 15), str(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		var v := _value_rect(i)
		match kind:
			"bool":
				_pill(v, bool(s.get(row[0], false)))
			"vol":
				_volume(v, int(s.get(row[0], 80)), sel)
			"choice":
				var name := ""
				for o in row[3]:
					if str(o[0]) == str(s.get(row[0], "")):
						name = str(o[1])
				var c := v.position + Vector2(v.size.x * 0.5, 16)
				draw_string(_font, Vector2(v.position.x, c.y), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("c3b69d") if not sel else Color("f8cf67"))
				draw_string(_font, Vector2(v.position.x, c.y), ">", HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 4, 15, Color("c3b69d") if not sel else Color("f8cf67"))
				draw_string(_font, Vector2(v.position.x, c.y), name, HORIZONTAL_ALIGNMENT_CENTER, v.size.x, 15, INK)
	# what the picked row means
	var info := Rect2(PANEL.position.x + 14, PANEL.end.y - 30, PANEL.size.x - 28, 22)
	draw_rect(info, Color("20364f"))
	draw_string(_font, info.position + Vector2(8, 15), str(ROWS[index][4]), HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 16, 12, Color("f1dbaa"))



func _pill(v: Rect2, on: bool) -> void:
	var w := 64.0
	var r := Rect2(v.end.x - w - 4, v.position.y + 3, w, v.size.y - 6)
	draw_rect(r, Color("48a860") if on else Color("4f5264"))
	draw_rect(r, Color("181c2a"), false, 1.5)
	var knob := Rect2(r.position + Vector2(r.size.x - 18 if on else 2, 2), Vector2(16, r.size.y - 4))
	draw_rect(knob, Color("fff0c8"))
	draw_string(_font, r.position + Vector2(6 if on else 22, r.size.y - 2), "ON" if on else "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE if on else Color("fff0c8"))


func _volume(v: Rect2, vol: int, sel: bool) -> void:
	var x0 := v.position.x + 16
	for k in 10:
		var filled := k < vol / 10
		var h := 6.0 + k * 1.0
		var r := Rect2(x0 + k * 14, v.position.y + v.size.y - 3 - h, 10, h)
		draw_rect(r, Color("4a90d8").lerp(Color("48c0a0"), k / 9.0) if filled else Color("545a70"))
		draw_rect(r, Color("181c2a"), false, 1.0)
	draw_string(_font, Vector2(v.position.x, v.position.y + 16), "%d" % vol, HORIZONTAL_ALIGNMENT_RIGHT, v.size.x - 4, 14, INK if sel else Color("d4c5ac"))
