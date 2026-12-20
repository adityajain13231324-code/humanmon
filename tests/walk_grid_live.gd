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
	_end()


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("WALK GRID LIVE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
