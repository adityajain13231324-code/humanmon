class_name FieldFx
extends Node2D
## Small ground effects under everyone's feet (drawn in code, pixel style, no pictures):
##   "dust"   a little puff behind you when you run on dry ground
##   "land"   a wider puff when you land a ledge hop
##   "splash" a ring and two drops when you step in the rain (outdoors)
##   "leaves" a few blades flicking up when you step into tall grass
##   "blink"  a ring of blue sparks where STEP (the Space Stone) takes you out and puts you down
## Sits on the ground layer (under the y-sorted people). Reduced motion turns it off.
## Hook: overworld_screen._field_step() after each tile and after a hop lands.

const LIFE := {"dust": 0.36, "land": 0.42, "splash": 0.5, "leaves": 0.4, "blink": 0.55}
const MAX_FX := 24

var _fx: Array[Dictionary] = []   # {kind, at, t, dir, seed}


static func mount(world: Node2D, under: Node) -> FieldFx:
	var fx := FieldFx.new()
	fx.name = "FieldFx"
	world.add_child(fx)
	world.move_child(fx, under.get_index())   # just under the people
	return fx


## Starts an effect at a feet position. `dir` is the way the walker was going (dust trails behind it).
func puff(kind: String, at: Vector2, dir := Vector2i.ZERO) -> void:
	if not LIFE.has(kind):
		return
	if _fx.size() >= MAX_FX:
		_fx.pop_front()
	_fx.append({"kind": kind, "at": at.round(), "t": 0.0, "dir": Vector2(dir), "seed": randi() % 1000})
	set_process(true)


func count() -> int:
	return _fx.size()


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	for f in _fx:
		f["t"] = float(f["t"]) + delta
	_fx = _fx.filter(func(f: Dictionary) -> bool: return float(f["t"]) < float(LIFE[f["kind"]]))
	if _fx.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for f in _fx:
		var k := float(f["t"]) / float(LIFE[f["kind"]])   # 0 .. 1
		var fade := 1.0 - k
		var at: Vector2 = f["at"]
		match str(f["kind"]):
			"dust", "land":
				var wide := str(f["kind"]) == "land"
				var back: Vector2 = -(f["dir"] as Vector2) * 6.0
				var n := 5 if wide else 3
				for i in n:
					var side := (float(i) - (n - 1) / 2.0) * (7.0 if wide else 6.0)
					var p := at + back + Vector2(side * (0.6 + k), -2.0 - k * (5.0 if wide else 7.0) - float(i % 2) * 2.0)
					var r := roundf(2.0 + k * (4.0 if wide else 3.0))
					_dot(p, r, Color(0.86, 0.8, 0.66, 0.55 * fade))
					_dot(p + Vector2(-1, -1), maxf(1.0, r - 2.0), Color(0.97, 0.94, 0.86, 0.45 * fade))
			"splash":
				var rr := roundf(3.0 + k * 9.0)
				_ring(at + Vector2(0, -2), rr, Color(0.86, 0.94, 1.0, 0.6 * fade))
				for s in [-1.0, 1.0]:
					var h := -sin(PI * minf(1.0, k * 1.6)) * 8.0
					_dot(at + Vector2(s * (2.0 + k * 7.0), -3.0 + h), 1.0, Color(0.9, 0.96, 1.0, 0.8 * fade))
			"blink":
				_ring(at + Vector2(0, -2), roundf(4.0 + k * 14.0), Color(0.55, 0.8, 1.0, 0.75 * fade))
				var sd2 := int(f["seed"])
				for i in 6:
					var ang := TAU * float(i) / 6.0 + float(sd2 % 7) * 0.1
					var p := at + Vector2(cos(ang) * (5.0 + k * 12.0), -10.0 + sin(ang) * (3.0 + k * 5.0) - k * 14.0)
					_dot(p, 1.0, Color(0.75, 0.92, 1.0, 0.9 * fade))
			"leaves":
				var sd := int(f["seed"])
				for i in 4:
					var ang := -PI / 2.0 + (float(i) - 1.5) * 0.55 + float((sd + i * 7) % 5) * 0.05
					var dist := 4.0 + k * 10.0
					var p := at + Vector2(cos(ang), sin(ang)) * dist + Vector2(0, -6.0 + k * k * 10.0)
					var c := Color(0.36, 0.66, 0.3, 0.9 * fade) if i % 2 == 0 else Color(0.5, 0.78, 0.36, 0.9 * fade)
					draw_rect(Rect2(p.round(), Vector2(2, 1 if i % 3 == 0 else 2)), c)


## A chunky pixel dot (a small square-ish blob, not a smooth circle).
func _dot(p: Vector2, r: float, c: Color) -> void:
	p = p.round()
	draw_rect(Rect2(p - Vector2(r, r - 1), Vector2(r * 2, r * 2 - 2)), c)
	draw_rect(Rect2(p - Vector2(r - 1, r), Vector2(r * 2 - 2, r * 2)), c)


## A flat ripple ring on the ground (an ellipse made of pixels).
func _ring(p: Vector2, r: float, c: Color) -> void:
	var steps := int(maxf(12.0, r * 3.0))
	for i in steps:
		var a := TAU * float(i) / float(steps)
		draw_rect(Rect2((p + Vector2(cos(a) * r, sin(a) * r * 0.4)).round(), Vector2(1, 1)), c)
