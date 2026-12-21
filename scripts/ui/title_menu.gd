class_name TitleMenu
extends Control
## The Classic lobby keeps the original centered artwork and gold plate;
## Coastal Comet optionally moves the choices left to reveal the harbour.

const OPENING := preload("res://scripts/ui/opening_palette.gd")
const CLASSIC_BG := preload("res://assets/ui/title_bg.png")
const CLASSIC_ROW := Vector2(200, 24)
const COASTAL_ROW := Vector2(236, 24)

var buttons: Array[Button] = []
var warning := ""
var main: Node
var look := "classic"

var _t := 0.0
var _hl := Rect2()
var _last_focus: Button
var _notice: Panel
var _notice_title: Label
var _notice_text: Label
var _star_timer := 1.5
var _star: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if warning != "":
		_add_save_notice()


func set_look(value: String) -> void:
	look = "coastal" if value == "coastal" else "classic"
	_layout_choices()
	_layout_notice()
	queue_redraw()


func add_choice(b: Button) -> void:
	GoldDialog.ghost(b)
	add_child(b)
	var i := buttons.size()
	buttons.append(b)
	if i > 0:
		var prev := buttons[i - 1]
		prev.focus_neighbor_bottom = prev.get_path_to(b)
		b.focus_neighbor_top = b.get_path_to(prev)
	var first := buttons[0]
	first.focus_neighbor_top = first.get_path_to(b)
	b.focus_neighbor_bottom = b.get_path_to(first)
	_layout_choices()


func _row() -> Vector2:
	var row := CLASSIC_ROW if look == "classic" else COASTAL_ROW
	if buttons.size() > 8:
		row.y = 21.0   # nine choices (Multiplayer joined the list): a little slimmer so they still fit
	return row


func _gap() -> float:
	if buttons.size() > 8:
		return 22.0
	if buttons.size() > 7:   # Continue, Load, New Story, Custom Hero and the four others
		return 24.0
	return 27.0 if look == "classic" else 26.0


func _left() -> float:
	return 320.0 - CLASSIC_ROW.x * 0.5 if look == "classic" else 32.0


func _top() -> float:
	var mid := (227.0 if buttons.size() > 6 else 231.0) if look == "classic" else 228.0
	if buttons.size() > 7:
		mid = 225.0
	if buttons.size() > 8:
		mid = 222.0
	return roundf(mid - buttons.size() * _gap() * 0.5)


func _layout_choices() -> void:
	var row := _row()
	for i in buttons.size():
		var b := buttons[i]
		b.custom_minimum_size = row
		b.position = Vector2(_left(), _top() + i * _gap())
		# Allow the inherited theme's queued minimum-size update to settle first.
		b.set_deferred("size", row)
	if is_instance_valid(_last_focus):
		_hl = Rect2(_last_focus.position, row)
	else:
		_hl = Rect2()


func _process(delta: float) -> void:
	var reduced := main != null and bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	if not reduced:
		_t += delta
		if look == "classic":
			_star_timer -= delta
			if _star_timer <= 0.0:
				_star_timer = randf_range(4.0, 7.5)
				var y := randf_range(20.0, 120.0)
				_star = {"from": Vector2(randf_range(380.0, 640.0), y), "to": Vector2(randf_range(60.0, 260.0), y + randf_range(60.0, 120.0)), "k": 0.0}
			if not _star.is_empty():
				_star["k"] = float(_star["k"]) + delta * 1.4
				if float(_star["k"]) > 1.3:
					_star.clear()
	elif not _star.is_empty():
		_star.clear()
	var focus := get_viewport().gui_get_focus_owner()
	if focus is Button and focus in buttons:
		_last_focus = focus
		var target := Rect2(_last_focus.position, _row())
		if reduced or _hl.size == Vector2.ZERO:
			_hl = target
		else:
			_hl = Rect2(_hl.position.lerp(target.position, minf(1.0, delta * 16.0)), target.size)
			if _hl.position.distance_to(target.position) <= 1.0:
				_hl = target
	queue_redraw()


func _draw() -> void:
	if look == "classic":
		_draw_classic()
	else:
		_draw_coastal()


func _draw_classic() -> void:
	draw_texture_rect(CLASSIC_BG, Rect2(0, 0, 640, 360), false)
	for i in 18:
		var seed := float(i) * 7.31
		var x := fmod(absf(sin(seed) * 9137.0) * 640.0 + sin(_t * 0.5 + i) * 10.0, 640.0)
		var y := 360.0 - fmod(_t * (10.0 + i % 5 * 3.0) + absf(cos(seed) * 4231.0) * 360.0, 300.0)
		var alpha := 0.35 * (0.5 + 0.5 * sin(_t * 3.0 + i)) * clampf((y - 60.0) / 120.0, 0.0, 1.0)
		draw_circle(Vector2(x, y), 1.2, Color(1.0, 0.9, 0.6, alpha))
	if not _star.is_empty():
		var k := clampf(float(_star["k"]), 0.0, 1.0)
		var origin := _star["from"] as Vector2
		var end := _star["to"] as Vector2
		var fade := 1.0 - clampf((float(_star["k"]) - 1.0) / 0.3, 0.0, 1.0)
		for j in 14:
			var p := origin.lerp(end, maxf(0.0, k - j * 0.018))
			draw_circle(p, 2.2 - j * 0.14, Color(1, 0.97, 0.85, (0.9 - j * 0.06) * fade))
		draw_circle(origin.lerp(end, k), 3.0, Color(1, 1, 1, fade))
	if buttons.is_empty():
		return
	var plate := Rect2(_left() - 16, _top() - 10, CLASSIC_ROW.x + 32, buttons.size() * _gap() + 16)
	GauntletUI.plate(self, plate, 0.94)
	if _hl.size != Vector2.ZERO:
		var rect := Rect2(_hl.position.round(), _hl.size)
		GauntletUI.card(self, rect, true, 1.0, _t)
		GauntletUI.gem(self, Vector2(rect.position.x + 12, rect.get_center().y), 6.0, Color("e8483c"), 1.0, _t)
		GauntletUI.gem(self, Vector2(rect.end.x - 12, rect.get_center().y), 6.0, Color("3c88e8"), 1.0, _t + 0.5)
	for btn in buttons:
		var selected := btn == _last_focus
		var primary := btn == buttons[0]
		if primary and not selected:
			# the main way in (Play Story / Continue Story) stays gold with a soft gem, so it reads as the first choice
			draw_rect(Rect2(btn.position + Vector2(18, 3), _row() - Vector2(36, 6)), Color(GauntletUI.GOLD_HI, 0.10 + 0.05 * sin(_t * 2.5)))
			GauntletUI.gem(self, Vector2(btn.position.x + 12, btn.position.y + _row().y * 0.5), 4.0, Color("e8483c"), 0.8, _t)
		draw_string(OPENING.BOLD if selected or primary else OPENING.REGULAR, btn.position + Vector2(0, _row().y - 7.0),
			btn.text, HORIZONTAL_ALIGNMENT_CENTER, CLASSIC_ROW.x, 12, GauntletUI.GOLD_HI if selected or primary else GauntletUI.TEXT)
	draw_string(OPENING.REGULAR, Vector2(0, 350), help_line(),
		HORIZONTAL_ALIGNMENT_CENTER, 640, 12, GauntletUI.GOLD_HI)


## The key line at the bottom names the control the player is using (keyboard, touch OK button or controller).
static func help_line() -> String:
	var device := KeyBindings.current_device()
	var move := "UP / DOWN" if device != "pad" else "D-PAD"
	return "%s  CHOOSE     %s  SELECT" % [move, KeyBindings.hint("ui_accept").to_upper() if device != "keyboard" else "ENTER"]


func _draw_coastal() -> void:
	draw_texture_rect(OPENING.BACKDROP, Rect2(0, 0, 640, 360), false)
	draw_rect(Rect2(18, 18, 290, 96), Color("0b1428ab"))
	OPENING.pixel_label(self, Vector2(31, 75), "HUMANMON", 48, Color("050a16"))
	OPENING.pixel_label(self, Vector2(29, 70), "HUMANMON", 48, OPENING.GOLD)
	OPENING.pixel_label(self, Vector2(32, 91), "A HERO IN EVERY STONE", 12, OPENING.ICE)
	OPENING.stone_line(self, Vector2(32, 101), 15.0)
	for i in 12:
		var seed_x := fmod(absf(sin(float(i) * 7.31) * 9137.0), 1.0)
		var x := 309.0 + seed_x * 309.0
		var y := 300.0 - fmod(_t * (3.0 + i % 3) + float(i * 23), 215.0)
		var alpha := 0.18 * (0.5 + 0.5 * sin(_t * 2.0 + i))
		draw_rect(Rect2(Vector2(roundf(x), roundf(y)), Vector2(1, 1)), Color(1.0, 0.9, 0.6, alpha))
	if buttons.is_empty():
		return
	var plate := Rect2(_left() - 10, _top() - 10, COASTAL_ROW.x + 20, buttons.size() * _gap() + 18)
	OPENING.draw_plate(self, plate)
	if _hl.size != Vector2.ZERO:
		var rect := Rect2(_hl.position.round(), _hl.size)
		GauntletUI.card(self, rect, true, 1.0, _t)
	for btn in buttons:
		var selected := btn == _last_focus
		var primary := btn == buttons[0]
		OPENING.pixel_label(self, btn.position + Vector2(11, _row().y - 7.0), btn.text, 12,
			GauntletUI.choice_text(selected) if not primary or selected else OPENING.GOLD, selected or primary)
		if selected:
			OPENING.pixel_label(self, btn.position + Vector2(218, _row().y - 7.0), ">", 12, OPENING.ICE)
	OPENING.pixel_label(self, Vector2(32, 346), help_line(), 12, OPENING.ICE, false)


func _add_save_notice() -> void:
	_notice = Panel.new()
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_stylebox_override("panel", OPENING.panel_style(OPENING.PLATE, OPENING.EDGE))
	add_child(_notice)
	_notice_title = OPENING.centered_label("SAVE NOTICE", Rect2(8, 6, 280, 19), 12, OPENING.GOLD)
	_notice.add_child(_notice_title)
	_notice_text = GoldDialog.label(warning, Rect2(11, 25, 274, 46), 11, OPENING.TEXT)
	_notice_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_child(_notice_text)
	_layout_notice()


func _layout_notice() -> void:
	if _notice == null:
		return
	if look == "classic":
		_notice.position = Vector2(26, 323)
		_notice.size = Vector2(588, 21)
		_notice_title.hide()
		_notice_text.position = Vector2(5, 0)
		_notice_text.size = Vector2(578, 21)
		_notice_text.add_theme_font_size_override("font_size", 10)
	else:
		_notice.position = Vector2(324, 256)
		_notice.size = Vector2(296, 79)
		_notice_title.show()
		_notice_text.position = Vector2(11, 25)
		_notice_text.size = Vector2(274, 46)
		_notice_text.add_theme_font_size_override("font_size", 11)
