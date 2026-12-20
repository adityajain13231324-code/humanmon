class_name KeysScreen
extends Control
## OPTIONS > CONTROLS > Change keys: every action with its keys and controller buttons, and a way to change them
## (KeyBindings). Up/Down pick an action, Left/Right pick Keyboard or Controller, the confirm key starts listening and
## the next key (or button) pressed becomes that action's key. Esc while listening cancels. Enter, Esc and the arrow
## keys always keep their jobs, so the menus can never be locked. Drawn at 640x360 over the OPTIONS screen.

signal closed

const OPENING := preload("res://scripts/ui/opening_palette.gd")
const PANEL := Rect2(70, 14, 500, 332)
const TOP := 82.0
const ROW_H := 19.0
const COL_KEYS := 222.0      # x where the Keyboard column starts
const COL_PAD := 412.0       # x where the Controller column starts
const INFO := Rect2(87, 313, 466, 24)
const FONT := 12

var main: Node
var index := 0               # 0..ACTIONS-1 an action, then RESET, then BACK
var column := 0              # 0 keyboard, 1 controller
var listening := false
var note := ""
var _font: Font = OPENING.REGULAR
var _opened_frame := 0
var _closing := false
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_opened_frame = Engine.get_process_frames()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _settings() -> Dictionary:
	return main.get("settings")


func _count() -> int:
	return KeyBindings.ACTIONS.size() + 2


func _row_rect(i: int) -> Rect2:
	var n := KeyBindings.ACTIONS.size()
	if i == n:
		return Rect2(87, 282, 228, 25)
	if i == n + 1:
		return Rect2(325, 282, 228, 25)
	return Rect2(87, TOP + i * ROW_H, 466, ROW_H - 2)


func _cell_rect(i: int, col: int) -> Rect2:
	var r := _row_rect(i)
	return Rect2(COL_KEYS if col == 0 else COL_PAD, r.position.y, (COL_PAD - COL_KEYS - 6) if col == 0 else (r.end.x - COL_PAD), r.size.y)


# ================================================================== input

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _closing or Engine.get_process_frames() == _opened_frame:
		return
	if listening:
		_listen(event)
		return
	if event is InputEventMouseMotion:
		var hit := _hit(event.position)
		if hit.x >= 0 and (hit.x != index or (hit.y >= 0 and hit.y != column)):
			index = hit.x
			if hit.y >= 0:
				column = hit.y
			main.call("sfx", "menu_move")
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var hit := _hit(event.position)
			if hit.x >= 0:
				index = hit.x
				if hit.y >= 0:
					column = hit.y
				_press()
		return
	if event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		match event.button_index:
			JOY_BUTTON_DPAD_UP: _move(-1)
			JOY_BUTTON_DPAD_DOWN: _move(1)
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT: _set_column(1 - column)
			JOY_BUTTON_A: _press()
			JOY_BUTTON_B: close()
		return
	if not event is InputEventKey or not event.pressed:
		return
	if event.physical_keycode == KEY_F11 or event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_up", true):
		_move(-1)
	elif event.is_action_pressed("ui_down", true):
		_move(1)
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		_set_column(1 - column)
	elif event.is_action_pressed("ui_accept"):
		_press()
	elif event.is_action_pressed("ui_cancel"):
		close()


## While listening: the next key (or button, in the Controller column) becomes the action's. Esc cancels.
func _listen(event: InputEvent) -> void:
	var action: String = KeyBindings.ACTIONS[index][0]
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_ESCAPE:
			_stop_listening("No change.")
			return
		if column == 1:
			_stop_listening("That's a keyboard key. Press a controller button, or Esc.")
			listening = true
			return
		_finish(KeyBindings.bind_key(_settings(), action, code))
	elif event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		if column == 0:
			if event.button_index == JOY_BUTTON_B:
				_stop_listening("No change.")
			return
		_finish(KeyBindings.bind_pad(_settings(), action, event.button_index))
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		_stop_listening("No change.")


func _finish(why: String) -> void:
	var refused := why != "" and not why.begins_with("Moved")
	if refused:
		main.call("sfx", "error")
		_stop_listening(why)
		return
	main.call("sfx", "menu_select")
	_apply()
	var action: String = KeyBindings.ACTIONS[index][0]
	var now := KeyBindings.describe(_settings(), action) if column == 0 else KeyBindings.describe_pad(_settings(), action)
	_stop_listening(("%s: %s. " % [KeyBindings.ACTIONS[index][1], now]) + why)


func _stop_listening(message: String) -> void:
	listening = false
	note = message


func _move(d: int) -> void:
	index = posmod(index + d, _count())
	note = ""
	main.call("sfx", "menu_move")


func _set_column(c: int) -> void:
	if index >= KeyBindings.ACTIONS.size():
		index = KeyBindings.ACTIONS.size() + (1 if index == KeyBindings.ACTIONS.size() else 0)
		return
	column = c
	main.call("sfx", "menu_move")


func _press() -> void:
	var n := KeyBindings.ACTIONS.size()
	if index == n:
		KeyBindings.reset(_settings())
		_apply()
		note = "Every key and button is back to how the game came."
		main.call("sfx", "menu_select")
	elif index == n + 1:
		close()
	else:
		listening = true
		note = ""
		main.call("sfx", "menu_select")


func _apply() -> void:
	main.call("apply_settings")
	main.call("save_now")


## Which row (x) and column (y, -1 when none) the mouse is over.
func _hit(p: Vector2) -> Vector2i:
	var local := get_global_transform_with_canvas().affine_inverse() * p
	for i in _count():
		if _row_rect(i).has_point(local):
			var col := -1
			if i < KeyBindings.ACTIONS.size():
				col = 1 if local.x >= COL_PAD else 0
			return Vector2i(i, col)
	return Vector2i(-1, -1)


func close() -> void:
	if _closing:
		return
	_closing = true
	main.call("sfx", "menu_back")
	closed.emit()
	queue_free()


# ================================================================== drawing

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.07, 0.08, 0.13, 0.96))
	OPENING.draw_plate(self, PANEL)
	var head := Rect2(PANEL.position + Vector2(6, 6), Vector2(PANEL.size.x - 12, 30))
	draw_rect(head, Color("20364f"))
	draw_rect(Rect2(head.position + Vector2(0, head.size.y - 3), Vector2(head.size.x, 3)), Color("181c2a"))
	OPENING.pixel_label(self, head.position + Vector2(12, 23), "KEYS", 24, OPENING.GOLD)
	draw_string(_font, head.position + Vector2(0, 18), "Enter and Esc always work", HORIZONTAL_ALIGNMENT_RIGHT, head.size.x - 12, FONT, Color("f1dbaa"))
	var s := _settings()
	var t := 0.0 if bool(s.get("reduced_motion", false)) else _t
	var hy := TOP - 8.0
	draw_string(_font, Vector2(110, hy), "ACTION", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, GauntletUI.GOLD)
	draw_string(_font, Vector2(COL_KEYS + 6, hy), "KEYBOARD", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, GauntletUI.GOLD)
	draw_string(_font, Vector2(COL_PAD + 6, hy), "CONTROLLER", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, GauntletUI.GOLD)
	for i in KeyBindings.ACTIONS.size():
		var action: String = KeyBindings.ACTIONS[i][0]
		var r := _row_rect(i)
		var sel := i == index
		GauntletUI.card(self, r, sel, 1.0, t)
		draw_string(_font, Vector2(r.position.x + 23, _baseline(r)), str(KeyBindings.ACTIONS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, GauntletUI.choice_text(sel))
		for col in 2:
			var c := _cell_rect(i, col)
			var here := sel and col == column
			if here:
				draw_rect(c, Color("2f4a6a") if not listening else Color("6a4a2f"))
				draw_rect(c, GauntletUI.GOLD, false, 1.0)
			var text := KeyBindings.describe(s, action) if col == 0 else KeyBindings.describe_pad(s, action)
			if here and listening:
				text = "Press a key..." if col == 0 else "Press a button..."
			draw_string(_font, Vector2(c.position.x + 6, _baseline(c)), text, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 10, FONT, Color("f5ebd5") if here else Color("d4c5ac"))
	var n := KeyBindings.ACTIONS.size()
	for i in [n, n + 1]:
		var r := _row_rect(i)
		GauntletUI.card(self, r, i == index, 1.0, t)
		var label := ("Reset to defaults" if not KeyBindings.is_default(s) else "Reset (all default)") if i == n else "Back"
		draw_string(_font, Vector2(r.position.x, _baseline(r)), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, GauntletUI.choice_text(i == index))
	draw_rect(INFO, Color("20364f"))
	var help := note
	if help == "":
		if listening:
			help = "Press the new %s for %s. Esc: cancel." % ["key" if column == 0 else "button", KeyBindings.ACTIONS[index][1]]
		elif index < n:
			help = "%s: change this %s.   Left/Right: keyboard or controller." % [KeyBindings.hint("ui_accept", s), "key" if column == 0 else "button"]
		elif index == n:
			help = "Put every key and button back to how the game came."
		else:
			help = "Back to OPTIONS."
	draw_string(_font, Vector2(INFO.position.x + 9, INFO.position.y + 16), help, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 18, FONT, Color("f1dbaa"))


func _baseline(rect: Rect2) -> float:
	return floorf(rect.get_center().y + (_font.get_ascent(FONT) - _font.get_descent(FONT)) * 0.5)
