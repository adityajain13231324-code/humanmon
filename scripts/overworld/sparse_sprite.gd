class_name SparseSprite
extends Node2D
## A big map picture that is mostly see-through (the roofs and treetops drawn over people, the night
## lights) drawn the cheap way: only the parts that have something in them.
##
## A Sprite2D makes the graphics card blend every pixel of the picture on screen, empty ones too. Kogane's
## roof picture is about two-thirds empty, so on a phone or a high-resolution screen that is a lot of work
## for nothing. This cuts the picture into 64-pixel squares once, keeps the rows of squares that have any
## pixel in them, and draws just those, all in one draw call. The picture looks exactly the same: the
## skipped squares are fully transparent, so drawing them never changed a pixel.
## Placed like a Sprite2D with centered = false (top-left corner at the node's position).

const CELL := 64

static var _runs_cache: Dictionary = {}   # picture path -> Array of Rect2 (worked out once per game)

var texture: Texture2D
var _runs: Array = []


static func make(tex: Texture2D) -> SparseSprite:
	var s := SparseSprite.new()
	s.texture = tex
	s._runs = runs_for(tex)
	return s


## The parts of the picture worth drawing: runs of 64x64 squares, left to right, with any visible pixel.
static func runs_for(tex: Texture2D) -> Array:
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_rid())
	if _runs_cache.has(key):
		return _runs_cache[key]
	var size := Vector2i(tex.get_size())
	var out: Array = []
	var img := tex.get_image()
	if img == null or img.is_empty():
		out.append(Rect2(Vector2.ZERO, Vector2(size)))   # could not look inside: draw all of it
	else:
		if img.is_compressed():
			img.decompress()
		for y in range(0, size.y, CELL):
			var h := mini(CELL, size.y - y)
			var start := -1
			for x in range(0, size.x + CELL, CELL):
				var used := false
				if x < size.x:
					used = not img.get_region(Rect2i(x, y, mini(CELL, size.x - x), h)).is_invisible()
				if used and start < 0:
					start = x
				elif not used and start >= 0:
					out.append(Rect2(start, y, mini(x, size.x) - start, h))
					start = -1
	_runs_cache[key] = out
	return out


func _draw() -> void:
	if texture == null:
		return
	for r: Rect2 in _runs:
		draw_texture_rect_region(texture, r, r)
