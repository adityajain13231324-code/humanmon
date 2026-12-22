class_name FieldButtons
extends Control
## Two small round buttons under the corner clock while walking (owner, Dec 21 2026: "pressing esc opens the settings
## but there should be an icon for it too", "pressing m should open map"):
##   the gear opens the Esc menu (OPTIONS is in it), the folded map opens the TOWN MAP (also the M key).
## They show only when the corner clock shows (not in talks, scenes or menus), and fade while you walk.

const SIZE := 22.0
const MENU_AT := Vector2(610, 42)
const MAP_AT := Vector2(584, 42)
const GLASS := Color(0.07, 0.08, 0.13)
const INK := Color(0.96, 0.95, 0.90)
const GOLD := Color("e6c070")

var main: Node
var ow: Node
var _alpha := 0.0
var _hover := ""
var _drawn := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks are read in _input so the map below still gets the rest


static func menu_rect() -> Rect2:
	return Rect2(MENU_AT, Vector2(SIZE, SIZE))


static func map_rect() -> Rect2:
	return Rect2(MAP_AT, Vector2(SIZE, SIZE))


func map_shown() -> bool:
	return bool(ow.call("town_map_ready"))


func usable() -> bool:
	return _alpha > 0.3 and bool(ow.call("_movement_allowed"))


func _process(delta: float) -> void:
	var st: Dictionary = main.get("settings")
	var show := bool(st.get("hud", true)) and bool(ow.call("_movement_allowed"))
	var player := ow.get("player") as Actor
	var target := (0.55 if player != null and player.moving else 1.0) if show else 0.0
	_alpha = target if bool(st.get("reduced_motion", false)) else move_toward(_alpha, target, delta * 5.0)
	if _alpha > 0.01 or _drawn:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventMouseMotion) or not visible:
		return
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	var over := ""
	if menu_rect().grow(2).has_point(p):
		over = "menu"
	elif map_shown() and map_rect().grow(2).has_point(p):
		over = "map"
	if event is InputEventMouseMotion:
		if over != _hover:
			_hover = over
			queue_redraw()
		return
	if over == "" or not usable() or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	get_viewport().set_input_as_handled()
	if over == "menu":
		ow.call("open_field_menu")
	else:
		ow.call("open_town_map")


func _draw() -> void:
	_drawn = _alpha > 0.01
	if _alpha <= 0.01:
		return
	_chip(menu_rect(), "menu")
	if map_shown():
		_chip(map_rect(), "map")


func _chip(r: Rect2, kind: String) -> void:
	var a := _alpha
	var lit := _hover == kind
	var box := StyleBoxFlat.new()
	box.bg_color = Color(GLASS, (0.86 if lit else 0.70) * a)
	box.set_corner_radius_all(int(SIZE / 2.0))
	box.border_color = Color(GOLD, (0.95 if lit else 0.45) * a)
	box.set_border_width_all(1)
	draw_style_box(box, r)
	var c := r.get_center()
	var ink := Color(GOLD if lit else INK, a)
	if kind == "menu":
		# a little gear: eight teeth round a ring
		for i in 8:
			var ang := TAU * i / 8.0
			var d := Vector2(cos(ang), sin(ang))
			draw_line(c + d * 4.5, c + d * 7.5, ink, 2.6)
		draw_arc(c, 4.6, 0.0, TAU, 20, ink, 2.4, true)
		draw_circle(c, 1.6, Color(GLASS, a))
	else:
		# a folded map: three panels with a route line
		var pts := [Vector2(-7, -5), Vector2(-2.5, -6.5), Vector2(2.5, -5), Vector2(7, -6.5),
			Vector2(7, 5), Vector2(2.5, 6.5), Vector2(-2.5, 5), Vector2(-7, 6.5)]
		var poly := PackedVector2Array()
		for q: Vector2 in pts:
			poly.append(c + q)
		draw_colored_polygon(poly, Color(ink, a * 0.9))
		draw_line(c + Vector2(-2.5, -6.5), c + Vector2(-2.5, 5), Color(GLASS, a * 0.6), 1.0)
		draw_line(c + Vector2(2.5, -5), c + Vector2(2.5, 6.5), Color(GLASS, a * 0.6), 1.0)
		draw_circle(c + Vector2(3.5, -1.5), 1.6, Color(0.85, 0.25, 0.2, a))
