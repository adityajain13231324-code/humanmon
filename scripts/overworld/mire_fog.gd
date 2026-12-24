class_name MireFog
extends Node2D
## Rolling fog over part of a map (the Mire Path's Fog Bank, Chapter 4).
##
## A map turns it on with "fog": {"rect": [x, y, w, h] (cells), "period": 40, "clear": 4, "posts": [[x, y], ...],
## "wisps": [[x, y], ...], "texture": "res://...png", "wisp_texture": "res://...png"}.
## Every "period" seconds the fog rolls in, stays, and rolls out again. While it's in, everything in the rect more
## than "clear" cells from you is hidden. Gold lanterns on posts ("posts", the real way) shine through it. Blue
## wisps ("wisps") always show, drifting over the fake way. Pure looks: nothing here blocks or changes a cell.

const SHADER := """
shader_type canvas_item;
uniform vec2 size;
uniform vec2 player;
uniform float clear_px = 128.0;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec2 drift = vec2(0.0);
uniform float tiles = 4.0;
varying vec2 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec4 a = texture(TEXTURE, fract(local / (tiles * 32.0) + drift));
	vec4 b = texture(TEXTURE, fract(local / (tiles * 51.0) - drift * 0.7 + vec2(0.37, 0.61)));
	float f = clamp((a.a + b.a) * 0.62, 0.0, 1.0);
	float d = distance(local, player);
	float hole = smoothstep(clear_px * 0.55, clear_px, d);
	float edge = smoothstep(0.0, 56.0, min(min(local.x, size.x - local.x), min(local.y, size.y - local.y)));
	COLOR = vec4(mix(a.rgb, vec3(0.84, 0.89, 0.86), 0.5), f * amount * hole * edge * 0.96);
}
"""

var period := 40.0
var clear_cells := 4.0
var quick := false
var player: Node2D
var t := 0.0
var amount := 0.0
var _rect := Rect2()
var _fog: Sprite2D
var _mat: ShaderMaterial
var _posts: Array[Sprite2D] = []
var _wisps: Array[Sprite2D] = []


## Seconds into the cycle: rolling in, in, rolling out, out. Returns 0..1 (how thick the fog is).
static func thickness(time: float, cycle: float) -> float:
	var p := fposmod(time, cycle) / cycle
	if p < 0.1:
		return smoothstep(0.0, 0.1, p)
	if p < 0.55:
		return 1.0
	if p < 0.65:
		return 1.0 - smoothstep(0.55, 0.65, p)
	return 0.0


func build(cfg: Dictionary, tile: int, who: Node2D) -> void:
	player = who
	period = maxf(8.0, float(cfg.get("period", 40)))
	clear_cells = maxf(1.0, float(cfg.get("clear", 4)))
	var r: Array = cfg.get("rect", [0, 0, 0, 0])
	if r.size() < 4:
		return
	_rect = Rect2(float(r[0]) * tile, float(r[1]) * tile, float(r[2]) * tile, float(r[3]) * tile)
	position = _rect.position
	var tex_path := str(cfg.get("texture", ""))
	var tex: Texture2D = load(tex_path) as Texture2D if tex_path != "" and ResourceLoader.exists(tex_path) else null
	if tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.85, 0.9, 0.87, 0.75))
		tex = ImageTexture.create_from_image(img)
	_fog = Sprite2D.new()
	_fog.centered = false
	_fog.texture = tex
	_fog.region_enabled = true
	_fog.region_rect = Rect2(Vector2.ZERO, _rect.size)
	_fog.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("size", _rect.size)
	_mat.set_shader_parameter("clear_px", clear_cells * tile)
	_fog.material = _mat
	add_child(_fog)
	var glow := _glow_texture()
	for c: Array in cfg.get("posts", []):
		var s := Sprite2D.new()
		s.texture = glow
		s.modulate = Color(1.0, 0.78, 0.3, 0.0)
		s.position = Vector2((float(c[0]) + 0.5) * tile, (float(c[1]) + 0.1) * tile) - _rect.position
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = add
		add_child(s)
		_posts.append(s)
	var wisp_path := str(cfg.get("wisp_texture", ""))
	var wisp_tex: Texture2D = load(wisp_path) as Texture2D if wisp_path != "" and ResourceLoader.exists(wisp_path) else null
	for c: Array in cfg.get("wisps", []):
		var w := Sprite2D.new()
		w.texture = wisp_tex if wisp_tex != null else glow
		if wisp_tex != null:
			w.hframes = 4
		else:
			w.modulate = Color(0.4, 0.7, 1.0)
			w.scale = Vector2(0.5, 0.5)
		w.position = Vector2((float(c[0]) + 0.5) * tile, (float(c[1]) + 0.3) * tile) - _rect.position
		w.set_meta("home", w.position)
		w.set_meta("seed", float(c[0]) * 1.7 + float(c[1]) * 0.9)
		add_child(w)
		_wisps.append(w)
	tick(0.0)


func _glow_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 72
	tex.height = 72
	return tex


func tick(delta: float) -> void:
	t += delta
	amount = thickness(t, period)
	if _mat == null:
		return
	if player != null:
		_mat.set_shader_parameter("player", player.position + Vector2(0, -12) - _rect.position)
	_mat.set_shader_parameter("amount", amount)
	if not quick:
		_mat.set_shader_parameter("drift", Vector2(t * 0.012, sin(t * 0.21) * 0.04))
	for s in _posts:
		s.modulate.a = 0.25 + 0.65 * amount
		if not quick:
			s.scale = Vector2.ONE * (1.0 + 0.06 * sin(t * 2.3 + s.position.x))
	for w in _wisps:
		w.hframes = maxi(1, w.hframes)
		if w.hframes > 1:
			w.frame = int(t * 8.0 + float(w.get_meta("seed"))) % w.hframes
		if not quick:
			var sd := float(w.get_meta("seed"))
			w.position = (w.get_meta("home") as Vector2) + Vector2(sin(t * 0.7 + sd) * 14.0, cos(t * 1.1 + sd) * 5.0)
		w.modulate.a = 0.55 + 0.45 * amount


## True when the fog is in and the cell is too far from you to see.
func hides(cell: Vector2i, from: Vector2i, tile: int) -> bool:
	if amount < 0.5 or not _rect.has_point((Vector2(cell) + Vector2(0.5, 0.5)) * tile):
		return false
	return Vector2(cell - from).length() > clear_cells


func _process(delta: float) -> void:
	tick(delta)
