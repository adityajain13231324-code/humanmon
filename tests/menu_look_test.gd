extends SceneTree
## Run in a window to sample the actual rendered focused labels and save optional review pictures.
const MAIN := preload("res://scenes/boot/main.tscn")
const JOURNAL_VIEW := preload("res://scripts/overworld/journal_screen.gd")
const MAP_VIEW := preload("res://scripts/overworld/world_map_screen.gd")
const DEX_VIEW := preload("res://scripts/overworld/humandex_screen.gd")

var main: Control
var story: Dictionary
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL MENU LOOK: ", note)


func _luma(c: Color) -> float:
	return c.srgb_to_linear().get_luminance()


func _pixels(name: String, region: Rect2) -> void:
	await create_timer(0.16).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var native := Rect2i((region.position * Vector2(img.get_size()) / Vector2(640, 360)).round(),
		(region.size * Vector2(img.get_size()) / Vector2(640, 360)).round())
	var dark := 0
	var light := 0
	var worst_dark := 0.0
	var worst_light := 1.0
	for y in range(native.position.y, native.end.y):
		for x in range(native.position.x, native.end.x):
			var v := _luma(img.get_pixel(x, y))
			if v <= 0.105:
				dark += 1
				worst_dark = maxf(v, worst_dark)
			elif v >= 0.68:
				light += 1
				worst_light = minf(v, worst_light)
	check(dark > native.get_area() / 3 and light >= 6 and (worst_light + 0.05) / (worst_dark + 0.05) >= 4.5,
		"%s renders pale text or its focus marker on a dark backing (%d dark, %d light)" % [name, dark, light])
	var folder := OS.get_environment("HUMANMON_MENU_ARTIFACTS")
	if folder != "":
		img.save_png(folder.path_join(name + ".png"))


func _button_text(b: Control) -> Rect2:
	var r := b.get_global_rect()
	return Rect2(r.position + Vector2(7, 4), r.size - Vector2(14, 8))


func _overlay(view: Control) -> void:
	view.set("main", main)
	view.set("story", story)
	main.add_child(view)


func _gauntlet_rim() -> void:
	var sheet := Control.new()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	main.add_child(sheet)
	var current := [1.3]
	var stones := [Stones.color("mind"), Stones.color("time"), Color.TRANSPARENT,
		Color.TRANSPARENT, Color.TRANSPARENT, Color.TRANSPARENT]
	sheet.draw.connect(func():
		sheet.draw_rect(Rect2(0, 0, 320, 360), Color("121525"))
		sheet.draw_rect(Rect2(320, 0, 320, 360), Color("d4cfbd"))
		for x in [160, 480]:
			GauntletUI.gauntlet(sheet, Vector2(x, 170), current[0], stones))
	for size in [263, 294, 85]:
		current[0] = {263: 1.3, 294: 1.45, 85: 0.42}[size]
		var src: Texture2D = load("res://assets/ui/gauntlet/hand_%d.png" % size)
		var raw := src.get_image()
		var clean := GauntletUI._hand_tex(current[0]).get_image()
		var dims := raw.get_size()
		var bounds := Rect2i(Vector2i.ZERO, dims)
		var changed := 0
		var rim_noise := 0
		var art_changes := 0
		for y in dims.y:
			for x in dims.x:
				var p := Vector2i(x, y)
				var before := raw.get_pixelv(p)
				var after := clean.get_pixelv(p)
				var edge := before.a > 0.0 and GauntletUI.HAND_NEIGHBORS.any(
					func(d: Vector2i) -> bool: return not bounds.has_point(p + d) or raw.get_pixelv(p + d).a == 0.0)
				if before != after:
					changed += 1
					if not edge or before.a != after.a or before.r > before.b:
						art_changes += 1
				if edge and minf(after.r, after.g) >= 0.09 and after.b >= after.r and after.r <= after.g + 0.035:
					rim_noise += 1
		check(changed > 0 and art_changes == 0 and rim_noise == 0, "Gauntlet %d px removes rim noise without changing the silhouette or gold" % size)
		sheet.queue_redraw()
		await RenderingServer.frame_post_draw
		var folder := OS.get_environment("HUMANMON_MENU_ARTIFACTS")
		if folder != "":
			check(root.get_texture().get_image().save_png(folder.path_join("gauntlet_outline_%d.png" % size)) == OK,
				"captured gauntlet on light and dark at %d px" % size)
	sheet.queue_free()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL MENU LOOK: this test needs a window")
		quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://batch7_menu_look.json")
	root.add_child(main)
	main.get("settings")["reduced_motion"] = true
	main.get("settings")["text_speed"] = "instant"
	main.call("show_launch")
	await process_frame
	var title: Control = main.get("current")
	await _pixels("title_launch", _button_text(title.buttons[0]))
	title.set_look("coastal")
	await _pixels("title_coastal", _button_text(title.buttons[0]))

	main.call("show_arena")
	await process_frame
	var arena: Control = main.get("current")
	var row: Button = arena.get("_rows")[0]["main"]
	row.grab_focus()
	await _pixels("arena", _button_text(row))
	main.call("start_battle", ["iron_man", "thor"], "first_fight")
	var battle: Control = main.get("current")
	var end := Time.get_ticks_msec() + 6000
	while battle.get("mode") != "main" and Time.get_ticks_msec() < end:
		battle.call("_do_advance")
		await process_frame
	check(battle.get("mode") == "main", "battle reaches the command menus")
	for mode: String in ["main", "fight", "guard", "special", "items", "team"]:
		if mode == "team":
			battle.call("_show_team", false)
		else:
			battle.call("_show_" + mode)
		await process_frame
		var focus := root.gui_get_focus_owner()
		check(focus != null and battle.is_ancestor_of(focus), "battle focus for " + mode)
		if focus != null and battle.is_ancestor_of(focus):
			await _pixels("battle_" + mode, _button_text(focus))
	main.call("show_launch")

	story = Story.new_story("Ava")
	Story.give_starter(story, "iron_man")
	Story.recruit(story, "spider_man", 8)
	Story.set_flag(story, "intro_done")
	main.get("progress")["story"] = story
	var menu := PauseMenu.new()
	_overlay(menu)
	menu.index = 2
	await _pixels("pause", menu._item_rect(2).grow(-3))
	menu._accept()
	await _pixels("bag", menu._bag_row(0).grow(-3))
	menu._back()
	menu.index = 0
	menu._accept()
	await _pixels("team", Rect2(388, 177, 204, 54))
	menu._accept()
	await _pixels("team_popup", Rect2(345, 211, 248, 23))
	menu._accept()
	await _pixels("summary", Rect2(340, 216, 121, 22))
	menu._close("")

	for entry in [
		[JOURNAL_VIEW, "journal", Rect2(70, 55, 370, 36)],
		[DEX_VIEW, "dex", Rect2(26, 65, 68, 20)],
		[MAP_VIEW, "town_map", Rect2(421, 57, 196, 22)],
	]:
		var overlay: Control = entry[0].new()
		_overlay(overlay)
		await _pixels(entry[1], entry[2])
		overlay.call("_exit")

	var shop := ShopScreen.new()
	_overlay(shop)
	await _pixels("shop", _button_text(shop.tabs[0]))
	shop.close()
	var pc := PcBoxScreen.new()
	_overlay(pc)
	await _pixels("pc_box_focus", _button_text(pc.team_buttons[0]))
	pc.close()
	var options: SettingsScreen = main.call("open_settings")
	await _pixels("options", options.call("_row_rect", 0))
	options.close()
	var slots: SaveSlotsScreen = main.call("open_story_slots", "save")
	await _pixels("save_slots", slots.call("_row", 0))
	slots.call("_close")
	main.call("_confirm", "Return to the title?", func(): pass, null)
	var yes_no: Control = main.get_node("Confirm")
	await _pixels("yes_no", _button_text(root.gui_get_focus_owner()))
	yes_no.on_cancel.call()

	main.get("settings")["reduced_motion"] = false
	options = main.call("open_settings")
	check(options.modulate.a < 1.0, "full-screen menu begins a fade")
	var previous := int(options.get("index"))
	var down := InputEventKey.new()
	down.keycode = KEY_DOWN
	down.physical_keycode = KEY_DOWN
	down.pressed = true
	await process_frame
	options.call("_input", down)
	check(int(options.get("index")) != previous, "keyboard can navigate during fade")
	options.close()
	check(main.get("_options_box") == null, "closing returns ownership without waiting out the fade")
	await create_timer(0.2).timeout
	check(not is_instance_valid(options), "closed overlay frees itself after its fade")
	main.get("settings")["reduced_motion"] = true
	options = main.call("open_settings")
	check(is_equal_approx(options.modulate.a, 1.0), "Reduced Motion opens at full opacity")
	options.close()
	check(not options.visible, "Reduced Motion closes immediately")
	await _gauntlet_rim()
	main.queue_free()
	await process_frame
	print("MENU LOOK: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
