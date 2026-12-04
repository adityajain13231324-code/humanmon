class_name TitleMenu
extends Control
## A left-aligned menu leaves the shooting star and the right-hand harbour visible.
## Choices remain real Buttons for focus, keyboard navigation and mouse interaction.

const OPENING := preload("res://scripts/ui/opening_palette.gd")
const ROW := Vector2(236, 24)
const GAP := 26.0
const MID_Y := 228.0
const LEFT := 32.0

var bg: Texture2D
var buttons: Array = []
var warning := ""
var main: Node

var _t := 0.0
var _hl := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if warning != "":
		_add_save_notice()


func add_choice(b: Button) -> void:
	GoldDialog.ghost(b)
	var i := buttons.size()
	b.custom_minimum_size = ROW
	b.size = ROW
	add_child(b)
	# The inherited theme can enlarge a Button when it enters the tree.
	b.set_deferred("size", ROW)
	buttons.append(b)
	if i > 0:
		var prev: Button = buttons[i - 1]
		prev.focus_neighbor_bottom = prev.get_path_to(b)
		b.focus_neighbor_top = b.get_path_to(prev)
	var first: Button = buttons[0]
	first.focus_neighbor_top = first.get_path_to(b)
	b.focus_neighbor_bottom = b.get_path_to(first)
	for k in buttons.size():
		(buttons[k] as Button).position = Vector2(LEFT, _top() + k * GAP)


func _top() -> float:
	return roundf(MID_Y - buttons.size() * GAP * 0.5)


func _process(delta: float) -> void:
	var reduced := main != null and bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	if not reduced:
		_t += delta
	var focus := get_viewport().gui_get_focus_owner()
	if focus in buttons:
		var target := Rect2((focus as Control).position, (focus as Control).size)
		if reduced or _hl.size == Vector2.ZERO:
			_hl = target
		else:
			_hl = Rect2(_hl.position.lerp(target.position, minf(1.0, delta * 16.0)), target.size)
			if _hl.position.distance_to(target.position) <= 1.0:
				_hl = target
	# The visible highlight need not move while an overlay owns focus.
	queue_redraw()


func _draw() -> void:
	if bg != null:
		draw_texture_rect(bg, Rect2(0, 0, 640, 360), false)
	# This left-hand matte is independent of the pixel art.
	draw_rect(Rect2(18, 18, 290, 96), Color("0b1428ab"))
	OPENING.pixel_label(self, Vector2(31, 75), "HUMANMON", 48, Color("050a16"))
	OPENING.pixel_label(self, Vector2(29, 70), "HUMANMON", 48, OPENING.GOLD)
	OPENING.pixel_label(self, Vector2(32, 91), "A HERO IN EVERY STONE", 12, OPENING.ICE)
	OPENING.stone_line(self, Vector2(32, 101), 15.0)
	for i in 12:
		var seed_x := fmod(absf(sin(float(i) * 7.31) * 9137.0), 1.0)
		var x := 309.0 + seed_x * 309.0
		var y := 300.0 - fmod(_t * (3.0 + i % 3) + float(i * 23), 215.0)
		var a := 0.18 * (0.5 + 0.5 * sin(_t * 2.0 + i))
		draw_rect(Rect2(Vector2(roundf(x), roundf(y)), Vector2(1, 1)), Color(1.0, 0.9, 0.6, a))
	if buttons.is_empty():
		return
	var plate := Rect2(LEFT - 10, _top() - 10, ROW.x + 20, buttons.size() * GAP + 18)
	OPENING.draw_plate(self, plate)
	var focus := get_viewport().gui_get_focus_owner()
	if _hl.size != Vector2.ZERO:
		draw_rect(_hl, OPENING.SELECTION)
		draw_rect(_hl, OPENING.GOLD, false, 1.0)
		draw_rect(Rect2(_hl.position + Vector2(1, 1), Vector2(3, _hl.size.y - 2)), OPENING.ICE)
	for raw_btn in buttons:
		var btn: Button = raw_btn
		var selected := btn == focus
		# Use an integer multiplier of the asset's baked 12px grid.
		OPENING.pixel_label(self, btn.position + Vector2(11, 17), btn.text, 12, OPENING.GOLD if selected else OPENING.TEXT, selected)
		if selected:
			OPENING.pixel_label(self, btn.position + Vector2(218, 17), ">", 12, OPENING.ICE)
	OPENING.pixel_label(self, Vector2(32, 346), "UP / DOWN  CHOOSE     ENTER  SELECT", 12, OPENING.ICE, false)

func _add_save_notice() -> void:
	var panel := Panel.new()
	panel.position = Vector2(324, 256)
	panel.size = Vector2(296, 79)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", OPENING.panel_style(OPENING.PLATE, OPENING.EDGE))
	add_child(panel)
	panel.add_child(OPENING.centered_label("SAVE NOTICE", Rect2(8, 6, 280, 19), 12, OPENING.GOLD))
	var text := GoldDialog.label(warning, Rect2(11, 25, 274, 46), 11, OPENING.TEXT)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(text)
