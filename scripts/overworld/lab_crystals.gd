class_name LabCrystals
extends Node2D
## Professor Hale's stone table (data/maps/lab_crystals.json, made by tools/make_lab_crystals.py).
## The three starter crystals are part of the lab picture. Each lit one breathes a soft glow in its Stone's colour.
## Once you have chosen your starter, that crystal has gone dark (its light went into your gauntlet): a dark copy
## lies over it and it no longer glows. Looks only.

const DATA := "res://data/maps/lab_crystals.json"

var story: Dictionary
var _info: Dictionary = {}
var _dark: Dictionary = {}     # stone -> Sprite2D
var _t := 0.0
var _starter_stone := ""
var reduced := false


static func mount(world: Node2D, under: Node, map_id: String, story_: Dictionary, starter_stone: String) -> LabCrystals:
	if not FileAccess.file_exists(DATA):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not d is Dictionary or str((d as Dictionary).get("map", "")) != map_id:
		return null
	var lc := LabCrystals.new()
	lc.name = "LabCrystals"
	lc.story = story_
	lc._info = (d as Dictionary).get("crystals", {})
	world.add_child(lc)
	world.move_child(lc, under.get_index())
	lc.refresh(starter_stone)
	return lc


## Shows the chosen crystal dark ("" = none chosen yet).
func refresh(starter_stone: String) -> void:
	_starter_stone = starter_stone
	for stone: String in _info:
		var c: Dictionary = _info[stone]
		var want := stone == starter_stone
		if want and not _dark.has(stone) and ResourceLoader.exists(str(c.get("dark", ""))):
			var s := Sprite2D.new()
			s.texture = load(str(c["dark"]))
			s.centered = false
			s.position = Vector2(float(c["x"]), float(c["y"]))
			add_child(s)
			_dark[stone] = s
		elif not want and _dark.has(stone):
			(_dark[stone] as Sprite2D).queue_free()
			_dark.erase(stone)
	queue_redraw()


func is_dark(stone: String) -> bool:
	return _dark.has(stone)


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for stone: String in _info:
		if stone == _starter_stone:
			continue
		var c: Dictionary = _info[stone]
		var g: Array = c.get("glow", [0, 0])
		var at := Vector2(float(g[0]), float(g[1]))
		var phase := float(hash(stone) % 100) / 100.0 * TAU
		var pulse := 0.5 if reduced else 0.5 + 0.5 * sin(_t * 2.2 + phase)
		var col := Stones.color(stone)
		# stepped rings, not a smooth blur, to stay pixel-like
		for i in 4:
			var r := 15.0 - i * 3.0
			draw_circle(at, r, Color(col.r, col.g, col.b, (0.035 + 0.03 * pulse) * (i + 1)))
