class_name UIKit
extends RefCounted
## Small helpers for the placeholder UI: theme, labels, buttons, Stone tags, pips, bars.
## Palette leans toward a light GBA-era menu look (pale background, white boxes, dark outlines).

const INK := Color("283038")
const PAPER := Color("f8f8f0")
const BG := Color("bcd8b4")
const BG_DARK := Color("a4c49c")
const FOCUS := Color("ffd970")
const HOVER := Color("fff4cc")
const MUTED := Color("7c838c")
const GOOD := Color("2e9d4a")
const BAD := Color("c8423a")
const WARN := Color("d89a1c")
const DARK_TEXT_STONES := ["mind", "soul", "time", "neutral"]


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 8
	var normal := box(PAPER, INK)
	var hover := box(HOVER, INK)
	var focus := box(FOCUS, INK)
	var pressed := box(Color("e9d47e"), INK)
	var disabled := box(Color("e2e2da"), Color("a8acb0"))
	for cls in ["Button"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("focus", cls, focus)
		t.set_stylebox("disabled", cls, disabled)
		t.set_color("font_color", cls, INK)
		t.set_color("font_hover_color", cls, INK)
		t.set_color("font_pressed_color", cls, INK)
		t.set_color("font_hover_pressed_color", cls, INK)
		t.set_color("font_focus_color", cls, INK)
		t.set_color("font_disabled_color", cls, Color("8c9096"))
	t.set_stylebox("panel", "PanelContainer", box(PAPER, INK, 1, 3, 2))
	t.set_stylebox("panel", "Panel", box(PAPER, INK, 1, 3, 2))
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font_size("normal_font_size", "RichTextLabel", 7)
	t.set_font_size("bold_font_size", "RichTextLabel", 7)
	t.set_constant("separation", "VBoxContainer", 1)
	t.set_constant("separation", "HBoxContainer", 2)
	t.set_constant("h_separation", "GridContainer", 2)
	t.set_constant("v_separation", "GridContainer", 1)
	t.set_constant("line_spacing", "Label", 0)
	return t


static func box(bg: Color, border: Color, width: int = 1, margin_h: int = 3, margin_v: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = margin_h
	s.content_margin_right = margin_h
	s.content_margin_top = margin_v
	s.content_margin_bottom = margin_v
	return s


static func label(text: String, size: int = 8, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, size: int = 8) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


static func rich(size: int = 7) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.fit_content = false
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A small colored box with the Stone's 3-letter code (never color alone).
static func stone_tag(affinity: String, size: int = 6) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Stones.color(affinity), INK, 1, 1, 0))
	var l := label(Stones.code(affinity), size, INK if DARK_TEXT_STONES.has(affinity) else Color.WHITE)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func stone_bb(affinity: String) -> String:
	return "[color=#%s]%s[/color]" % [Stones.color(affinity).darkened(0.25).to_html(false), Stones.code(affinity)]


## Row of square pips (Energy, Charge).
static func pips(count: int, maxv: int, on_color: Color, pip: int = 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 1)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in maxv:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(pip, pip)
		r.color = on_color if i < count else Color("d0d4d0")
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
	return h


static func set_pips(h: HBoxContainer, count: int, on_color: Color) -> void:
	for i in h.get_child_count():
		(h.get_child(i) as ColorRect).color = on_color if i < count else Color("d0d4d0")


static func hp_color(hp: int, maxv: int) -> Color:
	if hp * 2 > maxv:
		return Color("48b860")
	if hp * 5 > maxv:
		return Color("e8b830")
	return Color("d84838")

## Keyboard scrolling for long text (focus stays on the Close button).
static func scroll_rich(r: RichTextLabel, event: InputEvent) -> bool:
	if r == null or not is_instance_valid(r):
		return false
	var step := 0.0
	if event.is_action_pressed("ui_down", true):
		step = 18.0
	elif event.is_action_pressed("ui_up", true):
		step = -18.0
	if step == 0.0:
		return false
	var sb := r.get_v_scroll_bar()
	sb.value = clampf(sb.value + step, sb.min_value, sb.max_value)
	return true
