extends RefCounted
## Pixel fonts are limited to curated interface copy. Editable names and long
## recovery messages retain the regular system fallback, including Unicode.

const BACKDROP := preload("res://assets/ui/opening/hopewell_comet.png")
const REGULAR := preload("res://assets/ui/opening/humanmon_pixel_regular.tres")
const BOLD := preload("res://assets/ui/opening/humanmon_pixel_bold.tres")
const GOLD := Color("ffce75")
const ICE := Color("ace7f4")
const TEXT := Color("fff8e8")
const INK := Color("070c18")
const PLATE := Color("131e35fa")
const SELECTION := Color("253d5b")
const EDGE := Color("846548")
const STONE_COLORS := [
	Color("f07178"), Color("ffa15b"), Color("f8d169"),
	Color("81d7a7"), Color("67c7ed"), Color("c29cf4"),
]


static func panel_style(fill: Color = PLATE, edge: Color = EDGE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


static func draw_plate(canvas: CanvasItem, r: Rect2) -> void:
	canvas.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color("030710b5"))
	canvas.draw_rect(r, PLATE)
	canvas.draw_rect(r, EDGE, false, 1.0)
	canvas.draw_rect(r.grow(-4), Color("2d4966"), false, 1.0)


static func stone_line(canvas: CanvasItem, p: Vector2, step: float) -> void:
	for i in STONE_COLORS.size():
		canvas.draw_rect(Rect2(p + Vector2(i * step, 0), Vector2(step - 2.0, 2)), STONE_COLORS[i])


static func pixel_label(canvas: CanvasItem, p: Vector2, label: String, font_size: int, color: Color, bold: bool = true) -> void:
	canvas.draw_string(BOLD if bold else REGULAR, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func centered_label(copy: String, r: Rect2, font_size: int, color: Color, bold: bool = true) -> Label:
	var label := Label.new()
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.add_theme_font_override("font", BOLD if bold else REGULAR)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = copy
	label.position = r.position
	label.size = r.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
