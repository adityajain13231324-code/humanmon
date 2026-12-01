class_name TitleMenu
extends Control
## The title screen at 640x360: the painted title picture (tools/make_title.py), a gold-trimmed menu whose
## highlight glides between the choices, drifting sparkles and a shooting star now and then.
## The choices are real Buttons (keyboard focus and the mouse work as usual); this script only draws them.

var bg: Texture2D
var buttons: Array = []
var warning := ""
var _t := 0.0
var _hl := Rect2()
var _star_t := 1.5           # seconds until the next shooting star
var _star := {}              # {from, to, k}
var main: Node               # for the shooting-star sound

const ROW := Vector2(200, 24)
const GAP := 28.0
const MID_Y := 232.0           # the menu is centred here, below the logo (whatever the number of choices)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Turns an ordinary Button into an invisible one placed in the menu column (the menu draws it).
func add_choice(b: Button) -> void:
	b.flat = true
	b.add_theme_font_size_override("font_size", 1)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	var i := buttons.size()
	b.custom_minimum_size = ROW
	b.size = ROW
	# only a real mouse move takes the cursor (a pointer resting on the screen doesn't)
	b.gui_input.connect(func(e: InputEvent): if e is InputEventMouseMotion and not b.has_focus(): b.grab_focus())
	add_child(b)
	buttons.append(b)
	# up/down wrap around the list
	if i > 0:
		var prev: Button = buttons[i - 1]
		prev.focus_neighbor_bottom = prev.get_path_to(b)
		b.focus_neighbor_top = b.get_path_to(prev)
	var first: Button = buttons[0]
	first.focus_neighbor_top = first.get_path_to(b)
	b.focus_neighbor_bottom = b.get_path_to(first)
	for k in buttons.size():
		(buttons[k] as Button).position = Vector2(320 - ROW.x * 0.5, _top() + k * GAP)


func _top() -> float:
	return roundf(MID_Y - buttons.size() * GAP * 0.5)


func _process(delta: float) -> void:
	_t += delta
	var fo := get_viewport().gui_get_focus_owner()
	if fo in buttons:
		var target := Rect2((fo as Control).position, (fo as Control).size)
		_hl = target if _hl.size == Vector2.ZERO else Rect2(_hl.position.lerp(target.position, minf(1.0, delta * 16.0)), target.size)
	_star_t -= delta
	if _star_t <= 0.0:
		_star_t = randf_range(4.0, 7.5)
		if main != null:
			main.call("sfx", "title_star")
		var y := randf_range(20, 120)
		_star = {"from": Vector2(randf_range(380, 640), y), "to": Vector2(randf_range(60, 260), y + randf_range(60, 120)), "k": 0.0}
	if not _star.is_empty():
		_star["k"] = float(_star["k"]) + delta * 1.4
		if float(_star["k"]) > 1.3:
			_star = {}
	queue_redraw()


func _draw() -> void:
	if bg != null:
		draw_texture_rect(bg, Rect2(0, 0, 640, 360), false)
	# sparkles drifting up from the town
	for i in 18:
		var sd := float(i) * 7.31
		var x := fmod(absf(sin(sd) * 9137.0) * 640.0 + sin(_t * 0.5 + i) * 10.0, 640.0)
		var y := 360.0 - fmod(_t * (10.0 + i % 5 * 3.0) + absf(cos(sd) * 4231.0) * 360.0, 300.0)
		var a := 0.35 * (0.5 + 0.5 * sin(_t * 3.0 + i)) * clampf((y - 60.0) / 120.0, 0.0, 1.0)
		draw_circle(Vector2(x, y), 1.2, Color(1.0, 0.9, 0.6, a))
	# a shooting star
	if not _star.is_empty():
		var k := clampf(float(_star["k"]), 0.0, 1.0)
		var head: Vector2 = (_star["from"] as Vector2).lerp(_star["to"], k)
		var fade := 1.0 - clampf((float(_star["k"]) - 1.0) / 0.3, 0.0, 1.0)
		for j in 14:
			var tk := maxf(0.0, k - j * 0.018)
			var p: Vector2 = (_star["from"] as Vector2).lerp(_star["to"], tk)
			draw_circle(p, 2.2 - j * 0.14, Color(1, 0.97, 0.85, (0.9 - j * 0.06) * fade))
		draw_circle(head, 3.0, Color(1, 1, 1, fade))
	if buttons.is_empty():
		return
	# the menu plate
	var plate := Rect2(320 - ROW.x * 0.5 - 16, _top() - 10, ROW.x + 32, buttons.size() * GAP + 16)
	GauntletUI.plate(self, plate, 0.94)
	var fo := get_viewport().gui_get_focus_owner()
	if _hl.size != Vector2.ZERO:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		draw_rect(_hl, Color(GauntletUI.GOLD, 0.18))
		draw_rect(_hl, GauntletUI.GOLD.lerp(GauntletUI.GOLD_HI, pulse), false, 2.0)
		GauntletUI.gem(self, Vector2(_hl.position.x + 12, _hl.get_center().y), 6.0, Color("e8483c"), 1.0, _t)
		GauntletUI.gem(self, Vector2(_hl.end.x - 12, _hl.get_center().y), 6.0, Color("3c88e8"), 1.0, _t + 0.5)
	for b in buttons:
		var btn: Button = b
		var sel: bool = btn == fo
		GauntletUI.text(self, btn.position + Vector2(0, 17), btn.text, 15, GauntletUI.GOLD_HI if sel else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, btn.size.x)
	GauntletUI.text(self, Vector2(0, 352), "Arrows / WASD move   -   Enter / Z select   -   Esc / X back   -   F11 full screen", 11, Color("fff0c8"), HORIZONTAL_ALIGNMENT_CENTER, 640)
	if warning != "":
		GauntletUI.text(self, Vector2(10, plate.end.y + 14), warning, 11, GauntletUI.BAD, HORIZONTAL_ALIGNMENT_CENTER, 620)
