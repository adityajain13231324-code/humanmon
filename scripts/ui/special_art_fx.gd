class_name SpecialArtFX
extends Control
## Hero SPECIAL MOVES (1 PP each): long, screen-filling set pieces drawn in code, in the style of Valgrim's supers.
##
## Every special has an `art` recipe in data/moves/hero_specials.json:
##   style   one of STYLES (how the attack plays out)
##   c1      main colour, c2 hot core colour, c3 accent, sky the colour the screen darkens to
##   motif   the particle shape: orb, shard, petal, flame, star, blade, bolt, leaf, card, feather, bubble, sand, ring, bullet, note
##   shape   a style option (see each style), pattern for domains
## The battle screen adds one, sets the positions and calls `await fx.play()`. `impact` fires once, when the hit lands.
## Two layers: this Control sits BEHIND the fighters and `front` sits on top of everything.
## Reduced motion plays a short calm version: no flashes, no shaking.

signal impact
signal finished

const STYLES := ["beam", "barrage", "meteor", "slash", "domain", "pillar", "vortex", "summon", "rush", "rain", "cyclone"]
const MOTIFS := ["orb", "shard", "petal", "flame", "star", "blade", "bolt", "leaf", "card", "feather", "bubble", "sand", "ring", "bullet", "note"]
## [duration, hit time] for each style.
const TIMING := {
	"beam": [6.2, 3.45], "barrage": [6.4, 4.1], "meteor": [7.0, 4.2], "slash": [6.0, 3.7], "domain": [7.4, 4.6],
	"pillar": [6.2, 3.7], "vortex": [6.6, 3.5], "summon": [7.0, 4.0], "rush": [6.2, 3.9], "rain": [6.6, 3.3],
	"cyclone": [9.4, 7.2],
}

var art: Dictionary = {}
var title := "SPECIAL"
var hero_name := ""
var quick := false
var sheet: Texture2D              # the hero's battle sheet (idle / attack / hurt / defeat rows, 6 frames)
var hero_feet := Vector2(148, 274)
var foe_feet := Vector2(492, 274)
var hero_size := 176.0
## Which side casts it: 0 = your hero (left), 1 = an enemy hero (right). For 1 the battle screen mirrors both layers
## left-right, so every pose and path runs from the caster to its target; the title card is drawn the right way round.
var caster_side := 0
var host: Node
var front: Control
var t := 0.0
var duration := 6.0
var hit_at := 3.5
var style := "beam"
var c1 := Color("7fe6ff")
var c2 := Color("ffffff")
var c3 := Color("ffd36a")
var sky := Color("0a0f2a")
var motif := "orb"
var shape := ""
var _hit_done := false
var _played: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _sparks: Array = []           # {p, v, t, life, c, s, r, w}
var _debris: Array = []
var _hits: Array = []             # barrage strike stars {p, t}
var _ghosts: Array = []           # afterimages {p, t, flip, frame}
var _lines: Array = []            # slash lines {a, b, t}
var _shards: Array = []           # shattered screen pieces
var _cracks: Array = []
var _proj: Array = []             # rain projectiles
var _pillars: Array = []          # {x, t, w, h}
var _orbit: Array = []            # charge particles flying in
var _white := 0.0
var _last_flash := -10.0
var _font: Font
var _hero_hidden := false
var _trail: Array = []            # cyclone: recent blade positions
var _last_cut := -1.0


func hero_center() -> Vector2:
	return hero_feet + Vector2(0, -78)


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
	style = str(art.get("style", "beam"))
	if not TIMING.has(style):
		style = "beam"
	c1 = Color(str(art.get("c1", "7fe6ff")))
	c2 = Color(str(art.get("c2", "ffffff")))
	c3 = Color(str(art.get("c3", "ffd36a")))
	sky = Color(str(art.get("sky", "0a0f2a")))
	motif = str(art.get("motif", "orb"))
	shape = str(art.get("shape", ""))
	var tm: Array = TIMING[style]
	duration = float(tm[0])
	hit_at = float(tm[1])
	if quick:
		duration = 2.4
		hit_at = 1.3
	_rng.seed = hash(title) % 100000


## Plays the whole special. Resolves when it is over; `impact` has fired by then.
func play() -> void:
	set_process(true)
	await finished


# ------------------------------------------------------------------ timing helpers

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


func _env(a0: float, a1: float, b0: float, b1: float) -> float:
	return clampf(minf((t - a0) / maxf(0.01, a1 - a0), (b1 - t) / maxf(0.01, b1 - b0)), 0.0, 1.0)


func _u(a: float, b: float) -> float:
	return clampf((t - a) / maxf(0.01, b - a), 0.0, 1.0)


func _hide_hero(on: bool) -> void:
	_hero_hidden = on
	if host == null:
		return
	var sp: Array = host.get("_sprite")
	if sp.size() > caster_side:
		(sp[caster_side]["root"] as Control).modulate.a = 0.0 if on else 1.0


func _hero_anim(n: String) -> void:
	if host != null and host.has_method("_anim"):
		host.call("_anim", caster_side, n)


# ------------------------------------------------------------------ the clock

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
		s["v"] = (s["v"] as Vector2) * maxf(0.0, 1.0 - delta * 1.6) + Vector2(0, float(s.get("g", 60.0))) * delta
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		s["r"] = float(s["r"]) + float(s["w"]) * delta
		s["t"] = float(s["t"]) + delta
	_sparks = _sparks.filter(func(s): return float(s["t"]) < float(s["life"]))
	for o in _orbit:
		o["t"] = float(o["t"]) + delta
	_orbit = _orbit.filter(func(o): return float(o["t"]) < float(o["life"]))
	for s in _shards:
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		s["v"] = (s["v"] as Vector2) + Vector2(0, 200) * delta
		s["r"] = float(s["r"]) + float(s["w"]) * delta
	_events()
	if not _hit_done and t >= hit_at:
		_hit_done = true
		impact.emit()
	queue_redraw()
	front.queue_redraw()
	if t >= duration:
		set_process(false)
		if _hero_hidden:
			_hide_hero(false)
		finished.emit()


# ------------------------------------------------------------------ particles

func _burst(at: Vector2, n: int, speed: float, col := Color.TRANSPARENT, size := 4.0) -> void:
	for i in n:
		var ang := _rng.randf_range(0, TAU)
		var sp := _rng.randf_range(0.25, 1.0) * speed
		var c := col if col.a > 0.0 else ([c1, c2, c3][i % 3] as Color)
		_sparks.append({"p": at, "v": Vector2(cos(ang), sin(ang) * 0.8) * sp, "t": 0.0, "life": _rng.randf_range(0.5, 1.3),
			"c": c, "s": _rng.randf_range(size * 0.5, size * 1.4), "r": _rng.randf_range(0, TAU), "w": _rng.randf_range(-8, 8)})


## Particles that fly in toward a point (charging).
func _gather(at: Vector2, n: int, radius: float, life := 0.7) -> void:
	for i in n:
		var ang := _rng.randf_range(0, TAU)
		_orbit.append({"to": at, "from": at + Vector2(cos(ang), sin(ang)) * radius * _rng.randf_range(0.6, 1.2), "t": 0.0,
			"life": life * _rng.randf_range(0.7, 1.2), "c": c1 if i % 2 else c2, "s": _rng.randf_range(2.0, 5.0), "r": ang})


func _rocks(at: Vector2, n: int) -> void:
	for i in n:
		_debris.append({"p": at + Vector2(_rng.randf_range(-40, 40), -4), "v": Vector2(_rng.randf_range(-300, 300), _rng.randf_range(-560, -180)),
			"r": _rng.randf_range(0, TAU), "w": _rng.randf_range(-9, 9), "s": _rng.randf_range(3, 9), "t": 0.0})


func _crack_screen(at: Vector2) -> void:
	for i in 11:
		var ang := TAU * i / 11.0 + _rng.randf_range(-0.2, 0.2)
		var pts := PackedVector2Array([at])
		var p := at
		var len := _rng.randf_range(260, 520)
		for s in 7:
			p += Vector2(cos(ang), sin(ang)) * (len / 7.0) + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-14, 14))
			pts.append(p)
		_cracks.append(pts)


func _shatter() -> void:
	for gx in 8:
		for gy in 5:
			var c := Vector2(gx * 80 + 40, gy * 72 + 36)
			_shards.append({"p": c, "v": (c - Vector2(320, 180)).normalized() * _rng.randf_range(60, 220) + Vector2(0, -80),
				"r": 0.0, "w": _rng.randf_range(-3, 3), "s": _rng.randf_range(34, 52), "n": _rng.randi_range(3, 5)})


# ------------------------------------------------------------------ the script of each style

## The element sound under the charge and the hit, from the special's particles.
func _element() -> String:
	match motif:
		"flame":
			return "sp_fire"
		"bolt":
			return "sp_zap"
		"bubble":
			return "sp_water"
		"leaf", "petal", "feather", "sand":
			return "sp_wind"
		"shard":
			return "sp_ice" if c1.b > c1.r else "sp_magic"
	return "sp_magic"


func _hit_sound() -> void:
	_sound(["sp_hit1", "sp_hit2", "sp_hit3"][_rng.randi() % 3])


func _events() -> void:
	var H := hero_center()
	var F := foe_center()
	if _at(0.0, "start"):
		_sound("sp_charge_short" if quick else "sp_whoosh")
	if quick:
		if _at(hit_at - 0.05, "q_hit"):
			_sound("sp_boom")
			_burst(F, 24, 180.0)
		return
	if _at(0.45, "title"):
		_sound("sp_title")
	match style:
		"beam":
			if t > 0.8 and t < 3.0 and _rng.randf() < 0.55:
				_gather(_beam_origin(), 3, 160.0)
			if t > 0.8 and t < 3.1:
				_shake(lerpf(0.5, 5.0, _u(0.8, 3.1)))
			if _at(1.0, "b1"):
				_hero_anim("attack")
				_sound("sp_charge_long")
			if _at(1.6, "b1e"):
				_sound(_element())
			if _at(3.1, "b2"):
				_sound("sp_beam")
				_flash(0.5)
				_shake(10.0)
			if _at(hit_at, "b3"):
				_sound("sp_boom")
				_flash(0.8)
				_shake(18.0)
				_burst(F, 70, 520.0)
				_rocks(foe_feet, 18)
			if t > 3.3 and t < 4.8 and _rng.randf() < 0.6:
				_burst(F + Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-40, 40)), 4, 300.0)
		"barrage":
			if _at(0.9, "r0"):
				_sound("sp_zip")
				_hide_hero(true)
				_burst(H, 30, 260.0)
			if t > 1.1 and t < 3.7:
				var rate := lerpf(0.10, 0.75, _u(1.1, 3.7))
				if _rng.randf() < rate:
					var p := F + Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-80, 60))
					_hits.append({"p": p, "t": t})
					_ghosts.append({"p": p + Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-10, 30)), "t": t,
						"flip": _rng.randf() < 0.5, "frame": _rng.randi_range(2, 5)})
					_burst(p, 5, 180.0)
					_shake(3.0)
					if _rng.randf() < 0.45:
						_hit_sound()
			if _at(1.4, "r0e"):
				_sound(_element())
			if _at(3.75, "r1"):
				_sound("sp_charge_short")
			if _at(hit_at, "r2"):
				_sound("sp_boom")
				_flash(0.8)
				_shake(20.0)
				_burst(F, 80, 560.0)
				_rocks(foe_feet, 20)
				_crack_screen(F)
			if _at(5.2, "r3"):
				_hide_hero(false)
				_sound("sp_zip")
				_burst(H, 20, 200.0)
		"meteor":
			if _at(0.8, "m0"):
				_hero_anim("attack")
				_sound("sp_rumble")
			if _at(1.0, "m0c"):
				_sound("sp_charge_long")
			if _at(2.0, "m0e"):
				_sound(_element())
			if t > 1.0 and t < 3.2 and _rng.randf() < 0.7:
				_gather(_meteor_pos(), 2, 300.0, 0.9)
			if t > 1.0 and t < 4.2:
				_shake(lerpf(1.0, 7.0, _u(1.0, 4.2)))
			if _at(3.05, "m1"):
				_sound("sp_fall")
			if _at(hit_at, "m2"):
				_sound("sp_boom")
				_flash(0.85)
				_shake(22.0)
				_burst(foe_feet, 90, 600.0)
				_rocks(foe_feet, 30)
				_crack_screen(Vector2(foe_feet.x, foe_feet.y - 10))
			if _at(hit_at + 0.4, "m3"):
				_sound("sp_rumble")
		"slash":
			if _at(0.8, "s0"):
				_sound("sp_zip")
				_hide_hero(true)
			if _at(1.0, "s0f"):
				_sound("sp_freeze")
			if t > 1.0 and t < 3.3:
				var want := int(_u(1.0, 3.2) * 26.0)
				while _lines.size() < want:
					var c := F + Vector2(_rng.randf_range(-120, 120), _rng.randf_range(-90, 70))
					var ang := _rng.randf_range(-PI, PI)
					var d := Vector2(cos(ang), sin(ang)) * _rng.randf_range(260, 520)
					_lines.append({"a": c - d, "b": c + d, "t": t})
					if _lines.size() % 3 == 0:
						_sound("sp_slice")
			if _at(3.3, "s1"):
				_sound("sp_charge_short")
			if _at(hit_at, "s2"):
				_sound("sp_shatter")
				_sound("sp_boom")
				_flash(0.85)
				_shake(18.0)
				_shatter()
				_burst(F, 70, 520.0)
			if _at(4.3, "s3"):
				_hide_hero(false)
		"domain":
			if _at(0.7, "d0"):
				_hero_anim("attack")
			if _at(0.95, "d1"):
				_sound("sp_domain_open")
			if _at(2.2, "d1e"):
				_sound(_element())
			if _at(2.5, "d1r"):
				_sound("sp_rumble")
			if t > 2.4 and t < 4.4:
				_shake(lerpf(1.0, 6.0, _u(2.4, 4.4)))
				if _rng.randf() < 0.5:
					_gather(F, 3, 260.0, 0.5)
			if _at(hit_at - 0.35, "d2"):
				_sound("sp_domain_close")
			if _at(hit_at, "d3"):
				_sound("sp_boom")
				_flash(0.85)
				_shake(20.0)
				_burst(F, 90, 600.0)
		"pillar":
			if _at(0.8, "p0"):
				_hero_anim("attack")
				_sound("sp_rumble")
			if _at(1.2, "p0e"):
				_sound(_element())
			if t > 1.0 and t < 3.6:
				_shake(lerpf(1.0, 6.0, _u(1.0, 3.6)))
			for i in 5:
				var at := 1.8 + i * 0.3
				if _at(at, "pp%d" % i):
					var x := lerpf(hero_feet.x + 70, foe_feet.x + 90, float(i) / 4.0) + _rng.randf_range(-20, 20)
					_pillars.append({"x": x, "t": t, "w": _rng.randf_range(22, 34), "big": false})
					_burst(Vector2(x, foe_feet.y), 12, 260.0)
					_sound("sp_erupt")
			if _at(hit_at, "p1"):
				_pillars.append({"x": foe_feet.x, "t": t, "w": 70.0, "big": true})
				_sound("sp_boom")
				_flash(0.85)
				_shake(22.0)
				_burst(foe_feet, 80, 560.0)
				_rocks(foe_feet, 28)
		"vortex":
			if _at(0.7, "v0"):
				_hero_anim("attack")
				_sound("sp_spin")
			if _at(1.0, "v0e"):
				_sound(_element())
			if t > 0.8 and t < 2.4 and _rng.randf() < 0.6:
				_gather(_vortex_pos(), 3, 140.0, 0.5)
			if _at(2.5, "v1"):
				_sound("sp_whoosh")
			if _at(hit_at, "v2"):
				_sound("sp_hit1")
				_sound("sp_wind")
				_flash(0.7)
				_shake(14.0)
			if t > hit_at and t < 5.4:
				_shake(6.0)
				if _rng.randf() < 0.5:
					_gather(F, 2, 220.0, 0.4)
				if _rng.randf() < 0.25:
					_hit_sound()
			if _at(5.4, "v3"):
				_sound("sp_boom")
				_flash(0.6)
				_burst(F, 70, 520.0)
		"summon":
			if _at(0.6, "u0"):
				_sound("sp_rumble")
			if _at(0.85, "u1"):
				_sound("sp_giant")
			if _at(1.8, "u1e"):
				_sound(_element())
			if t > 0.8 and t < 3.0:
				_shake(lerpf(1.0, 5.0, _u(0.8, 3.0)))
			if _at(3.35, "u2"):
				_sound("sp_swing")
			if _at(hit_at, "u3"):
				_sound("sp_boom")
				_flash(0.85)
				_shake(22.0)
				_burst(F, 80, 560.0)
				_rocks(foe_feet, 24)
				_crack_screen(F)
		"rush":
			if _at(0.5, "h0"):
				_sound("sp_charge_long")
			if _at(0.8, "h0e"):
				_sound(_element())
			if t > 0.6 and t < 2.2:
				_shake(lerpf(1.0, 6.0, _u(0.6, 2.2)))
				if _rng.randf() < 0.6:
					_gather(H, 3, 120.0, 0.45)
			if _at(2.2, "h1"):
				_hide_hero(true)
				_sound("sp_comet")
			for i in 3:
				if _at(2.5 + i * 0.4, "hp%d" % i):
					_burst(F, 22, 340.0)
					_shake(9.0)
					_hit_sound()
					_sound("sp_comet")
			if _at(hit_at, "h2"):
				_sound("sp_boom")
				_flash(0.85)
				_shake(24.0)
				_burst(F, 90, 620.0)
				_rocks(foe_feet, 26)
				_crack_screen(F)
			if _at(5.0, "h3"):
				_hide_hero(false)
				_burst(H, 16, 160.0)
		"rain":
			if _at(0.7, "a0"):
				_hero_anim("attack")
				_sound("sp_charge_short")
			if _at(1.1, "a0e"):
				_sound(_element())
			if t > 0.9 and t < 2.8:
				var want := int(_u(0.9, 2.6) * 70.0)
				while _proj.size() < want:
					var ang := _rng.randf_range(0, TAU)
					var r := _rng.randf_range(60, 230)
					_proj.append({"home": Vector2(F.x + cos(ang) * r * 1.3, 60 + sin(ang) * 40 + _rng.randf_range(-20, 30)), "t": t,
						"fire": 2.9 + _rng.randf_range(0.0, 1.5), "to": F + Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-60, 60)), "hit": false})
			for p in _proj:
				var ft := float(p["fire"])
				if not p["hit"] and t >= ft + 0.18:
					p["hit"] = true
					_burst(p["to"], 4, 200.0)
					_shake(5.0)
			if _at(2.9, "a1"):
				_sound("sp_launch")
			if _at(3.1, "a1r"):
				_sound("sp_rattle")
			if _at(4.7, "a2"):
				_sound("sp_boom")
				_flash(0.75)
				_shake(18.0)
				_burst(F, 70, 520.0)
				_rocks(foe_feet, 18)
		"cyclone":
			_events_cyclone(H, F)


# ------------------------------------------------------------------ positions used by several layers

func _beam_origin() -> Vector2:
	return hero_center() + Vector2(52, -6)


func _meteor_pos() -> Vector2:
	var top := Vector2(foe_feet.x - 70, 46)
	var u := _u(3.2, hit_at)
	return top.lerp(foe_center() + Vector2(0, 10), u * u)


func _meteor_r() -> float:
	return lerpf(10.0, 112.0, _u(1.0, 3.0)) * (1.0 - 0.35 * _u(3.2, hit_at))


func _vortex_pos() -> Vector2:
	var start := hero_center() + Vector2(40, -60)
	if t < 2.5:
		return start
	var u := _u(2.5, hit_at)
	return start.lerp(foe_center(), u) + Vector2(0, -sin(u * PI) * 60.0)


# ------------------------------------------------------------------ drawing helpers

## One particle shape. Everything is drawn from simple polygons, so every hero gets its own look from colours and motif.
func draw_motif(ci: CanvasItem, kind: String, p: Vector2, s: float, rot: float, col: Color, a := 1.0) -> void:
	var c := Color(col, col.a * a)
	var d := Vector2(cos(rot), sin(rot))
	var n := d.orthogonal()
	match kind:
		"shard":
			ci.draw_colored_polygon(PackedVector2Array([p + d * s * 1.6, p + n * s * 0.5, p - d * s * 1.2, p - n * s * 0.5]), c)
		"petal":
			ci.draw_colored_polygon(PackedVector2Array([p + d * s, p + n * s * 0.6 + d * s * 0.1, p - d * s * 0.7, p - n * s * 0.6 + d * s * 0.1]), c)
		"flame":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 2.0), p + Vector2(s * 0.8, 0), p + Vector2(0, s * 0.7), p + Vector2(-s * 0.8, 0)]), c)
			ci.draw_circle(p + Vector2(0, -s * 0.1), s * 0.4, Color(c2, a))
		"star":
			for k in 2:
				var dd := d.rotated(k * PI / 2.0)
				ci.draw_colored_polygon(PackedVector2Array([p + dd * s * 1.8, p + dd.orthogonal() * s * 0.3, p - dd * s * 1.8, p - dd.orthogonal() * s * 0.3]), c)
		"blade":
			ci.draw_colored_polygon(PackedVector2Array([p + d * s * 3.0, p + n * s * 0.35, p - d * s * 1.0, p - n * s * 0.35]), c)
			ci.draw_line(p - d * s * 1.0, p - d * s * 1.6, Color(c3, a), 2.0)
		"bolt":
			var pts := PackedVector2Array([p - d * s * 1.6, p - d * s * 0.3 + n * s * 0.6, p + d * s * 0.3 - n * s * 0.6, p + d * s * 1.6])
			ci.draw_polyline(pts, c, 2.0)
		"leaf":
			ci.draw_colored_polygon(PackedVector2Array([p + d * s * 1.4, p + n * s * 0.6, p - d * s * 1.4, p - n * s * 0.6]), c)
			ci.draw_line(p - d * s * 1.2, p + d * s * 1.2, Color(c2, a * 0.8), 1.0)
		"card":
			ci.draw_colored_polygon(PackedVector2Array([p + d * s + n * s * 0.7, p + d * s - n * s * 0.7, p - d * s - n * s * 0.7, p - d * s + n * s * 0.7]), c)
			ci.draw_circle(p, s * 0.3, Color(c3, a))
		"feather":
			ci.draw_colored_polygon(PackedVector2Array([p + d * s * 2.0, p + n * s * 0.45, p - d * s * 1.2, p - n * s * 0.45]), c)
			ci.draw_line(p - d * s * 1.6, p + d * s * 2.0, Color(c2, a), 1.0)
		"bubble":
			ci.draw_arc(p, s, 0, TAU, 14, c, 1.5)
			ci.draw_circle(p + Vector2(-s * 0.3, -s * 0.3), s * 0.25, Color(c2, a))
		"sand":
			ci.draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), c)
		"ring":
			ci.draw_arc(p, s * 1.2, rot, rot + TAU * 0.75, 12, c, 2.0)
		"bullet":
			ci.draw_line(p - d * s * 2.4, p + d * s * 0.6, Color(c, c.a * 0.4), s * 0.8)
			ci.draw_circle(p + d * s * 0.6, s * 0.45, Color(c2, a))
		"note":
			ci.draw_circle(p, s * 0.55, c)
			ci.draw_line(p + Vector2(s * 0.5, 0), p + Vector2(s * 0.5, -s * 1.8), c, 1.5)
		_:
			ci.draw_circle(p, s, Color(c, c.a * 0.35))
			ci.draw_circle(p, s * 0.55, Color(c2, a))


func _glow(ci: CanvasItem, at: Vector2, r: float, a: float, col: Color) -> void:
	if r <= 0.0 or a <= 0.0:
		return
	for i in 5:
		ci.draw_circle(at, r * (1.0 - i * 0.16), Color(col, a * 0.08 * (i + 1)))


func _shock(ci: CanvasItem, at: Vector2, since: float, dur: float, r1: float, squash := 0.32) -> void:
	if since < 0.0 or since > dur:
		return
	var k := since / dur
	var r := lerpf(10.0, r1, 1.0 - pow(1.0 - k, 3.0))
	ci.draw_set_transform(at, 0.0, Vector2(1.0, squash))
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 72, Color(c1, 0.35 * (1.0 - k)), 18.0 * (1.0 - k) + 2.0)
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 72, Color(c2, 0.9 * (1.0 - k)), 3.0)
	ci.draw_arc(Vector2.ZERO, r * 0.7, 0, TAU, 64, Color(c3, 0.6 * (1.0 - k)), 2.0)
	ci.draw_set_transform(Vector2.ZERO)


func _sky(ci: CanvasItem, k: float) -> void:
	if k <= 0.0:
		return
	ci.draw_rect(Rect2(-40, -40, 720, 440), Color(sky, 0.84 * k))
	for i in 8:
		ci.draw_rect(Rect2(-40, -40 + i * 18, 720, 18), Color(0, 0, 0, 0.045 * k * (8 - i)))
	# slow drifting motes in the main colour, so the darkened field still feels alive
	for i in 26:
		var x := fposmod(i * 97.0 + t * (12.0 + i % 5 * 6.0), 700.0) - 30.0
		var y := fposmod(i * 53.0 - t * (8.0 + i % 3 * 7.0), 380.0)
		draw_motif(ci, motif, Vector2(x, y), 2.0 + i % 3, t + i, c1, 0.25 * k)


func _speed_lines(ci: CanvasItem, center: Vector2, a: float, n := 36) -> void:
	if a <= 0.0:
		return
	for i in n:
		var ang := TAU * i / n + fmod(i * 1.7, 0.2)
		var r0 := 140.0 + fmod(i * 37.0 + t * 900.0, 120.0)
		var dir := Vector2(cos(ang), sin(ang))
		ci.draw_line(center + dir * r0, center + dir * (r0 + 220.0), Color(1, 1, 1, 0.18 * a), 2.0)


func _bars(ci: CanvasItem, k: float) -> void:
	var h := 30.0 * k
	ci.draw_rect(Rect2(-40, -40, 720, 40 + h), Color.BLACK)
	ci.draw_rect(Rect2(-40, 360 - h, 720, h + 40), Color.BLACK)


func _title_card(ci: CanvasItem, start: float) -> void:
	var lt := t - start
	if lt < 0.0 or lt > 1.9:
		return
	var a := clampf(minf(lt / 0.12, (1.9 - lt) / 0.35), 0.0, 1.0)
	var slide := 0.0 if quick else pow(maxf(0.0, 1.0 - lt / 0.22), 3.0) * 420.0
	if caster_side == 1:
		ci.draw_set_transform(Vector2((ci as Control).size.x, 0), 0.0, Vector2(-1, 1))   # undo the mirror for the words
	var fs := 30 if title.length() <= 16 else 24
	var w := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(maxf(30.0, 620 - w) + slide, 80)
	var bx := minf(pos.x, 600.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bx - 40, 48), Vector2(680, 44), Vector2(680, 92), Vector2(bx - 58, 96)]), Color(sky.darkened(0.6), 0.82 * a))
	ci.draw_line(Vector2(bx - 50, 95), Vector2(680, 91), Color(c1, a), 2.0)
	ci.draw_string_outline(_font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.02, 0.03, 0.08, a))
	ci.draw_string(_font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c2.lerp(c1, 0.25), a))
	ci.draw_string(_font, pos + Vector2(2, -32), hero_name.to_upper() + "  ·  SPECIAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(c3, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A frame of the hero's own sheet, drawn at their battle size. Faces right unless flip.
func _pose(ci: CanvasItem, row: int, frame: int, feet: Vector2, sc := 1.0, flip := false, alpha := 1.0, tint := Color.WHITE, rot := 0.0) -> void:
	if sheet == null:
		ci.draw_circle(feet + Vector2(0, -60) * sc, 26.0 * sc, Color(tint, alpha * 0.8))
		return
	var fw := sheet.get_width() / 6.0
	var fh := sheet.get_height() / 4.0
	var src := Rect2((frame % 6) * fw, row * fh, fw, fh)
	var size := hero_size * sc
	ci.draw_set_transform(feet, rot, Vector2(-1.0 if flip else 1.0, 1.0))
	ci.draw_texture_rect_region(sheet, Rect2(-size * 0.5, -size + 6.0 * sc, size, size), src, Color(tint, alpha))
	ci.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ the back layer (behind the fighters)

func _draw() -> void:
	var k := _env(0.0, 0.5, duration - 0.7, duration)
	_sky(self, k * (0.6 if quick else 1.0))
	if quick:
		_glow(self, foe_center(), 90.0, _env(0.6, hit_at, hit_at + 0.2, duration), c1)
		return
	var H := hero_center()
	var F := foe_center()
	match style:
		"beam":
			_glow(self, H, 110.0, _env(0.8, 2.4, 4.6, 5.6), c1)
		"barrage":
			_speed_lines(self, F, _env(1.1, 1.6, 3.6, 4.0))
			for g in _ghosts:
				var age := t - float(g["t"])
				if age < 0.35:
					_pose(self, 1, int(g["frame"]), g["p"] + Vector2(0, 80), 0.9, bool(g["flip"]), 0.6 * (1.0 - age / 0.35), c1.lerp(Color.WHITE, 0.5))
		"meteor":
			var mp := _meteor_pos()
			if t > 1.0 and t < hit_at:
				# streams of light pulled up from the ground into the sphere
				for i in 10:
					var x := 40.0 + i * 64.0
					var u := fposmod(t * 1.2 + i * 0.13, 1.0)
					var p := Vector2(x, 330).lerp(mp, u)
					draw_motif(self, motif, p, 3.0, t * 3.0 + i, c1, 0.7 * (1.0 - u))
		"domain":
			_front_domain(self, H, F)
		"pillar":
			var g := _env(1.0, 2.0, 4.4, 5.4)
			if g > 0.0:
				var reach := _u(1.0, 2.4)
				for i in 6:
					var e := hero_feet.lerp(foe_feet + Vector2(80, 0), reach) + Vector2(0, (i - 2.5) * 7.0)
					draw_polyline(_jag(hero_feet + Vector2(20, (i - 2.5) * 4.0), e, 400 + i, 0.08), Color(c1, 0.8 * g), 2.0)
				_glow(self, foe_feet + Vector2(0, -6), 70.0 * reach, 0.8 * g, c1)
		"summon":
			_draw_avatar(self)
		"cyclone":
			_cyclone_layer(self, false)
		"rush":
			var a := _env(0.6, 1.6, 2.2, 2.4)
			_glow(self, H, 120.0, a, c1)
			if a > 0.0:
				for i in 10:
					var ang := TAU * i / 10.0 + t * 4.0
					draw_motif(self, motif, H + Vector2(cos(ang) * 50, sin(ang) * 70 - 10), 6.0, ang, c1, 0.8 * a)
	# debris (behind the fighters so they stay readable)
	for d in _debris:
		var a := clampf(2.4 - float(d["t"]), 0.0, 1.0)
		var s := float(d["s"])
		draw_set_transform(d["p"], float(d["r"]), Vector2.ONE)
		draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), Color(0.16, 0.14, 0.16, a))
		draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s * 0.4), Color(c1.darkened(0.4), a))
		draw_set_transform(Vector2.ZERO)


## A jagged line (cracks in the ground, energy paths). Same seed, same shape.
func _jag(a: Vector2, b: Vector2, seed: int, jag := 0.18, levels := 4) -> PackedVector2Array:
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


## SUMMON: a giant spirit rises behind the hero and strikes. shape "avatar" (a giant warrior) or "dragon" (a serpent).
func _draw_avatar(ci: CanvasItem) -> void:
	var rise := _env(0.8, 2.6, duration - 1.6, duration - 0.6)
	if rise <= 0.0:
		return
	var base := hero_feet + Vector2(-6, lerpf(240.0, -24.0, pow(_u(0.8, 2.6), 0.7)))
	var col := Color(c1, 0.38 * rise)
	var edge := Color(c2, 0.9 * rise)
	if shape == "dragon":
		# a long body that coils up behind the hero, then lunges across at the foe
		var lunge := _u(3.4, hit_at)
		var head := (hero_center() + Vector2(-30, -150)).lerp(foe_center(), lunge * lunge)
		var pts: Array = []
		for i in 26:
			var u := float(i) / 25.0
			var p := head.lerp(hero_feet + Vector2(-80, 60), u) + Vector2(sin(u * 9.0 - t * 5.0) * 40.0 * (1.0 - lunge * 0.6), cos(u * 7.0 - t * 4.0) * 26.0)
			pts.append(p)
		for i in range(pts.size() - 1, -1, -1):
			var r := lerpf(26.0, 8.0, float(i) / 25.0)
			ci.draw_circle(pts[i], r + 4.0, Color(c1.darkened(0.3), 0.5 * rise))
			ci.draw_circle(pts[i], r, col)
			if i % 3 == 0:
				ci.draw_arc(pts[i], r, PI * 1.1, PI * 1.9, 8, edge, 2.0)
		var hd: Vector2 = pts[0]
		var dir := ((pts[0] as Vector2) - (pts[1] as Vector2)).normalized()
		var n := dir.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([hd + dir * 46, hd + n * 24, hd - dir * 16 + n * 30, hd - dir * 10, hd - dir * 16 - n * 30, hd - n * 24]), Color(c1, 0.75 * rise))
		ci.draw_circle(hd + dir * 10 + n * 10, 5, Color(c3, rise))
		ci.draw_line(hd - dir * 8 + n * 26, hd - dir * 50 + n * 54, edge, 3.0)
		ci.draw_line(hd - dir * 8 - n * 26, hd - dir * 50 - n * 54, edge, 3.0)
		return
	# a giant warrior made of light: shoulders, a head, ribs, and a raised arm that comes down on the foe
	var head := base + Vector2(0, -150)
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-110, -100), base + Vector2(110, -100), base + Vector2(70, 40), base + Vector2(-70, 40)]), col)
	ci.draw_circle(head, 44, col)
	ci.draw_arc(head, 44, 0, TAU, 32, edge, 2.0)
	ci.draw_circle(head + Vector2(16, -4), 6, Color(c3, rise))
	ci.draw_circle(head + Vector2(-12, -4), 6, Color(c3, rise))
	for i in 4:
		var y := -80 + i * 26
		ci.draw_arc(base + Vector2(0, y), 70 - i * 6, PI * 1.15, PI * 1.85, 10, edge, 2.0)
	var swing := _u(3.3, hit_at)
	var shoulder := base + Vector2(90, -96)
	var aim := foe_center() - shoulder
	var reach := aim.length() - (0.0 if shape == "sword" else 30.0)
	if shape == "sword":
		reach *= 0.55
	var ang_hit := aim.angle()
	var ang := lerpf(-2.3, ang_hit, swing * swing) if t < hit_at + 0.6 else lerpf(ang_hit, -1.0, _u(hit_at + 0.6, duration - 0.6))
	var hand := shoulder + Vector2(cos(ang), sin(ang)) * reach
	_glow(ci, base + Vector2(0, -60), 200.0, rise * 0.6, c1)
	ci.draw_line(shoulder, hand, col, 46.0)
	ci.draw_line(shoulder, hand, edge, 2.0)
	if shape == "sword":
		var d := (hand - shoulder).normalized()
		ci.draw_colored_polygon(PackedVector2Array([hand - d.orthogonal() * 14, hand + d * reach * 0.95, hand + d.orthogonal() * 14]), Color(c2, 0.8 * rise))
		ci.draw_line(hand - d.orthogonal() * 26, hand + d.orthogonal() * 26, Color(c3, rise), 6.0)
	else:
		ci.draw_circle(hand, 40, Color(c1, 0.7 * rise))
		ci.draw_arc(hand, 40, 0, TAU, 24, edge, 3.0)


# ------------------------------------------------------------------ the front layer (over everything)

func _draw_front() -> void:
	var ci := front
	var H := hero_center()
	var F := foe_center()
	if quick:
		var q := _env(0.8, hit_at, hit_at + 0.1, duration - 0.3)
		_glow(ci, F, 60.0, q, c2)
		draw_motif(ci, motif, F, 14.0 * q, t, c1, q)
		_title_card(ci, 0.1)
		_draw_sparks(ci)
		return
	match style:
		"beam":
			_front_beam(ci, H, F)
		"barrage":
			for h in _hits:
				var age := t - float(h["t"])
				if age < 0.25:
					draw_motif(ci, "star", h["p"], 14.0 * (1.0 - age / 0.25) + 4.0, float(h["t"]) * 7.0, c2, 1.0 - age / 0.25)
			if t > 3.7 and t < hit_at + 0.1:
				var u := _u(3.7, hit_at)
				_pose(ci, 1, 4, F + Vector2(-70 + u * 40, 70 - (1.0 - u) * 120.0), 1.15, false, 1.0, c1.lerp(Color.WHITE, 0.7))
				_glow(ci, F + Vector2(-20, -10), 80.0 * u, u, c1)
			_shock(ci, foe_feet, t - hit_at, 0.9, 420.0, 0.3)
			_shock(ci, F, t - hit_at - 0.12, 1.0, 520.0, 1.0)
		"meteor":
			if t > 1.0 and t < hit_at + 0.05:
				var mp := _meteor_pos()
				var r := _meteor_r()
				_glow(ci, mp, r * 1.8, 0.9, c1)
				if shape == "rock":
					ci.draw_circle(mp, r, c1.darkened(0.5))
					ci.draw_circle(mp + Vector2(-r * 0.3, -r * 0.2), r * 0.22, c1.darkened(0.7))
					ci.draw_circle(mp + Vector2(r * 0.35, r * 0.25), r * 0.16, c1.darkened(0.7))
					ci.draw_arc(mp, r, -PI * 0.9, -PI * 0.1, 24, Color(c2, 0.8), 3.0)
				else:
					ci.draw_circle(mp, r, Color(c1, 0.85))
					ci.draw_circle(mp, r * 0.72, Color(c2, 0.9))
					for i in 3:
						ci.draw_arc(mp, r * (0.4 + i * 0.2), t * (2 + i), t * (2 + i) + 2.4, 20, Color(c1, 0.9), 2.0)
				if t > 3.2:
					var back := (mp - Vector2(foe_feet.x - 70, 46)).normalized()
					for i in 8:
						ci.draw_line(mp - back * r * 0.8 + back.orthogonal() * (i - 3.5) * r * 0.22, mp - back * (r * 2.6 + i * 18.0), Color(c3, 0.5), 3.0)
			var e := t - hit_at
			if e >= 0.0 and e < 1.6:
				var rr := lerpf(40.0, 380.0, 1.0 - pow(1.0 - minf(1.0, e / 0.7), 3.0))
				ci.draw_circle(foe_feet + Vector2(0, -20), rr, Color(c2, 0.55 * (1.0 - e / 1.6)))
				ci.draw_circle(foe_feet + Vector2(0, -20), rr * 0.6, Color(c1, 0.5 * (1.0 - e / 1.6)))
			_shock(ci, foe_feet, t - hit_at, 1.1, 560.0, 0.3)
		"slash":
			var mono := _env(1.0, 1.15, hit_at, hit_at + 0.2)
			if mono > 0.0:
				ci.draw_rect(Rect2(-40, -40, 720, 440), Color(0, 0, 0, 0.55 * mono))
			for l in _lines:
				var age := t - float(l["t"])
				var grow := clampf(age / 0.08, 0.0, 1.0)
				var a: Vector2 = l["a"]
				var b: Vector2 = l["b"]
				var lit := 1.0 if t < hit_at else maxf(0.0, 1.0 - (t - hit_at) / 0.5)
				ci.draw_line(a, a.lerp(b, grow), Color(c1, 0.5 * lit), 5.0)
				ci.draw_line(a, a.lerp(b, grow), Color(c2, lit), 1.5)
			if t > 0.8 and t < 1.0:
				ci.draw_line(H, F + Vector2(200, 0), Color(c2, 0.7), 10.0 * (1.0 - _u(0.8, 1.0)))
			if t > 1.0 and t < hit_at + 0.6:
				_pose(ci, 1, 5, foe_feet + Vector2(120, 0), 1.0, true, 1.0, Color(c2, 1.0).lerp(Color.WHITE, 0.6) if t < hit_at else Color.WHITE)
			for s in _shards:
				var a2 := clampf(1.0 - (t - hit_at) / 1.6, 0.0, 1.0)
				var pts := PackedVector2Array()
				var nn := int(s["n"])
				for i in nn:
					var ang := float(s["r"]) + TAU * i / nn
					pts.append((s["p"] as Vector2) + Vector2(cos(ang), sin(ang)) * float(s["s"]) * (0.7 + 0.3 * ((i * 7) % 3) / 2.0))
				ci.draw_colored_polygon(pts, Color(c1.darkened(0.2), 0.35 * a2))
				ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(c2, 0.8 * a2), 1.0)
			_shock(ci, F, t - hit_at, 0.8, 480.0, 1.0)
		"domain":
			_domain_edge(ci, H, F)
		"pillar":
			for p in _pillars:
				var age := t - float(p["t"])
				var big := bool(p["big"])
				var life := 1.8 if big else 0.9
				if age < 0.0 or age > life:
					continue
				var up := minf(1.0, age / 0.18)
				var fade := 1.0 - maxf(0.0, (age - life * 0.6) / (life * 0.4))
				var x := float(p["x"])
				var w := float(p["w"]) * (1.0 + (sin(age * 30.0) * 0.06))
				var top := foe_feet.y - (420.0 if big else 200.0) * up
				if shape == "spikes":
					for j in (5 if big else 3):
						var ox := (j - (2 if big else 1)) * w * 0.5
						var hh := (foe_feet.y - top) * (1.0 - absf(ox) / (w * 1.6))
						ci.draw_colored_polygon(PackedVector2Array([Vector2(x + ox - w * 0.3, foe_feet.y + 6), Vector2(x + ox, foe_feet.y - hh), Vector2(x + ox + w * 0.3, foe_feet.y + 6)]), Color(c1, 0.85 * fade))
						ci.draw_line(Vector2(x + ox, foe_feet.y - hh), Vector2(x + ox - w * 0.1, foe_feet.y), Color(c2, 0.8 * fade), 2.0)
				else:
					ci.draw_rect(Rect2(x - w * 0.8, top, w * 1.6, foe_feet.y - top + 8), Color(c1, 0.35 * fade))
					ci.draw_rect(Rect2(x - w * 0.5, top, w, foe_feet.y - top + 8), Color(c1, 0.8 * fade))
					ci.draw_rect(Rect2(x - w * 0.2, top, w * 0.4, foe_feet.y - top + 8), Color(c2, 0.95 * fade))
					for j in 4:
						var yy := foe_feet.y - fposmod(age * 600.0 + j * 60.0, foe_feet.y - top + 1.0)
						draw_motif(ci, motif, Vector2(x + sin(j * 2.0 + age * 9.0) * w * 0.4, yy), 5.0, age * 5.0 + j, c2, fade)
				if big:
					_glow(ci, Vector2(x, foe_feet.y - 40), 140.0, fade * 0.9, c1)
			_shock(ci, foe_feet, t - hit_at, 1.0, 520.0, 0.3)
		"vortex":
			_front_vortex(ci, F)
		"summon":
			_shock(ci, F, t - hit_at, 1.0, 520.0, 1.0)
			_shock(ci, foe_feet, t - hit_at - 0.1, 1.1, 600.0, 0.3)
		"rush":
			_front_rush(ci, H, F)
		"rain":
			_front_rain(ci, F)
		"cyclone":
			_cyclone_layer(ci, true)
	# charge particles flying in
	for o in _orbit:
		var u := float(o["t"]) / float(o["life"])
		var p := (o["from"] as Vector2).lerp(o["to"], u * u)
		draw_motif(ci, motif, p, float(o["s"]) * (1.0 - u * 0.5), float(o["r"]) + u * 4.0, o["c"], 0.4 + 0.6 * u)
	_draw_sparks(ci)
	for c in _cracks:
		var a := clampf(1.0 - (t - hit_at) / 2.2, 0.0, 1.0)
		ci.draw_polyline(c, Color(0, 0, 0, 0.5 * a), 4.0)
		ci.draw_polyline(c, Color(c2, 0.8 * a), 1.5)
	_bars(ci, _env(0.2, 0.6, duration - 0.6, duration - 0.1))
	_title_card(ci, 0.45)
	if _white > 0.0:
		ci.draw_rect(Rect2(-40, -40, 720, 440), Color(c2.lerp(Color.WHITE, 0.6), _white))


func _draw_sparks(ci: CanvasItem) -> void:
	for s in _sparks:
		var a := 1.0 - float(s["t"]) / float(s["life"])
		draw_motif(ci, motif if int(float(s["s"]) * 10) % 2 == 0 else "orb", s["p"], float(s["s"]), float(s["r"]), s["c"], a)


func _front_beam(ci: CanvasItem, H: Vector2, F: Vector2) -> void:
	var o := _beam_origin()
	var charge := _env(0.9, 3.0, 3.1, 3.3)
	if charge > 0.0:
		var r := 30.0 * charge + sin(t * 30.0) * 2.0
		_glow(ci, o, r * 3.0, charge, c1)
		ci.draw_circle(o, r, Color(c1, 0.9))
		ci.draw_circle(o, r * 0.6, c2)
		for i in 3:
			var rr := r * (1.6 + i * 0.5) + fmod(t * 60.0, 20.0)
			ci.draw_arc(o, rr, t * (3 + i), t * (3 + i) + 4.0, 24, Color(c1, 0.6 * charge), 2.0)
	var on := _env(3.1, 3.25, 4.7, 5.3)
	if on > 0.0:
		var end := Vector2(720, F.y + (F.y - o.y) * 0.4)
		var dir := (end - o).normalized()
		var n := dir.orthogonal()
		var w := 46.0 * on + sin(t * 40.0) * 4.0
		ci.draw_colored_polygon(PackedVector2Array([o + n * w * 0.5, end + n * w * 1.1, end - n * w * 1.1, o - n * w * 0.5]), Color(c1, 0.45 * on))
		ci.draw_colored_polygon(PackedVector2Array([o + n * w * 0.3, end + n * w * 0.7, end - n * w * 0.7, o - n * w * 0.3]), Color(c1, 0.85 * on))
		ci.draw_colored_polygon(PackedVector2Array([o + n * w * 0.12, end + n * w * 0.28, end - n * w * 0.28, o - n * w * 0.12]), Color(c2, on))
		for i in 8:
			var u := fposmod(t * 3.0 + i * 0.125, 1.0)
			var p := o.lerp(end, u) + n * sin(i * 3.1 + t * 20.0) * w * 0.9
			ci.draw_line(p, p - dir * 40.0, Color(c3, 0.8 * on), 2.0)
		_glow(ci, o, 60.0, on, c2)
		_glow(ci, F, 140.0 * on, on, c1)
	_shock(ci, F, t - hit_at, 1.0, 520.0, 1.0)
	_shock(ci, foe_feet, t - hit_at - 0.1, 1.0, 480.0, 0.3)


## DOMAIN: a sphere grows from the hero and swallows the whole field; inside, a world of its own; then it all lands on the foe.
## pattern: void (stars and a galaxy), shrine (red rays and blades), eye (rings that watch), clock (stopped time), bloom (petals)
func _front_domain(ci: CanvasItem, H: Vector2, F: Vector2) -> void:
	var grow := _u(1.0, 2.2)
	var close := _u(hit_at - 0.3, hit_at)
	var out := _env(1.0, 2.2, hit_at, hit_at + 0.4)
	if out <= 0.0:
		return
	var c := H.lerp(F, close)
	var r := lerpf(10.0, 760.0, grow * grow) * (1.0 - close * 0.96)
	ci.draw_circle(c, r, Color(sky.darkened(0.5), 0.92 * out))
	var pattern := shape if shape != "" else "void"
	var spin := t * 0.6
	match pattern:
		"shrine":
			for i in 24:
				var ang := TAU * i / 24.0 + spin * 0.3
				ci.draw_line(c, c + Vector2(cos(ang), sin(ang)) * r, Color(c1, 0.35 * out), 3.0)
			for i in 30:
				var p := c + Vector2(fposmod(i * 83.0 + t * 260.0, 700.0) - 350.0, fposmod(i * 41.0, 340.0) - 170.0)
				if p.distance_to(c) < r:
					draw_motif(ci, "blade", p, 6.0, -0.6, c2, out)
		"eye":
			for i in 7:
				ci.draw_arc(c, r * (0.12 + i * 0.13), 0, TAU, 48, Color(c1, 0.6 * out), 2.0)
			for i in 9:
				var ang := TAU * i / 9.0 + spin
				var p := c + Vector2(cos(ang), sin(ang)) * minf(r * 0.6, 150.0)
				ci.draw_circle(p, 14.0, Color(c1, 0.8 * out))
				ci.draw_circle(p, 6.0, Color(c3, out))
		"clock":
			for i in 12:
				var ang := TAU * i / 12.0
				var p := c + Vector2(cos(ang), sin(ang)) * minf(r * 0.7, 160.0)
				ci.draw_line(p, p + Vector2(cos(ang), sin(ang)) * 16.0, Color(c2, out), 3.0)
			ci.draw_arc(c, minf(r * 0.78, 180.0), 0, TAU, 60, Color(c1, 0.8 * out), 3.0)
			var hand := -PI / 2.0 + (0.0 if t > 2.4 and t < hit_at - 0.4 else t * 6.0)
			ci.draw_line(c, c + Vector2(cos(hand), sin(hand)) * minf(r * 0.6, 140.0), Color(c3, out), 4.0)
			ci.draw_line(c, c + Vector2(cos(hand * 0.2), sin(hand * 0.2)) * minf(r * 0.4, 90.0), Color(c2, out), 6.0)
		"bloom":
			for i in 40:
				var ang := TAU * i / 40.0 + spin
				var rr := fposmod(i * 37.0 + t * 80.0, maxf(1.0, minf(r, 360.0)))
				draw_motif(ci, "petal", c + Vector2(cos(ang), sin(ang)) * rr, 7.0, ang + t, c1 if i % 2 else c3, out)
		_:
			for i in 70:
				var p := c + Vector2(fposmod(i * 97.0, 700.0) - 350.0, fposmod(i * 61.0, 360.0) - 180.0)
				if p.distance_to(c) < r:
					var tw := 0.5 + 0.5 * sin(t * 4.0 + i)
					ci.draw_circle(p, 1.0 + (i % 3), Color(c2, out * tw))
			for arm in 3:
				for j in 30:
					var rr := j * 6.0
					var ang := arm * TAU / 3.0 + rr * 0.03 + t * 1.5
					ci.draw_circle(c + Vector2(cos(ang) * rr * 1.6, sin(ang) * rr * 0.6), 8.0 - j * 0.2, Color(c1, 0.4 * out * (1.0 - j / 30.0)))
	if grow > 0.5 and close < 0.5:
		_glow(ci, F, 70.0, out * 0.7, c3)
		_glow(ci, H, 70.0, out * 0.5, c1)


## The rim of the domain, drawn over the fighters, and the blast when it closes on the foe.
func _domain_edge(ci: CanvasItem, H: Vector2, F: Vector2) -> void:
	var grow := _u(1.0, 2.2)
	var close := _u(hit_at - 0.3, hit_at)
	var out := _env(1.0, 2.2, hit_at, hit_at + 0.4)
	if out > 0.0:
		var c := H.lerp(F, close)
		var r := lerpf(10.0, 760.0, grow * grow) * (1.0 - close * 0.96)
		ci.draw_arc(c, r, 0, TAU, 96, Color(c2, out), 3.0)
		ci.draw_arc(c, r + 8.0, 0, TAU, 96, Color(c1, 0.5 * out), 6.0)
		if close > 0.0:
			_glow(ci, c, r * 1.3, close, c2)
	var e := t - hit_at
	if e >= 0.0 and e < 1.2:
		ci.draw_circle(F, lerpf(30.0, 300.0, minf(1.0, e / 0.5)), Color(c2, 0.5 * (1.0 - e / 1.2)))
	_shock(ci, F, e, 1.1, 560.0, 1.0)


## VORTEX: the hero shapes a spinning disc (shape "shuriken" has blades, otherwise a swirling ball), throws it, and it
## swells into a storm around the foe.
func _front_vortex(ci: CanvasItem, F: Vector2) -> void:
	var p := _vortex_pos()
	var grow := _env(0.8, 2.2, hit_at, hit_at + 0.05)
	if grow > 0.0:
		var r := 30.0 * grow
		_glow(ci, p, r * 2.4, grow, c1)
		ci.draw_circle(p, r, Color(c1, 0.8))
		ci.draw_circle(p, r * 0.5, c2)
		for i in 4:
			var ang := t * 14.0 + TAU * i / 4.0
			if shape == "shuriken":
				var d := Vector2(cos(ang), sin(ang))
				ci.draw_colored_polygon(PackedVector2Array([p + d * r * 0.6 + d.orthogonal() * r * 0.3, p + d * r * 2.6, p + d * r * 0.6 - d.orthogonal() * r * 0.3]), Color(c2, 0.85))
			else:
				ci.draw_arc(p, r * (0.7 + i * 0.12), ang, ang + 2.2, 16, Color(c2, 0.8), 2.0)
	var storm := _env(hit_at, hit_at + 0.4, 5.3, 5.6)
	if storm > 0.0:
		var R := 150.0 * storm + sin(t * 20.0) * 6.0
		_glow(ci, F, R * 1.6, storm, c1)
		for arm in 5:
			for j in 28:
				var rr := j * R / 28.0
				var ang := arm * TAU / 5.0 + rr * 0.045 - t * 9.0
				ci.draw_circle(F + Vector2(cos(ang) * rr * 1.2, sin(ang) * rr * 0.9), 9.0 - j * 0.25, Color(c1 if j % 2 else c2, 0.55 * storm * (1.0 - j / 32.0)))
		ci.draw_arc(F, R * 1.2, 0, TAU, 64, Color(c2, 0.7 * storm), 2.0)
	_shock(ci, F, t - 5.4, 1.0, 560.0, 1.0)


## RUSH: the hero charges, then streaks through the foe as a comet three times, then the last blow.
func _front_rush(ci: CanvasItem, H: Vector2, F: Vector2) -> void:
	if t > 2.2 and t < hit_at:
		var lt := t - 2.2
		var leg := int(lt / 0.4)
		var u := fmod(lt, 0.4) / 0.4
		var a := Vector2(-60, F.y - 40 + leg * 30) if leg % 2 == 0 else Vector2(700, F.y + 30 - leg * 20)
		var b := Vector2(700, F.y + 20 - leg * 10) if leg % 2 == 0 else Vector2(-60, F.y - 30 + leg * 10)
		if leg >= 3:
			a = Vector2(-80, H.y - 40)
			b = F
			u = minf(1.0, (lt - 1.2) / maxf(0.05, hit_at - 3.4))
		var p := a.lerp(b, u)
		var dir := (b - a).normalized()
		for i in 12:
			var q := p - dir * i * 22.0
			ci.draw_circle(q, 22.0 - i * 1.6, Color(c1, 0.55 * (1.0 - i / 12.0)))
		ci.draw_circle(p, 16.0, c2)
		_pose(ci, 1, 3, p + Vector2(0, 60), 0.85, dir.x < 0.0, 0.9, c2)
		for i in 6:
			var off := dir.orthogonal() * (i - 2.5) * 18.0
			ci.draw_line(p - dir * 60.0 + off, p - dir * 260.0 + off, Color(1, 1, 1, 0.25), 2.0)
	var e := t - hit_at
	if e >= 0.0 and e < 0.6:
		_pose(ci, 1, 5, F + Vector2(-70, 80), 1.1, false, 1.0 - e / 0.6)
	_speed_lines(ci, F, _env(hit_at, hit_at + 0.05, hit_at + 0.6, hit_at + 1.0), 48)
	_shock(ci, F, e, 1.0, 600.0, 1.0)
	_shock(ci, foe_feet, e - 0.1, 1.2, 640.0, 0.3)
	_shock(ci, F, e - 0.25, 1.2, 700.0, 0.6)


## RAIN: a ring of projectiles fills the sky over the foe, hangs there, then they all come down.
func _front_rain(ci: CanvasItem, F: Vector2) -> void:
	for p in _proj:
		var appear := clampf((t - float(p["t"])) / 0.25, 0.0, 1.0)
		var ft := float(p["fire"])
		var home: Vector2 = p["home"] + Vector2(0, sin(t * 3.0 + float(p["fire"]) * 10.0) * 4.0)
		var to: Vector2 = p["to"]
		if t < ft:
			var rot := (to - home).angle()
			draw_motif(ci, motif, home, 6.0, rot, c1, appear)
			_glow(ci, home, 10.0, 0.4 * appear, c2)
		elif t < ft + 0.18:
			var u := (t - ft) / 0.18
			var q := home.lerp(to, u)
			ci.draw_line(home.lerp(to, maxf(0.0, u - 0.4)), q, Color(c2, 0.8), 3.0)
			draw_motif(ci, motif, q, 7.0, (to - home).angle(), c2)
		elif t < ft + 0.5:
			var a := 1.0 - (t - ft - 0.18) / 0.32
			draw_motif(ci, motif, to, 6.0, (to - home).angle(), c1, a * 0.7)
	if t > 0.9 and t < 3.0:
		var a := _env(0.9, 1.4, 2.6, 3.0)
		ci.draw_arc(Vector2(F.x, 60), 240, 0, TAU, 64, Color(c1, 0.3 * a), 2.0)
	_shock(ci, F, t - 4.7, 1.0, 560.0, 1.0)


# ------------------------------------------------------------------ CYCLONE (Levi's Ackerman Cyclone)
## The hero shoots out on wires, circles the foe faster and faster in a storm of blades, rises above it, everything
## freezes, then one diving cross-cut through the foe. Behind the foe on the far side of each turn, in front on the near.

func _cyc_theta() -> float:
	# angle travelled: speed climbs from about 4 to 32 radians a second between 1.6 and 6.2
	var a := clampf(t - 1.6, 0.0, 4.6)
	return 4.0 * a + 28.0 * a * a / (2.0 * 4.6)


func _cyc_pos() -> Dictionary:
	var F := foe_center()
	if t < 1.5:
		return {"p": hero_feet + Vector2(0, -60), "far": false, "rot": 0.0, "frame": 1}
	if t < 1.6:
		var u := (t - 1.5) / 0.1
		return {"p": (hero_feet + Vector2(0, -60)).lerp(F + Vector2(-110, 0), u) + Vector2(0, -sin(u * PI) * 60.0), "far": false, "rot": 0.0, "frame": 3}
	if t < 6.2:
		var th := _cyc_theta() + PI
		var k := _u(1.6, 6.2)
		var rx := lerpf(120.0, 82.0, k)
		var ry := lerpf(46.0, 30.0, k)
		var p := F + Vector2(cos(th) * rx, sin(th) * ry - 10.0 - k * 20.0)
		return {"p": p, "far": sin(th) < 0.0, "rot": th * 0.5, "frame": 2 + int(t * 20.0) % 4}
	if t < hit_at:
		var u := _u(6.2, 6.9)
		return {"p": F.lerp(F + Vector2(0, -150), u), "far": false, "rot": t * 30.0 * (1.0 - _u(6.7, 7.0)), "frame": 5}
	if t < hit_at + 0.6:
		var u := _u(hit_at, hit_at + 0.18)
		return {"p": (F + Vector2(-20, -150)).lerp(foe_feet + Vector2(120, -40), u), "far": false, "rot": 0.0, "frame": 5}
	return {"p": foe_feet + Vector2(120, -40), "far": false, "rot": 0.0, "frame": 0}


func _events_cyclone(H: Vector2, F: Vector2) -> void:
	if _at(0.6, "c0"):
		_hero_anim("attack")
		_sound("sp_charge_short")
	if _at(1.35, "c1"):
		_sound("sp_zip")
		_hide_hero(true)
	if _at(1.55, "c2"):
		_sound("sp_cyclone")
	if _at(2.4, "c2w"):
		_sound("sp_wind")
	if t > 1.6 and t < 6.2:
		var k := _u(1.6, 6.2)
		_shake(lerpf(1.0, 7.0, k))
		var cyc := _cyc_pos()
		_trail.append({"p": cyc["p"], "t": t})
		# a cut on the foe every half turn, more and more often
		var half := int((_cyc_theta()) / PI)
		if half != int(_last_cut):
			_last_cut = half
			var at := F + Vector2(_rng.randf_range(-45, 45), _rng.randf_range(-60, 50))
			_hits.append({"p": at, "t": t})
			_burst(at, 6, 260.0)
			if t - float(_played.get("_last_slice_t", -1.0)) > 0.11:
				_played["_last_slice_t"] = t
				_sound("sp_slice" if half % 2 == 0 else ["sp_hit1", "sp_hit2", "sp_hit3"][half % 3])
		if _rng.randf() < 0.7:
			var ang := _rng.randf_range(0, TAU)
			_sparks.append({"p": F + Vector2(cos(ang) * 150, sin(ang) * 60), "v": Vector2(-sin(ang), cos(ang) * 0.4) * 420.0, "t": 0.0,
				"life": 0.6, "c": c1, "s": 3.0, "r": ang, "w": 6.0, "g": 0.0})
	_trail = _trail.filter(func(e): return t - float(e["t"]) < 0.22)
	if _at(6.2, "c3"):
		_sound("sp_whoosh")
	if _at(6.45, "c4"):
		_sound("sp_charge_short")
	if _at(6.85, "c5"):
		_sound("sp_freeze")
	if _at(hit_at, "c6"):
		_sound("sp_slice")
		_sound("sp_boom")
		_sound("sp_shatter")
		_flash(0.85)
		_shake(26.0)
		_burst(F, 110, 680.0)
		_rocks(foe_feet, 34)
		_crack_screen(F)
	if _at(8.5, "c7"):
		_sound("sp_zip")
		_hide_hero(false)
		_burst(foe_feet + Vector2(120, -40), 16, 200.0)


func _cyclone_layer(ci: CanvasItem, front_layer: bool) -> void:
	var F := foe_center()
	var storm := _env(1.6, 2.6, 6.4, 7.0)
	if not front_layer:
		# the wind: rings of air around the foe, faster as the spin builds
		if storm > 0.0:
			_glow(ci, F, 170.0, storm * 0.6, c1)
			for i in 6:
				var rr := 70.0 + i * 22.0
				var start := _cyc_theta() * (1.0 + i * 0.12) + i
				ci.draw_set_transform(F + Vector2(0, -10 - i * 6), 0.0, Vector2(1.4, 0.42))
				ci.draw_arc(Vector2.ZERO, rr, start, start + 2.6, 24, Color(c1, 0.35 * storm), 3.0)
				ci.draw_arc(Vector2.ZERO, rr, start + PI, start + PI + 1.6, 18, Color(c2, 0.3 * storm), 1.5)
				ci.draw_set_transform(Vector2.ZERO)
			ci.draw_set_transform(foe_feet, 0.0, Vector2(1.0, 0.3))
			ci.draw_arc(Vector2.ZERO, 130.0, 0, TAU, 48, Color(c1, 0.5 * storm), 4.0)
			ci.draw_set_transform(Vector2.ZERO)
		# wires shooting out at the start
		var w := _env(0.9, 1.1, 1.5, 1.7)
		if w > 0.0:
			var hc := hero_center()
			ci.draw_line(hc, hc.lerp(Vector2(560, -20), _u(0.9, 1.1)), Color(c2, 0.9 * w), 1.5)
			ci.draw_line(hc, hc.lerp(Vector2(380, -20), _u(0.95, 1.15)), Color(c2, 0.9 * w), 1.5)
	var cyc := _cyc_pos()
	var hero_on := t >= 1.35 and t < 8.5
	# blade trail
	if storm > 0.0 and front_layer:
		for i in range(1, _trail.size()):
			var a: Dictionary = _trail[i - 1]
			var b: Dictionary = _trail[i]
			var fade := 1.0 - (t - float(b["t"])) / 0.22
			ci.draw_line(a["p"], b["p"], Color(c1, 0.6 * fade), 10.0 * fade)
			ci.draw_line(a["p"], b["p"], Color(c2, fade), 2.5 * fade)
	if hero_on and bool(cyc["far"]) != front_layer:
		var sc := 0.8 if bool(cyc["far"]) else 0.95
		var tint := Color(0.75, 0.8, 0.9) if bool(cyc["far"]) else Color.WHITE
		_pose(ci, 1, int(cyc["frame"]), (cyc["p"] as Vector2) + Vector2(0, 66), sc, sin(_cyc_theta()) > 0.0, 1.0, tint, float(cyc["rot"]))
	if not front_layer:
		return
	for h in _hits:
		var age := t - float(h["t"])
		if age < 0.2:
			var d := Vector2(cos(float(h["t"]) * 13.0), sin(float(h["t"]) * 13.0))
			ci.draw_line(h["p"] - d * 40.0, h["p"] + d * 40.0, Color(c2, 1.0 - age / 0.2), 3.0)
			draw_motif(ci, "star", h["p"], 10.0 * (1.0 - age / 0.2) + 3.0, float(h["t"]) * 9.0, c2, 1.0 - age / 0.2)
	# the funnel as he rises, then the freeze
	var funnel := _env(6.2, 6.5, 6.9, 7.1)
	if funnel > 0.0:
		for i in 10:
			var y := F.y - i * 18.0
			var rr := 40.0 + i * 12.0
			var s0 := t * 20.0 + i
			ci.draw_set_transform(Vector2(F.x, y), 0.0, Vector2(1.0, 0.3))
			ci.draw_arc(Vector2.ZERO, rr, s0, s0 + 4.0, 20, Color(c2, 0.6 * funnel), 2.0)
			ci.draw_set_transform(Vector2.ZERO)
	var frz := _env(6.75, 6.85, hit_at - 0.02, hit_at)
	if frz > 0.0:
		ci.draw_rect(Rect2(-40, -40, 720, 440), Color(0, 0, 0, 0.6 * frz))
		_speed_lines(ci, F + Vector2(0, -150), frz, 40)
		_pose(ci, 1, 5, F + Vector2(0, -84), 1.1, false, frz, c2, 0.0)
	# the cross cut
	var e := t - hit_at
	if e >= 0.0 and e < 1.4:
		var a := 1.0 - e / 1.4
		var grow := minf(1.0, e / 0.08)
		for k in 2:
			var d := Vector2(1, 0.62 if k == 0 else -0.62).normalized()
			var p0 := F - d * 420.0
			var p1 := p0.lerp(F + d * 420.0, grow)
			ci.draw_line(p0, p1, Color(c1, 0.5 * a), 26.0 * a)
			ci.draw_line(p0, p1, Color(c2, a), 6.0 * a)
		_shock(ci, F, e, 1.1, 640.0, 1.0)
		_shock(ci, foe_feet, e - 0.1, 1.2, 680.0, 0.3)
