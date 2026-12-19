extends SceneTree
## Skipping a cutscene you've seen: the first time there is no Skip button; the second time (any save) there is,
## and skipping races through the same scene (same flags, same place) in a moment, then puts the speed back.
## xvfb-run -a godot --path . -s tests/scene_skip_test.gd
const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control
var _checks := 0
var _fails := 0


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("SCENE SKIP FAIL ", what)


func _initialize() -> void:
	run.call_deferred()


func story() -> Dictionary:
	var s := Story.new_story("Tester")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "north_rail_open", "rail_arrival_seen"]:
		Story.set_flag(s, f)
	Story.give_starter(s, "iron_man")
	s["map"] = "clockspire"
	s["pos"] = [21, 34]
	s["facing"] = "up"
	return s


## Plays Clockspire's arrival scene, pressing on through every line; returns [real ms, skip button seen, end cell]
func play(skip: bool) -> Array:
	(main.get("progress") as Dictionary)["story"] = story()
	main.call("show_overworld")
	var seen_button := false
	var t0 := Time.get_ticks_msec()
	var started := false
	for _i in 6000:
		await process_frame
		var w := main.get("current") as OverworldScreen
		if w == null:
			continue
		var btn: Button = w.get("_skip_btn")
		if btn != null and btn.visible:
			seen_button = true
			if skip:
				btn.pressed.emit()
		if w.dialog.active and not skip:
			w.dialog.emit_signal("_next")
		if w.get("_scene_on"):
			started = true
		if started and not w.busy and not w.get("_scene_on"):
			return [Time.get_ticks_msec() - t0, seen_button, w.player.cell, Engine.time_scale]
	return [-1, seen_button, Vector2i(-1, -1), Engine.time_scale]


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://scene_skip_%d.json" % OS.get_process_id())
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "fast"
	main.set("wild_spawns", false)
	(main.get("progress") as Dictionary).erase("seen_scenes")
	var first: Array = await play(false)
	check(int(first[0]) > 0, "the Clockspire arrival scene plays and ends")
	check(not bool(first[1]), "no Skip button the first time a scene plays")
	var seen: Array = (main.get("progress") as Dictionary).get("seen_scenes", [])
	check(seen.size() == 1, "watching the scene remembers it")
	var second: Array = await play(true)
	check(bool(second[1]), "the Skip button shows when the scene plays again")
	check(int(second[0]) > 0 and int(second[0]) < int(first[0]), "skipping ends the scene sooner (%d ms vs %d ms)" % [second[0], first[0]])
	check(second[2] == first[2], "after a skip you stand where the scene leaves you")
	check(is_equal_approx(float(second[3]), 1.0), "the game's speed is back to normal after a skip")
	check(not bool(main.get("muted_for_skip")), "sounds are back after a skip")
	var st: Dictionary = (main.get("progress") as Dictionary)["story"]
	check(Story.has(st, "cs_arrival_seen"), "a skipped scene still moves the story on")
	var cleaned := SaveGame.clean(main.get("progress"), main.get("content"))
	check((cleaned.get("seen_scenes", []) as Array).size() == 1, "seen scenes are kept in the save")
	print("SCENE SKIP: %d checks, %d failures" % [_checks, _fails])
	main.queue_free()
	await process_frame
	quit(1 if _fails > 0 else 0)
