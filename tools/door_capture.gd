extends SceneTree
## Captures frames of walking in and out of a door (for checking the door animations by eye).
## xvfb-run -a godot --path . -s tools/door_capture.gd -- OUT_DIR map x y [flags]
const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://door_capture_%d.json" % OS.get_process_id())
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	main.set("wild_spawns", false)
	var story := Story.new_story("Door")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "has_starter", "met_mom"]:
		Story.set_flag(story, f)
	if a.size() > 4:
		for f in a[4].split(","):
			Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	story["map"] = a[1]
	story["pos"] = [int(a[2]), int(a[3])]
	story["facing"] = "up"
	(main.get("progress") as Dictionary)["story"] = story
	main.call("show_overworld")
	var w: OverworldScreen = null
	for _i in range(600):
		await process_frame
		w = main.get("current") as OverworldScreen
		if w != null and w.map.id == a[1] and not w.busy:
			break
		if w != null and w.dialog.active:
			w.dialog.emit_signal("_next")
	for _i in range(20):
		await process_frame
	var n := 0
	# walk in
	w.call("_interact")
	for i in range(70):
		await process_frame
		if i % 5 == 0:
			root.get_texture().get_image().save_png(out.path_join("in_%02d.png" % n))
			n += 1
	# walk out: step down onto the doorway
	var inside := main.get("current") as OverworldScreen
	for _i in range(60):
		await process_frame
		inside = main.get("current") as OverworldScreen
		if inside != null and not inside.busy:
			break
	Input.action_press("ui_down")
	for i in range(90):
		await process_frame
		if i % 5 == 0:
			root.get_texture().get_image().save_png(out.path_join("out_%02d.png" % n))
			n += 1
	Input.action_release("ui_down")
	print("frames ", n)
	main.queue_free()
	await process_frame
	quit()
