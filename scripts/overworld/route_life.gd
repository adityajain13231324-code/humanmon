extends Node2D
## Authored, noninteractive scenery. Unlike actors, none of these sprites
## enter the occupancy grid, wild encounter rolls, or save state.

const ART := "res://assets/overworld/route_life/"
const VISTA := ART + "opt10_scenic_title_overlook.png"
const PLACEMENTS := "res://data/story/route_life_placements.json"
const SHEETS := {
	"monarch": {"file": "anim_monarch_butterfly_16x16_4f.png", "frames": 4, "fps": 6.0, "when": "day", "drift": Vector2(3, 2)},
	"morpho": {"file": "anim_blue_morpho_butterfly_16x16_4f.png", "frames": 4, "fps": 6.0, "when": "day", "drift": Vector2(3, 2)},
	"fireflies": {"file": "anim_fireflies_16x16_6f.png", "frames": 6, "fps": 4.0, "when": "night", "drift": Vector2(2, 3)},
	"robin": {"file": "anim_hopping_songbird_24x24_6f.png", "frames": 6, "fps": 7.0, "when": "day", "feet": 21, "rest": 2.1},
	"koi": {"file": "anim_river_koi_32x32_6f.png", "frames": 6, "fps": 6.0, "terrain": "~"},
	"cat": {"file": "anim_sleeping_cat_32x32_4f.png", "frames": 4, "fps": 2.0, "feet": 28},
	"campfire": {"file": "anim_campfire_flame_32x32_6f.png", "frames": 6, "fps": 8.0, "feet": 29},
	"wheel": {"file": "kogane_wheel_tread.png", "frames": 12, "fps": 8.0},
	"banner": {"file": "anim_koi_banner_wave_32x48_4f.png", "frames": 4, "fps": 4.0, "feet": 45},
	"petals": {"file": "anim_sakura_petals_24x24_6f.png", "frames": 6, "fps": 4.0, "when": "dry", "drift": Vector2(3, 3)},
	"shrooms": {"file": "anim_glowing_cave_shrooms_24x24_6f.png", "frames": 6, "fps": 2.5, "feet": 21},
}

var _details: Array[Dictionary] = []
var _main: Node
var _story: Dictionary
var _elapsed := 0.0


static func mount(world: Node2D, actors: Node2D, map: TownMap, main: Node, story: Dictionary) -> void:
	if not FileAccess.file_exists(PLACEMENTS):
		return
	var all_spots: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLACEMENTS))
	if not all_spots is Dictionary:
		return
	var spots: Array = all_spots.get(map.id, [])
	if spots.is_empty():
		return
	var layer = new()
	layer.name = "RouteLife"
	world.add_child(layer)
	world.move_child(layer, actors.get_index())
	layer._main = main
	layer._story = story
	for spot: Dictionary in spots:
		layer._place(actors, map, spot)
	if layer._details.is_empty():
		layer.queue_free()
		return
	layer._process(0.0)


func _place(actors: Node2D, map: TownMap, spot: Dictionary) -> void:
	var kind := str(spot.get("kind", ""))
	if not SHEETS.has(kind):
		return
	var cell := Vector2i(int(spot.get("x", -1)), int(spot.get("y", -1)))
	if not map.in_bounds(cell) or not map.warp_at(cell).is_empty() or not map.sign_at(cell).is_empty() or not map.door_at(cell).is_empty():
		return
	if bool(spot.get("blocked", false)) and not map.is_blocked(cell):
		return
	var spec: Dictionary = SHEETS[kind]
	var terrain := str(spec.get("terrain", "") if not spot.has("terrain") else spot["terrain"])
	if terrain != "" and map.terrain_at(cell) != terrain:
		return
	var tex := load(ART + str(spec["file"])) as Texture2D
	if tex == null:
		return
	var detail := Sprite2D.new()
	detail.name = "%s_%d_%d" % [kind, cell.x, cell.y]
	detail.texture = tex
	detail.hframes = int(spec["frames"])
	detail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var base := (Vector2(cell) + Vector2(0.5, 0.5)) * map.tile
	if spec.has("feet"):
		actors.add_child(detail)
		base.y += map.tile * 0.5 - 2.0
		detail.offset.y = float(tex.get_height()) * 0.5 - float(spec["feet"])
	else:
		add_child(detail)
	base += Vector2(float(spot.get("dx", 0)), float(spot.get("dy", 0)))
	detail.position = base.round()
	detail.flip_h = bool(spot.get("flip", false))
	var strength := clampf(float(spot.get("alpha", 1.0)), 0.0, 1.0)
	_details.append({
		"node": detail, "spec": spec, "base": detail.position,
		"phase": fmod(float(13 * cell.x + 19 * cell.y) * 0.183, 13.0), "strength": strength,
	})


func _process(delta: float) -> void:
	_elapsed += delta
	var settings: Dictionary = _main.get("settings")
	var reduced := bool(settings.get("reduced_motion", false)) or bool(settings.get("low_effects", false))
	var night := WorldTime.night_amount(WorldTime.now(_story, settings))
	var weather := WorldTime.weather(_story, settings)
	var dry := weather != "rain" and weather != "storm"
	for item: Dictionary in _details:
		var spec: Dictionary = item["spec"]
		var sprite: Sprite2D = item["node"]
		var mode := str(spec.get("when", ""))
		var strength: float = item["strength"]
		match mode:
			"night":
				strength *= smoothstep(0.53, 0.88, night) if dry else 0.0
			"day":
				strength *= 1.0 - smoothstep(0.25, 0.55, night) if dry else 0.0
			"dry":
				strength *= (1.0 - 0.5 * night) if dry else 0.0
		var drift: Vector2 = spec.get("drift", Vector2.ZERO)
		sprite.visible = strength > 0.01 and (not reduced or drift == Vector2.ZERO)
		if not sprite.visible:
			continue
		sprite.modulate.a = strength
		var base: Vector2 = item["base"]
		if reduced:
			sprite.frame = 0
			sprite.position = base
			continue
		var t: float = _elapsed + float(item["phase"])
		var fps: float = spec["fps"]
		var frames: int = spec["frames"]
		var loop := fmod(t, float(frames) / fps + float(spec.get("rest", 0.0)))
		sprite.frame = 0 if loop * fps >= frames else int(loop * fps)
		if drift != Vector2.ZERO:
			sprite.position = (base + drift * Vector2(sin(t * 1.2), cos(t * 1.62))).round()


static func show_vista(host: Control) -> RidgeVista:
	var vista := RidgeVista.new()
	host.add_child(vista)
	return vista


class RidgeVista extends Control:
	signal dismissed

	var _closing := false

	func _ready() -> void:
		name = "WindlineVista"
		z_index = 50
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var backing := ColorRect.new()
		backing.color = Color("101821")
		add_child(backing)
		backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var panorama := TextureRect.new()
		panorama.texture = load(VISTA) as Texture2D
		panorama.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		panorama.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panorama.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		panorama.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panorama)
		panorama.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var footer := HBoxContainer.new()
		footer.add_theme_constant_override("separation", 12)
		var caption := Label.new()
		caption.text = "WINDLINE RIDGE"
		caption.add_theme_font_size_override("font_size", 16)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.add_child(caption)
		var back := Button.new()
		back.text = "Back to the trail"
		back.custom_minimum_size = Vector2(120, 32)
		back.pressed.connect(_close)
		footer.add_child(back)
		var inset := MarginContainer.new()
		inset.add_theme_constant_override("margin_left", 14)
		inset.add_theme_constant_override("margin_right", 14)
		inset.add_theme_constant_override("margin_top", 6)
		inset.add_theme_constant_override("margin_bottom", 6)
		inset.add_child(footer)
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.055, 0.075, 0.10, 0.91)
		panel.add_theme_stylebox_override("panel", style)
		panel.add_child(inset)
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.offset_top = -44.0
		panel.offset_bottom = 0.0
		back.grab_focus.call_deferred()

	func _input(event: InputEvent) -> void:
		if not event.is_echo() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
			get_viewport().set_input_as_handled()
			_close()

	func _close() -> void:
		if _closing:
			return
		_closing = true
		queue_free()
		dismissed.emit()
