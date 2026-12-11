class_name HeroIcon
extends RefCounted
## Two adjacent 40×40 poses, with a navy silhouette if the portrait is unavailable.

const SIZE := 40
const PATH := "res://assets/ui/hero_icons/%s.png"
static var _icons := {}
static var _fallback: Texture2D


static func texture(id: String) -> Texture2D:
	if not _icons.has(id):
		var icon := load(PATH % id) as Texture2D if ResourceLoader.exists(PATH % id) else null
		_icons[id] = icon if icon != null and icon.get_size() == Vector2(80, 40) else _silhouette()
	return _icons[id]


static func draw(ci: CanvasItem, at: Vector2, id: String, bounced := false) -> void:
	var frame := Rect2(SIZE if bounced else 0, 0, SIZE, SIZE)
	ci.draw_texture_rect_region(texture(id), Rect2(at.round(), frame.size), frame)


static func _silhouette() -> Texture2D:
	if _fallback == null:
		var image := Image.create(SIZE * 2, SIZE, false, Image.FORMAT_RGBA8)
		for f in 2:
			var start := Vector2i(SIZE * f, -f)
			var dark := Color("343653")
			var light := Color("8284aa")
			image.fill_rect(Rect2i(start + Vector2i(14, 8), Vector2i(12, 12)), dark)
			image.fill_rect(Rect2i(start + Vector2i(10, 20), Vector2i(20, 12)), dark)
			image.fill_rect(Rect2i(start + Vector2i(16, 10), Vector2i(8, 9)), light)
			image.fill_rect(Rect2i(start + Vector2i(12, 22), Vector2i(16, 8)), light)
		_fallback = ImageTexture.create_from_image(image)
	return _fallback
