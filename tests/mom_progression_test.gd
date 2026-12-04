extends SceneTree
## Run against an isolated test profile: godot --headless --path . --script res://tests/mom_progression_test.gd

var main: Control
var checks := 0
var failures := 0
var prefix := "user://mom_progression_%d_" % OS.get_process_id()


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame
	await frames(2)


func current() -> OverworldScreen:
	return main.get("current") as OverworldScreen


func wait_map(id: String) -> OverworldScreen:
	for i in 150:
		var w := current()
		if w != null and w.map != null and w.map.id == id and not w.busy:
			return w
		await process_frame
	return null


func wait_choice(w: OverworldScreen) -> bool:
	for i in 160:
		if w.picker_open:
			await frames(4)
			return true
		if w.dialog.active:
			await key(KEY_Z)
		else:
			await frames(1)
	return false


func collect_lines(w: OverworldScreen) -> String:
	var lines: Array[String] = []
	for i in 250:
		if not is_instance_valid(w) or not w.busy:
			break
		if w.dialog.active:
			var label: Label = w.dialog.get("_label")
			if not label.text in lines:
				lines.append(label.text)
			await key(KEY_Z)
		else:
			await frames(1)
	return "\n".join(lines)


func exercise(index: int, starter: String) -> void:
	var path := prefix + str(index) + ".json"
	main.set("save_path", path)
	main.call("begin_story", "Ava")
	var story: Dictionary = main.get("progress")["story"]
	Story.set_flag(story, "start_thought")
	if index > 0:
		Story.set_flag(story, "met_mom")
	var w := await wait_map(Story.TOWN)
	check(w != null and w.npcs.has("mom"), starter + ": Mom is outside before the starter")
	if w == null:
		return
	if index == 0:
		check(StoryText.load_file().pick_talk("mom", story["flags"]).get("set", []).has("met_mom"), "initial outdoor greeting is unchanged")
		w.call("_try_step", "up")
		w = await wait_map("house_1f")
		check(w != null and not w.npcs.has("mom"), "no duplicate or early Mom indoors")
		if w == null:
			return
		w.call("_try_step", "down")
		w = await wait_map(Story.TOWN)
		if w == null:
			check(false, "house doormat returns to Hopewell before picking")
			return
	var old_mom_cell: Vector2i = w.npcs["mom"].cell
	w.player.place(Vector2i(43, 19))
	w.call("_try_step", "up")
	w = await wait_map("lab")
	check(w != null, starter + ": lab still accessible")
	if w == null:
		return
	w.call("_talk", w.npcs["hale"])
	var opened := await wait_choice(w)
	check(opened, starter + ": real Professor Hale starter picker opens")
	if not opened:
		return
	for i in index:
		await key(KEY_RIGHT)
	await key(KEY_Z)
	for i in 45:
		if w.dialog.active and not w.picker_open:
			break
		await frames(1)
	await key(KEY_Z)
	await collect_lines(w)
	check(story.get("starter") == starter and Story.has(story, "has_starter"), starter + ": real pick and confirmation completes")
	if story.get("starter") != starter:
		return
	var exit_mat := Vector2i(7, 10)
	w.player.place(exit_mat)
	w.call("_try_step", "down")
	w = await wait_map(Story.TOWN)
	check(w != null and not w.npcs.has("mom") and w.call("_occupant", old_mom_cell) == null,
		starter + ": Mom's old outdoor tile is vacant after the lab")
	if w == null:
		return
	w.player.place(Vector2i(8, 19))
	w.call("_try_step", "up")
	w = await wait_map("house_1f")
	check(w != null and w.npcs.has("mom"), starter + ": Mom has moved inside home")
	if w == null or not w.npcs.has("mom"):
		return
	var mom: Actor = w.npcs["mom"]
	var route := w.map.find_path(w.player.cell, mom.cell + Vector2i.DOWN, {mom.cell: true})
	check(not route.is_empty(), starter + ": Mom's kitchen position is approachable")
	var hero_name := (main.get("content") as ContentDB).get_character(starter).name
	story["hp"] = {starter: 1}
	w.player.place(mom.cell + Vector2i.DOWN)
	w.player.face("up")
	w.call("_interact")
	var first := await collect_lines(w)
	check(first.contains(hero_name) and first.contains("proud") and first.contains("west trail"),
		starter + ": first indoor talk congratulates and hints at the west trail")
	check(Story.has(story, "mom_welcomed_starter") and not story.has("hp"), starter + ": one-time flag set and existing rest still heals")

	var report := SaveGame.load_file(path, main.get("content") as ContentDB)
	var loaded: Dictionary = report["progress"]
	main.set("progress", loaded)
	main.call("show_overworld")
	w = await wait_map("house_1f")
	check(w != null and w.npcs.has("mom") and Story.has(loaded["story"], "mom_welcomed_starter"),
		starter + ": reload preserves the one-time flag and indoor placement")
	if w == null or not w.npcs.has("mom"):
		return
	mom = w.npcs["mom"]
	w.player.place(mom.cell + Vector2i.DOWN)
	w.player.face("up")
	w.call("_interact")
	var later := await collect_lines(w)
	check(later.contains("Welcome home") and not later.contains("west trail"), starter + ": repeat dialogue does not repeat the hint")
	if index == 0:
		loaded["story"]["pos"] = [7, 3]
		main.call("show_overworld")
		w = await wait_map("house_1f")
		check(w != null and w.player.cell == Vector2i(7, 3) and w.npcs["mom"].cell == Vector2i(8, 3),
			"older indoor save on Mom's tile keeps the player position and gives Mom space")
	for suffix in ["", ".bak", ".tmp"]:
		var tmp := path + str(suffix)
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", prefix + "init.json")
	main.set("wild_spawns", false)
	root.add_child(main)
	main.get("settings")["text_speed"] = "instant"
	for index in Story.STARTERS.size():
		await exercise(index, Story.STARTERS[index])
	print("MOM PROGRESSION: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
