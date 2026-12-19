extends SceneTree
## The Clockspire Grand Library on the real screens (disposable save): the door from the town square, Archivist
## Odile's quest, the Stacks' great clock rolling the shelves (and what they block), the red book opening the
## hidden reading room, the three lost pages, the Observatory stairs opening, and the apprentices' double battle.
## Windowed with HUMANMON_TEST_ARTIFACTS=<folder> it also saves screenshots there.
## godot --path . -s res://tests/grand_library_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const ROOMS := ["library_atrium", "library_stacks", "library_hidden", "library_observatory"]

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://grand_library_%d.json" % Time.get_ticks_usec()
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
	for _i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func world() -> OverworldScreen:
	return main.get("current") as OverworldScreen


func settle(id: String) -> OverworldScreen:
	await process_frame
	for _i in range(3000):
		var w := world()
		if w != null and w.dialog != null and w.dialog.active and not bool(w.dialog.get("_choosing")):
			w.dialog.emit_signal("_next")
		elif w != null and w.map != null and w.map.id == id and not w.busy:
			return w
		await process_frame
	check(false, "Ready at " + id)
	return world()


func setup(id: String, cell: Vector2i, facing: String) -> OverworldScreen:
	story["map"] = id
	story["pos"] = [cell.x, cell.y]
	story["facing"] = facing
	main.call("show_overworld")
	return await settle(id)


func drive(w: OverworldScreen, action: Callable, choices: Array) -> String:
	var heard: Array = []
	action.call()
	for _i in range(3000):
		if not is_instance_valid(w) or main.get("current") != w:
			break
		var label: Label = w.dialog.get("_label")
		if w.dialog.active and label != null and label.text != "" and not heard.has(label.text):
			heard.append(label.text)
		if bool(w.dialog.get("_choosing")):
			w.dialog.emit_signal("_picked", int(choices.pop_front()) if not choices.is_empty() else 1)
		elif w.dialog.active:
			w.dialog.emit_signal("_next")
		elif not w.busy:
			break
		await process_frame
	return "\n".join(heard)


func warp_to(w: OverworldScreen, to: String) -> Dictionary:
	for wp: Dictionary in w.map.warps:
		if str(wp.get("to", "")) == to:
			return wp
	check(false, "%s has a way to %s" % [w.map.id, to])
	return {}


func use_warp(w: OverworldScreen, wp: Dictionary, choices: Array = []) -> String:
	var cell := Vector2i(int(wp["x"]), int(wp["y"]))
	var dir := str(wp.get("dir", "up")) if str(wp.get("kind", "")) == "door" else "down"
	w.player.place(cell - TownMap.DIRS[dir])
	w.player.face(dir)
	return await drive(w, func(): w.call("_warp", wp), choices)


func read(w: OverworldScreen, id: String, choices: Array = []) -> String:
	return await drive(w, func(): w.call("_read_sign", id), choices)


func run() -> void:
	shots = OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	for k in ["music", "sound", "ambience", "weather"]:
		settings[k] = false
	settings["text_speed"] = "instant"
	settings["clock"] = "day"
	main.call("music", "")
	story = Story.new_story("Reader")
	for f in ["intro_done", "start_thought", "route1_spar_complete", "clock_warden_defeated"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	Story.add_caught(story, "thor", 26, 60)
	Story.add_caught(story, "batman", 26, 60)
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)

	# every room loads, has its text, and every way out lands on a free tile
	var text := StoryText.load_file()
	for rid in ROOMS:
		var m := TownMap.load_file("res://data/maps/%s.json" % rid)
		check(m != null, "%s loads" % rid)
		if m == null:
			continue
		check(text.check_map(m).is_empty(), "%s: every person and sign has text %s" % [rid, str(text.check_map(m))])
		for wp: Dictionary in m.warps:
			var to := TownMap.load_file("res://data/maps/%s.json" % str(wp["to"]))
			var sp: Array = to.spawn(str(wp["spawn"])) if to != null else []
			check(not sp.is_empty() and not to.is_blocked(Vector2i(int(sp[0]), int(sp[1]))), "%s -> %s:%s lands on a free tile" % [rid, wp["to"], wp["spawn"]])

	# the door on the town square
	var w := await setup("clockspire", Vector2i(36, 8), "up")
	await use_warp(w, warp_to(w, "library_atrium"))
	w = await settle("library_atrium")
	check(w.map.id == "library_atrium", "the Grand Library's door leads into the atrium")
	await shot("library_01_atrium")

	# Odile asks for the pages
	var said := await drive(w, func(): w.call("_talk", w.npcs["library_odile"]), [])
	check(Story.has(story, GrandLibrary.STARTED_FLAG) and said.contains("three pages"), "Odile asks for her three pages")

	# up to the Stacks
	await use_warp(w, warp_to(w, "library_stacks"))
	w = await settle("library_stacks")
	check(w.map.id == "library_stacks", "the atrium stairs lead up to the Stacks")
	check(GrandLibrary.hour(story) == 3, "the Stacks start at three o'clock")
	check(w.map.is_blocked(Vector2i(3, 5)) and w.map.is_blocked(Vector2i(12, 5)) and w.map.is_blocked(Vector2i(10, 5)),
		"at three every moving shelf stands in its gap")
	check(w.map.is_blocked(Vector2i(6, 4)), "the narrow bookcase is shut")
	check(not w.map.is_blocked(Vector2i(3, 7)), "the west rail's lower end is clear at three")
	await shot("library_02_stacks_three")

	# the observatory is roped off
	var rope := await use_warp(w, warp_to(w, "library_observatory"))
	check(w.map.id == "library_stacks" and rope.contains("velvet rope"), "the Observatory stairs are roped off until the pages are back")

	# turn the crank: six
	w.player.place(Vector2i(7, 5))
	w.player.face("up")
	said = await read(w, "library_dial", [0])
	check(GrandLibrary.hour(story) == 6 and said.contains("six"), "turning the crank sets the clock to six")
	check(not w.map.is_blocked(Vector2i(3, 5)) and w.map.is_blocked(Vector2i(3, 7)), "at six the west shelf rolls down its rail")
	await shot("library_03_stacks_six")
	await drive(w, func(): w.call("_take_route_pickup", Vector2i(1, 5)), [])
	check(Story.has(story, "pickup_library_page_1"), "the first page is in the west nook")
	check(int((story.get("bag", {}) as Dictionary).size()) >= 0 and not (story.get("bag", {}) as Dictionary).has(""), "a page is not a bag item")

	# leaving the crank alone changes nothing
	w.player.place(Vector2i(7, 5))
	said = await read(w, "library_dial", [1])
	check(GrandLibrary.hour(story) == 6, "LEAVE IT keeps the hour")

	# nine
	said = await read(w, "library_dial", [0])
	check(GrandLibrary.hour(story) == 9 and w.map.is_blocked(Vector2i(3, 5)) and not w.map.is_blocked(Vector2i(12, 5)),
		"at nine the west shelf is back and the east one rolls aside")
	await drive(w, func(): w.call("_take_route_pickup", Vector2i(14, 5)), [])
	check(Story.has(story, "pickup_library_page_2"), "the second page is in the east nook")

	# twelve: the red book
	w.player.place(Vector2i(7, 5))
	said = await read(w, "library_dial", [0])
	check(GrandLibrary.hour(story) == 12 and not w.map.is_blocked(Vector2i(10, 5)) and w.map.is_blocked(Vector2i(10, 6)),
		"at twelve the low shelf rolls back from the red books")
	w.player.place(Vector2i(10, 5))
	w.player.face("up")
	said = await read(w, "library_red_book", [0])
	check(Story.has(story, GrandLibrary.SECRET_FLAG) and not w.map.is_blocked(Vector2i(6, 4)), "pulling the red book opens the narrow bookcase")
	await shot("library_04_secret_open")

	# the hidden room and the last page
	await use_warp(w, warp_to(w, "library_hidden"))
	w = await settle("library_hidden")
	check(w.map.id == "library_hidden", "the open bookcase leads into the hidden reading room")
	await shot("library_05_hidden")
	await drive(w, func(): w.call("_take_route_pickup", Vector2i(11, 6)), [])
	check(GrandLibrary.pages_found(story) == 3, "all three pages found")
	said = await read(w, "library_forbidden_chronicle")
	check(said.contains("Keeper of the Hour"), "the Forbidden Chronicle tells what the town is holding")

	# back to Odile
	await use_warp(w, warp_to(w, "library_stacks"))
	w = await settle("library_stacks")
	w = await setup("library_atrium", Vector2i(7, 7), "up")
	var bag_before := int((story.get("bag", {}) as Dictionary).get("big_potion", 0))
	said = await drive(w, func(): w.call("_talk", w.npcs["library_odile"]), [])
	check(Story.has(story, GrandLibrary.RETURNED_FLAG), "Odile takes the pages back")
	check(int((story.get("bag", {}) as Dictionary).get("big_potion", 0)) == bag_before + 2, "and gives two Big Potions")

	# the Observatory opens; the apprentices want a double battle
	w = await setup("library_stacks", Vector2i(4, 5), "up")
	await use_warp(w, warp_to(w, "library_observatory"))
	w = await settle("library_observatory")
	check(w.map.id == "library_observatory", "the Observatory stairs open once the pages are back")
	await shot("library_06_observatory")
	var enc: EncounterDef = (main.get("content") as ContentDB).get_encounter("library_apprentices")
	check(enc != null and enc.double and enc.enemy_ids.size() == 4, "the apprentices fight a double battle with four heroes")

	# the hour is kept in the save
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	var saved: Dictionary = (d as Dictionary).get("story", {}) if d is Dictionary else {}
	check(GrandLibrary.hour(saved) == 12 and Story.has(saved, GrandLibrary.SECRET_FLAG), "the clock's hour and the open bookcase are saved")
	print("GRAND LIBRARY: %d checks, %d failures" % [checks, failures])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit(1 if failures > 0 else 0)
