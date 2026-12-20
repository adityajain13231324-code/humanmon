class_name Actor
extends Node2D
## Someone standing on the overworld grid: the player, a townsperson or a Blot.
## The node's position is the person's feet (bottom middle of their tile), so y-sorting works.
## People sheets: 3 columns (stand, step A, step B) x 4 rows (down, up, left, right), 32x48 frames.
## Blot sheet: 2 wobble frames of 32x32.
## Wild Humanmon ("wild"): its battle sheet (6 x 4 frames, idle row), shrunk to about person size, with a
## soft glow in its Stone's colour so it stands out in the grass.

const T := 32
const ROWS := {"down": 0, "up": 1, "left": 2, "right": 3}
const GRASS_FRONT := preload("res://assets/overworld/grass_front.png")

var cell := Vector2i.ZERO
var facing := "down"
var moving := false
var kind := "person"        # person | blot | wild | hero (a map person drawn with their battle sheet)
var glow := Color.WHITE     # wild: its Stone's colour
## Drawn from a 3 x 4 walking sheet (people, and wild heroes that have a map sheet of their own).
var walker := false
var _t := 0.0
var actor_id := ""
var data: Dictionary = {}   # the map entry (npc or blot)
var between := false        # stands between its tile and the one to its right (drawn half a tile over; both are its)
var home := Vector2i.ZERO
var map: TownMap
var sprite: Sprite2D
var _grass: Sprite2D
var _step_toggle := false
var _wobble := 0.0
var _emote: CanvasItem


func setup(tex: Texture2D, kind_: String, c: Vector2i, f: String, map_: TownMap) -> void:
	kind = kind_
	map = map_
	sprite = Sprite2D.new()
	sprite.texture = tex
	# A wild hero with a 96 x 192 map sheet walks like a person (and still glows); others show their battle sheet.
	walker = kind == "person" or (kind == "wild" and tex != null and tex.get_width() == 96 and tex.get_height() == 192)
	if walker:
		sprite.hframes = 3
		sprite.vframes = 4
		sprite.offset = Vector2(0, -22)
	elif kind == "wild" or kind == "hero":   # a hero standing on the map: their battle sheet's idle row
		sprite.hframes = 6
		sprite.vframes = 4
		var fpx := float(tex.get_width()) / 6.0
		sprite.scale = Vector2.ONE * (60.0 / fpx)
		sprite.offset = Vector2(0, -fpx * 0.5 + fpx * 0.05)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if fpx > 64 else CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		sprite.hframes = 2
		sprite.vframes = 1
		sprite.offset = Vector2(0, -14)
	add_child(sprite)
	_grass = Sprite2D.new()
	_grass.texture = GRASS_FRONT
	if map_ != null and map_.grass_front != "" and ResourceLoader.exists(map_.grass_front, "Texture2D"):
		_grass.texture = load(map_.grass_front)
	_grass.centered = false
	_grass.position = Vector2(-16, -30)
	_grass.visible = false
	add_child(_grass)
	home = c
	place(c)
	face(f)


## True when this actor stands on `c` (the second tile too, for one standing between two).
func covers(c: Vector2i) -> bool:
	return c == cell or (between and c == cell + Vector2i.RIGHT)


static func feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + 16, c.y * T + 30)


func place(c: Vector2i) -> void:
	cell = c
	position = feet(c) + (Vector2(T * 0.5, 0) if between else Vector2.ZERO)
	if frame_walk:
		_end_walk()
	_update_grass()


func face(f: String) -> void:
	if not ROWS.has(f):
		return
	facing = f
	if walker:
		sprite.frame = ROWS[f] * 3
	elif (kind == "wild" or kind == "hero") and not walker and (f == "left" or f == "right"):
		sprite.flip_h = f == "left"   # battle sheets face right


# ---------------------------------------------------------------- walking (FireRed style)
# Everyone walks in fixed game ticks of 1/60 s, like the GBA: a tile is 16 ticks walking (2 px a tick) and 8 running
# (4 px a tick), so steps are always whole, even pixels. The leg is out for the first half of each tile and the
# person stands for the second half; the next tile uses the other leg (left leg, stand, right leg, stand).
const TICK := 1.0 / 60.0
const MAX_FRAME_TICKS := 6    # cover ordinary low frame rates, but drop time from long hitches

signal step_done

var _walk_from := Vector2.ZERO
var _walk_to := Vector2.ZERO
var _walk_tick := 0
var _walk_ticks := 16
var _walk_row := 0
var _self_walk := false     # step(): this actor drives its own walk in _process (townspeople, Blots, wilds)
var _tick_acc := 0.0
var _carry := 0.0           # time left over when a self-walked tile ended, so the next step() starts without a hitch
var _carry_frame := -1      # ...but only when that next step starts in the same frame
var frame_walk := false     # true while a tile walk is in progress
var _rustle_tw: Tween
var hopping := false        # true during a ledge hop (two tiles, in an arc, with a shadow on the ground)
const HOP_HEIGHT := 14.0


## Turns elapsed time into fixed movement ticks while bounding catch-up after an extreme hitch.
## Keep only the fractional leftover, so ordinary slow frames do not change walking speed.
static func take_ticks(acc: float) -> Vector2:
	var bounded := minf(acc, MAX_FRAME_TICKS * TICK)
	var n := clampi(int(floor(bounded / TICK + 0.25)), 0, MAX_FRAME_TICKS)
	return Vector2(n, bounded - n * TICK)


## Walks one tile on its own and waits until it arrives. The cell is taken at the start so nobody else can step
## into it.
func step(dir: String, ticks: int) -> void:
	begin_step(dir, ticks)
	_self_walk = true
	_tick_acc = _carry if _carry_frame == Engine.get_process_frames() else 0.0
	await step_done


## Starts walking one tile (the screen then calls advance_ticks() every frame for the player).
func begin_step(dir: String, ticks: int) -> void:
	face(dir)
	var to: Vector2i = cell + TownMap.DIRS[dir]
	cell = to
	moving = true
	if map != null and not map.is_tall_grass(to) and _grass != null:
		_grass.visible = false
	_walk_from = feet(to - TownMap.DIRS[dir])
	_walk_to = feet(to)
	_walk_tick = 0
	_walk_ticks = maxi(1, ticks)
	_walk_row = int(ROWS.get(dir, 0))
	frame_walk = true
	if walker:
		_step_toggle = not _step_toggle
		sprite.frame = _walk_row * 3 + (1 if _step_toggle else 2)


## Hops over a one-way ledge: lands two tiles away (the ledge tile itself is never stood on).
func begin_hop(dir: String, ticks: int) -> void:
	face(dir)
	var from := cell
	cell = from + TownMap.DIRS[dir] * 2
	moving = true
	hopping = true
	if _grass != null:
		_grass.visible = false
	_walk_from = feet(from)
	_walk_to = feet(cell)
	_walk_tick = 0
	_walk_ticks = maxi(1, ticks)
	_walk_row = int(ROWS.get(dir, 0))
	frame_walk = true
	if walker:
		_step_toggle = not _step_toggle
		sprite.frame = _walk_row * 3 + (1 if _step_toggle else 2)
	queue_redraw()


## Moves the walk on by n ticks. Returns the ticks left over once the tile is reached (to start the next tile
## with, so holding a direction never pauses), or -1 while still walking.
func advance_ticks(n: int) -> int:
	_walk_tick += n
	var k := minf(float(_walk_tick) / float(_walk_ticks), 1.0)
	position = _walk_from.lerp(_walk_to, k).round()
	if hopping:
		sprite.position.y = -roundf(sin(PI * k) * HOP_HEIGHT)
		queue_redraw()
	if walker and _walk_tick * 2 >= _walk_ticks:
		sprite.frame = _walk_row * 3
	if _walk_tick < _walk_ticks:
		return -1
	var left := _walk_tick - _walk_ticks
	if _self_walk:
		_carry = _tick_acc + float(left) * TICK
		_carry_frame = Engine.get_process_frames()
	_end_walk()
	return left


## Draws a walking actor part of the way to its next tick (frac 0..1). Only the picture moves; the cell, the
## tick count and every rule stay exactly where advance_ticks() left them.
func show_between(frac: float) -> void:
	if not frame_walk or hopping:
		return
	var k := minf((float(_walk_tick) + clampf(frac, 0.0, 1.0)) / float(_walk_ticks), 1.0)
	position = _walk_from.lerp(_walk_to, k).round()


func _end_walk() -> void:
	moving = false
	frame_walk = false
	if hopping:
		hopping = false
		sprite.position.y = 0.0
		queue_redraw()
	_update_grass()
	_rustle()
	if _self_walk:
		_self_walk = false
		step_done.emit()


func _update_grass() -> void:
	if _grass != null:
		_grass.visible = map != null and map.is_tall_grass(cell)


## The grass in front of the legs shivers for a moment when someone steps into it (FireRed's rustle).
func _rustle() -> void:
	if _grass == null or not _grass.visible:
		return
	if _rustle_tw != null and _rustle_tw.is_valid():
		_rustle_tw.kill()
	_grass.position = Vector2(-16, -30)
	_rustle_tw = create_tween()
	for x in [-15.0, -17.0, -16.0]:
		_rustle_tw.tween_property(_grass, "position:x", x, 0.05)


func _process(delta: float) -> void:
	if _self_walk and frame_walk:
		_tick_acc += delta
		var t := take_ticks(_tick_acc)
		_tick_acc = t.y
		if t.x > 0:
			advance_ticks(int(t.x))
		if _self_walk and frame_walk:
			show_between(_tick_acc / TICK)   # glide between ticks on fast screens, like the player
	if kind == "blot":
		_wobble += delta
		sprite.frame = int(_wobble / 0.35) % 2
	elif kind == "wild" or kind == "hero":
		_t += delta
		if walker:
			queue_redraw()
			return
		sprite.frame = int(_t * 8.0) % 6
		queue_redraw()


func _draw() -> void:
	if hopping:
		# the shadow stays on the ground and shrinks a little at the top of the hop
		var lift := -sprite.position.y / HOP_HEIGHT
		draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 11.0 - 3.0 * lift, Color(0, 0, 0, 0.32))
		draw_set_transform(Vector2.ZERO)
	if kind != "wild" and kind != "hero":
		return
	# a shadow and a slow pulse of its Stone's colour under its feet (one draw call for all of it)
	var b := ShapeBatch.new()
	b.set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.35))
	b.circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.28))
	var p := 0.5 + 0.5 * sin(_t * 3.0)
	b.arc(Vector2.ZERO, 16.0 + p * 4.0, 0, TAU, 32, Color(glow, 0.55 - p * 0.35), 2.5)
	b.set_transform(Vector2.ZERO)
	# little sparkles rising around it
	for i in 3:
		var k := fmod(_t * 0.6 + i * 0.33, 1.0)
		var x := sin(_t * 2.0 + i * 2.1) * 14.0
		b.circle(Vector2(x, -8.0 - k * 50.0), 1.5, Color(glow.lightened(0.4), 0.8 * (1.0 - k)))
	b.flush(self)


## Speech-bubble emotes (owner's Gemini art in assets/ui/emotes/). "!" "?" "..." or a file name such as "heart".
const EMOTE_FILES := {"!": "exclaim", "?": "question", "...": "dots", "…": "dots"}


## A little bubble above the head (FireRed's surprise mark). Falls back to a drawn "!" box with no picture.
func show_emote(txt := "!", seconds := 0.7, lift := 0.0) -> void:
	if _emote != null and is_instance_valid(_emote):
		_emote.queue_free()
	var path := "res://assets/ui/emotes/%s.png" % str(EMOTE_FILES.get(txt, txt))
	if ResourceLoader.exists(path):
		var bubble := Sprite2D.new()
		bubble.texture = load(path)
		bubble.offset = Vector2(0, -12)   # the tail sits on the anchor point
		bubble.position = Vector2(2, (-44 if kind == "blot" else -62) - lift)
		add_child(bubble)
		_emote = bubble
		var pop := create_tween()
		bubble.scale = Vector2(0.3, 0.3)
		pop.tween_property(bubble, "scale", Vector2(1.15, 1.15), 0.1)
		pop.tween_property(bubble, "scale", Vector2.ONE, 0.08)
		await get_tree().create_timer(seconds).timeout
		if is_instance_valid(bubble):
			bubble.queue_free()
		return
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
	p.position = Vector2(-9, -58 if kind == "blot" else -78)
	add_child(p)
	_emote = p
	var tw := create_tween()
	p.scale = Vector2(0.3, 0.3)
	tw.tween_property(p, "scale", Vector2.ONE, 0.12)
	await get_tree().create_timer(seconds).timeout
	if is_instance_valid(p):
		p.queue_free()
