class_name RiftPortal
extends Node2D
## The Rift as an open door, drawn in code for RiftScenes: a soft blue glow with rings rippling out of the middle and
## a few sparks drifting in. `quick` (Reduced Motion) keeps it still.

const SPACE := Color("5aa0e0")
const RINGS := 4
const PERIOD := 1.6

var quick := false
var _t := 0.0


func _process(delta: float) -> void:
	if not quick:
		_t += delta
	queue_redraw()


func _draw() -> void:
	# the glow: a few soft ellipses, brightest in the middle
	for i in 5:
		var k := 1.0 - float(i) / 5.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.45))
		draw_circle(Vector2.ZERO, 12.0 + 9.0 * i, Color(0.8, 0.93, 1.0, 0.16 + 0.10 * k))
	draw_set_transform(Vector2.ZERO)
	# rings rippling outwards
	for i in RINGS:
		var p := fmod(_t / PERIOD + float(i) / RINGS, 1.0) if not quick else (0.25 + 0.2 * i)
		var r := 8.0 + p * 44.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.45))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(SPACE.lightened(0.45), minf(1.0, 1.2 * (1.0 - p))), 3.0 / (1.0 + p * 0.4))
	draw_set_transform(Vector2.ZERO)
	# sparks being drawn in toward the middle
	for i in 8:
		var a := TAU * float(i) / 8.0 + _t * 0.6
		var p := fmod(_t * 0.5 + float(i) * 0.37, 1.0)
		var d := (1.0 - p) * 58.0
		draw_circle(Vector2(cos(a) * d, sin(a) * d * 1.45), 1.5, Color(0.9, 0.97, 1.0, 0.9 * p))
