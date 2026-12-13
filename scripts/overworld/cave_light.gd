class_name CaveLight
extends ColorRect   # a ColorRect so the shader has a rectangle to draw on
## Darkness for dark maps (the Sable Ink Cave): everything you can't see is near-black and deep blue, the light
## you carry makes a warm, softly flickering circle around you, and crystals, glowing mushrooms, light shafts and
## the way out glow in their own colours. The light falls off in a few dithered pixel steps, like the rest of the
## pixel art. Lights come from data/maps/map_glows.json.
## Two parts: a glow layer in the map (added light, so the crystals look vivid) and this full-screen darkness on
## top of the map (under the HUD and the dialogue box).

const GLOWS_PATH := "res://data/maps/map_glows.json"
const MAX_LIGHTS := 32
const SHADER := """
shader_type canvas_item;
uniform vec4 lights[32];      // x, y on screen, radius, strength
uniform vec4 tints[32];
uniform int count = 0;
uniform float darkness = 0.9;
uniform vec4 dark_col : source_color = vec4(0.03, 0.03, 0.09, 1.0);
uniform vec2 view = vec2(640.0, 360.0);
const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec2 p = floor(UV * view) + 0.5;
	float l = 0.0;
	vec3 tint = vec3(0.0);
	for (int i = 0; i < 32; i++) {
		if (i >= count) { break; }
		vec4 L = lights[i];
		float f = clamp(1.0 - length(p - L.xy) / L.z, 0.0, 1.0);
		f = f * f * (3.0 - 2.0 * f) * L.w;
		l += f;
		tint += tints[i].rgb * f;
	}
	float th = BAYER[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] / 16.0;
	float q = clamp(floor(clamp(l, 0.0, 1.0) * 7.0 + th) / 7.0, 0.0, 1.0);
	vec3 warm = tint / max(l, 0.001);
	COLOR = vec4(mix(dark_col.rgb, warm * 0.35, q * 0.5), darkness * (1.0 - q));
}
"""

var ow: Node          # the OverworldScreen
var darkness := 0.9
var _player_light := {}
var _lights: Array = []
var _mat: ShaderMaterial
var _glow: Node2D
var _t := 0.0


## Returns the glow settings for a map, or {} when it is not a dark map.
static func settings_for(map_id: String) -> Dictionary:
	if not FileAccess.file_exists(GLOWS_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(GLOWS_PATH))
	return (d as Dictionary).get(map_id, {}) if d is Dictionary else {}


## Adds the darkness over `screen` (just above `world`) and the glow layer inside `world`. Returns null on a
## map that is not dark.
static func mount(screen: Control, world: Node2D, map_id: String) -> CaveLight:
	var s := settings_for(map_id)
	if s.is_empty():
		return null
	var c := CaveLight.new()
	c.ow = screen
	c.darkness = float(s.get("darkness", 0.9))
	c._player_light = s.get("player_light", {})
	c._lights = s.get("lights", [])
	c.name = "CaveLight"
	screen.add_child(c)
	screen.move_child(c, world.get_index() + 1)
	c._glow = GlowLayer.new()
	c._glow.lights = c._lights
	c._glow.name = "CaveGlow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	c._glow.material = add
	world.add_child(c._glow)
	return c


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat
	_mat.set_shader_parameter("darkness", darkness)


func _process(delta: float) -> void:
	_t += delta
	var world := ow.get("_world") as Node2D
	var player := ow.get("player") as Actor
	if world == null:
		return
	var reduced := bool((ow.get("main").get("settings") as Dictionary).get("reduced_motion", false))
	var pos := PackedVector4Array()
	var tints := PackedVector4Array()
	pos.resize(MAX_LIGHTS)
	tints.resize(MAX_LIGHTS)
	var n := 0
	if player != null and not _player_light.is_empty():
		var flicker := 1.0 if reduced else 1.0 + 0.035 * sin(_t * 9.0) + 0.025 * sin(_t * 23.0 + 1.7)
		var pc := player.position + Vector2(0, -18) + world.position
		pos[n] = Vector4(pc.x, pc.y, float(_player_light.get("radius", 110)) * flicker, float(_player_light.get("strength", 1.0)))
		var col := Color(str(_player_light.get("color", "ffcf8a")))
		tints[n] = Vector4(col.r, col.g, col.b, 1)
		n += 1
	var view := get_viewport_rect().size
	for L: Dictionary in _lights:
		if n >= MAX_LIGHTS:
			break
		var at: Array = L.get("at", [0, 0])
		var p := Vector2(float(at[0]), float(at[1])) + world.position
		var r := float(L.get("radius", 50))
		if p.x < -r or p.y < -r or p.x > view.x + r or p.y > view.y + r:
			continue           # off screen
		var pulse := 1.0 if reduced else 0.85 + 0.15 * sin(_t * 1.6 + p.x * 0.05)
		pos[n] = Vector4(p.x, p.y, r, float(L.get("strength", 0.5)) * pulse)
		var col := Color(str(L.get("color", "ffffff")))
		tints[n] = Vector4(col.r, col.g, col.b, 1)
		n += 1
	_mat.set_shader_parameter("lights", pos)
	_mat.set_shader_parameter("tints", tints)
	_mat.set_shader_parameter("count", n)
	_mat.set_shader_parameter("view", view)
	if _glow != null:
		_glow.reduced = reduced
		_glow.carry = player.position + Vector2(0, -18) if player != null and not _player_light.is_empty() else Vector2.INF
		_glow.carry_col = Color(str(_player_light.get("color", "ffcf8a")))


## Soft coloured halos and drifting motes, added on top of the map picture (under the darkness).
class GlowLayer extends Node2D:
	var lights: Array = []
	var reduced := false
	var carry := Vector2.INF          # the light you carry (warm, flickering), or INF for none
	var carry_col := Color("ffcf8a")
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if carry != Vector2.INF:
			var fl := 1.0 if reduced else 1.0 + 0.06 * sin(_t * 11.0) + 0.04 * sin(_t * 27.0)
			for k in 8:
				draw_circle(carry, 70.0 * fl * (1.0 - k / 8.0), Color(carry_col, 0.022))
		for i in lights.size():
			var L: Dictionary = lights[i]
			var kind := str(L.get("kind", ""))
			if kind == "ink":
				continue
			var at: Array = L.get("at", [0, 0])
			var p := Vector2(float(at[0]), float(at[1]))
			var col := Color(str(L.get("color", "ffffff")))
			var pulse := 1.0 if reduced else 0.8 + 0.2 * sin(_t * 1.6 + p.x * 0.05)
			var r := float(L.get("radius", 50)) * (0.45 if kind in ["crystal", "shroom"] else 0.3)
			var steps := 10 if kind in ["daylight", "shaft"] else 6
			for k in steps:
				draw_circle(p, r * (1.0 - float(k) / steps), Color(col, (0.12 if steps == 10 else 0.2) * pulse / steps))
			if kind in ["daylight", "shaft"] and not reduced:
				# dust drifting in the light
				for m in 7:
					var ph := float(m) * 1.7 + float(i)
					var mp := p + Vector2(sin(_t * 0.3 + ph) * r * 1.6, fmod(_t * 6.0 + ph * 13.0, r * 2.4) - r * 1.2)
					draw_rect(Rect2(mp.round(), Vector2(1, 1)), Color(1, 1, 0.9, 0.35 + 0.25 * sin(_t * 2.0 + ph)))
			elif kind == "crystal" and not reduced:
				# a slow sparkle on the crystal tip
				var s := maxf(0.0, sin(_t * 0.9 + p.y * 0.13))
				if s > 0.85:
					draw_rect(Rect2((p + Vector2(0, -6)).round() - Vector2(1, 1), Vector2(3, 3)), Color(1, 0.95, 1, (s - 0.85) * 4.0))
