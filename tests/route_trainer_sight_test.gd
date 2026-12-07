extends SceneTree
## FireRed trainer sight: step into a route trainer's line and they show "!", walk up and ask for a match.
## Godot --path . --script res://tests/route_trainer_sight_test.gd   (works headless too)

const MAIN := preload("res://scenes/boot/main.tscn")
var checks := 0
var failures := 0
var save := "user://trainer_sight_%d.json" % OS.get_process_id()
var main: Control


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func settle(w: OverworldScreen, choice := 0) -> void:
	for _frame in range(2000):
		if not is_instance_valid(w) or main.get("current") != w or not w.busy:
			break
		if bool(w.dialog.get("_choosing")):
			w.dialog.emit_signal("_picked", choice)
		elif w.dialog.active:
			w.dialog.emit_signal("_next")
		await process_frame


func walk(w: OverworldScreen, dir: String) -> void:
	Input.action_press("ui_" + dir)
	w.call("_advance_player", 1)
	Input.action_release("ui_" + dir)
	w.call("_advance_player", 20)


func open_route(story: Dictionary) -> OverworldScreen:
	var old: Variant = main.get("current")
	main.call("show_overworld")
	var w: OverworldScreen = null
	for _i in 600:
		w = main.get("current") as OverworldScreen
		if w != null and w != old and w.map != null and w.map.id == "route1" and not w.busy and (w.get("_flash") as ColorRect).color.a == 0.0:
			break
		await process_frame
	return w


func run() -> void:
	Engine.time_scale = 4.0
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", save)
	main.set("wild_spawns", false)
	root.add_child(main)
	(main.get("settings") as Dictionary)["text_speed"] = "instant"
	var story := Story.new_story("Sight")
	for f in ["has_starter", "intro_done", "start_thought"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	story["map"] = "route1"
	story["pos"] = [23, 34]
	main.get("progress")["story"] = story
	var w := await open_route(story)
	check(w != null, "Route 1 opens")
	if w == null:
		quit(1)
		return
	var mara: Actor = w.npcs.get("route1_mara")
	var home := mara.cell
	check(home == Vector2i(20, 21) and mara.facing == "down", "Mara stands at her spot looking down the trail")

	# who can see whom
	w.player.place(Vector2i(20, 25))
	check(w.call("_trainer_sees_player") == mara, "four tiles straight ahead is in sight")
	w.player.place(Vector2i(20, 26))
	check(w.call("_trainer_sees_player") == null, "five tiles away is out of sight")
	w.player.place(Vector2i(19, 21))
	check(w.call("_trainer_sees_player") == null, "standing beside her (outside where she looks) is not seen")
	w.player.place(Vector2i(20, 24))
	Story.set_flag(story, "route1_mara_won")
	check(w.call("_trainer_sees_player") == null, "a beaten trainer no longer stops you")
	(story["flags"] as Dictionary).erase("route1_mara_won")

	# walking into her line: "!", she walks up, talks, and NOT YET sends her back
	var log: Array = main.get("sfx_log")
	log.clear()
	w.player.place(Vector2i(21, 23))
	walk(w, "left")
	check(w.player.cell == Vector2i(20, 23) and w.busy and log.has("alert"), "stepping into her line stops you with the alert")
	for _i in 600:
		if w.dialog.active:
			break
		await process_frame
	check(mara.cell == Vector2i(20, 22) and mara.facing == "down" and w.player.facing == "up", "she walks up to you and you turn to face her")
	check(w.dialog.active, "she starts talking without a button press")
	await settle(w, 1)
	check(main.get("current") == w and not w.busy and mara.cell == home and mara.facing == "down", "NOT YET: she walks back to her spot")
	w.player.place(Vector2i(21, 24))
	walk(w, "left")
	check(w.player.cell == Vector2i(20, 24) and not w.busy, "after NOT YET she lets you pass for the rest of this visit")

	# a new visit: she spots you from three tiles away, walks two, and YES starts her battle
	story["pos"] = [21, 24]
	w = await open_route(story)
	mara = w.npcs.get("route1_mara")
	w.player.place(Vector2i(21, 24))
	walk(w, "left")
	check(w.busy, "on a new visit she notices you again")
	await settle(w, 0)
	for _i in 120:
		if main.get("current") != w:
			break
		await process_frame
	var trial: Variant = main.get("current")
	check(trial != w and trial != null and trial.get("encounter_id") == "route1_mara", "YES: her battle starts")
	var saved: Dictionary = SaveGame.load_file(save, main.get("content"))["progress"]["story"]
	check(saved["pos"] == [20, 24] and not Story.has(saved, "route1_mara_won"), "the checkpoint is where she stopped you, with no victory")

	print("TRAINER SIGHT: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	for _i in 4:
		await process_frame
	for p in [save, save + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit(0 if failures == 0 else 1)
