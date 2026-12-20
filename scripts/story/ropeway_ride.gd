class_name RopewayRide
extends Control
## The Windline Ropeway ride (Chapter 2): the cable car leaves the ridge station, climbs past the three towers you
## fixed (the Gearhouse, the Windmill and the Anchor Cage), rises through the clouds and docks at Skystep Haven.
## Going down plays the same trip the other way. Everything is drawn here in code, in the game's pixel style.
##
## var ride := RopewayRide.new(); ride.up = true; ride.player_tex = ...; overworld.add_child(ride); await ride.finished
## Z or Esc skips to the arrival after the first second. Reduced motion shows a short still instead.
##
## Valgrim's lesson (StormLesson): `storm = "ambush"` stops the car halfway up in a storm, Valgrim flies past, your
## partner hits him and he turns on you (`beat` "spotted", "hit", then "battle" = start the fight). `storm = "after"`
## starts halfway, stopped, with him beside the car: "talk", "heal", then he leaves, the sky clears and the ride
## finishes. At every beat the ride holds still (the car, not the clouds) until `resume()`.

signal finished
signal beat(name: String)

const BASE := Vector2(640, 360)
const LENGTH := 9.0                     # seconds for the whole ride
const TOWERS := [0.16, 0.38, 0.6]       # where along the ride each tower passes the car
const SKY_TOP := Color("5aa8e0")
const SKY_BOT := Color("cfeaf6")
const DUSK_TOP := Color("3a3c78")
const DUSK_BOT := Color("f0a27a")
const CAR := Color("c84a3a")
const CAR_D := Color("5a1e18")
const CAR_L := Color("e27060")
const GLASS := Color("cfe6f4")
const STEEL := Color("3a3e48")
const STEEL_L := Color("8a92a2")
const WOOD := Color("b07a48")
const WOOD_D := Color("6e4626")
const ROOF := Color("4a62b0")
const CLOUD := Color("f6fafc")
const CLOUD_D := Color("d8e6ee")
const INK := Color("2a2350")

var up := true
var dusk := false
var quick := false                       # reduced motion: a short still, no shaking
var player_tex: Texture2D                # the player's walking sheet (3x4 of 32x48): drawn in the car window
var partner_tex: Texture2D               # optional: the partner's walking sheet
var t := 0.0
var _done := false
var _shake := 0.0
var _bumped := [false, false, false]
var _caption := ""
var _caption_a := 0.0
var _rng := RandomNumberGenerator.new()
var _clouds: Array = []                  # [x, y, w, speed, layer]
var _birds: Array = []
var main: Node                           # for sounds (optional)
var storm := ""                          # "", "ambush" or "after" (see above)
var valgrim_poses: Texture2D             # Valgrim's special poses (flying / calling the storm / dive / mercy)
var partner_color := Color("ffd54a")     # your partner's Stone colour: the blast from the car window
const STORM_STOP := 3.6                  # ride seconds where the car stops for the storm (about 40% of the way)
var _ride_t := 0.0                       # the car's own clock (stops while held); `t` keeps the sky moving
var hold := false
var _st := 0.0                           # time since the storm scene began
var _sk := 0.0                           # how stormy the sky is (0..1)
var _beats: Dictionary = {}
var _flash := 0.0
var _rock := 0.0                         # extra swing of the car
var _bolts: Array = []                   # {a, b, t, seed}
var _sparks: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 4021
	for i in 26:
		_clouds.append([_rng.randf_range(-80, 720), _rng.randf_range(20, 330), _rng.randf_range(40, 120),
			_rng.randf_range(10, 34), _rng.randi_range(0, 2)])
	for i in 5:
		_birds.append([_rng.randf_range(0, 1), _rng.randf_range(60, 160), _rng.randf_range(0, TAU)])
	_caption = "WINDLINE ROPEWAY" if up else "BACK DOWN TO WINDLINE RIDGE"
	_ride_wind(true)
	if storm == "after":
		_ride_t = STORM_STOP
		_sk = 1.0
		_caption_a = 0.0
		return
	_sound("door_close")
	_sound("ch2_ropeway_start")   # the owner's sound, if it's in (assets/sfx/chapter2/); silent otherwise
	if quick and storm == "":
		_ride_t = LENGTH * 0.75


## Wind and the humming cable while the car rides (its own ambience slot, so the map's sounds stay as they are).
func _ride_wind(on: bool) -> void:
	if main == null or not main.has_method("ambience"):
		return
	var r := PlaceAmbience.ride()
	main.call("ambience", "ride", str(r["track"]) if on else "", float(r["db"]))


func _sound(n: String) -> void:
	if main != null and main.has_method("sfx"):
		main.call("sfx", n)


## 0 at the ridge station, 1 at the Haven (whichever way you ride).
func progress() -> float:
	var p := clampf(_ride_t / LENGTH, 0.0, 1.0)
	# gentle start and stop, like a real car leaving and docking
	p = p * p * (3.0 - 2.0 * p)
	return p if up else 1.0 - p


func _process(delta: float) -> void:
	if _done:
		return
	t += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	for b in _bolts:
		b["t"] = float(b["t"]) + delta
	_bolts = _bolts.filter(func(b): return float(b["t"]) < 0.35)
	for sp in _sparks:
		sp["t"] = float(sp["t"]) + delta
		sp["p"] = (sp["p"] as Vector2) + (sp["v"] as Vector2) * delta
	_sparks = _sparks.filter(func(sp): return float(sp["t"]) < 0.9)
	if storm != "":
		_storm_process(delta)
	elif not hold:
		_ride_t += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	var p := progress()
	for i in TOWERS.size():
		if not _bumped[i] and absf(p - float(TOWERS[i])) < 0.015:
			_bumped[i] = true
			if not quick:
				_shake = 1.0
			_sound("bump")
			_sound("ch2_ropeway_tower")
	var tl := _ride_t / LENGTH
	_caption_a = clampf(minf(_ride_t / 0.6, (0.3 - tl) / 0.1), 0.0, 1.0) if tl < 0.4 else clampf(minf((tl - 0.78) / 0.06, (1.02 - tl) / 0.06), 0.0, 1.0)
	if storm == "after" and _ride_t <= STORM_STOP + 0.01:
		_caption_a = 0.0
	if tl >= 0.78 and _caption != _arrival():
		_caption = _arrival()
	if _ride_t >= LENGTH + 0.6:
		_finish()
	queue_redraw()


func _arrival() -> String:
	return "SKYSTEP HAVEN" if up else "WINDLINE RIDGE"


func _input(event: InputEvent) -> void:
	if _done or event.is_echo():
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if storm == "ambush" or (storm == "after" and _ride_t <= STORM_STOP + 0.01):
			return   # the storm scenes can't be skipped (their lines move on with the text box)
		if _ride_t > 1.0 and _ride_t < LENGTH - 0.8:
			_ride_t = LENGTH - 0.8   # skip to the docking


func _finish() -> void:
	if _done:
		return
	_done = true
	_ride_wind(false)
	_sound("ch2_ropeway_dock")
	finished.emit()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	var s := size / BASE
	draw_set_transform(Vector2.ZERO, 0.0, s)
	var p := progress()
	var rise := p * 260.0                       # how far the view has climbed
	_draw_sky(p)
	if _sk > 0.0:
		draw_rect(Rect2(Vector2.ZERO, BASE), Color(0.05, 0.06, 0.16, 0.68 * _sk))
	_draw_mountains(rise)
	_draw_clouds(rise, 0)
	_draw_haven(p, rise)
	_draw_towers(p, rise)
	_draw_clouds(rise, 1)
	_draw_stations(p)
	_draw_cable()
	_draw_birds(p)
	if _sk > 0.0:
		draw_rect(Rect2(Vector2.ZERO, BASE), Color(0.06, 0.08, 0.2, 0.55 * _sk))   # the storm dims the world, not the car
	_draw_car(p)
	_draw_clouds(rise, 2)
	_draw_wind(p)
	_draw_caption()
	_draw_storm_over(p)
	var fade := clampf(1.0 - t / 0.35, 0.0, 1.0) + clampf((_ride_t - LENGTH) / 0.5, 0.0, 1.0)
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, BASE), Color(0, 0, 0, clampf(fade, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)


func _draw_sky(p: float) -> void:
	var top := DUSK_TOP if dusk else SKY_TOP
	var bot := DUSK_BOT if dusk else SKY_BOT
	top = top.lerp(Color("3c8ad0") if not dusk else Color("2a2a60"), p * 0.4)   # deeper blue higher up
	for y in range(0, 360, 6):
		draw_rect(Rect2(0, y, 640, 6), top.lerp(bot, float(y) / 360.0))
	# the sun (or the low evening sun), always on the far left
	var sun := Vector2(96, 70 + (1.0 - p) * 30)
	draw_circle(sun, 30, Color(1, 0.97, 0.85, 0.25))
	draw_circle(sun, 18, Color(1, 0.98, 0.9, 0.9) if not dusk else Color(1, 0.75, 0.5, 0.95))


func _draw_mountains(rise: float) -> void:
	var layers := [[Color("a8bcd4"), Color("eef4f8"), 170.0, 0.35, 7], [Color("8aa2c0"), Color("dce8f2"), 220.0, 0.55, 11],
		[Color("6c86a8"), Color(), 270.0, 0.8, 13]]
	for li in layers.size():
		var L: Array = layers[li]
		var base_y: float = L[2] + rise * float(L[3])
		var off := -t * (6.0 + li * 6.0) * (1.0 if up else -1.0)
		var pts := PackedVector2Array()
		var x := fposmod(off, 160.0) - 160.0
		var floor_y := maxf(400.0, base_y + 30.0)
		if base_y - 90.0 > 380.0:
			continue   # this range has sunk below the view
		pts.append(Vector2(x, floor_y))
		var k := 0
		while x < 700:
			var r := RandomNumberGenerator.new()
			r.seed = int(L[4]) * 1000 + int(floor((x - off) / 80.0))
			pts.append(Vector2(x, base_y - r.randf_range(20, 90)))
			x += 80.0
			pts.append(Vector2(x - 40, base_y - r.randf_range(0, 25)))
			k += 1
		pts.append(Vector2(pts[pts.size() - 1].x, floor_y))
		draw_colored_polygon(pts, L[0])
		if L[1] != Color():
			for i in range(1, pts.size() - 1, 2):
				var pk := pts[i]
				draw_colored_polygon(PackedVector2Array([pk + Vector2(-10, 13), pk, pk + Vector2(10, 13), pk + Vector2(0, 9)]), L[1])


func _draw_clouds(rise: float, layer: int) -> void:
	# the cloud sea: a bank that rises into view as you climb, then individual drifting clouds
	if layer == 0:
		var sea_y := 420.0 - rise * 0.9
		if sea_y < 380:
			draw_rect(Rect2(0, sea_y + 18, 640, 400), CLOUD_D)
			for i in 18:
				var cx := fposmod(i * 47.0 - t * 14.0 * (1.0 if up else -1.0), 700.0) - 30.0
				draw_circle(Vector2(cx, sea_y + 16 + (i % 3) * 5), 26 + (i % 4) * 5, CLOUD)
	for c: Array in _clouds:
		if int(c[4]) != layer:
			continue
		var cx := fposmod(float(c[0]) - t * float(c[3]) * (1.0 + layer) * (1.0 if up else -1.0), 840.0) - 100.0
		var cy := float(c[1]) + rise * (0.4 + layer * 0.5) - 120.0 * layer
		if cy < -40 or cy > 400:
			continue
		var w := float(c[2]) * (0.8 + layer * 0.3)
		var a := 0.75 if layer < 2 else 0.32
		draw_rect(Rect2(cx, cy + 4, w, 10), Color(CLOUD_D, a))
		draw_circle(Vector2(cx + w * 0.25, cy + 4), w * 0.16, Color(CLOUD, a))
		draw_circle(Vector2(cx + w * 0.5, cy), w * 0.22, Color(CLOUD, a))
		draw_circle(Vector2(cx + w * 0.75, cy + 5), w * 0.15, Color(CLOUD, a))


func _draw_cable() -> void:
	# the car hangs in the middle; the cable runs from the bottom left to the top right through its hanger
	var a := Vector2(-20, 300)
	var b := Vector2(660, 20)
	for off in [-3.0, 3.0]:
		draw_line(a + Vector2(0, off), b + Vector2(0, off), STEEL, 2.0)
		draw_line(a + Vector2(0, off - 1), b + Vector2(0, off - 1), STEEL_L, 1.0)


func _cable_y(x: float) -> float:
	return 300.0 + (x + 20.0) * (20.0 - 300.0) / 680.0


func _tower_x(p: float, at: float) -> float:
	# a tower slides past from right to left as the car passes it (the car sits at x 320)
	return 320.0 + (at - p) * 1500.0


func _draw_towers(p: float, rise: float) -> void:
	for i in TOWERS.size():
		var x := _tower_x(p, float(TOWERS[i]))
		if x < -120 or x > 760:
			continue
		var top := _cable_y(x) + 6
		var foot := top + 230.0
		match i:
			0:  # the Gearhouse: a stone tower house with a blue roof and the gear (back in place) turning
				draw_rect(Rect2(x - 40, top + 40, 80, foot - top), Color("9a968c"))
				for yy in range(int(top) + 48, int(foot), 12):
					draw_line(Vector2(x - 40, yy), Vector2(x + 40, yy), Color("5e5a52"), 1.0)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 48, top + 42), Vector2(x, top + 8), Vector2(x + 48, top + 42)]), ROOF)
				_gear(Vector2(x - 14, top + 70), 12.0, t * 3.0)
				draw_rect(Rect2(x + 8, top + 60, 12, 16), Color("f2d690"))
			1:  # the Windmill: a timber tower with turning sails
				draw_line(Vector2(x - 34, foot), Vector2(x - 10, top + 30), WOOD_D, 6.0)
				draw_line(Vector2(x + 34, foot), Vector2(x + 10, top + 30), WOOD_D, 6.0)
				for k in 5:
					var yy := top + 60 + k * 34
					var half := 12.0 + k * 5.0
					draw_line(Vector2(x - half, yy), Vector2(x + half, yy), WOOD, 3.0)
				draw_rect(Rect2(x - 16, top + 14, 32, 24), WOOD)
				var hub := Vector2(x, top + 26)
				for k in 4:
					var ang := t * 2.2 + k * PI / 2.0
					var d := Vector2(cos(ang), sin(ang))
					var n := Vector2(-d.y, d.x)
					draw_colored_polygon(PackedVector2Array([hub + d * 8, hub + d * 52, hub + d * 52 + n * 13, hub + d * 8 + n * 7]), Color("f2ead4"))
					draw_line(hub, hub + d * 52, WOOD_D, 2.0)
				draw_circle(hub, 4, STEEL)
			2:  # the Anchor Cage: red iron girders, the counterweight and the big sheave the cable runs over
				for px in [-36, -14, 14, 36]:
					draw_rect(Rect2(x + px - 3, top + 24, 6, foot - top), Color("7a4636"))
				for yy in range(int(top) + 30, int(foot), 26):
					draw_line(Vector2(x - 36, yy), Vector2(x - 14, yy + 26), Color("5a3426"), 2.0)
					draw_line(Vector2(x + 36, yy), Vector2(x + 14, yy + 26), Color("5a3426"), 2.0)
				draw_rect(Rect2(x - 12, top + 70, 24, 40), Color("4a4e58"))
				draw_rect(Rect2(x - 44, top + 20, 88, 7), Color("7a4636"))
		# every tower carries the cable over a sheave
		draw_arc(Vector2(x, top - 2), 10, 0, TAU, 16, STEEL, 3.0)
		draw_line(Vector2(x, top + 8), Vector2(x, top + 26), STEEL, 3.0)


func _gear(c: Vector2, r: float, ang: float) -> void:
	draw_circle(c, r, Color("c89a40"))
	for k in 8:
		var a := ang + k * TAU / 8.0
		draw_rect(Rect2(c + Vector2(cos(a), sin(a)) * r - Vector2(3, 3), Vector2(6, 6)), Color("c89a40"))
	draw_circle(c, r * 0.4, Color("7a5a20"))


func _draw_haven(p: float, rise: float) -> void:
	# Skystep Haven floats in from the right in the last part of the ride: islands, blue roofs, prayer flags
	var k := clampf((p - 0.62) / 0.38, 0.0, 1.0)
	if k <= 0.0:
		return
	var ox := 760.0 - k * 300.0
	var oy := 150.0
	var islands := [[0.0, 0.0, 120.0], [-150.0, 60.0, 70.0], [110.0, 40.0, 60.0], [-60.0, -70.0, 44.0]]
	for i in islands.size():
		var I: Array = islands[i]
		var bob := sin(t * 1.3 + i) * 3.0
		var c := Vector2(ox + float(I[0]), oy + float(I[1]) + bob)
		var w := float(I[2])
		# rock underside
		draw_colored_polygon(PackedVector2Array([c + Vector2(-w, 0), c + Vector2(w, 0), c + Vector2(w * 0.5, w * 0.5), c + Vector2(0, w * 0.9), c + Vector2(-w * 0.6, w * 0.45)]), Color("8a7a64"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-w * 0.2, 4), c + Vector2(w * 0.4, 4), c + Vector2(0, w * 0.7)]), Color("6a5c48"))
		draw_rect(Rect2(c.x - w, c.y - 8, w * 2, 10), Color("6fbf54"))
		draw_rect(Rect2(c.x - w, c.y - 8, w * 2, 3), Color("8ad866"))
		if w > 60:
			for h in 4:
				var hx := c.x - w * 0.7 + h * w * 0.45
				draw_rect(Rect2(hx, c.y - 34, 30, 26), Color("f2e8d0"))
				draw_colored_polygon(PackedVector2Array([Vector2(hx - 5, c.y - 32), Vector2(hx + 15, c.y - 48), Vector2(hx + 35, c.y - 32)]), ROOF)
				draw_rect(Rect2(hx + 11, c.y - 22, 8, 14), WOOD_D)
			# prayer flags strung across
			for f in 12:
				var fx := c.x - w * 0.8 + f * w * 0.14
				var fy := c.y - 56 + absf(f - 6.0) * 2.0
				draw_rect(Rect2(fx, fy, 6, 8), [Color("e84a3a"), Color("f2c84a"), Color("4a9ae8"), Color("5ab85a"), Color("f6f2e8")][f % 5])
		elif w > 50:
			draw_rect(Rect2(c.x - 4, c.y - 60, 8, 52), WOOD_D)    # a windsock mast
			draw_colored_polygon(PackedVector2Array([Vector2(c.x + 4, c.y - 60), Vector2(c.x + 34, c.y - 56), Vector2(c.x + 34, c.y - 50), Vector2(c.x + 4, c.y - 46)]), Color("e84a3a"))
	# a long rope bridge between the two big islands
	var a := Vector2(ox - 90, oy + 54)
	var b := Vector2(ox - 120, oy - 2)
	draw_line(a, b, WOOD_D, 2.0)


func _draw_stations(p: float) -> void:
	# the ridge station at the start (left, low) and the Haven station at the end (right, high)
	var leave := clampf(p / 0.12, 0.0, 1.0)
	if leave < 1.0:
		var x := 330.0 - leave * 520.0          # the car starts inside the ridge station
		var y := _cable_y(x)
		_station(Vector2(x, y), false)
	var arrive := clampf((p - 0.88) / 0.12, 0.0, 1.0)
	if arrive > 0.0:
		var x := 330.0 + (1.0 - arrive) * 520.0   # and docks inside the Haven station
		_station(Vector2(x, _cable_y(x)), true)


func _station(at: Vector2, haven: bool) -> void:
	var w := 150.0
	draw_rect(Rect2(at.x - w / 2, at.y + 20, w, 170), WOOD)
	for yy in range(int(at.y) + 26, int(at.y) + 190, 8):
		draw_line(Vector2(at.x - w / 2, yy), Vector2(at.x + w / 2, yy), WOOD_D, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(at.x - w / 2 - 12, at.y + 22), Vector2(at.x, at.y - 18), Vector2(at.x + w / 2 + 12, at.y + 22)]), ROOF if haven else Color("8a5a32"))
	_gear(at + Vector2(0, 10), 16.0, -t * 2.0)
	draw_rect(Rect2(at.x - w / 2 + 10, at.y + 70, w - 20, 40), Color(0.1, 0.1, 0.15, 0.6))   # the boarding gap
	if haven:
		for f in 9:
			draw_rect(Rect2(at.x - w / 2 + f * 18, at.y + 26 + (f % 2) * 2, 7, 9), [Color("e84a3a"), Color("f2c84a"), Color("4a9ae8")][f % 3])


func _draw_birds(p: float) -> void:
	for b: Array in _birds:
		var x := fposmod(float(b[0]) * 700.0 - t * 40.0 * (1.0 if up else -1.0), 760.0) - 60.0
		var y := float(b[1]) + sin(t * 2.0 + float(b[2])) * 6.0 + p * 40.0
		var flap := sin(t * 9.0 + float(b[2])) * 3.0
		draw_line(Vector2(x - 5, y - flap), Vector2(x, y), Color("3a3e48"), 1.0)
		draw_line(Vector2(x, y), Vector2(x + 5, y - flap), Color("3a3e48"), 1.0)


func _draw_car(p: float) -> void:
	var hang := Vector2(320, _cable_y(320))
	var sway := sin(t * 1.7) * (0.05 + 0.1 * _sk) + (sin(t * 23.0) * 0.06 * _shake if not quick else 0.0) + (sin(t * 3.1) * 0.18 * _rock if not quick else 0.0)
	var jolt := Vector2(0, -_shake * 3.0)
	draw_set_transform(hang * (size / BASE) + jolt * (size / BASE), sway, size / BASE * 1.4)
	# the hanger (two wheels on the cable and the arm down to the car)
	draw_circle(Vector2(-7, 0), 4, STEEL)
	draw_circle(Vector2(7, 0), 4, STEEL)
	draw_rect(Rect2(-10, -2, 20, 5), STEEL)
	draw_rect(Rect2(-2, 0, 4, 34), STEEL)
	draw_rect(Rect2(-14, 30, 28, 5), STEEL)
	# the car
	var body := Rect2(-40, 34, 80, 62)
	draw_rect(body.grow(1), CAR_D)
	draw_rect(body, CAR)
	draw_rect(Rect2(-40, 34, 80, 4), CAR_L)
	draw_rect(Rect2(-40, 84, 80, 12), Color("8a2a20"))
	draw_rect(Rect2(-36, 42, 72, 30), GLASS)
	draw_rect(Rect2(-36, 42, 72, 3), Color("eaf6fc"))
	# the riders in the window: you and your partner, looking out
	if player_tex != null:
		draw_texture_rect_region(player_tex, Rect2(-30, 44, 32, 48), Rect2(32, 48 * 2 if up else 48, 32, 48))
	if partner_tex != null:
		draw_texture_rect_region(partner_tex, Rect2(2, 44, 32, 48), Rect2(32, 48 * 2 if up else 48, 32, 48))
	draw_rect(Rect2(-36, 70, 72, 14), CAR)                 # the car's lower half hides their legs
	draw_rect(Rect2(-36, 70, 72, 2), CAR_D)
	draw_line(Vector2(0, 42), Vector2(0, 72), CAR_D, 2.0)
	draw_rect(Rect2(-38, 88, 8, 3), Color("f2c84a"))
	draw_rect(Rect2(30, 88, 8, 3), Color("f2c84a"))
	# the little number plate
	draw_rect(Rect2(-8, 76, 16, 7), Color("f6f2e8"))
	draw_rect(Rect2(-5, 78, 10, 3), CAR_D)
	draw_set_transform(Vector2.ZERO, 0.0, size / BASE)


func _draw_wind(p: float) -> void:
	if quick:
		return
	for i in 10:
		var y := fposmod(i * 37.0 + t * 7.0, 360.0)
		var x := fposmod(i * 113.0 - t * 260.0 * (1.0 if up else -1.0), 900.0) - 130.0
		draw_line(Vector2(x, y), Vector2(x + 34 + (i % 3) * 16, y), Color(1, 1, 1, 0.35), 1.0)


func _draw_caption() -> void:
	if _caption_a <= 0.0:
		return
	var font := get_theme_default_font()
	var fs := 16
	var w := font.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(320 - w / 2 - 14, 300, w + 28, 28)
	draw_rect(box, Color(0.957, 0.91, 0.784, _caption_a))
	draw_rect(box, Color(0.478, 0.329, 0.188, _caption_a), false, 3.0)
	draw_string(font, Vector2(320 - w / 2, 320), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.24, 0.16, 0.08, _caption_a))


# ------------------------------------------------------------------ Valgrim's storm (see the top)

func resume() -> void:
	hold = false


func _beat(name: String, at: float) -> bool:
	if _st < at or _beats.has(name):
		return false
	_beats[name] = true
	hold = true
	beat.emit(name)
	return true


func _bolt(a: Vector2, b: Vector2) -> void:
	_bolts.append({"a": a, "b": b, "t": 0.0, "seed": _rng.randi()})


func _flash_on(v: float) -> void:
	if not quick:
		_flash = maxf(_flash, v)


func _car_pos() -> Vector2:
	return Vector2(320, _cable_y(320)) + Vector2(0, 64)


func _storm_process(delta: float) -> void:
	if storm == "ambush":
		if _ride_t < STORM_STOP:
			_ride_t = minf(STORM_STOP, _ride_t + delta)
			_sk = clampf((_ride_t - 1.6) / 2.0, 0.0, 1.0)
			if _ride_t >= STORM_STOP:
				_shake = 1.0          # the car jolts to a stop
				_sound("bump")
				_sound("storm_rumble")
			return
		if not hold:
			_st += delta
		if _beat("spotted", 1.3):
			return
		if _st >= 2.0 and _st < 2.05 and not _beats.has("blast"):
			_beats["blast"] = true
			_sound("laser")
		if _st >= 2.35 and not _beats.has("struck"):
			_beats["struck"] = true
			_sound("hit_super")
			_sound("storm_thunder")
			_flash_on(0.6)
			for i in 16:
				var ang := _rng.randf_range(0, TAU)
				_sparks.append({"p": _valgrim_at(), "v": Vector2(cos(ang), sin(ang)) * _rng.randf_range(40, 160), "t": 0.0, "c": partner_color})
		if _beat("hit", 3.1):
			return
		if _st > 3.4 and _st < 5.2 and _rng.randf() < 0.12:
			_bolt(Vector2(_rng.randf_range(40, 600), -10), Vector2(_rng.randf_range(100, 540), _rng.randf_range(160, 330)))
		if _st >= 3.6:
			_rock = minf(1.0, _rock + delta * 0.8)
		if _st >= 4.4 and not _beats.has("cable"):
			_beats["cable"] = true
			_bolt(_valgrim_at() + Vector2(-10, -70), Vector2(330, _cable_y(330)))
			_flash_on(0.7)
			_shake = 1.0
			_sound("storm_crack")
		if _st >= 5.3:
			_flash = minf(1.0, _flash + delta * 2.5) if not quick else 1.0
		_beat("battle", 5.8)
	elif storm == "after":
		if _ride_t > STORM_STOP:
			_ride_t += delta
			_sk = maxf(0.0, _sk - delta * 0.9)
			return
		if not hold:
			_st += delta
		if _beat("talk", 1.0):
			return
		if _st > 1.0 and _st < 3.2:
			for i in 2:
				var c := _car_pos() + Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-40, 40))
				_sparks.append({"p": c, "v": Vector2(0, -_rng.randf_range(10, 30)), "t": 0.0, "c": Color("cfeaff")})
		if _st >= 1.3 and not _beats.has("glow"):
			_beats["glow"] = true
			_sound("heal")
		if _beat("heal", 2.6):
			return
		if _st >= 3.4 and not _beats.has("leave"):
			_beats["leave"] = true
			_sound("storm_whoosh")
		if _st >= 4.4 and not _beats.has("gone"):
			_beats["gone"] = true
			_sound("storm_thunder")
			_flash_on(0.45)
		if _st >= 5.0:
			_ride_t = STORM_STOP + 0.001   # the car moves on
			_sk = maxf(0.0, _sk - delta)


## Where Valgrim is now (in the scene's 640x360 frame).
func _valgrim_at() -> Vector2:
	var car := _car_pos()
	if storm == "ambush":
		if _st < 2.35:
			# he flies past from the left, high and fast, bobbing
			var u := clampf(_st / 2.35, 0.0, 1.0)
			return Vector2(lerpf(-90, 470, u), 118 + sin(_st * 5.0) * 6.0)
		# struck: he jerks back, then hangs in the air facing the car
		var k := clampf((_st - 2.35) / 0.5, 0.0, 1.0)
		return Vector2(470 + sin(k * PI) * 30.0, 118 - k * 10.0 + sin(_st * 2.0) * 4.0)
	# after: beside the car, then up and away
	var base := car + Vector2(170, 10 + sin(t * 1.6) * 4.0)
	if _st >= 3.6:
		var u := clampf((_st - 3.6) / 0.9, 0.0, 1.0)
		return base + Vector2(u * 120.0, -u * u * 420.0)
	return base


func _draw_storm_over(_p: float) -> void:
	if storm == "":
		return
	# rain over everything while it storms
	if _sk > 0.0:
		for i in 90:
			var y := fposmod(i * 41.0 + t * 330.0, 400.0) - 20.0
			var x := fposmod(i * 97.0 - t * 90.0 + y * 0.3, 700.0) - 30.0
			draw_line(Vector2(x, y), Vector2(x - 3, y + 10), Color(0.75, 0.85, 1.0, 0.35 * _sk), 1.0)
	var show := valgrim_poses != null and ((storm == "ambush" and _ride_t >= STORM_STOP) or (storm == "after" and _st < 4.6 and _ride_t <= STORM_STOP + 0.001))
	if show:
		var at := _valgrim_at()
		var row := 0
		var frame := int(t * 8.0) % 6
		var face_left := false
		if storm == "ambush":
			if _st >= 2.35:
				face_left = true
				row = 1 if _st >= 3.6 else 0
				frame = mini(5, int((_st - 3.6) * 5.0)) if _st >= 3.6 else 5
		else:
			face_left = true
			row = 3
			frame = 0 if _st < 0.6 else (mini(4, 1 + int((_st - 0.6) * 3.0)) if _st < 3.4 else 5)
			if _st >= 3.6:
				row = 0
				frame = int(t * 8.0) % 6
		for i in 4:
			draw_circle(at + Vector2(0, -36), 46.0 - i * 9.0, Color(0.6, 0.9, 1.0, 0.05 + 0.03 * i))
		var sc := 0.9
		draw_set_transform(at + Vector2(0, 30), -0.5 if (storm == "after" and _st >= 3.6) else 0.0, Vector2(-sc if face_left else sc, sc))
		draw_texture_rect_region(valgrim_poses, Rect2(-62, -120, 128, 128), Rect2(frame * 128, row * 128, 128, 128))
		draw_set_transform(Vector2.ZERO)
		# your partner's blast from the car window
		if storm == "ambush" and _st >= 2.0 and _st < 2.5:
			var from := _car_pos() + Vector2(10, -20)
			var k := clampf((_st - 2.0) / 0.35, 0.0, 1.0)
			var to := from.lerp(at + Vector2(0, -10), k)
			draw_line(from, to, Color(partner_color, 0.4), 12.0)
			draw_line(from, to, Color(1, 1, 1, 0.9), 3.0)
			draw_circle(to, 8.0, Color(partner_color, 0.8))
		# the healing light: from his palm into the car
		if storm == "after" and _st >= 1.2 and _st < 3.4:
			var k := clampf(minf((_st - 1.2) / 0.4, (3.4 - _st) / 0.4), 0.0, 1.0)
			var car := _car_pos()
			for i in 5:
				draw_circle(car, 70.0 - i * 12.0, Color(0.8, 0.95, 1.0, 0.07 * k * (i + 1)))
			draw_line(at + Vector2(-24, -18), car, Color(0.85, 0.97, 1.0, 0.5 * k), 4.0)
	# the bolts
	for b in _bolts:
		var a := 1.0 - float(b["t"]) / 0.35
		var pts := _bolt_pts(b["a"], b["b"], int(b["seed"]))
		draw_polyline(pts, Color(0.6, 0.9, 1.0, 0.35 * a), 7.0)
		draw_polyline(pts, Color(0.95, 1.0, 1.0, a), 2.0)
	for sp in _sparks:
		var a := 1.0 - float(sp["t"]) / 0.9
		draw_rect(Rect2((sp["p"] as Vector2) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(sp["c"], a))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, clampf(_flash, 0.0, 1.0)))


func _bolt_pts(a: Vector2, b: Vector2, seed: int) -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var pts := PackedVector2Array([a])
	for i in range(1, 9):
		var k := i / 9.0
		pts.append(a.lerp(b, k) + (b - a).orthogonal().normalized() * r.randf_range(-14, 14))
	pts.append(b)
	return pts
