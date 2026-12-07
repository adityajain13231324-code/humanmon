extends Node2D
## Trail marks connect the two stretches of dirt, and boards sit on the sign tiles.

const TEXT := Color("fff0c6")
var map: TownMap


func _draw() -> void:
	for i in 9:
		var p := Vector2(766 + [0, -8, 6][i % 3], 375 + i * 33)
		draw_rect(Rect2(p, Vector2(15, 5)), Color("7f864e"))
		draw_rect(Rect2(p + Vector2(2, -2), Vector2(11, 5)), Color("b5a875"))
		draw_rect(Rect2(p + Vector2(4, -1), Vector2(6, 1)), Color("d5c393"))
		draw_rect(Rect2(p + Vector2(-5 if i % 2 == 0 else 17, 5), Vector2(4, 3)), Color("a79b6d"))
	for sign_data: Dictionary in map.signs:
		if sign_data.has("board"):
			var cell: Array = sign_data["cells"][0]
			var offset: Array = sign_data.get("board_offset", [0, 0])
			var center := (Vector2(cell[0], cell[1]) + Vector2(0.5, 0.5)) * map.tile
			_board(center + Vector2(offset[0], offset[1]), sign_data["board"])


func _board(center: Vector2, lines: Array) -> void:
	var font := ThemeDB.fallback_font
	var width := 58.0
	for line: String in lines:
		width = maxf(width, ceilf(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 14.0)
	var height := maxf(27.0, float(lines.size()) * 14.0 + 6.0)
	var board := Rect2((center - Vector2(width * 0.5, height - 11.0)).floor(), Vector2(width, height))
	draw_rect(Rect2(center.x - 5, center.y + 5, 11, 20), Color("483522"))
	draw_rect(Rect2(center.x - 3, center.y + 6, 4, 17), Color("a87b48"))
	draw_rect(board, Color("443021"))
	draw_rect(board.grow(-2), Color("795138"))
	draw_rect(Rect2(board.position + Vector2(2, 2), Vector2(width - 4, 2)), Color("ca9b5d"))
	for i in lines.size():
		var baseline := board.position + Vector2(2, (18 if lines.size() == 1 else 14) + 14 * i)
		draw_string(font, baseline, lines[i], HORIZONTAL_ALIGNMENT_CENTER, width - 4, 12, TEXT)
