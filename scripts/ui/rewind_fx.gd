class_name RewindFX
extends Control
## REWIND (the Clock Warden's power, once per battle): the whole battle screen winds backwards.
## A cold blue-green wash, tape-rewind bands sliding up the screen, a big clock face whose hands spin backwards,
## gears and sparks pulled in anticlockwise, and a soft chime-flash when time settles.
## The battle screen adds one over everything and calls `await fx.play()`. `restore` fires at the moment the
## field goes back (the HP bars wind back then). Reduced motion plays a short calm version: no flashes, no jitter.

signal restore
signal finished

const DURATION := 2.6
const RESTORE_AT := 1.35
const QUICK_DURATION := 0.9
const QUICK_RESTORE_AT := 0.45
const WASH := Color("0c2f3a")
const GLOW := Color("7cf0d8")
const GOLD := Color("f2c75c")
const INK := Color("1b1408")

var quick := false
var t := 0.0
var _duration := DURATION
var _restore_at := RESTORE_AT
var _restored := false
var _rng := RandomNumberGenerator.new()
var _bands: Array = []     # tape bands {y, h, speed, shift}
var _motes: Array = []     # sparks pulled in anticlockwise {r, a, s, size}
var _gears: Array = []     # {p, r, teeth, spin}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 2026
	if quick:
		_duration = QUICK_DURATION
		_restore_at = QUICK_RESTORE_AT
	for i in 7:
		_bands.append({"y": _rng.randf_range(0.0, 360.0), "h": _rng.randf_range(3.0, 14.0), "speed": _rng.randf_range(260.0, 520.0), "shift": _rng.randf_range(-14.0, 14.0)})
	for i in 46:
		_motes.append({"r": _rng.randf_range(60.0, 330.0), "a": _rng.randf_range(0.0, TAU), "s": _rng.randf_range(1.6, 3.4), "size": _rng.randf_range(1.5, 3.5)})
	var spots := [Vector2(70, 70), Vector2(585, 60), Vector2(95, 250), Vector2(560, 255), Vector2(320, 40)]
	for i in spots.size():
		_gears.append({"p": spots[i], "r": _rng.randf_range(22.0, 38.0), "teeth": 8 + i * 2, "spin": (1.0 if i % 2 == 0 else -1.6)})


func play() -> void:
	t = 0.0
	set_process(true)
	await finished


func _process(delta: float) -> void:
	t += delta
	if not _restored and t >= _restore_at:
		_restored = true
		restore.emit()
	queue_redraw()
	if t >= _duration:
		set_process(false)
		if not _restored:
			_restored = true
			restore.emit()
		finished.emit()


## 0 -> 1 -> 0 over the effect: how strongly the screen is "in" the rewind.
func _strength() -> float:
	var fade_in := 0.25 if not quick else 0.18
	var fade_out := 0.45 if not quick else 0.3
	if t < fade_in:
		return t / fade_in
	if t > _duration - fade_out:
		return clampf((_duration - t) / fade_out, 0.0, 1.0)
	return 1.0


## How fast the clock hands run backwards: speeds up, then slows to a stop as time settles.
func _hand_angle() -> float:
	var k := clampf(t / _duration, 0.0, 1.0)
	var turns := 6.0 if not quick else 1.0
	# eased so the spin starts fast-ish, peaks, then brakes
	var eased := k * k * (3.0 - 2.0 * k)
	return -TAU * turns * eased


func _draw() -> void:
	var a := _strength()
	if a <= 0.0:
		return
	var sz := size if size.x > 0.0 else Vector2(640, 360)
	var center := sz * Vector2(0.5, 0.46)
	# the wash: the colours drain toward an old cold blue-green
	draw_rect(Rect2(Vector2.ZERO, sz), Color(WASH, 0.55 * a))
	if not quick:
		# vignette rings
		for i in 6:
			var r := sz.x * (0.55 + i * 0.08)
			draw_arc(center, r, 0.0, TAU, 64, Color(0, 0, 0, 0.08 * a), 40.0)
		# tape-rewind bands sliding UP the screen, each tearing the picture sideways a little
		for b: Dictionary in _bands:
			var y := fposmod(float(b["y"]) - t * float(b["speed"]), sz.y + 30.0) - 15.0
			draw_rect(Rect2(float(b["shift"]) * sin(t * 30.0), y, sz.x, float(b["h"])), Color(GLOW, 0.10 * a))
			draw_line(Vector2(0, y), Vector2(sz.x, y), Color(1, 1, 1, 0.22 * a), 1.0)
		# fine scanlines
		var y2 := fposmod(-t * 90.0, 4.0)
		while y2 < sz.y:
			draw_line(Vector2(0, y2), Vector2(sz.x, y2), Color(0, 0, 0, 0.10 * a), 1.0)
			y2 += 4.0
		# gears turning the wrong way in the corners
		for g: Dictionary in _gears:
			_gear(g["p"], float(g["r"]), int(g["teeth"]), -t * 2.2 * float(g["spin"]), Color(GOLD, 0.30 * a))
		# sparks pulled in anticlockwise toward the clock
		for m: Dictionary in _motes:
			var k := fposmod(t * 0.55 * float(m["s"]) / 2.5, 1.0)
			var r := float(m["r"]) * (1.0 - k)
			var ang := float(m["a"]) - t * float(m["s"])
			var p := center + Vector2.from_angle(ang) * r
			var tail := center + Vector2.from_angle(ang + 0.18) * (r + 10.0)
			draw_line(tail, p, Color(GLOW, 0.5 * a * (1.0 - k * 0.5)), float(m["size"]) * 0.6)
			draw_circle(p, float(m["size"]), Color(1, 1, 1, 0.7 * a))
	# the clock face
	var cr := 92.0 if not quick else 80.0
	var pulse := 1.0 + (0.04 * sin(t * 14.0) if not quick else 0.0)
	cr *= pulse
	draw_circle(center, cr + 8.0, Color(INK, 0.55 * a))
	draw_circle(center, cr, Color(Color("0f3c48"), 0.75 * a))
	draw_arc(center, cr, 0.0, TAU, 72, Color(GOLD, 0.95 * a), 4.0)
	draw_arc(center, cr - 9.0, 0.0, TAU, 72, Color(GOLD, 0.45 * a), 1.5)
	for i in 12:
		var ang := TAU * i / 12.0 - PI / 2.0
		var inner := cr - (16.0 if i % 3 == 0 else 10.0)
		draw_line(center + Vector2.from_angle(ang) * inner, center + Vector2.from_angle(ang) * (cr - 3.0),
			Color(GOLD, 0.9 * a), 3.0 if i % 3 == 0 else 1.5)
	var h := _hand_angle()
	# after-images of the minute hand: a fan of ghosts trailing the backwards spin
	if not quick:
		for g in range(1, 9):
			var ga := h + 0.09 * g
			draw_line(center, center + Vector2.from_angle(ga - PI / 2.0) * (cr - 18.0), Color(GLOW, 0.22 * a * (1.0 - g / 9.0)), 3.0)
	draw_line(center, center + Vector2.from_angle(h - PI / 2.0) * (cr - 18.0), Color(1, 1, 1, a), 4.0)
	draw_line(center, center + Vector2.from_angle(h / 12.0 - PI / 2.0 + 1.1) * (cr * 0.55), Color(GOLD, a), 6.0)
	draw_circle(center, 7.0, Color(GOLD, a))
	draw_circle(center, 3.0, Color(INK, a))
	# an arrow curling anticlockwise around the rim
	var arc_from := -PI / 2.0 - t * 3.0
	draw_arc(center, cr + 18.0, arc_from, arc_from - 2.2, 32, Color(GLOW, 0.85 * a), 4.0)
	var tip := center + Vector2.from_angle(arc_from - 2.2) * (cr + 18.0)
	var dir := Vector2.from_angle(arc_from - 2.2 - PI / 2.0)
	var side := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + dir * 12.0, tip + side * 8.0, tip - side * 8.0]), Color(GLOW, 0.85 * a))
	# the VCR read-out, top left
	var font := ThemeDB.fallback_font
	var blink := quick or fmod(t, 0.5) < 0.32
	if blink:
		var label := "◀◀ REWIND"
		draw_string(font, Vector2(22, 38) + Vector2(2, 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0, 0.6 * a))
		draw_string(font, Vector2(22, 38), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.95 * a))
	# time settles: a soft chime-flash right when the field goes back (none in reduced motion)
	if not quick:
		var since := t - _restore_at
		if since > 0.0 and since < 0.35:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(Color("e8fff8"), 0.45 * (1.0 - since / 0.35)))
			draw_arc(center, cr + since * 520.0, 0.0, TAU, 72, Color(GLOW, 0.8 * (1.0 - since / 0.35)), 3.0)


func _gear(p: Vector2, r: float, teeth: int, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in teeth * 2:
		var ang := rot + TAU * i / float(teeth * 2)
		var rr := r if i % 2 == 0 else r * 0.78
		pts.append(p + Vector2.from_angle(ang) * rr)
	pts.append(pts[0])
	draw_polyline(pts, col, 2.0)
	draw_arc(p, r * 0.35, 0.0, TAU, 24, col, 2.0)
