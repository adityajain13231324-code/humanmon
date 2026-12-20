extends Node2D
## Hopewell's western fork is a small procedural overlay, aligned to the
## existing pixel art. The other town layers and all of their props stay intact.
const CLEAR := Rect2i(0, 896, 93, 124)
const SIGN_CELL := Vector2i(2, 28)
const SIGN_HIT := Rect2(54, 895, 54, 29)
const GRASS := Color("82d458")
const DIRT := Color("ebd19b")
const EDGE := Color("9a6e45")
const TEXT := Color("ffeac0")
var source: Texture2D
var show_hint := false:
	set(value):
		if show_hint != value:
			show_hint = value
			queue_redraw()


func _draw() -> void:
	# This removes only the two old border trees at the mouth of the new path.
	draw_rect(Rect2(CLEAR), GRASS)
	# Erase the removed tree's low shadow without clipping the next pine tip.
	draw_rect(Rect2(0, 1020, 27, 5), GRASS)
	draw_rect(Rect2(37, 1020, 26, 5), GRASS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7320
	for i in 83:
		var x := rng.randi_range(2, 89)
		var y := rng.randi_range(897, 1017)
		if y < 926 or y > 993:
			draw_rect(Rect2(x, y, 2 if i % 4 == 0 else 1, 1), Color("6bbb4e") if i % 3 else Color("a7e575"))
	# Borrow the town's own path art, flush with the map edge and the original
	# boulevard. The rounded lip on the east preserves the vertical road.
	draw_texture_rect_region(source, Rect2(0, 927, 96, 66), Rect2(352, 927, 96, 66))
	draw_rect(Rect2(93, 935, 14, 51), DIRT)
	draw_rect(Rect2(93, 931, 9, 4), Color("d8b47c"))
	draw_rect(Rect2(93, 986, 9, 4), Color("c99b63"))
	for pos in [Vector2(95, 944), Vector2(103, 961), Vector2(99, 978)]:
		draw_rect(Rect2(pos, Vector2(2, 1)), EDGE)
	# Young trees and low ground details flank the opening, never on the path.
	_sapling(Vector2(23, 920))
	_sapling(Vector2(43, 1015))
	for pos in [Vector2(67, 920), Vector2(13, 1005), Vector2(76, 1004), Vector2(86, 1014)]:
		_flowers(pos)
	for pos in [Vector2(28, 927), Vector2(17, 993), Vector2(63, 993), Vector2(85, 999)]:
		draw_rect(Rect2(pos + Vector2(1, 2), Vector2(5, 2)), Color("609542"))
		draw_rect(Rect2(pos, Vector2(5, 2)), Color("829489"))
		draw_rect(Rect2(pos + Vector2(1, 0), Vector2(3, 1)), Color("c9cbb3"))
	# Painted sign, with a high-contrast arrow and real board lettering.
	draw_rect(Rect2(78, 903, 4, 19), Color("63452d"))
	draw_rect(Rect2(79, 907, 2, 14), Color("b07b45"))
	draw_rect(Rect2(54, 895, 54, 16), Color("473323"))
	draw_rect(Rect2(55, 896, 52, 13), Color("a7703d"))
	draw_rect(Rect2(55, 896, 52, 2), Color("d9ac65"))
	_arrow(Vector2(61, 902), TEXT)
	draw_string(ThemeDB.fallback_font, Vector2(69, 906), "WEST TRAIL", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, TEXT)
	if show_hint:
		draw_rect(Rect2(44, 873, 76, 15), Color("162031"))
		draw_rect(Rect2(44, 873, 76, 15), Color("efc175"), false)
		draw_string(ThemeDB.fallback_font, Vector2(44, 883), "%s  Read" % KeyBindings.hint("ui_accept"), HORIZONTAL_ALIGNMENT_CENTER, 76, 9, TEXT)


func _sapling(feet: Vector2) -> void:
	draw_rect(Rect2(feet + Vector2(-9, -2), Vector2(20, 4)), Color("69ac4b"))
	draw_rect(Rect2(feet - Vector2(2, 9), Vector2(4, 10)), Color("664435"))
	for i in 3:
		var y := feet.y - 26.0 + i * 6.0
		var w := 5.0 + i * 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(feet.x, y), Vector2(feet.x - w, y + 10), Vector2(feet.x + w, y + 10)]), Color("37613b"))
		draw_colored_polygon(PackedVector2Array([Vector2(feet.x, y + 1), Vector2(feet.x - w + 1, y + 8), Vector2(feet.x + w - 1, y + 8)]), Color("62994c"))
		draw_rect(Rect2(feet.x - w + 3, y + 6, w, 1), Color("8ac269"))


func _flowers(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 4)), Color("4d8e40"))
	draw_rect(Rect2(p, Vector2(3, 2)), Color("f6e1a6"))
	draw_rect(Rect2(p + Vector2(7, 2), Vector2(2, 2)), Color("e99c7d"))


func _arrow(p: Vector2, color: Color) -> void:
	draw_rect(Rect2(p + Vector2(-1, -1), Vector2(6, 3)), color)
	draw_rect(Rect2(p + Vector2(0, -2), Vector2(2, 5)), color)
	draw_rect(Rect2(p + Vector2(-2, 0), Vector2(1, 1)), color)


## Keep the original alpha overlay everywhere except the two removed canopies.
static func mount_foreground(parent: Node2D, texture: Texture2D) -> void:
	var regions := [
		Rect2(0, 0, texture.get_width(), CLEAR.position.y),
		Rect2(0, CLEAR.end.y, texture.get_width(), texture.get_height() - CLEAR.end.y),
		Rect2(CLEAR.end.x, CLEAR.position.y, texture.get_width() - CLEAR.end.x, CLEAR.size.y),
	]
	for region in regions:
		var canopy := Sprite2D.new()
		canopy.texture = texture
		canopy.centered = false
		canopy.region_enabled = true
		canopy.region_rect = region
		canopy.position = region.position
		parent.add_child(canopy)
