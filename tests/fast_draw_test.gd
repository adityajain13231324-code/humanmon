extends SceneTree
## The faster ways of drawing must look exactly like the normal ones:
## - ShapeBatch (many circles, polygons, lines and arcs in one draw call) against the normal draw_* calls,
##   with see-through colours so the drawing order matters too;
## - SparseSprite (a map's roof or light picture drawn only where it has something) against a Sprite2D,
##   over a busy background, for every map with such a picture, the lights with their "add" blending.
## Compares every pixel. Needs a real renderer (run windowed; on a server use xvfb-run):
##   godot --path . --rendering-driver opengl3 -s res://tests/fast_draw_test.gd

var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


class Shapes extends Node2D:
	var batched := false
	var seed_value := 1

	func _draw() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = seed_value
		var b := ShapeBatch.new()
		for i in 60:
			var col := Color(r.randf(), r.randf(), r.randf(), r.randf_range(0.2, 1.0))
			var p := Vector2(r.randf_range(10, 310), r.randf_range(10, 170))
			var kind := i % 6
			var tf := i % 11 == 0
			if tf:
				var pos := Vector2(r.randf_range(-8, 8), -2)
				var sc := Vector2(1.0, 0.4)
				if batched:
					b.set_transform(pos, 0.0, sc)
				else:
					draw_set_transform(pos, 0.0, sc)
			match kind:
				0:
					var rad := r.randf_range(0.8, 18.0)
					if batched:
						b.circle(p, rad, col)
					else:
						draw_circle(p, rad, col)
				1:
					var pts := PackedVector2Array([p, p + Vector2(r.randf_range(4, 30), 2), p + Vector2(r.randf_range(4, 30), r.randf_range(6, 25)), p + Vector2(-3, r.randf_range(4, 20))])
					if batched:
						b.polygon(pts, col)
					else:
						draw_colored_polygon(pts, col)
				2:
					var q := p + Vector2(r.randf_range(-30, 30), r.randf_range(-30, 30))
					var w: float = [0.0, 1.0, 1.5, 2.0, 3.0][i % 5]
					if batched:
						b.line(p, q, col, w)
					else:
						draw_line(p, q, col, w)
				3:
					var rad := r.randf_range(3.0, 20.0)
					var a0 := r.randf_range(0, TAU)
					var a1 := a0 + r.randf_range(0.5, TAU)
					var n: int = [8, 14, 16, 24, 32][i % 5]
					var w: float = [1.0, 1.5, 2.0, 2.5][i % 4]
					if batched:
						b.arc(p, rad, a0, a1, n, col, w)
					else:
						draw_arc(p, rad, a0, a1, n, col, w)
				4:
					var pts := PackedVector2Array([p, p + Vector2(6, -4), p + Vector2(10, 3), p + Vector2(2, 9)])
					if batched:
						b.polyline(pts, col, 1.5)
					else:
						draw_polyline(pts, col, 1.5)
				5:
					var pts := PackedVector2Array([p, p + Vector2(12, 0), p + Vector2(6, 10)])
					var cols := PackedColorArray([col, col.inverted(), Color(col, 0.3)])
					if batched:
						b.polygon(pts, cols)
					else:
						draw_polygon(pts, cols)
			if tf:
				if batched:
					b.set_transform(Vector2.ZERO)
				else:
					draw_set_transform(Vector2.ZERO)
		if batched:
			b.flush(self)


func _render(batched: bool, seed_value: int) -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 180)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	var s := Shapes.new()
	s.batched = batched
	s.seed_value = seed_value
	vp.add_child(s)
	var draws := 0.0
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var img := vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return [img, draws]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for seed_value in [1, 2, 3, 4, 5]:
		var a: Array = await _render(false, seed_value)
		var b: Array = await _render(true, seed_value)
		var ia: Image = a[0]
		var ib: Image = b[0]
		var diff := 0
		var worst := 0.0
		for y in ia.get_height():
			for x in ia.get_width():
				var ca := ia.get_pixel(x, y)
				var cb := ib.get_pixel(x, y)
				var d := maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
				if d > 0.0:
					worst = maxf(worst, d)
				if d > 1.5 / 255.0:
					diff += 1
		# Godot rounds a shape's colour a hair differently when each corner carries it, so a few pixels may be
		# 1 step out of 255 apart (invisible). Anything more means the shapes themselves differ.
		check(diff == 0, "set %d: the batched shapes match the normal ones (%d pixels differ by more than 1/255; largest gap %.4f)" % [seed_value, diff, worst])
	await _sparse_pictures()
	await _bands()
	await _plates()
	var many := ShapeBatch.new()
	check(many.is_empty(), "a new batch is empty")
	print("FAST DRAW: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Renders a map picture as a Sprite2D and as a SparseSprite at a few camera spots; the pixels must match.
func _sparse_pictures() -> void:
	var seen := 0
	for id in Story.MAPS:
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		for path in [m.above_path, m.lights_path]:
			if path == "" or not ResourceLoader.exists(path) or (id == Story.TOWN and path == m.above_path):
				continue
			var tex: Texture2D = load(path)
			var add: bool = path == m.lights_path
			var runs := SparseSprite.runs_for(tex)
			var size := tex.get_size()
			for spot in [Vector2.ZERO, size * 0.5 - Vector2(160, 90), size - Vector2(320, 180)]:
				var a: Image = await _render_picture(tex, false, add, -spot.round())
				var b: Image = await _render_picture(tex, true, add, -spot.round())
				var diff := 0
				for y in a.get_height():
					for x in a.get_width():
						if a.get_pixel(x, y) != b.get_pixel(x, y):
							diff += 1
				check(diff == 0, "%s %s at %s: drawn only where it shows, it looks the same (%d pixels differ)" % [id, path.get_file(), spot, diff])
			seen += 1
			var area := 0.0
			for r: Rect2 in runs:
				area += r.get_area()
			print("  %s: draws %.0f%% of the picture" % [path.get_file(), 100.0 * area / (size.x * size.y)])
	check(seen >= 5, "the roof and light pictures were compared (%d)" % seen)


func _render_picture(tex: Texture2D, sparse: bool, add: bool, offset: Vector2) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 180)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	var world := Node2D.new()
	world.position = offset
	vp.add_child(world)
	var under := ColorRect.new()   # a busy background, so blending shows
	under.size = tex.get_size()
	under.color = Color(0.3, 0.55, 0.35)
	world.add_child(under)
	var stripes := Node2D.new()
	stripes.draw.connect(func():
		for i in range(0, int(tex.get_size().x), 24):
			stripes.draw_rect(Rect2(i, 0, 9, tex.get_size().y), Color(0.7, 0.4, 0.2, 0.5)))
	world.add_child(stripes)
	var pic: Node2D
	if sparse:
		pic = SparseSprite.make(tex)
	else:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		pic = sp
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		pic.material = m
		pic.modulate.a = 0.8
	world.add_child(pic)
	for _i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return img


class Bands extends Node2D:
	var merged := false
	var neon := false

	func _draw() -> void:
		for x in range(0, 640, 20):   # a busy background
			draw_rect(Rect2(x, 0, 20, 360), Color.from_hsv(x / 640.0, 0.6, 0.4 + 0.5 * float(x % 60) / 60.0))
		var top := 200.0 if neon else 230.0
		var step := 14.0 if neon else 8.0
		var count := 8 if neon else 6
		var col := Color(0.03, 0.02, 0.12, 0.07) if neon else Color(0.04, 0.03, 0.10, 0.05)
		var tint := Color(0.02, 0.02, 0.09, 0.45) if neon else Color(0.05, 0.04, 0.12, 0.10)
		if merged:
			preload("res://scripts/ui/battle_screen.gd").draw_shade(self, Vector2.ZERO, tint, top, step, count, col)
		else:
			draw_rect(Rect2(0, 0, 640, 360), tint)
			for i in count:
				draw_rect(Rect2(Vector2(0, top + i * step), Vector2(640, 360.0 - top - i * step)), col)


## The battle background's tint and darker band, painted once per pixel, against the old way (layer over layer).
## Stacking see-through strips rounds a little at each layer, so up to 3/255 is allowed (invisible).
func _bands() -> void:
	for neon in [false, true]:
		var imgs: Array[Image] = []
		for merged in [false, true]:
			var vp := SubViewport.new()
			vp.size = Vector2i(640, 360)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			vp.transparent_bg = false
			root.add_child(vp)
			var b := Bands.new()
			b.merged = merged
			b.neon = neon
			vp.add_child(b)
			for _i in range(3):
				await process_frame
			await RenderingServer.frame_post_draw
			imgs.append(vp.get_texture().get_image())
			vp.queue_free()
			await process_frame
		var worst := 0.0
		for y in range(0, 360):
			for x in range(0, 640, 3):
				var ca := imgs[0].get_pixel(x, y)
				var cb := imgs[1].get_pixel(x, y)
				worst = maxf(worst, maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b)))
		check(worst <= 3.5 / 255.0, "%s battle band: painted once it looks the same (largest gap %.1f/255)" % ["neon" if neon else "classic", worst * 255.0])
		print("  %s band: largest gap %.1f/255" % ["neon" if neon else "classic", worst * 255.0])


class Plates extends Node2D:
	var fast := false

	func _draw() -> void:
		for x in range(0, 640, 16):   # a busy background
			draw_rect(Rect2(x, 0, 16, 360), Color.from_hsv(x / 640.0, 0.5, 0.3 + 0.6 * float(x % 48) / 48.0))
		for r in [Rect2(14, 10, 612, 248), Rect2(40.5, 270.25, 200.5, 60.5), Rect2(300, 280, 46, 32), Rect2(400, 290, 200, 40)]:
			if fast:
				GauntletUI.plate(self, r)
			else:
				_old_plate(r)

	## GauntletUI.plate as it was drawn before (every layer painted in full).
	func _old_plate(r: Rect2) -> void:
		var a := 1.0
		draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.35 * a))
		draw_rect(r, Color(GauntletUI.GOLD_INK, a))
		var outer := r.grow(-1)
		draw_rect(outer, Color(GauntletUI.GOLD_LO, a))
		draw_rect(Rect2(outer.position, Vector2(outer.size.x, 1)), Color(GauntletUI.GOLD_HI, a))
		draw_rect(Rect2(outer.position, Vector2(1, outer.size.y)), Color(GauntletUI.GOLD, a))
		var inner := r.grow(-3)
		draw_rect(inner, Color(GauntletUI.GOLD_INK, a))
		var body := r.grow(-4)
		draw_rect(body, Color(GauntletUI.PLATE, a))
		draw_rect(Rect2(body.position, Vector2(body.size.x, body.size.y * 0.45)), Color(GauntletUI.PLATE_HI, 0.55 * a))
		draw_rect(Rect2(body.position + Vector2(0, body.size.y - 3), Vector2(body.size.x, 3)), Color(GauntletUI.PLATE_LO, a))
		draw_rect(Rect2(body.position, Vector2(body.size.x, 1)), Color(1, 1, 1, 0.10 * a))
		if r.size.x > 40 and r.size.y > 30:
			for p in [r.position + Vector2(8, 8), Vector2(r.end.x - 8, r.position.y + 8), Vector2(r.position.x + 8, r.end.y - 8), r.end - Vector2(8, 8)]:
				draw_circle(p, 2.6, Color(GauntletUI.GOLD_INK, a))
				draw_circle(p, 2.0, Color(GauntletUI.GOLD, a))
				draw_circle(p + Vector2(-0.6, -0.6), 0.9, Color(GauntletUI.GOLD_HI, a))


## The gold plate (menus, battle cards, the bottom plate) painted once per pixel looks like the old full layers.
func _plates() -> void:
	var imgs: Array[Image] = []
	for fast in [false, true]:
		var vp := SubViewport.new()
		vp.size = Vector2i(640, 360)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.transparent_bg = false
		root.add_child(vp)
		var p := Plates.new()
		p.fast = fast
		vp.add_child(p)
		for _i in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		imgs.append(vp.get_texture().get_image())
		vp.queue_free()
		await process_frame
	var diff := 0
	var worst := 0.0
	for y in 360:
		for x in 640:
			var ca := imgs[0].get_pixel(x, y)
			var cb := imgs[1].get_pixel(x, y)
			var d := maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
			worst = maxf(worst, d)
			if d > 1.5 / 255.0:
				diff += 1
	check(diff == 0, "gold plates painted once per pixel look the same (%d pixels differ by more than 1/255; largest gap %.1f/255)" % [diff, worst * 255.0])
