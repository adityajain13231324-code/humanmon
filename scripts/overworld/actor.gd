class_name Actor
extends Node2D
## Someone standing on the overworld grid: the player, a townsperson or a Blot.
## The node's position is the person's feet (bottom middle of their tile), so y-sorting works.
## People sheets: 3 columns (stand, step A, step B) x 4 rows (down, up, left, right), 32x48 frames.
## Blot sheet: 2 wobble frames of 32x32.

const T := 32
const ROWS := {"down": 0, "up": 1, "left": 2, "right": 3}
const GRASS_FRONT := preload("res://assets/overworld/grass_front.png")

var cell := Vector2i.ZERO
var facing := "down"
var moving := false
var kind := "person"        # person | blot
var actor_id := ""
var data: Dictionary = {}   # the map entry (npc or blot)
var home := Vector2i.ZERO
var map: TownMap
var sprite: Sprite2D
var _grass: Sprite2D
var _step_toggle := false
var _wobble := 0.0
var _emote: Control


func setup(tex: Texture2D, kind_: String, c: Vector2i, f: String, map_: TownMap) -> void:
	kind = kind_
	map = map_
	sprite = Sprite2D.new()
	sprite.texture = tex
	if kind == "person":
		sprite.hframes = 3
		sprite.vframes = 4
		sprite.offset = Vector2(0, -22)
	else:
		sprite.hframes = 2
		sprite.vframes = 1
		sprite.offset = Vector2(0, -14)
	add_child(sprite)
	_grass = Sprite2D.new()
	_grass.texture = GRASS_FRONT
	_grass.centered = false
	_grass.position = Vector2(-16, -30)
	_grass.visible = false
	add_child(_grass)
	home = c
	place(c)
	face(f)


static func feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + 16, c.y * T + 30)


func place(c: Vector2i) -> void:
	cell = c
	position = feet(c)
	_update_grass()


func face(f: String) -> void:
	if not ROWS.has(f):
		return
	facing = f
	if kind == "person":
		sprite.frame = ROWS[f] * 3


## Walks one tile. The cell is taken at the start so nobody else can step into it.
func step(dir: String, dur: float) -> void:
	face(dir)
	var to: Vector2i = cell + TownMap.DIRS[dir]
	cell = to
	moving = true
	if map != null and not map.is_tall_grass(to):
		_grass.visible = false
	if kind == "person":
		_step_toggle = not _step_toggle
		var row: int = ROWS[dir]
		sprite.frame = row * 3 + (1 if _step_toggle else 2)
		get_tree().create_timer(dur * 0.5).timeout.connect(func():
			if is_instance_valid(sprite) and facing == dir:
				sprite.frame = row * 3)
	var tw := create_tween()
	tw.tween_property(self, "position", feet(to), dur)
	await tw.finished
	moving = false
	_update_grass()


func _update_grass() -> void:
	if _grass != null:
		_grass.visible = map != null and map.is_tall_grass(cell)


func _process(delta: float) -> void:
	if kind == "blot":
		_wobble += delta
		sprite.frame = int(_wobble / 0.35) % 2


## A little "!" bubble above the head (FireRed's surprise mark).
func show_emote(txt := "!", seconds := 0.7) -> void:
	if _emote != null and is_instance_valid(_emote):
		_emote.queue_free()
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("f8f8f8")
	st.border_color = Color("343444")
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	st.content_margin_left = 5
	st.content_margin_right = 5
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("d83838"))
	p.add_child(l)
	p.position = Vector2(-9, -78 if kind == "person" else -58)
	add_child(p)
	_emote = p
	var tw := create_tween()
	p.scale = Vector2(0.3, 0.3)
	tw.tween_property(p, "scale", Vector2.ONE, 0.12)
	await get_tree().create_timer(seconds).timeout
	if is_instance_valid(p):
		p.queue_free()
