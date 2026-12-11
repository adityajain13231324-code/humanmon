class_name GoldDialog
extends Control
## A gold-trimmed box over a dimmed screen (640x360), in the same style as the gauntlet menus.
## Used by the help page and the YES/NO question on the title screen. Content is added as children.

var title := ""
var box := Rect2(40, 24, 560, 312)
var on_cancel: Callable = Callable()
var _t := 0.0
var _in := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP     # clicks don't reach the screen underneath
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	_in = minf(1.0, _in + delta * 6.0)
	modulate.a = _in
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if on_cancel.is_valid() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		on_cancel.call()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.03, 0.08, 0.55))
	GauntletUI.plate(self, box, 0.97, 0.3 + 0.2 * sin(_t * 2.0))
	if title != "":
		var w := minf(box.size.x - 40, 30.0 + title.length() * 9.0)
		GauntletUI.ribbon(self, Rect2(box.get_center().x - w * 0.5, box.position.y - 10, w, 24), title, 14)


## A real Button in the gold style: dark plate, gold edge; the focused one turns gold.
static func gold_button(text: String, r: Rect2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", GauntletUI.font())
	b.add_theme_font_size_override("font_size", 14)
	var normal := StyleBoxFlat.new()
	normal.bg_color = GauntletUI.PLATE_HI
	normal.border_color = GauntletUI.GOLD_LO
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = GauntletUI.SELECT_FILL
	focus.border_color = GauntletUI.GOLD_HI
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = GauntletUI.GOLD
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("hover_pressed", focus)
	var off := normal.duplicate() as StyleBoxFlat
	off.bg_color = Color(GauntletUI.PLATE_LO, 0.8)
	off.border_color = Color(GauntletUI.GOLD_LO, 0.4)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_color_override("font_disabled_color", GauntletUI.TEXT_DIM * Color(1, 1, 1, 0.6))
	b.add_theme_color_override("font_color", GauntletUI.TEXT)
	b.add_theme_color_override("font_hover_color", GauntletUI.GOLD_HI)
	b.add_theme_color_override("font_focus_color", GauntletUI.SELECT_TEXT)
	b.add_theme_color_override("font_pressed_color", GauntletUI.SELECT_TEXT)
	b.add_theme_color_override("font_hover_pressed_color", GauntletUI.SELECT_TEXT)
	# only a real mouse move takes the cursor (a pointer resting on the screen doesn't)
	b.gui_input.connect(func(e: InputEvent): if e is InputEventMouseMotion and not b.has_focus(): b.grab_focus())
	return b


static func label(text: String, r: Rect2, size := 14, col := GauntletUI.TEXT) -> Label:
	var l := Label.new()
	# wrapping and font must be set BEFORE the text, or the label sizes itself to one long line and keeps that width
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", GauntletUI.font())
	l.add_theme_font_size_override("font_size", size)
	l.text = text
	l.position = r.position
	l.size = r.size
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("10121e"))
	l.add_theme_constant_override("outline_size", 3)
	return l


## Makes a Button invisible but still focusable and clickable (the screen draws it itself).
static func ghost(b: Button) -> Button:
	b.flat = true
	b.add_theme_font_size_override("font_size", 1)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	# only a real mouse move takes the cursor (a pointer resting on the screen doesn't)
	b.gui_input.connect(func(e: InputEvent): if e is InputEventMouseMotion and not b.has_focus(): b.grab_focus())
	return b
