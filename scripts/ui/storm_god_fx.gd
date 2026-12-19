class_name StormGodFX
extends Control
## Valgrim's supers (the ropeway storm lesson, Chapter 2): long, screen-filling set pieces drawn in code.
## Every super has a wind-up, a charge, the strike and an aftermath, and runs several seconds.
##
## The battle screen adds one of these, sets the positions and calls `await fx.play()`. `impact` fires once, at the
## moment the hit lands (the battle applies the damage then). Two layers: this Control sits BEHIND the fighters
## (sky, clouds, vortex, Valgrim's big poses) and `front` sits on top of everything (bolts, flashes, the title).
## Reduced motion plays a short calm version: no flashes, no shaking, one slow bolt.

signal impact
signal finished

const BASE := Vector2(640, 360)
const CELL := 128.0
const FOOT := 120.0
const BOLT := Color("9fe8ff")
const BOLT_HOT := Color("e8fbff")
const STORM := Color("0b1030")
const RUNE := Color("6ff0ff")
const GOLD := Color("ffd36a")

## How long each super lasts (seconds) and when its hit lands.
const TIMING := {
	"storm_cleave": [2.2, 1.25],
	"sky_splitter": [6.4, 3.7],
	"thunder_rain": [6.6, 4.4],
	"godfall": [7.0, 4.25],
	"wolfwind_axe": [6.2, 4.15],
	"storms_end": [8.2, 5.3],
}
const TITLES := {
	"storm_cleave": "STORM CLEAVE", "sky_splitter": "SKY SPLITTER", "thunder_rain": "THUNDER RAIN",
	"godfall": "GODFALL", "wolfwind_axe": "WOLFWIND AXE", "storms_end": "STORM'S END",
}

var kind := "sky_splitter"
var quick := false
var poses: Texture2D            # Valgrim's special poses (768x512: flying / calling the storm / sky dive / mercy)
var model: Texture2D            # his battle sheet (idle / attack / hurt / defeat)
var foe_feet := Vector2(492, 274)
var hero_feet := Vector2(148, 274)
var foe_scale := 1.375
var host: Node                  # the battle screen (shake, flash, hiding his sprite, sounds)
var front: Control
var t := 0.0
var duration := 6.0
var hit_at := 3.5
var _hit_done := false
var _played: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _rain: Array = []
var _clouds: Array = []
var _debris: Array = []
var _sparks: Array = []
var _strikes: Array = []        # {a, b, t, life, w, seed}
var _cracks: Array = []         # polylines
var _white := 0.0
var _last_flash := -10.0
var _font: Font


func hero_center() -> Vector2:
	return hero_feet + Vector2(0, -80)


func foe_center() -> Vector2:
	return foe_feet + Vector2(0, -84)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = GauntletUI.font()
	front = Control.new()
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	front.draw.connect(_draw_front)
	var tm: Array = TIMING.get(kind, [6.0, 3.5])
	duration = float(tm[0])
	hit_at = float(tm[1])
	if quick:
		duration = 2.4
		hit_at = 1.3
	_rng.seed = hash(kind) % 100000
	for i in 120:
		_rain.append([_rng.randf_range(-60, 700), _rng.randf_range(-40, 380), _rng.randf_range(260, 420), _rng.randf_range(8, 18)])
	for i in 34:
		_clouds.append([_rng.randf_range(-80, 720), _rng.randf_range(-30, 150), _rng.randf_range(30, 90), _rng.randf_range(6, 22), _rng.randf()])


## Plays the whole super. Resolves when it is over; `impact` has fired by then.
func play() -> void:
	set_process(true)
	await finished


func _sound(n: String) -> void:
	if host != null and host.has_method("_sfx"):
		host.call("_sfx", n)


func _once(key: String) -> bool:
	if _played.has(key):
		return false
	_played[key] = true
	return true


func _at(sec: float, key: String) -> bool:
	return t >= sec and _once(key)


func _shake(v: float) -> void:
	if quick or host == null:
		return
	host.set("_shake", maxf(float(host.get("_shake")), v))


## A full-screen flash. Never more often than about three a second, so it stays comfortable to watch.
func _flash(v: float) -> void:
	if quick:
		return
	if t - _last_flash < 0.3:
		v = minf(v, 0.35)
	_last_flash = t
	_white = maxf(_white, minf(v, 0.85))


func _process(delta: float) -> void:
	t += delta
	_white = maxf(0.0, _white - delta * 2.2)
	for d in _debris:
		d["v"] = (d["v"] as Vector2) + Vector2(0, 520) * delta
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * delta
		d["r"] = float(d["r"]) + float(d["w"]) * delta
		d["t"] = float(d["t"]) + delta
	_debris = _debris.filter(func(d): return float(d["t"]) < 2.4)
	for s in _sparks:
		s["v"] = (s["v"] as Vector2) * maxf(0.0, 1.0 - delta * 2.0) + Vector2(0, 90) * delta
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		s["t"] = float(s["t"]) + delta
	_sparks = _sparks.filter(func(s): return float(s["t"]) < float(s["life"]))
	for b in _strikes:
		b["t"] = float(b["t"]) + delta
	_strikes = _strikes.filter(func(b): return float(b["t"]) < float(b["life"]))
	_events()
	if not _hit_done and t >= hit_at:
		_hit_done = true
		impact.emit()
	if t >= duration:
		set_process(false)
		finished.emit()
		return
	queue_redraw()
	front.queue_redraw()


# ------------------------------------------------------------------ the timelines (sounds, shakes, bolts)

func _events() -> void:
	if _at(0.0, "start"):
		_sound("storm_rumble")
	if quick:
		if _at(hit_at - 0.05, "q_hit"):
			_sound("storm_thunder")
			_strike(Vector2(hero_feet.x, -20), hero_feet + Vector2(0, -10), 0.9, 7.0)
		return
	match kind:
		"storm_cleave":
			if _at(0.35, "c1"):
				_sound("storm_charge")
			if _at(1.1, "c2"):
				_strike(foe_center() + Vector2(-40, -70), hero_center(), 0.5, 6.0)
				_sound("storm_thunder")
			if _at(1.25, "c3"):
				_flash(0.45)
				_shake(9.0)
				_burst(hero_center(), 26, 260.0)
		"sky_splitter":
			if _at(0.6, "s1"):
				_sound("storm_charge")
			if t > 1.0 and t < 3.4:
				_shake(lerpf(1.0, 6.5, (t - 1.0) / 2.4))
				if _rng.randf() < 0.12:
					_strike(Vector2(_rng.randf_range(380, 600), -10), foe_center() + Vector2(-34, -96), 0.18, 2.0)
			if _at(2.5, "s2"):
				_sound("storm_crack")
			if _at(3.55, "s3"):
				_sound("storm_thunder")
			if _at(3.7, "s4"):
				_flash(0.85)
				_shake(18.0)
				_strike(Vector2(hero_feet.x, -30), hero_feet + Vector2(0, -8), 1.2, 22.0)
				for i in 5:
					var a := hero_feet + Vector2(0, -30)
					_strike(a, a + Vector2(_rng.randf_range(-320, 420), _rng.randf_range(-160, 60)), 0.6, 4.0)
				_burst(hero_feet + Vector2(0, -20), 60, 420.0)
				_rocks(hero_feet, 22)
				_sound("storm_impact")
			if _at(4.3, "s5"):
				_shake(8.0)
		"thunder_rain":
			if _at(0.5, "r1"):
				_sound("storm_charge")
			# bolts rain down everywhere, faster and faster
			if t > 1.2 and t < 4.2:
				var k := (t - 1.2) / 3.0
				var rate := lerpf(3.0, 26.0, k * k)
				if _rng.randf() < rate * get_process_delta_time():
					var x := _rng.randf_range(10, 630)
					var g := Vector2(x, _rng.randf_range(250, 300))
					_strike(Vector2(x + _rng.randf_range(-60, 60), -20), g, 0.22, lerpf(2.5, 5.0, k))
					_burst(g, 6, 160.0)
					_shake(lerpf(2.0, 7.0, k))
					if _rng.randf() < 0.35:
						_sound("storm_zap")
			if _at(4.1, "r2"):
				_sound("storm_thunder")
			if _at(4.4, "r3"):
				_flash(0.8)
				_shake(17.0)
				for i in 12:
					var top := Vector2(hero_feet.x + _rng.randf_range(-260, 260), -30)
					_strike(top, hero_center() + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-20, 20)), 0.9, 5.0 + i % 3)
				_burst(hero_center(), 70, 460.0)
				_rocks(hero_feet, 16)
				_sound("storm_impact")
		"godfall":
			if _at(0.3, "g0"):
				_sound("storm_charge")
			if _at(1.0, "g1"):
				_sound("storm_whoosh")
				_shake(8.0)
				_rocks(foe_feet, 10)
			if _at(1.9, "g2"):
				_sound("storm_crack")
			if _at(3.4, "g3"):
				_sound("storm_whoosh")
			if _at(4.25, "g4"):
				_flash(0.85)
				_shake(22.0)
				_crack_screen(hero_feet + Vector2(0, -20))
				_burst(hero_feet, 80, 520.0)
				_rocks(hero_feet, 34)
				for i in 6:
					var a := hero_feet + Vector2(0, -10)
					_strike(a, a + Vector2(_rng.randf_range(-340, 460), _rng.randf_range(-240, 30)), 0.7, 4.0)
				_sound("storm_impact")
			if _at(4.6, "g5"):
				_sound("storm_thunder")
		"wolfwind_axe":
			if _at(0.3, "w0"):
				_sound("storm_charge")
			if _at(1.0, "w1"):
				_sound("storm_howl")
			if _at(2.2, "w2"):
				_sound("storm_whoosh")
				_shake(6.0)
			if t > 2.3 and t < 5.2 and fmod(t, 0.45) < get_process_delta_time():
				_sound("storm_zap")
			if _at(3.25, "w3"):
				_shake(9.0)
				_burst(hero_center(), 24, 280.0)
				_sound("hit_super")
			if _at(4.15, "w4"):
				_flash(0.7)
				_shake(16.0)
				_burst(hero_center(), 50, 400.0)
				_sound("storm_impact")
		"storms_end":
			if _at(0.4, "e0"):
				_sound("storm_charge")
			if t > 1.5 and t < 5.0:
				_shake(lerpf(2.0, 9.0, (t - 1.5) / 3.5))
				if _rng.randf() < 0.25:
					var x := _rng.randf_range(0, 640)
					_strike(Vector2(x, -20), Vector2(x + _rng.randf_range(-40, 40), _rng.randf_range(240, 300)), 0.2, 3.0)
			if _at(2.4, "e1"):
				_sound("storm_crack")
			if _at(4.3, "e2"):
				_sound("storm_thunder")
			if _at(5.2, "e3"):
				_flash(0.85)
				_shake(26.0)
				_sound("storm_impact")
				_rocks(hero_feet, 40)
				_burst(hero_center(), 90, 600.0)
			if _at(6.0, "e4"):
				_sound("storm_rumble")


func _strike(a: Vector2, b: Vector2, life: float, w: float) -> void:
	_strikes.append({"a": a, "b": b, "t": 0.0, "life": life, "w": w, "seed": _rng.randi()})


func _burst(at: Vector2, n: int, speed: float) -> void:
	for i in n:
		var ang := _rng.randf_range(0, TAU)
		var sp := _rng.randf_range(0.25, 1.0) * speed
		_sparks.append({"p": at, "v": Vector2(cos(ang), sin(ang) * 0.75) * sp, "t": 0.0,
			"life": _rng.randf_range(0.4, 1.1), "c": BOLT_HOT if i % 3 else GOLD})


func _rocks(at: Vector2, n: int) -> void:
	for i in n:
		_debris.append({"p": at + Vector2(_rng.randf_range(-30, 30), -4), "v": Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-520, -180)),
			"r": _rng.randf_range(0, TAU), "w": _rng.randf_range(-9, 9), "s": _rng.randf_range(3, 9), "t": 0.0})


func _crack_screen(at: Vector2) -> void:
	for i in 11:
		var ang := TAU * i / 11.0 + _rng.randf_range(-0.2, 0.2)
		var pts := PackedVector2Array([at])
		var p := at
		var len := _rng.randf_range(260, 520)
		var steps := 7
		for s in steps:
			p += Vector2(cos(ang), sin(ang)) * (len / steps) + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-14, 14))
			pts.append(p)
		_cracks.append(pts)


# ------------------------------------------------------------------ drawing helpers

## A jagged lightning path from a to b (midpoint displacement). Same seed, same shape.
func bolt_points(a: Vector2, b: Vector2, seed: int, jag := 0.22, levels := 5) -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var pts: Array = [a, b]
	var off := a.distance_to(b) * jag
	for lv in levels:
		var nxt: Array = [pts[0]]
		for i in pts.size() - 1:
			var p: Vector2 = pts[i]
			var q: Vector2 = pts[i + 1]
			var n := (q - p).orthogonal().normalized()
			nxt.append((p + q) * 0.5 + n * r.randf_range(-off, off))
			nxt.append(q)
		pts = nxt
		off *= 0.55
	return PackedVector2Array(pts)


func draw_bolt(ci: CanvasItem, a: Vector2, b: Vector2, seed: int, w: float, alpha := 1.0, branches := 3, col := BOLT) -> void:
	var pts := bolt_points(a, b, seed)
	ci.draw_polyline(pts, Color(col, 0.16 * alpha), w * 5.0)
	ci.draw_polyline(pts, Color(col, 0.45 * alpha), w * 2.2)
	ci.draw_polyline(pts, Color(BOLT_HOT, alpha), maxf(1.0, w))
	var r := RandomNumberGenerator.new()
	r.seed = seed + 7
	for i in branches:
		var k := r.randi_range(4, pts.size() - 6)
		var s: Vector2 = pts[k]
		var dir := (b - a).normalized().rotated(r.randf_range(-1.1, 1.1))
		var e := s + dir * a.distance_to(b) * r.randf_range(0.15, 0.35)
		var bp := bolt_points(s, e, seed + 31 * (i + 1), 0.3, 3)
		ci.draw_polyline(bp, Color(col, 0.3 * alpha), w * 1.4)
		ci.draw_polyline(bp, Color(BOLT_HOT, 0.8 * alpha), maxf(1.0, w * 0.4))


func _pose(ci: CanvasItem, row: int, frame: int, feet: Vector2, sc: float, face_left := true, alpha := 1.0, rot := 0.0, tint := Color.WHITE) -> void:
	var tex := poses if row >= 0 else model
	if tex == null:
		return
	var r := absi(row) if row >= 0 else -row - 1
	var cols := int(tex.get_width() / CELL)
	var src := Rect2((frame % cols) * CELL, r * CELL, CELL, CELL)
	ci.draw_set_transform(feet, rot, Vector2(-sc if face_left else sc, sc))
	ci.draw_texture_rect_region(tex, Rect2(-62, -FOOT, CELL, CELL), src, Color(tint, alpha))
	ci.draw_set_transform(Vector2.ZERO)


## Glow behind a pose: a soft cyan aura (stacked circles).
func _aura(ci: CanvasItem, at: Vector2, r: float, a: float, col := BOLT) -> void:
	for i in 5:
		ci.draw_circle(at, r * (1.0 - i * 0.16), Color(col, a * 0.08 * (i + 1)))


func _rune_ring(ci: CanvasItem, c: Vector2, r: float, a: float, spin: float, squash := 1.0) -> void:
	ci.draw_set_transform(c, 0.0, Vector2(1.0, squash))
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(RUNE, 0.25 * a), 7.0)
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(BOLT_HOT, 0.9 * a), 2.0)
	ci.draw_arc(Vector2.ZERO, r * 0.78, 0, TAU, 48, Color(RUNE, 0.7 * a), 1.5)
	for i in 16:
		var ang := spin + TAU * i / 16.0
		var p := Vector2(cos(ang), sin(ang)) * r * 0.89
		var d := Vector2(cos(ang), sin(ang))
		var n := d.orthogonal()
		var g := i % 4
		var s := r * 0.06
		# simple rune strokes (straight lines, like carved staves)
		ci.draw_line(p - n * s, p + n * s, Color(BOLT_HOT, a), 1.5)
		match g:
			0: ci.draw_line(p, p + d * s + n * s, Color(BOLT_HOT, a), 1.5)
			1: ci.draw_line(p - n * s * 0.4, p + d * s, Color(BOLT_HOT, a), 1.5)
			2:
				ci.draw_line(p + n * s * 0.3, p + d * s * 0.8, Color(BOLT_HOT, a), 1.5)
				ci.draw_line(p - n * s * 0.3, p - d * s * 0.8, Color(BOLT_HOT, a), 1.5)
			3: ci.draw_line(p - d * s * 0.6 - n * s, p + d * s * 0.6 + n * s, Color(BOLT_HOT, a), 1.5)
	ci.draw_set_transform(Vector2.ZERO)


func _storm_sky(ci: CanvasItem, k: float, vortex: float, center: Vector2) -> void:
	if k <= 0.0:
		return
	ci.draw_rect(Rect2(-40, -40, 720, 440), Color(STORM, 0.62 * k))
	for i in 8:
		ci.draw_rect(Rect2(-40, -40 + i * 16, 720, 16), Color(0.0, 0.0, 0.04, 0.05 * k * (8 - i)))
	# rolling cloud banks across the top
	for c: Array in _clouds:
		var x := fposmod(float(c[0]) + t * float(c[3]), 820.0) - 90.0
		var y := float(c[1]) - (1.0 - k) * 140.0
		var w := float(c[2])
		var shade := 0.10 + float(c[4]) * 0.08
		ci.draw_circle(Vector2(x, y), w * 0.6, Color(shade, shade + 0.03, shade + 0.12, 0.85 * k))
		ci.draw_circle(Vector2(x + w * 0.5, y + 10), w * 0.45, Color(shade + 0.04, shade + 0.07, shade + 0.18, 0.8 * k))
	if vortex > 0.0:
		for arm in 4:
			for j in 26:
				var rr := 8.0 + j * 7.5
				var ang := arm * TAU / 4.0 + rr * 0.035 - t * 2.4
				var p := center + Vector2(cos(ang) * rr * 1.6, sin(ang) * rr * 0.55)
				var lit := 0.25 + 0.5 * (1.0 - j / 26.0)
				ci.draw_circle(p, 10.0 + j * 0.9, Color(0.18 + lit * 0.3, 0.26 + lit * 0.4, 0.42 + lit * 0.5, 0.42 * vortex * (1.0 - j / 30.0)))
		_aura(ci, center, 46.0 * vortex, 0.9 * vortex, BOLT_HOT)
	# rain
	for d: Array in _rain:
		var y := fposmod(float(d[1]) + t * float(d[2]), 420.0) - 30.0
		var x := fposmod(float(d[0]) - t * float(d[2]) * 0.3 + y * 0.3, 760.0) - 60.0
		ci.draw_line(Vector2(x, y), Vector2(x - 4, y + float(d[3])), Color(0.75, 0.85, 1.0, 0.28 * k), 1.0)


func _shock(ci: CanvasItem, at: Vector2, since: float, dur: float, r1: float, squash := 0.32) -> void:
	if since < 0.0 or since > dur:
		return
	var k := since / dur
	var r := lerpf(10.0, r1, 1.0 - pow(1.0 - k, 3.0))
	ci.draw_set_transform(at, 0.0, Vector2(1.0, squash))
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 72, Color(BOLT, 0.35 * (1.0 - k)), 18.0 * (1.0 - k) + 2.0)
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 72, Color(BOLT_HOT, 0.9 * (1.0 - k)), 3.0)
	ci.draw_arc(Vector2.ZERO, r * 0.7, 0, TAU, 64, Color(GOLD, 0.6 * (1.0 - k)), 2.0)
	ci.draw_set_transform(Vector2.ZERO)


func _bars(ci: CanvasItem, k: float) -> void:
	var h := 34.0 * k
	ci.draw_rect(Rect2(-40, -40, 720, 40 + h), Color.BLACK)
	ci.draw_rect(Rect2(-40, 360 - h, 720, h + 40), Color.BLACK)


func _title(ci: CanvasItem, txt: String, start: float) -> void:
	var lt := t - start
	if lt < 0.0 or lt > 1.9:
		return
	var a := clampf(minf(lt / 0.12, (1.9 - lt) / 0.35), 0.0, 1.0)
	var slide := 0.0 if quick else pow(maxf(0.0, 1.0 - lt / 0.22), 3.0) * 420.0
	var fs := 34
	var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(620 - w + slide, 82)
	var bx := minf(pos.x, 600.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bx - 40, 48), Vector2(680, 44), Vector2(680, 94), Vector2(bx - 58, 98)]), Color(0.02, 0.03, 0.10, 0.78 * a))
	ci.draw_line(Vector2(bx - 50, 97), Vector2(680, 93), Color(RUNE, a), 2.0)
	ci.draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.02, 0.04, 0.14, a))
	ci.draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(BOLT_HOT, a))
	ci.draw_string(_font, pos + Vector2(2, -36), "VALGRIM", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(GOLD, a))


func _env(a0: float, a1: float, b0: float, b1: float) -> float:
	# 0 before a0, ramps to 1 by a1, holds, ramps down b0..b1
	return clampf(minf((t - a0) / maxf(0.01, a1 - a0), (b1 - t) / maxf(0.01, b1 - b0)), 0.0, 1.0)


func _idle_frame() -> int:
	return int(t * 8.0) % 6


func _hide_foe(on: bool) -> void:
	if host == null:
		return
	var sp: Array = host.get("_sprite")
	if sp.size() > 1:
		(sp[1]["root"] as Control).modulate.a = 0.0 if on else 1.0


# ------------------------------------------------------------------ the back layer (behind the fighters)

func _draw() -> void:
	var k := _env(0.0, 0.5, duration - 0.7, duration)
	if quick:
		_storm_sky(self, k * 0.8, 0.0, Vector2(320, 60))
		return
	match kind:
		"storm_cleave":
			_storm_sky(self, k * 0.6, 0.0, Vector2.ZERO)
		"sky_splitter":
			var vc := Vector2(hero_feet.x + 60, 40)
			_storm_sky(self, k, _env(0.8, 2.6, 4.2, 5.2), vc)
			_hide_foe(t < duration - 0.25)
			var f := 0 if t < 1.0 else (mini(5, int((t - 1.0) * 5.0)) if t < 3.6 else 5)
			_aura(self, foe_center() + Vector2(0, -20), 90.0, _env(1.0, 2.4, 4.0, 5.2))
			if t < hit_at + 1.1:
				_pose(self, 1, f, foe_feet, foe_scale)
			else:
				_pose(self, -1, _idle_frame(), foe_feet, foe_scale)
			_rune_ring(self, foe_feet + Vector2(0, -4), 120.0 * _env(1.2, 2.6, 4.0, 5.0), _env(1.2, 2.0, 4.0, 5.0), t * 1.5, 0.3)
			# the ground cracks and glows under you
			var g := _env(2.2, 3.4, 4.6, 6.0)
			if g > 0.0:
				for i in 8:
					var ang := TAU * i / 8.0 + 0.3
					var e := hero_feet + Vector2(cos(ang) * 120.0, sin(ang) * 26.0)
					draw_polyline(bolt_points(hero_feet, e, 99 + i, 0.18, 3), Color(BOLT, 0.8 * g), 2.0)
		"thunder_rain":
			_storm_sky(self, k, _env(0.6, 1.4, 4.6, 5.6), Vector2(320, 30))
			_hide_foe(t < duration - 0.25)
			var spin := t * (6.0 + t * 3.0)
			_aura(self, foe_center(), 100.0, _env(0.6, 1.6, 4.4, 5.6))
			if t < hit_at + 0.9:
				_pose(self, 1, 3 + int(t * 6.0) % 3 if t > 0.8 else int(t * 5.0), foe_feet, foe_scale)
			else:
				_pose(self, -1, _idle_frame(), foe_feet, foe_scale)
			if t > 0.8 and t < 4.6:
				var top := foe_feet + Vector2(-6, -200)
				for i in 3:
					var ang := spin + TAU * i / 3.0
					draw_line(top, top + Vector2(cos(ang) * 44, sin(ang) * 12), Color(BOLT_HOT, 0.7), 3.0)
		"godfall":
			_storm_sky(self, k, _env(1.6, 2.6, 4.2, 4.8), Vector2(hero_feet.x, 20))
			_hide_foe(t < duration - 0.3)
			if t < 1.0:
				# crouch: dive row, first frames
				_aura(self, foe_center(), 80.0, t)
				_pose(self, 2, int(t * 2.0), foe_feet, foe_scale)
			elif t < 1.5:
				# the leap: he shoots up out of the frame
				var u := (t - 1.0) / 0.5
				_pose(self, 2, 1 + int(u * 2.0), foe_feet + Vector2(0, -u * u * 420.0), foe_scale, true, 1.0)
				for i in 6:
					draw_line(foe_feet + Vector2(-20 + i * 8, -u * 300.0), foe_feet + Vector2(-20 + i * 8, 0), Color(BOLT, 0.3 * (1.0 - u)), 2.0)
			elif t >= 5.2:
				# he lands back on his side of the field and stands up
				var u := clampf((t - 5.2) / 0.6, 0.0, 1.0)
				_pose(self, 2, 5, foe_feet, foe_scale, true, 1.0 - u * 0.0)
				if u >= 1.0:
					_pose(self, -1, _idle_frame(), foe_feet, foe_scale)
			# the lock-on: a burning rune circle on you while the sky opens
			var lk := _env(1.7, 2.3, 4.2, 4.3)
			_rune_ring(self, hero_feet + Vector2(0, -6), 70.0 + sin(t * 9.0) * 4.0, lk, -t * 3.0, 0.35)
		"wolfwind_axe":
			_storm_sky(self, k, _env(0.6, 1.6, 4.4, 5.2), Vector2(320, 70))
			_hide_foe(t < duration - 0.25)
			var wf := 0 if t < 1.6 else (mini(5, int((t - 1.6) * 8.0)))
			if t < 4.9:
				_pose(self, -2, wf, foe_feet, foe_scale)
			else:
				_pose(self, -1, _idle_frame(), foe_feet, foe_scale)   # attack row of the battle sheet: the wind-up and throw
			# a wolf made of lightning howls in the clouds
			var wk := _env(0.9, 1.5, 2.4, 3.0)
			if wk > 0.0:
				_wolf(self, Vector2(330, 100), 1.0 + (t - 0.9) * 0.08, wk)
		"storms_end":
			_storm_sky(self, k, _env(1.0, 2.5, 5.1, 5.3), Vector2(320, 70))
			_hide_foe(t < duration - 0.25)
			if t < 1.4:
				_pose(self, 1, mini(5, int(t * 4.0)), foe_feet, foe_scale)
			else:
				# he rises into the eye of the storm
				var u := clampf((t - 1.4) / 1.2, 0.0, 1.0)
				var sky := Vector2(430, 222)
				var p := foe_feet.lerp(sky, u * u * (3.0 - 2.0 * u))
				var back := clampf((t - 6.6) / 0.9, 0.0, 1.0)   # and floats back down after
				p = p.lerp(foe_feet, back * back * (3.0 - 2.0 * back))
				_aura(self, p + Vector2(0, -80), 120.0, _env(1.4, 2.6, 5.0, 5.6))
				if back >= 1.0:
					_pose(self, -1, _idle_frame(), foe_feet, foe_scale)
				else:
					_pose(self, 1, 5 if t < 5.9 else 1, p, foe_scale * (1.0 + u * 0.2 * (1.0 - back)))
			_rune_ring(self, Vector2(430, 80), 230.0 * _env(2.0, 3.4, 5.0, 5.3), _env(2.0, 3.0, 5.0, 5.3), t * 0.8, 0.42)
			_rune_ring(self, Vector2(430, 80), 150.0 * _env(2.4, 3.6, 5.0, 5.3), _env(2.4, 3.2, 5.0, 5.3), -t * 1.3, 0.42)
	for d in _debris:
		var p: Vector2 = d["p"]
		var s := float(d["s"])
		draw_set_transform(p, float(d["r"]))
		draw_rect(Rect2(-s, -s * 0.7, s * 2, s * 1.4), Color("4a4a58"))
		draw_rect(Rect2(-s, -s * 0.7, s * 2, s * 0.5), Color("7a7a8a"))
		draw_set_transform(Vector2.ZERO)


## A howling wolf's head, drawn in lightning strokes.
func _wolf(ci: CanvasItem, c: Vector2, sc: float, a: float) -> void:
	var pts := [Vector2(-60, 40), Vector2(-40, -10), Vector2(-52, -60), Vector2(-20, -30), Vector2(10, -38), Vector2(30, -70),
		Vector2(34, -24), Vector2(80, -10), Vector2(120, -40), Vector2(96, 6), Vector2(60, 20), Vector2(40, 46)]
	for i in pts.size() - 1:
		var p: Vector2 = c + (pts[i] as Vector2) * sc
		var q: Vector2 = c + (pts[i + 1] as Vector2) * sc
		var bp := bolt_points(p, q, 300 + i + int(t * 14.0), 0.18, 3)
		ci.draw_polyline(bp, Color(BOLT, 0.35 * a), 6.0)
		ci.draw_polyline(bp, Color(BOLT_HOT, 0.9 * a), 1.5)
	ci.draw_circle(c + Vector2(28, -30) * sc, 4.0, Color(BOLT_HOT, a))   # the eye


# ------------------------------------------------------------------ the front layer (over everything)

func _draw_front() -> void:
	var ci := front
	var bars := _env(0.0, 0.35, duration - 0.45, duration)
	if quick:
		for b in _strikes:
			draw_bolt(ci, b["a"], b["b"], int(b["seed"]), float(b["w"]), 1.0 - float(b["t"]) / float(b["life"]), 2)
		_bars(ci, bars)
		_title(ci, TITLES.get(kind, ""), 0.2)
		return
	match kind:
		"sky_splitter":
			# the sky splits open: a white crack across the top, light pouring through
			var sk := _env(2.5, 2.9, 3.7, 4.4)
			if sk > 0.0:
				var a := Vector2(-20, 52)
				var b := Vector2(660, 30)
				var pts := bolt_points(a, b, 777, 0.05, 6)
				ci.draw_polyline(pts, Color(BOLT, 0.35 * sk), 26.0 * sk)
				ci.draw_polyline(pts, Color(BOLT_HOT, sk), 4.0)
				ci.draw_rect(Rect2(-40, -40, 720, 90), Color(0.8, 0.95, 1.0, 0.18 * sk))
			# the pillar
			var pk := _env(3.7, 3.75, 4.3, 5.0)
			if pk > 0.0:
				var x := hero_feet.x
				var w := 90.0 * pk + sin(t * 60.0) * 6.0
				ci.draw_rect(Rect2(x - w * 0.9, -40, w * 1.8, hero_feet.y + 40), Color(BOLT, 0.28 * pk))
				ci.draw_rect(Rect2(x - w * 0.5, -40, w, hero_feet.y + 40), Color(BOLT_HOT, 0.75 * pk))
				ci.draw_rect(Rect2(x - w * 0.18, -40, w * 0.36, hero_feet.y + 40), Color(1, 1, 1, pk))
			_shock(ci, hero_feet, t - 3.7, 1.2, 420.0)
			_shock(ci, hero_feet, t - 3.9, 1.3, 300.0)
			# Valgrim's axe lit up white
			var ax := _env(2.0, 3.0, 3.6, 3.8)
			if ax > 0.0:
				_aura(ci, foe_center() + Vector2(-30, -104), 34.0, ax, BOLT_HOT)
		"thunder_rain":
			_shock(ci, hero_feet, t - 4.4, 1.1, 380.0)
		"godfall":
			# the clouds part: a bright point high above you
			var hk := _env(1.9, 2.6, 4.1, 4.25)
			if hk > 0.0:
				var star := Vector2(hero_feet.x + 250, 66)
				_aura(ci, star, 60.0 * hk, hk, BOLT_HOT)
				for i in 10:
					var ang := TAU * i / 10.0 + t
					ci.draw_line(star, star + Vector2(cos(ang), sin(ang)) * 80.0 * hk, Color(BOLT_HOT, 0.4 * hk), 2.0)
			# a tiny figure in the light, growing: he is coming down
			if t >= 2.6 and t < 3.4:
				var g := (t - 2.6) / 0.8
				_pose(ci, 2, 3, Vector2(hero_feet.x + 250, 66) + Vector2(0, 30 * g), foe_scale * (0.15 + 0.35 * g), true, 1.0, -0.5)
			# the dive itself: a comet of lightning from the top right onto you
			if t >= 3.4 and t < 4.25:
				var u := (t - 3.4) / 0.85
				var from := Vector2(hero_feet.x + 250, 40)
				var p := from.lerp(hero_feet + Vector2(0, -60), u * u)
				var dir := (hero_feet - from).normalized()
				for i in 7:
					var tail := p - dir * (40.0 + i * 46.0) * (0.4 + u)
					ci.draw_line(p, tail, Color(BOLT, 0.25 - i * 0.03), 30.0 - i * 3.0)
				draw_bolt(ci, p - dir * 260.0, p, 4000 + int(t * 30.0), 4.0, 1.0, 2)
				_pose(ci, 2, 3 if u < 0.6 else 4, p + Vector2(0, 60), foe_scale * (0.5 + 0.9 * u), true, 1.0, -0.5)
			elif t >= 4.25 and t < 5.2:
				# he stands in the crater for a breath, then leaps back
				var u := (t - 4.25) / 0.95
				var at := hero_feet + Vector2(70, 0)
				if u < 0.65:
					_pose(ci, 2, 5, at, foe_scale)
				else:
					var v := (u - 0.65) / 0.35
					_pose(ci, 2, 1, at.lerp(foe_feet + Vector2(0, -120), v) + Vector2(0, -sin(v * PI) * 90.0), foe_scale, true, 1.0)
			_shock(ci, hero_feet, t - 4.25, 1.3, 520.0)
			_shock(ci, hero_feet, t - 4.4, 1.3, 360.0)
			# the screen cracks like glass, then the shards drop away
			var ck := _env(4.25, 4.3, 5.2, 5.9)
			if ck > 0.0:
				for pts: PackedVector2Array in _cracks:
					var shown := pts.slice(0, mini(pts.size(), 2 + int((t - 4.25) * 40.0)))
					var drop := maxf(0.0, t - 5.2) * 220.0
					var moved := PackedVector2Array()
					for q in shown:
						moved.append(q + Vector2(0, drop))
					ci.draw_polyline(moved, Color(0.02, 0.03, 0.1, 0.8 * ck), 4.0)
					ci.draw_polyline(moved, Color(1, 1, 1, ck), 1.5)
		"wolfwind_axe":
			# the axe flies a huge loop around the whole screen (twice through you) and comes back
			if t >= 2.2 and t < 5.0:
				var u := (t - 2.2) / 2.8
				var trail := PackedVector2Array()
				for j in 24:
					var uu := maxf(0.0, u - j * 0.012)
					trail.append(_axe_path(uu))
				ci.draw_polyline(trail, Color(BOLT, 0.25), 22.0)
				ci.draw_polyline(trail, Color(BOLT_HOT, 0.7), 3.0)
				var p := _axe_path(u)
				_axe(ci, p, t * 22.0, 1.6)
				if int(t * 20.0) % 2 == 0:
					draw_bolt(ci, p, p + Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-60, 60)), int(t * 40.0), 1.5, 0.8, 0)
			# speed lines of the wind
			var sl := _env(2.0, 2.4, 4.6, 5.2)
			if sl > 0.0:
				for i in 18:
					var y := fposmod(i * 23.0, 300.0) + 30.0
					var x := fposmod(i * 131.0 - t * 900.0, 900.0) - 130.0
					ci.draw_line(Vector2(x, y), Vector2(x + 90, y), Color(1, 1, 1, 0.3 * sl), 1.0)
			_shock(ci, hero_feet, t - 4.15, 1.0, 340.0)
		"storms_end":
			# every bolt in the sky bends into the raised axe
			var axe := Vector2(452, 60)
			var ck := _env(4.0, 4.6, 5.1, 5.25)
			if ck > 0.0:
				for i in 7:
					var from := Vector2(-20 + i * 110, -30 if i % 2 else 380)
					draw_bolt(ci, from, axe, 5000 + i * 13 + int(t * 18.0), 2.5, ck, 1)
				_aura(ci, axe, 50.0 + 20.0 * ck, ck, BOLT_HOT)
			# the colossal beam: from the axe down onto your whole team, then a dome of light
			var bk := _env(5.15, 5.3, 6.1, 6.7)
			if bk > 0.0:
				var target := hero_feet + Vector2(0, -40)
				var dir := (target - axe).normalized()
				var n := dir.orthogonal()
				var w := 70.0 * bk + sin(t * 50.0) * 5.0
				var far := target + dir * 120.0
				ci.draw_colored_polygon(PackedVector2Array([axe + n * w * 0.3, far + n * w * 1.6, far - n * w * 1.6, axe - n * w * 0.3]), Color(BOLT, 0.45 * bk))
				ci.draw_colored_polygon(PackedVector2Array([axe + n * w * 0.15, far + n * w * 0.8, far - n * w * 0.8, axe - n * w * 0.15]), Color(BOLT_HOT, 0.85 * bk))
				ci.draw_colored_polygon(PackedVector2Array([axe + n * 2.0, far + n * w * 0.25, far - n * w * 0.25, axe - n * 2.0]), Color(1, 1, 1, bk))
				for i in 4:
					draw_bolt(ci, axe, target + n * float(i - 2) * 50.0, 6100 + i * 7 + int(t * 24.0), 2.0, bk, 1)
			var dk := _env(5.25, 5.6, 6.6, 7.6)
			if dk > 0.0:
				for i in 5:
					var r := (60.0 + i * 40.0) * clampf((t - 5.25) / 0.6, 0.2, 1.0)
					ci.draw_set_transform(hero_feet, 0.0, Vector2(1.6, 1.0))
					ci.draw_circle(Vector2.ZERO, r, Color(BOLT_HOT if i < 2 else BOLT, 0.22 * dk))
					ci.draw_set_transform(Vector2.ZERO)
			_shock(ci, hero_feet, t - 5.25, 1.6, 640.0, 0.4)
			_shock(ci, hero_feet, t - 5.5, 1.6, 460.0, 0.4)
	for b in _strikes:
		var a := 1.0 - float(b["t"]) / float(b["life"])
		draw_bolt(ci, b["a"], b["b"], int(b["seed"]) + int(float(b["t"]) * 25.0), float(b["w"]), a, 3)
	for s in _sparks:
		var p: Vector2 = s["p"]
		var a := 1.0 - float(s["t"]) / float(s["life"])
		ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(s["c"], a))
	_bars(ci, bars)
	_title(ci, TITLES.get(kind, ""), 0.25)
	if _white > 0.0:
		ci.draw_rect(Rect2(-40, -40, 720, 440), Color(1, 1, 1, _white))


## The thrown axe's path: out from Valgrim, a big loop round the screen through you twice, then home.
func _axe_path(u: float) -> Vector2:
	var hand := foe_feet + Vector2(-30, -130)
	var ang := u * TAU * 2.0
	var c := Vector2(300, 170)
	var loop := c + Vector2(cos(ang + PI * 0.1) * 250.0, sin(ang * 1.0 + PI * 0.1) * 120.0)
	var k := clampf(u / 0.12, 0.0, 1.0) * clampf((1.0 - u) / 0.12, 0.0, 1.0)
	return hand.lerp(loop, k)


func _axe(ci: CanvasItem, p: Vector2, rot: float, sc: float) -> void:
	ci.draw_set_transform(p, rot, Vector2(sc, sc))
	_aura(ci, Vector2.ZERO, 26.0, 0.8, BOLT)
	ci.draw_rect(Rect2(-2, -20, 4, 40), Color("4a3020"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(2, -18), Vector2(16, -24), Vector2(20, -6), Vector2(14, 6), Vector2(2, 0)]), Color("cfd8e0"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-2, -18), Vector2(-12, -22), Vector2(-14, -8), Vector2(-2, -4)]), Color("aab4c0"))
	ci.draw_line(Vector2(6, -14), Vector2(14, -10), Color(RUNE, 1.0), 1.0)
	ci.draw_set_transform(Vector2.ZERO)
