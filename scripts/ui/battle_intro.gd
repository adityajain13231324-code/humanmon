class_name BattleIntro
extends Control
## The Story battle opening (battle_screen.gd owns the timing). This node draws BEHIND the fighters (the trainer
## and the light, so a hero steps out of the light instead of being covered by it); `front` draws the player IN
## FRONT of the fighters, under the HUD. battle_screen adds both.
## - a trainer standing where their hero will appear; they slide away before "Mara sends out ...!"
## - the player seen from behind in the corner, raising the gauntlet before "Go, ...!"
## - the light a hero steps out of: a ring on the ground and a column of light in the hero's Stone colour.
## Pictures: assets/battle/trainers/<trainer>.png and player_summon.png (tools/use_gemini_pack_6.py).
## The light: Gemini pack 7's summon burst (assets/battle/fx/summon_burst*.png, tools/use_gemini_pack_7.py), a Stone
## crystal that cracks and bursts into a column of light, tinted with the hero's Stone colour. Drawn in code if missing.

const TRAINER_DIR := "res://assets/battle/trainers/%s.png"
const PLAYER_STRIP := "res://assets/battle/trainers/player_summon.png"
const FRAME := 160
const LIGHT_SECONDS := 0.85
const BURST := "res://assets/battle/fx/summon_burst.png"
const BURST_CORE := "res://assets/battle/fx/summon_burst_core.png"
const BURST_SIZE := Vector2(200, 300)     # one frame
const BURST_FEET := Vector2(100, 282)     # the ring's centre in every frame (the hero's feet)
## When each of the 8 frames starts (0..1 of LIGHT_SECONDS): the crystal cracks fast, the beam fires as the hero
## pops out (battle_screen waits 0.22 s), then it fades.
const BURST_AT := [0.0, 0.08, 0.16, 0.24, 0.36, 0.5, 0.64, 0.8]

var trainer_tex: Texture2D
var player_tex: Texture2D
var trainer_feet := Vector2.ZERO   # bottom centre of the trainer
var trainer_off := 0.0             # slides right to leave
var trainer_alpha := 0.0
var player_pos := Vector2.ZERO     # top-left of the player's frame
var player_off := 0.0              # slides left to leave
var player_alpha := 0.0
var player_frame := 0
var speed := 1.0
var _lights: Array = []            # {"pos": Vector2, "color": Color, "t": 0..1}
var front := Front.new()           # the player's layer (in front of the fighters)
var burst_tex: Texture2D
var burst_core_tex: Texture2D


class Front extends Control:
	var intro: BattleIntro

	func _draw() -> void:
		intro._draw_player(self)


func setup(trainer: String, feet: Vector2, player_spot: Vector2, speed_scale: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed = maxf(0.1, speed_scale)
	var path := TRAINER_DIR % trainer.to_lower().replace(" ", "_")
	if trainer != "" and ResourceLoader.exists(path):
		trainer_tex = load(path)
	player_tex = AvatarPainter.player_summon()   # PLAYER_STRIP, or the Custom Hero's own strip
	if ResourceLoader.exists(BURST) and ResourceLoader.exists(BURST_CORE):
		burst_tex = load(BURST)
		burst_core_tex = load(BURST_CORE)
	trainer_feet = feet
	player_pos = player_spot
	front.intro = self
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE


func has_trainer() -> bool:
	return trainer_tex != null and trainer_alpha > 0.0


func has_player() -> bool:
	return player_tex != null and player_alpha > 0.0


func _tween() -> Tween:
	return create_tween().set_speed_scale(speed)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds / speed).timeout


## Everyone slides in with the cards (same timing as battle_screen's _play_intro).
func slide_in(seconds: float) -> void:
	trainer_alpha = 1.0 if trainer_tex != null else 0.0
	player_alpha = 1.0 if player_tex != null else 0.0
	trainer_off = 260.0
	player_off = -220.0
	var tw := _tween().set_parallel(true)
	tw.tween_property(self, "trainer_off", 0.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "player_off", 0.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Before a send-out line: the trainer steps aside (side 1), or the player raises the gauntlet (side 0).
func before_send_out(side: int) -> void:
	if side == 1 and has_trainer():
		var tw := _tween().set_parallel(true)
		tw.tween_property(self, "trainer_off", 300.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(self, "trainer_alpha", 0.0, 0.35)
		await tw.finished
	elif side == 0 and has_player():
		for f in [1, 2]:
			player_frame = f
			await _wait(0.12)


## The light a hero comes out of. `pos` = the hero's feet. Starts at once; lasts LIGHT_SECONDS.
func light(pos: Vector2, color: Color) -> void:
	_lights.append({"pos": pos, "color": color, "t": 0.0})
	visible = true


## After the hero is out: the gauntlet lowers and the player slides out of the corner.
func player_leave() -> void:
	if not has_player():
		return
	await _wait(0.25)
	player_frame = 3
	await _wait(0.2)
	var tw := _tween().set_parallel(true)
	tw.tween_property(self, "player_off", -240.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "player_alpha", 0.0, 0.4)


func _process(delta: float) -> void:
	for l in _lights:
		l["t"] = float(l["t"]) + delta * speed / LIGHT_SECONDS
	_lights = _lights.filter(func(l): return float(l["t"]) < 1.0)
	queue_redraw()
	front.queue_redraw()


func _draw() -> void:
	if trainer_tex != null and trainer_alpha > 0.0:
		var sz := trainer_tex.get_size()
		draw_texture(trainer_tex, (trainer_feet + Vector2(trainer_off - sz.x * 0.5, -sz.y)).round(), Color(1, 1, 1, trainer_alpha))
	for l in _lights:
		_draw_light(l["pos"], l["color"], float(l["t"]))


func _draw_player(ci: CanvasItem) -> void:
	if player_tex != null and player_alpha > 0.0:
		var src := Rect2(player_frame * FRAME, 0, FRAME, FRAME)
		ci.draw_texture_rect_region(player_tex, Rect2((player_pos + Vector2(player_off, 0)).round(), Vector2(FRAME, FRAME)), src, Color(1, 1, 1, player_alpha))
		if player_frame == 2:
			# the gauntlet's flash (the strip's own light is white; this tints the air around it)
			ci.draw_circle(player_pos + Vector2(player_off + FRAME * 0.62, FRAME * 0.42), 26.0, Color(1, 0.95, 0.75, 0.18))


## Which burst frame shows at t (0..1).
static func burst_frame(t: float) -> int:
	var f := 0
	for i in BURST_AT.size():
		if t >= float(BURST_AT[i]):
			f = i
	return f


## The summon burst in the Stone's colour, with a white-hot core; the drawn light below if the pictures are missing.
func _draw_light(p: Vector2, col: Color, t: float) -> void:
	if burst_tex == null:
		_draw_code_light(p, col, t)
		return
	var src := Rect2(burst_frame(t) * BURST_SIZE.x, 0, BURST_SIZE.x, BURST_SIZE.y)
	var dst := Rect2((p - BURST_FEET).round(), BURST_SIZE)
	draw_texture_rect_region(burst_tex, dst, src, col.lightened(0.25))
	draw_texture_rect_region(burst_core_tex, dst, src, Color(1, 1, 1, 0.9))


## Ring on the ground, a column of light that rises, holds and fades from the top, sparks drifting up.
func _draw_code_light(p: Vector2, col: Color, t: float) -> void:
	var rise := clampf(t / 0.3, 0.0, 1.0)
	var fade := clampf((t - 0.55) / 0.45, 0.0, 1.0)
	var h := 230.0 * rise
	var top := p.y - h + h * fade            # fades from the top down
	var w := lerpf(14.0, 64.0, rise) * (1.0 - 0.3 * fade)
	var a := 1.0 - fade
	# the ring on the ground
	draw_set_transform(p, 0.0, Vector2(1.0, 0.28))
	draw_arc(Vector2.ZERO, lerpf(14.0, 70.0, clampf(t / 0.6, 0.0, 1.0)), 0.0, TAU, 48, Color(col.lightened(0.3), 0.8 * a), 4.0)
	draw_circle(Vector2.ZERO, 40.0 * rise, Color(col, 0.25 * a))
	draw_set_transform(Vector2.ZERO)
	if p.y - top > 1.0:
		# soft glow, then the bright core: hard-edged bands (pixel style, no blur)
		draw_rect(Rect2(p.x - w, top, w * 2.0, p.y - top), Color(col, 0.22 * a))
		draw_rect(Rect2(p.x - w * 0.6, top, w * 1.2, p.y - top), Color(col.lightened(0.35), 0.45 * a))
		draw_rect(Rect2(p.x - w * 0.25, top, w * 0.5, p.y - top), Color(1, 1, 1, 0.75 * a))
	# sparks: fixed lanes so every run looks the same
	for i in 10:
		var lane := float(i) / 9.0 - 0.5
		var st := fmod(t * 1.6 + i * 0.137, 1.0)
		var sp := p + Vector2(lane * 90.0 + sin(i * 2.3) * 6.0, -st * 170.0 - 6.0)
		var s := 3.0 if i % 3 == 0 else 2.0
		draw_rect(Rect2(sp.round() - Vector2(s, s) * 0.5, Vector2(s, s)), Color(col.lightened(0.5), a * (1.0 - st)))
