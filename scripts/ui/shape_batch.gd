class_name ShapeBatch
extends RefCounted
## Draws many flat-coloured shapes (circles, polygons, lines, arcs) in ONE draw call.
##
## Godot sends every draw_circle / draw_polygon / draw_colored_polygon / draw_arc to the graphics card
## as its own draw call, and in the browser every draw call costs time (40 fireflies were 80 calls).
## This collects the very same triangles Godot would make (the same 64-sided circles, the same line
## quads and arc strips, in the same order) and draws them together, so the picture is unchanged.
## tests/shape_batch_test.gd renders both ways and checks the pixels match.
##
## Use it inside _draw():
##   var b := ShapeBatch.new()
##   b.circle(p, 3.0, col)
##   b.arc(p, 8.0, 0.0, PI, 12, col, 1.0)
##   b.flush(self)        # draws everything collected so far, in order
## Anything drawn with the normal draw_* calls between two flushes is drawn in between, as usual.
## Only for shapes without antialiasing (the default of every draw_* call here).

const CIRCLE_SEGMENTS := 64   # what RenderingServer uses for draw_circle

static var _unit_circle := PackedVector2Array()

var points := PackedVector2Array()   # a plain triangle list: every 3 points are one triangle
var colors := PackedColorArray()
var _xform := Transform2D.IDENTITY
var _has_xform := false


## Like draw_set_transform(): moves, turns and scales the shapes added after it.
func set_transform(pos: Vector2, rotation := 0.0, scale := Vector2.ONE) -> void:
	_xform = Transform2D(rotation, scale, 0.0, pos)
	_has_xform = _xform != Transform2D.IDENTITY


func is_empty() -> bool:
	return points.is_empty()


## The same as draw_circle(center, radius, color) (filled, not antialiased).
func circle(center: Vector2, radius: float, color: Color) -> void:
	ellipse(center, radius, radius, color)


## The same as draw_ellipse(center, major, minor, color) (filled, not antialiased).
func ellipse(center: Vector2, major: float, minor: float, color: Color) -> void:
	if _unit_circle.is_empty():
		_build_unit_circle()
	var xf := Transform2D(Vector2(major, 0.0), Vector2(0.0, minor), center)
	if _has_xform:
		xf = _xform * xf
	_add(xf * _unit_circle, color)


## The same as draw_colored_polygon(pts, color) / draw_polygon(pts, colors).
func polygon(pts: PackedVector2Array, color: Variant) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		return
	var p := _xf(pts)
	var tri := PackedVector2Array()
	tri.resize(idx.size())
	for i in idx.size():
		tri[i] = p[idx[i]]
	if color is PackedColorArray and (color as PackedColorArray).size() == pts.size():
		var cols := PackedColorArray()
		cols.resize(idx.size())
		for i in idx.size():
			cols[i] = (color as PackedColorArray)[idx[i]]
		points.append_array(tri)
		colors.append_array(cols)
	else:
		var c: Color = (color as PackedColorArray)[0] if color is PackedColorArray else color
		_add(tri, c)


## The same as draw_line(a, b, color, width) for width >= 0 (a quad, like Godot makes it).
func line(a: Vector2, b: Vector2, color: Color, width := 0.0) -> void:
	var t := (a - b).orthogonal().normalized() * width * 0.5
	var p := _xf(PackedVector2Array([a + t, a - t, b - t, b + t]))
	_add(PackedVector2Array([p[0], p[1], p[2], p[0], p[2], p[3]]), color)


## The same as draw_arc(center, radius, start, end, count, color, width) for width >= 0.
func arc(center: Vector2, radius: float, start_angle: float, end_angle: float, point_count: int, color: Color, width := 1.0) -> void:
	var pts := PackedVector2Array()
	pts.resize(point_count)
	var delta := clampf(end_angle - start_angle, -TAU, TAU)
	for i in point_count:
		var th := (i / (point_count - 1.0)) * delta + start_angle
		pts[i] = center + Vector2(radius * cos(th), radius * sin(th))
	polyline(pts, color, width)


## The same as draw_polyline(pts, color, width) for width >= 0 (the strip Godot makes, joints included).
func polyline(pts: PackedVector2Array, color: Color, width := 1.0) -> void:
	var n := pts.size()
	if n < 2:
		return
	var loop := pts[0].is_equal_approx(pts[n - 1])
	var first_dir := Vector2.ZERO
	var last_dir := Vector2.ZERO
	for i in range(1, n):
		first_dir = (pts[i] - pts[i - 1]).normalized()
		if not first_dir.is_zero_approx():
			break
	for i in range(n - 1, 0, -1):
		last_dir = (pts[i] - pts[i - 1]).normalized()
		if not last_dir.is_zero_approx():
			break
	var strip := PackedVector2Array()
	strip.resize(n * 2)
	var prev := Vector2.ZERO
	for i in n:
		var first := i == 0
		var last := i == n - 1
		var seg := prev
		if not last:
			seg = (pts[i + 1] - pts[i]).normalized()
			if seg.is_zero_approx():
				seg = prev
		if first and loop:
			prev = last_dir
		elif last and loop:
			prev = first_dir
		var edge: Vector2
		if first and not loop:
			edge = first_dir.orthogonal()
		elif last and not loop:
			edge = last_dir.orthogonal()
		else:
			edge = _edge_offset(seg, prev)
		edge *= width * 0.5
		strip[i * 2] = pts[i] + edge
		strip[i * 2 + 1] = pts[i] - edge
		prev = seg
	strip = _xf(strip)
	# a triangle strip as a plain list of triangles, in the order the card would draw them
	var tri := PackedVector2Array()
	tri.resize((strip.size() - 2) * 3)
	for k in strip.size() - 2:
		tri[k * 3] = strip[k]
		tri[k * 3 + 1] = strip[k + 1]
		tri[k * 3 + 2] = strip[k + 2]
	_add(tri, color)


## Draws everything collected so far on `ci` (inside its _draw()) and starts empty again.
func flush(ci: CanvasItem) -> void:
	if points.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(), points, colors)
	points = PackedVector2Array()
	colors = PackedColorArray()


func _add(tri: PackedVector2Array, color: Color) -> void:
	var c := PackedColorArray()
	c.resize(tri.size())
	c.fill(color)
	points.append_array(tri)
	colors.append_array(c)


func _xf(p: PackedVector2Array) -> PackedVector2Array:
	return _xform * p if _has_xform else p


## The joint between two line pieces, as RenderingServer works it out (clamped miter).
static func _edge_offset(seg: Vector2, prev: Vector2) -> Vector2:
	var length := 1.0
	var bis := (prev * seg.length() - seg * prev.length()).normalized()
	var ang := atan2(bis.cross(prev), bis.dot(prev))
	var s := sin(ang)
	if not is_zero_approx(s) and not seg.is_equal_approx(prev):
		length = clampf(1.0 / s, -3.0, 3.0)
	else:
		bis = seg.orthogonal()
	if bis.is_zero_approx():
		bis = seg.orthogonal()
	return bis * length


static func _build_unit_circle() -> void:
	# 64 fan triangles (centre, point i, point i+1), as RenderingServer builds a filled circle
	var ring := PackedVector2Array()
	ring.resize(CIRCLE_SEGMENTS + 1)
	var step := TAU / CIRCLE_SEGMENTS
	for i in CIRCLE_SEGMENTS + 1:
		ring[i] = Vector2(cos(i * step), sin(i * step))
	_unit_circle.resize(CIRCLE_SEGMENTS * 3)
	for i in CIRCLE_SEGMENTS:
		_unit_circle[i * 3] = Vector2.ZERO
		_unit_circle[i * 3 + 1] = ring[i]
		_unit_circle[i * 3 + 2] = ring[i + 1]
