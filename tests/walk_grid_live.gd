extends SceneTree
## Walks the owner's reported spot on the real overworld screen (disposable save): Kogane's dirt road above houses
## 5 and 6, where the step down onto the grass used to be blocked by the houses' plots (20 Dec 2026), plus the
## other cells that tools/plot_walk_cells.py opened. Windowed with HUMANMON_TEST_ARTIFACTS=<folder> it saves pictures.
## godot --headless --path . -s res://tests/walk_grid_live.gd

const MAIN := preload("res://scenes/boot/main.tscn")

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://walk_grid_live_%d.json" % Time.get_ticks_usec()
var shots := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func shot(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func ready_at(id: String) -> OverworldScreen:
	await process_frame
	for _i in range(1200):
		var w := main.get("current") as OverworldScreen
		if w != null and w.map.id == id:
			if w.dialog.active and not bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_next")
			if not w.busy:
				return w
		await process_frame
	check(false, "Ready at " + id)
	return null


func setup(id: String, cell: Vector2i, facing: String) -> OverworldScreen:
	story["map"] = id
	story["pos"] = [cell.x, cell.y]
	story["facing"] = facing
	main.call("show_overworld")
	return await ready_at(id)


func step(w: OverworldScreen, d: String) -> void:
	w.call("_try_step", d)
	for i in 45:
		if not is_instance_valid(w) or not w.player.moving or w.busy:
			break
		await process_frame
	for i in 4:
		await process_frame


## Walks one step at a time and checks that every step lands where it should.
func walk_line(w: OverworldScreen, start: Vector2i, steps: Array, what: String) -> void:
	w.player.place(start)
	var at := start
	for d in steps:
		await step(w, d)
		at += TownMap.DIRS[d]
		if w.player.cell != at:
			check(false, "%s: stopped at %s instead of %s" % [what, w.player.cell, at])
			return
	check(true, what)


func run() -> void:
	shots = OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	settings["clock"] = "day"
	settings["weather"] = false
	main.call("music", "")
	main.call("ambience_stop")
	story = Story.new_story("Walk QA")
	for f in ["intro_done", "start_thought", "route1_spar_complete"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)

	# --- Kogane: the owner's spot on the road above houses 5 and 6
	var w := await setup("kogane_crossing", Vector2i(9, 14), "down")
	if w == null:
		return _end()
	await shot("01_kogane_road_above_house_5")
	await step(w, "down")
	check(w.player.cell == Vector2i(9, 15), "From the road you can step down onto the grass above house 5 (at %s)" % w.player.cell)
	await shot("02_kogane_on_the_grass")
	await step(w, "down")
	check(w.player.cell == Vector2i(9, 15), "House 5's roof still stops you")
	await walk_line(w, Vector2i(5, 14), ["down", "right", "right", "right", "right", "up"], "Along the grass above house 5")
	await walk_line(w, Vector2i(11, 14), ["down", "down", "down", "down", "up", "up", "up", "up"], "Down the grass strip left of house 6")
	await walk_line(w, Vector2i(25, 4), ["down", "left", "right", "right", "up"], "Behind house 3, under the trees")
	await walk_line(w, Vector2i(15, 40), ["down", "left", "left", "right", "right", "right", "up"], "Behind house 9 by the tea stall")
	await walk_line(w, Vector2i(30, 35), ["down", "down", "down", "down", "down"], "Down the path beside the Pagoda")
	# --- Hopewell: the gap between the school and the trees, and the library's left side
	w = await setup("hopewell_town", Vector2i(20, 37), "up")
	if w != null:
		await walk_line(w, Vector2i(20, 37), ["up", "up", "up", "down", "down", "down"], "Up the gap beside the school")
		await walk_line(w, Vector2i(39, 37), ["up", "up", "up", "down", "down", "down"], "Up the library's left side")
	# --- Old Quarter: the cobbles right of the two clocks
	w = await setup("clockspire_old_quarter", Vector2i(5, 23), "up")
	if w != null:
		await walk_line(w, Vector2i(5, 23), ["up", "up", "down", "down"], "Up beside the Old Quarter clocks")
	# --- Behind the Kogane clinic's roof and a bamboo clump you still show, see-through
	for spot in [["kogane_crossing", Vector2i(13, 25), "06_kogane_behind_clinic"], ["kogane_bamboo_grove", Vector2i(13, 15), "07_bamboo_behind_clump"]]:
		w = await setup(spot[0], spot[1], "up")
		if w != null:
			await process_frame
			await process_frame
			var g := w.get("_ghost") as PlayerGhost
			check(g != null and (g.get_child(0) as Sprite2D).visible, "Hidden spot in %s shows a see-through you" % spot[0])
			await shot(spot[2])
	# --- Grand Library Stacks: a tall rolling shelf stands in front of you when you pass behind it (the owner's
	# second report: the player was drawn on top of the east shelf after the crank turned it to nine o'clock)
	Story.set_flag(story, "library_hour_9")
	w = await setup("library_stacks", Vector2i(11, 6), "right")
	if w != null:
		var shelf: Sprite2D = null
		for pair: Array in w.get("_overlays"):
			var o: Dictionary = pair[1]
			if o.get("shelf", "") == "east" and o.get("show_if", "") == "library_hour_9":
				shelf = pair[0]
		check(shelf != null and shelf.visible and shelf.get_parent() == w.get("_actors"), "The rolled east shelf is sorted with the people")
		check(w.map.is_blocked(Vector2i(12, 7)) and w.map.is_blocked(Vector2i(12, 8)), "The rolled shelf's foot is solid")
		await step(w, "right")
		check(w.player.cell == Vector2i(12, 6), "You can squeeze behind the rolled shelf to the east nook")
		check(shelf != null and shelf.position.y > w.player.position.y, "Behind the shelf, the shelf is drawn over you")
		for _i in 12:
			await process_frame
		check(shelf != null and shelf.self_modulate.a < 0.6, "The shelf turns see-through while you stand behind it")
		await shot("03_library_behind_east_shelf")
		w.player.place(Vector2i(12, 9))
		check(shelf != null and shelf.position.y < w.player.position.y, "In front of the shelf, you are drawn over it")
		for _i in 12:
			await process_frame
		check(shelf != null and is_equal_approx(shelf.self_modulate.a, 1.0), "The shelf is solid again once you step out")
		await shot("04_library_in_front_of_east_shelf")
	# --- Clockspire: the fountain's spray stands in front of you when you walk behind it
	w = await setup("clockspire", Vector2i(21, 16), "down")
	if w != null:
		var fountain: Sprite2D = null
		for pair: Array in w.get("_overlays"):
			if str((pair[1] as Dictionary)["texture"]).ends_with("fountain_frozen.png"):
				fountain = pair[0]
		check(fountain != null and fountain.get_parent() == w.get("_actors") and fountain.position.y > w.player.position.y,
			"Behind the Clockspire fountain, its spray is drawn over you")
		# Behind the clock tower its top hides you completely: a see-through copy of you shows over it
		var ghost := w.get("_ghost") as PlayerGhost
		w.player.place(Vector2i(21, 4))
		await process_frame
		await process_frame
		check(ghost != null and ghost.hidden_at(w.player.position) > 0.9 and (ghost.get_child(0) as Sprite2D).visible,
			"Behind the clock tower you still show, see-through")
		await shot("05_clockspire_behind_tower")
		w.player.place(Vector2i(16, 8))
		await process_frame
		await process_frame
		check(ghost != null and not (ghost.get_child(0) as Sprite2D).visible, "Out in the open there is no extra copy of you")
	_end()


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("WALK GRID LIVE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
