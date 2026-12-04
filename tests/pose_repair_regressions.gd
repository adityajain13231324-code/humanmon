extends SceneTree

var _issues := 0

func _initialize() -> void:
	call_deferred("_run")

func _assert(ok: bool, label: String) -> void:
	if not ok:
		_issues += 1
		push_error(label)

func _rig(flipped: bool, repair: bool, fighter: String, move: String) -> Array:
	var canvas := SubViewport.new()
	canvas.size = Vector2i(384, 128)
	canvas.transparent_bg = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(canvas)
	var sprite := FighterSprite.new()
	canvas.add_child(sprite)
	sprite.set_sheet(load("res://assets/battle/sheets/%s.png" % fighter))
	sprite.size = Vector2(128, 128)
	sprite.flip_h = flipped
	if flipped:
		sprite.position.x = 256
	_assert(sprite.play_move(fighter, move, false), "clip loaded")
	sprite.set_process(false)
	if not repair:
		sprite.material = null
	return [canvas, sprite]

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Requires a rendered viewport")
		quit(1)
		return
	root.unfocusable = true
	var captures := OS.get_environment("HUMANMON_POSE_CHECKS")
	for book in [["goku", "kamehameha", 22], ["kratos", "blades_of_chaos_cyclone", 20]]:
		await _catalog(book[0], book[1], book[2], captures)
	print("POSE REPAIR RESULT issues=", _issues)
	quit(0 if _issues == 0 else 1)

func _catalog(fighter: String, move: String, frames: int, captures: String) -> void:
	for flip in [false, true]:
		var base := _rig(flip, false, fighter, move)
		var repaired := _rig(flip, true, fighter, move)
		var before: FighterSprite = base[1]
		var after: FighterSprite = repaired[1]
		var total := 0
		for i in frames:
			before.frame = i
			before._show_frame()
			after.frame = i
			after._show_frame()
			await RenderingServer.frame_post_draw
			var old: Image = base[0].get_texture().get_image()
			var new: Image = repaired[0].get_texture().get_image()
			var delta := 0
			for y in 128:
				for x in 384:
					var prior := old.get_pixel(x, y)
					var next := new.get_pixel(x, y)
					if prior != next:
						delta += 1
						var dx := 383 - x if flip else x
						var bounds := (dx < 95 and y < 49) if fighter == "goku" else (dx < 128 and y >= 80 and y < 118)
						_assert(prior.a == 0 and next.a > 0.95 and bounds, "frame %s touched existing or out-of-bounds art at %s,%s" % [i, x, y])
			if fighter == "goku" and i in [6, 7]:
				_assert(delta == 0, "already opaque blue aura remained unchanged")
			else:
				_assert(delta > 0, "intended repair visible on frame %s" % i)
			total += delta
			if not flip and i in [0, 6, 11, 18] and not captures.is_empty():
				old.save_png(captures.path_join("%s-before-%02d.png" % [fighter, i]))
				new.save_png(captures.path_join("%s-after-%02d.png" % [fighter, i]))
			print("POSE ", fighter, " frame=", i, " flip=", flip, " repaired pixels=", delta)
		_assert(total == 1970 if fighter == "kratos" else total > 100, "%s exact recovery mask validated (%s texels)" % [fighter, total])
		after.play("hurt")
		_assert(after.material == null, "interrupt restores previous artwork")
		(base[0] as SubViewport).queue_free()
		(repaired[0] as SubViewport).queue_free()
		await process_frame
