extends SceneTree
## Run with a disposable profile. A rendered pass also captures three frames and the game-only mix.
var main: Control
var checks := 0
var failures := 0
var artifacts := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
var recording: AudioEffectRecord


func _initialize() -> void:
	run.call_deferred()


func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		printerr("FAIL: ", label)


func wait_map(id: String) -> OverworldScreen:
	# First let the deferred scene-entry fade mark the new screen busy.
	await process_frame
	await process_frame
	for i in 160:
		var w := main.get("current") as OverworldScreen
		if w != null and w.map != null and w.map.id == id and not w.busy:
			return w
		await process_frame
	check(false, "Timed out waiting for " + id)
	return null


func step(w: OverworldScreen, d: String) -> void:
	w.call("_try_step", d)
	for i in 45:
		if not is_instance_valid(w) or not w.player.moving or w.busy:
			break
		await process_frame


func walk(w: OverworldScreen, dest: Vector2i, dismiss: bool) -> void:
	var path := w.map.find_path(w.player.cell, dest)
	check(not path.is_empty(), "Walkable trail to %s" % dest)
	for c in path:
		await step(w, TownMap.dir_name(c - w.player.cell))
		if not is_instance_valid(w):
			return
		if dismiss and w.dialog.active:
			await lines(w)


func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or artifacts.is_empty():
		return
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	check(not im.is_empty() and im.save_png(artifacts.path_join(name + ".png")) == OK, "Captured " + name)


func lines(w: OverworldScreen, reveal := false) -> String:
	var seen: Array[String] = []
	var captured := false
	for i in 500:
		if not is_instance_valid(w) or not w.busy:
			break
		if w.dialog.active:
			var label: Variant = w.dialog.get("_label")
			if label == null:
				check(false, "Dialogue label available")
				break
			if not label.text in seen:
				seen.append(label.text)
			if reveal and not captured and label.text.contains("marks light"):
				var device := w.get("_comet_device") as Sprite2D
				check(device.hframes == 1 and device.texture.resource_path.ends_with("device_answer.png"), "Registered answer art while the dialogue shows the marks")
				check(not Story.has(w.story, "comet_hollow_linked"), "Reveal flag not committed mid-dialogue")
				await capture("device-answer")
				captured = true
			# One input dispatch per rendered frame, without the OS event queue merging test taps.
			await process_frame
			var e := InputEventKey.new()
			e.keycode = KEY_Z
			e.physical_keycode = KEY_Z
			e.pressed = true
			root.push_input(e)
			await process_frame
		else:
			await process_frame
	return "\n".join(seen)


func tap(code: Key) -> void:
	for state in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = state
		root.push_input(event, true)
		await process_frame


func click_board(w: OverworldScreen) -> void:
	var world := w.get("_world") as Node2D
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = world.get_global_transform_with_canvas() * Vector2(80, 901)
	event.global_position = event.position
	root.push_input(event, true)
	await process_frame


func exercise() -> void:
	var save := "user://hollow_%d.json" % OS.get_process_id()
	main.set("save_path", save)
	main.set("wild_spawns", false)
	main.call("begin_story", "Ava")
	var story: Dictionary = main.get("progress")["story"]
	Story.set_flag(story, "start_thought")
	var w := await wait_map(Story.TOWN)
	if w == null:
		return
	check(w.map.find_path(Vector2i(8, 19), Vector2i(2, 29)).size() > 0, "West sign reachable from home")
	w.player.place(Vector2i(2, 29))
	w.player.face("right")
	await process_frame
	await process_frame
	check(bool(w.get("_west_trail").show_hint), "The read-sign prompt appears beside the board")
	await capture("west-trail-opening")
	await tap(KEY_ENTER)
	check((await lines(w)).contains("Professor Hale"), "West sign responds to Enter even facing the road")
	w.player.place(Vector2i(1, 29))
	await step(w, "left")
	var gate := await lines(w)
	check(gate.contains("Professor Hale") and w.player.cell == Vector2i(1, 29), "West trail is gated before a starter")
	Story.give_starter(story, "iron_man")
	var bag_before: Dictionary = (story["bag"] as Dictionary).duplicate()
	w.player.place(Vector2i(2, 29))
	w.player.face("up")
	await process_frame
	await process_frame
	await click_board(w)
	var open_sign := await lines(w)
	check(open_sign.contains("Comet Hollow") and open_sign.contains("loose rock"), "Board reads the destination by mouse (saw: %s)" % open_sign)
	await walk(w, Vector2i(0, 29), false)
	w = await wait_map(Story.COMET_HOLLOW)
	if w == null:
		return
	check(w.player.cell == Vector2i(27, 16) and w.player.facing == "left", "Correct east arrival; not on warp")
	check(w.map.is_blocked(Vector2i(14, 11)), "Device body has collision")
	check(w.blots.is_empty() and w.wilds.is_empty(), "No forced battle or wild spawns")
	check(w.atmo.music_track() == "comet_hollow", "New score is selected only in the Hollow")
	var wind: AudioStreamWAV = load("res://assets/ambience/comet_hollow_wind.wav")
	check(wind.stereo and is_equal_approx(wind.get_length(), 30.0), "Comet wind asset is stereo and 30 seconds")
	check(w.get("_comet_motes").size() == 3 and w.get("_comet_motes")[0].visible, "Subtle dust shows in normal motion")
	await capture("east-arrival")
	await walk(w, Vector2i(14, 12), true)
	check(w.player.cell == Vector2i(14, 12), "Player reaches southern inspection point")
	check(Story.has(story, "comet_hollow_seen"), "First rim observation is recorded")
	var device := w.get("_comet_device") as Sprite2D
	check(device.texture.resource_path.ends_with("device_dormant.png"), "Device starts dormant")
	w.player.face("up")
	w.call("_interact")
	var reveal := await lines(w, true)
	check(reveal.contains("gauntlet") and reveal.contains("notch") and Story.has(story, "comet_hollow_linked"), "Complete reveal marks the visit")
	check(device.texture.resource_path.ends_with("device_afterglow.png"), "Device remains in afterglow")
	check((main.get("sfx_log") as Array).count("comet_device_answer") == 1, "Reveal plays supplied device cue once")
	check(bag_before == story["bag"] and Story.stones(story).size() == 6, "No bag change or seventh stone")
	await capture("afterglow")
	var loaded: Dictionary = SaveGame.load_file(save, main.get("content"))["progress"]
	check(loaded["story"]["map"] == Story.COMET_HOLLOW and Story.has(loaded["story"], "comet_hollow_linked"), "Disk reload preserves map and completed reveal")
	main.set("progress", loaded)
	main.call("show_overworld")
	w = await wait_map(Story.COMET_HOLLOW)
	if w == null:
		return
	check(w.player.cell == Vector2i(14, 12), "Reload restores the interaction position")
	w.player.face("up")
	w.call("_interact")
	check((await lines(w)).contains("The lights are gone"), "Reinspect only shows the short repeat")
	await walk(w, Vector2i(29, 16), false)
	w = await wait_map(Story.TOWN)
	if w == null:
		return
	check(w.player.cell == Vector2i(2, 29) and w.player.facing == "right", "East trail returns inside the marked west opening")
	check(w.atmo.music_track() != "comet_hollow", "Hopewell resumes its own score")
	var slot: Dictionary = main.get("settings")
	slot["reduced_motion"] = true
	await walk(w, Vector2i(0, 30), false)
	w = await wait_map(Story.COMET_HOLLOW)
	if w == null:
		return
	check(not w.get("_comet_motes")[0].visible, "Reduced Motion removes the drifting grains")
	Story.set_flag(w.story, "comet_hollow_linked", false)
	w.player.place(Vector2i(14, 12))
	w.player.face("up")
	w.call("_interact")
	check((await lines(w, true)).contains("Six tiny marks"), "Reduced Motion still shows static answer and full dialogue")


func run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
		root.position = Vector2i(28, 28)
		if not artifacts.is_empty():
			recording = AudioEffectRecord.new()
			AudioServer.add_bus_effect(0, recording)
			recording.set_recording_active(true)
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://hollow_boot_%d.json" % OS.get_process_id())
	root.add_child(main)
	main.get("settings")["text_speed"] = "instant"
	await exercise()
	if recording != null:
		var mix := recording.get_recording()
		recording.set_recording_active(false)
		check(mix != null and mix.stereo and mix.save_to_wav(artifacts.path_join("hollow-mix.wav")) == OK, "Captured live stereo game mix")
	print("COMET HOLLOW: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
